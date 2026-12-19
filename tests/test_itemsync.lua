-- Item data from the team: digests, requests and records only between team members
-- grouped now, by addon whisper, a record only as the answer to my own request.

local function flat(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	local out = {}
	for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. flat(v[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end

local function fullRecord(stamp)
	local rec = { money = 123456, scanned = { bags = stamp, bank = stamp - 5 }, bags = {}, bank = {},
		equipped = { [16] = "item:2488:241:0:0:0:0:0:0:20:0:0:0:0:0", [1] = "6948" },
		auctions = { "2589;20" }, mail = { items = { "1001", "1002;2" }, loaded = 2, total = 5 },
		currencies = { list = { [81] = 7 }, partial = true } }
	for bag = 0, 5 do
		rec.bags[bag] = {}
		for s = 1, 20 do rec.bags[bag][s] = (2000 + s) .. ";20" end
	end
	for bag = 6, 14 do
		rec.bank[bag] = {}
		for s = 1, 98 do rec.bank[bag][s] = (s % 10 == 0) and "item:1234:250:0:0:0:0:0:0:20:0:0:0:0:0" or ((3000 + s) .. ";200") end
	end
	return rec
end

local function start(db, chars)
	WOW_PROJECT_CAMELOT, WOW_PROJECT_ID = 5, 5
	Enum.BagIndex = { Backpack = 0 }
	HaploBoxItems = { format = 1, chars = chars or { ["Haplo"] = { scanned = { bags = 100 }, bags = { [0] = { [1] = "6948" } } } } }
	party("Elya", "Mallory")
	login(db or {}, standardTeam("Haplo"))
	W.sent = {}
end
local function sentTo(name, prefix)
	local out = {}
	for _, s in ipairs(W.sent) do
		if s.target == name and s.msg:sub(1, #prefix) == prefix then out[#out + 1] = s end
	end
	return out
end
local function onGroup(prefix)
	for _, s in ipairs(W.sent) do
		if s.channel ~= "WHISPER" and s.msg:sub(1, #prefix) == prefix then return true end
	end
	return false
end
-- the record Elya would send, in pieces
local function sendRecord(from, key, rec, id)
	local encode = HB.Test.ItemRecordCodec()
	local head = "X|c|" .. (id or 7)
	local pieces = HB.SplitText(head, encode(key, rec), 128)
	for i, p in ipairs(pieces) do addon(from, head .. "|" .. i .. "|" .. #pieces .. "|" .. p, "WHISPER") end
end

test("the digest goes only to team members grouped now, by whisper", function()
	start()
	fire("GROUP_ROSTER_UPDATE")
	advance(5)
	eq(#sentTo("Elya", "X|d|"), 1, "to Elya")
	eq(sentTo("Elya", "X|d|")[1].msg, "X|d|Haplo=100", "my character and its stamp")
	eq(#sentTo("Mallory", "X|"), 0, "never to an outsider")
	eq(#sentTo("Nyra", "X|"), 0, "never to a team member not in the group")
	eq(onGroup("X|"), false, "never on the group channel")
end)

test("requests from an outsider or a team member not grouped are ignored", function()
	start()
	addon("Mallory", "X|r|Haplo", "WHISPER")
	addon("Nyra", "X|r|Haplo", "WHISPER")
	advance(30)
	eq(#W.sent, 0, "nothing sent")
end)

test("a full character goes out one piece at a time, and comes back whole", function()
	local rec = fullRecord(500)
	start(nil, { ["Haplo"] = rec })
	addon("Elya", "X|r|Haplo", "WHISPER")
	HB.SendGroup("F|x")   -- an ordinary message queued while the first piece goes out
	advance(400)
	local pieces = sentTo("Elya", "X|c|")
	local n = tonumber(pieces[1].msg:match("^X|c|%d+|%d+|(%d+)|"))
	assert(n > 10, "more than the usual ten pieces: " .. n)
	eq(#pieces, n, "every piece sent")
	local follow, second
	for i, s in ipairs(W.sent) do
		if s.msg == "F|x" then follow = i end
		if s.msg:match("^X|c|%d+|2|") then second = i end
	end
	assert(follow < second, "the ordinary message went before the next piece")
	local text = {}
	for _, p in ipairs(pieces) do text[#text + 1] = p.msg:match("^X|c|%d+|%d+|%d+|(.*)$") end
	local _, decode = HB.Test.ItemRecordCodec()
	local key, stamp, back = decode(table.concat(text))
	eq(key, "Haplo", "key")
	eq(stamp, 500, "stamp")
	eq(flat(back), flat(rec), "the same record")
end)

test("leaving the group stops the pieces that have not gone out", function()
	start(nil, { ["Haplo"] = fullRecord(500) })
	addon("Elya", "X|r|Haplo", "WHISPER")
	advance(20)
	local before = #sentTo("Elya", "X|c|")
	assert(before > 0 and before < 50, "some pieces sent: " .. before)
	party("Mallory")
	fire("GROUP_ROSTER_UPDATE")
	advance(400)
	eq(#sentTo("Elya", "X|c|"), before + 0, "no piece after Elya left")
end)

test("a refused piece ends the text, and the next request is answered", function()
	start(nil, { ["Haplo"] = fullRecord(500) })
	W.sendResults = { 0, 11 }   -- the second piece is refused (addon message lockdown)
	addon("Elya", "X|r|Haplo", "WHISPER")
	advance(30)
	eq(#sentTo("Elya", "X|c|"), 1, "stopped after the refused piece")
	addon("Elya", "X|r|Haplo", "WHISPER")
	advance(400)
	assert(#sentTo("Elya", "X|c|") > 20, "a new text went out")
end)

local function hugeRecord(stamp)
	local rec = fullRecord(stamp)
	for bag = 15, 40 do
		rec.bank[bag] = {}
		for s = 1, 200 do rec.bank[bag][s] = "item:1234:250:0:0:0:0:0:0:20:0:0:0:0:0" end
	end
	return rec
end
local function printedMatching(pattern)
	local n = 0
	for _, line in ipairs(W.printed) do if tostring(line):find(pattern) then n = n + 1 end end
	return n
end

test("a record too big to send is left out of the digest, said once, and never sent", function()
	start(nil, { ["Haplo"] = hugeRecord(500), ["Brann"] = { scanned = { bags = 90 } } })
	fire("GROUP_ROSTER_UPDATE")
	advance(5)
	eq(sentTo("Elya", "X|d|")[1].msg, "X|d|Brann=90", "only the record that fits")
	eq(printedMatching("Haplo.*too big"), 1, "said in chat")
	advance(700)
	addon("Elya", "X|r|Haplo", "WHISPER")
	advance(30)
	eq(#sentTo("Elya", "X|c|"), 0, "not sent when asked")
	eq(printedMatching("Haplo.*too big"), 1, "said once")
end)

test("an own record that cannot be encoded is reported once and blocks no other answer", function()
	start(nil, { ["Haplo"] = { scanned = { bags = 100 }, auctions = { {} } }, ["Brann"] = { scanned = { bags = 90 } } })
	addon("Elya", "X|r|Haplo", "WHISPER")
	advance(30)
	eq(#W.reported, 1, "reported")
	W.reported = {}
	addon("Elya", "X|r|Brann", "WHISPER")
	advance(30)
	eq(#sentTo("Elya", "X|c|"), 1, "the next request is answered")
	eq(#W.reported, 0, "reported once")
end)

test("a newer digest entry is asked for once, and only the asked peer's answer is kept", function()
	start()
	party("Elya", "Nyra")
	addon("Elya", "X|d|Elya-Forever=500,Haplo=999", "WHISPER")
	advance(1)
	eq(#sentTo("Elya", "X|r|Elya-Forever"), 1, "asked Elya")
	eq(#sentTo("Elya", "X|r|Haplo"), 0, "never for my own account's character")
	addon("Elya", "X|d|Elya-Forever=500", "WHISPER")
	advance(1)
	eq(#sentTo("Elya", "X|r|Elya-Forever"), 1, "not asked twice while waiting")
	local rec = fullRecord(500)
	sendRecord("Nyra", "Elya-Forever", rec, 3)   -- Nyra was not asked
	eq(HaploBoxItems.team and HaploBoxItems.team["Elya-Forever"], nil, "not taken from Nyra")
	sendRecord("Elya", "Elya-Forever", rec, 4)
	local held = HaploBoxItems.team["Elya-Forever"]
	eq(held.stamp, 500, "taken from Elya")
	eq(flat(held.data), flat(rec), "whole")
	assert(HB.ItemCharacters()["Elya-Forever"], "listed for the bag window")
end)

test("a malformed record is dropped whole; my own characters are never overwritten", function()
	start()
	addon("Elya", "X|d|Elya-Forever=500", "WHISPER")
	advance(1)
	local head = "X|c|9"
	addon("Elya", head .. "|1|1|v1~k/Elya-Forever~t/500~b/0/1=not-an-item", "WHISPER")
	eq(HaploBoxItems.team and HaploBoxItems.team["Elya-Forever"], nil, "dropped")
	addon("Elya", "X|d|Haplo=999", "WHISPER")
	advance(1)
	sendRecord("Elya", "Haplo", fullRecord(999), 10)
	eq(HaploBoxItems.team and HaploBoxItems.team["Haplo"], nil, "own character ignored")
	eq(HaploBoxItems.chars["Haplo"].scanned.bags, 100, "own data unchanged")
end)

test("a digest of many characters is split into messages within 255 bytes", function()
	local chars = {}
	for i = 1, 40 do chars[string.format("Character%02d Longsurname-Forever", i)] = { scanned = { bags = 1700000000 + i } } end
	start(nil, chars)
	fire("GROUP_ROSTER_UPDATE")
	advance(5)
	local msgs, seen = sentTo("Elya", "X|d|"), 0
	assert(#msgs > 1, "more than one message")
	for _, s in ipairs(msgs) do
		assert(#s.msg <= 255, "within 255 bytes: " .. #s.msg)
		for _ in s.msg:gmatch("=") do seen = seen + 1 end
	end
	eq(seen, 40, "every character listed")
end)

test("a big digest goes one message at a time; other team messages are not held behind it", function()
	local chars = {}
	for i = 1, 40 do chars[string.format("Character%02d Longsurname-Forever", i)] = { scanned = { bags = 1700000000 + i } } end
	start(nil, chars)
	party("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	HB.SendGroup("F|x")
	advance(60)
	local follow, last
	for i, s in ipairs(W.sent) do
		if s.msg == "F|x" then follow = i end
		if s.msg:sub(1, 4) == "X|d|" then last = i end
	end
	assert(follow and last and follow < last, "the follow message went before the digest's last message")
end)

test("the digest comes again every few minutes, so a lost answer is asked for again", function()
	start()
	fire("GROUP_ROSTER_UPDATE")
	advance(5)
	eq(#sentTo("Elya", "X|d|"), 1, "first digest")
	advance(300)
	eq(#sentTo("Elya", "X|d|"), 2, "again after five minutes, nothing changed")
	addon("Elya", "X|d|Elya-Forever=500", "WHISPER")
	advance(1)
	addon("Elya", "X|d|Elya-Forever=500", "WHISPER")
	advance(1)
	eq(#sentTo("Elya", "X|r|Elya-Forever"), 1, "asked once while waiting")
	advance(301)
	addon("Elya", "X|d|Elya-Forever=500", "WHISPER")
	advance(1)
	eq(#sentTo("Elya", "X|r|Elya-Forever"), 2, "asked again once the answer did not come")
end)

test("a digest of many newer characters asks for two at a time", function()
	start()
	local keys = {}
	for i = 1, 12 do keys[#keys + 1] = "Alt" .. string.char(64 + i) .. "-Forever=500" end
	addon("Elya", "X|d|" .. table.concat(keys, ","), "WHISPER")
	advance(1)
	eq(#sentTo("Elya", "X|r|"), 2, "two requests out")
	local first = sentTo("Elya", "X|r|")[1].msg:match("^X|r|(.*)$")
	sendRecord("Elya", first, fullRecord(500), 21)
	advance(1)
	eq(#sentTo("Elya", "X|r|"), 3, "an answer lets the next request go")
	advance(301)
	eq(#sentTo("Elya", "X|r|"), 5, "expired requests make room")
end)

test("with Item data off the sync does nothing", function()
	start({ modules = { items = false } })
	fire("GROUP_ROSTER_UPDATE")
	advance(5)
	addon("Elya", "X|r|Haplo", "WHISPER")
	advance(30)
	eq(#sentTo("Elya", "X|"), 0, "nothing sent")
end)

test("a record that arrives before my request went out is not taken", function()
	start()
	W.sendResults = { 3, 3 }   -- the request waits in the queue (throttled twice)
	addon("Elya", "X|d|Elya-Forever=500", "WHISPER")
	eq(#sentTo("Elya", "X|r|Elya-Forever"), 0, "request still queued")
	sendRecord("Elya", "Elya-Forever", fullRecord(500), 31)
	eq(HaploBoxItems.team and HaploBoxItems.team["Elya-Forever"], nil, "not taken before the request went out")
	advance(5)
	eq(#sentTo("Elya", "X|r|Elya-Forever"), 1, "request went out")
	sendRecord("Elya", "Elya-Forever", fullRecord(500), 32)
	eq(HaploBoxItems.team["Elya-Forever"].stamp, 500, "the answer after it is taken")
end)
