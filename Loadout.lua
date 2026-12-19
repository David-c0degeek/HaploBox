-- Bars, key bindings and macros between toons, as Myslot moves them: this toon's action
-- slots, bindings and macros are read into a table, and a table is written back. Spells go
-- by ID then by name, macros by name and body (the game re-sorts macros by name when one
-- is made), keys one by one and saved once to the binding set in use. A slot holding
-- something HaploBox cannot read back (a pet action, an outfit) is never overwritten.
-- Every write first keeps what it replaced, so the last import can be undone. Nothing
-- starts in combat, and an import that meets combat stops and reports what it left.
local HB = HaploBox

local M = HB.NewModule("loadout", {
	shortTitle = "Bars, keys & macros",
	home = "profiles",
	title = "Bars, keys and macros between toons",
	help = "Copy action bars, key bindings and macros from one toon to another.",
	default = false,
	defaults = { loadoutTakeSent = true },
	options = {
		actionbars = {
			{ "loadoutOpen", "action", "Export, import or send bars, keys and macros", run = function() HB.ToggleLoadout() end },
			{ "loadoutTakeSent", "toggle", "Take bars, keys and macros that team members send",
				help = "A popup names the sender and what changes; nothing changes without Accept, and Undo puts it back." },
		},
	},
})

local PER_BAR = 12   -- bars 1-15 of 12 slots: the game's 180 action slots
local RANDOM_MOUNT = 268435455   -- the game's "summon random favourite mount" slot
local ACCOUNT_MAX, CHAR_MAX = 120, 30
local secret = HB.secret
local Loadout = {}   -- the loadout engine; tests reach it while the part is on

-- ---------------------------------------------------------------- macros

-- a macro body as HaploBox compares it: without carriage returns
local function clean(body) return ((body or ""):gsub("\r", "")) end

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
		if name then out[#out + 1] = { index = i, name = name, icon = icon, body = clean(body), char = char } end
	end
	for i = 1, a do add(i, false) end
	for i = ACCOUNT_MAX + 1, ACCOUNT_MAX + c do add(i, true) end
	return out
end

-- the index of a macro now: name and body first, then body alone (read afresh every time,
-- since making a macro moves the others)
local function findMacro(name, body)
	body = clean(body)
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
		if x.name == m.name and x.body == clean(m.body) and x.char == (m.char == true) then found, count = x.index, count + 1 end
	end
	return count == 1 and found or nil, count > 1
end

-- ---------------------------------------------------------------- slots

-- The macro on a slot. With a third value ("spell", "item") GetActionInfo gives the spell or
-- item the macro shows, not the macro: the macro is then the only one with the button's name.
local function slotMacro(slot, id, sub)
	if sub == nil or sub == "" then return id end
	local text, found = HB.Read("string", C_ActionBar.GetActionText, slot), nil
	if not text then return nil end
	for _, m in ipairs(allMacros()) do
		if m.name == text then
			if found then return nil end
			found = m.index
		end
	end
	return found
end

-- what a slot holds: nil empty, false something that cannot be read back, else an entry
local function readSlot(slot)
	local kind, id, sub = GetActionInfo(slot)  -- blizzard: macro-slot
	if not kind then return nil end
	if secret(kind) or secret(id) or secret(sub) then return false end
	if kind == "spell" then
		local base = FindBaseSpellByID and FindBaseSpellByID(id) or id
		return { kind = "spell", id = base, name = HB.SpellName(base) }
	elseif kind == "item" then
		return { kind = "item", id = id }
	elseif kind == "macro" then
		local index = slotMacro(slot, id, sub)
		local name, icon, body
		if index then name, icon, body = GetMacroInfo(index) end
		if not name then return false end
		return { kind = "macro", name = name, icon = icon, body = clean(body), char = index > ACCOUNT_MAX }
	elseif kind == "flyout" or kind == "summonmount" or kind == "summonpet" then
		return { kind = kind, id = id }
	elseif kind == "equipmentset" then
		local name = type(id) == "string" and id or HB.EquipmentSetName(id)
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


-- ---------------------------------------------------------------- text
-- "HBK1,<count>" then records separated by "!", fields by ","; text fields are
-- percent-escaped (only letters, digits, _ and - stay), so the string has no spaces,
-- "|", "," or "!" of its own. Records: B,<bar> (a bar that is included; its slots with no
-- record are empty); S,<slot>,<kind>,<a>[,<b>]; X,<slot> (leave that slot alone);
-- K,<context>,<key>,<command>; M,<a|c>,<icon>,<name>,<body>.
local P = HB.Profiles
local esc, unesc = P.Escape, P.Unescape
local LIMIT = { name = 16, body = 255, text = 64, digits = 10 }   -- name in letters, the rest in bytes
local NAME_BYTES = 4 * LIMIT.name   -- a UTF-8 letter takes up to 4 bytes
local MAX = { bars = 15, keys = 1000, account = ACCOUNT_MAX, char = CHAR_MAX }
local KINDS = { spell = true, item = true, macro = true, flyout = true, summonmount = true, summonpet = true, equipmentset = true }

-- the longest each record can be once escaped (3 characters a byte), so the longest text
-- follows from the limits above
local function escaped(n) return 3 * n end
local LONGEST = {
	B = #"B," + 2,
	S = #"S,180,equipmentset," + math.max(escaped(NAME_BYTES) + 1 + escaped(LIMIT.body),
		LIMIT.digits + 1 + escaped(LIMIT.text)),
	K = #"K,99," + escaped(LIMIT.text) + 1 + escaped(LIMIT.text),
	M = #"M,a," + escaped(LIMIT.text) + 1 + escaped(NAME_BYTES) + 1 + escaped(LIMIT.body),
}
local MAX_TEXT = #"HBK1,99999" + MAX.bars * (LONGEST.B + 1) + MAX.bars * PER_BAR * (LONGEST.S + 1)
	+ MAX.keys * (LONGEST.K + 1) + (MAX.account + MAX.char) * (LONGEST.M + 1)
HB.Test.LoadoutMaxText = MAX_TEXT

local function int(s, lo, hi)
	if type(s) ~= "string" or not s:match("^%d+$") or #s > LIMIT.digits then return nil end
	local n = tonumber(s)
	if n < (lo or 0) or (hi and n > hi) then return nil end
	return n
end
local function txt(s, limit, optional)
	if type(s) ~= "string" or s:find("[^%w_%-%%]") then return nil end
	local v = unesc(s)
	if #v > limit or (v == "" and not optional) or v:find("%z") then return nil end
	return v
end

-- a macro name: at most LIMIT.name letters (UTF-8 continuation bytes are no letters)
local function macroName(s)
	local v = txt(s, NAME_BYTES)
	return v and #(v:gsub("[\128-\191]", "")) <= LIMIT.name and v or nil
end

-- a text field within its limit, else nil (a spell's name and a macro's icon are only
-- helps, so one too long is left out)
local function fits(s, limit) return type(s) == "string" and #s <= limit and s or nil end

local function slotRecord(slot, e)
	if e == false then return "X," .. slot end
	local k = e.kind
	if k == "spell" then return ("S,%d,spell,%d,%s"):format(slot, e.id, esc(fits(e.name, LIMIT.text) or "")) end
	if k == "macro" then return ("S,%d,macro,%s,%s"):format(slot, esc(e.name), esc(e.body or "")) end
	if k == "summonpet" or k == "equipmentset" then return ("S,%d,%s,%s"):format(slot, k, esc(k == "summonpet" and e.id or e.name)) end
	return ("S,%d,%s,%d"):format(slot, k, e.id)
end

-- one slot record's entry, or nil when it breaks the schema
local function readEntry(kind, a, b)
	if not KINDS[kind] then return nil end
	if kind == "spell" then
		local id, name = int(a, 1), txt(b or "", LIMIT.text, true)
		return id and name and { kind = kind, id = id, name = name ~= "" and name or nil }
	elseif kind == "macro" then
		local name, body = macroName(a), txt(b or "", LIMIT.body, true)
		return name and body and { kind = kind, name = name, body = clean(body) }
	elseif b ~= nil then
		return nil
	elseif kind == "summonpet" then
		local id = txt(a, LIMIT.text)
		return id and { kind = kind, id = id }
	elseif kind == "equipmentset" then
		local name = txt(a, LIMIT.text)
		return name and { kind = kind, name = name }
	end
	local id = int(a, 1)
	return id and { kind = kind, id = id }
end

-- the data a text holds, every record checked; nil and why when it is not one
function Loadout.Decode(text)
	if type(text) ~= "string" then return nil, "not a HaploBox bars text" end
	if #text > MAX_TEXT then return nil, "too long" end
	local recs = {}
	for r in text:gmatch("[^!]+") do recs[#recs + 1] = r end
	local count = int(recs[1] and recs[1]:match("^HBK1,(%d+)$"))
	if not count then return nil, "not a HaploBox bars text" end
	if count ~= #recs - 1 then return nil, "damaged" end
	local data, slots, seenKey = {}, {}, {}
	local pools = { a = 0, c = 0 }
	for i = 2, #recs do
		local f = {}
		for v in (recs[i] .. ","):gmatch("([^,]*),") do f[#f + 1] = v end
		local t = f[1]
		if t == "B" and #f == 2 then
			local bar = int(f[2], 1, MAX.bars)
			data.bars = data.bars or {}
			if not bar or data.bars[bar] then return nil, "damaged" end
			data.bars[bar] = {}
		elseif (t == "S" and (#f == 4 or #f == 5)) or (t == "X" and #f == 2) then
			local slot = int(f[2], 1, MAX.bars * PER_BAR)
			if not slot or slots[slot] ~= nil then return nil, "damaged" end
			local e = false
			if t == "S" then e = readEntry(f[3], f[4], f[5]) end
			if e == nil then return nil, "damaged" end
			slots[slot] = e
		elseif t == "K" and #f == 4 then
			local ctx, key, command = int(f[2], 1, 99), txt(f[3], LIMIT.text), txt(f[4], LIMIT.text)
			if not (ctx and key and command) or seenKey[ctx .. " " .. key] then return nil, "damaged" end
			seenKey[ctx .. " " .. key] = true
			data.bindings = data.bindings or {}
			if #data.bindings >= MAX.keys then return nil, "too many keys" end
			data.bindings[#data.bindings + 1] = { key = key, command = command, ctx = ctx }
		elseif t == "M" and #f == 5 and pools[f[2]] then
			local icon = int(f[3]) or txt(f[3], LIMIT.text)
			local name, body = macroName(f[4]), txt(f[5], LIMIT.body, true)
			if not (icon and name and body) then return nil, "damaged" end
			pools[f[2]] = pools[f[2]] + 1
			if pools.a > MAX.account or pools.c > MAX.char then return nil, "too many macros" end
			data.macros = data.macros or {}
			data.macros[#data.macros + 1] = { name = name, icon = icon, body = clean(body), char = f[2] == "c" }
		else
			return nil, "damaged"
		end
	end
	for slot, e in pairs(slots) do
		local bar = math.floor((slot - 1) / PER_BAR) + 1
		if not (data.bars and data.bars[bar]) then return nil, "damaged" end
		data.bars[bar][slot - (bar - 1) * PER_BAR] = e
	end
	if not (data.bars or data.bindings or data.macros) then return nil, "empty" end
	return data
end

-- the text for data (from Capture), and the keys left out (a key or command longer than
-- the text allows); nil and why when it would not read back
function Loadout.Encode(data)
	local recs, skipped = {}, {}
	local bars = {}
	for bar in pairs(data.bars or {}) do bars[#bars + 1] = bar end
	table.sort(bars)
	for _, bar in ipairs(bars) do
		recs[#recs + 1] = "B," .. bar
		for i = 1, PER_BAR do
			local e = data.bars[bar][i]
			if e ~= nil then recs[#recs + 1] = slotRecord((bar - 1) * PER_BAR + i, e) end
		end
	end
	for _, k in ipairs(data.bindings or {}) do
		if fits(k.key, LIMIT.text) and fits(k.command, LIMIT.text) then
			recs[#recs + 1] = ("K,%d,%s,%s"):format(k.ctx or 1, esc(k.key), esc(k.command))
		else
			skipped[#skipped + 1] = k.key
		end
	end
	for _, m in ipairs(data.macros or {}) do
		local icon = type(m.icon) == "number" and tostring(m.icon) or esc(fits(m.icon, LIMIT.text) or "134400")
		recs[#recs + 1] = ("M,%s,%s,%s,%s"):format(m.char and "c" or "a", icon, esc(m.name), esc(m.body or ""))
	end
	local text = "HBK1," .. #recs .. "!" .. table.concat(recs, "!")
	local ok, why = Loadout.Decode(text)
	if not ok then return nil, why end
	return text, skipped
end

-- ---------------------------------------------------------------- apply

local running = false
local importChanged   -- (report or nil): an import started (nil) or ended; set by the window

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
					backup.created[#backup.created + 1] = { name = m.name, body = clean(m.body), char = char }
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
	local report = newReport()
	local backup = { set = bindingSet(), slots = {}, keys = {}, created = {} }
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
	if #steps == 0 then HB.print("nothing to import") return false end
	running = true
	HaploBoxCharDB.loadoutBackup = backup   -- replaces the last import's only now there is work
	if importChanged then importChanged() end
	local n = 0
	local function finish()
		running = false
		summary(report, "import")
		if done then done(report) end
		if importChanged then importChanged(report) end
	end
	local function step()
		n = n + 1
		local s = steps[n]
		if not s then finish() return end
		local why = InCombatLockdown() and "combat" or nil
		if not why then
			local ok, res = pcall(s.run)
			if ok then why = res
			else
				HB.ReportError("loadout import", res)
				why = "an error"
			end
		end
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
	local b = HaploBoxCharDB.loadoutBackup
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
	HaploBoxCharDB.loadoutBackup = nil
	summary(report, "undone")
	return true
end

-- ---------------------------------------------------------------- window
-- One line of text (Export fills it; a text pasted in is read at once), a row with an
-- on/off switch per category (each bar, the keys, the account and the character macros)
-- showing what this toon has or what the pasted text holds, and Import and Undo.
local BAR_NAMES = { [1] = "Main bar", [3] = "Right bar", [4] = "Left bar", [5] = "Bottom right bar",
	[6] = "Bottom left bar", [13] = "Bar 5", [14] = "Bar 6", [15] = "Bar 7" }
local WIDTH, PAD, ROW_H = 420, 10, 22
local win
local view   -- { data, own = true when it is this toon's }

local function allCats()
	local bars = {}
	for bar = 1, MAX.bars do bars[bar] = true end
	return { bars = bars, bindings = true, accountMacros = true, charMacros = true }
end

-- the rows for data: { cat, bar, label }; this toon's bars only when they hold something
local function rowsFor(data, own)
	local rows = {}
	for bar = 1, MAX.bars do
		local slots = data.bars and data.bars[bar]
		if slots then
			local n = 0
			for _, e in pairs(slots) do if e then n = n + 1 end end
			if n > 0 or not own then
				rows[#rows + 1] = { cat = "bar", bar = bar, label = (BAR_NAMES[bar] or ("Page " .. bar)) .. ": " .. n .. " actions" }
			end
		end
	end
	if data.bindings and (#data.bindings > 0 or not own) then rows[#rows + 1] = { cat = "bindings", label = "Key bindings: " .. #data.bindings } end
	local a, c = 0, 0
	for _, m in ipairs(data.macros or {}) do if m.char then c = c + 1 else a = a + 1 end end
	if data.macros and (a > 0 or not own) then rows[#rows + 1] = { cat = "accountMacros", label = "Account macros: " .. a } end
	if data.macros and (c > 0 or not own) then rows[#rows + 1] = { cat = "charMacros", label = "Character macros: " .. c } end
	return rows
end

-- the categories whose switches are on
local function ticked()
	local cats = {}
	for _, r in ipairs(win.rows) do
		if r:IsShown() and r.toggle:GetChecked() then
			if r.info.cat == "bar" then
				cats.bars = cats.bars or {}
				cats.bars[r.info.bar] = true
			else
				cats[r.info.cat] = true
			end
		end
	end
	return cats
end

local function paintButtons()
	if not win then return end
	local busy = running or InCombatLockdown()
	win.import:SetEnabled(view ~= nil and not view.own and not busy and next(ticked()) ~= nil)
	win.export:SetEnabled(not busy)
	win.undo:SetEnabled(not busy and type(HaploBoxCharDB.loadoutBackup) == "table")
	local members = HB.TeamMembersInGroup("any")
	local names = {}
	for _, n in ipairs(members) do names[n] = HB.ShortName(n) end
	win.to.choices, win.to.choiceText = members, names
	if win.to.value and not names[win.to.value] then win.to:SetValue(nil) end
	if not win.to.value then win.to:SetText("send to ...") end
	win.send:SetEnabled(not busy and view ~= nil and view.own and win.to.value ~= nil and next(ticked()) ~= nil)
end

local function show(data, own)
	view = data and { data = data, own = own } or nil
	local rows = data and rowsFor(data, own) or {}
	for i, info in ipairs(rows) do
		local r = win.rows[i]
		if not r then
			r = CreateFrame("Frame", nil, win.content)
			r:SetSize(WIDTH - 2 * PAD - 12, ROW_H)
			r.toggle = HB.UI.Toggle(r)
			r.toggle:SetPoint("LEFT", 0, 0)
			r.toggle:HookScript("OnClick", function() paintButtons() end)
			r.label = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlight")
			r.label:SetPoint("LEFT", r.toggle, "RIGHT", 8, 0)
			r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
			win.rows[i] = r
		end
		r.info = info
		r.label:SetText(info.label)
		r.toggle:SetChecked(true)
		r:Show()
	end
	for i = #rows + 1, #win.rows do win.rows[i]:Hide() end
	win.content:SetHeight(math.max(1, #rows * ROW_H))
	paintButtons()
end

local function showOwn() show(Loadout.Capture(allCats()), true) end

local function say(text) win.msg:SetText(text or "") end

local function export()
	if not (view and view.own) then showOwn() end
	local text, why = Loadout.Encode(Loadout.Capture(ticked()))
	if not text then say("cannot export: " .. why) return end
	win.box:SetText(text)
	win.box:HighlightText()
	win.box:SetFocus()
	local skipped = why
	say("Copy it with Ctrl+C." .. (#skipped > 0 and (" Keys left out (too long): " .. table.concat(skipped, ", ")) or ""))
end

local function pasted(self, userInput)
	if not userInput then return end
	local text = self:GetText() or ""
	if text == "" then say("") showOwn() return end
	local data, why = Loadout.Decode(text)
	if not data then say("not imported: " .. why) show(nil) return end
	say("Pick what to take, then Import.")
	show(data, false)
end

local function import()
	if not (view and not view.own) or not next(ticked()) then return end
	local started = Loadout.Apply(view.data, ticked(), function(report)
		if report.stopped then
			say("Stopped (" .. report.stopped .. "); the chat lists what was not applied. Undo puts back what changed.")
		else
			say("Imported; the chat says what changed. Undo puts it back.")
		end
		paintButtons()
	end)
	if started then say("Importing; the chat says what changed. Undo puts it back.") end
	paintButtons()
end

-- ---------------------------------------------------------------- team send
-- The switched-on rows go to one team member in the group as the same text, by addon
-- whisper in pieces; the receiver is asked in a popup and imports on Accept, with the
-- usual backup and undo.
local SEND_PIECES = 400   -- about 95 000 characters: a bigger text goes by Export and paste
local SEEN = 8
-- the toon's own, in every profile: a profile switch must not take a text again or reuse an id
P.AccountKey("loadoutNewest")
P.AccountKey("loadoutLastId")
local seen = HB.SeenIds("loadoutNewest", SEEN)
local incoming = HB.NewAssembler({ pieces = SEND_PIECES, life = 900, keep = 4 })
local offer   -- the one waiting for Accept: { sender, id, data }
local offerAfterImport = false   -- Accept came while an import ran: ask again when it ends

local function sendTo(target)
	if not (target and HB.TeamMemberHere(target)) then say("pick a team member in the group") return end
	if not (view and view.own) then showOwn() end
	local text, why = Loadout.Encode(Loadout.Capture(ticked()))
	if not text then say("cannot send: " .. why) return end
	local id = math.max((tonumber(HB.db.loadoutLastId) or 0) + 1, HB.ServerTime())
	local head = "L|" .. id
	if not HB.SplitText(head, text, SEND_PIECES) then say("too big to send: use Export and paste it") return end
	HB.db.loadoutLastId = id
	local who = HB.ShortName(target)
	say("Sending to " .. who .. " ...")
	HB.SendText(target, head, text, function()
		local state = HB.TeamMemberHere(target) and "could not be sent" or "left the group, not sent"
		HB.print("bars, keys and macros to |cffffff00" .. who .. "|r: " .. state)
		if HB.db.loadoutLastId == id then say(who .. ": " .. state) end
	end, function()
		HB.print("bars, keys and macros sent to |cffffff00" .. who .. "|r; they are asked first")
		if HB.db.loadoutLastId == id then say("Sent to " .. who .. "; they are asked first.") end
	end, { limit = SEND_PIECES, paced = true, check = function() return HB.TeamMemberHere(target) end })
end

-- every category a text holds
local function catsOf(data)
	local cats = { bindings = data.bindings ~= nil }
	if data.bars then
		cats.bars = {}
		for bar in pairs(data.bars) do cats.bars[bar] = true end
	end
	for _, m in ipairs(data.macros or {}) do
		if m.char then cats.charMacros = true else cats.accountMacros = true end
	end
	return cats
end

local showOffer
local function dropOffer(data)
	if offer ~= data then return end   -- a popup for an older offer
	offer = nil
	HB.CancelAfterCombat("loadoutOffer")
end
local function acceptOffer(data)
	if not data or data ~= offer then return end
	if InCombatLockdown() then
		HB.AfterCombat("loadoutOffer", function() showOffer() end)
		HB.print("not in combat: the bars, keys and macros popup comes back after combat")
		return
	end
	if running then   -- kept: asked again once the import going on ends
		offerAfterImport = true
		HB.print("an import is still running: the bars, keys and macros popup comes back when it ends")
		return
	end
	offer = nil
	if not (HB.db.loadoutTakeSent and HB.FromTeamHere(data.sender)) then
		HB.print("bars, keys and macros from " .. HB.ShortName(data.sender) .. " not taken: no longer a team member here, or turned off")
		return
	end
	Loadout.Apply(data.data, catsOf(data.data))
end

function showOffer()
	local o = offer
	if not o then return end
	if InCombatLockdown() then HB.AfterCombat("loadoutOffer", function() showOffer() end) return end
	HB.CancelAfterCombat("loadoutOffer")
	local lines = {}
	for _, r in ipairs(rowsFor(o.data, false)) do lines[#lines + 1] = r.label end
	HB.UI.Ask({
		id = "HAPLOBOX_LOADOUT",
		text = HB.ShortName(o.sender) .. " sends bars, keys and macros:\n\n" .. table.concat(lines, "\n")
			.. "\n\nAccept replaces yours; Undo last import (/hb loadout undo) puts them back.",
		data = o,
		accept = acceptOffer,
		decline = dropOffer,
		dismiss = dropOffer,
	})
end

local function onPiece(sender, msg)
	local id, i, n, piece = msg:match("^L|(%d+)|(%d+)|(%d+)|(.*)$")
	id, i, n = tonumber(id), tonumber(i), tonumber(n)
	if not (id and i and n) or id > 9999999999 or n < 1 or n > SEND_PIECES or i < 1 or i > n then return end
	if seen.old(sender, id) then return end   -- old or seen: never again
	if not (HB.db.loadoutTakeSent and HB.FromTeamHere(sender)) then return end
	local text = incoming:Add(HB.Norm(sender) .. ":" .. id, i, n, piece)
	if not text then return end
	seen.remember(sender, id)
	local data, why = Loadout.Decode(text)
	if not data then
		HB.print("bars, keys and macros from " .. HB.ShortName(sender) .. " could not be read (" .. why .. "); nothing changed")
		return
	end
	offer = { sender = sender, id = id, data = data }   -- a newer one replaces a waiting one
	showOffer()
end

-- the window follows every import (pasted or received): buttons while it runs, then
-- Undo and this toon's counts; an offer accepted meanwhile is asked again
importChanged = function(report)
	if win then
		if report and view and view.own then showOwn() else paintButtons() end
	end
	if report and offerAfterImport then
		offerAfterImport = false
		showOffer()
	end
end

function HB.Test.LoadoutOffer() return offer end

local function build()
	win = HB.Unlock.Window("HaploBoxLoadoutWindow", { id = "loadout", title = "Bars, keys and macros",
		posKey = "loadoutPos", defaultPoint = { "CENTER", 0, 60 }, onShow = function()
			win.box:SetText("")
			say("Export copies the switched-on rows; paste a text to import it.")
			showOwn()
		end })
	win:SetSize(WIDTH, 446)
	win.box = HB.UI.Input(win, WIDTH - 2 * PAD, "Export fills this; paste one here to import")
	win.box:SetPoint("TOPLEFT", PAD, -32)
	win.box:HookScript("OnTextChanged", pasted)
	win.box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	local bw = (WIDTH - 2 * PAD - 16) / 3
	win.export = HB.UI.Button(win, "Export", bw, 22)
	win.export:SetPoint("TOPLEFT", PAD, -60)
	win.export:SetScript("OnClick", export)
	win.import = HB.UI.Button(win, "Import", bw, 22)
	win.import:SetPoint("LEFT", win.export, "RIGHT", 8, 0)
	win.import:SetScript("OnClick", import)
	win.undo = HB.UI.Button(win, "Undo last import", bw, 22)
	win.undo:SetPoint("LEFT", win.import, "RIGHT", 8, 0)
	win.undo:SetScript("OnClick", function()
		say(Loadout.Undo() and "Undone." or "Not all undone; the chat says why.")
		if view and view.own then showOwn() else paintButtons() end
	end)
	win.to = HB.UI.Dropdown(win, 2 * bw + 8, {}, {}, function(v) win.to:SetValue(v) paintButtons() end)
	win.to:SetPoint("TOPLEFT", PAD, -88)
	win.send = HB.UI.Button(win, "Send", bw, 22)
	win.send:SetPoint("LEFT", win.to, "RIGHT", 8, 0)
	win.send:SetScript("OnClick", function() sendTo(win.to.value) end)
	win.msg = win:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	win.msg:SetPoint("TOPLEFT", PAD, -116)
	win.msg:SetPoint("RIGHT", -PAD, 0)
	win.msg:SetJustifyH("LEFT")
	win.scroll = HB.UI.ScrollArea(win)
	win.scroll:SetPoint("TOPLEFT", PAD, -138)
	win.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, PAD)
	win.content = CreateFrame("Frame", nil, win.scroll)
	win.content:SetSize(WIDTH - 2 * PAD - 12, 1)
	win.scroll:SetScrollChild(win.content)
	win.rows = {}
end

-- /hb loadout and the settings button
function HB.ToggleLoadout()
	if not win then HB.print("Bars, keys and macros between toons is off (HaploBox options)") return end
	if win:IsShown() then win:Hide() else win:Show() end
end

HB.Test.LoadoutWindow = function() return win end

function M:OnEnable()
	HB.Test.Loadout = Loadout
	build()
	self:RegisterSlash("loadout", function(rest)
		if (rest or ""):match("^%s*undo%s*$") then Loadout.Undo() paintButtons() else HB.ToggleLoadout() end
	end, "[undo] - export or import bars, keys and macros; undo puts back what the last import replaced")
	self:RegisterComm("L", onPiece)
	self:RegisterEvent("GROUP_ROSTER_UPDATE", paintButtons)
	self:RegisterEvent("PLAYER_REGEN_DISABLED", paintButtons)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", paintButtons)
	self:RegisterCallback("ProfileChanged", function() HB.Unlock.PlaceWindow(win) end)
end
