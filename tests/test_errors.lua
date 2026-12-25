-- Error catcher: Lua errors, blocked and forbidden actions and Lua warnings kept per
-- session with a count. The part is off by default; these tests switch it on.
local function start(db)
	-- these tests raise errors on purpose: the game's handler behind the catcher takes them
	if W.errorHandler == W.recordError then W.errorHandler = function() end end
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
	local w = HB.Test.ErrorWindow()
	w.scripts.OnShow(w)
	assert(w.foot:GetText():find("1 more while recording", 1, true), "the nested one is counted")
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
	list[#list + 1] = { kind = "error", msg = "no count", session = 20 }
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

local function win() return HB.Test.ErrorWindow() end
-- the stubs' Show runs no OnShow: the game's would
local function open()
	SlashCmdList.HAPLOBOX("errors")
	local w = win()
	if w:IsShown() then w.scripts.OnShow(w) end
	return w
end

test("/hb errors opens the window on the newest error, with its text to copy", function()
	start()
	local h = geterrorhandler()
	h("a") h("a")
	W.errorStack, W.errorLocals = "the stack", "the locals"
	h("b")
	local w = open()
	eq(w:IsShown(), true, "open")
	assert(w.head:GetText():find("^2 of 2 %- error %- x1 %- first "), w.head:GetText())
	eq(w.text:GetText(), "b\n\nStack:\nthe stack\n\nLocals:\nthe locals", "message, stack and locals")
	eq(w.next:IsEnabled(), false, "nothing newer")
	w.prev.scripts.OnClick(w.prev)
	assert(w.head:GetText():find("^1 of 2 %- error %- x2"), w.head:GetText())
	eq(w.prev:IsEnabled(), false, "nothing older")
	SlashCmdList.HAPLOBOX("errors")
	eq(w:IsShown(), false, "the word closes it again")
end)

test("a new error while an older one is shown keeps that one and its copy text", function()
	start()
	local h = geterrorhandler()
	h("old") h("newer")
	local w = open()
	w.prev.scripts.OnClick(w.prev)
	local sets, set = 0, w.text.SetText
	w.text.SetText = function(self, t) sets = sets + 1 return set(self, t) end
	h("newest")
	advance(0.1)
	assert(w.head:GetText():find("^1 of 3"), "still the old one, of 3 now: " .. w.head:GetText())
	eq(sets, 0, "the copy text is not set again")
	h("old")
	advance(0.1)
	assert(w.head:GetText():find("^1 of 3 %- error %- x2"), "its count: " .. w.head:GetText())
	eq(sets, 0, "still not set again")
end)

test("earlier sessions on request; the shown entry pushed out of the history gives the newest", function()
	start({ errors = { session = 4, list = { { kind = "error", msg = "before", count = 3, session = 4 } } } })
	local h = geterrorhandler()
	h("now")
	local w = open()
	assert(w.head:GetText():find("^1 of 1"), "this session only: " .. w.head:GetText())
	w.scope.scripts.OnClick(w.scope)
	assert(w.head:GetText():find("^2 of 2"), "both sessions, still on the same entry: " .. w.head:GetText())
	w.prev.scripts.OnClick(w.prev)
	assert(w.head:GetText():find("^1 of 2 %- error %- x3 .* %- earlier session$"), w.head:GetText())
	eq(w.scope:GetText(), "This session", "the button goes back")
	for i = 1, 200 do h("e" .. i) end
	advance(0.1)
	assert(w.head:GetText():find("^200 of 200 %- error %- x1"), "the newest: " .. w.head:GetText())
end)

test("Clear empties the history", function()
	start()
	geterrorhandler()("a")
	local w = open()
	w.clear.scripts.OnClick(w.clear)
	eq(#HaploBoxDB.errors.list, 0, "nothing kept")
	eq(w.head:GetText(), "No errors this session", "")
	eq(w.text:GetText(), "", "no text")
	geterrorhandler()("a")
	eq(HB.Test.ErrorSession()[1].count, 1, "counted afresh")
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

test("the same message again is one entry with its first place; long messages that differ late stay apart", function()
	start()
	local h = geterrorhandler()
	W.errorStack = "Interface/AddOns/A/a.lua:1: in function\nmore"
	h("boom")
	W.errorStack = "Interface/AddOns/B/b.lua:9: in function"
	h("boom")
	W.errorStack = nil
	h(string.rep("m", 600) .. "1")
	h(string.rep("m", 600) .. "2")
	local list = session()
	eq(#list, 3, "three entries")
	eq(list[1].count, 2, "the message without a place of its own counts once more")
	eq(list[1].stack, "Interface/AddOns/A/a.lua:1: in function\nmore", "with the stack of its first time")
end)

test("a repeat reads neither the stack nor the locals again, and still counts", function()
	start()
	local h = geterrorhandler()
	W.stackReads, W.localsReads = 0, 0
	for _ = 1, 50 do h("boom") end
	eq(session()[1].count, 50, "every one counted")
	eq(W.stackReads, 1, "the stack read for the first only")
	eq(W.localsReads, 1, "the locals too")
	h("another")
	eq(W.stackReads, 2, "a new error is read")
	W.stackReads, W.localsReads = nil, nil
end)

test("a repeating error is passed on at its 1st, 10th, 100th and 1000th time; the count takes every one", function()
	local passed = {}
	W.errorHandler = function(msg) passed[#passed + 1] = msg end
	start()
	local h = geterrorhandler()
	local at = {}
	for i = 1, 1001 do
		h("boom")
		if #passed > #at then at[#at + 1] = i end
	end
	eq(table.concat(at, " "), "1 10 100 1000", "the four times, and not the 1001st")
	eq(session()[1].count, 1001, "the window's count is exact")
	h("another")
	eq(passed[#passed], "another", "another error is passed on at its own first time")
end)

test("an error HaploBox caught itself: every one counted by the catcher, the game told when due", function()
	local passed = 0
	W.errorHandler = function() passed = passed + 1 end
	start()
	for _ = 1, 12 do HB.ReportError("test", "caught boom") end
	eq(session()[1].count, 12, "the catcher took every one")
	eq(passed, 2, "the handler behind it at the 1st and the 10th")
	-- another addon puts its own handler in front: HaploBox no longer hands it every repeat
	local other = 0
	seterrorhandler(function() other = other + 1 end)
	for _ = 1, 12 do HB.ReportError("test", "caught later") end
	eq(other, 2, "the new handler at the 1st and the 10th")
	eq(#session(), 1, "and the catcher, no longer the handler, sees none of them")
end)

test("an error that is not text is one entry, never made into text, and passed on as it came", function()
	local passed = {}
	W.errorHandler = function(msg) passed[#passed + 1] = msg end
	start()
	local read = 0
	local hostile = setmetatable({}, { __tostring = function() read = read + 1 error("no text") end })
	W.stackReads = 0
	for _ = 1, 12 do HB.ReportError("where", hostile) end
	eq(read, 0, "its own text code never runs")
	local list = session()
	eq(#list, 1, "one entry")
	eq(list[1].msg, "(not text)", "under a fixed text")
	eq(list[1].count, 12, "every one counted")
	eq(W.stackReads, 1, "the stack read once")
	eq(#passed, 2, "passed on at the 1st and the 10th")
	eq(passed[1], hostile, "as the value that came")
	for _ = 1, 12 do HB.ReportError("where", {}) end
	eq(#session(), 1, "another value that is not text counts on the same entry")
	eq(session()[1].count, 24, "exactly")
	eq(W.stackReads, 1, "and reads no stack")
	W.secrets = { [hostile] = true }
	geterrorhandler()(hostile)
	eq(session()[2].msg, "(secret)", "a secret message keeps its own placeholder")
	W.secrets, W.stackReads = nil, nil
end)

test("with the catcher off, a caught error reaches the handler when due, each text on its own count", function()
	local seen = {}
	W.errorHandler = function(msg) seen[#seen + 1] = msg end
	login({}, standardTeam("Haplo"))
	local at = {}
	for i = 1, 1001 do
		local before = #seen
		HB.ReportError("test", "boom")
		if #seen > before then at[#at + 1] = i end
	end
	eq(table.concat(at, " "), "1 10 100 1000", "the four times")
	HB.ReportError("test", "other")
	eq(seen[#seen], "other", "another text at its own first time")
	-- no handler, or one that fails: the chat, by the same rule, and never a value that is not text
	W.errorHandler, W.printed = nil, {}
	for _ = 1, 10 do HB.ReportError("where", "quiet boom") end
	eq(printedMatching("where: quiet boom"), 2, "the chat line at the 1st and the 10th")
	W.errorHandler = function() error("handler broke") end
	local hidden = W.secret()
	HB.ReportError("where", hidden)
	HB.ReportError("where", {})
	eq(printedMatching("where: %(an error that is not text%)"), 1, "a secret and a table share one count and are never read")
	-- the counts are bounded: after many different texts an old one starts again
	W.errorHandler = function(msg) seen[#seen + 1] = msg end
	local n = #seen
	for i = 1, 300 do HB.ReportError("test", "text " .. i) end
	HB.ReportError("test", "boom")
	eq(seen[#seen], "boom", "told again as new")
	eq(#seen, n + 301, "each different text once")
	W.secrets = nil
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

test("the window drags by itself, keeps its place, follows a layout change and closes with Esc", function()
	start()
	eq(open().strata, "HIGH", "on the layer every HaploBox window opens on")
	eq(open().head.points.TOPLEFT[2] .. "," .. open().clear.point[2] .. "," .. open().clear.point[3], "8,-8,8", "the windows' edge space left, right and under")
	checkWindowDrag(open(), "errorsPos")
end)

test("a window draw that fails is passed on once and queues no new draw", function()
	local passed = {}
	W.errorHandler = function(msg) passed[#passed + 1] = msg end
	start()
	local w = open()
	w.head.SetText = function() error("draw failed") end
	geterrorhandler()("trigger")
	advance(0.1)
	advance(0.1)
	local failures = 0
	for _, m in ipairs(passed) do if tostring(m):find("draw failed", 1, true) then failures = failures + 1 end end
	eq(failures, 1, "the draw failure reached the handlers once")
	local kept = 0
	for _, e in ipairs(HB.Test.ErrorSession()) do if e.msg:find("draw failed", 1, true) then kept = kept + 1 end end
	eq(kept, 1, "and was kept once")
end)

test("earlier sessions with a malformed entry: it is dropped and the list shows", function()
	start({ errors = { session = 4, list = { { kind = "error", msg = "fine", count = 2, session = 4 },
		{ kind = "error", msg = "no count", session = 4 }, { msg = "no kind", count = 1, session = 4 },
		{ kind = "error", msg = "bad stack", count = 1, session = 4, stack = true },
		{ kind = "error", msg = "bad time", count = 1, session = 4, first = "noon" } } } })
	local w = open()
	w.scope.scripts.OnClick(w.scope)
	assert(w.head:GetText():find("^1 of 1 %- error %- x2"), w.head:GetText())
end)

test("a copy text that failed to set is set again on the next draw", function()
	start()
	local h = geterrorhandler()
	h("older") h("newer")
	local w = open()
	local set = w.text.SetText
	w.text.SetText = function() error("no text") end
	pcall(w.prev.scripts.OnClick, w.prev)
	w.text.SetText = set
	h("newest")
	advance(0.1)
	assert(w.head:GetText():find("^1 of 3"), w.head:GetText())
	eq(w.text:GetText(), "older\n\nStack:\nInterface/AddOns/Some/File.lua:1: in function\n\nLocals:\nx = 1", "the shown entry's text")
	local sets = 0
	w.text.SetText = function(self, t) sets = sets + 1 return set(self, t) end
	h("newest")
	advance(0.1)
	eq(sets, 0, "unchanged text is not set again")
end)

test("the counter shows the session's errors from the next frame, and a click opens the window", function()
	start()
	local w, counter = HB.Test.ErrorWindow()
	eq(counter:IsShown(), false, "none yet: hidden")
	eq(counter.height, 22, "the kit's button height")
	local h = geterrorhandler()
	h("a")
	eq(counter:IsShown(), false, "not inside the handler")
	advance(0.1)
	eq(counter:IsShown(), true, "shown")
	assert(counter:GetText():find("Errors 1", 1, true), counter:GetText())
	h("a") h("b")
	advance(0.1)
	assert(counter:GetText():find("Errors 3", 1, true), "every count: " .. counter:GetText())
	counter.scripts.OnClick(counter)
	eq(w:IsShown(), true, "a click opens the window")
	counter.scripts.OnClick(counter)
	eq(w:IsShown(), false, "and closes it")
	w:Show()
	w.scripts.OnShow(w)
	w.clear.scripts.OnClick(w.clear)
	eq(counter:IsShown(), false, "hidden again after Clear")
end)

test("a chat line tells of new errors, at most one every 10 seconds; a repeat stays quiet", function()
	start()
	local h = geterrorhandler()
	h("boom")
	eq(printedMatching("Error caught"), 0, "not inside the handler")
	advance(0.1)
	eq(printedMatching("Error caught: boom %- |Haddon:HaploBox:errors|h"), 1, "the first at once, with its link")
	h("boom")
	h("two") h("three")
	advance(5)
	eq(printedMatching("errors caught"), 0, "within 10 seconds: waits")
	advance(5.1)
	eq(printedMatching("2 errors caught %- "), 1, "then one line for both")
	h("three")
	advance(11)
	eq(printedMatching("caught"), 2, "a repeat adds no line")
end)

test("the chat line escapes the error's own text, so its link is the only markup", function()
	start()
	geterrorhandler()("bad |cffff0000colour|r and |Hitem:1|h[link]|h")
	advance(0.1)
	eq(printedMatching("bad ||cffff0000colour||r and ||Hitem:1||h%[link%]||h %- |Haddon"), 1, "pipes doubled")
end)

test("a click on the chat line's link opens the window; other links do nothing", function()
	start()
	geterrorhandler()("a")
	local w = HB.Test.ErrorWindow()
	fireRegistry("SetItemRef", "addon:HaploBox:other", "[x]", "LeftButton")
	eq(w:IsShown(), false, "another addon link")
	fireRegistry("SetItemRef", "addon:HaploBox:errors", "[/hb errors]", "LeftButton")
	eq(w:IsShown(), true, "ours opens it")
end)

test("the counter keeps its place in the layout", function()
	start()
	local _, counter = HB.Test.ErrorWindow()
	HB.Profiles.PutLayout(HB.Profiles.LayoutKind(), { errorsCounterPos = { 300, 700 } })
	local p = counter.point
	eq(p[1] .. "," .. p[4] .. "," .. p[5], "TOPLEFT,300,700", "placed from the layout")
end)

test("unlock mode previews the counter; what it shows after follows the errors meanwhile", function()
	start()
	local w, counter = HB.Test.ErrorWindow()
	HB.Unlock.Open()
	eq(counter:IsShown(), true, "previewed while empty")
	geterrorhandler()("first")
	advance(0.1)
	HB.Unlock.Close()
	eq(counter:IsShown(), true, "an error came meanwhile: stays shown")
	assert(counter:GetText():find("Errors 1", 1, true), counter:GetText())
	HB.Unlock.Open()
	w:Show()
	w.scripts.OnShow(w)
	w.clear.scripts.OnClick(w.clear)
	eq(counter:IsShown(), true, "cleared while previewed: still previewed")
	HB.Unlock.Close()
	eq(counter:IsShown(), false, "hidden once unlock mode closes")
end)

-- team relay: Elya follows Haplo
local function asFollower()
	W.me = "Elya"
	party("Haplo", "Nyra")
	start()
end
local function reports() return sentMatching("^Er|") end

test("a follower tells the leader of a new error by whisper, with its addon and place only", function()
	asFollower()
	W.errorStack = "[Interface/AddOns/Foo/sub/Bar.lua]:12: in function <x>"
	geterrorhandler()("Interface/AddOns/Other/x.lua:1: whisper from Bob: meet me at the bank")
	eq(#reports(), 0, "nothing inside the handler")
	advance(0.1)
	local r = reports()
	eq(#r, 1, "one report")
	eq(r[1].channel, "WHISPER", "a whisper")
	eq(r[1].target, "Haplo", "to the leader")
	eq(r[1].msg, "Er|error|Foo|Bar.lua:12", "the stack's addon and place, never the message")
	geterrorhandler()("Interface/AddOns/Other/x.lua:1: whisper from Bob: meet me at the bank")
	advance(11)
	eq(#reports(), 1, "a repeat is not reported")
end)

test("a place the stack does not show is reported as unknown: a string chunk, an unreadable origin, a warning", function()
	asFollower()
	local chunk = loadstring("error('x')", "Interface/AddOns/PrivateName/Chat.lua")
	local _, err = pcall(chunk)
	W.errorStack = err:match("^(.-:%d+):") .. ": in main chunk"
	assert(W.errorStack:find('^%[string "Interface/AddOns/PrivateName/Chat.lua"%]:1:'), W.errorStack)
	geterrorhandler()(err)
	advance(0.1)
	eq(reports()[1].msg, "Er|error|?|?", "a string chunk named like a file")
	local base = debugstack
	debugstack = function() error("unreadable") end
	geterrorhandler()("second")
	debugstack = base
	advance(10)
	eq(reports()[2].msg, "Er|error|?|?", "an unreadable origin")
	fire("LUA_WARNING", "a warning with Bob's whisper")
	advance(10)
	eq(reports()[3].msg, "Er|warning|?|?", "a warning: its kind only")
	fire("ADDON_ACTION_BLOCKED", "Foo Addon", "CastSpellByName()")
	advance(10)
	eq(reports()[4].msg, "Er|blocked|FooAddon|CastSpellByName", "a blocked action: the event's addon and function")
end)

test("at most 5 reports wait, sent 10 seconds apart", function()
	asFollower()
	for i = 1, 7 do geterrorhandler()("e" .. i) end
	advance(0.1)
	eq(#reports(), 1, "the first at once")
	advance(9)
	eq(#reports(), 1, "the next waits 10 seconds")
	advance(1.1)
	eq(#reports(), 2, "then the next")
	advance(60)
	eq(#reports(), 5, "the rest past 5 waiting were dropped")
end)

test("no report from the leader, a toon outside the team, or with the leader away", function()
	party("Elya", "Nyra")
	start()   -- Haplo, the leader
	geterrorhandler()("a")
	advance(1)
	eq(#reports(), 0, "the leader reports to nobody")
	W.me = "Stranger"
	party("Haplo")
	start()
	geterrorhandler()("b")
	advance(1)
	eq(#reports(), 0, "not on the team")
	W.me = "Elya"
	party("Nyra")
	start()
	geterrorhandler()("c")
	advance(1)
	eq(#reports(), 0, "the leader is not in the group")
end)

test("a report waiting when the leader leaves is not sent", function()
	asFollower()
	geterrorhandler()("a") geterrorhandler()("b")
	advance(0.1)
	eq(#reports(), 1, "the first went")
	party("Nyra")
	advance(11)
	eq(#reports(), 1, "the second is dropped at send time")
end)

test("a follower in a raid still reports to the leader by whisper", function()
	asFollower()
	W.raid = true
	W.units = { player = "Elya", raid1 = "Haplo", raid2 = "Elya", raid3 = "Nyra" }
	geterrorhandler()("a")
	advance(0.1)
	eq(#reports(), 1, "sent")
	eq(reports()[1].channel, "WHISPER", "by whisper")
	W.raid = nil
end)

test("the leader lists a follower's report under the follower's name and counts it again", function()
	party("Elya", "Nyra")
	start()
	addon("Elya", "Er|error|Foo|Bar.lua:12", "WHISPER")
	addon("Elya", "Er|error|Foo|Bar.lua:12", "WHISPER")
	addon("Nyra", "Er|warning|?|?", "WHISPER")
	local list = session()
	eq(#list, 2, "one entry per follower and place")
	eq(list[1].msg, "Elya: Foo Bar.lua:12", "the follower's name, addon and place")
	eq(list[1].count, 2, "counted again")
	eq(list[1].from, "Elya", "from")
	eq(list[2].msg, "Nyra: unknown addon", "unknown place")
	local w = HB.Test.ErrorWindow()
	w:Show()
	w.scripts.OnShow(w)
	advance(0.1)
	w.prev.scripts.OnClick(w.prev)
	assert(w.head:GetText():find("from Elya", 1, true), w.head:GetText())
	assert(w.text:GetText():find("The full text is in Elya's own error window.", 1, true), w.text:GetText())
end)

test("the leader ignores reports from outside the team, on the group channel, malformed, or while not leading", function()
	party("Elya", "Nyra", "Stranger")
	start()
	addon("Stranger", "Er|error|Foo|Bar.lua:12", "WHISPER")
	addon("Elya", "Er|error|Foo|Bar.lua:12", "PARTY")
	addon("Elya", "Er|error|Foo|Bar.lua:12|extra text", "WHISPER")
	addon("Elya", "Er|chat|Foo|Bar.lua:12", "WHISPER")
	addon("Elya", "Er|error|Foo bar|x", "WHISPER")
	eq(#session(), 0, "all dropped")
	W.me = "Nyra"
	party("Haplo", "Elya")
	start()
	addon("Elya", "Er|error|Foo|Bar.lua:12", "WHISPER")
	eq(#session(), 0, "a follower takes no reports")
end)

test("a secret stack is never read for the report: its place stays unknown", function()
	asFollower()
	W.errorStack = "[Interface/AddOns/Foo/Bar.lua]:12: in function <x>"
	W.secrets = { [W.errorStack] = true }
	geterrorhandler()("boom")
	W.secrets = nil
	advance(0.1)
	eq(reports()[1].msg, "Er|error|?|?", "unknown, not the stack's addon and file")
end)

test("a follower's report never merges with the leader's own entry that reads the same", function()
	party("Elya", "Nyra")
	start()
	fire("LUA_WARNING", "Elya: unknown addon")
	addon("Elya", "Er|warning|?|?", "WHISPER")
	addon("Elya-OtherRealm", "Er|warning|?|?", "WHISPER")
	local list = session()
	eq(#list, 2, "the own warning and Elya's report apart; the other realm's Elya is not on the team")
	eq(list[1].from, nil, "the own one has no sender")
	eq(list[1].count, 1, "counted once")
	eq(list[2].from, "Elya", "the report")
	eq(list[2].count, 1, "counted once")
	W.errorStack = "Bar.lua:12"
	geterrorhandler()("@elya" .. string.char(0) .. "Foo")
	addon("Elya", "Er|error|Foo|Bar.lua:12", "WHISPER")
	list = session()
	eq(#list, 4, "a local message holding a report's key fields stays apart")
	eq(list[3].from, nil, "local")
	eq(list[4].from, "Elya", "the report")
end)

-- the game's setting as the client keeps it; a write lands where the next read finds it
local function gameWindow(value)
	W.cvarSaved = { scriptErrors = value }
	local set = C_CVar.SetCVar
	C_CVar.SetCVar = function(k, v) W.cvarSaved[k] = v end
	return function() C_CVar.SetCVar, W.cvarSaved, W.addonsLoaded = set, nil, nil end
end

test("the game's own error window is held off while the catcher runs, and comes back with the part off", function()
	local done = gameWindow("1")
	local db = {}
	start(db)
	eq(W.cvarSaved.scriptErrors, "0", "held off")
	eq(HaploBoxDB.errors.gameWindowWas, "1", "what it was is kept")
	start(db)
	eq(W.cvarSaved.scriptErrors, "0", "still off at the next login")
	eq(HaploBoxDB.errors.gameWindowWas, "1", "the first value stays the kept one")
	db.modules.errors = false
	start(db)
	eq(W.cvarSaved.scriptErrors, "1", "the part off: back as it was")
	eq(HaploBoxDB.errors.gameWindowWas, nil, "nothing held")
	done()
end)

test("the game's own error window: the setting switched off gives it back at once, on holds it again", function()
	local done = gameWindow("1")
	start()
	HB.db.errorsHideGameWindow = false
	HB.OptionEffects("errorsHideGameWindow", false)
	eq(W.cvarSaved.scriptErrors, "1", "back")
	eq(HaploBoxDB.errors.gameWindowWas, nil, "nothing held")
	HB.OptionEffects("trainingTab", true)
	eq(W.cvarSaved.scriptErrors, "1", "another setting changes nothing")
	HB.db.errorsHideGameWindow = true
	HB.OptionEffects("errorsHideGameWindow", true)
	eq(W.cvarSaved.scriptErrors, "0", "held again")
	done()
end)

test("the game's own error window: a part that is off, or a setting that is off, touches nothing", function()
	local done = gameWindow("1")
	start({ modules = { errors = false } })
	eq(W.cvarSaved.scriptErrors, "1", "part off")
	eq(HaploBoxDB.errors, nil, "nothing made for a part that is off")
	start({ errorsHideGameWindow = false })
	eq(W.cvarSaved.scriptErrors, "1", "setting off")
	eq(HaploBoxDB.errors.gameWindowWas, nil, "nothing held")
	done()
end)

test("the game's own error window: off before stays off after, and a setting that cannot be read is left alone", function()
	local done = gameWindow("0")
	local db = {}
	start(db)
	eq(HaploBoxDB.errors.gameWindowWas, "0", "kept")
	db.modules.errors = false
	start(db)
	eq(W.cvarSaved.scriptErrors, "0", "as it was")
	done()
	done = gameWindow(nil)
	start()
	eq(W.cvarSaved.scriptErrors, nil, "not written")
	eq(HaploBoxDB.errors.gameWindowWas, nil, "nothing held")
	done()
end)

test("the game's own error window comes back when BugGrabber takes over", function()
	local done = gameWindow("1")
	local db = {}
	start(db)
	start(db)
	eq(W.cvarSaved.scriptErrors, "0", "held over two logins")
	W.addonsLoaded = { ["!BugGrabber"] = true }
	start(db)
	eq(W.cvarSaved.scriptErrors, "1", "back as it was")
	eq(HaploBoxDB.errors.gameWindowWas, nil, "nothing held")
	done()
end)

local function taintLines()
	local out = {}
	for _, l in ipairs(W.printed) do
		l = l:gsub("^|c%x+HaploBox|r ", "")
		if l:find("^taint: ") then out[#out + 1] = l end
	end
	return out
end
local WINDOWS = { "GameMenuFrame", "SettingsPanel", "QuestFrame", "GossipFrame", "QuestMapFrame", "WorldMapFrame",
	"ObjectiveTrackerFrame", "CharacterFrame", "PlayerSpellsFrame", "ProfessionsFrame", "MailFrame", "MerchantFrame", "AuctionHouseFrame", "FriendsFrame", "RightManagedFrameContainer" }
local ALL = "game menu, settings panel, quest window, gossip, chat edit box (the default, where a draft opens now), quest log, world map, quest tracker, character, spellbook, professions, mail, vendor, auction house, social"
-- no window loaded, then the ones given
local function windows(given)
	for _, name in ipairs(WINDOWS) do _G[name] = nil end
	DEFAULT_CHAT_FRAME.editBox = nil
	for name, t in pairs(given or {}) do _G[name] = t end
end

test("/hb taint names the one key an addon wrote last, with its writer, and nothing else", function()
	start()
	BankFrame = { BankPanel = { bankType = 0, shown = true, [1] = "not a name" } }
	CVarCallbackRegistry = { cvarValueCache = { SoftTargetIconInteract = "0" } }
	UIPanelWindows = { QuestFrame = {} }
	windows({ GameMenuFrame = {}, SettingsPanel = { a = 1 }, WorldMapFrame = { x = 1, y = 2 } })
	W.marked = { [BankFrame.BankPanel] = { bankType = "HaploBox" }, [WorldMapFrame] = { y = "HaploBox" } }
	SlashCmdList.HAPLOBOX("taint")
	local lines = taintLines()
	eq(lines[1], "taint: bank panel: bankType (HaploBox)", "the marked key and its writer")
	eq(lines[2], "taint: bag functions (the opener's own state cannot be asked): clean (9 asked)", "global names")
	eq(lines[3], "taint: cached settings: clean (1 asked)", "every string key of the cache")
	eq(lines[4], "taint: panel list (the panel manager's own slots cannot be asked): clean (1 asked)", "the panel list")
	eq(lines[5], "taint: right-side container (the entries of its showingFrames cannot be asked): not there", "the container, when not loaded")
	eq(lines[6], "taint: world map: y (HaploBox)", "a marked window has its own line")
	eq(lines[7], "taint: windows clean: game menu, settings panel", "clean windows together")
	eq(lines[8], "taint: windows not there: quest window, gossip, chat edit box (the default, where a draft opens now), quest log, quest tracker, character, spellbook, professions, mail, vendor, auction house, social", "a window not loaded is not called clean")
	eq(#lines, 8, "nothing else")
end)

test("/hb taint keeps a hit beside a call that failed, tells another addon's write, and waits out combat", function()
	start()
	BankFrame, CVarCallbackRegistry, UIPanelWindows = nil, { cvarValueCache = { a = "1", b = "1", c = "1" } }, nil
	windows({ MailFrame = { m = 1, n = 2 } })
	DEFAULT_CHAT_FRAME.editBox = { text = "" }
	W.marked = { [_G] = { OpenAllBags = "" }, [CVarCallbackRegistry.cvarValueCache] = { a = "Other", c = "HaploBox" } }
	W.askFails = { b = true, ToggleBag = true, n = true }
	SlashCmdList.HAPLOBOX("taint")
	local lines = taintLines()
	eq(lines[1], "taint: bank panel: not there", "no bank frame")
	eq(lines[2], "taint: bag functions (the opener's own state cannot be asked): OpenAllBags (unknown); 1 could not be asked", "a writer the client does not name")
	eq(lines[3], "taint: cached settings: a (Other), c (HaploBox); 1 could not be asked", "hits kept beside the failure")
	eq(lines[6], "taint: mail: clean (1 asked); 1 could not be asked", "a window with a failed ask keeps its own line")
	eq(lines[7], "taint: windows clean: chat edit box (the default, where a draft opens now)", "the default chat frame's edit box, named as the draft's box only while it is")
	W.printed, W.combat = {}, true
	SlashCmdList.HAPLOBOX("taint")
	eq(taintLines()[1], "taint: not in combat", "nothing asked in combat")
	eq(#taintLines(), 1, "one line")
end)

test("/hb taint works with the catcher standing down for BugGrabber", function()
	C_AddOns.IsAddOnLoaded = function(name) return name == "!BugGrabber" end
	start()
	windows()
	W.printed = {}
	SlashCmdList.HAPLOBOX("taint")
	eq(taintLines()[6], "taint: windows not there: " .. ALL, "the reading does not need the catcher")
	eq(#taintLines(), 6, "five groups and the windows")
end)

test("/hb taint never calls a group clean when none of its keys could be asked", function()
	start()
	BankFrame = { BankPanel = { bankType = 0 } }
	CVarCallbackRegistry, UIPanelWindows = { cvarValueCache = { a = "1", b = "1" } }, {}
	windows({ GossipFrame = { a = 1 }, RightManagedFrameContainer = { spacing = 1, showingFrames = { [{}] = {}, [{}] = {} } } })
	W.askFails = { a = true, b = true }
	SlashCmdList.HAPLOBOX("taint")
	eq(taintLines()[5], "taint: right-side container (the entries of its showingFrames cannot be asked): clean (2 asked)", "the container's own two names; the frames in showingFrames are not counted as asked")
	eq(taintLines()[3], "taint: cached settings: none of 2 could be asked", "every ask failed")
	eq(taintLines()[1], "taint: bank panel: clean (1 asked)", "another group still reads")
	eq(taintLines()[6], "taint: gossip: none of 1 could be asked", "a window too")
	W.printed, issecurevariable = {}, nil
	SlashCmdList.HAPLOBOX("taint")
	local lines = taintLines()
	eq(lines[1], "taint: bank panel: none of 1 could be asked", "a client without the function")
	eq(lines[2], "taint: bag functions (the opener's own state cannot be asked): none of 9 could be asked", "global names too")
	eq(lines[4], "taint: panel list (the panel manager's own slots cannot be asked): clean (0 asked)", "an empty table has nothing to ask")
end)

test("/hb taint asks the box a chat draft opens in, and never reads the default box for it", function()
	start()
	windows()
	DEFAULT_CHAT_FRAME.editBox = { text = "" }
	W.draftBox = { text = "", header = 1 }
	W.marked = { [W.draftBox] = { text = "HaploBox" } }
	SlashCmdList.HAPLOBOX("taint")
	local lines = taintLines()
	eq(lines[6], "taint: chat edit box a draft opens in now: text (HaploBox)", "the draft's box has its own line")
	eq(lines[7], "taint: windows clean: default chat edit box", "the default box is named as the default only")
	local choose = ChatFrameUtil.ChooseBoxForSend
	W.printed, W.draftBox, ChatFrameUtil.ChooseBoxForSend = {}, nil, function() error("no box") end
	SlashCmdList.HAPLOBOX("taint")
	lines = taintLines()
	eq(lines[6], "taint: windows clean: default chat edit box", "the default stays the default when the draft's box cannot be had")
	assert(lines[7]:find("chat edit box a draft opens in now", 1, true), "and the draft's box is said to be not there: " .. lines[7])
	ChatFrameUtil.ChooseBoxForSend = choose
end)
