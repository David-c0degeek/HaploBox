-- Item data from the team: each toon tells the team members grouped with it which of
-- its own account's characters it has data for (a digest of key=stamp), a member
-- with older data asks for one character, and the answer goes as one text in pieces.
-- Each account is the only source for its own characters; this account's own alts
-- always come from its own data. Everything goes by addon whisper to one accepted
-- team member who is in the group now, checked when each message goes out and when it
-- arrives, and a record is only taken as the answer to a request this toon made to
-- that sender. A refused send drops that message or text; the next digest asks again.
-- Wire format: docs/item-data.md.
local HB = HaploBox

local M = HB.NewModule("itemsync", {
	home = "bags", title = "Item data from the team",
	help = "Team members swap item records, so each toon knows what the others carry." })

local LIMIT = 128          -- pieces in one record (about 29 KB)
local DIGEST_DELAY = 10    -- seconds after a change before the digest goes out
local DIGEST_GAP = 10      -- seconds between two digests
local DIGEST_EVERY = 300   -- a digest again while grouped, so a lost answer is asked for again
local ASK_LIFE = 300       -- seconds a request waits for its answer
local MAX_WAITING = 4      -- answers waiting to go out
local MAX_ASKING = 2       -- my requests waiting for their answer
local MAX_WANTED = 200     -- characters known to be newer, not asked for yet
local MAX_MSG = 255

local incoming = HB.NewAssembler({ pieces = LIMIT, idle = 60, life = ASK_LIFE, keep = 4 })

local function grouped(name)
	local n = HB.Norm(name)
	if not n then return false end
	for _, p in ipairs(HB.TeamMembersInGroup("any")) do
		if HB.Norm(p) == n then return true end
	end
	return false
end
local function stillGrouped(name) return function() return grouped(name) end end

local function store() return HB.ItemStore() end
local function own() return store().chars end
local function team()
	local s = store()
	if type(s.team) ~= "table" then s.team = {} end
	return s.team
end

local function stampOf(rec)
	local s = 0
	for _, t in pairs(type(rec.scanned) == "table" and rec.scanned or {}) do
		if type(t) == "number" and t > s then s = t end
	end
	return s
end

-- a key that fits the wire format (no separators)
local function cleanKey(k)
	return type(k) == "string" and #k <= 80 and not k:find("[~/,=|]") and k or nil
end

-- ---------------------------------------------------------------- record text
local KINDS = { bags = true, bank = true, mail = true, auctions = true, equipped = true, money = true, currencies = true }

local function sortedKeys(t)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	return keys
end
local function pairsText(t)
	local out = {}
	for _, k in ipairs(sortedKeys(t or {})) do out[#out + 1] = k .. "=" .. tostring(t[k]) end
	return table.concat(out, ",")
end

local function encode(key, rec)
	local parts = { "v1", "k/" .. key, "t/" .. stampOf(rec) }
	if type(rec.money) == "number" then parts[#parts + 1] = "m/" .. rec.money end
	if type(rec.class) == "string" then parts[#parts + 1] = "x/" .. rec.class end
	for _, field in ipairs({ { "b", rec.bags }, { "n", rec.bank } }) do
		if type(field[2]) == "table" then
			for _, bag in ipairs(sortedKeys(field[2])) do
				parts[#parts + 1] = field[1] .. "/" .. bag .. "/" .. pairsText(field[2][bag])
			end
		end
	end
	if type(rec.equipped) == "table" then parts[#parts + 1] = "e/" .. pairsText(rec.equipped) end
	if type(rec.auctions) == "table" then parts[#parts + 1] = "a/" .. table.concat(rec.auctions, ",") end
	local m = rec.mail
	if type(m) == "table" then
		parts[#parts + 1] = "l/" .. (m.loaded or 0) .. "/" .. (m.total or 0) .. "/" .. table.concat(m.items or {}, ",")
	end
	local c = rec.currencies
	if type(c) == "table" then parts[#parts + 1] = "c/" .. (c.partial and 1 or 0) .. "/" .. pairsText(c.list) end
	parts[#parts + 1] = "s/" .. pairsText(rec.scanned)
	return table.concat(parts, "~")
end

local function int(s, lo, hi)
	local n = tonumber(s)
	if not n or n ~= math.floor(n) or n < lo or n > hi then return nil end
	return n
end
local function entry(e) return HB.ParseItemEntry(e) and e or nil end
local function items(s, check)
	local out = {}
	if s == "" then return out end
	for v in (s .. ","):gmatch("([^,]*),") do
		local e = check(v)
		if e == nil then return nil end
		out[#out + 1] = e
	end
	return out
end
local function keyed(s, lo, hi, value)
	local out = {}
	if s == "" then return out end
	for item in (s .. ","):gmatch("([^,]*),") do
		local k, v = item:match("^(%-?%d+)=(.+)$")
		k = k and int(k, lo, hi)
		v = v and value(v)
		if k == nil or v == nil then return nil end
		out[k] = v
	end
	return out
end

-- key, stamp, record; nil when anything in the text is not as written
local function decode(text)
	local fields = {}
	for f in (text .. "~"):gmatch("([^~]*)~") do fields[#fields + 1] = f end
	if fields[1] ~= "v1" then return nil end
	local key, stamp, rec = nil, nil, { scanned = {} }
	for i = 2, #fields do
		local tag, rest = fields[i]:match("^(%a)/(.*)$")
		if not tag then return nil end
		if tag == "k" then key = cleanKey(rest)
		elseif tag == "t" then stamp = int(rest, 0, 4e9)
		elseif tag == "m" then rec.money = int(rest, 0, 1e13) if not rec.money then return nil end
		elseif tag == "x" then
			if #rest > 20 or not rest:match("^%u+$") then return nil end
			rec.class = rest
		elseif tag == "b" or tag == "n" then
			local bag, list = rest:match("^(%-?%d+)/(.*)$")
			bag = bag and int(bag, -1, 40)
			local slots = bag and keyed(list, 1, 200, entry)
			if not slots then return nil end
			local into = tag == "b" and "bags" or "bank"
			rec[into] = rec[into] or {}
			rec[into][bag] = slots
		elseif tag == "e" then rec.equipped = keyed(rest, 1, 19, entry) if not rec.equipped then return nil end
		elseif tag == "a" then rec.auctions = items(rest, entry) if not rec.auctions then return nil end
		elseif tag == "l" then
			local loaded, total, list = rest:match("^(%d+)/(%d+)/(.*)$")
			local got = list and items(list, entry)
			loaded, total = int(loaded, 0, 1e4), int(total, 0, 1e4)
			if not (got and loaded and total) then return nil end
			rec.mail = { items = got, loaded = loaded, total = total }
		elseif tag == "c" then
			local partial, list = rest:match("^([01])/(.*)$")
			local got = list and keyed(list, 1, 1e7, function(v) return int(v, 0, 1e10) end)
			if not got then return nil end
			rec.currencies = { list = got, partial = partial == "1" or nil }
		elseif tag == "s" then
			for item in (rest .. ","):gmatch("([^,]*),") do
				if item ~= "" then
					local kind, t = item:match("^(%a+)=(%d+)$")
					t = t and int(t, 0, 4e9)
					if not (kind and KINDS[kind] and t) then return nil end
					rec.scanned[kind] = t
				end
			end
		else
			return nil
		end
	end
	if not (key and stamp) then return nil end
	return key, stamp, rec
end
HB.Test.ItemRecordCodec = function() return encode, decode end

-- The record's text when it can go to the team: it encodes and fits LIMIT pieces under the
-- longest answer head. One that cannot is said once per session (chat when too big, the
-- error handler when it does not encode) and stays out of digests and answers, so peers
-- never ask for it.
local ANSWER_HEAD = "X|c|9999"
local unsendable = {}
local function sendable(key, rec)
	local ok, text = pcall(encode, key, rec)
	if ok and HB.SplitText(ANSWER_HEAD, text, LIMIT) then return text end
	if unsendable[key] then return nil end
	unsendable[key] = true
	if ok then HB.print(key .. ": its item record is too big to send to the team")
	else HB.ReportError("item data " .. key, text) end
end

-- ---------------------------------------------------------------- digests
-- The digest's messages go one at a time (the next once the game took the last), so
-- a big one never holds other team messages; a digest asked for meanwhile follows.
local lastDigest, digestTimer, draining, again = -math.huge, false, false, false
local sendDigest
local function drain(jobs, i)
	local job = jobs[i]
	if not job then
		draining = false
		if again then again = false sendDigest() end
		return
	end
	local function nextOne() C_Timer.After(0, function() drain(jobs, i + 1) end) end
	HB.Whisper(job.to, job.msg, nextOne, nextOne, stillGrouped(job.to))
end
function sendDigest()
	if draining then again = true return end
	local now = GetTime()
	if now - lastDigest < DIGEST_GAP then
		if not digestTimer then
			digestTimer = true
			C_Timer.After(DIGEST_GAP - (now - lastDigest), function() digestTimer = false sendDigest() end)
		end
		return
	end
	local peers = HB.TeamMembersInGroup("any")
	if #peers == 0 then return end
	lastDigest = now
	local msgs, cur = {}, "X|d|"
	for _, key in ipairs(sortedKeys(own())) do
		local k, rec = cleanKey(key), own()[key]
		local stamp = k and type(rec) == "table" and stampOf(rec) or 0
		if stamp > 0 and sendable(k, rec) then
			local piece = k .. "=" .. stamp
			local add = (cur == "X|d|" and "" or ",") .. piece
			if #cur + #add > MAX_MSG then
				msgs[#msgs + 1] = cur
				cur, add = "X|d|", piece
			end
			cur = cur .. add
		end
	end
	if cur ~= "X|d|" then msgs[#msgs + 1] = cur end
	local jobs = {}
	for _, p in ipairs(peers) do
		for _, msg in ipairs(msgs) do jobs[#jobs + 1] = { to = p, msg = msg } end
	end
	draining = true
	drain(jobs, 1)
end
local digestSoon = false
local function scheduleDigest(delay)
	if digestSoon then return end
	digestSoon = true
	C_Timer.After(delay or DIGEST_DELAY, function() digestSoon = false sendDigest() end)
end

-- ---------------------------------------------------------------- requests
-- Characters newer elsewhere wait in wanted (newest stamp, who has it); at most
-- MAX_ASKING requests are out at a time, each waiting ASK_LIFE seconds from when it
-- actually went out.
local asked = {}    -- sender:key -> time the request went out (0 while queued)
local wanted = {}   -- key -> { from = sender, stamp = n }
local function askKey(sender, key) return HB.Norm(sender) .. ":" .. key end
local function waitingAnswer(a)
	local t = asked[a]
	return t ~= nil and (t == 0 or GetTime() - t < ASK_LIFE)
end

local function askNext()
	local out = 0
	for a in pairs(asked) do
		if waitingAnswer(a) then out = out + 1 else asked[a] = nil end
	end
	for key, w in pairs(wanted) do
		if out >= MAX_ASKING then return end
		wanted[key] = nil
		local held = team()[key]
		local a = askKey(w.from, key)
		if own()[key] == nil and (not held or (held.stamp or 0) < w.stamp) and not waitingAnswer(a) and grouped(w.from) then
			out = out + 1
			asked[a] = 0
			HB.Whisper(w.from, "X|r|" .. key,
				function() asked[a] = nil C_Timer.After(0, askNext) end,
				function()
					if asked[a] ~= 0 then return end   -- dropped or answered meanwhile
					asked[a] = GetTime()
					C_Timer.After(ASK_LIFE + 1, askNext)   -- no answer: the room goes to the next
				end,
				stillGrouped(w.from))
		end
	end
end

local function onDigest(sender, body)
	local count = 0
	for _ in pairs(wanted) do count = count + 1 end
	for item in (body .. ","):gmatch("([^,]*),") do
		local key, stamp = item:match("^([^=]+)=(%d+)$")
		key, stamp = cleanKey(key), stamp and int(stamp, 0, 4e9)
		if key and stamp and own()[key] == nil then
			local held, w = team()[key], wanted[key]
			if (not held or (held.stamp or 0) < stamp) and (not w or w.stamp < stamp) and (w or count < MAX_WANTED) then
				if not w then count = count + 1 end
				wanted[key] = { from = sender, stamp = stamp }
			end
		end
	end
	askNext()
end

-- answers waiting to go out, one text at a time
local waiting, busy, nextId = {}, false, 0
local pump
local function finished()
	busy = false
	C_Timer.After(0, pump)
end
function pump()
	if busy or not waiting[1] then return end
	local job = table.remove(waiting, 1)
	local rec = own()[job.key]
	local text = type(rec) == "table" and grouped(job.to) and sendable(job.key, rec)
	if not text then return pump() end
	busy = true
	nextId = nextId % 9999 + 1
	HB.SendText(job.to, "X|c|" .. nextId, text, finished, finished,
		{ limit = LIMIT, check = stillGrouped(job.to), paced = true })
end

local function onRequest(sender, key)
	key = cleanKey(key)
	if not key or type(own()[key]) ~= "table" then return end
	for i = #waiting, 1, -1 do
		if HB.Norm(waiting[i].to) == HB.Norm(sender) and waiting[i].key == key then table.remove(waiting, i) end
	end
	waiting[#waiting + 1] = { to = sender, key = key }
	while #waiting > MAX_WAITING do table.remove(waiting, 1) end
	pump()
end

local function onPiece(sender, id, i, n, piece)
	local text = incoming:Add(HB.Norm(sender) .. ":" .. id, i, n, piece)
	if not text then return end
	local key, stamp, rec = decode(text)
	if not key then return end
	local a = askKey(sender, key)
	local t = asked[a]
	-- only the answer to a request that went out to that sender, in time
	if not (t and t > 0 and GetTime() - t < ASK_LIFE) then return end
	asked[a] = nil
	C_Timer.After(0, askNext)
	if own()[key] ~= nil then return end   -- this account's own character: local data only
	local held = team()[key]
	if held and (held.stamp or 0) >= stamp then return end
	team()[key] = { stamp = stamp, from = sender, data = rec }
	HB.Notify("TeamItemsChanged", key)
end

-- the regular digest (and the next requests): every DIGEST_EVERY seconds, sent only while team members are grouped
local function everyFewMinutes()
	C_Timer.After(DIGEST_EVERY, function()
		sendDigest()
		askNext()
		everyFewMinutes()
	end)
end

local function onMessage(sender, msg)
	if not grouped(sender) then return end
	local code, rest = msg:match("^X|(%a)|(.*)$")
	if code == "d" then onDigest(sender, rest)
	elseif code == "r" then onRequest(sender, rest)
	elseif code == "c" then
		local id, i, n, piece = rest:match("^(%d+)|(%d+)|(%d+)|(.*)$")
		if id then onPiece(sender, id, i, n, piece) end
	end
end

function M:OnEnable()
	if not HB.IsModuleOn("items") or not HB.IsForever() then return end
	self:RegisterComm("X", onMessage)
	self:RegisterEvent("GROUP_ROSTER_UPDATE", function() scheduleDigest(3) end)
	self:RegisterEvent("PLAYER_ENTERING_WORLD", function() scheduleDigest(5) end)
	self:RegisterCallback("ItemDataChanged", function() scheduleDigest() end)
	everyFewMinutes()
end
