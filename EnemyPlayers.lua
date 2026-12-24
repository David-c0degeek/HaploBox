-- Enemy players: the enemy players this toon sees on nameplates, as its target, focus or
-- mouseover and casting, and those the team's followers see, in a nearby list (the last
-- minute) and a last-hour list, kept in memory only; an ignore list and a kill-on-sight list
-- (players and whole guilds), saved for the account. Another enemy who comes into the nearby
-- list plays a sound. A kill-on-sight enemy seen gives an
-- alert and a sound, a mark over its nameplate and a line in its tooltip; a button by the
-- target frame puts the target (shift: its guild) on the list or takes it off. Wins (an enemy
-- this toon killed, PARTY_KILL) and losses (the enemy that dealt this toon's killing blow, from
-- the game's death recap) are saved per toon; a follower sends its counts to the leader, whose
-- lists show the team's sums. Only enemies seen in the last hour are counted.
-- A follower sends each sighting to the leader by addon whisper, with the name, level,
-- class, guild and zone alone. The kill-on-sight list may also be shared with the guild
-- (setting enemyGuildSync, EnemyGuild.lua). Off by default; with Spy loaded it stays off.
local HB = HaploBox
local S = HB.Style

local M = HB.NewModule("enemies", {
	title = "Enemy players",
	help = "Lists the enemy players the team sees, nearby and in the last hour, with an ignore list and a kill-on-sight list (alert, sound, nameplate mark, tooltip line, a button by the target frame). The window shows by itself in the Main view; the skull above the team frame or /hb enemies shows or hides it.",
	default = false,
	defaults = {
		enemyGuildSync = false,   -- share the kill-on-sight list with the guild
		enemiesCompact = false,   -- the small window: who is nearby, one line each
	},
	options = {
		combat = {
			{ "enemiesCompact", "toggle", "Small window: only who is nearby, one line each",
				help = "No tabs and no guild bar; the window can be made much smaller in unlock mode, with its own size. A /reload switches it." },
			{ "enemyGuildSync", "toggle", "Share the kill-on-sight list with my guild",
				help = "With guild members on HaploBox or on Spy Guild KOS Sync: only the names on the list and when they were put on or taken off. The team's leader speaks for the team. Off while Spy Guild KOS Sync is loaded." },
		},
	},
})

HB.Profiles.AccountKey("enemyIgnore")   -- the ignore list, the same in every profile
HB.Profiles.AccountKey("enemyKos")      -- the kill-on-sight list, the same in every profile

local NEARBY, HOUR = 60, 3600       -- seconds a sighting counts as nearby, and is kept
local SEEN_MAX, IGNORE_MAX, KOS_MAX = 200, 500, 500
local GUILD_MAX = 300               -- kill-on-sight entries taken from the guild
local REMOVAL_KEPT = 30 * 86400     -- seconds a kill-on-sight removal is kept
local ALERT_AGAIN = 60              -- seconds before the same enemy alerts again
local STATS_MAX, COUNT_MAX = 500, 99999   -- enemies with counts kept per toon; one count's top
local STATS_PIECES = 200   -- pieces of one whisper of a toon's whole counts
local FIELD_MAX, MSG_MAX = 64, 255  -- characters of a name, guild or zone, and of a message
local MAX_LEVEL = 80
local REREAD = 15                   -- seconds between reads of the plates, target and focus
local RELAY_WAITING, RELAY_GAP, RELAY_STALE = 5, 2, 30
local REDRAW = 5                    -- seconds between redraws while the window shows
local TOKENS = { target = true, focus = true, mouseover = true }
local W, ROW, PAD = 420, 34, HB.Style.INSET
local SMALL_W, SMALL_ROW = 220, 18   -- the small window's default width, and its one-line rows

local seen = {}     -- name key -> { key, name, level, class, guild, zone, at, by }
local plates = {}   -- nameplate tokens shown now
local relayedAt = {}   -- name key -> when this follower last sent it
local ignore        -- HaploBoxDB.enemyIgnore: name key -> { name, at, off }
local kos           -- HaploBoxDB.enemyKos: name key or "guild:" .. guild key -> { name, at, off, g }
                    -- (g: taken from the guild)
local alerted = {}  -- name key -> when its kill-on-sight alert last showed
local stats         -- HaploBoxCharDB.enemyStats: name key -> { name, w, l, at }
local teamStats = {}   -- leader: follower key -> name key -> { w, l }, this session's reports
local relay
local win, tab = nil, "nearby"
local compact   -- the small window, read once when the window is made
local queueRedraw

-- a name, guild or zone without the message separator and control characters, at most
-- FIELD_MAX characters; nil when there is nothing readable
local function clean(s)
	s = HB.CleanField(s)
	s = s and s:gsub("%c", ""):sub(1, FIELD_MAX)
	return s ~= "" and s or nil
end

-- -1 for a level the toon cannot judge (a skull), nil when unknown
local function levelOf(u)
	local n = HB.Read("number", UnitLevel, u)
	if n == -1 then return -1 end
	return n and n >= 1 and n <= MAX_LEVEL and math.floor(n) or nil
end

local function classOf(u)
	local ok, _, file = HB.PCall(UnitClass, u)
	return ok and HB.Readable(file, "string") or nil
end

local function size(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

-- drops sightings older than an hour, then the oldest past SEEN_MAX
local function prune()
	local now = GetTime()
	for key, e in pairs(seen) do
		if now - e.at > HOUR then seen[key] = nil end
	end
	for _ = SEEN_MAX + 1, size(seen) do
		local oldest
		for _, e in pairs(seen) do
			if not oldest or e.at < oldest.at then oldest = e end
		end
		seen[oldest.key] = nil
	end
	for _, t in ipairs({ relayedAt, alerted }) do
		for key in pairs(t) do
			if not seen[key] then t[key] = nil end
		end
	end
end

local function guildKey(guild) return guild and "guild:" .. guild:lower() end

-- an enemy player's name and guild on a unit token, when readable
local function enemyOn(u)
	if HB.Read("boolean", UnitIsPlayer, u) ~= true or HB.Read("boolean", UnitIsEnemy, "player", u) ~= true then return nil end
	return clean(HB.UnitIdent(u)), clean(HB.Read("string", GetGuildInfo, u))
end

-- which of a player's entries on the two lists decides: the later; at the same second a live
-- one over a removal, and a kill-on-sight one over an ignore
local function rank(e, id) return e.off and 0 or id == "k" and 2 or 1 end
local function decides(a, aid, b, bid)
	if a.at ~= b.at then return a.at > b.at end
	return rank(a, aid) > rank(b, bid)
end

-- The entry's name when it is on the list: not removed, and a player's entry on the other
-- list does not decide over it. Each list keeps only its own changes; which one a player is
-- on is worked out here, so the same changes give the same lists in any order.
local function live(list, key)
	local e = key and list[key]
	if not e or e.off then return nil end
	local id = list == kos and "k" or "i"
	local o = (id == "k" and ignore or kos)[key]
	if o and decides(o, id == "k" and "i" or "k", e, id) then return nil end
	return e.name
end

-- "player" or "guild" when that enemy is on the kill-on-sight list, else nil
local function kosWhy(name, guild)
	local key = HB.Norm(name)
	if live(kos, key) then return "player" end
	if live(kos, guildKey(guild)) then return "guild" end
	return nil
end

local function kosAlert(e)
	local why = kosWhy(e.name, e.guild)
	local now = GetTime()
	if not why or (alerted[e.key] and now - alerted[e.key] < ALERT_AGAIN) then return end
	alerted[e.key] = now
	HB.LeaderAlert("Kill on sight: " .. e.name .. (e.guild and (" <" .. e.guild .. ">") or "")
		.. (e.zone and (" - " .. e.zone) or "") .. (e.by and (" (seen by " .. e.by .. ")") or ""))
	HB.PlaySound("enemyKos")
end

-- Keeps a sighting; a field not read this time keeps what an earlier sighting read.
-- by: the follower who saw it. True when it was kept.
local function note(name, level, class, guild, zone, by)
	local key = HB.Norm(name)
	if not key or live(ignore, key) or HB.IsTeamName(name) then return false end
	local e = seen[key] or { key = key }
	seen[key] = e
	local near = e.at and GetTime() - e.at <= NEARBY   -- in the Nearby list before this sighting
	e.name, e.at, e.by = name, GetTime(), by
	e.level, e.class = level or e.level, class or e.class
	e.guild, e.zone = guild or e.guild, zone or e.zone
	kosAlert(e)
	-- a kill-on-sight enemy has its own sound, also while that one is off or waits its minute
	if not near and not kosWhy(e.name, e.guild) then HB.PlaySound("enemySeen") end
	prune()
	queueRedraw()
	return true
end

-- An enemy player on that unit token. Its name may be secret in combat: the sighting is
-- then skipped, and the next read of the plates after combat takes it.
local function read(u)
	local name, guild = enemyOn(u)
	if not name then return end
	local level, class = levelOf(u), classOf(u)
	local zone = clean(HB.Read("string", GetZoneText))
	if note(name, level, class, guild, zone) then
		seen[HB.Norm(name)].guid = HB.Read("string", UnitGUID, u) or seen[HB.Norm(name)].guid
		relay(name, level, class, guild, zone)
	end
end

local function readAll()
	for u in pairs(plates) do read(u) end
	read("target")
	read("focus")
	prune()
	queueRedraw()
end

-- ---------------------------------------------------------------- team
local toLeader
local sendStats

-- A follower sends a sighting new to it, or sent more than RELAY_STALE seconds ago.
function relay(name, level, class, guild, zone)
	local key = HB.Norm(name)
	if relayedAt[key] and GetTime() - relayedAt[key] < RELAY_STALE then return end
	local msg = "Ep|" .. name .. "|" .. (level and tostring(level) or "") .. "|" .. (class or "") .. "|"
		.. (guild or "") .. "|" .. (zone or "")
	if #msg <= MSG_MAX and toLeader(msg) then relayedAt[key] = GetTime() end
end

local function onSighting(sender, msg)
	if #msg > MSG_MAX or not HB.IAmLeader() or not HB.FromTeamHere(sender) then return end
	local name, level, class, guild, zone = msg:match("^Ep|([^|]+)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
	if not name or #name > FIELD_MAX or #guild > FIELD_MAX or #zone > FIELD_MAX
		or (name .. guild .. zone):find("%c") then return end
	if level == "-1" then
		level = -1
	elseif level == "" then
		level = nil
	else
		level = HB.WireNumber(level)
		if not level or level < 1 or level > MAX_LEVEL then return end
	end
	if class ~= "" and not class:match("^%u+$") then return end
	note(name, level, class ~= "" and class or nil, guild ~= "" and guild or nil, zone ~= "" and zone or nil,
		HB.ShortName(sender))
end

-- ---------------------------------------------------------------- wins and losses
-- one more win ("w") or loss ("l") against a sighted enemy; the oldest past STATS_MAX dropped.
-- A follower tells the leader: the one change, or its whole counts when one was dropped (the
-- leader holds at most STATS_MAX per follower and would refuse a new one).
local function count(e, kind)
	local s = stats[e.key] or { name = e.name, w = 0, l = 0 }
	stats[e.key] = s
	s[kind], s.at = math.min(s[kind] + 1, COUNT_MAX), time()
	local dropped = false
	for _ = STATS_MAX + 1, size(stats) do
		local oldest
		for key, t in pairs(stats) do
			if not oldest or t.at < stats[oldest].at then oldest = key end
		end
		stats[oldest], dropped = nil, true
	end
	local leader = not HB.IAmLeader() and HB.Leader()
	if dropped and leader then
		sendStats(leader)
	elseif not HB.IAmLeader() then
		toLeader("Es|" .. s.name .. "|" .. s.w .. "|" .. s.l .. "|" .. s.at)
	end
	queueRedraw()
end

-- an enemy player this toon killed: one it saw in the last hour, by its GUID
local function onPartyKill(attacker, target)
	if HB.secret(attacker) or HB.secret(target) or attacker ~= HB.Read("string", UnitGUID, "player") then return end
	for _, e in pairs(seen) do
		if e.guid == target then count(e, "w") return end
	end
end

-- this toon died: the killing blow's source in the game's death recap (its first event),
-- when that is an enemy player seen in the last hour
local function onDeath()
	local events = HB.Readable(HB.Call(HB.ReadField(C_DeathRecap, "GetRecapEvents", "function")), "table")
	local source = clean(HB.ReadField(events and events[1], "sourceName", "string"))
	local e = source and seen[HB.Norm(source)]
	if e then count(e, "l") end
end

-- A follower's counts against one enemy, dated by the follower's clock when they last
-- changed: { w, l, at }, or nil when malformed.
local function readCounts(w, l, at)
	w, l, at = HB.WireNumber(w), HB.WireNumber(l), HB.WireNumber(at)
	if not (w and l and at and w <= COUNT_MAX and l <= COUNT_MAX) then return nil end
	return { w = w, l = l, at = at }
end

-- whether counts c are newer than held counts o: the later change; in the same second the
-- higher (counts only grow between two changes)
local function newerCounts(o, c)
	if not o then return true end
	if c.at ~= o.at then return c.at > o.at end
	return c.w + c.l >= o.w + o.l
end

-- leader: a follower's counts against one enemy
local function onCounts(sender, msg)
	if #msg > MSG_MAX or not HB.IAmLeader() or not HB.FromTeamHere(sender) then return end
	local name, w, l, at = msg:match("^Es|([^|]+)|(%d+)|(%d+)|(%d+)$")
	local key = name and #name <= FIELD_MAX and not name:find("%c") and HB.Norm(name)
	local c = key and readCounts(w, l, at)
	if not c then return end
	local from = HB.Norm(sender)
	local t = teamStats[from] or {}
	teamStats[from] = t
	if not t[key] and size(t) >= STATS_MAX then return end
	if newerCounts(t[key], c) then t[key] = c end
	queueRedraw()
end

-- A whole text in paced pieces of one kind to one toon, one at a time: the receiver's
-- assembler starts a text over at its first piece, so two texts in flight would mix. A send
-- asked for meanwhile goes once the one under way ends, its text built (by build) then.
local sending = {}   -- kind .. "|" .. name key -> false while sending, or the head asked for next
local function sendWhole(kind, to, head, build, limit)
	local k = kind .. "|" .. HB.Norm(to)
	if sending[k] ~= nil then sending[k] = head return end
	local text = build()
	if not text then return end
	sending[k] = false
	local function ended()
		local again = sending[k]
		sending[k] = nil
		if again then sendWhole(kind, to, again, build, limit) end
	end
	HB.SendText(to, head, text, ended, ended,
		{ limit = limit, paced = true, check = function() return HB.TeamMemberHere(to) end })
end

-- A follower's whole counts to the leader that came into its group or greeted it (a leader
-- after a /reload has none): "<when built>;<name>,<w>,<l>,<at>;...". The leader takes them in
-- place of that follower's earlier ones, keeping only counts changed after (see onAllCounts).
function sendStats(to)
	sendWhole("Ea", to, "Ea", function()
		local out = { time() }
		for _, s in pairs(stats) do out[#out + 1] = s.name .. "," .. s.w .. "," .. s.l .. "," .. s.at end
		return #out > 1 and table.concat(out, ";") or nil
	end, STATS_PIECES)
end

local statsAssembler = HB.NewAssembler({ pieces = STATS_PIECES, ordered = true })
local function onAllCounts(sender, msg)
	if #msg > MSG_MAX or not HB.IAmLeader() or not HB.FromTeamHere(sender) then return end
	local i, n, piece = msg:match("^Ea|(%d+)|(%d+)|(.*)$")
	local text = i and statsAssembler:Add(HB.Norm(sender), i, n, piece)
	if not text then return end
	local built = HB.WireNumber(text:match("^(%d+);"))
	if not built then return end
	-- a one-change report newer than the text (sent while it was on its way) stays
	local mine, old = {}, teamStats[HB.Norm(sender)] or {}
	for name, w, l, at in text:gmatch(";([^,;|]+),(%d+),(%d+),(%d+)") do
		local key = #name <= FIELD_MAX and not name:find("%c") and HB.Norm(name)
		local c = key and readCounts(w, l, at)
		if c and size(mine) < STATS_MAX then mine[key] = newerCounts(old[key], c) and c or old[key] end
	end
	for key, o in pairs(old) do
		if not mine[key] and o.at >= built and size(mine) < STATS_MAX then mine[key] = o end
	end
	teamStats[HB.Norm(sender)] = mine
	queueRedraw()
end

-- wins and losses against an enemy: this toon's, plus the followers' reports on the leader
local function score(key)
	local s = stats[key]
	local w, l = s and s.w or 0, s and s.l or 0
	for _, t in pairs(teamStats) do
		if t[key] then w, l = w + t[key].w, l + t[key].l end
	end
	return w, l
end

-- ---------------------------------------------------------------- ignore and kill-on-sight lists
-- Each list keeps its removals too (off = true) so a team member that missed a change takes
-- the newer one (see newer). Times are the server clock, the same on every toon.
-- The team's toons whisper each change to the team members in the group; a team member
-- that comes into the group is sent a digest of both lists, and a toon whose lists differ
-- answers with its whole lists, which the other merges and answers once with its own.
local refreshMarks, refreshButton
local LIST_PIECES = 400   -- pieces of one whole-lists whisper; 1000 entries of 64-letter names fit
local CLOCK_SLACK = 300   -- seconds a change may be dated ahead of this toon's server clock

local function listOf(id) return id == "i" and ignore or kos end

-- The oldest entry pick(list, key, e) chooses goes, to make room; false when it chooses
-- none. When it decided over the player's entry on the other list, that one goes too, so
-- neither comes back to life.
local function makeRoom(list, pick)
	local oldest
	for key, e in pairs(list) do
		if pick(list, key, e) and (not oldest or e.at < list[oldest].at) then oldest = key end
	end
	if not oldest then return false end
	local id = list == kos and "k" or "i"
	local other = id == "k" and ignore or kos
	local o = other[oldest]
	if o and decides(list[oldest], id, o, id == "k" and "i" or "k") then other[oldest] = nil end
	list[oldest] = nil
	return true
end

-- whether a change is newer than entry e: the later time; at the same second a removal; then
-- the name sorting first, so two toons holding one key under two spellings settle on one
local function newer(e, at, off, name)
	if at ~= e.at then return at > e.at end
	if (off or false) ~= (e.off or false) then return off == true end
	return name < e.name
end

local function notLive(list, key) return not live(list, key) end
local function fromGuild(_, _, e) return e.g end

-- the oldest entry taken from the guild, and how many there are
local function guildEntries(list)
	local oldest, n = nil, 0
	for key, e in pairs(list) do
		if e.g then
			n = n + 1
			if not oldest or e.at < list[oldest].at then oldest = key end
		end
	end
	return oldest, n
end

-- One change into list id ("i" ignore, "k" kill on sight), unless the entry holds a newer
-- one or there is no room: true when it was taken (which list a player is on is worked out
-- by live). A full list makes room by its oldest entry not live, then its oldest from the
-- guild. A new entry from the guild (guild true) takes the place of the oldest from there
-- once GUILD_MAX came from there, and only when it is newer. An entry stays this team's
-- own when the guild changes it.
local function merge(id, key, name, at, off, guild)
	local list = listOf(id)
	local e = list[key]
	if e and not newer(e, at, off, name) then return false end
	if not e and guild then
		local oldest, n = guildEntries(list)
		if n >= GUILD_MAX then
			if at <= list[oldest].at then return false end
			makeRoom(list, function(_, k) return k == oldest end)
		end
	end
	if not e and size(list) >= (id == "i" and IGNORE_MAX or KOS_MAX) and not makeRoom(list, notLive)
		and not makeRoom(list, fromGuild) then return false end
	list[key] = { name = name, at = at, off = off or nil, g = guild and (not e or e.g) or nil }
	if live(ignore, key) then seen[key] = nil end
	return true
end

local function encode(id, key, e)
	return id .. (e.off and "0" or "1") .. (key:find("^guild:") and "g" or "p") .. e.at .. "," .. e.name
end

-- every entry of both lists, sorted, as sent whole; the same lists give the same text
local function listText()
	local out = {}
	for _, id in ipairs({ "i", "k" }) do
		for key, e in pairs(listOf(id)) do out[#out + 1] = encode(id, key, e) end
	end
	table.sort(out)
	return table.concat(out, ";")
end

local function digest(text)
	local h = 0
	for i = 1, #text do h = (h * 31 + text:byte(i)) % 2147483647 end
	return h
end

-- a team member's change, checked; true when it was taken
local function takeEntry(s)
	local id, on, kind, at, name = s:match("^([ik])([01])([pg])(%d+),([^,;|]+)$")
	at = HB.WireNumber(at)
	if not (id and at and at <= HB.ServerTime() + CLOCK_SLACK and #name <= FIELD_MAX and not name:find("%c"))
		or (id == "i" and kind == "g") then return false end
	local key = kind == "g" and guildKey(name) or HB.Norm(name)
	if not (key and merge(id, key, name, at, on == "0")) then return false end
	return id, key
end

local function toTeam(msg)
	if not HB.IsTeamName(HB.UnitIdent("player")) then return end
	for _, to in ipairs(HB.TeamMembersInGroup("any")) do
		HB.Whisper(to, msg, nil, nil, function() return HB.TeamMemberHere(to) end)
	end
end

-- the kill-on-sight entry as the guild sees it: off when removed or when the ignore list
-- decides over it, and the time of that change
local function effective(key, e)
	if live(kos, key) then return false, e.at end
	if e.off then return true, e.at end
	return true, ignore[key].at
end

-- A change this toon made or took from a team member, to the guild (when this toon speaks
-- for the team there): a kill-on-sight change, or an ignore that took a player off it.
local function publish(id, key)
	local e = kos[key]
	if not e or (id == "i" and (e.off or live(kos, key))) then return end
	local off, at = effective(key, e)
	HB.EnemyGuild.Changed(key:find("^guild:") and "g" or "p", e.name, at, off)
end

local function sendLists(to, answer)
	sendWhole("El", to, "El|" .. answer, listText, LIST_PIECES)
end

-- this toon's change, dated after the player's last one on either list (so it decides over
-- the other list's entry), and whispered to the team
local function change(id, key, name, on)
	local e, o = listOf(id)[key], listOf(id == "i" and "k" or "i")[key]
	local at = math.max(HB.ServerTime(), e and e.at + 1 or 0, o and o.at + 1 or 0)
	if not merge(id, key, name, at, not on) then return false end
	toTeam("Ek|" .. encode(id, key, listOf(id)[key]))
	publish(id, key)
	return true
end

local function changed()
	refreshMarks()
	refreshButton()
	queueRedraw()
end

local function setIgnored(name, key, on)
	if not change("i", key, name, on) then
		HB.print("Enemy players: the ignore list is full (" .. IGNORE_MAX .. ")")
		return
	end
	changed()
end

-- a player (key: its name key) or a whole guild (key: guildKey) on the kill-on-sight list or off
local function setKos(label, key, on)
	if not change("k", key, label, on) then
		HB.print("Enemy players: the kill-on-sight list is full (" .. KOS_MAX .. ")")
		return
	end
	HB.print("Enemy players: " .. label .. (on and " is kill on sight" or " is off the kill-on-sight list"))
	changed()
end

local function onChange(sender, msg)
	if #msg > MSG_MAX or not HB.FromTeamHere(sender) then return end
	local id, key = takeEntry(msg:sub(4))
	if not id then return end
	publish(id, key)
	changed()
end

-- Two toons that come into one group greet each other; then only the one whose name sorts
-- first answers, so their lists cross once.
local greeted = {}   -- name key -> when this toon sent it the digest
local GREET_CROSS = 30
local function onDigest(sender, msg)
	if #msg > MSG_MAX or not HB.FromTeamHere(sender) then return end
	if HB.Norm(sender) == HB.Norm(HB.Leader() or "") and not HB.IAmLeader() then sendStats(sender) end
	local d = HB.WireNumber(msg:match("^Eh|(%d+)$"))
	local key = HB.Norm(sender)
	if greeted[key] and GetTime() - greeted[key] < GREET_CROSS and HB.Norm(HB.UnitIdent("player")) > key then return end
	if d and d ~= digest(listText()) then sendLists(sender, "1") end
end

-- a team member's whole lists, merged; answered with this toon's when they still differ and
-- the sender asked (answer "1"), so two toons settle in one exchange
local assembler = HB.NewAssembler({ pieces = LIST_PIECES, ordered = true })
local function onLists(sender, msg)
	if #msg > MSG_MAX or not HB.FromTeamHere(sender) then return end
	local answer, i, n, piece = msg:match("^El|([01])|(%d+)|(%d+)|(.*)$")
	local text = answer and assembler:Add(HB.Norm(sender) .. answer, i, n, piece)
	if not text then return end
	local any = false
	for s in text:gmatch("[^;]+") do any = takeEntry(s) or any end
	if any then changed() end
	if answer == "1" and listText() ~= text then sendLists(sender, "0") end
end

-- the digest to each team member that came into the group since the last roster
local present = {}
local function greet()
	local now, d = {}, nil
	if HB.IsTeamName(HB.UnitIdent("player")) then
		for _, to in ipairs(HB.TeamMembersInGroup("any")) do
			now[HB.Norm(to)] = true
			if not present[HB.Norm(to)] then
				d = d or digest(listText())
				greeted[HB.Norm(to)] = GetTime()
				HB.Whisper(to, "Eh|" .. d, nil, nil, function() return HB.TeamMemberHere(to) end)
				if HB.Norm(to) == HB.Norm(HB.Leader() or "") and not HB.IAmLeader() then sendStats(to) end
			end
		end
	end
	present = now
end

-- a saved list with its entries checked (keyOf gives an entry's key from its name), at most max
local function loadList(dbKey, max, keyOf)
	local saved, out = HaploBoxDB[dbKey], {}
	if type(saved) == "table" then
		for key, e in pairs(saved) do
			if size(out) < max and type(e) == "table" and type(e.name) == "string" and #e.name <= FIELD_MAX
				and not e.name:find("[,;|%c]") and keyOf(key, e.name) == key and HB.Finite(e.at, 0, 2 ^ 31 - 1)
				and e.at == math.floor(e.at) and (e.off == nil or e.off == true) and (e.g == nil or e.g == true) then
				out[key] = { name = e.name, at = e.at, off = e.off, g = e.g }
			end
		end
	end
	return out
end
local function playerKey(_, name) return HB.Norm(name) end

local function oldRemoval(_, _, e) return e.off and e.at < HB.ServerTime() - REMOVAL_KEPT end
local function pruneRemovals()
	while makeRoom(kos, oldRemoval) do end
end

-- the kill-on-sight list as guild sync reads and changes it (see HB.EnemyGuild.StartSync)
local guildList = {
	summary = function()
		local n, t = 0, 0
		for key, e in pairs(kos) do
			if not key:find("^guild:") then
				local off, at = effective(key, e)
				t = math.max(t, at)
				if not off then n = n + 1 end
			end
		end
		return n, t
	end,
	each = function(fn)
		for key, e in pairs(kos) do
			local off, at = effective(key, e)
			fn(key:find("^guild:") and "g" or "p", e.name, at, off)
		end
	end,
	take = function(kind, name, at, off)
		local key = kind == "g" and guildKey(name) or HB.Norm(name)
		return key ~= nil and merge("k", key, name, at, off, true)
	end,
	changed = changed,
}
local function kosKey(key, label)
	if tostring(key):find("^guild:") then return guildKey(label) end
	return HB.Norm(label)
end

-- ---------------------------------------------------------------- marks, button, tooltip
local marks = {}   -- nameplate token -> its kill-on-sight mark
local button


-- a red "KOS" over the nameplate of a kill-on-sight enemy
-- blizzard: enemy-kos-plates
local function markPlate(u)
	local name, guild = enemyOn(u)
	local plate = name and kosWhy(name, guild) and HB.Call(C_NamePlate.GetNamePlateForUnit, u)
	local m = marks[u]
	if not (plate and HB.Skins.AnchorSafe(plate)) then
		if m then m:Hide() end
		return
	end
	if not m then
		m = UIParent:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
		m:SetText("KOS")
		m:SetTextColor(1, 0.2, 0.2)
		marks[u] = m
	end
	m:ClearAllPoints()
	m:SetPoint("BOTTOM", plate, "TOP", 0, 2)
	m:Show()
end
function refreshMarks()
	for u, m in pairs(marks) do if not plates[u] then m:Hide() end end
	for u in pairs(plates) do markPlate(u) end
end

-- the target frame in use: HaploBox's, else the game's
-- blizzard: enemy-kos-target
local function targetFrame() return HB.UnitFrame and HB.UnitFrame("target") or TargetFrame end

-- the button shows for an enemy player target: a click puts it on the kill-on-sight list or
-- takes it off, a shift-click its guild
function refreshButton()
	if not button then return end
	local name, guild = enemyOn("target")
	local frame = targetFrame()
	if not (name and frame and HB.Skins.AnchorSafe(frame)) then button:Hide() return end
	button.name, button.guild = name, guild
	button:ClearAllPoints()
	button:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 2)
	button:SetText(kosWhy(name, guild) and "KOS -" or "KOS +")
	button:Show()
end

local function onButton(self)
	local name, guild = self.name, self.guild
	if IsShiftKeyDown() then
		if not guild then HB.print("Enemy players: " .. name .. " is in no guild") return end
		setKos(guild, guildKey(guild), not live(kos, guildKey(guild)))
	else
		setKos(name, HB.Norm(name), not live(kos, HB.Norm(name)))
	end
end

local function buildButton()
	button = HB.UI.Button(UIParent, "KOS +", 48)
	button:Hide()
	button:SetScript("OnClick", onButton)
	button:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Kill on sight")
		GameTooltip:AddLine("Click: this player on the list or off it. Shift-click: the whole guild.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	button:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function onUnitTooltip(tip)
	if not (M.enabled and tip and tip.GetUnit) then return end
	local ok, _, unit = pcall(tip.GetUnit, tip)
	unit = ok and HB.Readable(unit, "string")
	if not unit then return end
	local name, guild = enemyOn(unit)
	local why = name and kosWhy(name, guild)
	if why then tip:AddLine(why == "guild" and ("Kill on sight: guild " .. guild) or "Kill on sight", 1, 0.2, 0.2) end
end

-- ---------------------------------------------------------------- window
local TABS = { { "nearby", "Nearby" }, { "hour", "Last hour" }, { "kos", "Kill on sight" }, { "ignored", "Ignored" } }

local function listed()
	local out = {}
	if tab == "ignored" or tab == "kos" then
		local list = tab == "kos" and kos or ignore
		for key, e in pairs(list) do
			if live(list, key) then
				out[#out + 1] = { key = key, name = e.name, ignored = tab == "ignored", kos = tab == "kos",
					guild = key:find("^guild:") and e.name or nil }
			end
		end
		table.sort(out, function(a, b) return a.key < b.key end)
		return out
	end
	local now, limit = GetTime(), tab == "nearby" and NEARBY or HOUR
	for _, e in pairs(seen) do
		if now - e.at <= limit then out[#out + 1] = e end
	end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	return out
end

local function levelText(level)
	if level == -1 then return "??" end
	return level and tostring(level) or "?"
end

local function rowMenu(r)
	local e = r.entry
	if not e then return end
	local rows
	if e.kos then
		rows = { { text = "Off the kill-on-sight list", pick = function() setKos(e.name, e.key, false) end } }
	elseif e.ignored then
		rows = { { text = "Stop ignoring", pick = function() setIgnored(e.name, e.key, false) end } }
	else
		rows = { { text = "Ignore", pick = function() setIgnored(e.name, e.key, true) end } }
		if not live(kos, e.key) then
			rows[#rows + 1] = { text = "Kill on sight", pick = function() setKos(e.name, e.key, true) end }
		end
		local g = guildKey(e.guild)
		if g and not live(kos, g) then
			rows[#rows + 1] = { text = "Kill on sight: guild " .. e.guild, pick = function() setKos(e.guild, g, true) end }
		end
	end
	HB.UI.ShowMenu(r, rows, { point = "TOPLEFT", relativePoint = "BOTTOMLEFT", width = 180 })
end

local function rowHeight() return compact and SMALL_ROW or ROW end

local function line(r)
	local fs = r:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	fs:SetPoint("RIGHT", -6, 0)
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(false)
	return fs
end

-- a row: the name, level and its details on two lines; in the small window one line
local function row(i)
	local r = win.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, win.content)
	r:SetSize(win.content:GetWidth(), rowHeight() - 2)
	r:SetPoint("TOPLEFT", 0, -(i - 1) * rowHeight())
	r:RegisterForClicks("RightButtonUp")
	S.Border(r)
	r.name = line(r)
	if compact then
		r.name:SetPoint("LEFT", 6, 0)
	else
		r.name:SetPoint("TOPLEFT", 6, -3)
		r.info = line(r)
		r.info:SetPoint("BOTTOMLEFT", 6, 3)
	end
	r:SetScript("OnClick", rowMenu)
	win.rows[i] = r
	return r
end

local function redraw()
	if not (win and win:IsShown()) then return end
	local list, now = listed(), GetTime()
	for i, e in ipairs(list) do
		local r = row(i)
		r.entry = e
		local cr, cg, cb = S.ClassColor(e.class)
		local listOnly = e.ignored or e.kos
		local label = e.kos and e.guild and ("<" .. e.guild .. ">") or e.name
		local name = (cr and S.ColorText(cr, cg, cb, label) or label) .. (listOnly and "" or ("  " .. levelText(e.level)))
		local kosMark = not listOnly and kosWhy(e.name, e.guild) and "|cffff3333KOS|r" or nil
		if compact then
			-- the mark first: a long name is cut at the window's edge
			r.name:SetText((kosMark and (kosMark .. " ") or "") .. name .. "  " .. HB.MinSec(now - e.at))
		else
			r.name:SetText(name)
			local parts = {}
			local w, l = score(e.key)
			if w + l > 0 then parts[#parts + 1] = "won " .. w .. ", lost " .. l end
			if not listOnly then
				parts[#parts + 1] = kosMark
				parts[#parts + 1] = e.guild and ("<" .. e.guild .. ">") or nil
				parts[#parts + 1] = e.zone
				parts[#parts + 1] = HB.MinSec(now - e.at) .. " ago"
				parts[#parts + 1] = e.by and ("seen by " .. e.by) or nil
			end
			r.info:SetText(table.concat(parts, " - "))
		end
		r:Show()
	end
	for i = #list + 1, #win.rows do win.rows[i].entry = nil win.rows[i]:Hide() end
	win.content:SetHeight(math.max(1, #list * rowHeight()))
	for _, b in ipairs(win.tabs) do
		b.highlight = b.id == tab
		b:Paint()
	end
	win.empty:SetShown(#list == 0)
	local guild = tab == "kos" and HB.EnemyGuild.Running()
	win.guild:SetShown(guild)
	win.guildNote:SetText(guild and HB.EnemyGuild.Status() or "")
end

local redrawNext = HB.NextFrame(redraw)
function queueRedraw()
	if win and win:IsShown() then redrawNext() end
end

-- one redraw loop while the window shows; a show while its timer waits only redraws
local ticking = false
local function tick()
	ticking = win:IsShown()
	if not ticking then return end
	redraw()
	C_Timer.After(REDRAW, tick)
end

-- the tabs share the window's width; the rows take the list's
local function fitWidth(w)
	if not w.content then return end
	local inner = w:GetWidth() - 2 * PAD
	local tw = #w.tabs > 0 and (inner - 6 * (#w.tabs - 1)) / #w.tabs
	for i, b in ipairs(w.tabs) do
		b:SetWidth(tw)
		b:SetPoint("TOPLEFT", PAD + (i - 1) * (tw + 6), -30)
	end
	w.content:SetWidth(inner - 12)
	for _, r in ipairs(w.rows) do r:SetWidth(inner - 12) end
end

-- The small window (enemiesCompact) is the Nearby list alone, with its own size; the
-- unlock element keeps the size key it is made with, so the choice waits for a /reload.
local function build()
	compact = HB.db.enemiesCompact == true
	local bounds = compact and HB.Profiles.ENEMIES_SMALL or HB.Profiles.ENEMIES
	win = HB.Unlock.Window("HaploBoxEnemyWindow", { id = "enemies", title = "Enemy players",
		stays = true, posKey = "enemiesPos", defaultPoint = { "CENTER", 260, 80 }, onShow = function() if ticking then redraw() else tick() end end,
		sizeKey = compact and "enemiesSmallSize" or "enemiesSize", size = compact and { SMALL_W, 160 } or { W, 360 },
		minSize = bounds.min, maxSize = bounds.max, onSize = fitWidth })
	win.rows, win.tabs = {}, {}
	for _, t in ipairs(compact and {} or TABS) do
		local b = HB.UI.Button(win, t[2], 90)
		b.id = t[1]
		b:SetScript("OnClick", function() tab = t[1] redraw() end)
		win.tabs[#win.tabs + 1] = b
	end
	win.scroll = HB.UI.ScrollArea(win)
	local top = compact and 28 or 58
	win.scroll:SetPoint("TOPLEFT", PAD, -top)
	win.scroll:SetPoint("BOTTOMRIGHT", -PAD - 10, compact and PAD or PAD + 26)
	win.content = CreateFrame("Frame", nil, win.scroll)
	win.content:SetSize(W - 2 * PAD - 12, 1)
	HB.Unlock.PlaceWindow(win)   -- its saved size, and the tabs and list fitted to it
	win.scroll:SetScrollChild(win.content)
	win.empty = win:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	win.empty:SetPoint("TOPLEFT", PAD, -top - 4)
	win.empty:SetPoint("RIGHT", -PAD, 0)
	win.empty:SetJustifyH("LEFT")   -- wraps in a narrow window
	win.empty:SetText(compact and "Nobody nearby." or "Nobody listed. Right-click a player to ignore them or mark them kill on sight.")
	win.guild = HB.UI.Button(win, "Sync with the guild", 140)
	win.guild:SetPoint("BOTTOMLEFT", PAD, PAD)
	win.guild:SetScript("OnClick", function()
		if not HB.EnemyGuild.SyncNow() then HB.print("Enemy players: no guild member with guild sync heard from yet") end
	end)
	win.guildNote = win:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	win.guildNote:SetPoint("LEFT", win.guild, "RIGHT", 8, 0)
	win.guildNote:SetPoint("RIGHT", -PAD, 0)
	win.guildNote:SetJustifyH("LEFT")
	win.guildNote:SetWordWrap(false)   -- cut short at the window's edge
end

-- shown in the Main view and hidden in a Follower view, until the layout holds a choice
local function wanted()
	local choice = HB.layout.enemiesShown
	if choice == nil then return HB.Profiles.LayoutKind() == "main" end
	return choice
end

-- the window as the layout in use wants it; unlock mode shows it either way
local function apply()
	HB.Unlock.PlaceWindow(win)
	local on, unlocked = wanted(), HB.Unlock.IsActive() == true
	win.previewing = unlocked and not on
	win:SetShown(on or unlocked)
	HB.Notify("EnemyWindowChanged")
end

local function choose(on)
	HB.layout.enemiesShown = on
	apply()
end
local function toggle() choose(not wanted()) end

HB.Test.Enemies = function() return win, seen, marks, button, stats, function(id, key) return live(listOf(id), key) end end

function M:OnEnable()
	if C_AddOns.IsAddOnLoaded("Spy") then
		HB.print("Enemy players: Spy is loaded, so HaploBox's enemy list stays off until Spy is disabled.")
		return
	end
	ignore = loadList("enemyIgnore", IGNORE_MAX, playerKey)
	kos = loadList("enemyKos", KOS_MAX, kosKey)
	HaploBoxDB.enemyIgnore, HaploBoxDB.enemyKos = ignore, kos
	pruneRemovals()
	C_Timer.NewTicker(3600, pruneRemovals)
	while select(2, guildEntries(kos)) > GUILD_MAX do makeRoom(kos, fromGuild) end
	stats = {}
	for key, s in pairs(type(HaploBoxCharDB.enemyStats) == "table" and HaploBoxCharDB.enemyStats or {}) do
		if size(stats) < STATS_MAX and type(s) == "table" and type(s.name) == "string" and HB.Norm(s.name) == key
			and HB.Finite(s.w, 0, COUNT_MAX) and HB.Finite(s.l, 0, COUNT_MAX) and HB.Finite(s.at, 0) then
			stats[key] = { name = s.name, w = math.floor(s.w), l = math.floor(s.l), at = math.floor(s.at) }
		end
	end
	HaploBoxCharDB.enemyStats = stats
	toLeader = HB.LeaderQueue("enemies", RELAY_WAITING, RELAY_GAP)
	self:RegisterEvent("NAME_PLATE_UNIT_ADDED", function(u) plates[u] = true read(u) markPlate(u) end)
	self:RegisterEvent("NAME_PLATE_UNIT_REMOVED", function(u)
		plates[u] = nil
		if marks[u] then marks[u]:Hide() end
	end)
	self:RegisterEvent("PLAYER_TARGET_CHANGED", function() read("target") refreshButton() end)
	self:RegisterEvent("PLAYER_FOCUS_CHANGED", function() read("focus") end)
	self:RegisterEvent("UPDATE_MOUSEOVER_UNIT", function() read("mouseover") end)
	self:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", function(u)
		if plates[u] or TOKENS[u] then read(u) end
	end)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function()
		readAll()
		refreshMarks()
		refreshButton()
	end)
	self:RegisterComm("Ep", onSighting)
	self:RegisterComm("Es", onCounts)
	self:RegisterComm("Ea", onAllCounts)
	self:RegisterComm("Ek", onChange)
	self:RegisterComm("Eh", onDigest)
	self:RegisterComm("El", onLists)
	self:RegisterEvent("GROUP_ROSTER_UPDATE", greet)
	greet()
	self:RegisterEvent("PARTY_KILL", onPartyKill)
	self:RegisterEvent("PLAYER_DEAD", function() C_Timer.After(1, onDeath) end)   -- the recap is built after the event
	self:RegisterSlash("enemies", toggle, "- show or hide the enemy players seen")
	build()
	win.close:SetScript("OnClick", function() choose(false) end)
	HB.EnemyWindow = { Toggle = toggle, Shown = wanted }
	buildButton()
	local types = Enum and Enum.TooltipDataType
	if types and types.Unit and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
		TooltipDataProcessor.AddTooltipPostCall(types.Unit, onUnitTooltip)
	end
	self:RegisterCallback("ProfileChanged", apply)
	self:RegisterCallback("SettingChanged", function(key, value)
		if key ~= "enemyGuildSync" then return end
		if value then HB.EnemyGuild.StartSync(self, guildList) else HB.EnemyGuild.StopSync() end
	end)
	if HB.db.enemyGuildSync then HB.EnemyGuild.StartSync(self, guildList) end
	C_Timer.NewTicker(REREAD, readAll)
	apply()
end
