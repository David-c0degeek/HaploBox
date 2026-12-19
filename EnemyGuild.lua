-- Enemy players, guild sync: the kill-on-sight list shared with the guild, with members on
-- HaploBox or on Spy Guild KOS Sync alike, in that addon's message format (prefix
-- "SpyGuildKOS", version 2: its serializer's text in its comm library's pieces; the contract
-- is tests/wire/spyguildkos.md). Only kill-on-sight entries go: a player's or a guild's name
-- and when it was put on or taken off. Sightings, places, statistics, the ignore list and
-- the team's names never do. The team's leader (or a toon outside the team) speaks for it;
-- every toon takes what the guild sends. Started and stopped by Enemy players.
local HB = HaploBox

local G = {}
HB.EnemyGuild = G

local PREFIX, VERSION = "SpyGuildKOS", 2
local HELLO_DELAY, HELLO_EVERY, JITTER = 20, 600, 4   -- seconds
local BATCH = 25            -- entries, removals or guilds in one list message
local CHUNK = 254           -- bytes of a message piece after its control byte
local FUTURE = 60           -- seconds a received time may be ahead before it counts as now
local QUIET, LONGEST = 15, 600   -- a member's list has ended after this long without a piece
-- what a received message may hold; over a bound the whole message is dropped
local SPOOL_MAX, SPOOLS_MAX, SPOOL_IDLE = 160 * 1024, 512 * 1024, 60
local DEPTH_MAX, PAIRS_MAX, VALUES_MAX, STRING_MAX, NAME_MAX = 5, 2000, 20000, 256, 64

-- blizzard: names-surname
local SEP = Constants and Constants.CharacterNameSeparatorConsts
	and Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR or " "
local WORD = "[^%s%p%c%d]+"

local PENDING_MAX = 4       -- replies waiting at once, to all members together
local COUNT_MAX = 1000000   -- a summary's entry count

local api, ticker, rosterHooked
local running, gen = false, 0   -- gen: which start a queued send or timer belongs to
local roster = {}       -- name key -> true: the guild's members
local heard = {}        -- name key -> when its last message piece came
local pending = {}      -- name key -> true while a reply to it waits
local spools, spooled = {}, 0   -- channel and name key -> { parts, size, at }; their bytes
local lastPeer, reconciled, collecting, listing
local otherVersion, dropped = 0, 0   -- messages of another version; messages over a bound or malformed
local guildAt       -- the guild guild sync started in
local rosterRead, rosterOf   -- whether the roster was read, and for which guild

-- the player's guild's name, or nil
-- blizzard: guild-roster
local function myGuild() return HB.Read("string", GetGuildInfo, "player") end

-- a member of the player's guild, by the roster the game sent for it
local function member(name)
	return rosterRead and rosterOf == myGuild() and roster[HB.Norm(name)] == true
end

-- what a start of guild sync holds, dropped: its queued sends, replies and exchanges
local function reset()
	gen = gen + 1
	collecting, listing, reconciled, lastPeer, spooled = nil, false, nil, nil, 0
	wipe(pending)
	wipe(spools)
	wipe(heard)
end

-- ---------------------------------------------------------------- serializer
local function escape(c)
	local n = c:byte()
	if n == 30 then return "~z" end
	if n <= 32 then return "~" .. string.char(n + 64) end
	if n == 94 then return "~}" end
	if n == 126 then return "~|" end
	return "~{"
end

local function put(v, out)
	local t = type(v)
	if t == "string" then
		out[#out + 1] = "^S" .. (v:gsub("[%c \94\126\127]", escape))
	elseif t == "number" then
		out[#out + 1] = "^N" .. string.format("%d", v)
	elseif t == "boolean" then
		out[#out + 1] = v and "^B" or "^b"
	elseif t == "table" then
		out[#out + 1] = "^T"
		for k, x in pairs(v) do
			put(k, out)
			put(x, out)
		end
		out[#out + 1] = "^t"
	end
end

local function serialize(v)
	local out = { "^1" }
	put(v, out)
	out[#out + 1] = "^^"
	return table.concat(out)
end

local UNESCAPE = { z = "\030", ["}"] = "^", ["|"] = "~", ["{"] = "\127" }
local function unescape(s)
	return (s:gsub("~(.)", function(c)
		if UNESCAPE[c] then return UNESCAPE[c] end
		assert(c:byte() >= 64 and c:byte() <= 96, "bad escape")
		return string.char(c:byte() - 64)
	end))
end

local function number(s)
	local n = s:match("^%-?%d+%.?%d*$") and tonumber(s)
	assert(n and n == n and n ~= math.huge and n ~= -math.huge, "bad number")
	return n
end

-- the value at token i, inside depth tables: the value and the next token; errors on a
-- malformed or oversized one
local function take(tokens, i, depth)
	local tok = assert(tokens[i], "short")
	local c, rest = tok[1], tok[2]
	if c == "S" then
		local s = unescape(rest)
		assert(#s <= STRING_MAX, "long string")
		return s, i + 1
	elseif c == "N" then
		return number(rest), i + 1
	elseif c == "F" then
		local e = tokens[i + 1]
		assert(e and e[1] == "f", "bad float")
		local n = number(rest) * 2 ^ number(e[2])
		assert(n == n and n ~= math.huge and n ~= -math.huge, "bad float")
		return n, i + 2
	end
	assert(rest == "", "bad value")
	if c == "B" or c == "b" then
		return c == "B", i + 1
	elseif c == "Z" then
		return nil, i + 1
	end
	assert(c == "T" and depth < DEPTH_MAX, "bad value")
	local t, n = {}, 0
	i = i + 1
	while true do
		local close = assert(tokens[i], "short")
		if close[1] == "t" then
			assert(close[2] == "", "bad table")
			return t, i + 1
		end
		local k, v
		k, i = take(tokens, i, depth + 1)
		v, i = take(tokens, i, depth + 1)
		n = n + 1
		assert(k ~= nil and n <= PAIRS_MAX, "bad table")
		t[k] = v
	end
end

-- one serialized value, or nil when the text is not one within the bounds
local function deserialize(s)
	s = s:gsub("[%c ]", "")
	if s:sub(1, 2) ~= "^1" or s:sub(-2) ~= "^^" then return nil end
	local body = s:sub(3, -3)
	if body:gsub("%^.[^^]*", "") ~= "" then return nil end
	local tokens = {}
	for c, rest in body:gmatch("%^(.)([^^]*)") do
		if #tokens >= VALUES_MAX then return nil end
		tokens[#tokens + 1] = { c, rest }
	end
	local ok, v, nxt = pcall(take, tokens, 1, 0)
	if ok and nxt == #tokens + 1 then return v end
end

-- ---------------------------------------------------------------- pieces
-- A text over 255 bytes goes in pieces: the first marked \001, the middle ones \002, the
-- last \003; a whole text starting with a byte 1-9 is marked \004.
local speaks

-- Each piece goes only while this start of guild sync runs (gen: a switch or another guild
-- starts over), this toon speaks for the team and a whisper's member is still in the guild;
-- else it and the rest of its text are dropped (onFail runs once).
local function send(payload, channel, target, onOk, onFail)
	local text, g, failed = serialize(payload), gen, false
	local function check()
		return not failed and running and gen == g and speaks() and myGuild() == guildAt
			and (not target or member(target))
	end
	local function fail()
		if failed then return end
		failed = true
		if onFail then onFail() end
	end
	if #text <= CHUNK + 1 then
		HB.SendLane(PREFIX, text, channel, target, onOk, fail, check)
		return
	end
	local n = math.ceil(#text / CHUNK)
	for i = 1, n do
		local mark = i == 1 and "\001" or i == n and "\003" or "\002"
		HB.SendLane(PREFIX, mark .. text:sub((i - 1) * CHUNK + 1, i * CHUNK), channel, target,
			i == n and onOk or nil, fail, check)
	end
end

local function dropSpool(key)
	local sp = spools[key]
	if not sp then return end
	spooled = spooled - sp.size
	spools[key] = nil
end

-- a received piece: the whole text once it is complete, else nil
local function assemble(msg, channel, from)
	local now = GetTime()
	heard[from] = now
	for key, sp in pairs(spools) do
		if now - sp.at > SPOOL_IDLE then dropSpool(key) end
	end
	local ctl = msg:byte(1)
	if #msg > 255 then dropped = dropped + 1 return nil end
	if not ctl or ctl > 9 then return msg end
	if ctl == 4 then return msg:sub(2) end
	local key = channel .. "\t" .. from
	if ctl == 1 then
		dropSpool(key)
		spools[key] = { parts = {}, size = 0 }
	elseif ctl ~= 2 and ctl ~= 3 then
		return nil
	end
	local sp = spools[key]
	if not sp then return nil end
	if #msg < 2 then
		dropSpool(key)
		dropped = dropped + 1
		return nil
	end
	sp.parts[#sp.parts + 1], sp.size, sp.at = msg:sub(2), sp.size + #msg, now
	spooled = spooled + #msg
	if sp.size > SPOOL_MAX then
		dropSpool(key)
		dropped = dropped + 1
		return nil
	end
	while spooled > SPOOLS_MAX do
		local stalest
		for k, s in pairs(spools) do
			if not stalest or s.at < spools[stalest].at then stalest = k end
		end
		dropSpool(stalest)
	end
	if ctl ~= 3 or not spools[key] then return nil end
	dropSpool(key)
	return table.concat(sp.parts)
end

-- ---------------------------------------------------------------- names and fields
-- A player's name as the guild sends it ("First-Surname" for a name with a surname) in the
-- game's form, or nil when it is not a character's name.
local function fromWire(s)
	if type(s) ~= "string" or #s > NAME_MAX then return nil end
	if s:match("^" .. WORD .. "$") then return s end
	local first, surname = s:match("^(" .. WORD .. ")%-(" .. WORD .. ")$")
	return first and (first .. SEP .. surname) or nil
end

local SEP_PATTERN = SEP:gsub("%W", "%%%0")
local function toWire(name) return (name:gsub(SEP_PATTERN, " "):gsub("%s+", "-")) end

local function guildName(s)
	return type(s) == "string" and #s > 0 and #s <= NAME_MAX and not s:find("[%c|,;]") and s or nil
end

-- a received time, whole seconds; one more than FUTURE seconds ahead of the server clock
-- counts as now
local function stamp(v)
	if type(v) ~= "number" or v < 0 or v ~= math.floor(v) then return nil end
	local now = HB.ServerTime()
	return v > now + FUTURE and now or v
end

-- ---------------------------------------------------------------- lists
function speaks()
	return IsInGuild() and (HB.IAmLeader() or not HB.IsTeamName(HB.UnitIdent("player")))
end

-- This toon's whole list to one member, in batches. One answer to a PULL goes at a time
-- (another is dropped; that member asks again at the next summary); own (a reconciliation,
-- at most one at a time) goes beside it.
local function sendList(to, onDone, own)
	if listing and not own then
		if onDone then onDone() end
		return
	end
	local g, done = gen, onDone
	if not own then listing = true end
	onDone = function()
		if gen ~= g then return end
		if not own then listing = false end
		if done then done() end
	end
	local entries, tombs, rules = {}, {}, {}
	api.each(function(kind, name, at, off)
		if kind == "g" then
			rules[#rules + 1] = { name, { at = at, on = not off } }
		elseif off then
			tombs[#tombs + 1] = { name = toWire(name), removed = at }
		else
			entries[#entries + 1] = { name = toWire(name), added = at }
		end
	end)
	local messages = {}
	for _, part in ipairs({ { "entries", entries }, { "tombs", tombs }, { "rules", rules } }) do
		local field, rows = part[1], part[2]
		for i = 1, #rows, BATCH do
			local batch = {}
			for j = i, math.min(i + BATCH - 1, #rows) do
				if field == "rules" then batch[rows[j][1]] = rows[j][2] else batch[#batch + 1] = rows[j] end
			end
			messages[#messages + 1] = { op = "LIST", v = VERSION, [field] = batch }
		end
	end
	for i, m in ipairs(messages) do
		send(m, "WHISPER", to, i == #messages and onDone or nil, i == #messages and onDone or nil)
	end
	if #messages == 0 and onDone then onDone() end
end

-- once per name key at a time, at most PENDING_MAX at once, after a random wait
local function later(from, fn)
	local n = 0
	for _ in pairs(pending) do n = n + 1 end
	if pending[from] or n >= PENDING_MAX then return end
	pending[from] = true
	local g = gen
	C_Timer.After(math.random() * JITTER, function()
		if not (running and gen == g) then return end
		fn(function() if gen == g then pending[from] = nil end end)
	end)
end

-- Both lists in step with one member whose summary matched this toon's: its list asked for
-- and taken, then this toon's sent to it. The member's list has ended once QUIET seconds
-- pass without a piece from it, counted from when the ask went out.
local function reconcile(to)
	if collecting then return end
	local from, op = HB.Norm(to), {}
	collecting = op
	local since
	local function check()
		if collecting ~= op then return end
		local idle = GetTime() - math.max(heard[from] or 0, since)
		if idle < QUIET and GetTime() - since < LONGEST then
			C_Timer.After(QUIET - idle, check)
			return
		end
		sendList(to, function() if collecting == op then collecting = nil end end, true)
	end
	send({ op = "PULL", v = VERSION }, "WHISPER", to, function()
		since = GetTime()
		C_Timer.After(QUIET, check)
	end, function() if collecting == op then collecting = nil end end)
end

local function onHello(pn, pt, to, from)
	local n, t = api.summary()
	lastPeer = to
	if pt > t or (pt == t and pn > n) then
		later(from, function(done) send({ op = "PULL", v = VERSION }, "WHISPER", to, done, done) end)
	elseif pt == t and pn == n and not reconciled then
		reconciled = true
		reconcile(to)
	end
end

-- ---------------------------------------------------------------- receiving
local function player(e, field)
	local name = type(e) == "table" and fromWire(e.name)
	local at = name and stamp(e[field])
	assert(at, "bad entry")
	return { "p", name, at, field == "removed" }
end

local function rule(guild, r)
	local name = guildName(guild)
	local at = name and type(r) == "table" and stamp(r.at)
	assert(at and (r.on == nil or type(r.on) == "boolean"), "bad guild rule")
	return { "g", name, at, not r.on }
end

-- a list of rows (keys 1 to n), or none
local function rows(t)
	if t == nil then return {} end
	assert(type(t) == "table", "bad list")
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	assert(n == #t, "bad list")
	return t
end

local function guildRules(t)
	assert(t == nil or type(t) == "table", "bad rules")
	return t or {}
end

-- the changes a list, change or guild message carries; errors on any bad field, so a message
-- is taken whole or not at all
local function changes(p)
	local out = {}
	if p.op == "LIST" then
		for _, e in pairs(rows(p.entries)) do out[#out + 1] = player(e, "added") end
		for _, e in pairs(rows(p.tombs)) do out[#out + 1] = player(e, "removed") end
		for guild, r in pairs(guildRules(p.rules)) do out[#out + 1] = rule(guild, r) end
	elseif p.op == "DELTA" then
		if p.add ~= nil then out[#out + 1] = player(p.add, "added") end
		if p.del ~= nil then out[#out + 1] = player(p.del, "removed") end
	elseif p.op == "GUILDKOS" and p.guild ~= nil then
		out[#out + 1] = rule(p.guild, p.rule)
	end
	return out
end

-- In another guild than the one sync started in: start over. No member is known until the
-- game sends that guild's roster (the one still readable may be the old guild's; see member).
local function guildChanged()
	if myGuild() == guildAt then return end
	reset()
	guildAt = myGuild()
end

local function onMessage(msg, channel, sender)
	guildChanged()
	if HB.IsTeamName(sender) or not (channel == "GUILD" or (channel == "WHISPER" and member(sender))) then
		return
	end
	local from = HB.Norm(sender)
	local text = assemble(msg, channel, from)
	if not text then return end
	local p = deserialize(text)
	if type(p) ~= "table" or type(p.op) ~= "string" then
		dropped = dropped + 1
		return
	end
	if p.v ~= VERSION then
		otherVersion = otherVersion + 1
		return
	end
	local guild = channel == "GUILD"
	if p.op == "HELLO" then
		local n, t = p.n, stamp(p.t)
		if guild and t and type(n) == "number" and n == math.floor(n) and n >= 0 and n <= COUNT_MAX and speaks() then
			onHello(n, t, sender, from)
		end
	elseif p.op == "PULL" then
		if not guild and speaks() then later(from, function(done) sendList(sender, done) end) end
	elseif p.op == "PING" then
		if guild and speaks() then
			later(from, function(done)
				local n, t = api.summary()
				send({ op = "PONG", v = VERSION, n = n, t = t, ver = "HaploBox" }, "WHISPER", sender, done, done)
			end)
		end
	else
		local ok, list = pcall(changes, p)
		if not ok then
			dropped = dropped + 1
			return
		end
		local any = false
		for _, c in ipairs(list) do any = api.take(c[1], c[2], c[3], c[4]) or any end
		if any then api.changed() end
	end
end

-- The roster, read when the game sends it, and at the first start (before any guild change
-- in this session).
-- blizzard: guild-roster
local function readRoster()
	-- stopped: read again at the next start
	if not running then rosterRead = false return end
	guildChanged()
	rosterRead, rosterOf = true, myGuild()
	wipe(roster)
	for i = 1, (GetNumGuildMembers()) or 0 do
		local name = HB.Read("string", GetGuildRosterInfo, i)
		if name then roster[HB.Norm(name)] = true end
	end
end

local function hello()
	if not (running and speaks()) then return end
	local n, t = api.summary()
	send({ op = "HELLO", v = VERSION, n = n, t = t }, "GUILD")
end

-- ---------------------------------------------------------------- the part's side
-- A kill-on-sight change this toon made: kind "p" a player, "g" a guild.
function G.Changed(kind, name, at, off)
	if not (running and speaks()) then return end
	if kind == "g" then
		send({ op = "GUILDKOS", v = VERSION, guild = name, rule = { at = at, on = not off } }, "GUILD")
	elseif off then
		send({ op = "DELTA", v = VERSION, del = { name = toWire(name), removed = at } }, "GUILD")
	else
		send({ op = "DELTA", v = VERSION, add = { name = toWire(name), added = at } }, "GUILD")
	end
end

-- Lists in step with the last member heard from; false when none was heard yet.
function G.SyncNow()
	if not (running and lastPeer and speaks()) then return false end
	reconcile(lastPeer)
	return true
end

-- a line for the window, or nil
function G.Status()
	local out = {}
	if otherVersion > 0 then out[#out + 1] = otherVersion .. " from another Spy Guild KOS Sync version ignored" end
	if dropped > 0 then out[#out + 1] = dropped .. " too large or malformed dropped" end
	return #out > 0 and ("Guild messages: " .. table.concat(out, "; ")) or nil
end

function G.Running() return running end

-- list: summary() -> live players, newest change; each(fn(kind, name, at, off)); take(kind,
-- name, at, off) -> true when taken; changed() after a message's changes were taken.
function G.StartSync(module, list)
	if running then return end
	if C_AddOns.IsAddOnLoaded("SpyGuildKOS") then
		HB.print("Enemy players: Spy Guild KOS Sync is loaded, so HaploBox's guild sync stays off until it is disabled.")
		return
	end
	api, running = list, true
	reset()
	guildAt = myGuild()
	if not rosterHooked then
		rosterHooked = true
		module:RegisterEvent("GUILD_ROSTER_UPDATE", readRoster)
	end
	if not rosterRead then readRoster() end
	HB.OnPrefix(PREFIX, onMessage)
	local g = gen
	C_Timer.After(HELLO_DELAY, function() if gen == g then hello() end end)
	ticker = C_Timer.NewTicker(HELLO_EVERY, hello)
end

function G.StopSync()
	if not running then return end
	running = false
	reset()
	HB.OnPrefix(PREFIX, nil)
	ticker:Cancel()
end

HB.Test.EnemyGuild = { serialize = serialize, deserialize = deserialize, fromWire = fromWire, toWire = toWire }
