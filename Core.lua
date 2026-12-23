-- HaploBox: multibox team helper. This file holds names, the leader and the team
-- state other files read, the addon message protocol (follow state, focus, stats,
-- team sync, whisper forwarding), invites, the settings, the slash commands, and the module registry every
-- feature file declares itself in (quests, loot, flights, the quest tracker and the
-- rest are modules in their own files).
-- Team.lua sets and edits the team, Party.lua draws the team frame, Options.lua the
-- options panel.
-- It avoids changing protected frames in combat and avoids known taint paths, but
-- it calls some Blizzard UI code, so it cannot promise never to taint.

local ADDON = ...
local HB = {}
_G.HaploBox = HB
-- Hooks the tests read; shipped code only defines entries here (tests/run.py checks).
HB.Test = {}

local PREFIX = "HaploBox"
local getMetadata = C_AddOns and C_AddOns.GetAddOnMetadata
local VERSION = getMetadata and getMetadata(ADDON, "Version") or "?"

-- The team roles. GAME_ROLE is the single validator: anything else is "no role".
HB.ROLES = { "tank", "healer", "dps" }
local GAME_ROLE = { tank = "TANK", healer = "HEALER", dps = "DAMAGER" }
local function validRole(r) return GAME_ROLE[r] and r or nil end
HB.ValidRole = validRole

-- Sound values: a SOUNDKIT name ("RAID_WARNING"), a sound kit id (8959),
-- a file id ("file:567397") or a file path ("Interface\\AddOns\\HaploBox\\Sounds\\x.ogg").
-- false or "" turns the sound off.

local DEFAULTS = {
	sounds = {
		followOn     = "IG_QUEST_LIST_OPEN",
		followOff    = "IG_QUEST_LIST_CLOSE",
		leaderAlert  = "RAID_WARNING",
		shareError   = "IG_QUEST_FAILED",
		inviteAccept = "IG_PLAYER_INVITE",
		mountOn      = false,
		mountOff     = false,
		whisperIn    = "TELL_MESSAGE",
		bagsFull     = false,
		ammoLow      = false,
		suppliesLow  = false,
		petAlert     = false,
		hazardSelf     = "file:567458",  -- played by the game: a file ID or path only (alarmclockwarning3.ogg)
		hazardFollower = "file:567399",  -- alarmclockwarning2.ogg
		aggroPulled    = "RAID_WARNING",
		enemyKos       = "RAID_WARNING",
		interactGlow   = false,
	},
	autoAcceptInvite    = true,   -- followers accept invites from the leader
	autoRoleCheck       = true,
	autoLeaveWithLeader = false,
	autoPartyRole       = true,   -- set my party and group finder role from my team role
	ammoLow             = "200",  -- leader: "low" at this many shots or fewer
	styleFont           = "fira", -- HaploBox frames and tooltips: "fira" (Fira Sans), another font of HB.Style.FONTS, or "game" (the game's standard font)
	styleAccent         = "teal", -- accent colour: "teal" or "class" (this character's class colour)
	questFacts          = "questie", -- where quest facts come from: "questie" (the installed QuestieDB) or "haplobox" (GuideFacts.lua)
	debug               = false,
}

HB.DEFAULTS = DEFAULTS

local SOUND_FALLBACK = {  -- SOUNDKIT ids from the 1.x client, used if the constant is missing
	IG_QUEST_LIST_OPEN = 875, IG_QUEST_LIST_CLOSE = 876, RAID_WARNING = 8959,
	READY_CHECK = 8960, IG_QUEST_FAILED = 847, IG_PLAYER_INVITE = 880, TELL_MESSAGE = 3081,
}

-- ---------------------------------------------------------------- helpers
local function secret(v) return issecretvalue and issecretvalue(v) end

-- v when it is a plain number (not secret, not NaN, not infinite) within lo..hi
-- (each bound optional, inclusive); otherwise nil
local function finite(v, lo, hi)
	if type(v) ~= "number" or secret(v) or v ~= v or v == math.huge or v == -math.huge then return nil end
	if (lo and v < lo) or (hi and v > hi) then return nil end
	return v
end
HB.Finite = finite
-- a usable number v moved into lo..hi; fallback (default nil) for anything else
function HB.Clamp(v, lo, hi, fallback)
	v = finite(v)
	if not v then return fallback end
	return math.min(hi, math.max(lo, v))
end

local function str(v)
	if v == nil or secret(v) or type(v) ~= "string" or v == "" then return nil end
	return v
end

-- a value the game lets addons read (not secret, not a secret table) of that Lua type,
-- else nil; ReadField: the same for one field of a readable table
local function readable(v, kind)
	local secretTable = rawget(_G, "issecrettable")  -- blizzard: secret-values
	if secret(v) or (type(v) == "table" and secretTable and secretTable(v)) then return nil end
	if type(v) == kind then return v end
end
HB.Readable = readable
function HB.ReadField(t, key, kind)
	t = readable(t, "table")
	return t and readable(t[key], kind)
end

-- fn's first result when fn is a function that runs without an error and that result is
-- not secret; else nil
function HB.Call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if ok and not secret(v) then return v end
end

-- fn's first result as HB.Call gives it, when it is of this kind; else nil
function HB.Read(kind, fn, ...) return readable(HB.Call(fn, ...), kind) end

-- A function that runs fn once on the next frame, however often it is called before then:
-- a burst of events does the work once.
function HB.NextFrame(fn)
	local pending = false
	return function()
		if pending then return end
		pending = true
		C_Timer.After(0, function()
			pending = false
			fn()
		end)
	end
end

-- This toon's rank in a skill line with its bonuses, 0 without the skill, the skill's name
-- when readable, and the rank without bonuses; nil when the client gives no readable answer
function HB.SkillRank(lineID)
	local ok, info = pcall(C_SkillInfo.GetSkillLineInfoByID, lineID)   -- blizzard: node-skill
	if not ok or secret(info) then return nil end
	if info == nil then return 0, nil, 0 end
	local rank, bonus, name = info.rank, info.modifier, info.name
	if secret(rank) or secret(bonus) or type(rank) ~= "number" then return nil end
	if secret(name) or type(name) ~= "string" then name = nil end
	return rank + (type(bonus) == "number" and bonus or 0), name, rank
end

-- pcall(fn, ...) when fn is a function, else false: for a caller that tells a failed
-- call from a nil result
function HB.PCall(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

-- true only when the game says the cursor holds nothing; false too when it cannot tell
function HB.CursorEmpty()
	local ok, kind = HB.PCall(GetCursorInfo)
	if not ok or kind ~= nil then return false end   -- a secret is not nil either
	if CursorHasItem == nil then return true end
	local okItem, has = pcall(CursorHasItem)
	return okItem and has == false
end

-- a whole number read from addon message text of at most 10 digits, else nil
function HB.WireNumber(s)
	local n = type(s) == "string" and #s <= 10 and tonumber(s:match("^%d+$"))
	return n and n < 2 ^ 31 and n or nil
end

-- true when the unit ("questnpc", "npc") is an NPC, not a player; unreadable is no
function HB.UnitIsNpc(unit)
	return HB.Read("boolean", UnitExists, unit) == true
		and HB.Read("boolean", UnitIsPlayer, unit) == false
end

-- the NPC or object ID in a readable GUID whose kind ("Creature", "GameObject") is in the
-- set kinds, else nil
function HB.NpcIDFromGUID(guid, kinds)
	local kind, _, _, _, _, id = strsplit("-", guid)
	return kinds[kind] and tonumber(id) or nil
end

-- the numbers in a text ("123, 456") as a set { [123] = true, [456] = true }
function HB.IdSet(s)
	local out = {}
	for id in tostring(s or ""):gmatch("%d+") do out[tonumber(id)] = true end
	return out
end

-- a text without its leading and trailing spaces
local function trim(s) return (s:match("^%s*(.-)%s*$")) end
HB.Trim = trim

-- seconds as minutes:seconds ("1:05"), whole seconds
function HB.MinSec(s)
	s = math.floor(s)
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local function print_(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff33ccffHaploBox|r " .. msg) end
local function debug(msg) if HB.db and HB.db.debug then print_("|cff888888" .. msg .. "|r") end end
HB.print, HB.debug, HB.secret, HB.Str = print_, debug, secret, str

-- A repeating error is worth telling at its 1st, 10th, 100th and 1000th time.
function HB.ReportDue(n) return n == 1 or n == 10 or n == 100 or n == 1000 end

-- An error caught where one failing handler must not stop the others: it goes to the
-- game's error handler (the error window or an error-catching addon), or to the chat
-- when that handler is missing or fails itself; a repeat only when due. HaploBox's own
-- catcher (HB.ErrorCatcher, while it is the installed handler) gets every one: it counts
-- them and limits what it passes on itself. A handler another addon wraps around it is
-- not it, so the catcher then counts the due ones only.
local CAUGHT_MAX = 200   -- different texts counted before the counts start again
local NOT_TEXT = {}      -- the one count of every error that is not a readable text
local caught, caughtTexts = {}, 0
local function reportError(where, err)
	local h = geterrorhandler and geterrorhandler()
	local text = type(err) == "string" and not secret(err)
	if not (h and h == HB.ErrorCatcher) then
		local key = text and err or NOT_TEXT
		if not caught[key] then
			if caughtTexts >= CAUGHT_MAX then caught, caughtTexts = {}, 0 end
			caughtTexts = caughtTexts + 1
		end
		caught[key] = (caught[key] or 0) + 1
		if not HB.ReportDue(caught[key]) then return end
	end
	if not (h and pcall(h, err)) then print_(where .. ": " .. (text and err or "(an error that is not text)")) end
end
HB.ReportError = reportError

-- WoW Forever: the Camelot game type, or interface 16000-19999
function HB.IsForever()
	if WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT then return true end
	local toc = GetBuildInfo and select(4, GetBuildInfo())
	return type(toc) == "number" and toc >= 16000 and toc < 20000
end
HB.TEXT_MAX = 200   -- what a text setting keeps

-- My realm without spaces or hyphens: the game's normalized name once it is readable
-- (after login), else the plain realm name.
-- Second value: it was the normalized name. nil when neither is readable.
local function realmName()
	local n = str(GetNormalizedRealmName and GetNormalizedRealmName())
	if n then return (n:gsub("[%s%-]", "")), true end
	local r = str(GetRealmName and GetRealmName())
	if r then return (r:gsub("[%s%-]", "")), false end
	return nil, false
end

-- My realm as in addon senders' names (realmName lowercased). The normalized name is
-- kept once read; the plain name is read again each time.
local realmKnown
local function myRealm()
	if realmKnown then return realmKnown end
	local r, normalized = realmName()
	if not r then return nil end
	r = r:lower()
	if normalized then realmKnown = r end
	return r
end

-- Names are compared case-insensitively. A realm suffix loses its spaces (addon
-- senders never have them, unit names may), and our own realm suffix is removed, so
-- "Name", "Name-MyRealm" and "Name-My Realm" match. Other realms stay distinct.
-- WoW Forever uses "Name Surname", normal realms "Name" or "Name-Realm".
function HB.Norm(name)
	name = str(name)
	if not name then return nil end
	name = trim(name):lower()
	local base, realm = name:match("^(.-)%-([^%-]+)$")
	if base and realm and base ~= "" then
		realm = realm:gsub("%s", "")
		name = (realm == myRealm() or realm == "") and base or (base .. "-" .. realm)
	end
	return name
end

-- The exact name a secure group header matches for that toon: UnitName plus
-- "-realm" when the game gives a realm. For a toon in my party the game's own
-- spelling is used, so capitals or a realm written differently in the team list do
-- not lose its row; for anyone else, the stored name without my own realm.
function HB.HeaderName(n)
	local key = HB.Norm(n)
	if not key then return n end
	for _, u in ipairs(HB.PartyUnits(true)) do
		if HB.Norm(HB.UnitIdent(u)) == key then
			local ok, name, server = pcall(UnitName, u)
			if ok and type(name) == "string" and not HB.secret(name) and name ~= "" then
				if type(server) == "string" and not HB.secret(server) and server ~= "" then return name .. "-" .. server end
				return name
			end
		end
	end
	local base = n:match("^(.-)%-.+$")
	if base and HB.Norm(n) == HB.Norm(base) then return base end
	return n
end

function HB.UnitIdent(unit)
	local ok, full = pcall(GetUnitName, unit, true)
	full = ok and str(full) or nil
	if not full then
		local ok2, first, second = pcall(UnitName, unit)
		first = ok2 and str(first) or nil
		second = ok2 and str(second) or nil
		if first then full = second and (first .. " " .. second) or first end
	end
	return full
end

function HB.Leader() return HaploBoxTeam and str(HaploBoxTeam.leader) end
function HB.IsLeaderName(name)
	local l = HB.Norm(HB.Leader())
	return l ~= nil and l == HB.Norm(name)
end
function HB.IAmLeader() return HB.IsLeaderName(HB.UnitIdent("player")) end

-- the screen's size in UI units, or nil before it has one
function HB.ScreenSize()
	local w, h = UIParent:GetWidth(), UIParent:GetHeight()
	if finite(w) and finite(h) and w > 0 and h > 0 then return w, h end
end

-- a team member who is in my group (someone to send team things to)
function HB.TeamMemberHere(name) return HB.IsTeamName(name) and HB.InGroup(name) end
-- a team member in my group, while I am in the team too (someone to take team things from)
function HB.FromTeamHere(sender) return HB.TeamMemberHere(sender) and HB.IsTeamName(HB.UnitIdent("player")) end

function HB.RoleOf(name)
	local roles = HaploBoxTeam and HaploBoxTeam.roles
	local key = HB.Norm(name)
	if not roles or not key then return nil end
	for n, role in pairs(roles) do
		if HB.Norm(n) == key then return validRole(role) end
	end
end
function HB.MyRole() return HB.RoleOf(HB.UnitIdent("player")) end

-- the sound set for an event, at most every half second per event unless force (a test)
local lastSound = {}
function HB.PlaySound(key, force)
	local v = HB.db.sounds[key]
	if not v or v == "" then return end
	local now = GetTime()
	if not force and (lastSound[key] or 0) > now then return end
	lastSound[key] = now + 0.5
	if type(v) == "number" then
		PlaySound(v, "Master")
	elseif type(v) == "string" then
		local fileId = v:match("^file:(%d+)$")
		if fileId then
			PlaySoundFile(tonumber(fileId), "Master")
		elseif v:find("[\\/]") then
			PlaySoundFile(v, "Master")
		else
			local kit = (SOUNDKIT and SOUNDKIT[v]) or SOUND_FALLBACK[v]
			if kit then PlaySound(kit, "Master") else debug("unknown sound " .. v) end
		end
	end
end

-- ---------------------------------------------------------------- sending
-- Addon messages share a per-prefix allowance (about 10, regaining 1 a second), and
-- a send over it fails. Every message goes through a queue that stays under that
-- allowance and retries a send the game turned down as throttled. A queued message
-- with a key (stats, focus) is replaced by a newer one with the same key.
local SEND_BURST, SEND_RATE, SEND_TRIES = 8, 1, 5
local SEND_RESULT = Enum and Enum.SendAddonMessageResult
local THROTTLED = {
	[(SEND_RESULT and SEND_RESULT.AddonMessageThrottle) or 3] = true,
	[(SEND_RESULT and SEND_RESULT.ChannelThrottle) or 8] = true,
}
local SEND_OK = (SEND_RESULT and SEND_RESULT.Success) or 0
local sendQueue, sendTokens, sendRefillAt, drainScheduled = {}, SEND_BURST, GetTime(), false

local function groupChannel()
	if not IsInGroup() then return nil end
	if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
	return IsInRaid() and "RAID" or "PARTY"
end

-- "ok", "throttled" or "fail". Older clients return nothing or a boolean.
local function rawSend(e)
	local channel = e.channel or (e.target and "WHISPER" or groupChannel())
	if not channel then return "fail" end
	local ok, r = pcall(C_ChatInfo.SendAddonMessage, e.prefix or PREFIX, e.msg, channel, e.target)
	if not ok or r == false then return "fail" end
	if r == nil or r == true or r == SEND_OK then return "ok" end
	if THROTTLED[r] then return "throttled" end
	return "fail"
end

local drainQueue
local function scheduleDrain()
	if drainScheduled then return end
	drainScheduled = true
	C_Timer.After(1 / SEND_RATE, function()
		drainScheduled = false
		drainQueue()
	end)
end

-- The guild lane (another addon's prefix, to the guild or a guild member) has that
-- prefix's own allowance, and goes only while no team message waits. Its messages to the
-- whole channel (short changes) go before its whispers (long lists); each kind keeps its order.
local LANE_BURST = 4
local laneTokens = LANE_BURST

-- the index of the next message to send, or nil while none waits or its allowance is spent
local function nextToSend()
	local lane, whisper
	for i, e in ipairs(sendQueue) do
		if not e.lane then return sendTokens >= 1 and i or nil end
		if e.target then whisper = whisper or i else lane = lane or i end
	end
	lane = lane or whisper
	return lane and laneTokens >= 1 and lane or nil
end

function drainQueue()
	local now = GetTime()
	local regained = (now - sendRefillAt) * SEND_RATE
	sendTokens = math.min(SEND_BURST, sendTokens + regained)
	laneTokens = math.min(LANE_BURST, laneTokens + regained)
	sendRefillAt = now
	while true do
		local i = nextToSend()
		if not i then break end
		local e = sendQueue[i]
		-- a check that no longer holds (the toon left the team or group) drops it unsent
		local okCheck, holds = true, true
		if e.check then okCheck, holds = pcall(e.check) end
		if not okCheck then reportError("send check", holds) end
		local result = (okCheck and holds) and rawSend(e) or "fail"
		e.tries = (e.tries or 0) + 1
		if result == "throttled" and e.tries < SEND_TRIES then
			if e.lane then laneTokens = 0 else sendTokens = 0 end
			break
		end
		table.remove(sendQueue, i)
		if e.lane then laneTokens = laneTokens - 1 else sendTokens = sendTokens - 1 end
		local after = e.onFail
		if result == "ok" then after = e.onOk else debug("send failed (" .. result .. "): " .. e.msg:sub(1, 40)) end
		if after then
			local ok, err = pcall(after)
			if not ok then reportError("send", err) end
		end
	end
	if sendQueue[1] then scheduleDrain() end
end

-- Drops queued messages: group ones (target nil) and/or whispers (all of them, or
-- only those to one name). Used when the group or the leader changes, so a late
-- message does not reach a group or toon it was not meant for. Each dropped message's
-- failure callback runs, so its sender can tell the player or clean up.
local function dropQueued(groupMsgs, whispers, onlyTo)
	local dropped = {}
	for i = #sendQueue, 1, -1 do
		local e = sendQueue[i]
		local hit = not e.lane and ((e.target and whispers and (not onlyTo or HB.Norm(e.target) == HB.Norm(onlyTo)))
			or (not e.target and groupMsgs))
		if hit then
			table.remove(sendQueue, i)
			table.insert(dropped, 1, e)
		end
	end
	for _, e in ipairs(dropped) do
		if e.onFail then
			local ok, err = pcall(e.onFail)
			if not ok then reportError("send", err) end
		end
	end
end

local function enqueue(msg, target, key, onFail, onOk, check, lane)
	if key then
		for _, e in ipairs(sendQueue) do
			if e.key == key then
				e.msg, e.target, e.onFail, e.onOk, e.check = msg, target, onFail, onOk, check
				return
			end
		end
	end
	local e = { msg = msg, target = target, key = key, onFail = onFail, onOk = onOk, check = check }
	if lane then e.lane, e.prefix, e.channel = true, lane.prefix, lane.channel end
	sendQueue[#sendQueue + 1] = e
	drainQueue()
end

-- Another addon's message on the guild lane: channel "GUILD", or "WHISPER" with target.
-- onOk runs once the game took it, onFail when it did not go out or check (made when it
-- goes) no longer held.
function HB.SendLane(prefix, msg, channel, target, onOk, onFail, check)
	enqueue(msg, target, nil, onFail, onOk, check, { prefix = prefix, channel = channel })
end

-- To the whole group (party, raid or instance chat).
local function send(msg, key)
	if not IsInGroup() then return end
	enqueue(msg, nil, key)
end
HB.SendGroup = send
-- To the group, with a check made when it actually goes out, a callback once sent
-- and one when the check failed or the send did not go out.
function HB.SendGroupChecked(msg, key, onOk, check, onFail)
	if not IsInGroup() then return end
	enqueue(msg, nil, key, onFail, onOk, check)
end

-- To one toon only, as an addon whisper. Never falls back to the group.
local function whisper(target, msg, onFail, onOk, check)
	target = str(target)
	if not target then
		if onFail then onFail() end
		return
	end
	enqueue(msg, target, nil, onFail, onOk, check)
end
HB.Whisper = whisper

-- the team's leader, when this toon follows it in the team and the leader is in the group
local function leaderToTell()
	if not HB.IsTeamName(HB.UnitIdent("player")) or HB.IAmLeader() then return nil end
	local leader = HB.Leader()
	if not leader or not HB.TeamMemberHere(leader) then return nil end
	return leader
end
HB.LeaderToTell = leaderToTell

-- A follower's addon whispers to the team's leader: add(msg) queues one, sent from the next
-- frame on and gap seconds apart, and returns true; false while this toon has no leader to
-- tell, or waiting messages are queued already. One still waiting when the leader changes
-- or leaves the group is not sent. name: the part, for the debug line of a dropped message.
function HB.LeaderQueue(name, waiting, gap)
	local queue, draining = {}, false
	local function drain()
		local msg = table.remove(queue, 1)
		if not msg then draining = false return end
		local leader = leaderToTell()
		if leader then
			whisper(leader, msg, nil, nil, function() return HB.Norm(leaderToTell() or "") == HB.Norm(leader) end)
		end
		C_Timer.After(gap, drain)
	end
	return function(msg)
		if not leaderToTell() then return false end
		if #queue >= waiting then
			debug(name .. ": a message to the leader dropped, " .. waiting .. " already waiting")
			return false
		end
		queue[#queue + 1] = msg
		if not draining then
			draining = true
			C_Timer.After(0, drain)
		end
		return true
	end
end

local function leaderAlert(text, color)
	if RaidNotice_AddMessage and RaidWarningFrame then
		RaidNotice_AddMessage(RaidWarningFrame, text, color or ChatTypeInfo["RAID_WARNING"])
	else
		UIErrorsFrame:AddMessage(text, 1, 0.2, 0.2)
	end
	print_(text)
end
HB.LeaderAlert = leaderAlert

local function shortName(name)
	return ((str(name) or "?"):gsub("%-.*$", ""))
end
HB.ShortName = shortName

-- a text field for an addon message: the separator "|" taken out; nil when not a string
function HB.CleanField(s)
	if type(s) ~= "string" or secret(s) then return nil end
	return (s:gsub("|", ""))
end

-- Turns a global format like "%s is already on that quest." into a Lua pattern.
local function formatToPattern(fmt)
	local p = fmt:gsub("%%%d+%$", "%%")                       -- "%1$s" -> "%s"
	p = p:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")        -- escape magic characters
	p = p:gsub("%%%%s", "(.+)"):gsub("%%%%d", "(%%d+)")       -- escaped "%s"/"%d" -> captures
	return "^" .. p .. "$"
end
HB.formatToPattern = formatToPattern

-- ---------------------------------------------------------------- group trust
-- Who is in my group. "solo"; "team" when every member is in the team list;
-- "mixed" when someone is not; "uncertain" when a name is not known yet (the game
-- reports "Unknown" for a moment after a join) or the unit count does not add up.
-- Also returns a key of the sorted names and the list of outsiders.
function HB.GroupStatus()
	if not IsInGroup() then return "solo", "", {} end
	local raid = IsInRaid()
	-- every slot, not only up to the group size: the count found is checked against
	-- GetNumGroupMembers below, so a gap in the raid tokens reads as "uncertain"
	local units = { "player" }
	for i = 1, raid and 40 or 4 do units[#units + 1] = raid and ("raid" .. i) or ("party" .. i) end
	local unknown = HB.Norm(UNKNOWNOBJECT or "Unknown")
	local keys, outsiders, seen, count, unsure = {}, {}, {}, 0, false
	for _, u in ipairs(units) do
		if UnitExists(u) then
			local name = HB.UnitIdent(u)
			local k = HB.Norm(name)
			if not k or k == unknown then
				unsure = true
			elseif not seen[k] then  -- in a raid, "player" is also one of the raid units
				seen[k] = true
				count = count + 1
				keys[#keys + 1] = k
				if not HB.IsTeamName(name) then outsiders[#outsiders + 1] = name end
			end
		end
	end
	if count ~= GetNumGroupMembers() then unsure = true end
	table.sort(keys)
	local key = table.concat(keys, ",")
	if unsure then return "uncertain", key, outsiders end
	return #outsiders > 0 and "mixed" or "team", key, outsiders
end

-- The group as "party:" or "raid:" with its sorted names, or nil when not in a group or
-- a name cannot be read yet: something that waits for a reply or a timer keeps it and
-- gives up when it differs.
function HB.GroupKey()
	if not IsInGroup() then return nil end
	local status, key = HB.GroupStatus()
	if status == "uncertain" then return nil end
	return (IsInRaid() and "raid:" or "party:") .. key
end

-- While this toon leads: its group (HB.GroupKey) and the leadership it holds (the
-- handover epoch), else nil. Something the leader keeps for a timer or a reply gives up
-- when it differs, also after leading passed away and back with no change of names.
function HB.LeadingKey()
	if not HB.IAmLeader() then return nil end
	local group = HB.GroupKey()
	return group and (group .. "#" .. tostring(HaploBoxTeam.leaderEpoch or 0)) or nil
end

local LOOT_NAMES = { freeforall = "free for all", group = "group loot", master = "master loot" }
local LOOT_ENUM = { freeforall = "Freeforall", group = "Group", master = "Masterlooter" }

-- The current loot method as "freeforall", "group", "master", another name, or nil when the
-- client cannot tell.
local function lootMethod()
	local reverse = {}
	if Enum and Enum.LootMethod then
		for k, v in pairs(LOOT_ENUM) do
			if Enum.LootMethod[v] ~= nil then reverse[Enum.LootMethod[v]] = k end
		end
	end
	for _, get in ipairs({ C_PartyInfo and C_PartyInfo.GetLootMethod or false, GetLootMethod or false }) do
		if get then
			local ok, m = pcall(get)
			if ok and m ~= nil then
				if type(m) == "string" then return m end
				return reverse[m] or ("method " .. tostring(m))
			end
		end
	end
	return nil
end
HB.LootMethod = lootMethod
HB.LOOT_NAMES, HB.LOOT_ENUM = LOOT_NAMES, LOOT_ENUM

-- true / false when the client can tell, nil when it cannot read the loot method
local function IsFFA()
	local m = lootMethod()
	if m == nil then return nil end
	return m == "freeforall"
end

-- ---------------------------------------------------------------- team sync
-- /hb team (on the leader, grouped): the current group becomes the team, in group
-- order, with the leader first. It is sent as M|<leader>|<name>=<role>;... A toon
-- applies it at once only when it comes from the leader this toon already has (set
-- here with /hb leader, the options button, /hb accept or the setup skill). From
-- anyone else it waits for /hb accept. A role the leader does not know is sent as
-- "none", and every toon keeps its own stored
-- role for that name. /hb role sends R|<role>|<name>.
local function clean(n) return (str(n) or ""):gsub("[|;=]", "") end
HB.CleanName = clean   -- a name for the team message: no | ; =

-- true only for a name in the accepted team order (a stored leader name alone is not
-- enough: with someone outside the team in the party, the leader must be one of us)
function HB.InTeamOrder(name)
	local k = HB.Norm(name)
	if not k then return false end
	for _, n in ipairs(HaploBoxTeam.order or {}) do if HB.Norm(n) == k then return true end end
	return false
end

-- the leader or a name in the team order; a stored role alone does not make someone part of the team
local function isTeamName(name) return HB.IsLeaderName(name) or HB.InTeamOrder(name) end
HB.IsTeamName = isTeamName

-- party1-4 that exist, in order (in a raid: my own subgroup); "player" first with withMe
local function partyUnits(withMe)
	local out = (withMe and UnitExists("player")) and { "player" } or {}
	for i = 1, 4 do
		local u = "party" .. i
		if UnitExists(u) then out[#out + 1] = u end
	end
	return out
end
HB.PartyUnits = partyUnits
-- The units of my group that exist, in order: party1-4, or raid1-N in a raid (the
-- raid units include the player). Empty solo.
local function groupUnits()
	if not IsInGroup() then return {} end
	if not IsInRaid() then return partyUnits() end
	local out = {}
	for i = 1, GetNumGroupMembers() do
		local u = "raid" .. i
		if UnitExists(u) then out[#out + 1] = u end
	end
	return out
end
HB.GroupUnits = groupUnits

-- The other team members in my group by name, never me, never outsiders. scope:
-- "party" (empty in a raid), "raid" (empty outside a raid) or "any".
local function teamMembersInGroup(scope)
	local out = {}
	if not IsInGroup() or (scope == "party" and IsInRaid()) or (scope == "raid" and not IsInRaid()) then return out end
	local me = HB.Norm(HB.UnitIdent("player"))
	for _, u in ipairs(groupUnits()) do
		local ident = HB.UnitIdent(u)
		if ident and isTeamName(ident) and HB.Norm(ident) ~= me then out[#out + 1] = ident end
	end
	return out
end
HB.TeamMembersInGroup = teamMembersInGroup

-- the party or raid unit of that name among the other members of my group, or nil
local function groupUnit(name)
	local key = HB.Norm(name)
	if not key then return nil end
	for _, u in ipairs(groupUnits()) do
		if HB.Norm(HB.UnitIdent(u)) == key then return u end
	end
	return nil
end
HB.GroupUnit = groupUnit

-- true for the player and party or raid member tokens (not pets, targets or nameplates)
function HB.IsGroupUnit(unit)
	return unit == "player" or (type(unit) == "string" and (unit:match("^party%d$") or unit:match("^raid%d+$"))) ~= nil
end

-- true when that name is in my current group (in a raid this toon's own name too,
-- since the raid units include the player)
local function inGroup(name) return groupUnit(name) ~= nil end
HB.InGroup = inGroup

-- A character's class file (MAGE, HUNTER...). Read from its unit when the game gives
-- it (the unit passed in, else the player or the group member of that name) and kept
-- in classCache, so it stays known while they are away or the unit is unreadable.
-- nil while never seen. The team frame, pets and supplies all use this one cache.
function HB.ClassOf(name, unit)
	local key = HB.Norm(name)
	if not key then return nil end
	HB.db.classCache = HB.db.classCache or {}
	if not unit then
		unit = HB.Norm(HB.UnitIdent("player")) == key and "player" or groupUnit(name)
	end
	if unit then
		local ok, _, file = pcall(UnitClass, unit)
		if ok and type(file) == "string" and not secret(file) and file:match("^%u+$") then
			HB.db.classCache[key] = file
			return file
		end
	end
	return HB.db.classCache[key]
end


local function refreshTeam()
	if HB.Profiles then HB.Profiles.Check() end  -- role changed: maybe another profile
	if HB.UpdateRoleControls then C_Timer.After(0.2, HB.UpdateRoleControls) end
	if HB.UpdateLeadButton then C_Timer.After(0.2, HB.UpdateLeadButton) end
	if HB.LayoutPartyFrame then HB.LayoutPartyFrame() end
	if HB.OnFollowStateChanged then HB.OnFollowStateChanged() end
	HB.Notify("TeamChanged")
end
HB.RefreshTeam = refreshTeam

-- Every leader change goes through here. Private messages still queued for the old
-- leader, and the leader's reply target, are dropped.
local function setLeader(name)
	if HB.Norm(name) ~= HB.Norm(HaploBoxTeam.leader) then
		if HaploBoxTeam.leader then dropQueued(false, true, HaploBoxTeam.leader) end
		HB.relays = nil
	end
	HaploBoxTeam.leader = name
end
HB.SetLeaderRaw = setLeader  -- Lead.lua: a handover keeps the team and its roles

-- ---------------------------------------------------------------- events
local f = CreateFrame("Frame")
local followEndPending, lastFollowAction

local handlers = {}
local enableModules  -- the module registry below fills this in
-- Team news for modules: notify(name, ...) runs every handler a module registered
-- with RegisterCallback. FollowChanged(sender, "S" or "X"): a team member started
-- or stopped following (not the answers to F|?). StatsChanged(name, new, old).
-- StyleChanged(): the player picked another font or accent (HB.Style).
-- SettingChanged(key, value, switching): a setting was changed, by hand or by a profile
-- switch (switching: ProfileChanged comes next and redraws every part, so a part skips a
-- redraw its ProfileChanged does anyway); each part acts on its own keys (HB.OptionEffects).
local callbacks = {}
local function notify(name, ...)
	for _, fn in ipairs(callbacks[name] or {}) do
		local ok, err = pcall(fn, ...)
		if not ok then reportError(name, err) end
	end
end
HB.Notify = notify  -- ProfileChanged(name): another profile or layout is in use, every part redraws (Profiles.lua)
-- TeamChanged(): the leader or a role changed (after the profile check)
-- UnitFramesPlaced(), CastBarsPlaced(): the unit frames or the cast bars were put in place
--   (the target's cast bar sits under the target frame, the frame's auras under the bar)
-- LootSlotClicked(slot): HaploBox's loot window looted that slot on a click (OwnLoot.lua)
-- PixelsChanged(): the window size or UI scale changed and every border was sized again (HB.Style)

-- Follow state of every team member: "S" following, "X" not following, plus who
-- they follow. Messages: F|S|<target> and F|X on a change, F|? asks everyone,
-- F|s|<target> / F|x answer it (lowercase never triggers the leader alert).
HB.followState, HB.followTarget = {}, {}
local myFollowTarget
local function setFollowState(name, state, target)
	local k = HB.Norm(name)
	if not k then return end
	target = state == "S" and str(target) or nil
	if HB.followState[k] == state and HB.followTarget[k] == target then return end
	HB.followState[k], HB.followTarget[k] = state, target
	if HB.OnFollowStateChanged then HB.OnFollowStateChanged() end
end
local function myFollowMsg(lower)
	local code = lastFollowAction == "BEGIN" and "S" or "X"
	if lower then code = code:lower() end
	if lastFollowAction == "BEGIN" and myFollowTarget then return "F|" .. code .. "|" .. myFollowTarget end
	return "F|" .. code
end

-- Focus of every team member: T|<name> when it changes, T| when cleared.
-- Answered together with the follow state on F|?.
HB.focus = {}
local function setFocus(name, target)
	local k = HB.Norm(name)
	if not k then return end
	target = str(target)
	if HB.focus[k] == target then return end
	HB.focus[k] = target
	if HB.OnFocusChanged then HB.OnFocusChanged() end
end
local function myFocusName()
	return HB.CleanField(str(UnitExists("focus") and HB.UnitIdent("focus") or nil))
end
local function focusMsg() return "T|" .. (myFocusName() or "") end

function handlers.PLAYER_FOCUS_CHANGED()
	setFocus(HB.UnitIdent("player"), myFocusName())
	send(focusMsg(), "T")
end

-- Level, XP, money and bag space of every team member. The game only gives these
-- for your own character, so each toon sends S| with STAT_FIELDS below
-- when one of them changes (at most once a second; ammo alone at most every 5 seconds)
-- and when asked with F|?. ammo is empty when unknown or not used.
HB.stats = {}
-- water, food and stones (conjured supplies, Supplies.lua) are empty when that part
-- is off.
-- pet (Pets.lua) is the pet state 0..5, empty when that part is off or nothing applies.
-- tspells, trecipes, tcost (Training.lua): class spells and recipes to learn now and their
-- cost in copper, empty when that part is off or not known. A field left out reads as unknown.
local STAT_FIELDS = { "lvl", "xp", "xpMax", "rest", "copper", "free", "slots", "ammo", "water", "food", "stones", "pet",
	"tspells", "trecipes", "tcost", "portals", "buffs" }
-- A Mage's city portals for the group, in the order of their bits in the stats' portals field,
-- with the teleport to the same city and the UiMapID both end on
HB.Portals = { { spell = 10059, teleport = 3561, map = 1453 }, { spell = 11416, teleport = 3562, map = 1455 },
	{ spell = 11418, teleport = 3563, map = 1458 }, { spell = 11419, teleport = 3565, map = 1457 },
	{ spell = 11420, teleport = 3566, map = 1456 }, { spell = 11417, teleport = 3567, map = 1454 } }
local SUPPLY_FIELDS = { water = true, food = true, stones = true }
local function num(v)
	if v == nil or secret(v) then return nil end
	return tonumber(v)
end

-- Free and total slots of the general bags (bags 0-4; quivers, ammo pouches and soul
-- bags hold one kind of item and do not count). nil when the client cannot tell.
function HB.BagSpace()
	local CC = C_Container
	local numSlots = CC and CC.GetContainerNumSlots
	local numFree = CC and CC.GetContainerNumFreeSlots
	if not numSlots or not numFree then return nil end
	local free, total = 0, 0
	for bag = 0, NUM_BAG_SLOTS or 4 do
		local okS, slots = pcall(numSlots, bag)
		local okF, n, family = pcall(numFree, bag)
		slots, n = okS and num(slots), okF and num(n)
		-- only general bags: quivers, ammo pouches and soul bags hold one kind of item
		if slots and n and (family == nil or secret(family) or family == 0) then
			total, free = total + slots, free + n
		end
	end
	return free, total
end
local bagSpace = HB.BagSpace

-- Money with coin icons and thousands commas; "" for anything but a plain number.
-- compact: 100g and up shows gold only, under 100g gold and silver (if any), under
-- 1g silver and copper.
-- coins (optional): 1 gold only, 2 gold and silver; with less money, the largest coin there is.
local function coin(kind) return "|TInterface\\MoneyFrame\\UI-" .. kind .. "Icon:0:0:1:0|t" end
local GOLD, SILVER, COPPER = coin("Gold"), coin("Silver"), coin("Copper")
-- a whole number with thousands commas: 1234567 -> "1,234,567"
function HB.Commas(n)
	local s = tostring(math.floor(n))
	local k
	repeat s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2") until k == 0
	return s
end
function HB.FormatMoney(copper, compact, coins)
	copper = finite(copper, 0)
	if not copper then return "" end
	copper = math.floor(copper)
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local parts, ranks = {}, {}
	local function add(rank, text) parts[#parts + 1], ranks[#ranks + 1] = text, rank end
	if g > 0 then add(1, HB.Commas(g) .. GOLD) end
	if compact and g >= 100 then return parts[1] end
	if (g > 0 and not compact) or s > 0 then add(2, s .. SILVER) end
	if not (compact and g > 0) then add(3, c .. COPPER) end
	while coins and #parts > 1 and ranks[#parts] > coins do parts[#parts] = nil end
	return table.concat(parts, " ")
end

-- Bags that suddenly read 0 free (during a loading screen, or for a moment while the
-- bags reload, e.g. after the Hearthstone) are not full: a drop to 0 counts only once
-- it has held for 2 seconds outside a loading screen; until then the last count stays.
local loadingScreen, zeroSince, steadyFree, steadyTotal = false, nil, nil, nil
local function steadyBagSpace()
	-- during a loading screen the bags are not read at all: the last reading stays
	if loadingScreen then return steadyFree, steadyTotal end
	local free, total = bagSpace()
	if free == 0 and total and total > 0 and steadyFree and steadyFree > 0 then
		local now = GetTime()
		if not zeroSince then
			zeroSince = now
			C_Timer.After(2.1, function() if HB.RecheckStats then HB.RecheckStats() end end)
		end
		if now - zeroSince < 2 then return steadyFree, steadyTotal end
	else
		zeroSince = nil
	end
	steadyFree, steadyTotal = free, total
	return free, total
end

-- ---------------------------------------------------------------- item info
-- The game's item info, shared by every part that names items. HB.ItemInfo(item) ->
-- name, quality, level, icon, price, classID, minLevel (the level it needs, 0 for none),
-- each nil when it cannot be read; item is
-- an id or a link (a link is passed as given, for its variant). While name, quality,
-- price or class cannot be read the game is asked to load the item, once per id per
-- session; HB.ItemLoading(id) is true until its answer comes, and the answer notifies
-- ItemInfoLoaded(id). HB.ItemClass(item) -> classID, subclassID from the instant info.
-- HB.ItemSpell(item) -> the name of the spell the item casts, nil while it cannot be read
-- (the game is then asked the same way) or when it casts none.
local itemLoading = {}   -- id -> true while asked, false once answered or refused
local function itemNum(v) return type(v) == "number" and not secret(v) and v or nil end
local function baseItemId(item)
	if type(item) == "number" then return item end
	return type(item) == "string" and tonumber(item:match("item:(%d+)") or item) or nil
end

local function askItem(id)
	if not id or itemLoading[id] ~= nil then return end
	itemLoading[id] = true   -- before the request: an answer during the call settles it
	local load = C_Item and C_Item.RequestLoadItemDataByID
	if not (load and pcall(load, id)) then itemLoading[id] = false end
end

function HB.ItemInfo(item)
	local get = C_Item and C_Item.GetItemInfo
	if not (get and item) then return nil end
	local r = { pcall(get, item) }
	local name = r[1] and type(r[2]) == "string" and not secret(r[2]) and r[2] or nil
	local quality, level, icon, price, classID, minLevel
	if r[1] then
		quality, level, price, classID, minLevel = itemNum(r[4]), itemNum(r[5]), itemNum(r[12]), itemNum(r[13]), itemNum(r[6])
		icon = not secret(r[11]) and r[11] or nil
	end
	if not (name and quality and price and classID) then askItem(baseItemId(item)) end
	return name, quality, level, icon, price, classID, minLevel
end

function HB.ItemLoading(id) return itemLoading[id] == true end

function HB.ItemSpell(item)
	local get = C_Item and C_Item.GetItemSpell
	if not (get and item) then return nil end
	local ok, name = pcall(get, item)
	if ok and type(name) == "string" and not secret(name) and name ~= "" then return name end
	askItem(baseItemId(item))
end

function handlers.ITEM_DATA_LOAD_RESULT(id)
	if itemLoading[id] then
		itemLoading[id] = false
		notify("ItemInfoLoaded", id)
	end
end

function HB.ItemClass(item)
	local instant = C_Item and C_Item.GetItemInfoInstant
	if not (instant and item) then return nil end
	local ok, _, _, _, _, _, classID, subclassID = pcall(instant, item)
	if not ok then return nil end
	return itemNum(classID), itemNum(subclassID)
end

-- a gear set's name, or nil when there is no such set (the game errors on an unknown ID)
-- blizzard: equipment-sets
function HB.EquipmentSetName(id)
	local ok, name = pcall(C_EquipmentSet.GetEquipmentSetInfo, id)
	return ok and name or nil
end

-- A spell's name, nil when the id or the answer is unreadable (secret, empty or not
-- a string).
function HB.SpellName(id)
	if secret(id) or id == nil then return nil end   -- secret first: no comparison on it
	local get = C_Spell and C_Spell.GetSpellName
	if not get then return nil end
	local ok, n = pcall(get, id)
	if ok and type(n) == "string" and not secret(n) and n ~= "" then return n end
	return nil
end

-- Does this character know a spell. mode nil: known; "book": known or in the
-- spellbook (no overrides); "pet": the pet knows it. false when it cannot be read.
function HB.SpellKnown(id, mode)
	local book, bank = C_SpellBook, Enum and Enum.SpellBookSpellBank
	if secret(id) or not (book and bank) then return false end
	local ok, v
	if mode == "book" then
		if not book.IsSpellKnownOrInSpellBook then return false end
		ok, v = pcall(book.IsSpellKnownOrInSpellBook, id, bank.Player, false)
	else
		if not book.IsSpellKnown then return false end
		ok, v = pcall(book.IsSpellKnown, id, mode == "pet" and bank.Pet or bank.Player)
	end
	return ok and not secret(v) and v == true
end

-- A game setting (CVar) as text, or as true/false; nil when it cannot be read.
function HB.CVar(name)
	local get = C_CVar and C_CVar.GetCVar
	if not get then return nil end
	local ok, v = pcall(get, name)
	return ok and type(v) == "string" and not secret(v) and v or nil
end
-- A game setting HaploBox holds while one of its switches is on: value set (want), or,
-- when the switch was just turned off (changed), the game's default back
function HB.HoldCVar(name, want, changed)
	if want ~= nil then
		C_CVar.SetCVar(name, want)
	elseif changed then
		C_CVar.SetCVar(name, C_CVar.GetCVarDefault(name))
	end
end

function HB.CVarBool(name)
	local get = C_CVar and C_CVar.GetCVarBool
	if not get then return nil end
	local ok, v = pcall(get, name)
	if not ok or secret(v) or type(v) ~= "boolean" then return nil end
	return v
end

-- Is this unit token (an aura's source, say) me or in my party or raid; false when
-- it cannot be read.
function HB.FromGroup(src)
	if secret(src) or not src then return false end
	return HB.Call(UnitIsUnit, src, "player") == true or HB.Call(UnitInParty, src) == true
		or HB.Call(UnitInRaid, src) ~= nil
end

-- This character's class file ("MAGE"), nil when unreadable.
function HB.MyClass()
	local ok, _, class = pcall(UnitClass, "player")
	return ok and type(class) == "string" and not secret(class) and class or nil
end

-- The server's clock in whole seconds (the local clock when the server's is not
-- there); one clock for everything sent between toons.
function HB.ServerTime()
	return math.floor((GetServerTime and GetServerTime()) or (time and time()) or 0)
end

-- A number for this login of the character that only grows, also across a /reload in
-- the same second (kept in HaploBoxCharDB[key]), so a toon's messages from two logins
-- can be told apart.
function HB.LoginEpoch(key)
	local saved = HaploBoxCharDB[key]
	local ok = type(saved) == "number" and saved >= 0 and saved < 2 ^ 31 and saved == math.floor(saved)
	local epoch = math.max(ok and saved + 1 or 0, HB.ServerTime())
	HaploBoxCharDB[key] = epoch
	return epoch
end

local AMMO_WEAPONS = { [2] = true, [3] = true, [18] = true }  -- weapon subclasses
local function slotId(name)
	if not GetInventorySlotInfo then return nil end
	local ok, id = pcall(GetInventorySlotInfo, name)
	return ok and num(id) or nil
end
local function itemId(slot)
	if not slot or not GetInventoryItemID then return nil end
	local ok, id = pcall(GetInventoryItemID, "player", slot)
	return ok and num(id) or nil
end
-- Ammo left: the count of the item in the ammo slot (the game counts every stack of
-- it in the bags). Nothing there: 0 when the ranged weapon takes ammo (bow, gun,
-- crossbow), else nil. nil also when the client or the item data cannot tell.
local function ammoCount()
	local slot = slotId("AmmoSlot")
	if not slot or not GetInventoryItemCount then return nil end
	if itemId(slot) then
		local ok, n = pcall(GetInventoryItemCount, "player", slot)
		return ok and num(n) or nil
	end
	local ranged = itemId(slotId("RangedSlot"))
	if not ranged then return nil end
	local classId, subId = HB.ItemClass(ranged)
	if classId ~= 2 or not subId then return nil end
	return AMMO_WEAPONS[subId] and 0 or nil
end

-- the toon gains no more experience: experience switched off, or at the level cap the
-- game's rules give
-- blizzard: game-rules
function HB.AtMaxLevel()
	if IsXPUserDisabled and IsXPUserDisabled() then return true end
	local rules = _G.GameRulesUtil
	if rules and rules.IsPlayerAtEffectiveMaxLevel then return rules.IsPlayerAtEffectiveMaxLevel() end
	return GetMaxPlayerLevel and UnitLevel("player") >= GetMaxPlayerLevel() or false
end

local function myStats()
	local s = { lvl = num(UnitLevel("player")) }
	if HB.AtMaxLevel() then
		s.xp, s.xpMax, s.rest = 0, 0, 0
	else
		s.xp, s.xpMax = num(UnitXP("player")), num(UnitXPMax("player"))
		s.rest = num(GetXPExhaustion and GetXPExhaustion()) or 0
	end
	s.copper = num(GetMoney and GetMoney())
	s.free, s.slots = steadyBagSpace()
	s.ammo = ammoCount()
	if HB.SupplyCounts then s.water, s.food, s.stones = HB.SupplyCounts() end
	if HB.PetState then s.pet = HB.PetState() end
	if HB.TrainingCounts then s.tspells, s.trecipes, s.tcost = HB.TrainingCounts() end
	local portals = 0
	for i, p in ipairs(HB.Portals) do
		if HB.SpellKnown(p.spell) then portals = portals + 2 ^ (i - 1) end
	end
	s.portals = portals > 0 and portals or nil
	if HB.BuffCasts then s.buffs = HB.BuffCasts() end
	return s
end

-- omit: keys left out (for comparing the rest)
local function statsMsg(s, omit)
	local t = {}
	for i, k in ipairs(STAT_FIELDS) do t[i] = (s[k] and not (omit and omit[k])) and tostring(math.floor(s[k])) or "" end
	return "S|" .. table.concat(t, "|")
end

local function setStats(name, s)
	local k = HB.Norm(name)
	if not k then return end
	local old = HB.stats[k]
	HB.stats[k] = s
	notify("StatsChanged", name, s, old)
end

local function onStats(sender, ...)
	if not inGroup(sender) then return end  -- a team member, and in my group
	local v, s = { ... }, {}
	for i, k in ipairs(STAT_FIELDS) do s[k] = tonumber(v[i]) end
	for k in pairs(SUPPLY_FIELDS) do  -- whole counts 0..9999, else unknown
		local n = s[k]
		if n and (n ~= math.floor(n) or n < 0 or n > 9999) then s[k] = nil end
	end
	if s.pet and (s.pet ~= math.floor(s.pet) or s.pet < 0 or s.pet > 5) then s.pet = nil end
	-- one bit per buff family this sender can cast; 0 is a report of none
	if s.buffs and s.buffs >= 2 ^ #HB.BuffFamilies then s.buffs = nil end
	for _, k in ipairs(STAT_FIELDS) do  -- every other field: a whole number, not negative
		local n = s[k]
		local max = k == "copper" and 1e11 or 2147483647   -- the gold cap is 9,999,999 gold
		if n and (n ~= math.floor(n) or n < 0 or n > max) then s[k] = nil end
	end
	setStats(sender, s)
end

local statsPending, lastStatsMsg = false, nil
-- Stats go to the whole group while it is just the team. With someone else in the
-- party they go by whisper to each team member in it, never to the outsider (owner
-- decision: an outsider changes nothing for the team). In a raid, or while the group
-- is not certain yet, a follower sends them to the leader alone and the leader sends
-- none. Each queued copy is checked again when it goes out.
local function mixedParty() return HB.GroupStatus() == "mixed" and not IsInRaid() end
local lastStatsSent  -- the stats in lastStatsMsg
local function sendStats()
	lastStatsSent = myStats()
	lastStatsMsg = statsMsg(lastStatsSent)
	if not IsInGroup() then return end
	if HB.GroupStatus() == "team" then
		enqueue(lastStatsMsg, nil, "S", nil, nil, function() return HB.GroupStatus() == "team" end)
		return
	end
	if mixedParty() then
		if not isTeamName(HB.UnitIdent("player")) then return end
		for _, name in ipairs(teamMembersInGroup("party")) do
			-- its own key: a copy from the leader-only route (raid, uncertain) never
			-- merges into this one and keeps the wrong check
			enqueue(lastStatsMsg, name, "Sm>" .. HB.Norm(name), nil, nil, function()
				return mixedParty() and isTeamName(HB.UnitIdent("player")) and isTeamName(name) and inGroup(name)
			end)
		end
		return
	end
	if HB.IAmLeader() then return end
	local leader = HB.Leader()
	if not leader or not inGroup(leader) then return end
	enqueue(lastStatsMsg, leader, "S>" .. HB.Norm(leader), nil, nil, function()
		return HB.GroupStatus() ~= "team" and HB.Norm(HB.Leader() or "") == HB.Norm(leader) and inGroup(leader)
			and not HB.IAmLeader()
	end)
end
-- Every shot changes the ammo count, so a change in ammo alone goes out at most every
-- 5 seconds (the last count always follows); running out goes at once.
-- Supply counts alone wait for the end of combat (no extra messages in a fight);
-- any other change carries the newest counts with it.
local AMMO_EVERY = 5
local AMMO_AND_SUPPLIES = { ammo = true, water = true, food = true, stones = true }
local lastStatsAt, ammoWait, supplyWait = nil, false, false
local function flushStats()
	local s = myStats()
	local msg = statsMsg(s)
	if msg == lastStatsMsg then supplyWait = false return end
	local last = lastStatsSent
	if last and statsMsg(s, AMMO_AND_SUPPLIES) == statsMsg(last, AMMO_AND_SUPPLIES) then
		if s.ammo ~= last.ammo then
			local wait = lastStatsAt and (lastStatsAt + AMMO_EVERY - GetTime()) or 0
			if s.ammo ~= 0 and wait > 0 then
				if not ammoWait then
					ammoWait = true
					C_Timer.After(wait, function() ammoWait = false flushStats() end)
				end
				return
			end
		elseif InCombatLockdown() then
			supplyWait = true
			return
		end
	end
	supplyWait = false
	lastStatsAt = GetTime()
	sendStats()
end
local function updateMyStats()
	setStats(HB.UnitIdent("player"), myStats())
	if statsPending then return end
	statsPending = true
	C_Timer.After(1, function()
		statsPending = false
		flushStats()
	end)
end
HB.RecheckStats = updateMyStats
function handlers.PLAYER_LEAVING_WORLD() loadingScreen = true end
for _, e in ipairs({ "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION", "PLAYER_MONEY",
	"BAG_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "SPELLS_CHANGED" }) do
	handlers[e] = updateMyStats
end
function handlers.UNIT_INVENTORY_CHANGED(unit)
	if unit == "player" then updateMyStats() end
end
-- item data that arrives late can tell whether the ranged weapon takes ammo
handlers.GET_ITEM_INFO_RECEIVED = updateMyStats

-- ---------------------------------------------------------------- text over addon whispers
-- Long text goes to one toon in pieces: one addon message holds at most 255 bytes,
-- and a receiver joins at most 10 pieces unless the kind says more. Used by whisper
-- forwarding (Whispers.lua) and the team's item data (ItemSync.lua).
local MAX_MSG, MAX_PIECES = 255, 10

-- Pieces for head|i|n|piece, each within MAX_MSG; nil when it cannot fit.
local function splitText(head, text, limit)
	if #head >= MAX_MSG then return nil end
	-- a piece holds fewer than MAX_MSG - #head characters, so no fewer pieces can fit
	for n = math.max(1, math.ceil(#text / (MAX_MSG - #head))), limit or MAX_PIECES do
		local room = MAX_MSG - #head - #("|" .. n .. "|" .. n .. "|")
		if room < 1 then return nil end
		local pieces, pos = {}, 1
		repeat
			local stop = pos + room - 1
			-- never cut inside a UTF-8 character; a character that does not fit at all fails
			while stop >= pos and stop < #text and text:byte(stop + 1) >= 0x80 and text:byte(stop + 1) < 0xC0 do
				stop = stop - 1
			end
			if stop < pos and pos <= #text then return nil end
			pieces[#pieces + 1] = text:sub(pos, stop)
			pos = stop + 1
		until pos > #text or #pieces > n
		if #pieces <= n then return pieces end
	end
	return nil
end
HB.SplitText = splitText

-- Whispers text to one toon in pieces. onFail runs once if any piece fails; onDone
-- runs once when the game has taken every piece. opts (optional): limit, the most
-- pieces (default 10); check, asked again when each piece goes out (false fails the
-- text); paced, one piece in the queue at a time, the next only once the game took
-- the last, so other messages are not held behind a long text.
local function sendText(target, head, text, onFail, onDone, opts)
	opts = opts or {}
	local pieces = splitText(head, text or "", opts.limit)
	local failed, left = false, pieces and #pieces or 0
	local function fail()
		if failed then return end
		failed = true
		if onFail then onFail() end
	end
	if not pieces then fail() return end
	local function piece(i) return head .. "|" .. i .. "|" .. #pieces .. "|" .. pieces[i] end
	if opts.paced then
		local function sendPiece(i)
			if failed then return end
			whisper(target, piece(i), fail, function()
				if i == #pieces then
					if not failed and onDone then onDone() end
				else
					C_Timer.After(0, function() sendPiece(i + 1) end)
				end
			end, opts.check)
		end
		sendPiece(1)
		return
	end
	local function ok()
		left = left - 1
		if left == 0 and not failed and onDone then onDone() end
	end
	for i = 1, #pieces do whisper(target, piece(i), fail, ok, opts.check) end
end

HB.SendText = sendText

-- Puts text sent in pieces ("piece i of n") back together; one assembler per kind of
-- message. opts: pieces (most pieces in one text, default as SplitText), idle and
-- life (seconds after the last and the first piece before an unfinished text is
-- dropped, default 60 and 900), keep (most unfinished texts held; the oldest goes,
-- default 8). By default pieces may come in any order and a repeated piece is
-- ignored. ordered = true is for texts without an id: piece 1 starts that key over,
-- and the text ends with piece n, whole or dropped.
-- :Add(key, i, n, piece) returns the whole text once it is complete, else nil.
function HB.NewAssembler(opts)
	opts = opts or {}
	local most, idle, life = opts.pieces or MAX_PIECES, opts.idle or 60, opts.life or 900
	local keep, ordered = opts.keep or 8, opts.ordered
	local held = {}
	local function start(key, n, now)
		if not held[key] then  -- a key started over keeps its place; a new one may need room
			local count, oldest, oldestKey = 0, nil, nil
			for k, x in pairs(held) do
				count = count + 1
				if not oldest or x.last < oldest then oldest, oldestKey = x.last, k end
			end
			if count >= keep then held[oldestKey] = nil end
		end
		held[key] = { first = now, last = now, n = n, pieces = {}, count = 0 }
		return held[key]
	end
	local function finish(key, a, n)
		held[key] = nil
		for j = 1, n do if not a.pieces[j] then return nil end end
		return table.concat(a.pieces, "", 1, n)
	end
	local A = {}
	function A:Add(key, i, n, piece)
		i, n = tonumber(i), tonumber(n)
		if not i or not n or n < 1 or n > most or i < 1 or i > n then return nil end
		if ordered and n == 1 then return piece end
		local now = GetTime()
		for k, x in pairs(held) do
			if now - x.last > idle or now - x.first > life then held[k] = nil end
		end
		local a = held[key]
		if ordered then
			if i == 1 or not a then a = start(key, n, now) end
			a.pieces[i], a.last = piece, now
			if i < n then return nil end
			return finish(key, a, n)
		end
		if n == 1 and not a then return piece end
		a = a or start(key, n, now)
		if a.n ~= n or a.pieces[i] then return nil end
		a.pieces[i], a.count, a.last = piece, a.count + 1, now
		if a.count < n then return nil end
		return finish(key, a, n)
	end
	return A
end

-- The newest id of a text sent in pieces seen from each sender, saved in HB.db[key] for
-- at most keep senders (the oldest goes), so a text is taken once: old(sender, id) is
-- true for an id at or below the newest seen; remember(sender, id) records one.
function HB.SeenIds(key, keep)
	local function seen()
		if type(HB.db[key]) ~= "table" then HB.db[key] = {} end
		return HB.db[key]
	end
	local S = {}
	function S.old(sender, id)
		local last = seen()[HB.Norm(sender)]
		return last ~= nil and id <= last
	end
	function S.remember(sender, id)
		local t = seen()
		t[HB.Norm(sender)] = id
		local count, oldest, oldestKey = 0, nil, nil
		for k, x in pairs(t) do
			count = count + 1
			if not oldest or x < oldest then oldest, oldestKey = x, k end
		end
		if count > keep then t[oldestKey] = nil end
	end
	return S
end

-- At most one query in 3 seconds; one asked for meanwhile goes out when they are over.
local lastQuery, queryWaiting = 0, false
local function queryFollowStates()
	if not IsInGroup() then return end
	local wait = lastQuery + 3 - GetTime()
	if wait > 0 then
		if not queryWaiting then
			queryWaiting = true
			C_Timer.After(wait, function() queryWaiting = false queryFollowStates() end)
		end
		return
	end
	lastQuery = GetTime()
	send("F|?")
	if not HB.IAmLeader() then send(myFollowMsg(true), "f") end
	send(focusMsg(), "T")
	sendStats()
end

-- F|? from each toon that logs in or joins: one answer per second at most, so a
-- whole team reloading at once stays under the send allowance.
local answerPending = false
local function answerQuery()
	if answerPending then return end
	answerPending = true
	C_Timer.After(1, function()
		answerPending = false
		if not HB.IAmLeader() then send(myFollowMsg(true), "f") end
		send(focusMsg(), "T")
		sendStats()
	end)
end

-- every default (core and modules) a settings table does not have yet
function HB.FillDefaults(t)
	local inLayout = HB.Profiles and HB.Profiles.InLayout
	for k, v in pairs(DEFAULTS) do
		-- a setting kept in the layouts has its default from HB.Option, never in a profile
		if t[k] == nil and not (inLayout and inLayout(k)) then
			t[k] = type(v) == "table" and CopyTable(v) or v
		end
	end
	if type(t.sounds) ~= "table" then t.sounds = CopyTable(DEFAULTS.sounds) end
	for k, v in pairs(DEFAULTS.sounds) do
		if t.sounds[k] == nil then t.sounds[k] = v end
	end
	if type(t.modules) ~= "table" then t.modules = {} end
end

-- Saved values read on every event without a type check of their own: one of another type
-- (a hand-edited or damaged file) is dropped at load, so it cannot raise each time it is read.
local function isNumber(v) return type(v) == "number" end
local function isString(v) return type(v) == "string" end
local function isTable(v) return type(v) == "table" end
local function listOf(check)
	return function(t)
		if type(t) ~= "table" then return false end
		for _, v in pairs(t) do if not check(v) then return false end end
		return true
	end
end
local function fields(shape)
	return function(t)
		if type(t) ~= "table" then return false end
		for k, check in pairs(shape) do if not check(t[k]) then return false end end
		return true
	end
end
local function isPoint(p) return type(p) == "table" and isNumber(p.map) and isNumber(p.x) and isNumber(p.y) end
-- the last loadout import's undo, to the fields Loadout.Undo reads: each slot's entry (false:
-- left as it was), each key's binding before, each macro the import made
local function isSlotEntry(e)
	if e == false then return true end
	if type(e) ~= "table" or not isString(e.kind) or not (e.name == nil or isString(e.name)) then return false end
	if e.kind == "macro" then return isString(e.name) and isString(e.body) end
	if e.kind == "equipmentset" then return isString(e.name) end
	return e.id ~= nil
end
local function isBackup(b)
	if not (type(b) == "table" and isNumber(b.set) and isTable(b.slots) and isTable(b.keys) and isTable(b.created)) then
		return false
	end
	for slot, e in pairs(b.slots) do
		if not (isNumber(slot) and isSlotEntry(e)) then return false end
	end
	for _, k in pairs(b.keys) do
		if not (type(k) == "table" and isString(k.key) and (k.before == false or isString(k.before))
			and (k.ctx == nil or isNumber(k.ctx))) then return false end
	end
	return listOf(fields({ name = isString, body = isString }))(b.created)
end
-- continent > "zoneA:zoneB" > the crossings walked between them
local isCrossings = listOf(listOf(listOf(fields({ ax = isNumber, ay = isNumber, bx = isNumber, by = isNumber, n = isNumber }))))
local SAVED_SHAPES = {
	{ "HaploBoxTeam", "leader", isString }, { "HaploBoxTeam", "order", listOf(isString) },
	{ "HaploBoxTeam", "roles", listOf(isString) }, { "HaploBoxTeam", "leaderEpoch", isNumber },
	{ "HaploBoxTeam", "leaderEpochName", isString },
	{ "HaploBoxDB", "spellMacros", isTable }, { "HaploBoxDB", "guideCrossings", isCrossings },
	{ "HaploBoxCharDB", "guideSkips", isTable }, { "HaploBoxCharDB", "guidePoint", isPoint },
	{ "HaploBoxCharDB", "guideQuest", isNumber }, { "HaploBoxCharDB", "loadoutBackup", isBackup },
}

-- Also makes each saved root a table: missing on a first load, replaced when it is something else.
local function dropDamaged()
	local dropped = {}
	local function root(name, value)
		if type(value) == "table" then return value end
		if value ~= nil then dropped[#dropped + 1] = name end
		return {}
	end
	HaploBoxDB = root("HaploBoxDB", HaploBoxDB)
	HaploBoxTeam = root("HaploBoxTeam", HaploBoxTeam)
	-- per character: click-casting bindings; kept as it is, made only when missing
	HaploBoxCharDB = root("HaploBoxCharDB", HaploBoxCharDB)
	local roots = { HaploBoxTeam = HaploBoxTeam, HaploBoxDB = HaploBoxDB, HaploBoxCharDB = HaploBoxCharDB }
	for _, s in ipairs(SAVED_SHAPES) do
		local r, key, check = roots[s[1]], s[2], s[3]
		if r[key] ~= nil and not check(r[key]) then
			r[key] = nil
			dropped[#dropped + 1] = s[1] .. "." .. key
		end
	end
	local macros = HaploBoxDB.spellMacros
	if type(macros) == "table" then
		for toon, names in pairs(macros) do
			if not listOf(isString)(names) then
				macros[toon] = nil
				dropped[#dropped + 1] = "HaploBoxDB.spellMacros"
			end
		end
	end
	if #dropped > 0 then
		HB.print("|cffffaa00damaged saved values were dropped:|r " .. table.concat(dropped, ", "))
	end
end

function handlers.ADDON_LOADED(name)
	if name ~= ADDON then return end
	dropDamaged()
	HB.FillDefaults(HaploBoxDB)
	HB.db = HaploBoxDB
	C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
	-- fixed order: saved settings (with every module's defaults, merged above) and the
	-- profile this character uses, then the modules that are on, then the options,
	-- which list every module
	if HB.Profiles then HB.Profiles.Start() end
	if HB.Style then HB.Style.Apply() end  -- before any module makes a frame
	enableModules()
	if HB.CreateOptions then HB.CreateOptions() end
end

function handlers.PLAYER_ENTERING_WORLD()
	loadingScreen, zeroSince = false, nil
	C_Timer.After(3, queryFollowStates)
	updateMyStats()
end

function handlers.PLAYER_LOGIN()
	C_Timer.After(2, HB.ApplyRoles)
	local leader = HB.Leader()
	if leader then
		print_(VERSION .. " loaded. Leader: |cffffff00" .. leader .. "|r" .. (HB.IAmLeader() and " (you)" or ""))
	else
		print_(VERSION .. " loaded. No leader set: target the leader and type |cffffff00/hb leader|r")
	end
end

function handlers.AUTOFOLLOW_BEGIN(name)
	followEndPending = nil
	name = str(name)
	-- a refresh of the same follow is not news; a switch to another target is
	if lastFollowAction == "BEGIN" and HB.Norm(name) == HB.Norm(myFollowTarget) then return end
	local wasFollowing = lastFollowAction == "BEGIN"
	lastFollowAction, myFollowTarget = "BEGIN", name
	setFollowState(HB.UnitIdent("player"), "S", name)
	if not wasFollowing then HB.PlaySound("followOn") end
	send(myFollowMsg(false))
end

function handlers.AUTOFOLLOW_END()
	-- WoW fires END followed by BEGIN when following is refreshed: wait before reporting.
	local token = {}
	followEndPending = token
	C_Timer.After(0.3, function()
		if followEndPending ~= token then return end
		followEndPending = nil
		lastFollowAction, myFollowTarget = "END", nil
		setFollowState(HB.UnitIdent("player"), "X")
		HB.PlaySound("followOff")
		send("F|X")
	end)
end

function handlers.PARTY_INVITE_REQUEST(inviter)
	if not HB.db.autoAcceptInvite or not HB.IsLeaderName(inviter) then return end
	AcceptGroup()
	HB.PlaySound("inviteAccept")
	C_Timer.After(0.1, function()
		StaticPopup_Hide("PARTY_INVITE")
		StaticPopup_Hide("PARTY_INVITE_XREALM")
	end)
end

local lastGroupSize, lastRoute = 0, ""   -- the group size and team route last seen
-- The team members here (online or not) and the way sizes travel. A change without
-- the group growing (a teammate replaced or named late, the party turned into a raid,
-- someone outside joined or left, a teammate back online) asks again, so every team
-- toon sends its stats and window size. Returns true on a change.
local function checkRoute()
	local route = ""
	if IsInGroup() then
		local raid = IsInRaid()
		local names = {}
		for _, ident in ipairs(teamMembersInGroup("any")) do
			local n = HB.Norm(ident)
			local u = groupUnit(n)
			names[#names + 1] = n .. ((u and UnitIsConnected and UnitIsConnected(u) == false) and "~off" or "")
		end
		table.sort(names)
		route = (raid and "raid" or "party") .. ":" .. HB.GroupStatus() .. ":" .. table.concat(names, ",")
	end
	local changed = route ~= lastRoute
	lastRoute = route
	return changed
end
-- Follow the leader out of the group (setting). Only on a readable roster: an
-- unreadable name is not someone leaving; the check runs again when it resolves.
local wasLeaderPresent, wasLeaderFor   -- what the last check saw, for which leader
local function checkLeaderLeft()
	if not (HB.db.autoLeaveWithLeader and not HB.IAmLeader() and IsInGroup() and HB.Leader()) then return end
	if HB.GroupStatus() == "uncertain" then return end
	local present = inGroup(HB.Leader())
	-- what was seen describes one leader; another leader starts fresh
	if wasLeaderFor ~= HB.Norm(HB.Leader()) then wasLeaderPresent = nil end
	wasLeaderFor = HB.Norm(HB.Leader())
	if wasLeaderPresent and not present then
		print_("leader left the group, leaving too")
		C_PartyInfo.LeaveParty()
	end
	wasLeaderPresent = present
end

-- a name that resolves late or a teammate going on- or offline: the same checks
local function routeEvent(unit)
	if unit == "player" or not HB.IsGroupUnit(unit) then return end
	if checkRoute() and IsInGroup() then C_Timer.After(2, queryFollowStates) end
	checkLeaderLeft()
end
handlers.UNIT_CONNECTION = routeEvent
handlers.UNIT_NAME_UPDATE = routeEvent
function handlers.GROUP_ROSTER_UPDATE()
	-- Follow queries and roles only when someone joins or the team's route changed
	-- (checkRoute): every roster update resets other addons' party state.
	if not IsInGroup() then
		wasLeaderPresent = nil  -- a later group starts without a leader to wait for
		dropQueued(true, false)    -- group messages queued for the group we left
	end
	local size = IsInGroup() and GetNumGroupMembers() or 0
	local grew = size > lastGroupSize
	lastGroupSize = size
	local routeChanged = checkRoute()
	if routeChanged and not grew and IsInGroup() then C_Timer.After(2, queryFollowStates) end
	if grew then
		C_Timer.After(2, queryFollowStates)
		C_Timer.After(1.5, HB.ApplyRoles)
	end
	checkLeaderLeft()
end


-- ---------------------------------------------------------------- protocol
-- Every addon message is <kind>|<fields>. The table says who sends each kind to whom,
-- and whom a receiver accepts it from ("team": a name in this toon's team list,
-- "leader": this toon's stored leader).
--   kind  direction            fields                                  accepted from
--   M     leader -> group      M|<leader>|<name>=<role>;...            see onTeamMessage
--         (the settings list goes by whisper to each team member when the group has outsiders)
--   R     toon -> group        R|<role>|<name>                         team, naming itself
--   F     toon -> group        F|S|<target>, F|X: follow changes;      team
--                              F|? asks all; F|s|<target>, F|x answer
--   T     toon -> group        T|<focus name> (empty: no focus)        team
--   S     toon -> group        S|<each of STAT_FIELDS, in order>         team
--   E     follower -> group    E|<error code> (see Alerts.lua)         team
--   P     leader -> group      P|<flight destination name>             leader
--   D     leader -> group      D|release or D|resurrect                 leader
--   W     follower -> leader   W|<flags>|<from>|<i>|<n>|<text>         team
--   Y     leader -> toon       Y|<toon>|<to>|<i>|<n>|<text>            leader
--   K     toon -> leader       K|<to>|ok|fail|hidden|off               team
--   Q     leader -> group      Q|<questID>|<title> (abandon it too)    leader
--   H     toon -> group        H|<epoch>|<rosterHash> (takes the lead) team, in my group, same team
--   B     toon -> leader       B|done|missing|off|failed|<title>       team, whisper only
--   G     toon -> toon         G|<id>|<i>|<n>|<piece> (profiles sent)   team, whisper only
--   N     toon -> leader       N|<h|o|u>|<map>|<x>|<y>|<src>|<age>|<name> (Nodes.lua)   team, whisper only
--   X     toon -> toon         X|d|<key>=<stamp>,..., X|r|<key>, X|c|<id>|<i>|<n>|<piece>  team, whisper only
--                              (item data of the team, ItemSync.lua)
--   L     toon -> toon         L|<id>|<i>|<n>|<piece> (bars, keys and macros sent, Loadout.lua)   team, whisper only
--   C     leader -> group      C|<questID>|<time> (the escort's Yes for the team, Quests.lua)   leader
--   U     toon -> leader       U|<epoch>|<seq>|<time>|<i>|<n>|<piece>; leader -> group U|? (TeamQuests.lua)   team
--   J     leader -> group      J|?|<epoch>|<seq>|<questID>|<time>; toon -> leader J|<epoch>|<seq>|<questID>|<state>[|<id>] (Escorts.lua)   team
--   V     leader -> group      V|?|<epoch>|<seq>|<kind>|<questIDs>|<time>; toon -> leader V|<epoch>|<seq>|done|cannot|behind|unknown (Guide.lua)   team
--   O     leader -> group      O|<epoch>|<seq>|<kind>|<questIDs>|<map>|<x>|<y>|<placeKind>|<placeId> or O|<epoch>|<seq>|none; follower -> group O|? (Guide.lua)   team
--   Ep    follower -> leader   Ep|<name>|<level>|<class>|<guild>|<zone> (EnemyPlayers.lua)   team, whisper only
--   A     toon -> leader       A|<quest title> (a quest it accepted, Quests.lua)   team, whisper only
--   Er    toon -> leader       Er|<kind>|<addon>|<file:line> (an error it caught, Errors.lua)   team, whisper only
--   Np    toon -> team         Np|<h|o>|<map>|<x>|<y>|<name> (a node gathered, Nodes.lua)   team, whisper only
--   Es    follower -> leader   Es|<name>|<wins>|<losses>|<at> (EnemyPlayers.lua)   team, whisper only
--   Ea    follower -> leader   Ea|<i>|<n>|<piece>: all its counts (EnemyPlayers.lua)   team, whisper only
--   Ek    toon -> team         Ek|<list entry> (a kill-on-sight or ignore change, EnemyPlayers.lua)   team, whisper only
--   Eh    toon -> toon         Eh|<digest of both lists> (EnemyPlayers.lua)   team, whisper only
--   El    toon -> toon         El|<0|1>|<i>|<n>|<piece>: both lists, 1 asks for the other's (EnemyPlayers.lua)   team, whisper only
--   Sm    leader -> group      Sm|1, Sm|0 (streamer mode on the followers, Streamer.lua)   leader
-- A kind counts on the group channel, and as an addon whisper only when it is in
-- WHISPER_KINDS; a WHISPER_ONLY kind never on the group channel. S and M go by whisper when
-- the group has someone outside the team. Anything else is dropped.
local POLICY = {
	M = "offer", R = "team", F = "team", T = "team", S = "team", E = "team",
	P = "leader", D = "leader", W = "team", Y = "leader", K = "team",
	Q = "leader", B = "team", H = "team", N = "team", G = "team", A = "team",
	X = "team", L = "team", C = "leader", U = "team", J = "team", V = "team", O = "team", Er = "team", Np = "team", Ep = "team", Es = "team", Ea = "team", Ek = "team", Eh = "team", El = "team", Sm = "leader",
}
local WHISPER_KINDS = { W = true, Y = true, K = true, B = true, N = true, S = true, G = true, M = true, A = true, X = true, L = true, U = true, J = true, V = true, Er = true, Np = true, Ep = true, Es = true, Ea = true, Ek = true, Eh = true, El = true }
local WHISPER_ONLY = { W = true, Y = true, K = true, B = true, N = true, G = true, A = true, X = true, L = true, Er = true, Np = true, Ep = true, Es = true, Ea = true, Ek = true, Eh = true, El = true }  -- never on a group channel
local GROUP_CHANNELS = { PARTY = true, RAID = true, INSTANCE_CHAT = true }

-- true for a group message from this toon's stored leader, in the group, while this toon
-- does not lead: a question the toon answers
function HB.LeaderAsks(sender, channel)
	return GROUP_CHANNELS[channel] == true and HB.IsLeaderName(sender) and HB.InGroup(sender) and not HB.IAmLeader()
end

-- ---------------------------------------------------------------- modules
-- Every feature is a module the player can switch off. A file declares its module
-- with HB.NewModule when it loads and does all its work in OnEnable, which runs at
-- ADDON_LOADED only when the module is on, so a module that is off registers no
-- events, message kinds or slash words. Switching a module on or off takes a /reload.
-- Its def gives a title and a help line (what the part does, shown under its switch).
local modules, moduleById = {}, {}
local moduleEvents = {}   -- event -> handlers of modules that are on
local moduleClaims = {}   -- event -> { order, fn } of modules that are on, by order (RegisterClaim)
local commHandlers = {}   -- message kind -> handler(sender, msg, channel)
local slashHandlers = {}  -- /hb word -> { run = fn(rest), help = text }
local slashOrder = {}     -- the words in the order modules registered them, for /hb help
HB.modules = modules

-- Message kinds and /hb words the core still handles itself. A feature that moves
-- into a module takes its kind or word out of these lists in the same change, so
-- each kind and word has one owner.
local CORE_KINDS = {
	M = true, R = true, F = true, T = true, S = true,
}
local CORE_WORDS = {}
for w in ("leader accept role team "
	.. "sound test frame who status options config quick debug help profile unlock move view cpu"):gmatch("%S+") do CORE_WORDS[w] = true end

-- While a module starts, its registrations wait here and take effect only if its
-- OnEnable finishes without an error; a module that fails leaves nothing behind.
local staged

local Module = {}
Module.__index = Module

local eventOwner = {}   -- handler -> the part that registered it, for /hb cpu

local function addEvent(event, fn, owner)
	eventOwner[fn] = owner
	local list = moduleEvents[event]
	if not list then
		list = {}
		moduleEvents[event] = list
		pcall(f.RegisterEvent, f, event)  -- some events do not exist on every client
	end
	list[#list + 1] = fn
end

local function register(apply)
	if staged then staged.list[#staged.list + 1] = apply else apply() end
end

function Module:RegisterEvent(event, fn)
	register(function() addEvent(event, fn, self.id) end)
end

-- One event several parts may answer, one of them only (GOSSIP_SHOW: an automatic choice or
-- HaploBox's dialog): after the plain handlers, the claims run by order (each order once per
-- event) and the first fn(...) that returns true takes the event; the rest do not run.
function Module:RegisterClaim(event, order, fn)
	register(function()
		local list = moduleClaims[event]
		if not list then
			list = {}
			moduleClaims[event] = list
			pcall(f.RegisterEvent, f, event)
		end
		for _, c in ipairs(list) do assert(c.order ~= order, event .. " claim order " .. order .. " is taken") end
		list[#list + 1] = { order = order, fn = fn, owner = self.id }
		table.sort(list, function(a, b) return a.order < b.order end)
	end)
end

function Module:RegisterCallback(name, fn)
	register(function()
		callbacks[name] = callbacks[name] or {}
		table.insert(callbacks[name], fn)
	end)
end

-- The kind must be in the protocol table above: who may send it stays decided there.
function Module:RegisterComm(kind, fn)
	assert(POLICY[kind], "unknown message kind " .. tostring(kind))
	assert(not CORE_KINDS[kind] and not commHandlers[kind] and not (staged and staged.kinds[kind]),
		"message kind " .. kind .. " is already handled")
	if staged then staged.kinds[kind] = true end
	register(function() commHandlers[kind] = fn end)
end

function Module:RegisterSlash(word, fn, helpText)
	word = word:lower()
	assert(not CORE_WORDS[word] and not slashHandlers[word] and not (staged and staged.words[word]),
		"/hb " .. word .. " is already taken")
	if staged then staged.words[word] = true end
	register(function()
		slashHandlers[word] = { run = fn, help = helpText }
		slashOrder[#slashOrder + 1] = word
	end)
end

-- RegisterSlash help: what follows the word in /hb help, e.g. "<text> - reply".
-- def: title, default (true unless false), defaults (settings, merged into the
-- saved settings like the core ones), OnEnable.
-- The values a setting may take come from its settings item: a "cycle" item
-- ({ key, "cycle", label, choices = { ... } }) takes one of its choices, and with
-- range = { min, max } also any whole number in that range (max left out: no upper
-- bound), since its list only offers presets and a profile may hold another valid
-- number; a "scale" item takes a number clamped to its range; a "slider" item
-- ({ key, "slider", label, range = { min, max }, step = n }) a number clamped to its
-- range and rounded to its step from the range's start. Modules register their
-- items in HB.NewModule, the settings window its own sections. HB.CheckOption refuses
-- anything else (also on import).
local ITEMS = {}
function HB.RegisterChoices(items)
	for _, it in ipairs(items or {}) do
		if (it[2] == "cycle" and type(it.choices) == "table")
			or ((it[2] == "scale" or it[2] == "slider") and type(it.range) == "table") then
			ITEMS[it[1]] = it
		end
	end
end
local function isChoice(it, value)
	for _, v in ipairs(it.choices) do if v == value then return true end end
	local r = it.range
	local n = r and type(value) == "string" and #value <= HB.TEXT_MAX and value:match("^%d+$") and tonumber(value)
	return n and finite(n, r[1], r[2]) ~= nil or false
end

function HB.NewModule(id, def)
	assert(type(id) == "string" and not moduleById[id], "module " .. tostring(id) .. " declared twice")
	local m = setmetatable(def or {}, Module)
	m.id, m.enabled = id, false
	if m.default == nil then m.default = true end
	for k, v in pairs(m.defaults or {}) do
		assert(DEFAULTS[k] == nil, "setting " .. k .. " declared twice")
		DEFAULTS[k] = v
	end
	for _, items in pairs(m.options or {}) do HB.RegisterChoices(items) end
	moduleById[id] = m
	modules[#modules + 1] = m
	return m
end

function HB.GetModule(id) return moduleById[id] end

-- The saved choice; it takes effect at the next load.
function HB.IsModuleOn(id)
	local m = moduleById[id]
	if not m then return false end
	local v = HB.db and HB.db.modules and HB.db.modules[id]
	if v == nil then return m.default end
	return v == true
end

-- Is any part's saved switch different from how it was loaded (a /reload applies it)
function HB.ModulesWaitReload()
	for _, m in ipairs(modules) do
		if HB.IsModuleOn(m.id) ~= m.enabled then return true end
	end
	return false
end

function HB.SetModuleOn(id, on)
	local m = moduleById[id]
	if not m or not HB.db then return end
	HB.db.modules[id] = on and true or false
	if m.enabled ~= (on and true or false) then
		print_((m.title or id) .. (on and " on" or " off") .. " after |cffffff00/reload|r")
	end
end

-- Validations and plain registrations come first in an OnEnable; frames, secure
-- buttons and hooks, which cannot be undone, come after them.
function enableModules()
	for _, m in ipairs(modules) do
		if HB.IsModuleOn(m.id) then
			staged = { list = {}, kinds = {}, words = {} }
			local ok, err = true, nil
			if m.OnEnable then ok, err = pcall(m.OnEnable, m) end
			local list = staged.list
			staged = nil
			if ok then
				m.enabled = true
				for _, apply in ipairs(list) do apply() end
			else
				print_("module " .. m.id .. " did not start: " .. tostring(err))
			end
		end
	end
end

local function accepted(kind, channel, sender)
	local policy = POLICY[kind]
	if not policy then return false end
	if not GROUP_CHANNELS[channel] and not (channel == "WHISPER" and WHISPER_KINDS[kind]) then return false end
	if WHISPER_ONLY[kind] and channel ~= "WHISPER" then return false end
	if policy == "leader" then return HB.IsLeaderName(sender) end
	if policy == "team" then return isTeamName(sender) end
	return true  -- "offer": onTeamMessage checks the sender itself and may ask for /hb accept
end

-- Another addon's prefix read by a part: fn(msg, channel, sender) for each message from
-- another player; fn nil stops it.
local foreign = {}
function HB.OnPrefix(prefix, fn)
	if fn then C_ChatInfo.RegisterAddonMessagePrefix(prefix) end
	foreign[prefix] = fn
end

function handlers.CHAT_MSG_ADDON(prefix, msg, channel, sender)
	if secret(prefix) or secret(msg) or secret(sender) or secret(channel) or type(msg) ~= "string" then return end
	if HB.Norm(sender) == HB.Norm(HB.UnitIdent("player")) then return end
	if prefix ~= PREFIX then
		if foreign[prefix] then foreign[prefix](msg, channel, sender) end
		return
	end
	local kind = msg:match("^([^|]*)")
	if not accepted(kind, channel, sender) then
		debug("ignored " .. kind:sub(1, 8) .. " from " .. tostring(sender) .. " (" .. tostring(channel) .. ")")
		return
	end
	if commHandlers[kind] then commHandlers[kind](sender, msg, channel) return end
	if kind == "S" then onStats(sender, select(2, strsplit("|", msg))) return end
	local _, code, arg = strsplit("|", msg)
	if kind == "M" then HB.OnTeamMessage(sender, code, arg) return end
	if kind == "R" then HB.OnRoleMessage(sender, code, arg) return end
	if kind == "T" then setFocus(sender, code ~= "" and code or nil) return end
	if kind == "F" and code == "?" then answerQuery() return end
	if kind == "F" and (code == "s" or code == "x") then  -- state report, not a change: no alert
		setFollowState(sender, code:upper(), arg)
		return
	end
	if kind == "F" and (code == "S" or code == "X") then
		setFollowState(sender, code, arg)
		notify("FollowChanged", sender, code)
	end
end

-- ---------------------------------------------------------------- after combat
-- One call per key that waits for the end of combat; a later call for the same key
-- takes its place. They run once combat ends, in the order they were first asked for.
local afterCombat, afterOrder = {}, {}   -- key -> its waiting entry; entries in order
function HB.AfterCombat(key, fn)
	local e = afterCombat[key]
	if e then e.fn = fn return end   -- the same key again: its call changes, its place stays
	e = { key = key, fn = fn }
	afterCombat[key] = e
	afterOrder[#afterOrder + 1] = e
end
function HB.CancelAfterCombat(key) afterCombat[key] = nil end
-- Runs the entries that waited when this drain started, each only while it is still
-- its key's entry (a cancel drops it; a new ask is a new entry for the next end of
-- combat). An error in one is reported and the rest still run.
local function runAfterCombat()
	local order = afterOrder
	afterOrder = {}
	for _, e in ipairs(order) do
		if afterCombat[e.key] == e then
			afterCombat[e.key] = nil
			local ok, err = pcall(e.fn)
			if not ok then reportError("after combat", err) end
		end
	end
end

function handlers.PLAYER_REGEN_ENABLED()
	-- before the parts' handlers: a profile switch that waited comes first, then what
	-- waited for the end of combat (team and profile offers, in the order they came)
	if HB.Profiles then HB.Profiles.CombatEnded() end
	runAfterCombat()
	if supplyWait then flushStats() end  -- supply counts held during the fight
end

-- Party role icon and group finder roles from my team role.
function HB.ApplyRoles()
	if not HB.db.autoPartyRole then return end
	local role = HB.MyRole()
	local wanted = GAME_ROLE[role or ""]
	if not wanted then return end
	if SetLFGRoles then
		local leaderFlag = GetLFGRoles and select(1, GetLFGRoles()) or false
		pcall(SetLFGRoles, leaderFlag, role == "tank", role == "healer", role == "dps")
	end
	if IsInGroup() and UnitSetRole then
		local ok, current = pcall(UnitGroupRolesAssigned or function() end, "player")
		if not ok or secret(current) or current ~= wanted then
			local done = pcall(UnitSetRole, "player", wanted)
			debug("party role " .. wanted .. (done and "" or " failed"))
		end
	end
end

-- blizzard: role-poll
function handlers.ROLE_POLL_BEGIN()
	if not HB.db.autoPartyRole or not GAME_ROLE[HB.MyRole() or ""] then return end
	HB.ApplyRoles()
	if RolePollPopup then
		C_Timer.After(0.1, function()
			if StaticPopupSpecial_Hide then pcall(StaticPopupSpecial_Hide, RolePollPopup) else RolePollPopup:Hide() end
		end)
	end
end

function handlers.LFG_ROLE_CHECK_SHOW()
	if not HB.db.autoRoleCheck or not (SetLFGRoles and CompleteLFGRoleCheck) then return end
	local role = validRole(HB.MyRole())
	if not role then return end  -- no team role: leave the role check to the player
	local leaderFlag = GetLFGRoles and select(1, GetLFGRoles()) or false
	SetLFGRoles(leaderFlag, role == "tank", role == "healer", role == "dps")
	CompleteLFGRoleCheck(true)
	debug("role check answered as " .. role)
end

function handlers.UNIT_ENTERING_VEHICLE(unit)
	if unit == "player" then HB.PlaySound("mountOn") end
end

function handlers.UNIT_EXITING_VEHICLE(unit)
	if unit == "player" then HB.PlaySound("mountOff") end
end

-- Temporary: /hb cpu [seconds] times the event handlers this dispatcher runs, by event and
-- part, for that long (30 s by default, 5 to 300), then prints the ten costliest with their
-- calls, milliseconds and heap growth (net, so a collection inside a handler hides some),
-- beside the client's rolling add-on profiler figure for HaploBox. Frames with their own
-- event scripts, timers and per-frame updates are not timed here.
local cpu   -- while timing: "event part" -> { n, ms, kb }

local function call(event, who, fn, ...)
	if not cpu then return pcall(fn, ...) end
	local kb, t = collectgarbage("count"), debugprofilestop()
	local ok, v = pcall(fn, ...)
	local ms, made = debugprofilestop() - t, collectgarbage("count") - kb
	local key = event .. " " .. tostring(who)
	local s = cpu[key] or { n = 0, ms = 0, kb = 0 }
	cpu[key] = s
	s.n, s.ms, s.kb = s.n + 1, s.ms + ms, s.kb + math.max(0, made)
	return ok, v
end

local function cpuReport(seconds)
	local rows, total = {}, 0
	for key, s in pairs(cpu) do
		rows[#rows + 1] = { key = key, s = s }
		total = total + s.ms
	end
	cpu = nil
	table.sort(rows, function(a, b) return a.s.ms > b.s.ms end)
	print_(("cpu: dispatcher events %.2f ms a second over %d s"):format(total / seconds, seconds))
	local metric = Enum.AddOnProfilerMetric
	local avg = C_AddOnProfiler and metric
		and HB.Read("number", C_AddOnProfiler.GetAddOnMetric, "HaploBox", metric.RecentAverageTime)
	local fps = HB.Read("number", GetFramerate)
	if avg and fps then
		print_(("cpu: all of HaploBox (rolling) %.2f ms a frame at %d fps, %.2f ms a second"):format(avg, fps, avg * fps))
	end
	for i = 1, math.min(10, #rows) do
		local s = rows[i].s
		print_(("  %s: %d calls, %.1f ms, %d KB heap growth"):format(rows[i].key, s.n, s.ms, s.kb))
	end
end

local function cpuStart(rest)
	if cpu then print_("cpu: already timing") return end
	local seconds = math.max(5, math.min(300, tonumber(rest) or 30))
	cpu = {}
	print_(("cpu: timing the dispatcher's event handlers for %d s"):format(seconds))
	C_Timer.After(seconds, function() cpuReport(seconds) end)
end

f:SetScript("OnEvent", function(_, event, ...)
	local h = handlers[event]
	if h then
		local ok, err = call(event, "core", h, ...)
		if not ok then reportError(event, err) end
	end
	for _, mh in ipairs(moduleEvents[event] or {}) do
		local ok, err = call(event, eventOwner[mh], mh, ...)
		if not ok then reportError(event, err) end
	end
	for _, c in ipairs(moduleClaims[event] or {}) do
		local ok, took = call(event, c.owner, c.fn, ...)
		if not ok then reportError(event, took) elseif took then break end
	end
end)
for event in pairs(handlers) do
	pcall(f.RegisterEvent, f, event)  -- some events do not exist on every client
end

-- ---------------------------------------------------------------- key bindings
-- Names for the actions in Bindings.xml (Esc > Options > Keybindings > AddOns).
BINDING_HEADER_HAPLOBOX = "HaploBox"
BINDING_NAME_HAPLOBOX_LEAD = "Make this toon the leader and send the team"
BINDING_NAME_HAPLOBOX_TAKE_LEAD = "Take over as leader (keep the team)"
_G["BINDING_NAME_CLICK HaploBoxFollowLeader:LeftButton"] = "Follow the leader"
_G["BINDING_NAME_CLICK HaploBoxAssistLeader:LeftButton"] = "Assist the leader"
_G["BINDING_NAME_CLICK HaploBoxFollowHealer:LeftButton"] = "Follow the healer (the healer follows the leader)"
BINDING_NAME_HAPLOBOX_UNLOCK = "Unlock mode: move HaploBox frames"
BINDING_NAME_HAPLOBOX_VIEW = "Team frame: switch Main / Mini Heal view"
BINDING_NAME_HAPLOBOX_ACCEPT = "Accept the team offered by a new leader"
BINDING_NAME_HAPLOBOX_TARGET_LEADER = "Make my target the leader"
BINDING_NAME_HAPLOBOX_ROLE_TANK = "My role: tank"
BINDING_NAME_HAPLOBOX_ROLE_HEALER = "My role: healer"
BINDING_NAME_HAPLOBOX_ROLE_DPS = "My role: dps"
BINDING_NAME_HAPLOBOX_CHEAPEST = "Show or hide the cheapest items (Delete cheapest item)"
BINDING_NAME_HAPLOBOX_GATHER_MAP = "Gatherer map: show or hide (not in the Main view)"
BINDING_NAME_HAPLOBOX_GUIDE_ARROW = "Guide arrow: show or hide"
BINDING_NAME_HAPLOBOX_MAIN_VIEW = "Main view / Follower view"
BINDING_NAME_HAPLOBOX_STREAMER = "Streamer mode: this toon"
BINDING_NAME_HAPLOBOX_STREAMER_TEAM = "Streamer mode: the followers (leader)"

-- ---------------------------------------------------------------- settings
-- Every change to a saved setting goes through HB.SetOption: the options window, the
-- quick settings popup and the slash commands. It checks the value, saves it, applies
-- it and refreshes whatever settings view is open. Returns the saved value, or nil
-- when the value was refused. Team frame changes made in combat apply after combat.
-- a value a setting may take, cleaned (trimmed, rounded), or nil
function HB.CheckOption(key, value)
	local default = DEFAULTS[key]
	if default == nil or type(default) == "table" then return nil end
	local it = ITEMS[key]
	if it and it[2] == "cycle" then
		if not isChoice(it, value) then return nil end
	elseif it and it[2] == "scale" then
		value = HB.Clamp(tonumber(value), it.range[1], it.range[2])
		if not value then return nil end
		value = math.floor(value * 100 + 0.5) / 100
	elseif it and it[2] == "slider" then
		local lo, hi, step = it.range[1], it.range[2], it.step
		value = HB.Clamp(tonumber(value), lo, hi)
		if not value then return nil end
		value = math.min(hi, lo + math.floor((value - lo) / step + 0.5 + 1e-9) * step)   -- 1e-9: 0.25 is 0.3, not 0.2
		value = math.floor(value * 100 + 0.5) / 100
	elseif type(default) == "boolean" then
		value = value and true or false
	elseif type(default) == "string" then
		if type(value) ~= "string" then return nil end
		value = trim((value:gsub("|", ""))):sub(1, HB.TEXT_MAX)
	else
		return nil
	end
	return value
end

-- What a changed setting does at once (also after a profile switch): the core's own
-- settings here, then every running part hears SettingChanged(key, value) and acts on
-- its own keys.
function HB.OptionEffects(key, value, switching)
	if (key == "styleFont" or key == "styleAccent") and HB.Style and not switching then   -- a switch redraws it
		HB.Style.Apply()
		notify("StyleChanged")
	end
	if key == "autoPartyRole" and value then HB.ApplyRoles() end
	if key == "questFacts" then HB.QuestTargets.SourceChanged() end
	notify("SettingChanged", key, value, switching)
end

-- where a setting is kept: the layout in use for one that belongs to the window (the
-- team frame scale), else the profile
local function optionStore(key)
	if HB.layout and HB.Profiles and HB.Profiles.InLayout(key) then return HB.layout end
	return HB.db
end

-- a setting's value now (its default when the layout has none)
function HB.Option(key)
	local v = optionStore(key)[key]
	if v == nil then return DEFAULTS[key] end
	return v
end

function HB.SetOption(key, value)
	value = HB.CheckOption(key, value)
	if value == nil then return nil end
	optionStore(key)[key] = value
	HB.OptionEffects(key, value)
	if HB.RefreshSettingsViews then HB.RefreshSettingsViews() end
	return value
end

-- Key binding: main <-> Mini Heal; /hb frame main|mini|simple|role. This account's view only; nothing is sent.
function HB.ToggleView()
	-- from "by role" it goes to the opposite of what is shown now
	local now = HB.WantedView and HB.WantedView() or HB.db.teamFrameView
	local v = HB.SetOption("teamFrameView", now == "mini" and "main" or "mini")
	print_("team frame view: " .. (v == "mini" and "Mini Heal" or "main") .. (HB.SettingsDeferred() and " (after combat)" or ""))
end

-- true when a team frame change waits for the end of combat
function HB.SettingsDeferred() return InCombatLockdown() and true or false end

-- A sound setting as it is saved and exported: false (off), a sound kit id, or a text (a
-- sound name or "file:<id>") without "|" and at most 100 letters; nil for anything else
function HB.SoundValue(v)
	if v == false then return false end
	if type(v) == "number" then return finite(v, 1, 1e8) and math.floor(v) or nil end
	if type(v) == "string" then
		v = v:gsub("|", ""):sub(1, 100)
		if v ~= "" then return v end
	end
end

-- the value saved, or nil when key is no sound event or value no sound
function HB.SetSound(key, value)
	if DEFAULTS.sounds[key] == nil then return nil end
	if value == "" or value == "off" or value == nil or value == false then
		value = false
	else
		value = HB.SoundValue(tonumber(value) or value)
		if value == nil then return nil end
	end
	HB.db.sounds[key] = value
	if key:match("^hazard") and HB.RefreshHazards then HB.RefreshHazards() end
	if HB.RefreshSettingsViews then HB.RefreshSettingsViews() end
	return value
end

-- ---------------------------------------------------------------- slash
local function help()
	print_("commands:")
	print_("  /hb status - leader, role and settings")
	print_("  /hb leader [name] - set the leader (no name: your target)")
	print_("  /hb accept - accept the team offered by a new leader (or click Accept in the popup)")
	print_("  /hb team - on the leader, in a party: make this group the team and send it to every toon")
	print_("  /hb team show - list the team")
	print_("  /hb role tank|healer|dps - your role (also in the options panel); sent to the group, sets your party role")
	local events = {}
	for k in pairs(DEFAULTS.sounds) do events[#events + 1] = k end
	table.sort(events)
	print_("  /hb sound <event> <value|off> - events: " .. table.concat(events, " "))
	print_("  /hb test <event> - play a sound; /hb test alert - show the leader alert")
	print_("  /hb frame auto|show|hide - team frame on this toon (auto: the leader, and by role the healer and a dps follower)")
	print_("  /hb frame main|mini|simple|role - the view: main, Mini Heal, Simple, or by role (Main view: main; Follower view: healer Mini Heal, dps follower Simple)")
	print_("  /hb profile [name|auto] - the profile this character uses; a name picks one, auto goes back to the role's")
	print_("  /hb view - this character: Main view or Follower view (its profile and layout)")
	print_("  /hb unlock - unlock mode: move and resize HaploBox frames")
	print_("  /hb frame colors | scale <0.5-2> | solo | reset - class colours, scale, show when solo, reset position and size")
	print_("  /hb frame xp | gold | bags | ammo | buffs - show or hide level and XP, gold, free bag slots, ammo, buffs")
	print_("  /hb who - show how the game names you and your target")
	print_("  /hb options [page] - open the settings (team, profiles, look, group, sounds, modules, advanced, or a part's page such as frame, quests, whispers)")
	print_("  /hb quick - team frame quick settings; /hb debug - toggle debug output")
	print_("  /hb questfacts [questie|haplobox] - where quest facts come from: QuestieDB, or HaploBox's own tables (testing)")
	print_("  /hb cpu [seconds] - temporary: time the dispatcher's event handlers (30 s) and print the costliest")
	for _, word in ipairs(slashOrder) do
		if slashHandlers[word].help then print_("  /hb " .. word .. " " .. slashHandlers[word].help) end
	end
	print_("  Key bindings: Esc > Options > Keybindings > AddOns > HaploBox")
end

SLASH_HAPLOBOX1, SLASH_HAPLOBOX2 = "/hb", "/haplobox"
SlashCmdList.HAPLOBOX = function(input)
	local cmd, rest = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = cmd:lower()
	if slashHandlers[cmd] then
		slashHandlers[cmd].run(rest)
	elseif cmd == "leader" then
		if rest ~= "" then HB.SetLeaderName(rest) else HB.SetLeaderName(HB.UnitIdent("target"), true) end
	elseif cmd == "accept" then
		HB.AcceptTeam()
	elseif cmd == "cpu" then
		cpuStart(rest)
	elseif cmd == "profile" then
		HB.Profiles.Slash(rest)
	elseif cmd == "role" then
		HB.SetMyRole(rest:lower())
	elseif cmd == "team" then
		if rest:lower() == "show" then print_("team: " .. HB.TeamSummary()) return end
		HB.SetTeamFromGroup()
	elseif cmd == "sound" then
		local event, value = rest:match("^(%S+)%s*(.-)$")
		if not event or HB.db.sounds[event] == nil and DEFAULTS.sounds[event] == nil then
			print_("unknown sound event") return
		end
		if value == "" then print_(event .. " = " .. tostring(HB.db.sounds[event])) return end
		value = HB.SetSound(event, value)
		if value == nil then print_("not a sound: a sound name, a number or off") return end
		print_(event .. " = " .. tostring(value))
		HB.PlaySound(event)
	elseif cmd == "test" then
		if rest == "alert" then
			HB.PlaySound("leaderAlert")
			leaderAlert("Test Follower stopped following!")
		elseif DEFAULTS.sounds[rest] ~= nil then
			HB.PlaySound(rest, true)
		else
			print_("test what? alert or a sound event")
		end
	elseif cmd == "frame" then
		local a, b = rest:lower():match("^(%S*)%s*(.-)$")
		local alias = { on = "show", off = "hide", all = "show", leader = "auto" }
		a = alias[a] or a
		-- one row part each, switched on and off
		local PART_SWITCHES = { xp = "teamShowXP", gold = "teamShowGold", bags = "teamShowBags", ammo = "teamShowAmmo",
			buffs = "teamShowBuffs", follow = "teamShowFollow", focus = "teamShowFocus", health = "teamShowHealthText",
			power = "teamShowPower", crown = "teamShowPartyLead" }
		local later = HB.SettingsDeferred() and " (after combat)" or ""
		if a == "main" or a == "mini" or a == "simple" or a == "role" then
			HB.SetOption("teamFrameView", a)
			print_("team frame view: " .. (a == "mini" and "Mini Heal" or a == "simple" and "simple" or a == "role" and "by role (main in the Main view; in the Follower view Mini Heal on the healer, simple on a dps follower)" or "main") .. later)
		elseif a == "auto" or a == "show" or a == "hide" then
			HB.SetOption("teamFrame", a)
			print_("team frame on this toon: " .. a .. later)
		elseif a == "scale" and HB.SetOption("partyScale", b) then
			print_("team frame scale: " .. HB.Option("partyScale") .. later)
		elseif a == "solo" then
			HB.SetOption("partyFrameSolo", not HB.db.partyFrameSolo)
			print_("team frame when solo: " .. (HB.db.partyFrameSolo and "shown" or "hidden") .. later)
		elseif a == "colors" or a == "colours" then
			HB.SetOption("teamClassColors", not HB.db.teamClassColors)
			print_("team frame class colours: " .. (HB.db.teamClassColors and "on" or "off") .. later)
		elseif PART_SWITCHES[a] then
			local key = PART_SWITCHES[a]
			HB.SetOption(key, not HB.db[key])
			print_("team frame " .. a .. ": " .. (HB.db[key] and "shown" or "hidden") .. later)
		elseif a == "reset" then
			if HB.ResetPartyPosition then HB.ResetPartyPosition() end
		else
			print_("team frame on this toon: " .. tostring(HB.db.teamFrame) .. ", scale " .. tostring(HB.Option("partyScale"))
				.. ". Use /hb frame auto|show|hide|main|mini|simple|role|colors|xp|gold|bags|ammo|buffs|follow|focus|health|power|crown|scale <n>|solo|reset")
		end
	elseif cmd == "who" then
		print_("you: " .. tostring(HB.UnitIdent("player")) .. "  target: " .. tostring(HB.UnitIdent("target"))
			.. "  realm: " .. tostring(myRealm()))
	elseif cmd == "status" then
		local ffa = IsFFA()
		local loot = ffa == true and "free for all" or ffa == false and "not free for all" or "unknown"
		print_("leader: " .. tostring(HB.Leader()) .. (HB.IAmLeader() and " (you)" or "")
			.. "  role: " .. tostring(HB.MyRole()) .. "  loot: " .. (IsInGroup() and loot or "not in a group"))
	elseif cmd == "options" or cmd == "config" then
		if HB.OpenOptions then HB.OpenOptions(rest ~= "" and rest:lower() or nil) end
	elseif cmd == "view" then
		HB.ToggleMainView()
	elseif cmd == "unlock" or cmd == "move" then
		HB.Unlock.Toggle()
	elseif cmd == "quick" then
		if HB.ToggleQuickSettings then HB.ToggleQuickSettings() end
	elseif cmd == "questfacts" then
		local want = rest:lower()
		if want == "parity" then HB.QuestParity.Start() return end
		if want ~= "" and not HB.SetOption("questFacts", want) then print_("questfacts: questie, haplobox or parity") end
		if HB.db.questFacts ~= "haplobox" then print_("quest facts from QuestieDB") return end
		print_("quest facts from HaploBox's own tables: quests, givers and turn-ins, objectives, NPC and object places, town services as recorded")
		print_("not known yet: class limits, quest gates, dungeons, repair, trainers by title, pet food")
	elseif cmd == "debug" then
		HB.SetOption("debug", not HB.db.debug)
		print_("debug " .. (HB.db.debug and "on" or "off"))
	else
		help()
	end
end
