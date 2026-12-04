-- Text sent in pieces is put together by one assembler in Core.

local function asHaplo()
	W.me = "Haplo"
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	UIParent:SetSize(2000, 1000)
end
-- a real batch from Elya, split as the sender splits it, as whisper messages
local function realBatch(id)
	W.me = "Elya"
	party("Haplo", "Nyra")
	UIParent:SetSize(1000, 800)
	local profiles = {}
	for i = 1, 8 do profiles["Profile" .. i] = { teamW = 300 + i, teamRowH = 20, partyPos = { "TOPLEFT", "BOTTOMLEFT", 100, 600 }, leadPos = { "CENTER", "CENTER", 10, 20 } } end
	local db = { profiles = profiles, profileFor = { healer = "Profile1" } }
	login(db, standardTeam("Haplo"))
	HB.SendProfilesToTeam()
	advance(60)
	local out = {}
	for _, s in ipairs(sentMatching("^G|")) do if s.target == "Haplo" then out[#out + 1] = s.msg end end
	return out
end
local function deliver(msgs) for _, m in ipairs(msgs) do addon("Elya", m, "WHISPER") end end
local function relay(msg) addon("Elya", msg, "WHISPER") end

test("profiles: a batch whose first piece comes last is still put together", function()
	local got = realBatch()
	assert(#got >= 2, "more than one piece")
	asHaplo()
	local order = {}
	for i = 2, #got do order[#order + 1] = got[i] end
	order[#order + 1] = got[1]
	deliver(order)
	assert(W.popup and W.popup.text:find("Elya sends profiles"), "asked")
end)

test("profiles: a repeated first piece is ignored and the batch still completes", function()
	local got = realBatch()
	asHaplo()
	deliver({ got[1], got[1] })
	local rest = {}
	for i = 2, #got do rest[#rest + 1] = got[i] end
	deliver(rest)
	assert(W.popup and W.popup.text:find("Elya sends profiles"), "asked")
end)

test("profiles: pieces after a minute of silence start over, so the batch never completes", function()
	local got = realBatch()
	asHaplo()
	local head = {}
	for i = 1, #got - 1 do head[#head + 1] = got[i] end
	deliver(head)
	advance(61)
	deliver({ got[#got] })
	eq(W.popup, nil, "dropped")
end)

test("whisper relay: a new first piece starts the text over", function()
	asHaplo()
	relay("W||Bob|1|2|hel")
	relay("W||Bob|1|2|wor")
	relay("W||Bob|2|2|ld")
	eq(printedMatching("Bob whispers: world"), 1, "the newer text")
	eq(printedMatching("Bob whispers: hel"), 0, "not the older one")
end)

test("whisper relay: the last piece with one missing drops the text; a late piece starts nothing whole", function()
	asHaplo()
	relay("W||Bob|1|3|a")
	relay("W||Bob|3|3|c")
	relay("W||Bob|2|3|b")
	eq(printedMatching("Bob whispers"), 0, "nothing shown")
	relay("W||Bob|1|2|o")
	relay("W||Bob|2|2|k")
	eq(printedMatching("Bob whispers: ok"), 1, "the next text is fine")
end)

test("assembler: any order, repeats ignored, a changed piece count ignored", function()
	local a = HB.NewAssembler()
	eq(a:Add("k", 3, 3, "c"), nil) eq(a:Add("k", 1, 3, "a"), nil)
	eq(a:Add("k", 1, 3, "X"), nil, "repeat ignored")
	eq(a:Add("k", 2, 4, "Y"), nil, "other count ignored")
	eq(a:Add("k", 2, 3, "b"), "abc", "whole")
	eq(a:Add("k", 1, 1, "one"), "one", "a single piece at once")
	a:Add("s", 1, 2, "a")
	eq(a:Add("s", 1, 1, "z"), nil, "a single piece for a key that waits on two: ignored")
	eq(a:Add("s", 2, 2, "b"), "ab", "the first text still finishes")
end)

test("assembler: bad numbers and too many pieces are refused", function()
	local a = HB.NewAssembler({ pieces = 3 })
	eq(a:Add("k", 1, 4, "x"), nil, "more pieces than allowed")
	eq(a:Add("k", 0, 2, "x"), nil, "piece 0")
	eq(a:Add("k", 3, 2, "x"), nil, "past the end")
	eq(a:Add("k", "x", 2, "x"), nil, "not a number")
end)

test("assembler: an idle or too old text is dropped, also for a late piece of the same key", function()
	local a = HB.NewAssembler({ idle = 10, life = 30 })
	a:Add("k", 1, 2, "a")
	advance(11)
	eq(a:Add("k", 2, 2, "b"), nil, "idle: the late piece starts a new text")
	local b = HB.NewAssembler({ idle = 10, life = 30 })
	b:Add("k", 1, 5, "a")
	advance(9) b:Add("k", 2, 5, "b")
	advance(9) b:Add("k", 3, 5, "c")
	advance(9) b:Add("k", 4, 5, "d")
	advance(9)
	eq(b:Add("k", 5, 5, "e"), nil, "too old although never idle")
	local c = HB.NewAssembler({ idle = 10, life = 30 })
	c:Add("k", 1, 2, "a")
	advance(9)
	eq(c:Add("k", 2, 2, "b"), "ab", "in time")
end)

test("assembler: the oldest unfinished text goes when too many are held", function()
	local a = HB.NewAssembler({ keep = 2 })
	a:Add("a", 1, 2, "a") advance(1)
	a:Add("b", 1, 2, "b") advance(1)
	a:Add("c", 1, 2, "c")
	eq(a:Add("a", 2, 2, "!"), nil, "the oldest went")
	eq(a:Add("c", 2, 2, "!"), "c!", "a newer one stays")
end)

test("assembler, ordered: piece 1 starts over, the last piece ends the text whole or not at all", function()
	local a = HB.NewAssembler({ ordered = true })
	a:Add("k", 1, 2, "old") a:Add("k", 1, 2, "new")
	eq(a:Add("k", 2, 2, "!"), "new!", "restarted")
	a:Add("k", 1, 3, "a")
	eq(a:Add("k", 3, 3, "c"), nil, "a gap: dropped")
	eq(a:Add("k", 2, 3, "b"), nil, "nothing left to finish")
	local c = HB.NewAssembler({ ordered = true, keep = 2 })
	c:Add("a", 1, 2, "a") advance(1)
	c:Add("b", 1, 2, "b") advance(1)
	c:Add("b", 1, 2, "B")
	eq(c:Add("a", 2, 2, "!"), "a!", "starting a held key over takes no other key's place")
	eq(c:Add("b", 2, 2, "!"), "B!", "and the restarted one finishes")
end)
