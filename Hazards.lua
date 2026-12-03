-- Hazards: a sound when you stand in something harmful, and (leader) when a team
-- follower in the party does. The game client plays the sound itself through
-- C_UnitAuras.AddAuraSound, so it works in combat with no addon code running then.
-- HaploBox only registers the sounds while the client allows it (not in combat, an
-- encounter, a challenge mode or a PvP match) and registers them again when that ends.
-- The hazard list is HaploBox's own (Hazards data below), tunable with /hb hazards.
local HB = HaploBox

local M = HB.NewModule("hazards", {
	title = "Hazard warnings",
	defaults = {
		hazardSelf = true,        -- a sound when I stand in a hazard
		hazardFollowers = true,   -- leader: a sound when a team follower in the party does
		hazardAdd = "",           -- extra spell IDs, comma separated (/hb hazards add)
		hazardIgnore = "",        -- spell IDs never warned about (/hb hazards ignore)
	},
	options = {
		combat = {
			{ "hazardSelf", "toggle", "A sound when I stand in something harmful",
				help = "The game plays it, also in combat. Sound: Settings > Sounds. Tune the list with /hb hazards." },
			{ "hazardFollowers", "toggle", "A sound when a team follower in my party does", who = "leader",
				help = "A different sound; it cannot say who. Party only, not in a raid." },
			{ "hazardAdd", "text", "Also warn about these spell IDs",
				help = "Comma separated. /hb hazards seen lists what hit you in the last minute; /hb hazards add <id>." },
			{ "hazardIgnore", "text", "Never warn about these spell IDs", help = "Comma separated. /hb hazards ignore <id>." },
		},
	},
})

-- [scope][spellID] = { stack = true when more stacks should warn again }
-- scope 0: everywhere; any other number: that instance (GetInstanceInfo's instance ID).
local HAZARDS = HB.HazardData or { [0] = {} }
HB.HazardData = HAZARDS

local GATES = { "Combat", "Encounter", "ChallengeMode", "PvPMatch" }
local THROTTLE = 1

local handles = {}          -- auraSoundID -> key "unit:who:spell:trigger:file"
local pending = false       -- a refresh is owed once the client allows it
local failed = 0            -- registrations the client refused at the last refresh
local failedWhileMap = false
local registered = 0

local function restrictionState(name)
	local RA = C_RestrictedActions
	local T = Enum and Enum.AddOnRestrictionType
	if not (RA and RA.GetAddOnRestrictionState and T and T[name]) then return nil end
	local ok, s = pcall(RA.GetAddOnRestrictionState, T[name])
	if not ok or HB.secret(s) then return nil end
	return s
end
local function inactive(s)
	local S = Enum and Enum.AddOnRestrictionState
	return s == ((S and S.Inactive) or 0)
end

-- May HaploBox register sounds now? Without the restriction API: out of combat.
local function allowed()
	if not (C_RestrictedActions and C_RestrictedActions.GetAddOnRestrictionState) then
		return not InCombatLockdown()
	end
	for _, g in ipairs(GATES) do
		local s = restrictionState(g)
		if s == nil or not inactive(s) then return false end
	end
	return true
end

local function idList(s)
	local out = {}
	for id in tostring(s or ""):gmatch("%d+") do out[tonumber(id)] = true end
	return out
end

local function instanceId()
	if not GetInstanceInfo then return nil end
	local ok, _, _, _, _, _, _, _, id = pcall(GetInstanceInfo)
	if ok and type(id) == "number" and not HB.secret(id) then return id end
end

-- the spells to warn about here: { [spellID] = entry }
local function wanted()
	local out, ignore = {}, idList(HB.db.hazardIgnore)
	for id, e in pairs(HAZARDS[0] or {}) do out[id] = e end
	local here = instanceId()
	if here and here ~= 0 then for id, e in pairs(HAZARDS[here] or {}) do out[id] = e end end
	for id in pairs(idList(HB.db.hazardAdd)) do out[id] = out[id] or {} end
	for id in pairs(ignore) do out[id] = nil end
	return out
end

-- a sound value AddAuraSound takes: a file ID or a file path, never a sound kit
local function soundInfo(key)
	local v = HB.db.sounds and HB.db.sounds[key]
	if type(v) ~= "string" or v == "" then return nil end
	local id = v:match("^file:(%d+)$")
	if id then return { soundFileID = tonumber(id) } end
	if v:find("[\\/]") then return { soundFileName = v } end
end

-- the party tokens held by team followers now (leader only, party only)
local function followerUnits()
	local out = {}
	if not (HB.db.hazardFollowers and HB.IAmLeader()) or IsInRaid() then return out end
	for i = 1, 4 do
		local u = "party" .. i
		local n = HB.UnitIdent(u)
		if type(n) == "string" and not HB.secret(n) and HB.IsTeamName(n) then out[#out + 1] = { unit = u, who = HB.Norm(n) } end
	end
	return out
end

local function remove(id)
	pcall(C_UnitAuras.RemoveAuraSound, id)
	handles[id] = nil
	registered = registered - 1
end

-- What should be registered here and now: key -> { trigger, unit, spellID, sound }.
local function desired()
	local out = {}
	local T = Enum and Enum.UnitAuraSoundTrigger
	local ADDED, MORE = (T and T.Added) or 0, (T and T.ApplicationsIncreased) or 1
	local targets = {}
	local selfSnd = HB.db.hazardSelf and soundInfo("hazardSelf")
	if selfSnd then targets[#targets + 1] = { unit = "player", who = "", snd = selfSnd } end
	local folSnd = soundInfo("hazardFollower")
	if folSnd then
		for _, f in ipairs(followerUnits()) do targets[#targets + 1] = { unit = f.unit, who = f.who, snd = folSnd } end
	end
	for _, t in ipairs(targets) do
		local file = tostring(t.snd.soundFileID or t.snd.soundFileName)
		for id, e in pairs(wanted()) do
			for _, trig in ipairs(e.stack and { ADDED, MORE } or { ADDED }) do
				-- the follower's name is part of the key: a token that now holds someone
				-- else is registered again, never assumed to follow the new occupant
				out[t.unit .. ":" .. t.who .. ":" .. id .. ":" .. trig .. ":" .. file] = { trigger = trig, unit = t.unit, spellID = id, snd = t.snd }
			end
		end
	end
	return out
end

-- Registrations no longer wanted go at once (removal is never restricted); missing
-- ones are added only while the client allows it, else one refresh is owed.
local function refresh()
	if not (C_UnitAuras and C_UnitAuras.AddAuraSound and C_UnitAuras.RemoveAuraSound) then return end
	local want = M.enabled and desired() or {}
	local have = {}
	for id, key in pairs(handles) do
		if want[key] and not have[key] then have[key] = true else remove(id) end
	end
	local missing = false
	for key in pairs(want) do if not have[key] then missing = true break end end
	if not missing then pending = false return end
	if not allowed() then pending = true return end
	pending, failed = false, 0
	for key, r in pairs(want) do
		if not have[key] then
			local info = { unitToken = r.unit, spellID = r.spellID, outputChannel = "Master", throttleSeconds = THROTTLE,
				soundFileID = r.snd.soundFileID, soundFileName = r.snd.soundFileName }
			local ok, id = pcall(C_UnitAuras.AddAuraSound, r.trigger, info)
			if ok and type(id) == "number" then
				handles[id] = key
				registered = registered + 1
			else
				failed = failed + 1
			end
		end
	end
	local map = restrictionState("Map")
	failedWhileMap = failed > 0 and map ~= nil and not inactive(map)
end
HB.RefreshHazards = refresh

-- Someone joined, left or the team changed: a follower sound on a token that no
-- longer holds a team follower goes at once; the rest follows when allowed.
local function rosterChanged()
	if M.enabled then refresh() end
end

local function onRestriction(kind, state)
	if not M.enabled then return end
	if pending and allowed() then refresh() return end
	-- a refused registration while the Map restriction was on: try once more when it ends
	local T = Enum and Enum.AddOnRestrictionType
	if failedWhileMap and T and kind == T.Map and inactive(state) then
		failedWhileMap = false
		refresh()
	end
end

-- ---------------------------------------------------------------- tuning
local seen = {}   -- [spellID] = { name, at }, harmful auras on me, read out of combat

local function noteMyDebuffs()
	if InCombatLockdown() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
	for i = 1, 40 do
		local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HARMFUL")
		if not ok or type(a) ~= "table" then break end
		local id = a.spellId
		if type(id) == "number" and not HB.secret(id) then
			local name = a.name
			seen[id] = { name = (type(name) == "string" and not HB.secret(name)) and name or "?", at = GetTime() }
		end
	end
end

-- Puts one spell ID on the add list, the ignore list or neither. Both lists are
-- checked against the setting's length limit before either changes, so a list is
-- never cut short and the other one not changed alone. Returns true when saved.
local TEXT_MAX = 200   -- what a text setting keeps (Core CheckOption)
local function setId(id, add, ignore)
	local function text(key, on)
		local list = idList(HB.db[key])
		list[id] = on or nil
		local ids = {}
		for n in pairs(list) do ids[#ids + 1] = n end
		table.sort(ids)
		return table.concat(ids, ",")
	end
	local a, g = text("hazardAdd", add), text("hazardIgnore", ignore)
	if #a > TEXT_MAX or #g > TEXT_MAX then
		HB.print(("hazards: the list would be longer than %d characters; remove some IDs first (Settings or /hb hazards remove <id>)"):format(TEXT_MAX))
		return false
	end
	HB.SetOption("hazardAdd", a)      -- refreshes the sounds and the settings view
	HB.SetOption("hazardIgnore", g)
	return true
end

local function report()
	local here = instanceId()
	local n = 0
	for _ in pairs(wanted()) do n = n + 1 end
	local map = restrictionState("Map")
	HB.print(("hazards: %d spells here (instance %s), %d sounds registered, %d refused%s%s"):format(
		n, tostring(here or "?"), registered, failed, pending and ", waiting for the client to allow it" or "",
		(map ~= nil and not inactive(map)) and ", Map restriction on" or ""))
	if not soundInfo("hazardSelf") then HB.print("hazards: the sound must be file:<id> or a file path (Settings > Sounds)") end
end

local function command(rest)
	local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
	-- a spell ID: digits only, 1 to 2^31-1 (no fractions or exponents)
	local id = arg:match("^%d+$") and tonumber(arg)
	if id and (id < 1 or id > 2147483647) then id = nil end
	if (word == "add" or word == "ignore" or word == "remove") and not id then
		HB.print("hazards: " .. word .. " needs a spell ID (a whole number), e.g. /hb hazards " .. word .. " 12345")
		return
	end
	if word == "add" and id then
		if setId(id, true, false) then HB.print("hazards: warning about " .. id) end
	elseif word == "ignore" and id then
		if setId(id, false, true) then HB.print("hazards: ignoring " .. id) end
	elseif word == "remove" and id then
		if setId(id, false, false) then HB.print("hazards: " .. id .. " back to the built-in list") end
	elseif word == "seen" then
		noteMyDebuffs()
		local now, any = GetTime(), false
		for sid, s in pairs(seen) do
			if now - s.at <= 60 then HB.print(("  %d %s"):format(sid, s.name)) any = true end
		end
		if not any then HB.print("hazards: no harmful effects on you in the last minute (read out of combat)") end
	else
		report()
	end
end

-- the first defaults were game file paths the client does not play: move them to IDs
local OLD_DEFAULTS = {
	hazardSelf = { ["Sound\\Interface\\RaidWarning.ogg"] = "file:567458" },
	hazardFollower = { ["Sound\\Interface\\AlarmClockWarning3.ogg"] = "file:567399" },
}
local function migrateSounds()
	local snd = HB.db and HB.db.sounds
	if not snd then return end
	for key, map in pairs(OLD_DEFAULTS) do
		if map[snd[key]] then snd[key] = map[snd[key]] end
	end
end

function M:OnEnable()
	migrateSounds()
	self:RegisterCallback("ProfileChanged", migrateSounds)
	for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED" }) do
		self:RegisterEvent(e, refresh)
	end
	self:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", onRestriction)
	self:RegisterEvent("GROUP_ROSTER_UPDATE", rosterChanged)
	self:RegisterEvent("PARTY_LEADER_CHANGED", rosterChanged)
	self:RegisterEvent("UNIT_AURA", function(unit) if unit == "player" then noteMyDebuffs() end end)
	self:RegisterCallback("ProfileChanged", refresh)
	self:RegisterSlash("hazards", command, "[add|ignore|remove <spell id> | seen] - hazard warnings: what is registered here; tune the list")
	hooksecurefunc(HB, "LayoutPartyFrame", rosterChanged)
end
