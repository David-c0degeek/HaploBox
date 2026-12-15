-- Error catcher: Lua errors, blocked and forbidden actions and Lua warnings kept per
-- session with a count. The part is off by default; these tests switch it on.
local function start(db)
	db = db or {}
	db.modules = db.modules or {}
	if db.modules.errors == nil then db.modules.errors = true end
	login(db, standardTeam("Haplo"))
end

local function session() return HB.Test.ErrorSession() end

test("an error is kept with its stack and locals, and passed on to the handler it replaced", function()
	local seen = {}
	W.errorHandler = function(msg) seen[#seen + 1] = msg return "handled" end
	start()
	W.errorStack, W.errorLocals = "Interface/AddOns/Foo/Foo.lua:3: in main chunk", "self = <table>\n|Kname|k = 1"
	eq(geterrorhandler()("Foo.lua:3: boom"), "handled", "the replaced handler's answer")
	eq(seen[1], "Foo.lua:3: boom", "the replaced handler still gets it")
	local e = session()[1]
	eq(e.kind, "error", "kind")
	eq(e.msg, "Foo.lua:3: boom", "message")
	eq(e.stack, "Interface/AddOns/Foo/Foo.lua:3: in main chunk", "stack")
	eq(e.locals, "self = <table>\nKnamek = 1", "locals, without the client's protected-text marks")
	eq(W.stackLevel, 4, "the error's level: current height 5 less the error's height 2, plus one")
	eq(e.count, 1, "count")
	eq(HaploBoxDB.errors.session, 1, "first session")
end)

test("the same error again counts; another one is a new entry", function()
	start()
	local h = geterrorhandler()
	h("a") h("a") h("b")
	local list = session()
	eq(#list, 2, "two entries")
	eq(list[1].count, 2, "the first twice")
	eq(list[2].msg, "b", "the second")
end)

test("a secret message, stack or locals is kept as (secret), never the value", function()
	start()
	W.secrets = { ["hidden"] = true, ["secret stack"] = true }
	W.errorStack = "secret stack"
	geterrorhandler()("hidden")
	W.secrets = nil
	local e = session()[1]
	eq(e.msg, "(secret)", "message")
	eq(e.stack, "(secret)", "stack")
end)

test("an error while one is being recorded is counted, not recorded, and still passed on", function()
	local passed = 0
	W.errorHandler = function() passed = passed + 1 end
	start()
	local h = geterrorhandler()
	local realStack = debugstack
	debugstack = function() h("inner") return "outer stack" end
	h("outer")
	debugstack = realStack
	eq(#session(), 1, "only the outer error")
	eq(session()[1].msg, "outer", "")
	eq(passed, 2, "both reached the replaced handler")
	SlashCmdList.HAPLOBOX("errors")
	eq(printedMatching("1 more while recording"), 1, "the nested one is counted")
end)

test("blocked and forbidden actions and Lua warnings are kept", function()
	start()
	fire("ADDON_ACTION_BLOCKED", "SomeAddon", "CastSpellByName()")
	fire("ADDON_ACTION_FORBIDDEN", "Other", "PickupContainerItem()")
	fire("LUA_WARNING", "Deprecated call")
	local list = session()
	eq(#list, 3, "three")
	eq(list[1].kind .. ": " .. list[1].msg, "blocked: SomeAddon tried to call CastSpellByName()", "")
	eq(list[2].kind .. ": " .. list[2].msg, "forbidden: Other tried to call PickupContainerItem()", "")
	eq(list[3].kind .. ": " .. list[3].msg, "warning: Deprecated call", "")
end)

test("each load is a new session; old sessions and entries beyond the caps go", function()
	local list = {}
	for i = 1, 210 do list[i] = { kind = "error", msg = "m" .. i, count = 1, session = (i <= 5) and 1 or 20 } end
	list[#list + 1] = { kind = "error", msg = "bad", count = 1, session = "20" }
	list[#list + 1] = "not an entry"
	start({ errors = { session = 20, list = list } })
	eq(HaploBoxDB.errors.session, 21, "the next session")
	eq(#HaploBoxDB.errors.list, 200, "at most 200 entries")
	for _, e in ipairs(HaploBoxDB.errors.list) do eq(e.session, 20, "session 1 is more than 10 sessions old, malformed entries dropped") end
	eq(#session(), 0, "nothing yet this session")
	geterrorhandler()("caught")
	eq(#session(), 1, "the catcher started")
end)

test("long texts are cut", function()
	start()
	W.errorStack = string.rep("s", 5000)
	geterrorhandler()(string.rep("m", 900))
	local e = session()[1]
	eq(#e.msg, 500, "message")
	eq(#e.stack, 2000, "stack")
end)

test("the history belongs to the account: a profile switch or reset keeps it", function()
	start()
	geterrorhandler()("kept")
	HB.Profiles.New("Other")
	HB.Profiles.Pick("Other")
	advance(1)
	eq(#session(), 1, "after a switch")
	HB.Profiles.Pick(nil)
	HB.Profiles.Reset("Default")
	advance(1)
	eq(#session(), 1, "after a reset")
	eq(HaploBoxDB.errors.session, 1, "the same session")
end)

test("BugGrabber loaded: the catcher stays off and says so", function()
	local game = function() end
	W.errorHandler = game
	W.addonsLoaded = { ["!BugGrabber"] = true }
	start()
	W.addonsLoaded = nil
	eq(geterrorhandler(), game, "the handler is untouched")
	fire("ADDON_ACTION_BLOCKED", "SomeAddon", "CastSpellByName()")
	eq(#session(), 0, "nothing kept")
end)

test("/hb errors sums up the session", function()
	start()
	local h = geterrorhandler()
	h("a") h("a") h("b")
	W.printed = {}
	SlashCmdList.HAPLOBOX("errors")
	eq(printedMatching("3 caught this session %(2 different%)"), 1, "total")
	eq(printedMatching("x2 error: a"), 1, "each with its count")
end)

test("an entry pushed out by the cap is gone for good: the same error again is a new entry", function()
	start()
	local h = geterrorhandler()
	for i = 1, 201 do h("e" .. i) end
	eq(#HaploBoxDB.errors.list, 200, "capped")
	h("e1")
	local list = session()
	eq(list[#list].msg, "e1", "back as the newest entry")
	eq(list[#list].count, 1, "counted afresh")
end)

test("the same message from another place, or long messages that differ late, are separate entries", function()
	start()
	local h = geterrorhandler()
	W.errorStack = "Interface/AddOns/A/a.lua:1: in function\nmore"
	h("boom")
	W.errorStack = "Interface/AddOns/B/b.lua:9: in function"
	h("boom")
	W.errorStack = nil
	h(string.rep("m", 600) .. "1")
	h(string.rep("m", 600) .. "2")
	eq(#session(), 4, "four entries")
end)

test("a replaced handler that raises an error into the catcher is not called again", function()
	local calls = 0
	W.errorHandler = function(msg)
		calls = calls + 1
		if calls < 5 then geterrorhandler()("again " .. msg) end
		return "done"
	end
	start()
	eq(geterrorhandler()("first"), "done", "its answer to the first error")
	eq(calls, 1, "called once")
end)

test("an error whose stack or locals cannot be read is still kept and passed on", function()
	local seen
	W.errorHandler = function(msg) seen = msg end
	start()
	local realLocals = debuglocals
	debuglocals = function() error("no locals") end
	geterrorhandler()("primary failure")
	debuglocals = realLocals
	eq(seen, "primary failure", "passed on")
	local e = session()[1]
	eq(e.msg, "primary failure", "kept")
	eq(e.stack, nil, "no stack")
	eq(e.locals, nil, "no locals")
end)
