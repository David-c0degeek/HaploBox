-- Bars, key bindings and macros between toons, as Myslot moves them: this toon's action
-- slots, bindings and macros are read into a table, and a table is written back. Spells go
-- by ID then by name, macros by name and body (the game re-sorts macros by name when one
-- is made), keys one by one and saved once to the binding set in use. A slot holding
-- something HaploBox cannot read back (a pet action, an outfit) is never overwritten.
-- Every write first keeps what it replaced, so the last import can be undone. Nothing
-- starts in combat, and an import that meets combat stops and reports what it left.
local HB = HaploBox

local M = HB.NewModule("loadout", {
	title = "Bars, keys and macros between toons",
	default = false,
})

local PER_BAR = 12   -- bars 1-15 of 12 slots: the game's 180 action slots
local RANDOM_MOUNT = 268435455   -- the game's "summon random favourite mount" slot
local ACCOUNT_MAX, CHAR_MAX = 120, 30
local secret = HB.secret
local Loadout = {}   -- HB.Loadout while the part is on

local function charDB()
	if type(HaploBoxCharDB) ~= "table" then HaploBoxCharDB = {} end
	return HaploBoxCharDB
end

-- ---------------------------------------------------------------- macros

local function macroCounts()
	local a, c = GetNumMacros()
	return a or 0, c or 0
end

-- every macro as { index, name, icon, body, char }
local function allMacros()
	local out = {}
	local a, c = macroCounts()
	local function add(i, char)
		local name, icon, body = GetMacroInfo(i)
		if name then out[#out + 1] = { index = i, name = name, icon = icon, body = (body or ""):gsub("\r", ""), char = char } end
	end
	for i = 1, a do add(i, false) end
	for i = ACCOUNT_MAX + 1, ACCOUNT_MAX + c do add(i, true) end
	return out
end

-- the index of a macro now: name and body first, then body alone (read afresh every time,
-- since making a macro moves the others)
local function findMacro(name, body)
	body = (body or ""):gsub("\r", "")
	local byBody
	for _, m in ipairs(allMacros()) do
		if m.body == body then
			if m.name == name then return m.index end
			byBody = byBody or m.index
		end
	end
	return byBody
end

-- this very macro: same name, body and pool (undo on the same toon); nil when gone or when
-- more than one matches (the second answer then true)
local function exactMacro(m)
	local found, count = nil, 0
	for _, x in ipairs(allMacros()) do
		if x.name == m.name and x.body == m.body and x.char == (m.char == true) then found, count = x.index, count + 1 end
	end
	return count == 1 and found or nil, count > 1
end

-- ---------------------------------------------------------------- slots

local function equipmentSetName(id)
	local ok, name = pcall(C_EquipmentSet.GetEquipmentSetInfo, id)
	return ok and name or nil
end

-- what a slot holds: nil empty, false something that cannot be read back, else an entry
local function readSlot(slot)
	local kind, id = GetActionInfo(slot)
	if not kind then return nil end
	if secret(kind) or secret(id) then return false end
	if kind == "spell" then
		local base = FindBaseSpellByID and FindBaseSpellByID(id) or id
		return { kind = "spell", id = base, name = HB.SpellName(base) }
	elseif kind == "item" then
		return { kind = "item", id = id }
	elseif kind == "macro" then
		local name, icon, body = GetMacroInfo(id)
		if not name then return false end
		return { kind = "macro", name = name, icon = icon, body = (body or ""):gsub("\r", ""), char = id > ACCOUNT_MAX }
	elseif kind == "flyout" or kind == "summonmount" or kind == "summonpet" then
		return { kind = kind, id = id }
	elseif kind == "equipmentset" then
		local name = type(id) == "string" and id or equipmentSetName(id)
		return name and { kind = "equipmentset", name = name } or false
	end
	return false
end

-- exact: the macro's pool counts too (undo on the same toon)
local function sameEntry(a, b, exact)
	if not a or not b then return a == b end
	if a.kind ~= b.kind then return false end
	if a.kind == "macro" then
		return a.name == b.name and a.body == b.body and (not exact or (a.char == true) == (b.char == true))
	end
	if a.kind == "equipmentset" then return a.name == b.name end
	return a.id == b.id
end

local function flyoutSlot(flyoutID)
	local book, bank = C_SpellBook, Enum.SpellBookSpellBank.Player
	for i = 1, book.GetNumSpellBookSkillLines() do
		local line = book.GetSpellBookSkillLineInfo(i)
		for s = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
			local info = book.GetSpellBookItemInfo(s, bank)
			if info and info.itemType == Enum.SpellBookItemType.Flyout and info.actionID == flyoutID then return s end
		end
	end
end

-- puts the entry's action on the cursor; true when something is there
local PICKUP = {
	spell = function(e)
		C_Spell.PickupSpell(e.id)
		if not GetCursorInfo() and e.name then C_Spell.PickupSpell(e.name) end
	end,
	item = function(e) C_Item.PickupItem(e.id) end,
	macro = function(e, exact)
		local i
		if exact then i = exactMacro(e) else i = findMacro(e.name, e.body) end
		if i then PickupMacro(i) end
	end,
	flyout = function(e)
		local s = flyoutSlot(e.id)
		if s then C_SpellBook.PickupSpellBookItem(s, Enum.SpellBookSpellBank.Player) end
	end,
	summonmount = function(e)
		if e.id == RANDOM_MOUNT then C_MountJournal.Pickup(0) return end
		local _, spellID = C_MountJournal.GetMountInfoByID(e.id)
		if spellID then C_Spell.PickupSpell(spellID) end
	end,
	summonpet = function(e) C_PetJournal.PickupPet(e.id) end,
	equipmentset = function(e)
		local id = C_EquipmentSet.GetEquipmentSetID(e.name)
		if id then C_EquipmentSet.PickupEquipmentSet(id) end
	end,
}
local function pickup(e, exact)
	ClearCursor()
	local fn = PICKUP[e.kind]
	if fn then pcall(fn, e, exact) end
	return GetCursorInfo() ~= nil
end

local function describe(e)
	if e.kind == "spell" then return e.name or ("spell " .. tostring(e.id)) end
	if e.kind == "macro" or e.kind == "equipmentset" then return e.name end
	return e.kind .. " " .. tostring(e.id)
end

-- writes one slot (want nil: empty it; false: the source held something unreadable, so the
-- slot is left); keep(slot, before) records what it replaced. true when the slot now holds
-- what was wanted. exact: undo on the same toon (a macro from its own pool only)
local function writeSlot(slot, want, report, keep, exact)
	if want == false then return true end
	local now = readSlot(slot)
	if now == false then
		report.kept[#report.kept + 1] = slot
		return false
	end
	if sameEntry(now, want, exact) then return true end
	if want == nil then
		ClearCursor()   -- PickupAction swaps whatever is held into the slot
		PickupAction(slot)
		ClearCursor()
	elseif pickup(want, exact) then
		PlaceAction(slot)
		ClearCursor()
	else
		report.missing[#report.missing + 1] = slot .. ": " .. describe(want)
		return false
	end
	if keep then keep(slot, now) end
	report.placed = report.placed + 1
	return true
end

-- ---------------------------------------------------------------- bindings

-- the binding context a command's keys live in (the game's own key binding page asks the same)
local function contextOf(command)
	local get = C_KeyBindings and C_KeyBindings.GetBindingContextForAction
	return get and get(command) or 1
end

-- every bound key as { key, command, ctx }
local function readBindings()
	local out = {}
	for i = 1, GetNumBindings() do
		local t = { GetBinding(i, true) }
		local ctx = contextOf(t[1])
		for k = 3, #t do
			if type(t[k]) == "string" and t[k] ~= "" then out[#out + 1] = { key = t[k], command = t[1], ctx = ctx } end
		end
	end
	return out
end

local function bindingSet() return GetCurrentBindingSet() end

-- ---------------------------------------------------------------- capture

-- cats: { bars = { [bar 1-15] = true }, bindings = true, accountMacros = true, charMacros = true }
function Loadout.Capture(cats)
	local data = {}
	if cats.bars then
		data.bars = {}
		for bar in pairs(cats.bars) do
			local slots = {}
			for i = 1, PER_BAR do
				-- false: something it cannot read back, so an import leaves that slot alone
				local e = readSlot((bar - 1) * PER_BAR + i)
				if e ~= nil then slots[i] = e end
			end
			data.bars[bar] = slots
		end
	end
	if cats.bindings then data.bindings = readBindings() end
	if cats.accountMacros or cats.charMacros then
		data.macros = {}
		for _, m in ipairs(allMacros()) do
			if (m.char and cats.charMacros) or (not m.char and cats.accountMacros) then
				data.macros[#data.macros + 1] = { name = m.name, icon = m.icon, body = m.body, char = m.char }
			end
		end
	end
	return data
end

-- ---------------------------------------------------------------- apply

local running = false

local function newReport()
	return { placed = 0, missing = {}, kept = {}, macrosMade = 0, macrosFull = {}, keys = 0, refused = {}, left = {}, unsure = {} }
end

local function makeMacros(macros, backup)
	local made = 0
	local full = {}
	for _, m in ipairs(macros or {}) do
		if not findMacro(m.name, m.body) then
			local a, c = macroCounts()
			local char = m.char == true
			if char and c >= CHAR_MAX then char = false end
			if not char and a >= ACCOUNT_MAX then char = c < CHAR_MAX and true or nil end
			if char == nil then
				full[#full + 1] = m.name
			else
				local ok = pcall(CreateMacro, m.name, m.icon or 134400, m.body, char)
				if ok and findMacro(m.name, m.body) then
					made = made + 1
					backup.created[#backup.created + 1] = { name = m.name, body = m.body, char = char }
				else
					full[#full + 1] = m.name
				end
			end
		end
	end
	return made, full
end

local function setBindings(keys, backup, report)
	local changed = false
	for _, e in ipairs(keys) do
		local ctx = e.ctx or contextOf(e.command)
		local before = GetBindingAction(e.key, nil, ctx)
		if before ~= e.command then
			if SetBinding(e.key, e.command, ctx) then
				local id = ctx .. " " .. e.key
				if backup.keys[id] == nil then
					backup.keys[id] = { key = e.key, ctx = ctx, before = (before ~= "" and before) or false }
				end
				report.keys = report.keys + 1
				changed = true
			else
				report.refused[#report.refused + 1] = e.key
			end
		end
	end
	if changed then SaveBindings(backup.set) end
end

local function summary(report, what)
	local parts = { what .. ": " .. report.placed .. " slots" }
	if report.macrosMade > 0 then parts[#parts + 1] = report.macrosMade .. " macros made" end
	if report.keys > 0 then parts[#parts + 1] = report.keys .. " keys" end
	if #report.missing > 0 then parts[#parts + 1] = "not known here: " .. table.concat(report.missing, ", ") end
	if #report.macrosFull > 0 then parts[#parts + 1] = "no room for macros: " .. table.concat(report.macrosFull, ", ") end
	if #report.kept > 0 then parts[#parts + 1] = "kept (cannot be put back): slots " .. table.concat(report.kept, ", ") end
	if #report.refused > 0 then parts[#parts + 1] = "keys the game refused: " .. table.concat(report.refused, ", ") end
	if #report.unsure > 0 then parts[#parts + 1] = "macros left (more than one alike): " .. table.concat(report.unsure, ", ") end
	if report.stopped then parts[#parts + 1] = "stopped (" .. report.stopped .. "), not applied: " .. table.concat(report.left, ", ") end
	HB.print(table.concat(parts, "; "))
end

-- Writes data (from Capture) for the categories in cats; done(report) when finished.
-- Macros first, then the bars a step at a time, then the keys.
function Loadout.Apply(data, cats, done)
	if running then HB.print("an import is still running") return false end
	if InCombatLockdown() then HB.print("not in combat") return false end
	running = true
	local report = newReport()
	local backup = { set = bindingSet(), slots = {}, keys = {}, created = {} }
	charDB().loadoutBackup = backup
	local steps = {}
	local macros = {}
	for _, m in ipairs(data.macros or {}) do
		if (m.char and cats.charMacros) or (not m.char and cats.accountMacros) then macros[#macros + 1] = m end
	end
	if #macros > 0 then
		steps[#steps + 1] = { what = "macros", run = function()
			report.macrosMade, report.macrosFull = makeMacros(macros, backup)
		end }
	end
	local bars = {}
	for bar in pairs(cats.bars or {}) do if data.bars and data.bars[bar] then bars[#bars + 1] = bar end end
	table.sort(bars)
	local function keep(slot, before) if backup.slots[slot] == nil then backup.slots[slot] = before or false end end
	for _, bar in ipairs(bars) do
		steps[#steps + 1] = { what = "bar " .. bar, run = function()
			for i = 1, PER_BAR do writeSlot((bar - 1) * PER_BAR + i, data.bars[bar][i], report, keep) end
		end }
	end
	if cats.bindings and data.bindings then
		steps[#steps + 1] = { what = "keys", run = function()
			if bindingSet() ~= backup.set then return "the binding set changed" end
			setBindings(data.bindings, backup, report)
		end }
	end
	local n = 0
	local function finish()
		running = false
		summary(report, "import")
		if done then done(report) end
	end
	local function step()
		n = n + 1
		local s = steps[n]
		if not s then finish() return end
		local why = InCombatLockdown() and "combat" or nil
		why = why or s.run()
		if why then
			report.stopped = why
			for k = n, #steps do report.left[#report.left + 1] = steps[k].what end
			finish()
			return
		end
		C_Timer.After(0, step)
	end
	step()
	return true
end

-- ---------------------------------------------------------------- undo

-- Puts back what the last import replaced, in one go; kept when the binding set differs.
-- What cannot be put back yet (a spell not known now, a key the game refuses) stays in the
-- backup for another undo; the macros the import made go only once every slot is back.
function Loadout.Undo()
	local b = charDB().loadoutBackup
	if type(b) ~= "table" then HB.print("no import to undo") return false end
	if running then HB.print("an import is still running") return false end
	if InCombatLockdown() then HB.print("not in combat") return false end
	if bindingSet() ~= b.set then
		HB.print("switch back to the " .. (b.set == 2 and "character" or "account") .. " key bindings first, then undo")
		return false
	end
	local report = newReport()
	for slot, before in pairs(b.slots) do
		if writeSlot(slot, before or nil, report, nil, true) then b.slots[slot] = nil end
	end
	local changed = false
	for id, k in pairs(b.keys) do
		if SetBinding(k.key, k.before or nil, k.ctx) then
			b.keys[id] = nil
			changed = true
		else
			report.refused[#report.refused + 1] = k.key
		end
	end
	if changed then SaveBindings(b.set) end
	if next(b.slots) or next(b.keys) then
		summary(report, "partly undone (undo again once these can be put back)")
		return false
	end
	local doomed = {}
	for _, m in ipairs(b.created) do
		local i, many = exactMacro(m)
		if i then doomed[#doomed + 1] = i elseif many then report.unsure[#report.unsure + 1] = m.name end
	end
	table.sort(doomed, function(x, y) return x > y end)
	for _, i in ipairs(doomed) do DeleteMacro(i) end
	charDB().loadoutBackup = nil
	summary(report, "undone")
	return true
end

function M:OnEnable()
	HB.Loadout = Loadout
	self:RegisterSlash("loadout", function(rest)
		if (rest or ""):match("^%s*undo%s*$") then Loadout.Undo() else HB.print("/hb loadout undo") end
	end, "undo - put back the bars, keys and macros the last import replaced")
end
