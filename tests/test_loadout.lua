-- Bars, keys and macros read and written back, with a backup and an undo.

-- the game's slots, cursor, spellbook, macros and key bindings
local G
local function game()
	G = { actions = {}, known = {}, macros = { account = {}, char = {} }, binds = {}, set = 1, saves = {}, deleted = 0 }
	function GetActionInfo(s) local a = G.actions[s] if a then return a.kind, a.id end end
	function GetCursorInfo() return G.cursor and G.cursor.kind end
	function ClearCursor() G.cursor = nil end
	function PickupAction(s)
		if W.combat then error("PickupAction in combat") end
		G.cursor, G.actions[s] = G.actions[s], G.cursor   -- what was held goes into the slot
	end
	function PlaceAction(s)
		if W.combat then error("PlaceAction in combat") end
		G.actions[s], G.cursor = G.cursor, G.actions[s]
	end
	function FindBaseSpellByID(id) return (G.base or {})[id] or id end
	C_Spell.GetSpellName = function(id) return G.known[id] or (G.names or {})[id] end
	C_Spell.PickupSpell = function(v)
		for id, name in pairs(G.known) do
			if id == v or name == v then G.cursor = { kind = "spell", id = id } return end
		end
	end
	C_Item = C_Item or {}
	C_Item.PickupItem = function(id) G.cursor = { kind = "item", id = id } end
	-- macros: the game keeps each pool sorted by name; account 1-120, character 121-150
	local function sortPools()
		table.sort(G.macros.account, function(a, b) return a.name < b.name end)
		table.sort(G.macros.char, function(a, b) return a.name < b.name end)
	end
	local function macroAt(i)
		if i > 120 then return G.macros.char[i - 120] end
		return G.macros.account[i]
	end
	function GetNumMacros() return #G.macros.account, #G.macros.char end
	function GetMacroInfo(i) local m = macroAt(i) if m then return m.name, m.icon, m.body end end
	function CreateMacro(name, icon, body, char)
		local pool = char and G.macros.char or G.macros.account
		if #pool >= (char and 30 or 120) then error("macro pool full") end
		pool[#pool + 1] = { name = name, icon = icon, body = body }
		sortPools()
		for i, m in ipairs(pool) do if m.name == name and m.body == body then return i + (char and 120 or 0) end end
	end
	function DeleteMacro(i)
		if i > 120 then table.remove(G.macros.char, i - 120) else table.remove(G.macros.account, i) end
		G.deleted = G.deleted + 1
	end
	function PickupMacro(i) if macroAt(i) then G.cursor = { kind = "macro", id = i } end end
	G.sortPools = sortPools
	-- key bindings: G.binds[key] = command; the commands in G.commands
	G.commands = { "MOVEFORWARD", "JUMP", "ACTIONBUTTON1", "ACTIONBUTTON2", "TOGGLEBAG1" }
	function GetNumBindings() return #G.commands end
	-- binding contexts: G.binds is the default one (1), G.other[ctx] the others; G.ctxOf[command]
	G.other = {}
	local function bindsFor(ctx)
		if (ctx or 1) == 1 then return G.binds end
		G.other[ctx] = G.other[ctx] or {}
		return G.other[ctx]
	end
	C_KeyBindings = { GetBindingContextForAction = function(cmd) return (G.ctxOf or {})[cmd] or 1 end }
	function GetBinding(i)
		local cmd, keys = G.commands[i], {}
		for k, c in pairs(bindsFor(C_KeyBindings.GetBindingContextForAction(cmd))) do if c == cmd then keys[#keys + 1] = k end end
		table.sort(keys)
		return cmd, "category", unpack(keys)
	end
	function GetBindingAction(key, _, ctx) return bindsFor(ctx)[key] or "" end
	function SetBinding(key, cmd, ctx)
		if W.combat then error("SetBinding in combat") end
		if (G.refuse or {})[key] then return false end
		bindsFor(ctx)[key] = cmd
		return true
	end
	function SaveBindings(set) G.saves[#G.saves + 1] = set end
	function GetCurrentBindingSet() return G.set end
end

local function setup(db)
	game()
	db = db or {}
	if db.modules == nil then db.modules = { loadout = true } end
	login(db, standardTeam("Haplo"))
end

local function macro(name, body) return { name = name, icon = 1, body = body } end
-- keys for an import: { key = command } in one context
local function keys(map, ctx)
	local out = {}
	for k, c in pairs(map) do out[#out + 1] = { key = k, command = c, ctx = ctx } end
	return out
end
local function boundIn(d, key)
	for _, e in ipairs(d.bindings) do if e.key == key then return e.command end end
end
local ALL = { bars = { [1] = true, [2] = true }, bindings = true, accountMacros = true, charMacros = true }
local function run(data, cats)
	local report
	assert(HB.Loadout.Apply(data, cats or ALL, function(r) report = r end), "import did not start")
	advance(1)
	return report
end

test("switched off (the default): no engine, no command", function()
	game()
	login({ modules = {} }, standardTeam("Haplo"))
	eq(HB.Loadout, nil, "no engine")
end)

test("reads the bars, keys and macros: spells by base ID and name, macros by name and body", function()
	setup()
	G.known = { [100] = "Fireball" }
	G.base = { [101] = 100 }
	G.actions[1] = { kind = "spell", id = 101 }
	G.actions[2] = { kind = "item", id = 6948 }
	G.macros.account = { macro("Go", "/follow") }
	G.actions[13] = { kind = "macro", id = 1 }
	G.actions[3] = { kind = "petaction", id = 4 }
	G.binds = { W = "MOVEFORWARD", SPACE = "JUMP" }
	local d = HB.Loadout.Capture(ALL)
	eq(d.bars[1][1].id, 100, "the base spell")
	eq(d.bars[1][1].name, "Fireball", "and its name")
	eq(d.bars[1][2].kind, "item", "item")
	eq(d.bars[1][3], false, "a pet action is not taken, only marked to be left alone")
	eq(d.bars[2][1].name, "Go", "macro by name")
	eq(d.bars[2][1].body, "/follow", "and body")
	eq(boundIn(d, "W"), "MOVEFORWARD", "keys")
	eq(boundIn(d, "SPACE"), "JUMP", "keys")
	eq(#d.macros, 1, "account macro")
end)

test("writes the bars: a known spell placed, an unknown one reported and the slot left", function()
	setup()
	G.known = { [100] = "Fireball" }
	G.actions[2] = { kind = "item", id = 5 }
	local r = run({ bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" }, { kind = "spell", id = 999, name = "Pyroblast" } } } },
		{ bars = { [1] = true } })
	eq(G.actions[1].id, 100, "Fireball placed")
	eq(G.actions[2].id, 5, "the slot for the unknown spell kept its item")
	eq(r.missing[1], "2: Pyroblast", "reported")
	eq(G.cursor, nil, "nothing left on the cursor")
end)

test("a spell is found by name when its ID differs here", function()
	setup()
	G.known = { [200] = "Frostbolt" }
	run({ bars = { [1] = { { kind = "spell", id = 116, name = "Frostbolt" } } } }, { bars = { [1] = true } })
	eq(G.actions[1].id, 200, "by name")
end)

test("an empty slot in the export empties the slot; a slot it cannot put back is never touched", function()
	setup()
	G.known = { [100] = "Fireball" }
	G.actions[1] = { kind = "item", id = 5 }
	G.actions[2] = { kind = "petaction", id = 3 }
	G.actions[3] = { kind = "outfit", id = 9 }
	local r = run({ bars = { [1] = { [3] = { kind = "spell", id = 100, name = "Fireball" } } } }, { bars = { [1] = true } })
	eq(G.actions[1], nil, "emptied")
	eq(G.actions[2].kind, "petaction", "pet action kept against an empty")
	eq(G.actions[3].kind, "outfit", "outfit kept against a spell")
	eq(r.kept[1] .. "," .. r.kept[2], "2,3", "both reported")
end)

test("macros: missing ones made in their pool, found again after the game re-sorts them", function()
	setup()
	G.macros.account = { macro("Zed", "/z") }
	local data = { macros = { macro("Assist", "/assist Haplo") }, bars = { [1] = { { kind = "macro", name = "Assist", body = "/assist Haplo" } } } }
	data.macros[1].char = false
	run(data)
	eq(#G.macros.account, 2, "made")
	eq(G.macros.account[1].name, "Assist", "sorted first, Zed moved to 2")
	eq(G.actions[1].id, 1, "the slot holds the new macro, not Zed")
end)

test("a macro with the same body under another name is used, not made again", function()
	setup()
	G.macros.account = { macro("Follow", "/follow Haplo") }
	local data = { macros = { macro("F", "/follow Haplo") }, bars = { [1] = { { kind = "macro", name = "F", body = "/follow Haplo" } } } }
	local r = run(data)
	eq(#G.macros.account, 1, "none made")
	eq(r.macrosMade, 0, "none counted")
	eq(G.actions[1].id, 1, "the existing one placed")
end)

test("a full character pool falls back to the account pool; both full is reported", function()
	setup()
	for i = 1, 30 do G.macros.char[i] = macro("C" .. string.format("%02d", i), "/c" .. i) end
	local m = macro("Mine", "/mine")
	m.char = true
	run({ macros = { m } })
	eq(G.macros.account[1].name, "Mine", "in the account pool")
	for i = 2, 120 do G.macros.account[i] = macro("A" .. string.format("%03d", i), "/a" .. i) end
	local m2 = macro("More", "/more")
	m2.char = true
	local r = run({ macros = { m2 } })
	eq(r.macrosFull[1], "More", "no room reported")
end)

test("keys: set one by one and saved once to the binding set in use", function()
	setup()
	G.binds = { W = "MOVEFORWARD" }
	G.set = 2
	local r = run({ bindings = keys({ ["1"] = "ACTIONBUTTON1", ["2"] = "ACTIONBUTTON2", W = "MOVEFORWARD" }) }, { bindings = true })
	eq(G.binds["1"], "ACTIONBUTTON1", "set")
	eq(r.keys, 2, "two changed, one already so")
	eq(#G.saves, 1, "saved once")
	eq(G.saves[1], 2, "to the character set")
end)

test("undo puts back slots, keys and made macros exactly as before", function()
	setup()
	G.known = { [100] = "Fireball", [101] = "Frostbolt" }
	G.actions[1] = { kind = "spell", id = 101 }
	G.actions[3] = { kind = "item", id = 7 }
	G.binds = { Q = "JUMP", ["1"] = "TOGGLEBAG1" }
	G.macros.account = { macro("Zed", "/z") }
	local before = HB.Loadout.Capture(ALL)
	run({ macros = { macro("Assist", "/assist") },
		bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" }, { kind = "macro", name = "Assist", body = "/assist" } } },
		bindings = keys({ ["1"] = "ACTIONBUTTON1", Q = "MOVEFORWARD", E = "JUMP" }) })
	eq(G.actions[1].id, 100, "imported")
	eq(G.actions[3], nil, "slot 3 emptied")
	eq(G.actions[2].kind, "macro", "the made macro placed")
	eq(GetMacroInfo(G.actions[2].id), "Assist", "the right one")
	eq(HB.Loadout.Undo(), true, "undone")
	local after = HB.Loadout.Capture(ALL)
	eq(after.bars[1][1].id, 101, "Frostbolt back")
	eq(after.bars[1][2], nil, "slot 2 empty again")
	eq(after.bars[1][3].id, 7, "item back")
	eq(G.binds.Q, "JUMP", "Q back")
	eq(G.binds["1"], "TOGGLEBAG1", "1 back")
	eq(G.binds.E, nil, "E unbound again")
	eq(#G.macros.account, 1, "made macro deleted")
	eq(G.macros.account[1].name, "Zed", "Zed kept")
	eq(#before.macros, #after.macros, "same macros")
	eq(HB.Loadout.Undo(), false, "nothing left to undo")
end)

test("nothing starts in combat; combat during an import stops it and reports what is left", function()
	setup()
	G.known = { [100] = "Fireball" }
	W.combat = true
	eq(HB.Loadout.Apply({ bars = { [1] = {} } }, { bars = { [1] = true } }), false, "refused")
	W.combat = false
	local report
	HB.Loadout.Apply({ bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" } }, [2] = { { kind = "spell", id = 100, name = "Fireball" } } },
		bindings = keys({ ["1"] = "ACTIONBUTTON1" }) }, ALL, function(r) report = r end)
	eq(G.actions[1].id, 100, "the first bar went in at once")
	W.combat = true
	advance(1)
	eq(report.stopped, "combat", "stopped")
	eq(table.concat(report.left, ","), "bar 2,keys", "what was not applied")
	eq(G.actions[13], nil, "bar 2 untouched")
	eq(G.binds["1"], nil, "keys untouched")
	eq(HB.Loadout.Undo(), false, "no undo in combat")
	W.combat = false
	eq(HB.Loadout.Undo(), true, "undo after combat")
	eq(G.actions[1], nil, "the first bar put back")
end)

test("the binding set changing mid-import stops the keys; undo waits for the import's set", function()
	setup()
	G.binds = { Q = "JUMP" }
	local report
	HB.Loadout.Apply({ macros = { macro("A", "/a") }, bindings = keys({ Q = "MOVEFORWARD" }) }, ALL, function(r) report = r end)
	G.set = 2
	advance(1)
	eq(report.stopped, "the binding set changed", "stopped")
	eq(G.binds.Q, "JUMP", "keys not written")
	eq(#G.saves, 0, "nothing saved")
	eq(HB.Loadout.Undo(), false, "undo refused on the other set")
	eq(#G.macros.account, 1, "and nothing undone")
	G.set = 1
	eq(HB.Loadout.Undo(), true, "undo after switching back")
	eq(#G.macros.account, 0, "made macro gone")
end)

test("undo from the slash command; the backup is kept per character", function()
	setup()
	G.known = { [100] = "Fireball" }
	run({ bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" } } } }, { bars = { [1] = true } })
	eq(type(HaploBoxCharDB.loadoutBackup), "table", "backup kept")
	SlashCmdList.HAPLOBOX("loadout undo")
	eq(G.actions[1], nil, "undone")
	eq(HaploBoxCharDB.loadoutBackup, nil, "backup used up")
end)

test("a slot the source could not read is left on the receiver; a real empty still empties", function()
	setup()
	G.actions[1] = { kind = "outfit", id = 9 }
	local d = HB.Loadout.Capture({ bars = { [1] = true } })
	G.actions[1] = { kind = "item", id = 5 }
	G.actions[2] = { kind = "item", id = 6 }
	run(d, { bars = { [1] = true } })
	eq(G.actions[1].id, 5, "the receiver's item stays")
	eq(G.actions[2], nil, "the empty source slot empties")
end)

test("undo keeps what it cannot put back yet, and its made macros, for another undo", function()
	setup()
	G.known = { [100] = "Fireball", [101] = "Frostbolt" }
	G.actions[1] = { kind = "spell", id = 101 }
	run({ macros = { macro("Made", "/m") }, bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" } } } })
	G.known[101] = nil
	eq(HB.Loadout.Undo(), false, "partly undone")
	eq(G.actions[1].id, 100, "Fireball stays for now")
	eq(type(HaploBoxCharDB.loadoutBackup), "table", "backup kept")
	eq(#G.macros.account, 1, "the made macro waits")
	G.known[101] = "Frostbolt"
	eq(HB.Loadout.Undo(), true, "undone once Frostbolt is known again")
	eq(G.actions[1].id, 101, "Frostbolt back")
	eq(#G.macros.account, 0, "made macro gone now")
end)

test("undo deletes only the macro it made: same name, body and pool", function()
	setup()
	run({ macros = { macro("Made", "/wave") } })
	G.macros.account = { macro("Unrelated", "/wave") }
	eq(HB.Loadout.Undo(), true, "undone")
	eq(#G.macros.account, 1, "the other macro with the same body is kept")
	run({ macros = { macro("Twin", "/t") } })
	G.macros.account[#G.macros.account + 1] = macro("Twin", "/t")
	G.sortPools()
	HB.Loadout.Undo()
	eq(#G.macros.account, 3, "two alike: neither deleted")
end)

test("a key the game refuses is not counted or saved, and undo keeps a refused key for later", function()
	setup()
	G.binds = { Q = "JUMP" }
	G.refuse = { Q = true }
	local r = run({ bindings = keys({ Q = "MOVEFORWARD", E = "JUMP" }) }, { bindings = true })
	eq(r.keys, 1, "only E counted")
	eq(r.refused[1], "Q", "Q reported")
	eq(G.binds.Q, "JUMP", "Q unchanged")
	eq(#G.saves, 1, "saved for E")
	G.refuse = { E = true }
	eq(HB.Loadout.Undo(), false, "E refused on undo")
	eq(#G.saves, 1, "nothing saved")
	eq(type(HaploBoxCharDB.loadoutBackup), "table", "backup kept")
	G.refuse = nil
	eq(HB.Loadout.Undo(), true, "undone later")
	eq(G.binds.E, nil, "E unbound again")
	G.refuse = { Q = true }
	local r2 = run({ bindings = keys({ Q = "MOVEFORWARD" }) }, { bindings = true })
	eq(r2.keys, 0, "nothing counted")
	eq(#G.saves, 2, "nothing saved when every key was refused")
end)

test("emptying a slot with something on the cursor empties it, on import and on undo", function()
	setup()
	G.actions[1] = { kind = "item", id = 5 }
	G.cursor = { kind = "item", id = 6 }
	run({ bars = { [1] = {} } }, { bars = { [1] = true } })
	eq(G.actions[1], nil, "import: emptied, not swapped")
	G.known = { [100] = "Fireball" }
	run({ bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" } } } }, { bars = { [1] = true } })
	G.cursor = { kind = "item", id = 6 }
	eq(HB.Loadout.Undo(), true, "undone")
	eq(G.actions[1], nil, "undo: emptied again, not swapped")
end)

test("undo puts back the macro from its own pool when both pools hold one alike", function()
	setup()
	G.known = { [100] = "Fireball" }
	G.macros.account = { macro("Twin", "/t") }
	G.macros.char = { macro("Twin", "/t") }
	G.actions[1] = { kind = "macro", id = 121 }
	run({ bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" } } } }, { bars = { [1] = true } })
	eq(HB.Loadout.Undo(), true, "undone")
	eq(G.actions[1].id, 121, "the character macro, not the account one")
end)

test("keys keep their binding context: the same key in another context is left alone", function()
	setup()
	G.ctxOf = { ACTIONBUTTON1 = 2 }
	G.binds = { ["1"] = "TOGGLEBAG1" }
	local d = HB.Loadout.Capture({ bindings = true })
	eq(#d.bindings, 1, "one key read")
	run({ bindings = keys({ ["1"] = "ACTIONBUTTON1" }, 2) }, { bindings = true })
	eq(G.other[2]["1"], "ACTIONBUTTON1", "set in its context")
	eq(G.binds["1"], "TOGGLEBAG1", "the default context untouched")
	eq(HB.Loadout.Undo(), true, "undone")
	eq(G.other[2]["1"], nil, "unbound again in its context")
	eq(G.binds["1"], "TOGGLEBAG1", "the default context still untouched")
end)
