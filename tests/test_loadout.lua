-- Bars, keys and macros read and written back, with a backup and an undo.

-- the game's slots, cursor, spellbook, macros and key bindings
local G
local function game()
	G = { actions = {}, known = {}, macros = { account = {}, char = {} }, binds = {}, set = 1, saves = {}, deleted = 0 }
	-- a macro showing a spell or item: kind "macro", that spell or item's ID and sub "spell"
	-- or "item"; the macro is then known only by the button's text (its name)
	function GetActionInfo(s) local a = G.actions[s] if a then return a.kind, a.id, a.sub end end
	C_ActionBar.GetActionText = function(s) local a = G.actions[s] return a and a.text end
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
	assert(HB.Test.Loadout.Apply(data, cats or ALL, function(r) report = r end), "import did not start")
	advance(1)
	return report
end

test("switched off (the default): no engine, no command", function()
	game()
	login({ modules = {} }, standardTeam("Haplo"))
	eq(HB.Test.Loadout, nil, "no engine")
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
	local d = HB.Test.Loadout.Capture(ALL)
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

test("a macro that shows a spell is read by the button's name; two macros of that name are not guessed", function()
	setup()
	G.macros.account = { macro("Shoot", "/cast Shoot"), macro("Zed", "/z") }
	G.actions[1] = { kind = "macro", id = 5019, sub = "spell", text = "Shoot" }
	local d = HB.Test.Loadout.Capture(ALL)
	eq(d.bars[1][1].name, "Shoot", "the macro by its name, not macro 5019")
	eq(d.bars[1][1].body, "/cast Shoot", "and its body")
	eq(d.bars[1][1].char, false, "from the account pool")
	G.macros.char = { macro("Shoot", "/cast Shoot") }
	d = HB.Test.Loadout.Capture(ALL)
	eq(d.bars[1][1], false, "two of that name: left alone, not guessed")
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
	local before = HB.Test.Loadout.Capture(ALL)
	run({ macros = { macro("Assist", "/assist") },
		bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" }, { kind = "macro", name = "Assist", body = "/assist" } } },
		bindings = keys({ ["1"] = "ACTIONBUTTON1", Q = "MOVEFORWARD", E = "JUMP" }) })
	eq(G.actions[1].id, 100, "imported")
	eq(G.actions[3], nil, "slot 3 emptied")
	eq(G.actions[2].kind, "macro", "the made macro placed")
	eq(GetMacroInfo(G.actions[2].id), "Assist", "the right one")
	eq(HB.Test.Loadout.Undo(), true, "undone")
	local after = HB.Test.Loadout.Capture(ALL)
	eq(after.bars[1][1].id, 101, "Frostbolt back")
	eq(after.bars[1][2], nil, "slot 2 empty again")
	eq(after.bars[1][3].id, 7, "item back")
	eq(G.binds.Q, "JUMP", "Q back")
	eq(G.binds["1"], "TOGGLEBAG1", "1 back")
	eq(G.binds.E, nil, "E unbound again")
	eq(#G.macros.account, 1, "made macro deleted")
	eq(G.macros.account[1].name, "Zed", "Zed kept")
	eq(#before.macros, #after.macros, "same macros")
	eq(HB.Test.Loadout.Undo(), false, "nothing left to undo")
end)

test("nothing starts in combat; combat during an import stops it and reports what is left", function()
	setup()
	G.known = { [100] = "Fireball" }
	W.combat = true
	eq(HB.Test.Loadout.Apply({ bars = { [1] = {} } }, { bars = { [1] = true } }), false, "refused")
	W.combat = false
	local report
	HB.Test.Loadout.Apply({ bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" } }, [2] = { { kind = "spell", id = 100, name = "Fireball" } } },
		bindings = keys({ ["1"] = "ACTIONBUTTON1" }) }, ALL, function(r) report = r end)
	eq(G.actions[1].id, 100, "the first bar went in at once")
	W.combat = true
	advance(1)
	eq(report.stopped, "combat", "stopped")
	eq(table.concat(report.left, ","), "bar 2,keys", "what was not applied")
	eq(G.actions[13], nil, "bar 2 untouched")
	eq(G.binds["1"], nil, "keys untouched")
	eq(HB.Test.Loadout.Undo(), false, "no undo in combat")
	W.combat = false
	eq(HB.Test.Loadout.Undo(), true, "undo after combat")
	eq(G.actions[1], nil, "the first bar put back")
end)

test("an error inside an import step stops it, is reported, and leaves import and undo usable", function()
	setup()
	G.known = { [100] = "Fireball" }
	local place = PlaceAction
	PlaceAction = function() error("the game refused") end
	local report
	eq(HB.Test.Loadout.Apply({ bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" } } } }, { bars = { [1] = true } },
		function(r) report = r end), true, "started")
	pcall(advance, 1)   -- without the fix the error escapes the timer
	PlaceAction = place
	eq(report and report.stopped ~= nil, true, "stopped, with a report")
	eq(#W.reported, 1, "the error reached the error handler")
	W.reported = {}
	eq(HB.Test.Loadout.Undo(), true, "undo is not refused as still running")
	eq(run({ bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" } } } }, { bars = { [1] = true } }).stopped, nil, "a new import runs")
	eq(G.actions[1].id, 100, "and places")
end)

test("the binding set changing mid-import stops the keys; undo waits for the import's set", function()
	setup()
	G.binds = { Q = "JUMP" }
	local report
	HB.Test.Loadout.Apply({ macros = { macro("A", "/a") }, bindings = keys({ Q = "MOVEFORWARD" }) }, ALL, function(r) report = r end)
	G.set = 2
	advance(1)
	eq(report.stopped, "the binding set changed", "stopped")
	eq(G.binds.Q, "JUMP", "keys not written")
	eq(#G.saves, 0, "nothing saved")
	eq(HB.Test.Loadout.Undo(), false, "undo refused on the other set")
	eq(#G.macros.account, 1, "and nothing undone")
	G.set = 1
	eq(HB.Test.Loadout.Undo(), true, "undo after switching back")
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
	local d = HB.Test.Loadout.Capture({ bars = { [1] = true } })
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
	eq(HB.Test.Loadout.Undo(), false, "partly undone")
	eq(G.actions[1].id, 100, "Fireball stays for now")
	eq(type(HaploBoxCharDB.loadoutBackup), "table", "backup kept")
	eq(#G.macros.account, 1, "the made macro waits")
	G.known[101] = "Frostbolt"
	eq(HB.Test.Loadout.Undo(), true, "undone once Frostbolt is known again")
	eq(G.actions[1].id, 101, "Frostbolt back")
	eq(#G.macros.account, 0, "made macro gone now")
end)

test("undo deletes only the macro it made: same name, body and pool", function()
	setup()
	run({ macros = { macro("Made", "/wave") } })
	G.macros.account = { macro("Unrelated", "/wave") }
	eq(HB.Test.Loadout.Undo(), true, "undone")
	eq(#G.macros.account, 1, "the other macro with the same body is kept")
	run({ macros = { macro("Twin", "/t") } })
	G.macros.account[#G.macros.account + 1] = macro("Twin", "/t")
	G.sortPools()
	HB.Test.Loadout.Undo()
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
	eq(HB.Test.Loadout.Undo(), false, "E refused on undo")
	eq(#G.saves, 1, "nothing saved")
	eq(type(HaploBoxCharDB.loadoutBackup), "table", "backup kept")
	G.refuse = nil
	eq(HB.Test.Loadout.Undo(), true, "undone later")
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
	eq(HB.Test.Loadout.Undo(), true, "undone")
	eq(G.actions[1], nil, "undo: emptied again, not swapped")
end)

test("undo puts back the macro from its own pool when both pools hold one alike", function()
	setup()
	G.known = { [100] = "Fireball" }
	G.macros.account = { macro("Twin", "/t") }
	G.macros.char = { macro("Twin", "/t") }
	G.actions[1] = { kind = "macro", id = 121 }
	run({ bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" } } } }, { bars = { [1] = true } })
	eq(HB.Test.Loadout.Undo(), true, "undone")
	eq(G.actions[1].id, 121, "the character macro, not the account one")
end)

test("keys keep their binding context: the same key in another context is left alone", function()
	setup()
	G.ctxOf = { ACTIONBUTTON1 = 2 }
	G.binds = { ["1"] = "TOGGLEBAG1" }
	local d = HB.Test.Loadout.Capture({ bindings = true })
	eq(#d.bindings, 1, "one key read")
	run({ bindings = keys({ ["1"] = "ACTIONBUTTON1" }, 2) }, { bindings = true })
	eq(G.other[2]["1"], "ACTIONBUTTON1", "set in its context")
	eq(G.binds["1"], "TOGGLEBAG1", "the default context untouched")
	eq(HB.Test.Loadout.Undo(), true, "undone")
	eq(G.other[2]["1"], nil, "unbound again in its context")
	eq(G.binds["1"], "TOGGLEBAG1", "the default context still untouched")
end)

-- ---------------------------------------------------------------- text and window

local function fill()
	G.known = { [100] = "Fireball", [101] = "Frost Nova" }
	G.actions[1] = { kind = "spell", id = 100 }
	G.actions[2] = { kind = "item", id = 6948 }
	G.actions[3] = { kind = "petaction", id = 1 }
	G.actions[4] = { kind = "flyout", id = 9 }
	G.actions[5] = { kind = "summonmount", id = 77 }
	G.actions[6] = { kind = "summonpet", id = "BattlePet-0-0000AB" }
	G.macros.account = { macro("Go, now!", "/follow Haplo\n/say hi|r 100%") }
	G.macros.char = { macro("Mine", "/cast Frost Nova") }
	G.actions[13] = { kind = "macro", id = 1 }
	G.actions[14] = { kind = "macro", id = 121 }
	G.binds = { W = "MOVEFORWARD", ["SHIFT-1"] = "ACTIONBUTTON1" }
end

test("the text reads back exactly what was exported, every kind and odd characters too", function()
	setup()
	fill()
	local d = HB.Test.Loadout.Capture(ALL)
	local text = assert(HB.Test.Loadout.Encode(d))
	assert(not text:find("[ |\n]"), "no spaces, bars or new lines")
	local back = assert(HB.Test.Loadout.Decode(text))
	eq(back.bars[1][1].name, "Fireball", "spell")
	eq(back.bars[1][3], false, "the pet action marked to be left alone")
	eq(back.bars[1][6].id, "BattlePet-0-0000AB", "pet guid")
	eq(back.bars[2][1].name, "Go, now!", "macro name with , and !")
	eq(back.bars[2][1].body, "/follow Haplo\n/say hi|r 100%", "macro body")
	eq(back.bars[1][7], nil, "an empty slot stays empty")
	eq(#back.bindings, 2, "keys")
	eq(#back.macros, 2, "macros")
	eq(back.macros[2].char, true, "the character pool")
	eq(HB.Test.Loadout.Encode(back), text, "the same text again")
end)

test("a macro name of 16 letters outside ASCII exports and reads back", function()
	setup()
	local name = ("é"):rep(16)   -- 16 letters, 32 bytes
	G.macros.account[1] = macro(name, "/say hi")
	G.actions[1] = { kind = "macro", id = 1 }
	local text = assert(HB.Test.Loadout.Encode(HB.Test.Loadout.Capture({ bars = { [1] = true }, accountMacros = true })))
	local back = assert(HB.Test.Loadout.Decode(text), "read back")
	eq(back.macros[1].name, name, "the name")
end)

test("a big export (every macro, every slot a macro) goes through the edit box and reads back", function()
	setup()
	local body = ("/"):rep(255)
	for i = 1, 120 do G.macros.account[i] = macro(string.format("A%03d", i), body:sub(1, 254) .. string.char(65 + i % 26)) end
	for i = 1, 30 do G.macros.char[i] = macro(string.format("C%03d", i), body:sub(1, 254) .. string.char(97 + i % 26)) end
	for s = 1, 180 do G.actions[s] = { kind = "macro", id = (s - 1) % 120 + 1 } end
	local bars = {}
	for b = 1, 15 do bars[b] = true end
	local text = assert(HB.Test.Loadout.Encode(HB.Test.Loadout.Capture({ bars = bars, accountMacros = true, charMacros = true })))
	assert(#text > 60000, "well over 60 000 characters: " .. #text)
	assert(#text <= HB.Test.LoadoutMaxText, "within the limit")
	local box = CreateFrame("EditBox")
	box:SetText(text)
	local back = assert(HB.Test.Loadout.Decode(box:GetText()))
	eq(#back.macros, 150, "every macro")
	eq(back.bars[15][12].body, select(3, GetMacroInfo(60)), "the last slot's macro")
end)

test("the length limit: one character over is refused, at the limit it is read", function()
	setup()
	local max = HB.Test.LoadoutMaxText
	local over = "HBK1,1!X,1" .. ("!"):rep(max + 1 - #"HBK1,1!X,1")
	eq(select(2, HB.Test.Loadout.Decode(over)), "too long", "over")
	local at = over:sub(1, max)
	eq(select(2, HB.Test.Loadout.Decode(at)), "damaged", "at the limit: read, then found damaged (no bar for the slot)")
end)

test("the schema refuses a damaged text", function()
	setup()
	local bad = {
		"hello", "HBK1,2!B,1", "HBK1,1!S,1,spell,100,Fire", "HBK1,2!B,1!S,13,item,5", "HBK1,3!B,1!X,1!X,1",
		"HBK1,2!B,1!S,1,talent,5", "HBK1,2!B,1!S,1,item,abc", "HBK1,1!M,a,1,ABCDEFGHIJKLMNOPQ,x",
		"HBK1,1!M,x,1,A,x", "HBK1,2!K,1,W,JUMP!K,1,W,MOVEFORWARD", "HBK1,1!K,1,W W,JUMP", "HBK1,1!B,16",
		"HBK1,2!B,1!S,1,item,5,6",
	}
	for _, t in ipairs(bad) do eq(HB.Test.Loadout.Decode(t), nil, t) end
	local many = { "HBK1,31" }
	for i = 1, 31 do many[#many + 1] = "M,c,1,M" .. i .. ",x" end
	eq(select(2, HB.Test.Loadout.Decode(table.concat(many, "!"))), "too many macros", "31 character macros")
	assert(HB.Test.Loadout.Decode("HBK1,2!B,1!S,1,item,5"), "a good one")
end)

test("export leaves out a key too long for the text and says so; a long spell name is dropped", function()
	setup()
	G.known = { [100] = ("x"):rep(70) }
	G.actions[1] = { kind = "spell", id = 100 }
	G.commands[#G.commands + 1] = ("C"):rep(70)
	G.binds = { W = "MOVEFORWARD", Q = ("C"):rep(70) }
	local text, skipped = HB.Test.Loadout.Encode(HB.Test.Loadout.Capture(ALL))
	assert(text, "exported")
	eq(#skipped, 1, "one key left out")
	eq(skipped[1], "Q", "Q")
	local back = HB.Test.Loadout.Decode(text)
	eq(back.bars[1][1].id, 100, "the spell by ID")
	eq(back.bars[1][1].name, nil, "without its name")
end)

local function win() return HB.Test.LoadoutWindow() end
local function rowsText()
	local out = {}
	for _, r in ipairs(win().rows) do if r:IsShown() then out[#out + 1] = r.label.text end end
	return table.concat(out, "; ")
end
local function rowFor(start)
	for _, r in ipairs(win().rows) do if r:IsShown() and r.label.text:find(start, 1, true) == 1 then return r end end
end
local function paste(text)
	win().box:SetText(text)
	for _, fn in ipairs(win().box.hooks.OnTextChanged) do fn(win().box, true) end
end
-- /hb loadout, then the window's OnShow as the game runs it
local function open()
	SlashCmdList.HAPLOBOX("loadout")
	win().scripts.OnShow(win())
end

test("the window: this toon's rows, export of the switched-on ones", function()
	setup()
	fill()
	open()
	eq(win().shown, true, "opened")
	eq(rowsText(), "Main bar: 5 actions; Page 2: 2 actions; Key bindings: 2; Account macros: 1; Character macros: 1", "rows")
	eq(win().import:IsEnabled(), false, "nothing to import yet")
	rowFor("Page 2").toggle:SetChecked(false)
	rowFor("Key bindings").toggle:SetChecked(false)
	win().export.scripts.OnClick(win().export)
	local back = HB.Test.Loadout.Decode(win().box:GetText())
	assert(back.bars[1], "main bar exported")
	eq(back.bars[2], nil, "page 2 left out")
	eq(back.bindings, nil, "keys left out")
	eq(#back.macros, 2, "macros in")
	SlashCmdList.HAPLOBOX("loadout")
	eq(win().shown, false, "closed again")
end)

test("the window: a pasted text shows its rows; Import takes only the switched-on ones", function()
	setup()
	G.known = { [100] = "Fireball" }
	local text = HB.Test.Loadout.Encode({ bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" } }, [6] = {} },
		bindings = keys({ ["1"] = "ACTIONBUTTON1" }) })
	G.actions[61] = { kind = "item", id = 5 }
	open()
	paste(text)
	eq(rowsText(), "Main bar: 1 actions; Bottom left bar: 0 actions; Key bindings: 1", "the text's rows, an empty bar too")
	eq(win().import:IsEnabled(), true, "Import ready")
	rowFor("Key bindings").toggle:SetChecked(false)
	rowFor("Bottom left").toggle:SetChecked(false)
	win().import.scripts.OnClick(win().import)
	advance(1)
	eq(G.actions[1].id, 100, "the main bar taken")
	eq(G.actions[61].id, 5, "the switched-off empty bar did not clear")
	eq(G.binds["1"], nil, "keys not taken")
	eq(win().msg.text, "Imported; the chat says what changed. Undo puts it back.", "says it is done")
	eq(win().undo:IsEnabled(), true, "undo ready")
	win().undo.scripts.OnClick(win().undo)
	eq(G.actions[1], nil, "undone")
	eq(win().msg.text, "Undone.", "and says so")
	paste("HBK1,9!nonsense")
	eq(win().msg.text, "not imported: damaged", "a bad text says why")
	eq(win().import:IsEnabled(), false, "and cannot be imported")
	paste("")
	eq(rowsText():find("Main bar", 1, true), nil, "cleared: this toon's rows again (nothing on its bars now)")
end)

test("the window's buttons wait in combat", function()
	setup()
	G.known = { [100] = "Fireball" }
	open()
	paste(HB.Test.Loadout.Encode({ bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" } } } }))
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	eq(win().import:IsEnabled(), false, "Import waits")
	eq(win().export:IsEnabled(), false, "Export waits")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(win().import:IsEnabled(), true, "back after combat")
	paste(HB.Test.Loadout.Encode({ bars = { [1] = { { kind = "spell", id = 100, name = "Fireball" } }, [2] = {} } }))
	win().import.scripts.OnClick(win().import)
	W.combat = true
	advance(1)
	eq(win().msg.text, "Stopped (combat); the chat lists what was not applied. Undo puts back what changed.", "a stop says so")
	W.combat = false
end)

test("the window moves like the other HaploBox windows and keeps its place in the layout", function()
	setup()
	open()
	checkWindowDrag(win(), "loadoutPos")
end)

local function untick(start)
	local r = rowFor(start)
	r.toggle:SetChecked(false)
	for _, fn in ipairs(r.toggle.hooks.OnClick) do fn(r.toggle) end
end

test("Import waits until a row is on; an import of nothing keeps the last backup", function()
	setup()
	G.actions[1] = { kind = "item", id = 5 }
	open()
	paste(HB.Test.Loadout.Encode({ bars = { [1] = {} } }))
	win().import.scripts.OnClick(win().import)
	advance(1)
	eq(G.actions[1], nil, "the empty bar cleared the item")
	paste(HB.Test.Loadout.Encode({ bars = { [1] = {} } }))
	untick("Main bar")
	eq(win().import:IsEnabled(), false, "nothing switched on: Import waits")
	win().import.scripts.OnClick(win().import)
	eq(HB.Test.Loadout.Apply({ bars = { [1] = {} } }, {}), false, "the engine refuses an import of nothing too")
	eq(HB.Test.Loadout.Undo(), true, "the earlier import's backup still works")
	eq(G.actions[1].id, 5, "the item back")
end)

test("a pasted macro body with carriage returns is made and undone like any other; a NUL is refused", function()
	setup()
	open()
	paste("HBK1,1!M,a,1,Go,%2Fwave%0D%0A%2Fsay%20Hi")
	win().import.scripts.OnClick(win().import)
	advance(1)
	eq(#G.macros.account, 1, "made")
	eq(G.macros.account[1].body, "/wave\n/say Hi", "without the carriage return")
	eq(HB.Test.Loadout.Undo(), true, "undone")
	eq(#G.macros.account, 0, "and gone")
	eq(HB.Test.Loadout.Decode("HBK1,1!M,a,1,Go,%2Fwave%00x"), nil, "a NUL in a body")
	eq(HB.Test.Loadout.Decode("HBK1,2!B,1!S,1,macro,Go,%2Fa%00"), nil, "a NUL in a slot's macro")
end)

-- ---------------------------------------------------------------- team send

local function sendsTo(to)
	local out = {}
	for _, s in ipairs(sentMatching("^L|")) do
		if s.channel == "WHISPER" and s.target == to then out[#out + 1] = s.msg end
	end
	return out
end

-- Haplo sends his main bar and keys to Elya; returns the messages
local function haploSends(prep)
	game()
	W.me = "Haplo"
	party("Elya", "Nyra")
	login({ modules = { loadout = true } }, standardTeam("Haplo"))
	G.known = { [100] = "Fireball" }
	G.actions[1] = { kind = "spell", id = 100 }
	G.binds = { Q = "JUMP" }
	if prep then prep() end
	open()
	win().to.scripts.OnClick(win().to)
	win().to:SetValue("Elya")
	win().send.scripts.OnClick(win().send)
	advance(60)
	return sendsTo("Elya")
end

local function asElya(db)
	game()
	W.me = "Elya"
	party("Haplo", "Nyra")
	db = db or {}
	db.modules = db.modules or { loadout = true }
	login(db, standardTeam("Haplo"))
	G.known = { [100] = "Fireball" }
end

local function deliver(msgs, from, channel)
	for _, m in ipairs(msgs) do addon(from or "Haplo", m, channel or "WHISPER") end
end

local function crafted(id, text)
	local out = {}
	local pieces = HB.SplitText("L|" .. id, text, 400)
	for i, p in ipairs(pieces) do out[i] = "L|" .. id .. "|" .. i .. "|" .. #pieces .. "|" .. p end
	return out
end

test("send: the switched-on rows go to the chosen team member in pieces; the chat says when", function()
	local got = haploSends()
	assert(#got > 0, "sent to Elya")
	eq(#sendsTo("Nyra"), 0, "not to Nyra")
	eq(printedMatching("sent to"), 1, "the chat says it went")
end)

test("receive: a popup first; Accept imports with the usual undo", function()
	local got = haploSends()
	asElya()
	G.binds = { Q = "TOGGLEBAG1" }
	deliver(got)
	assert(W.popup and W.popup.text:find("Haplo sends bars, keys and macros", 1, true), "asks first")
	assert(W.popup.text:find("Main bar: 1 actions", 1, true), "names what comes")
	assert(W.popup.text:find("Key bindings: 1", 1, true), "and the keys")
	eq(G.actions[1], nil, "nothing before Accept")
	clickPopup(1)
	advance(1)
	eq(G.actions[1].id, 100, "the bar came")
	eq(G.binds.Q, "JUMP", "the key came")
	SlashCmdList.HAPLOBOX("loadout undo")
	eq(G.actions[1], nil, "undo")
	eq(G.binds.Q, "TOGGLEBAG1", "undo for the key too")
end)

test("decline changes nothing; the same text again, a stranger, the group channel or the setting off are ignored", function()
	local got = haploSends()
	asElya()
	deliver(got, "Haplo", "PARTY")
	eq(W.popup, nil, "not on the group channel")
	deliver(got, "Stranger")
	eq(W.popup, nil, "not from outside the team")
	deliver(got)
	clickPopup(2)
	advance(1)
	eq(G.actions[1], nil, "declined")
	deliver(got)
	eq(W.popup, nil, "the same text again: ignored")
	asElya({ loadoutTakeSent = false })
	deliver(crafted(9999999990, HB.Test.Loadout.Encode({ bars = { [1] = {} } })))
	eq(W.popup, nil, "turned off")
end)

test("Accept belongs to the offer it showed: a newer one after combat needs its own Accept", function()
	asElya()
	G.actions[1] = { kind = "item", id = 5 }
	deliver(crafted(9999999991, HB.Test.Loadout.Encode({ bars = { [1] = { { kind = "item", id = 6 } } } })))
	local a = W.popup
	W.combat = true
	clickPopup(1)
	eq(G.actions[1].id, 5, "nothing in combat")
	deliver(crafted(9999999992, HB.Test.Loadout.Encode({ bars = { [1] = { { kind = "item", id = 7 } } } })))
	eq(W.popup, nil, "the newer one waits for combat to end")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	assert(W.popup and W.popup.data ~= a.data, "the newer offer is asked")
	a.q.accept(a.data)
	advance(1)
	eq(G.actions[1].id, 5, "the old popup's Accept does nothing")
	clickPopup(1)
	advance(1)
	eq(G.actions[1].id, 7, "the newer one, after its own Accept")
	deliver(crafted(9999999993, HB.Test.Loadout.Encode({ bars = { [1] = { { kind = "item", id = 8 } } } })))
	clickPopup(2)
	advance(1)
	eq(G.actions[1].id, 7, "a declined one changes nothing")
	eq(HB.Test.LoadoutOffer(), nil, "and is gone")
end)

test("a damaged text is reported and changes nothing; a text too big to send says to paste it", function()
	asElya()
	deliver(crafted(9999999994, "HBK1,9!nonsense"))
	eq(W.popup, nil, "no popup")
	eq(printedMatching("could not be read"), 1, "reported")
	local got = haploSends(function()
		local body = ("/"):rep(255)
		for i = 1, 120 do G.macros.account[i] = macro(string.format("A%03d", i), body) end
		for i = 1, 30 do G.macros.char[i] = macro(string.format("C%03d", i), body) end
	end)
	eq(#got, 0, "nothing sent")
	eq(win().msg.text, "too big to send: use Export and paste it", "says why")
end)

test("Send waits for a team member to be picked and for rows to be on", function()
	game()
	W.me = "Haplo"
	party("Elya", "Nyra")
	login({ modules = { loadout = true } }, standardTeam("Haplo"))
	G.known = { [100] = "Fireball" }
	G.actions[1] = { kind = "spell", id = 100 }
	open()
	eq(win().send:IsEnabled(), false, "nobody picked")
	win().to:SetValue("Elya")
	win().scripts.OnShow(win())
	eq(win().send:IsEnabled(), true, "picked")
	untick("Main bar")
	eq(win().send:IsEnabled(), false, "nothing switched on")
	party("Nyra")
	fire("GROUP_ROSTER_UPDATE")
	eq(win().to.value, nil, "Elya left: not picked any more")
end)

test("a received import updates the open window: Undo ready, counts fresh", function()
	asElya()
	open()
	eq(win().undo:IsEnabled(), false, "nothing to undo yet")
	deliver(crafted(9999999995, HB.Test.Loadout.Encode({ bars = { [1] = { { kind = "item", id = 6 } } } })))
	clickPopup(1)
	advance(1)
	eq(win().undo:IsEnabled(), true, "Undo ready")
	eq(rowsText(), "Main bar: 1 actions", "the new counts")
	win().undo.scripts.OnClick(win().undo)
	eq(G.actions[1], nil, "undone from the window")
end)

test("Accept while an import runs keeps the offer and asks again when it ends", function()
	asElya()
	G.actions[1] = { kind = "item", id = 5 }
	HB.Test.Loadout.Apply({ bars = { [1] = {}, [2] = {} } }, { bars = { [1] = true, [2] = true } })
	deliver(crafted(9999999996, HB.Test.Loadout.Encode({ bars = { [3] = { { kind = "item", id = 9 } } } })))
	local a = W.popup
	clickPopup(1)
	eq(G.actions[25], nil, "not taken while the other import runs")
	assert(HB.Test.LoadoutOffer(), "the offer is kept")
	deliver(crafted(9999999997, HB.Test.Loadout.Encode({ bars = { [3] = { { kind = "item", id = 10 } } } })))
	advance(1)
	assert(W.popup and W.popup.data ~= a.data, "asked again, for the newest offer")
	a.q.accept(a.data)
	advance(1)
	eq(G.actions[25], nil, "the old popup's Accept does nothing")
	clickPopup(1)
	advance(1)
	eq(G.actions[25].id, 10, "the newest, after its own Accept")
end)

test("the sender's window says when the send is done or failed", function()
	haploSends()
	eq(win().msg.text, "Sent to Elya; they are asked first.", "done")
	W.sendResults = { 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3 }
	win().send.scripts.OnClick(win().send)
	advance(120)
	assert(win().msg.text:find("^Elya: "), "failed: " .. tostring(win().msg.text))
end)

test("an offer accepted during an import is asked again when the import ends, with no newer one", function()
	asElya()
	HB.Test.Loadout.Apply({ bars = { [1] = {}, [2] = {} } }, { bars = { [1] = true, [2] = true } })
	deliver(crafted(9999999998, HB.Test.Loadout.Encode({ bars = { [3] = { { kind = "item", id = 9 } } } })))
	clickPopup(1)
	eq(W.popup, nil, "the popup closed with the click")
	advance(1)
	assert(W.popup and W.popup.text:find("Haplo sends", 1, true), "asked again")
	clickPopup(1)
	advance(1)
	eq(G.actions[25].id, 9, "taken after the fresh Accept")
end)

test("a profile switch keeps the seen texts and the send id going up", function()
	local realTime = GetServerTime
	GetServerTime = function() return 7000000 end   -- both sends in the same server second
	local got = haploSends()
	local first = tonumber(got[1]:match("^L|(%d+)|"))
	HB.Profiles.New("Other")
	HB.Profiles.Pick("Other")
	advance(1)
	open()
	win().to:SetValue("Elya")
	win().scripts.OnShow(win())
	win().send.scripts.OnClick(win().send)
	advance(60)
	local again = sendsTo("Elya")
	assert(tonumber(again[#again]:match("^L|(%d+)|")) > first, "a new id in the other profile")
	GetServerTime = realTime
	asElya()
	deliver(got)
	clickPopup(2)
	HB.Profiles.New("Other")
	HB.Profiles.Pick("Other")
	advance(1)
	deliver(got)
	eq(W.popup, nil, "the declined text again, in another profile: ignored")
end)
