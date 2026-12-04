-- HaploBox: multibox team helper. This file holds names and team state, the addon
-- message protocol (follow state, focus, stats, team sync, whisper forwarding),
-- invites and roles, the settings, the slash commands, and the module registry every
-- feature file declares itself in (quests, loot, flights, the quest tracker and the
-- rest are modules in their own files).
-- Party.lua draws the team frame, Options.lua the options panel.
-- It avoids changing protected frames in combat and avoids known taint paths, but
-- it calls some Blizzard UI code, so it cannot promise never to taint.

local ADDON = ...
local HB = {}
local ShowTeamOffer, HideTeamOffer  -- defined further down, called earlier
_G.HaploBox = HB
-- Hooks the tests read; shipped code only defines entries here (tests/run.py checks).
HB.Test = {}

local PREFIX = "HaploBox"
local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
local VERSION = getMetadata and getMetadata(ADDON, "Version") or "?"

-- The team roles. GAME_ROLE is the single validator: anything else is "no role".
HB.ROLES = { "tank", "healer", "dps" }
local GAME_ROLE = { tank = "TANK", healer = "HEALER", dps = "DAMAGER" }
local function validRole(r) return GAME_ROLE[r] and r or nil end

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
	},
	autoAcceptInvite    = true,   -- followers accept invites from the leader
	autoRoleCheck       = true,
	autoLeaveWithLeader = false,
	autoPartyRole       = true,   -- set my party and group finder role from my team role
	ammoLow             = "200",  -- leader: "low" at this many shots or fewer
	styleFont           = "fira", -- HaploBox frames and tooltips: "fira" (Fira Sans) or "game" (the game's font)
	styleAccent         = "teal", -- accent colour: "teal" or "class" (this character's class colour)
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

local function print_(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff33ccffHaploBox|r " .. msg) end
local function debug(msg) if HB.db and HB.db.debug then print_("|cff888888" .. msg .. "|r") end end
HB.print, HB.debug, HB.secret, HB.Str = print_, debug, secret, str

-- My realm, lowercased without spaces or hyphens (as in addon senders' names). The
-- game's normalized name is kept once it is readable (after login); before that the
-- plain realm name stands in, read again each time.
local realmKnown
local function myRealm()
	if realmKnown then return realmKnown end
	local n = str(GetNormalizedRealmName and GetNormalizedRealmName())
	if n then
		realmKnown = n:gsub("[%s%-]", ""):lower()
		return realmKnown
	end
	local r = str(GetRealmName and GetRealmName())
	return r and r:gsub("[%s%-]", ""):lower() or nil
end

-- Names are compared case-insensitively. A realm suffix loses its spaces (addon
-- senders never have them, unit names may), and our own realm suffix is removed, so
-- "Name", "Name-MyRealm" and "Name-My Realm" match. Other realms stay distinct.
-- WoW Forever uses "Name Surname", normal realms "Name" or "Name-Realm".
function HB.Norm(name)
	name = str(name)
	if not name then return nil end
	name = name:match("^%s*(.-)%s*$"):lower()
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

function HB.PlaySound(key)
	local v = HB.db.sounds[key]
	if not v or v == "" then return end
	HB.lastSound = HB.lastSound or {}
	local now = GetTime()
	if (HB.lastSound[key] or 0) > now then return end
	HB.lastSound[key] = now + 0.5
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
	local channel = e.target and "WHISPER" or groupChannel()
	if not channel then return "fail" end
	local ok, r = pcall(C_ChatInfo.SendAddonMessage, PREFIX, e.msg, channel, e.target)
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

function drainQueue()
	local now = GetTime()
	sendTokens = math.min(SEND_BURST, sendTokens + (now - sendRefillAt) * SEND_RATE)
	sendRefillAt = now
	while sendQueue[1] and sendTokens >= 1 do
		local e = sendQueue[1]
		-- a check that no longer holds (the toon left the team or group) drops it unsent
		local result = (e.check and not e.check()) and "fail" or rawSend(e)
		e.tries = (e.tries or 0) + 1
		if result == "throttled" and e.tries < SEND_TRIES then
			sendTokens = 0
			break
		end
		table.remove(sendQueue, 1)
		sendTokens = sendTokens - 1
		if result ~= "ok" then
			debug("send failed (" .. result .. "): " .. e.msg:sub(1, 40))
			if e.onFail then e.onFail() end
		elseif e.onOk then
			e.onOk()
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
		local hit = (e.target and whispers and (not onlyTo or HB.Norm(e.target) == HB.Norm(onlyTo)))
			or (not e.target and groupMsgs)
		if hit then
			table.remove(sendQueue, i)
			table.insert(dropped, 1, e)
		end
	end
	for _, e in ipairs(dropped) do
		if e.onFail then pcall(e.onFail) end
	end
end

local function enqueue(msg, target, key, onFail, onOk, check)
	if key then
		for _, e in ipairs(sendQueue) do
			if e.key == key then
				e.msg, e.target, e.onFail, e.onOk, e.check = msg, target, onFail, onOk, check
				return
			end
		end
	end
	sendQueue[#sendQueue + 1] = { msg = msg, target = target, key = key, onFail = onFail, onOk = onOk, check = check }
	drainQueue()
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

local LOOT_NAMES = { freeforall = "free for all", group = "group loot" }
local LOOT_ENUM = { freeforall = "Freeforall", group = "Group" }

-- The current loot method as "freeforall", "group", another name, or nil when the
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
-- "none" (older versions parse letters only), and every toon keeps its own stored
-- role for that name. /hb role sends R|<role>|<name>.
local function clean(n) return (str(n) or ""):gsub("[|;=]", "") end

local function isTeamName(name)
	local k = HB.Norm(name)
	if not k then return false end
	if HB.IsLeaderName(name) then return true end
	for _, n in ipairs(HaploBoxTeam.order or {}) do if HB.Norm(n) == k then return true end end
	return false  -- a stored role alone does not make someone part of the team
end
HB.IsTeamName = isTeamName

-- true only for a name in the accepted team order (a stored leader name alone is not
-- enough: with someone outside the team in the party, the leader must be one of us)
function HB.InTeamOrder(name)
	local k = HB.Norm(name)
	if not k then return false end
	for _, n in ipairs(HaploBoxTeam.order or {}) do if HB.Norm(n) == k then return true end end
	return false
end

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

local function setRole(name, role)
	HaploBoxTeam.roles = HaploBoxTeam.roles or {}
	local key = HB.Norm(name)
	for n in pairs(HaploBoxTeam.roles) do
		if HB.Norm(n) == key then HaploBoxTeam.roles[n] = nil end
	end
	HaploBoxTeam.roles[name] = role
end

local function refreshTeam()
	if HB.Profiles then HB.Profiles.Check() end  -- leader or role changed: maybe another profile
	if HB.UpdateRoleControls then C_Timer.After(0.2, HB.UpdateRoleControls) end
	if HB.UpdateLeadButton then C_Timer.After(0.2, HB.UpdateLeadButton) end
	if HB.UpdateCastButtons then C_Timer.After(0.2, HB.UpdateCastButtons) end
	if HB.RevalidateIncomingHeals then HB.RevalidateIncomingHeals() end
	if HB.ScheduleLootCheck then HB.ScheduleLootCheck(1) end
	if HB.LayoutPartyFrame then HB.LayoutPartyFrame() end
	if HB.OnFollowStateChanged then HB.OnFollowStateChanged() end
end
HB.RefreshTeam = refreshTeam

-- Every leader change goes through here. Private messages still queued for the old
-- leader, and the leader's reply target, are dropped.
local function setLeader(name)
	if HB.Norm(name) ~= HB.Norm(HaploBoxTeam.leader) then
		if HaploBoxTeam.leader then dropQueued(false, true, HaploBoxTeam.leader) end
		HB.lastRelay = nil
	end
	HaploBoxTeam.leader = name
end
HB.SetLeaderRaw = setLeader  -- Lead.lua: a handover keeps the team and its roles

-- list: { name = , role = } with role nil when unknown. An unknown role keeps the
-- role this toon has stored for that name.
local function applyTeam(leader, list)
	local old = HaploBoxTeam.roles or {}
	setLeader(leader)
	if HB.BumpLeaderEpoch then HB.BumpLeaderEpoch(leader) end
	HaploBoxTeam.order = {}
	HaploBoxTeam.roles = {}
	for _, m in ipairs(list) do
		HaploBoxTeam.order[#HaploBoxTeam.order + 1] = m.name
		local role = validRole(m.role)
		if not role then
			local key = HB.Norm(m.name)
			for n, r in pairs(old) do
				if HB.Norm(n) == key then role = validRole(r) end
			end
		end
		HaploBoxTeam.roles[m.name] = role
	end
	refreshTeam()
	if HB.ApplyRoles then C_Timer.After(0.5, HB.ApplyRoles) end
end

function HB.TeamSummary()
	local parts = {}
	for _, n in ipairs(HaploBoxTeam.order or {}) do
		local r = HB.RoleOf(n) or "?"
		parts[#parts + 1] = n .. " (" .. (HB.IsLeaderName(n) and "leader, " or "") .. r .. ")"
	end
	return #parts > 0 and table.concat(parts, ", ") or "no team set"
end

-- The team message and the checks every receiver makes (parseTeam), shared by
-- /hb team and the settings list.
local TEAM_MAX_BYTES = 255   -- one addon message

local function teamWire(order, roles)
	local wire = {}
	for _, n in ipairs(order) do
		local r = roles and roles[n]
		if roles == nil then r = HB.RoleOf(n) end
		wire[#wire + 1] = clean(n) .. "=" .. (validRole(r) or "none")
	end
	return "M|" .. clean(HB.UnitIdent("player")) .. "|" .. table.concat(wire, ";")
end
local function currentWire() return teamWire(HaploBoxTeam.order or {}) end

-- What every receiver checks (parseTeam), checked before anything is stored or sent:
-- names usable and unique, this toon (the leader) on the list once, one message long.
local function checkTeam(order, roles)
	if #order == 0 then return false, "the list is empty" end
	local seen, me = {}, HB.Norm(HB.UnitIdent("player"))
	for _, n in ipairs(order) do
		local k = HB.Norm(n)
		if type(n) ~= "string" or n == "" or clean(n) ~= n or not k then return false, "a name on the list cannot be sent" end
		if seen[k] then return false, "the name " .. n .. " is there twice" end
		seen[k] = true
	end
	if not seen[me] then return false, "you lead but are not on the list (Add yourself under In the group, not in the team)" end
	if #teamWire(order, roles) > TEAM_MAX_BYTES then return false, "too long" end
	return true
end

-- Group members who are not in the team yet join it only after the leader confirms
-- them by name in a popup. The popup is tied to the exact group it showed: if the
-- group changed before the click, nothing happens and the leader presses again.
local ENROLL_POPUP = "HAPLOBOX_TEAM_ENROLL"
local enrollKey

function HB.SetTeamFromGroup(confirmedKey)
	if not IsInGroup() or IsInRaid() then
		print_("join a party (not a raid) with your team first; in a raid, add members and send the list under Team & roles in the settings")
		return
	end
	local status, key = HB.GroupStatus()
	if status == "uncertain" then print_("a group member's name is not known yet, try again in a moment") return end
	if confirmedKey and confirmedKey ~= key then
		print_("the group changed; press Send team again to see the new names")
		return
	end
	local me = clean(HB.UnitIdent("player"))
	local list, new = {}, {}
	for _, u in ipairs(partyUnits(true)) do
		local name = clean(HB.UnitIdent(u))
		if name ~= "" then
			local role = HB.RoleOf(name)
			list[#list + 1] = { name = name, role = role }
			if u ~= "player" and not isTeamName(name) then new[#new + 1] = shortName(name) end
		end
	end
	if #new > 0 and confirmedKey ~= key then
		enrollKey = key
		local text = table.concat(new, ", ")
		print_("add " .. text .. " to the team? Confirm in the popup.")
		if HB.UI then
			HB.UI.Ask({
				id = ENROLL_POPUP,
				text = "Add " .. text .. " to your team? Add only your own characters.",
				declineText = CANCEL or "Cancel",
				accept = function()
					local k = enrollKey
					enrollKey = nil
					if k then HB.SetTeamFromGroup(k) end
				end,
				decline = function() enrollKey = nil end,
			})
		end
		return
	end
	enrollKey = nil
	local order, roles = {}, {}
	for _, m in ipairs(list) do order[#order + 1] = m.name roles[m.name] = m.role end
	local ok, why = checkTeam(order, roles)
	if not ok then
		print_("team not set: " .. (why == "too long" and "the names are too long for one team message" or why))
		return
	end
	applyTeam(me, list)
	print_("team set: " .. HB.TeamSummary())
	HB.SendTeamList()   -- the same checked send as the settings list
end

-- My role, from the options panel or /hb role: stored, sent to the group, applied.
function HB.SetMyRole(r)
	if not validRole(r) then print_("role must be " .. table.concat(HB.ROLES, ", ")) return end
	local me = clean(HB.UnitIdent("player"))
	setRole(me, r)
	send("R|" .. r .. "|" .. me)
	refreshTeam()
	if HB.ApplyRoles then HB.ApplyRoles() end
	print_("role set to " .. r .. (IsInGroup() and " (sent to the group)" or ""))
end

-- This toon becomes the leader. In a party the whole group becomes the team (as /hb team).
function HB.MakeMeLeader()
	if IsInGroup() and not IsInRaid() then HB.SetTeamFromGroup() return end
	setLeader(clean(HB.UnitIdent("player")))
	refreshTeam()
	print_("you are the leader. Group up and press it again (or /hb team) to send the team to every toon.")
end

-- ---------------------------------------------------------------- the team list (settings)
-- The leader edits the team in the settings and sends it. An edit changes this toon's
-- team at once; the others get it with "Send": over the group channel only when every
-- group member is in the team, else as one addon whisper per team member in the group
-- (a raid, or a party with someone else), so nobody outside the team gets the names.
-- A queued send goes out only if the team, the leader and the recipient are still the
-- same when it leaves. A removed character is not told: it keeps its old team until
-- it gets a new one.

-- "here" (in my group and online), "offline" (in my group, offline) or "away"
function HB.TeamMemberState(name)
	local unit = groupUnit(name)
	if HB.Norm(name) == HB.Norm(HB.UnitIdent("player")) then return "here" end
	if not unit then return "away" end
	local ok, on = pcall(UnitIsConnected, unit)
	if ok and on == false then return "offline" end
	return "here"
end

-- the leader changed the list since it last went out
function HB.TeamUnsent()
	return HB.IAmLeader() and #(HaploBoxTeam.order or {}) > 0 and HaploBoxTeam.sentWire ~= currentWire()
end

-- op: "up", "down", "remove" or "add", on the member (or group member) of that name.
-- Returns true, or false and why.
function HB.EditTeam(op, name)
	if not HB.IAmLeader() then return false, "only the leader changes the team" end
	local key = HB.Norm(name)
	if not key then return false, "no name" end
	local me = clean(HB.UnitIdent("player"))
	local order, at = {}, nil
	for _, n in ipairs(HaploBoxTeam.order or {}) do order[#order + 1] = n end
	for i, n in ipairs(order) do if HB.Norm(n) == key then at = i end end
	if op == "add" and not at and key == HB.Norm(me) then
		table.insert(order, 1, me)   -- the leader puts itself back on the list, first
		op = nil
	end
	local hasMe = false
	for _, n in ipairs(order) do if HB.Norm(n) == HB.Norm(me) then hasMe = true end end
	if not hasMe then
		table.insert(order, 1, me)
		if at then at = at + 1 end
	end
	if op == "up" or op == "down" then
		if not at then return false, "not in the team" end
		local to = op == "up" and at - 1 or at + 1
		if to < 1 or to > #order then return false, "already at the " .. (op == "up" and "top" or "bottom") end
		order[at], order[to] = order[to], order[at]
	elseif op == "remove" then
		if not at then return false, "not in the team" end
		if HB.IsLeaderName(order[at]) then return false, "the leader stays in the team" end
		table.remove(order, at)
	elseif op == "add" then
		if at then return false, "already in the team" end
		local unit = groupUnit(name)
		local real = unit and clean(HB.UnitIdent(unit)) or ""
		if real == "" or HB.Norm(real) ~= key or HB.Norm(real) == HB.Norm(UNKNOWNOBJECT or "Unknown") then
			return false, "not in your group now"
		end
		order[#order + 1] = real
	elseif op ~= nil then   -- nil: only the missing self was added above
		return false, "unknown change"
	end
	local roles = {}
	for _, n in ipairs(order) do roles[n] = HB.RoleOf(n) end
	local ok, why = checkTeam(order, roles)
	if not ok then return false, why == "too long" and "the team would be too long to send" or why end
	HaploBoxTeam.order, HaploBoxTeam.roles = order, roles
	refreshTeam()
	return true
end

-- every group member is in the team (a plain team party)
local function onlyTeamHere()
	if IsInRaid() then return false end
	local status = HB.GroupStatus()
	return status == "team"
end

-- "Send": the list to the team. Returns true when something was queued.
function HB.SendTeamList()
	if not HB.IAmLeader() then print_("only the leader sends the team") return false end
	if not IsInGroup() then print_("not in a group: nobody to send the team to") return false end
	if HB.GroupStatus() == "uncertain" then print_("a group member's name is not known yet, try again in a moment") return false end
	local msg = currentWire()
	local ok, why = checkTeam(HaploBoxTeam.order or {})
	if not ok and why == "too long" then
		print_(("the team is too long to send (%d bytes, at most %d): remove a member"):format(#msg, TEAM_MAX_BYTES))
		return false
	elseif not ok then
		print_("team not sent: " .. why)
		return false
	end
	local function same() return HB.IAmLeader() and currentWire() == msg end
	local told = false
	local function failed()
		if told then return end
		told = true
		print_("team not sent: the team or the group changed; press Send again")
		if HB.RefreshSettingsViews then HB.RefreshSettingsViews() end
	end
	local function sent()
		if same() then HaploBoxTeam.sentWire = msg end
		if HB.RefreshSettingsViews then HB.RefreshSettingsViews() end
	end
	if onlyTeamHere() then
		HB.SendGroupChecked(msg, nil, sent, function() return same() and onlyTeamHere() end, failed)
		print_("sending the team to the group: " .. HB.TeamSummary())
		return true
	end
	local to = {}
	for _, n in ipairs(HaploBoxTeam.order or {}) do
		if not HB.IsLeaderName(n) and groupUnit(n) then to[#to + 1] = n end
	end
	if #to == 0 then print_("no other team member is in your group") return false end
	local left, bad = #to, false
	for _, n in ipairs(to) do
		whisper(n, msg, function() bad = true failed() end, function()
			left = left - 1
			if left == 0 and not bad then sent() end
		end, function() return same() and groupUnit(n) ~= nil and HB.InTeamOrder(n) end)
	end
	print_("sending the team to " .. #to .. " team member" .. (#to == 1 and "" or "s") .. " (by whisper): " .. HB.TeamSummary())
	return true
end

-- Parses and checks an M| team. Returns the member list, or nil and the reason.
local MAX_TEAM = 40
local function parseTeam(sender, leader, body)
	if not str(leader) or HB.Norm(sender) ~= HB.Norm(leader) then return nil, "sender is not the leader it names" end
	if not inGroup(sender) then return nil, "sender is not in my group" end
	local list, seen = {}, {}
	for entry in (body or ""):gmatch("[^;]+") do
		local name, role = entry:match("^(.-)=(%a*)$")
		local key = name and HB.Norm(name)
		if not key or key == "" then return nil, "bad entry" end
		if seen[key] then return nil, "duplicate name " .. name end
		seen[key] = true
		list[#list + 1] = { name = name, role = validRole(role) }
	end
	if #list == 0 or #list > MAX_TEAM then return nil, "bad team size" end
	if not seen[HB.Norm(leader)] then return nil, "leader missing from the team" end
	if not seen[HB.Norm(HB.UnitIdent("player"))] then return nil, "this toon is not in the team" end
	return list
end

local pendingTeam  -- a team offered by someone who is not this toon's leader

local function onTeamMessage(sender, leader, body)
	local list, why = parseTeam(sender, leader, body)
	if not list then debug("team from " .. tostring(sender) .. " ignored: " .. why) return end
	if HB.IsLeaderName(sender) then
		pendingTeam = nil
		HideTeamOffer()
		applyTeam(leader, list)
		print_("team set by |cffffff00" .. shortName(leader) .. "|r: " .. HB.TeamSummary())
		return
	end
	-- the first offer stays until answered: another leader's waits for that; a newer
	-- offer from the same leader takes its place; one from a leader who left the group
	-- no longer holds the line
	local p = pendingTeam
	if p and HB.Norm(p.leader) ~= HB.Norm(leader) and inGroup(p.leader) then
		print_("team offer from " .. shortName(leader) .. " ignored: answer " .. shortName(p.leader) .. "'s offer first")
		return
	end
	pendingTeam = { leader = leader, list = list }
	local names = {}
	for i, m in ipairs(list) do names[i] = shortName(m.name) end
	print_("|cffffff00" .. shortName(leader) .. "|r wants to lead the team (" .. table.concat(names, ", ")
		.. "). Accept in the popup, or type |cffffff00/hb accept|r.")
	ShowTeamOffer()
end

-- The waiting offer as text for the popup: leader, member names. nil when none.
function HB.PendingTeamText()
	local p = pendingTeam
	if not p then return nil end
	local names = {}
	for i, m in ipairs(p.list) do names[i] = shortName(m.name) end
	return shortName(p.leader), table.concat(names, ", ")
end

-- /hb accept, the popup or the key binding: take the team offered by someone who is
-- not (yet) this toon's leader.
function HB.AcceptTeam()
	local p = pendingTeam
	HideTeamOffer()
	if not p then print_("no team offer to accept") return end
	pendingTeam = nil
	if not inGroup(p.leader) then print_(shortName(p.leader) .. " is no longer in your group") return end
	applyTeam(p.leader, p.list)
	print_("team accepted from |cffffff00" .. shortName(p.leader) .. "|r: " .. HB.TeamSummary())
end

local function DeclineTeam()
	if not pendingTeam then return end
	print_("team from " .. shortName(pendingTeam.leader) .. " declined")
	pendingTeam = nil
end

-- /hb leader and the "make my target the leader" key binding.
-- fromTarget: the name was taken from the current target (key binding, /hb leader
-- with no name), which must be a player.
function HB.SetLeaderName(name, fromTarget)
	if fromTarget and not (UnitExists("target") and UnitIsPlayer("target")) then
		print_("target a player character to make it the leader")
		return
	end
	name = str(name) and clean(name)
	if not name or name == "" then print_("no target and no name given") return end
	setLeader(name)
	if HB.BumpLeaderEpoch then HB.BumpLeaderEpoch(name) end
	refreshTeam()
	print_("leader set to |cffffff00" .. name .. "|r")
end

local function onRoleMessage(sender, role, name)
	if HB.Norm(sender) ~= HB.Norm(name) then return end
	role = validRole(role)
	if not role then return end
	setRole(name, role)
	refreshTeam()
	debug(name .. " is now " .. role)
end

-- ---------------------------------------------------------------- events
local f = CreateFrame("Frame")
HB.frame = f
local followEndPending, lastFollowAction

local handlers = {}
local enableModules  -- the module registry below fills this in
-- Team news for modules: notify(name, ...) runs every handler a module registered
-- with RegisterCallback. FollowChanged(sender, "S" or "X"): a team member started
-- or stopped following (not the answers to F|?). StatsChanged(name, new, old).
-- StyleChanged(): the player picked another font or accent (HB.Style).
local callbacks = {}
local function notify(name, ...)
	for _, fn in ipairs(callbacks[name] or {}) do
		local ok, err = pcall(fn, ...)
		if not ok then debug(name .. ": " .. tostring(err)) end
	end
end
HB.Notify = notify  -- ProfileChanged(name): another profile is in use (Profiles.lua)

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
-- for your own character, so each toon sends S|level|xp|xpMax|rested|copper|free|slots|ammo
-- when one of them changes (at most once a second; ammo alone at most every 5 seconds)
-- and when asked with F|?. ammo is empty when unknown or not used; older builds send
-- seven fields and ignore the eighth.
HB.stats = {}
-- water, food and stones (conjured supplies, Supplies.lua) are empty when that part
-- is off; older builds ignore them.
-- pet (Pets.lua) is the pet state 0..5, empty when that part is off or nothing applies.
-- win is this game window's physical pixel area (Profiles.lua: the biggest window of
-- the team is the main window); older builds leave it out or ignore it.
local STAT_FIELDS = { "lvl", "xp", "xpMax", "rest", "copper", "free", "slots", "ammo", "water", "food", "stones", "pet", "win" }
local SUPPLY_FIELDS = { water = true, food = true, stones = true }
local function num(v)
	if v == nil or secret(v) then return nil end
	return tonumber(v)
end

local function bagSpace()
	local CC = C_Container
	local numSlots = (CC and CC.GetContainerNumSlots) or GetContainerNumSlots
	local numFree = (CC and CC.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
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

-- Ammo left: the count of the item in the ammo slot (the game counts every stack of
-- it in the bags). Nothing there: 0 when the ranged weapon takes ammo (bow, gun,
-- crossbow), else nil. nil also when the client or the item data cannot tell.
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
local function ammoCount()
	local slot = slotId("AmmoSlot")
	if not slot or not GetInventoryItemCount then return nil end
	if itemId(slot) then
		local ok, n = pcall(GetInventoryItemCount, "player", slot)
		return ok and num(n) or nil
	end
	local ranged = itemId(slotId("RangedSlot"))
	if not ranged then return nil end
	local info = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if not info then return nil end
	local ok, _, _, _, _, _, classId, subId = pcall(info, ranged)
	classId, subId = ok and num(classId), ok and num(subId)
	if classId ~= 2 or not subId then return nil end
	return AMMO_WEAPONS[subId] and 0 or nil
end

local function atMaxLevel(lvl)
	if IsXPUserDisabled and IsXPUserDisabled() then return true end
	if IsPlayerAtEffectiveMaxLevel then
		local ok, v = pcall(IsPlayerAtEffectiveMaxLevel)
		if ok and v ~= nil and not secret(v) then return v end
	end
	local cap = num(MAX_PLAYER_LEVEL)
	return lvl and cap and lvl >= cap or false
end

local function myStats()
	local s = { lvl = num(UnitLevel("player")) }
	if atMaxLevel(s.lvl) then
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
	s.win = HB.Profiles and HB.Profiles.MyArea()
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
	if HB.OnStatsChanged then HB.OnStatsChanged(k) end
	if HB.Profiles and HB.Profiles.OnStats then HB.Profiles.OnStats(name, s) end  -- the biggest window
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
	if s.win and (s.win ~= math.floor(s.win) or s.win < 1 or s.win > 100000000) then s.win = nil end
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
-- In a raid with someone outside the team the stats go to the leader alone, so the
-- window size (the team's biggest window is the main window, Profiles.lua) goes to
-- each other team member in the raid by whisper. A team-only raid has it in S.
local function raidMixed() return IsInRaid() and HB.GroupStatus() ~= "team" end
local function sendArea()
	if not raidMixed() or not isTeamName(HB.UnitIdent("player")) then return end
	local area = HB.Profiles and HB.Profiles.MyArea()
	local msg = "V|" .. (area and tostring(area) or "")
	for _, name in ipairs(teamMembersInGroup("raid")) do
		enqueue(msg, name, "V>" .. HB.Norm(name), nil, nil, function()
			return raidMixed() and isTeamName(HB.UnitIdent("player")) and isTeamName(name) and inGroup(name)
		end)
	end
end
-- V|<digits> or V| (unknown); anything else is dropped
local function onArea(sender, msg)
	if not IsInRaid() or not HB.FromTeamHere(sender) then return end
	local digits = type(msg) == "string" and msg:match("^V|(%d*)$")
	if not digits then return end
	local area = tonumber(digits)
	if digits ~= "" and not (area and area >= 1 and area <= 100000000) then return end
	if HB.Profiles and HB.Profiles.TakeArea then HB.Profiles.TakeArea(sender, area, true) end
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
	"BAG_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
	handlers[e] = updateMyStats
end
local baseSizeChanged = handlers.DISPLAY_SIZE_CHANGED
function handlers.DISPLAY_SIZE_CHANGED(...)
	baseSizeChanged(...)
	sendArea()
end
function handlers.UNIT_INVENTORY_CHANGED(unit)
	if unit == "player" then updateMyStats() end
end
-- item data that arrives late can tell whether the ranged weapon takes ammo
handlers.GET_ITEM_INFO_RECEIVED = updateMyStats

-- ---------------------------------------------------------------- text over addon whispers
-- Long text goes to one toon in pieces: one addon message holds at most 255 bytes,
-- and a receiver joins at most 10 pieces. Used by whisper forwarding (Whispers.lua).
local MAX_MSG, MAX_PIECES = 255, 10

-- Pieces for head|i|n|piece, each within MAX_MSG; nil when it cannot fit.
local function splitText(head, text, limit)
	for n = 1, limit or MAX_PIECES do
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
-- runs once when the game has taken every piece.
local function sendText(target, head, text, onFail, onDone)
	local pieces = splitText(head, text or "")
	local failed, left = false, pieces and #pieces or 0
	local function fail()
		if failed then return end
		failed = true
		if onFail then onFail() end
	end
	local function ok()
		left = left - 1
		if left == 0 and not failed and onDone then onDone() end
	end
	if not pieces then fail() return end
	for i, p in ipairs(pieces) do whisper(target, head .. "|" .. i .. "|" .. #pieces .. "|" .. p, fail, ok) end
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
	sendArea()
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
		sendArea()
	end)
end

-- every default (core and modules) a settings table does not have yet
function HB.FillDefaults(t)
	for k, v in pairs(DEFAULTS) do
		if t[k] == nil then
			t[k] = type(v) == "table" and CopyTable(v) or v
		end
	end
	if type(t.sounds) ~= "table" then t.sounds = CopyTable(DEFAULTS.sounds) end
	for k, v in pairs(DEFAULTS.sounds) do
		if t.sounds[k] == nil then t.sounds[k] = v end
	end
	if type(t.modules) ~= "table" then t.modules = {} end
end

function handlers.ADDON_LOADED(name)
	if name ~= ADDON then return end
	HaploBoxDB = HaploBoxDB or {}
	HaploBoxTeam = HaploBoxTeam or {}
	-- per character: click-casting bindings; kept as it is, made only when missing
	if type(HaploBoxCharDB) ~= "table" then HaploBoxCharDB = {} end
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
	if type(unit) ~= "string" or not (unit:match("^party%d$") or unit:match("^raid%d+$")) then return end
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
--   S     toon -> group        S|lvl|xp|xpMax|rested|copper|free|slots|ammo|water|food|stones|pet|win team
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
--   V     toon -> toon         V|<area> (window size; empty: unknown)   team, whisper only, raid only
--   N     toon -> leader       N|<h|o|u>|<map>|<x>|<y>|<src>|<age>|<name> (Nodes.lua)   team, whisper only
--   I     healer -> team       I|<id>|<target>|<amount>|<ms>, I|<id>|- (Heals.lua)       team
-- A kind counts on the group channel, and as an addon whisper only when it is in
-- WHISPER_KINDS (W, Y, K, B, N, S, I, G, V, M); B, N, G and V never on the group
-- channel. S and M go by whisper when the group has someone outside the team; W, Y
-- and K went on the group channel in versions before 0.9.0 and are still taken there.
-- Anything else (older HELLO messages included) is dropped.
local POLICY = {
	M = "offer", R = "team", F = "team", T = "team", S = "team", E = "team",
	P = "leader", D = "leader", W = "team", Y = "leader", K = "team",
	Q = "leader", B = "team", H = "team", N = "team", I = "team", G = "team", V = "team",
}
local WHISPER_KINDS = { W = true, Y = true, K = true, B = true, N = true, S = true, I = true, G = true, V = true, M = true }
local WHISPER_ONLY = { B = true, N = true, G = true, V = true }  -- never on a group channel
local GROUP_CHANNELS = { PARTY = true, RAID = true, INSTANCE_CHAT = true }

-- ---------------------------------------------------------------- modules
-- Every feature is a module the player can switch off. A file declares its module
-- with HB.NewModule when it loads and does all its work in OnEnable, which runs at
-- ADDON_LOADED only when the module is on, so a module that is off registers no
-- events, message kinds or slash words. Switching a module on or off takes a /reload.
local modules, moduleById = {}, {}
local moduleEvents = {}   -- event -> handlers of modules that are on
local commHandlers = {}   -- message kind -> handler(sender, msg, channel)
local slashHandlers = {}  -- /hb word -> { run = fn(rest), help = text }
local slashOrder = {}     -- the words in the order modules registered them, for /hb help
HB.modules = modules

-- Message kinds and /hb words the core still handles itself. A feature that moves
-- into a module takes its kind or word out of these lists in the same change, so
-- each kind and word has one owner.
local CORE_KINDS = {
	M = true, R = true, F = true, T = true, S = true, V = true,
}
local CORE_WORDS = {}
for w in ("leader accept role team "
	.. "sound test frame who status options config quick debug help profile unlock move"):gmatch("%S+") do CORE_WORDS[w] = true end

-- While a module starts, its registrations wait here and take effect only if its
-- OnEnable finishes without an error; a module that fails leaves nothing behind.
local staged

local Module = {}
Module.__index = Module

local function addEvent(event, fn)
	local list = moduleEvents[event]
	if not list then
		list = {}
		moduleEvents[event] = list
		pcall(HB.frame.RegisterEvent, HB.frame, event)  -- some events do not exist on every client
	end
	list[#list + 1] = fn
end

local function register(apply)
	if staged then staged.list[#staged.list + 1] = apply else apply() end
end

function Module:RegisterEvent(event, fn)
	register(function() addEvent(event, fn) end)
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
-- The values a choice setting may take, from its settings item ({ key, "cycle",
-- label, choices = { ... } }): modules register theirs in HB.NewModule, the settings
-- window its own sections. HB.CheckOption refuses anything else (also on import).
-- An item with range = { min, max } also takes any whole number in that range (max
-- left out: no upper bound): its list only offers presets, and a profile may hold
-- another valid number.
local CHOICES, RANGES = {}, {}
function HB.RegisterChoices(items)
	for _, it in ipairs(items or {}) do
		if it[2] == "cycle" and type(it.choices) == "table" then
			local allowed = {}
			for _, v in ipairs(it.choices) do allowed[v] = true end
			CHOICES[it[1]] = allowed
			RANGES[it[1]] = type(it.range) == "table" and it.range or nil
		end
	end
end
local function inRange(key, value)
	local r = RANGES[key]
	local n = r and type(value) == "string" and #value <= 200 and value:match("^%d+$") and tonumber(value)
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

function handlers.CHAT_MSG_ADDON(prefix, msg, channel, sender)
	if prefix ~= PREFIX or secret(msg) or secret(sender) or secret(channel) or type(msg) ~= "string" then return end
	if HB.Norm(sender) == HB.Norm(HB.UnitIdent("player")) then return end
	local kind = msg:match("^([^|]*)")
	if not accepted(kind, channel, sender) then
		debug("ignored " .. kind:sub(1, 8) .. " from " .. tostring(sender) .. " (" .. tostring(channel) .. ")")
		return
	end
	if commHandlers[kind] then commHandlers[kind](sender, msg, channel) return end
	if kind == "S" then onStats(sender, select(2, strsplit("|", msg))) return end
	if kind == "V" then onArea(sender, msg) return end
	local _, code, arg = strsplit("|", msg)
	if kind == "M" then onTeamMessage(sender, code, arg) return end
	if kind == "R" then onRoleMessage(sender, code, arg) return end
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

-- ---------------------------------------------------------------- team offer popup
-- A team offer from a new leader shows an Accept / Decline popup on this toon, after
-- combat if it arrives in combat. /hb accept and the key binding do the same.
local OFFER_POPUP = "HAPLOBOX_TEAM_OFFER"

function ShowTeamOffer()
	local leader, names = HB.PendingTeamText()
	if not leader or not HB.UI then return end
	if InCombatLockdown() then
		HB.UI.HideAsk(OFFER_POPUP)   -- an older text never stays up for a newer offer
		HB.AfterCombat("teamOffer", ShowTeamOffer)
		return
	end
	HB.CancelAfterCombat("teamOffer")
	-- the popup answers the offer it shows, and no other
	local shown = pendingTeam
	HB.UI.Ask({  -- a newer offer from the same leader takes this one's place
		id = OFFER_POPUP,
		text = leader .. " wants to lead your team (" .. names .. ").",
		data = shown,
		accept = function(d) if pendingTeam == d then HB.AcceptTeam() end end,
		decline = function(d) if pendingTeam == d then DeclineTeam() end end,  -- a click only, not Esc
	})
end

function HideTeamOffer()
	HB.CancelAfterCombat("teamOffer")
	if HB.UI then HB.UI.HideAsk(OFFER_POPUP) end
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
			if not ok then
				local h = geterrorhandler and geterrorhandler()
				if not (h and pcall(h, err)) then print_("after combat: " .. tostring(err)) end
			end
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

f:SetScript("OnEvent", function(_, event, ...)
	local h = handlers[event]
	if h then
		local ok, err = pcall(h, ...)
		if not ok then debug(event .. ": " .. tostring(err)) end
	end
	for _, mh in ipairs(moduleEvents[event] or {}) do
		local ok, err = pcall(mh, ...)
		if not ok then debug(event .. ": " .. tostring(err)) end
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

-- ---------------------------------------------------------------- settings
-- Every change to a saved setting goes through HB.SetOption: the options window, the
-- quick settings popup and the slash commands. It checks the value, saves it, applies
-- it and refreshes whatever settings view is open. Returns the saved value, or nil
-- when the value was refused. Team frame changes made in combat apply after combat.
local SCALE_MIN, SCALE_MAX = 0.5, 2
local FRAME_KEYS = {
	teamFrame = true, partyFrameSolo = true, partyScale = true,
	teamClassColors = true, teamShowXP = true, teamShowGold = true, teamShowBags = true, teamShowBuffs = true,
	teamShowAmmo = true, teamView = true, teamHeader = true, teamHealPrediction = true, teamCastBars = true, teamManaRule = true, teamShowHots = true,
	teamHotNames = true, teamRequiredBuffs = true, teamBuffOverview = true, teamDebuffOverview = true,
	teamMiniRow = true, teamMiniDeficit = true, teamMiniAggro = true, teamMiniPets = true, teamMiniNames = true, teamHideBlizzard = true,
	teamShowSupplies = true, teamShowPets = true,
}

-- a value a setting may take, cleaned (trimmed, rounded), or nil
function HB.CheckOption(key, value)
	local default = DEFAULTS[key]
	if default == nil or type(default) == "table" then return nil end
	if CHOICES[key] then
		if not (CHOICES[key][value] or inRange(key, value)) then return nil end
	elseif key == "partyScale" then
		value = HB.Clamp(tonumber(value), SCALE_MIN, SCALE_MAX)
		if not value then return nil end
		value = math.floor(value * 100 + 0.5) / 100
	elseif type(default) == "boolean" then
		value = value and true or false
	elseif type(default) == "string" then
		if type(value) ~= "string" then return nil end
		value = value:gsub("|", ""):match("^%s*(.-)%s*$"):sub(1, 200)
	else
		return nil
	end
	return value
end

-- what a changed setting does at once (also after a profile switch)
function HB.OptionEffects(key, value)
	if FRAME_KEYS[key] and HB.LayoutPartyFrame then
		HB.LayoutPartyFrame()
	end
	if key == "hideQuestTracker" and HB.ApplyQuestTracker then HB.ApplyQuestTracker() end
	if (key == "styleFont" or key == "styleAccent") and HB.Style then
		HB.Style.Apply()
		notify("StyleChanged")
	end
	if key == "autoFFA" and value and HB.ScheduleLootCheck then HB.ScheduleLootCheck(0.5) end
	if key == "autoPartyRole" and value and HB.ApplyRoles then HB.ApplyRoles() end
	if key == "teamSendHeals" and not value and HB.StopHealAnnouncements then HB.StopHealAnnouncements() end
	if key == "nodeShare" and not value and HB.ClearNodeQueue then HB.ClearNodeQueue() end
	if key == "castAssist" and HB.UpdateCastButtons then HB.UpdateCastButtons() end
	if key == "clickBlizzard" and HB.ApplyClickCast then HB.ApplyClickCast() end
	if (key == "dispelRows" or key == "decurseBar" or key == "decurseVertical" or key == "decurseSize") and HB.UpdateDispels then HB.UpdateDispels() end
	if key == "leadButton" and HB.UpdateLeadButton then HB.UpdateLeadButton() end
	if (key == "tradeFill" or key == "tradeAutoFill") and HB.RevalidateTrade then HB.RevalidateTrade() end
	if key:match("^hazard") and HB.RefreshHazards then HB.RefreshHazards() end
	if key:match("^node") and HB.RefreshNodePins then HB.RefreshNodePins() end
	if key:match("^meter") and HB.UpdateMeters then HB.UpdateMeters() end
end

function HB.SetOption(key, value)
	value = HB.CheckOption(key, value)
	if value == nil then return nil end
	HB.db[key] = value
	HB.OptionEffects(key, value)
	if HB.RefreshSettingsViews then HB.RefreshSettingsViews() end
	return value
end

-- Key binding: main <-> Mini Heal; /hb frame main|mini|simple|role. This account's view only; nothing is sent.
function HB.ToggleView()
	-- from "by role" it goes to the opposite of what is shown now
	local now = HB.WantedView and HB.WantedView() or HB.db.teamView
	local v = HB.SetOption("teamView", now == "mini" and "main" or "mini")
	print_("team frame view: " .. (v == "mini" and "Mini Heal" or "main") .. (HB.SettingsDeferred() and " (after combat)" or ""))
end

-- true when a team frame change waits for the end of combat
function HB.SettingsDeferred() return InCombatLockdown() and true or false end

function HB.SetSound(key, value)
	if DEFAULTS.sounds[key] == nil then return nil end
	if value == "" or value == "off" or value == nil or value == false then
		value = false
	elseif tonumber(value) then
		value = tonumber(value)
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
	print_("  /hb frame main|mini|simple|role - the view: main, Mini Heal, Simple, or by role (main window: main; small window: healer Mini Heal, dps follower Simple)")
	print_("  /hb profile [name|auto] - the profile this character uses; a name picks one, auto goes back to the role's")
	print_("  /hb unlock - unlock mode: move and resize HaploBox frames (also /hb frame unlock; /hb frame lock closes it)")
	print_("  /hb frame colors | scale <0.5-2> | solo | reset - class colours, scale, show when solo, reset position and size")
	print_("  /hb frame xp | gold | bags | ammo | buffs - show or hide level and XP, gold, free bag slots, ammo, buffs")
	print_("  /hb who - show how the game names you and your target")
	print_("  /hb options [page] - open the settings (team, profiles, look, group, sounds, modules, advanced, or a part's page such as frame, quests, whispers)")
	print_("  /hb quick - team frame quick settings; /hb debug - toggle debug output")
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
		print_(event .. " = " .. tostring(value))
		HB.PlaySound(event)
	elseif cmd == "test" then
		if rest == "alert" then
			HB.PlaySound("leaderAlert")
			leaderAlert("Test Follower stopped following!")
		elseif DEFAULTS.sounds[rest] ~= nil then
			HB.lastSound = {}
			HB.PlaySound(rest)
		else
			print_("test what? alert or a sound event")
		end
	elseif cmd == "frame" then
		local a, b = rest:lower():match("^(%S*)%s*(.-)$")
		local alias = { on = "show", off = "hide", all = "show", leader = "auto" }
		a = alias[a] or a
		local later = HB.SettingsDeferred() and " (after combat)" or ""
		if a == "main" or a == "mini" or a == "simple" or a == "role" then
			HB.SetOption("teamView", a)
			print_("team frame view: " .. (a == "mini" and "Mini Heal" or a == "simple" and "simple" or a == "role" and "by role (main in the main window; Mini Heal on the healer, simple on a dps follower in a small window)" or "main") .. later)
		elseif a == "auto" or a == "show" or a == "hide" then
			HB.SetOption("teamFrame", a)
			print_("team frame on this toon: " .. a .. later)
		elseif a == "scale" and HB.SetOption("partyScale", b) then
			print_("team frame scale: " .. HB.db.partyScale .. later)
		elseif a == "solo" then
			HB.SetOption("partyFrameSolo", not HB.db.partyFrameSolo)
			print_("team frame when solo: " .. (HB.db.partyFrameSolo and "shown" or "hidden") .. later)
		elseif a == "unlock" then
			HB.Unlock.Open()
		elseif a == "lock" then
			HB.Unlock.Close()
		elseif a == "colors" or a == "colours" then
			HB.SetOption("teamClassColors", not HB.db.teamClassColors)
			print_("team frame class colours: " .. (HB.db.teamClassColors and "on" or "off") .. later)
		elseif a == "xp" or a == "gold" or a == "bags" or a == "ammo" or a == "buffs" then
			local key = ({ xp = "teamShowXP", gold = "teamShowGold", bags = "teamShowBags", ammo = "teamShowAmmo",
				buffs = "teamShowBuffs" })[a]
			HB.SetOption(key, not HB.db[key])
			print_("team frame " .. a .. ": " .. (HB.db[key] and "shown" or "hidden") .. later)
		elseif a == "reset" then
			if HB.ResetPartyPosition then HB.ResetPartyPosition() end
		else
			print_("team frame on this toon: " .. tostring(HB.db.teamFrame) .. ", scale " .. tostring(HB.db.partyScale)
				.. ". Use /hb frame auto|show|hide|main|mini|simple|role|unlock|lock|colors|xp|gold|bags|ammo|buffs|scale <n>|solo|reset")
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
	elseif cmd == "unlock" or cmd == "move" then
		HB.Unlock.Toggle()
	elseif cmd == "quick" then
		if HB.ToggleQuickSettings then HB.ToggleQuickSettings() end
	elseif cmd == "debug" then
		HB.SetOption("debug", not HB.db.debug)
		print_("debug " .. (HB.db.debug and "on" or "off"))
	else
		help()
	end
end
