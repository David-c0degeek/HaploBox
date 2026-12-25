-- New spell ranks for the action bars (part of Training): the bar spells this toon knows
-- a higher rank of, listed in a window with a switch each. Update puts the higher rank on
-- the switched-on ones; a rank switched off is remembered for this toon and not offered
-- again. Macros, items and the pet bar are left alone.
local HB = HaploBox
local S = HB.Style
local secret = HB.secret

local SLOTS = 180   -- the game's action slots
local WIDTH, PAD, ROW_H, MAX_ROWS = 400, S.INSET, 22, 10
local TOP, BOTTOM = 52, 38   -- room above the rows (title, note) and below them (the button)
local win

local function rankOf(sub)
	sub = HB.Str(sub)
	return sub and tonumber(sub:match("%d+"))
end

-- the highest rank in the spellbook per spell name: { id, rank, sub }
local function topRanks()
	local top = {}
	for _, info in ipairs(HB.BookSpells()) do
		local name, id = HB.ReadField(info, "name", "string"), HB.ReadField(info, "spellID", "number")
		local sub = HB.ReadField(info, "subName", "string")
		local rank = rankOf(sub)
		if name and id and rank and (not top[name] or rank > top[name].rank) then
			top[name] = { id = id, rank = rank, sub = sub }
		end
	end
	return top
end

-- what a slot holds when it is a spell the addon can read: its spell ID
local function slotSpell(slot)
	local ok, kind, id = HB.PCall(GetActionInfo, slot)
	if ok and not secret(kind) and kind == "spell" and not secret(id) and type(id) == "number" then return id end
end

-- The bar spells with a higher rank in the spellbook, by name: { from, to, name, fromSub,
-- toSub, slots }. A spell whose name or rank cannot be read gives no row.
local function findRows()
	local rows, byFrom, top = {}, {}, topRanks()
	for slot = 1, SLOTS do
		local id = slotSpell(slot)
		if id and byFrom[id] == nil then
			local name = HB.SpellName(id)
			local sub = HB.Read("string", C_Spell and C_Spell.GetSpellSubtext, id)
			local rank, best = rankOf(sub), name and top[name]
			if best and rank and best.rank > rank and best.id ~= id then
				byFrom[id] = { from = id, to = best.id, name = name, fromSub = sub, toSub = best.sub, slots = {} }
				rows[#rows + 1] = byFrom[id]
			else
				byFrom[id] = false
			end
		end
		if id and byFrom[id] then table.insert(byFrom[id].slots, slot) end
	end
	table.sort(rows, function(a, b) return a.name < b.name end)
	return rows
end

-- Puts the row's higher rank on one slot: "updated" when the slot is read back holding it,
-- "unconfirmed" when it was placed but cannot be read back so, "left" when nothing was placed
-- (the slot no longer holds the old rank, or the cursor did not take the wanted spell).
local function place(slot, row)
	if slotSpell(slot) ~= row.from then return "left" end
	ClearCursor()
	HB.Call(C_Spell.PickupSpell, row.to)
	local ok, kind, _, _, spellID = HB.PCall(GetCursorInfo)
	if not ok or secret(kind) or secret(spellID) or kind ~= "spell" or spellID ~= row.to then
		ClearCursor()
		return "left"
	end
	PlaceAction(slot)
	ClearCursor()
	return slotSpell(slot) == row.to and "updated" or "unconfirmed"
end

local function update()
	if InCombatLockdown() then HB.print("spell ranks: not in combat") return end
	if not HB.CursorEmpty() then HB.print("spell ranks: put down what the cursor holds first") return end
	local kept = HaploBoxCharDB.ranksKept or {}
	local n = { updated = 0, left = 0, unconfirmed = 0 }
	for _, r in ipairs(win.rows) do
		if r:IsShown() then
			local on = r.toggle:GetChecked()
			kept[r.info.from] = not on or nil
			for _, slot in ipairs(on and r.info.slots or {}) do
				local result = place(slot, r.info)
				n[result] = n[result] + 1
			end
		end
	end
	HaploBoxCharDB.ranksKept = next(kept) and kept or nil
	HB.print("spell ranks: " .. n.updated .. " action button" .. (n.updated == 1 and "" or "s") .. " updated"
		.. (n.left > 0 and (", " .. n.left .. " left as before") or "")
		.. (n.unconfirmed > 0 and (", " .. n.unconfirmed .. " not confirmed (look at the bars)") or ""))
	win:Hide()
end

local function build()
	win = HB.Unlock.Window("HaploBoxSpellRanksWindow", { id = "trainingRanks", title = "New spell ranks",
		posKey = "trainingRanksPos", defaultPoint = { "CENTER", 0, 60 } })
	win:SetSize(WIDTH, TOP + ROW_H + BOTTOM)   -- one row, until rows are shown
	win.note = S.Text(win, 11, "textDim", true)
	win.note:SetPoint("TOPLEFT", PAD, -32)
	win.note:SetText("A rank switched off stays, and is not offered again.")
	win.scroll = HB.UI.ScrollArea(win)
	win.scroll:SetPoint("TOPLEFT", PAD, -TOP)
	win.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, BOTTOM)
	win.content = CreateFrame("Frame", nil, win.scroll)
	win.content:SetSize(WIDTH - 2 * PAD - 12, 1)
	win.scroll:SetScrollChild(win.content)
	win.update = HB.UI.Button(win, "Update", 120)
	win.update:SetPoint("BOTTOMLEFT", PAD, PAD)
	win.update:HookScript("OnClick", update)
	win.rows = {}
end

-- shows the rows; all: also the ranks kept on purpose (switched off), and a chat line when
-- there is nothing to show
local function show(all)
	local kept = HaploBoxCharDB.ranksKept or {}
	local rows = {}
	for _, row in ipairs(findRows()) do
		if all or not kept[row.from] then rows[#rows + 1] = row end
	end
	if #rows == 0 then
		win:Hide()   -- rows of an earlier scan no longer hold
		if all then HB.print("spell ranks: no higher rank found for a spell on the action bars") end
		return
	end
	for i, info in ipairs(rows) do
		local r = win.rows[i]
		if not r then
			r = CreateFrame("Frame", nil, win.content)
			r:SetSize(WIDTH - 2 * PAD - 12, ROW_H)
			r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
			r.toggle = HB.UI.Toggle(r)
			r.toggle:SetPoint("LEFT", 0, 0)
			r.label = S.Text(r, 12, nil, true)
			r.label:SetPoint("LEFT", r.toggle, "RIGHT", 8, 0)
			win.rows[i] = r
		end
		r.info = info
		r.label:SetText(info.name .. ": " .. info.fromSub .. " > " .. info.toSub
			.. S.DimText("  (" .. #info.slots .. (#info.slots == 1 and " button)" or " buttons)")))
		r.toggle:SetChecked(not kept[info.from])
		r:Show()
	end
	for i = #rows + 1, #win.rows do win.rows[i]:Hide() end
	win.content:SetHeight(#rows * ROW_H)
	win:SetSize(WIDTH, TOP + math.min(#rows, MAX_ROWS) * ROW_H + BOTTOM)
	win:Show()
end

function HB.Training.ShowRanks() show(true) end

-- after a trainer closes: the ranks not decided yet, once combat is over
local offer
offer = HB.NextFrame(function()
	if not (HB.db.trainingRanks and HB.IsModuleOn("training")) then return end
	if InCombatLockdown() then HB.AfterCombat("trainingRanks", offer) return end
	show(false)
end)
HB.Training.OfferRanks = offer

-- the training part's enable hook: the window exists from then on, so unlock mode lists it
function HB.Training.EnableRanks(module)
	build()
	module:RegisterCallback("ProfileChanged", function() HB.Unlock.PlaceWindow(win) end)
end

HB.Test.SpellRanksWindow = function() return win end
