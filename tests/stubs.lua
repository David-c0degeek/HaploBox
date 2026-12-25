-- Minimal WoW API stubs, enough to load HaploBox in plain Lua 5.1 and drive it with
-- events. The game world lives in W; a test changes W and calls fire(event, ...).
--
-- What the stubs do not model, so a test that passes here can still fail in the game:
-- - Time: C_Timer.After and NewTimer run on advance(); a ticker is recorded in W.tickers
--   and never run (a test calls its fn), and no OnUpdate script runs.
-- - Units: UnitInRange (in range), UnitReaction (4, friendly), IsResting (false) and
--   UnitIsConnected (true) answer constants unless a test replaces them.
-- - Secrets: a secret is a plain value listed in W.secrets, so a secret number still
--   takes arithmetic, comparison and concatenation, which the game refuses; a test that
--   needs the refusal uses W.secret(). Even that one passes a truth test and an == against
--   a plain value, which Lua 5.1 cannot refuse: the source scan in tests/run.py
--   (secret_misuse) looks for those. Only UnitIsUnit answers a secret by the client's own
--   rule (W.restrictedMap, a compound token); every other secret is one a test hands in.
-- - Widget methods: a frame has the methods stubbed here, the tooltip methods in
--   tooltipModel and GAME_METHODS (the game's methods HaploBox calls, from the pins; most
--   do nothing); any other name is nil, also a real game method HaploBox never calls.
-- - Hooked functions: the game functions our hooks hook (HOOKED_FUNCTIONS, the contracts'
--   "called") exist and do nothing unless a stub or a test gives them a body.
-- - Protection: in combat, frames from a Secure template, their parents, the frames they
--   are anchored to and the game frames a test marks refuse the documented protected
--   methods and SetAttribute. A frame stays marked after the anchor to it is gone, and its
--   own parents are not marked; taint and every other restriction are not checked.
-- - Events: frames get an event in the order they registered; the game promises no order.
-- - Drawing: sizes and points are what the code set, text is 10 wide unless a test
--   sets W.textWidth, and a screen position exists only for a frame anchored by
--   explicit points down to UIParent.
W = {
	now = 100, me = "Haplo", realm = "Forever",
	units = {},          -- unit token -> name, e.g. W.units.party1 = "Elya"
	raid = false, instance = false, combat = false,
	sent = {},           -- addon messages that went out: { msg, channel, target }
	whispers = {},       -- chat whispers: { text, who }
	printed = {},        -- lines added to the chat frame
	timers = {},
	sendResults = {},    -- queued return values for SendAddonMessage (default: success)
	accepted = 0, questAccepted = 0, left = 0, lfgRoles = nil, questnpc = nil,
	header = false,      -- true: SecureGroupHeaderTemplate exists (test_header.lua)
	frames = {},         -- every frame made, in order
}

function GetTime() return W.now end
-- milliseconds of CPU time: W.clock() when a test sets it, else the runner's own clock
function debugprofilestop() if W.clock then return W.clock() end return os.clock() * 1000 end
function GetRealmName() return W.realm end
-- W.secrets: values the client would mark secret (tests pick odd numbers for them)
function issecretvalue(v) return W.secrets ~= nil and v ~= nil and W.secrets[v] == true end
-- a new secret that raises on arithmetic, ordering, concatenation, indexing and calling
local function refuse() error("a secret value was used", 2) end
local SECRET = { __add = refuse, __sub = refuse, __mul = refuse, __div = refuse, __mod = refuse, __pow = refuse,
	__unm = refuse, __concat = refuse, __lt = refuse, __le = refuse, __index = refuse, __newindex = refuse,
	__call = refuse }
function W.secret()
	local s = setmetatable({}, SECRET)
	W.secrets = W.secrets or {}
	W.secrets[s] = true
	return s
end
-- the client's error handler: by default it keeps each error in W.reported, and a test
-- that leaves one there fails (runTest, tests/helpers.lua); W.errorStack and
-- W.errorLocals: what debugstack and debuglocals give at the error
W.reported = {}
function W.recordError(e) W.reported[#W.reported + 1] = tostring(e) end
W.errorHandler = W.recordError
function geterrorhandler() return W.errorHandler end
function seterrorhandler(fn) W.errorHandler = fn end
function GetCallstackHeight() return 5 end
-- W.marked[table or _G][key] = the addon that wrote it last; W.askFails[key]: the call raises
function issecurevariable(t, k)
	if k == nil then t, k = _G, t end
	if W.askFails and W.askFails[k] then error("cannot ask " .. k) end
	local who = W.marked and W.marked[t] and W.marked[t][k]
	if who then return false, who end
	return true
end
function date(fmt, t) return os.date(fmt, t) end
function GetErrorCallstackHeight() return 2 end
-- W.stackReads, W.localsReads: how often each was read
function debugstack(level)
	W.stackLevel, W.stackReads = level, (W.stackReads or 0) + 1
	return W.errorStack or "Interface/AddOns/Some/File.lua:1: in function"
end
function debuglocals(level)
	W.localsLevel, W.localsReads = level, (W.localsReads or 0) + 1
	return W.errorLocals or "x = 1"
end
function strsplit(sep, s)
	local out, pos = {}, 1
	while true do
		local a, b = s:find(sep, pos, true)
		if not a then out[#out + 1] = s:sub(pos) break end
		out[#out + 1] = s:sub(pos, a - 1)
		pos = b + 1
	end
	return unpack(out)
end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function CopyTable(t)
	local o = {}
	for k, v in pairs(t) do o[k] = type(v) == "table" and CopyTable(v) or v end
	return o
end
-- runs fn after the original, like the game's hooksecurefunc; a missing original raises, as there
function hooksecurefunc(a, b, c)
	local t, name, fn = _G, a, b
	if type(a) == "table" then t, name, fn = a, b, c end
	local orig = t[name]
	if type(orig) ~= "function" then error("hooksecurefunc: " .. tostring(name) .. " is not a function", 2) end
	t[name] = function(...)
		local r = { orig(...) }
		fn(...)
		return unpack(r)
	end
end

-- quest log: W.quests = { { title, id, header } }; W.questSel: the selected quest ID;
-- W.pushes: the log indexes pushed to the party
local function questIndex(id)
	for i, q in ipairs(W.quests or {}) do if not q.header and q.id == id then return i end end
end
C_QuestLog = {
	GetTrivialRange = function() return W.trivialRange or 5 end,
	GetNumQuestLogEntries = function() return #(W.quests or {}) end,
	GetInfo = function(i)
		local q = (W.quests or {})[i]
		if q then return { title = q.title, questID = q.id or 0, isHeader = q.header == true, questLogIndex = i } end
	end,
	GetSelectedQuest = function() return W.questSel or 0 end,
	SetSelectedQuest = function(id) W.questSel = id end,
	SetAbandonQuest = function() W.abandonSel = W.questSel end,
	GetAbandonQuest = function() return W.abandonSel or 0 end,
	-- W.abandonItems: the item IDs abandoning takes away (nil: none)
	GetAbandonQuestItems = function() return W.abandonItems end,
	GetTitleForQuestID = function(id) local i = questIndex(id) return i and W.quests[i].title or nil end,
	AbandonQuest = function()
		local i = questIndex(W.abandonSel)
		local q = i and table.remove(W.quests, i)
		W.abandoned = W.abandoned or {}
		if q then W.abandoned[#W.abandoned + 1] = q.title end
	end,
	GetLogIndexForQuestID = function(id) return questIndex(id) end,
	-- W.quests[i].complete, W.quests[i].objs = { { have, need }, ... }
	IsComplete = function(id)
		local i = questIndex(id)
		if i and W.quests[i].completeUnknown then return nil end
		return i and W.quests[i].complete == true
	end,
	-- W.questsDone: quest IDs turned in
	-- W.questTags[id]: the tag ID, or "secret"; W.tagReads[id] counts the reads;
	-- W.secretTagName[id]: the tag's name comes back secret
	GetQuestTagInfo = function(id)
		W.tagReads = W.tagReads or {}
		W.tagReads[id] = (W.tagReads[id] or 0) + 1
		local t = W.questTags and W.questTags[id]
		if t == "secret" then
			local s = {}
			W.secrets = W.secrets or {}
			W.secrets[s] = true
			return { tagID = s, tagName = "?" }
		end
		if t and W.secretTagName and W.secretTagName[id] then
			local s = {}
			W.secrets = W.secrets or {}
			W.secrets[s] = true
			return { tagID = t, tagName = s }
		end
		if t then return { tagID = t, tagName = "tag " .. t } end
	end,
	-- W.repeatable[id]: true, false, or "secret" (a value the addon cannot read)
	IsRepeatableQuest = function(id)
		local v = W.repeatable and W.repeatable[id]
		if v == "secret" then
			local s = {}
			W.secrets = W.secrets or {}
			W.secrets[s] = true
			return s
		end
		return v == true
	end,
	IsQuestFlaggedCompleted = function(id)
		if W.questsUnknown and W.questsUnknown[id] then return nil end
		return W.questsDone ~= nil and W.questsDone[id] == true
	end,
	GetQuestObjectives = function(id)
		local i, list = questIndex(id), {}
		for _, o in ipairs(i and W.quests[i].objs or {}) do
			list[#list + 1] = { text = o.text or "", type = "monster", finished = o[1] >= o[2], numFulfilled = o[1], numRequired = o[2] }
		end
		return list
	end,
	IsPushableQuest = function() return true end,
	-- W.watched: the watched quest IDs in order
	GetNumQuestWatches = function() return #(W.watched or {}) end,
	GetQuestIDForQuestWatchIndex = function(i) return (W.watched or {})[i] end,
}
-- W.superTracked: the quest the arrow points at (0: none); W.onWaypoint: it points at the
-- user waypoint W.waypoint ({ uiMapID, position = { x, y } }); W.noWaypointMaps[map]: none there
C_SuperTrack = {
	SetSuperTrackedQuestID = function(id) W.superTracked, W.onWaypoint = id, false end,
	GetSuperTrackedQuestID = function() return W.superTracked or 0 end,
	IsSuperTrackingUserWaypoint = function() return W.onWaypoint == true end,
	SetSuperTrackedUserWaypoint = function(on) W.onWaypoint = on and W.waypoint ~= nil; if on then W.superTracked = 0 end end,
}
UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { uiMapID = map, position = { x = x, y = y } } end }
function QuestLogPushQuest(i) W.pushes = W.pushes or {} W.pushes[#W.pushes + 1] = { n = 1, index = i } end
UISpecialFrames = {}   -- frames Esc closes
-- W.addonsLoaded: names of other addons that are loaded
C_AddOns = {
	GetAddOnMetadata = function(_, field) return field == "Version" and "test" or nil end,
	IsAddOnLoaded = function(n) return W.addonsLoaded ~= nil and W.addonsLoaded[n] == true end,
}

-- units
local function unitName(u)
	if u == "player" then return W.me end
	if W.objects and W.objects[u] then return W.objects[u].name end
	if u == "questnpc" then return W.questnpc end
	return W.units[u]
end
function UnitExists(u) return unitName(u) ~= nil end
-- W.unseen[u]: a member out of the client's sight
function UnitIsVisible(u) return UnitExists(u) and not (W.unseen and W.unseen[u]) end
function GetUnitName(u) return unitName(u) end
-- like the game: the name and, for another realm, the realm apart
function UnitName(u)
	local n = unitName(u)
	if not n or issecretvalue(n) then return n end
	-- WoW Forever: "Name Surname" comes back as two values, the surname second
	local first, surname = n:match("^(%S+) (.+)$")
	if first then return first, surname end
	local base, realm = n:match("^(.-)%-(.+)$")
	if base and realm ~= W.realm then return base, realm end
	return base or n, nil
end
-- W.questFromNpc: the quest giver ("questnpc") is an NPC; W.units.npc with W.gossipFromNpc:
-- the one talked to ("npc") is an NPC
function UnitIsPlayer(u) return not ((u == "questnpc" and W.questFromNpc) or (u == "npc" and W.gossipFromNpc)) end
-- W.enemies[token]: an enemy of the player; W.guilds[token]: its guild; W.zone: the zone's name
function UnitIsEnemy(_, u) return (W.enemies or {})[u] == true end
function GetGuildInfo(u) return W.guilds and W.guilds[u] end
-- W.guildRoster: the player's guild's member names, nil when in no guild
function IsInGuild() return W.guildRoster ~= nil end
function GetNumGuildMembers() return W.guildRoster and #W.guildRoster or 0 end
function GetGuildRosterInfo(i) return W.guildRoster and W.guildRoster[i] end
function GetZoneText() return W.zone or "Duskwood" end
-- the soft-interact target: W.softInteract names its token; W.softSecret makes the answer secret.
-- W.restrictedMap: on a map that restricts addons, a comparison with a compound token
-- ("targettarget") is secret.
function UnitIsUnit(a, b)
	if W.restrictedMap and (a:find(".target$") or b:find(".target$")) then return W.secret() end
	if b == "softinteract" then
		if W.softSecret then return W.softSecret end
		return W.softInteract ~= nil and a == W.softInteract
	end
	return unitName(a) == unitName(b)
end
-- game objects with a nameplate: W.objects[token] = { name, cursor (the interact icon's texture
-- path), fileID (its file ID), inRange (true, false, nil: the game does not say) }
function UnitIsGameObject(u) return W.objects ~= nil and W.objects[u] ~= nil end
function UnitIsInInteractRange(u) local o = W.objects and W.objects[u] return o and o.inRange end
function SetUnitCursorTexture(t, u)
	local o = W.objects and W.objects[u]
	if not (o and (o.cursor or o.fileID)) then return false end
	t:SetTexture(o.cursor)
	t.fileID = o.fileID
	return true
end
-- W.fileIDs[path]: the file ID of a game file
function GetFileIDFromPath(path) return W.fileIDs and W.fileIDs[path] end
-- W.vignettes: { guid = { info table, pos = { x, y } } , ... } in order (W.vignetteOrder);
-- W.vignettesSecret makes the list itself secret
C_VignetteInfo = {
	GetVignettes = function()
		if W.vignettesSecret then return W.vignettesSecret end
		return W.vignetteOrder or {}
	end,
	GetVignetteInfo = function(guid) return W.vignettes and W.vignettes[guid] and W.vignettes[guid].info end,
	GetVignettePosition = function(guid)
		local v = W.vignettes and W.vignettes[guid]
		if v and v.pos then return v.pos end
	end,
}
-- W.plates[token]: the nameplate frame the game shows for that unit
C_NamePlate = { GetNamePlateForUnit = function(u) return W.plates and W.plates[u] end }
-- W.gamepad: the gamepad interface style is in use
C_InputInterfaceStyle = { GetCurrentStyle = function() return W.gamepad and 1 or 0 end }
function UnitInParty() return true end
function UnitInRaid() return nil end
local CLASS_IDS = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, DEATHKNIGHT = 6, SHAMAN = 7, MAGE = 8,
	WARLOCK = 9, MONK = 10, DRUID = 11 }
function UnitClass(u)
	if u == "player" and W.class then return W.class, W.class, CLASS_IDS[W.class] end
	if W.classes and W.classes[u] then return W.classes[u], W.classes[u], CLASS_IDS[W.classes[u]] end
	return "Mage", "MAGE", 8
end
-- levels under the player's minus this are grey (trivial) quests
-- W.faction ("Alliance"), W.race ({ name, file, id })
-- W.locale: the client's language ("enUS")
function GetLocale() return W.locale or "enUS" end
function UnitFactionGroup() return W.faction or "Alliance", W.faction or "Alliance" end
function UnitRace() local r = W.race or { "Human", "Human", 1 } return r[1], r[2], r[3] end
-- spells this character knows: W.known[id]
-- C_SpellBook: W.known[id] known; W.inBook[id] only in the spellbook; W.petBook[id] the pet's
C_SpellBook = {
	IsSpellKnown = function(id, bank)
		if bank == 1 then return (W.petBook or {})[id] == true end
		return (W.known or {})[id] == true
	end,
	IsSpellKnownOrInSpellBook = function(id, bank, overrides)
		assert(bank == 0 and overrides == false, "the player's book without overrides")
		return (W.known or {})[id] == true or (W.inBook or {})[id] == true
	end,
}
function UnitIsConnected() return true end
function UnitIsDeadOrGhost(u) return u == "player" and (W.dead or W.ghost) or false end
function UnitIsGhost(u) return u == "player" and W.ghost or false end
-- W.rez[unit]: true while someone resurrects the unit; "error": the call raises
function UnitHasIncomingResurrection(u)
	local v = (W.rez or {})[u]
	if v == "error" then error("no") end
	return v or false
end
function RepopMe() W.released = (W.released or 0) + 1 end
function AcceptResurrect() W.resurrected = (W.resurrected or 0) + 1 end
function RetrieveCorpse() W.retrieved = (W.retrieved or 0) + 1 end
function GetCorpseRecoveryDelay() return W.corpseDelay or 0 end
function StaticPopup_Visible(which) return W.deathPopup == which end
-- the shown dialogs among the StaticPopupN frames a test makes
function StaticPopup_ForEachShownDialog(fn)
	for i = 1, 10 do
		local d = _G["StaticPopup" .. i]
		if d and d:IsShown() then fn(d) end
	end
end
Settings = {
	RegisterCanvasLayoutCategory = function(frame, name) return { frame = frame, name = name } end,
	RegisterAddOnCategory = function(category) W.settingsCategory = category end,
}
function UnitHealth(u) return W.health and W.health[u] or 50 end
function UnitHealthMax() return 100 end
function UnitPower(u, kind)
	if u == "player" and kind and W.powerOf and W.powerOf[kind] ~= nil then return W.powerOf[kind] end
	return W.mana and W.mana[u] or 10
end
function UnitPowerMax(u, kind)
	if u == "player" and kind and W.maxOf and W.maxOf[kind] ~= nil then return W.maxOf[kind] end
	return 20
end
function UnitPowerType(u)
	if u == "player" and W.powerType ~= nil then return W.powerType end
	if W.rage and W.rage[u] then return 1, "RAGE" end
	return 0, "MANA"
end
function GetComboPoints() return W.combo or 0 end
AnchorUtil = { FlowDirection = { Left = 1, Right = 2, Up = 3, Down = 4 } }
AuraContainerItemEnchantmentSlot = { MainHand = 0, OffHand = 1, Ranged = 2 }
-- The game's number formatting takes hidden values too. A hidden value that is no number
-- here (a test's stand-in) gives a new hidden text, with the value it came from in
-- W.abbreviated[text]. The text of a plain number is this file's guess, not the client's.
function AbbreviateNumbers(v)
	if type(v) ~= "number" then
		if not (W.secrets and W.secrets[v]) then error("bad argument #1 to 'AbbreviateNumbers' (number expected)", 2) end
		local s = W.secret()
		W.abbreviated = W.abbreviated or {}
		W.abbreviated[s] = v
		return s
	end
	if v >= 1000 then return string.format("%.1fk", v / 1000) end
	return tostring(v)
end
-- W.incoming[u]: incoming heals; W.casts[u] / W.channels[u]: { name, startMS, endMS }
-- W.threat[u]: UnitThreatSituation; missing health follows UnitHealth
function UnitThreatSituation(u) return W.threat and W.threat[u] end
function UnitHealthMissing(u) return UnitHealthMax(u) - UnitHealth(u) end
-- colour curves (C_CurveUtil): the points as given
function CreateColor(r, g, b, a)
	return { r = r, g = g, b = b, a = a, GetRGB = function(self) return self.r, self.g, self.b end }
end
C_CurveUtil = {
	CreateColorCurve = function()
		local c = { points = {} }
		function c:SetType(t) self.type = t end
		function c:ClearPoints() self.points = {} end
		function c:AddPoint(x, color) self.points[x] = color end
		return c
	end,
}
-- the client's string helpers that take secret numbers
C_StringUtil = {
	TruncateWhenZero = function(n) n = math.floor(n) return n == 0 and "" or tostring(n) end,
	-- a hidden stand-in gives a new hidden text, with its value in W.floored[text]
	FloorToNearestString = function(v)
		if type(v) == "number" then return tostring(math.floor(v)) end
		if not (W.secrets and W.secrets[v]) then error("bad argument #1 to 'FloorToNearestString' (number expected)", 2) end
		local s = W.secret()
		W.floored = W.floored or {}
		W.floored[s] = v
		return s
	end,
	WrapString = function(infix, prefix, suffix)
		if infix == "" then return "" end
		return (prefix or "") .. infix .. (suffix or "")
	end,
}
function UnitGetIncomingHeals(u) return W.incoming and W.incoming[u] end
INTERRUPTED, FAILED = "Interrupted", "Failed"
function SetPortraitTexture(t, u) t.portraitOf = u end
-- the game's cast duration objects: W.durations[u] (an opaque table); W.timerRefused makes
-- SetTimerDuration refuse, as the game could for addon code
function UnitCastingDuration(u) return W.durations and W.durations[u] end
function UnitChannelDuration(u) return W.channelDurations and W.channelDurations[u] end
-- W.casts[u] / W.channels[u] = { name, startMS, endMS, icon =, id = (cast id), locked = (not interruptible) }
function UnitCastingInfo(u)
	local t = W.casts and W.casts[u]
	if t then return t[1], t[1], t.icon, t[2], t[3], false, t.id, t.locked end
end
function UnitChannelInfo(u)
	local t = W.channels and W.channels[u]
	if t then return t[1], t[1], t.icon, t[2], t[3], false, t.locked end
end
-- W.auras[u] = { HELPFUL = { {name=, icon=, duration=, expirationTime=, sourceUnit=, dispelName=}, ... }, HARMFUL = {...} }
-- W.auraError makes the call fail; W.auraEndless returns an aura for every index.
C_UnitAuras = {
	GetAuraDataByIndex = function(u, i, filter)
		if W.auraError then error("restricted") end
		if W.auraEndless then return { name = "x" .. i, icon = 1, duration = 0, expirationTime = 0 } end
		local t = W.auras and W.auras[u] and W.auras[u][filter]
		return t and t[i]
	end,
}
local SPELLS = { [19505] = "Devour Magic", [19731] = "Devour Magic", [19734] = "Devour Magic", [19736] = "Devour Magic",
	[527] = "Dispel Magic", [988] = "Dispel Magic", [528] = "Cure Disease", [552] = "Abolish Disease",
	[1152] = "Purify", [4987] = "Cleanse", [2782] = "Remove Curse", [8946] = "Cure Poison", [2893] = "Abolish Poison",
	[526] = "Cure Poison", [2870] = "Cure Disease", [475] = "Remove Lesser Curse", [139] = "Renew", [774] = "Rejuvenation", [8936] = "Regrowth", [2366] = "Herb Gathering",
	[2575] = "Mining", [133] = "Fireball", [2054] = "Heal", [6064] = "Heal", [2050] = "Lesser Heal",
	[2061] = "Flash Heal", [596] = "Prayer of Healing", [433] = "Food", [430] = "Drink" }
function UnitGUID(u)
	local n = unitName(u)
	if issecretvalue(n) then return n end
	return n and ("Player-" .. n) or nil
end
-- spell descriptions as the client gives them: W.spellDesc[id]
C_Spell = { GetSpellName = function(id) return SPELLS[id] end,
	GetSpellSubtext = function(id) return W.spellSub and W.spellSub[id] end,
	GetSpellDescription = function(id) return W.spellDesc and W.spellDesc[id] or "" end,
	IsSpellHelpful = function(id) return (W.helpful or {})[id] == true end }
function UnitInRange() return true, true end
function UnitLevel(u) return W.levels and W.levels[u] or 10 end
function UnitClassification(u) return W.classification and W.classification[u] or "normal" end
function UnitReaction() return 4 end
function GetRaidTargetIndex(u) return W.raidIcons and W.raidIcons[u] end
function SetRaidTargetIconTexture(t, i) t.raidIcon = i end
function IsResting() return false end
function UnitAffectingCombat(u) return u == "player" and W.combat or false end
-- a unit watch shows the frame while its unit exists (checked when it is set here)
function RegisterUnitWatch(f) f.unitWatch = true f.shown = UnitExists(f.attrs and f.attrs.unit) end
function UnregisterUnitWatch(f) f.unitWatch = nil end
function UnitXP() return 5 end
function UnitXPMax() return 10 end
function GetMoney() return W.money or 12345 end
function GetFramerate() return W.fps or 60 end
function GetNetStats() return 0, 0, 30, W.worldMs or 45 end
-- W.durability[slot] = { current, max }
function GetInventoryItemDurability(slot)
	local d = (W.durability or {})[slot]
	if d then return d[1], d[2] end
end
-- the game's clock in seconds (time()), moving with advance()
function time() return 1700000000 + math.floor(W.now) end
-- the client's version, build, date and interface number
function GetBuildInfo() return W.build or "1.60.1", "71542", "Dec 1 2026", 11508 end
function GetNormalizedRealmName() return W.realm or "Forever" end
-- items the client knows: W.itemInfo[id] = { name, quality, icon }; others are loading
C_Item = {
	-- W.itemInfo[id] = { name, quality, texture, minLevel (default 1) }
	GetItemInfo = function(id)
		local i = (W.itemInfo or {})[id]
		if not i then return nil end
		return i[1], "|Hitem:" .. id .. "|h[" .. i[1] .. "]|h", i[2], 1, i[4] or 1, "", "", 1, "", i[3]
	end,
	-- W.itemClass[id] = { classID, subclassID }; nothing for another item
	GetItemInfoInstant = function(id)
		local c = (W.itemClass or {})[id]
		if c then return id, "", "", "", 0, c[1], c[2] end
	end,
	RequestLoadItemDataByID = function(id) W.itemRequests = W.itemRequests or {} W.itemRequests[#W.itemRequests + 1] = id end,
	-- the spell an item casts: W.itemSpell[id] = its name; others are loading or cast none
	GetItemSpell = function(id) local s = (W.itemSpell or {})[id] if s then return s, 1 end end,
}
-- the food types the pet eats: W.petFood = { names }
-- W.happy: the pet's happiness, 1 (unhappy) to 3 (happy)
C_PetInfo = {
	GetPetFoodTypes = function() return W.petFood or {} end,
	GetPetHappiness = function() return W.happy end,
}
-- whether there is a pet bar, and whether the pet is a hunter's
function HasPetUI() return W.units.pet ~= nil, W.units.pet ~= nil and W.class == "HUNTER" end
-- W.skills[skillLineID] = { name, rank, modifier }: the toon's skill lines (none: nil)
C_SkillInfo = { GetSkillLineInfoByID = function(id) return W.skills and W.skills[id] end }
QuestDifficultyColors = {
	impossible = { r = 1.00, g = 0.10, b = 0.10 }, verydifficult = { r = 1.00, g = 0.50, b = 0.25 },
	difficult = { r = 1.00, g = 0.82, b = 0.00 }, standard = { r = 0.25, g = 0.75, b = 0.25 },
	trivial = { r = 0.50, g = 0.50, b = 0.50 },
}
CLASS_ICON_TCOORDS = { MAGE = { 0.25, 0.5, 0, 0.25 }, PALADIN = { 0, 0.25, 0.5, 0.75 } }
local function groupSize()
	local n = 0
	for u in pairs(W.units) do if u:match("^party%d$") or u:match("^raid%d+$") then n = n + 1 end end
	return n
end
function IsInGroup(category)
	if category == LE_PARTY_CATEGORY_INSTANCE then return W.instance end
	return groupSize() > 0
end
function IsInRaid() return W.raid end
function GetNumGroupMembers() local n = groupSize() return n > 0 and (W.raid and n or n + 1) or 0 end
function UnitIsGroupLeader(u)
	if W.partyLeader then return unitName(u or "player") == W.partyLeader end
	if u == nil or u == "player" then return not W.notGroupLeader end
	return false
end
-- W.groupRoles = { Elya = "HEALER" }: Blizzard group roles by name
function UnitGroupRolesAssigned(u) return (W.groupRoles or {})[unitName(u) or ""] or "NONE" end
function InCombatLockdown() return W.combat end
LE_PARTY_CATEGORY_INSTANCE = 2

-- chat output
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) W.printed[#W.printed + 1] = m end }
UIErrorsFrame = { AddMessage = function() end, RegisterEvent = function() end, UnregisterEvent = function() end }
ChatTypeInfo = { RAID_WARNING = {}, WHISPER = { r = 1, g = 1, b = 1 } }
-- W.draftBox: the edit box a draft would open in; else the default chat frame's
ChatFrameUtil = { OpenChat = function(text) W.chatOpened = text end,
	ChooseBoxForSend = function() return W.draftBox or DEFAULT_CHAT_FRAME.editBox end }
function printedMatching(pattern)
	local n = 0
	for _, m in ipairs(W.printed) do if m:find(pattern) then n = n + 1 end end
	return n
end

-- the game's calendar: W.calendar = { now = a CalendarTime, events = the CalendarDayEvents
-- listed on now's day, shown = { month, year } the calendar shows (nil: now's) }
C_DateAndTime = { GetCurrentCalendarTime = function() return W.calendar and W.calendar.now end }
local function dayEvents(offset, day)
	local c = W.calendar
	if not (c and not c.shown and offset == 0 and day == c.now.monthDay) then return {} end
	return c.events or {}
end
C_Calendar = {
	OpenCalendar = function() W.calendarOpened = true end,
	GetMonthInfo = function(offset)
		local c = W.calendar
		if not c then return nil end
		local shown = c.shown or c.now
		return { month = shown.month + offset, year = shown.year, numDays = 31, firstWeekday = 1 }
	end,
	GetNumDayEvents = function(offset, day) return #dayEvents(offset, day) end,
	GetDayEvent = function(offset, day, i) return dayEvents(offset, day)[i] end,
}

-- timers
C_Timer = {
	After = function(d, fn) W.timers[#W.timers + 1] = { at = W.now + d, fn = fn } end,
	-- a ticker is recorded, not run: W.tickers; Cancel marks it
	NewTicker = function(d, fn)
		local t = { every = d, fn = fn, Cancel = function(self) self.cancelled = true end }
		W.tickers = W.tickers or {}
		W.tickers[#W.tickers + 1] = t
		return t
	end,
	-- a timer run by advance() unless cancelled
	NewTimer = function(d, fn)
		local h = { cancelled = false }
		function h.Cancel(self) self.cancelled = true end
		W.timers[#W.timers + 1] = { at = W.now + d, fn = function() if not h.cancelled then fn() end end }
		return h
	end,
}
function advance(sec)
	local target = W.now + sec
	while true do
		local best
		for i, t in ipairs(W.timers) do
			if t.at <= target and (not best or t.at < W.timers[best].at) then best = i end
		end
		if not best then break end
		local t = table.remove(W.timers, best)
		if t.at > W.now then W.now = t.at end
		t.fn()
	end
	W.now = target
end

-- addon messages
Enum = {
	SendAddonMessageResult = { Success = 0, AddonMessageThrottle = 3, ChannelThrottle = 8 },
	LootMethod = { Freeforall = 0, Group = 3 },
	InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 },
	TooltipDataType = { Item = 0, Unit = 2, Object = 4 },
	TooltipDataLineType = { QuestObjective = 8, QuestTitle = 17 },
	TrainerType = { General = 0, Tradeskills = 2, Pet = 3 },
	PlayerInteractionType = { Merchant = 5, Trainer = 7, GuildBanker = 10 },
	LuaCurveType = { Linear = 0, Step = 1 },
	CustomAuraButtonDispelTypeTextureStyle = { Border = 0, BorderWithIcon = 1, Icon = 2, PreserveAsset = 3, CustomAsset = 4 },
	SpellBookSpellBank = { Player = 0, Pet = 1 },
	StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
	StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
	UIMapType = { Cosmic = 0, World = 1, Continent = 2, Zone = 3 },
	FlightPathFaction = { Neutral = 0, Horde = 1, Alliance = 2 },
}
C_ChatInfo = {
	RegisterAddonMessagePrefix = function() end,
	SendAddonMessage = function(prefix, msg, channel, target)
		assert(#msg <= 255, "addon message over 255 bytes: " .. #msg)
		local r = table.remove(W.sendResults, 1) or 0
		if r == 0 then W.sent[#W.sent + 1] = { msg = msg, channel = channel, target = target, prefix = prefix } end
		return r
	end,
	SendChatMessage = function(text, _, _, who) W.whispers[#W.whispers + 1] = { text = text, who = who } end,
}
function sentMatching(pattern, channel)
	local out = {}
	for _, s in ipairs(W.sent) do
		if s.msg:find(pattern) and (not channel or s.channel == channel) then out[#out + 1] = s end
	end
	return out
end

-- each frame's children (SetParent), kept off the frames themselves
frameKids = setmetatable({}, { __mode = "k" })
-- frames: every method exists; a few keep state the tests read back
local frameMethods = {
	GetFrameLevel = function(self) return self.frameLevel or 1 end,
	SetFrameLevel = function(self, level) self.frameLevel = level end,
	SetTimerDuration = function(self, d, interpolation, direction)
		if W.timerRefused or d == nil then error("timer refused") end
		self.timer = { duration = d, interpolation = interpolation, direction = direction }
	end,
	GetStatusBarTexture = function(self)
		self.barTexture = self.barTexture or CreateFrame("Frame")
		return self.barTexture
	end,
	SetVertexColorFromBoolean = function(self, v, ifTrue, ifFalse) self.colorFromBoolean = { v, ifTrue, ifFalse } end,
	GetFrameStrata = function() return "DIALOG" end,
	SetFrameStrata = function(self, s) self.strata = s end,
	SetPoint = function(self, ...)   -- point: the last call; points: the last call per anchor point
		self.point = { ... }
		self.points = self.points or {}
		self.points[(...)] = self.point
		protectAnchor(self, (select(2, ...)))
	end,
	ClearAllPoints = function(self) self.point = nil self.points = nil self.anchors = nil self.allPoints = nil end,
	SetAllPoints = function(self, to)   -- allPoints: the frame filled, true for the parent
		self.allPoints = to or true
		protectAnchor(self, to)
	end,
	GetFont = function(self) return self.font or "font", self.fontSize or 10, self.fontFlags end,
	-- a font file the client cannot load: W.badFonts[path] = true
	SetFont = function(self, path, size, flags)
		if W.badFonts and W.badFonts[path] then return false end
		self.font, self.fontSize, self.fontFlags = path, size, flags
		if self.isGameFont then W.gameFontChanged = (W.gameFontChanged or 0) + 1 end
		return true
	end,
	CopyFontObject = function(self, other) self.font, self.fontSize, self.fontFlags = other:GetFont() end,
	-- the game keeps a string's own font (SetFont) over a SetFontObject to the object
	-- it already has
	SetFontObject = function(self, name)
		if self.fontObject == name then return end
		self.fontObject, self.font, self.fontSize, self.fontFlags = name, nil, nil, nil
	end,
	GetEffectiveScale = function(self) return self.scale or 1 end,
	SetScale = function(self, v) self.scale = v end,
	GetScale = function(self) return self.scale or 1 end,
	-- W.textWidth(text): a width model for layout tests; else 10
	GetStringWidth = function(self) return W.textWidth and W.textWidth(self.text or "") or 10 end,
	-- W.textHeight(text): the height a text takes once wrapped (default one 12 px line)
	GetStringHeight = function(self) return W.textHeight and W.textHeight(self.text or "") or 12 end,
	IsShown = function(self) return self.shown ~= false end,
	LockHighlight = function(self) self.highlightLocked = true end,
	UnlockHighlight = function(self) self.highlightLocked = false end,
	-- shown, and every parent shown
	IsVisible = function(self)
		local f = self
		while f do
			if f.shown == false then return false end
			f = f.parentFrame
		end
		return true
	end,
	Show = function(self) self.shown = true if self.isHeader then headerUpdate(self) end end,
	Hide = function(self) self.shown = false end,
	SetShown = function(self, v) self.shown = v and true or false end,
	SetText = function(self, t) self.text = t end,
	SetFormattedText = function(self, fmt, ...) self.text = string.format(fmt, ...) end,
	SetWordWrap = function(self, on) self.wordWrap = on end,
	SetJustifyH = function(self, j) self.justifyH = j end,
	SetShadowOffset = function(self, x, y) self.shadowOffset = { x, y } end,
	SetShadowColor = function(self, r, g, b, a) self.shadowColor = { r, g, b, a } end,
	SetColorTexture = function(self, r, g, b, a) self.color, self.atlas = { r, g, b, a }, nil end,   -- a colour replaces the art
	SetSnapToPixelGrid = function(self, on) self.snap = on end,
	SetTexelSnappingBias = function(self, bias) self.snapBias = bias end,
	-- scroll frames: a test sets scrollRange to say how far the content reaches
	SetVerticalScroll = function(self, v) self.vscroll = v end,
	GetVerticalScroll = function(self) return self.vscroll or 0 end,
	GetVerticalScrollRange = function(self) return self.scrollRange or 0 end,
	-- as the client: an alpha that is not a number is rejected
	SetTextColor = function(self, r, g, b, a)
		if a ~= nil and type(a) ~= "number" then error("bad argument #4 to 'SetTextColor' (Usage: self:SetTextColor(color [, a]))") end
		self.textColor = { r, g, b }
	end,
	GetTextColor = function(self)
		local c = self.textColor or { 1, 1, 1 }
		return c[1], c[2], c[3]
	end,
	GetText = function(self) return self.text end,
	SetAlpha = function(self, a) self.alpha = a end,
	GetAlpha = function(self) return self.alpha or 1 end,
	SetAttribute = function(self, k, v)
		self.attrs = self.attrs or {}
		local same = self.attrs[k] == v
		self.attrs[k] = v
		-- an unchanged value does not count on firing the handler (same unit token,
		-- new person behind it): tests must not depend on it
		if not same and self.scripts and self.scripts.OnAttributeChanged then self.scripts.OnAttributeChanged(self, k, v) end
		if not same then for _, fn in ipairs((self.hooks or {}).OnAttributeChanged or {}) do fn(self, k, v) end end
		-- a state handler: state-<id> runs its _onstate-<id> snippet (SecureHandlerStateTemplate)
		local stateId = not same and k:match("^state%-(.+)$")
		if stateId and type(self.attrs["_onstate-" .. stateId]) == "string" then
			runSnippet(self, "local self, stateid, newstate = ...\n" .. self.attrs["_onstate-" .. stateId], stateId, v)
		end
		if not same and k:sub(1, 1) ~= "_" and type(self.attrs._onattributechanged) == "string" then
			runSnippet(self, "local self, name, value = ...\n" .. self.attrs._onattributechanged, k, v)
		end
		if self.isHeader then headerUpdate(self) end
	end,
	GetAttribute = function(self, k) return self.attrs and self.attrs[k] end,
	GetFrameRef = function(self, k) return self.attrs and self.attrs["frameref-" .. k] end,
	-- a new script drops the hooks on the old one
	SetScript = function(self, k, fn)
		self.scripts = self.scripts or {}
		self.scripts[k] = fn
		if self.hooks then self.hooks[k] = nil end
	end,
	RegisterForClicks = function(self, ...) self.clicks = table.concat({ ... }, ",") end,
	-- aura containers (CustomAuraContainerTemplate): the game refuses unit and filter
	-- changes from addon code in combat here, so a test notices any attempt
	AddAuraSlot = function(self, key, filter, opts)
		self.slots = self.slots or {}
		local ab = setmetatable({}, getmetatable(self))
		self.slots[key] = { filter = filter, filters = opts.candidateFilters, button = ab }
		if opts.initializeFrame then opts.initializeFrame(ab) end
		return ab   -- the slot's frame, as the game returns it
	end,
	-- aura groups: the game makes a first batch of buttons up front
	AddAuraGroup = function(self, key, filter, opts)
		if W.failAuraFilter == filter then error("aura group refused") end
		self.groups = self.groups or {}
		local g = { filter = filter, opts = opts, layout = opts.layout, buttons = {} }
		for i = 1, 2 do
			local ab = setmetatable({}, getmetatable(self))
			g.buttons[i] = ab
			if opts.initializeFrame then opts.initializeFrame(ab) end
		end
		self.groups[key] = g
	end,
	-- the player's weapon enchants as fixed slots (0 main hand, 1 off hand, 2 ranged), made
	-- enabled. W.failEnchantSlot: a slot the game refuses; W.failEnchantToggle: it refuses
	-- to switch one. Switching one in combat is an error here so a test notices the attempt.
	AddItemEnchantment = function(self, slot, opts)
		if W.failEnchantSlot == slot then error("item enchantment refused") end
		self.enchants = self.enchants or {}
		local ab = setmetatable({}, getmetatable(self))
		self.enchants[slot] = { button = ab, enabled = true, opts = opts }
		if opts.initializeFrame then opts.initializeFrame(ab) end
		return ab
	end,
	SetItemEnchantmentEnabled = function(self, slot, on)
		if W.combat then error("item enchantment switched in combat") end
		if W.failEnchantToggle then error("refused") end
		self.enchants[slot].enabled = on
	end,
	SetItemEnchantmentLayout = function(self, layout) self.enchantLayout = layout end,
	SetAuraGroupFilterString = function(self, key, f)
		if W.combat then error("aura group filter changed in combat") end
		self.groups[key].filter = f
	end,
	UpdateAllAuras = function(self) self.refreshed = (self.refreshed or 0) + 1 end,
	SetFlowLayoutMaximumLineSize = function(self, n)
		if W.noLineWrap then error("refused") end
		self.lineSize = n
	end,
	SetIcon = function(self, t)
		if W.failSetIcon then error("refused") end
		self.iconTexture = t
	end,
	SetApplicationCount = function(self, fs) self.countText = fs end,
	SetCancelAuraButtons = function(self, b) self.cancelButtons = b end,
	SetDurationText = function(self, fs) self.durationText = fs end,
	SetFlowLayoutAnchorPoint = function(self, p) self.flowAnchor = p end,
	SetStatusBarColor = function(self, r, g, b) self.barColor = { r, g, b } end,
	SetFlowLayoutGrowthDirection = function(self, h, v) self.flowGrow = { h, v } end,
	SetPortraitZoom = function(self, z) self.zoom = z end,
	SetDisplayInfo = function(self, id)
		if self.objectType ~= "PlayerModel" then error("not a model") end
		self.unit, self.displayInfo = nil, id
	end,
	AdjustCameraYaw = function(self, dir) self.yaw = dir end,
	StopCameraYaw = function(self) self.yaw = nil end,
	-- aura buttons: what the addon asks the game to draw
	ClearDispelTypeTextures = function(self) self.dispelTextures = {} end,
	AddDispelTypeTexture = function(self, t, opts)
		if W.failDispelTexture then error("refused") end
		self.dispelTextures = self.dispelTextures or {}
		self.dispelTextures[#self.dispelTextures + 1] = { texture = t, options = opts }
	end,
	SetDurationCooldown = function(self, cd) self.durationCooldown = cd end,
	SetHideCountdownNumbers = function(self, v) self.hideNumbers = v end,
	SetUnit = function(self, u)
		assert(type(u) == "string", "unit token expected")
		-- a model: refuses a unit whose identity the game hides (W.hiddenIdentity[u] =
		-- "error" throws, true answers false) and answers whether it took the unit
		if self.objectType == "PlayerModel" then
			local hidden = W.hiddenIdentity and W.hiddenIdentity[u]
			if hidden == "error" then error("unit identity restricted") end
			if hidden then return false end
			self.unit = u
			return true
		end
		if W.combat then error("aura container unit changed in combat") end
		self.unit = u
		self.boundTo = UnitName(u)
	end,
	SetAuraSlotCandidateFilters = function(self, key, f)
		if W.combat then error("aura container filters changed in combat") end
		self.slots[key].filters = f
	end,
	-- protected, and explicitly so (a secure template) rather than through its tree or an anchor
	IsProtected = function(self) return (self.protected or self.protectedTree) and true or false, self.protected == true end,
	SetChecked = function(self, v) self.checked = v and true or false end,
	SetID = function(self, id) self.id = id end,
	GetID = function(self) return self.id or 0 end,
	SetCooldownFromDurationObject = function(self, d) self.duration = d end,
	SetVertexColor = function(self, r, g, b) self.vertex = { r, g, b } end,
	SetAtlas = function(self, a) self.atlas, self.texture = a, nil end,
	SetDesaturated = function(self, v) self.desaturated = v and true or false end,
	IsMouseOver = function(self) return self.mouseOver == true end,
	SetValue = function(self, v) self.value = v end,
	SetSize = function(self, w, h) self.width, self.height = w, h end,
	SetHitRectInsets = function(self, left, right, top, bottom) self.hitInsets = { left, right, top, bottom } end,
	SetBlendMode = function(self, mode) self.blendMode = mode end,
	-- an animation group: its animations as made, whether it plays, how it loops
	CreateAnimationGroup = function()
		local g = { animations = {}, playing = false }
		function g:CreateAnimation(kind)
			local a = { kind = kind }
			a.SetFromAlpha = function(anim, v) anim.from = v end
			a.SetToAlpha = function(anim, v) anim.to = v end
			a.SetDuration = function(anim, v) anim.duration = v end
			self.animations[#self.animations + 1] = a
			return a
		end
		function g:SetLooping(how) self.looping = how end
		function g:Play() self.playing = true end
		function g:Stop() self.playing = false end
		function g:IsPlaying() return self.playing end
		return g
	end,
	SetWidth = function(self, w) self.width = w end,
	SetClipsChildren = function(self, on) self.clipsChildren = on end,
	SetHeight = function(self, h) self.height = h end,
	GetWidth = function(self) return self.width end,
	-- positions only for points on UIParent's bottom-left corner (unlock mode)
	GetLeft = function(self)
		local p = self.point
		if p and type(p[2]) == "table" and p[2] ~= UIParent then   -- anchored to another frame
			local x = anchorX(p[2], p[3])
			if not x then return nil end
			x = x + (p[4] or 0)
			if p[1]:find("RIGHT") then return x - (self.width or 0) end
			return x
		end
		if p and p[1] == "BOTTOMRIGHT" and p[2] == UIParent and p[3] == "BOTTOMRIGHT" and UIParent.width then
			return UIParent.width + p[4] - (self.width or 0)
		end
		if not (p and p[2] == UIParent and p[3] == "BOTTOMLEFT") then return nil end
		if p[1] == "CENTER" then return p[4] - (self.width or 0) / 2 end
		return p[4]
	end,
	GetTop = function(self)
		local p = self.point
		if p and type(p[2]) == "table" and p[2] ~= UIParent then
			local y = anchorY(p[2], p[3])
			if not y then return nil end
			y = y + (p[5] or 0)
			if p[1]:find("BOTTOM") then return y + (self.height or 0) end
			return y
		end
		if p and p[1] == "BOTTOMRIGHT" and p[2] == UIParent and p[3] == "BOTTOMRIGHT" and UIParent.width then
			return p[5] + (self.height or 0)
		end
		if not (p and p[2] == UIParent and p[3] == "BOTTOMLEFT") then return nil end
		if p[1] == "TOPLEFT" then return p[5] end
		if p[1] == "CENTER" then return p[5] + (self.height or 0) / 2 end
		return p[5] + (self.height or 0)
	end,
	GetBottom = function(self)
		local t = self.GetTop(self)
		return t and t - (self.height or 0)
	end,
	GetHeight = function(self) return self.height end,
	EnableMouse = function(self, v) self.mouse = v and true or false end,
	GetValue = function(self) return self.value end,
	SetMinMaxValues = function(self, a, b) self.min, self.max = a, b end,
	GetMinMaxValues = function(self) return self.min, self.max end,
	GetChecked = function(self) return self.checked end,
	SetEnabled = function(self, on) self.disabled = not on end,
	IsEnabled = function(self) return not self.disabled end,
	GetName = function(self) return self.frameName end,
	GetParent = function(self) return self.parentFrame end,
	GetChildren = function(self)
		local out = {}
		for kid in pairs(frameKids[self] or {}) do out[#out + 1] = kid end
		return unpack(out)
	end,
	SetParent = function(self, p)
		local old = self.parentFrame
		if old and frameKids[old] then frameKids[old][self] = nil end
		self.parentFrame = p
		if type(p) == "table" then
			frameKids[p] = frameKids[p] or setmetatable({}, { __mode = "k" })
			frameKids[p][self] = true
			if self.protected or self.protectedTree then protectUp(self) end
		end
	end,
	UnregisterAllEvents = function(self) self.events = {} self.allEventsOff = true end,
	SetTexCoord = function(self, ...) self.texCoord = { ... } end,
}
local events = {}
local newFrame
frameMethods.CreateTexture = function(self, _, layer, _, sublevel)
	local t = newFrame()
	t.layer, t.sublevel, t.objectType, t.parentFrame = layer, sublevel, "Texture", self
	self.textures = self.textures or {}
	self.textures[#self.textures + 1] = t
	return t
end
frameMethods.CreateFontString = function() return newFrame() end
-- W.noMasks: a client that refuses mask textures
frameMethods.CreateMaskTexture = function(self)
	if W.noMasks then error("no masks") end
	local t = frameMethods.CreateTexture(self)
	t.objectType = "MaskTexture"
	return t
end
frameMethods.AddMaskTexture = function(self, mask)
	self.masks = self.masks or {}
	self.masks[mask] = true
end
frameMethods.RemoveMaskTexture = function(self, mask) if self.masks then self.masks[mask] = nil end end
-- a line: its two ends as given (point, frame, x, y), its thickness and colour
frameMethods.CreateLine = function(self, _, layer)
	local l = newFrame()
	l.layer = layer
	l.SetStartPoint = function(s, point, rel, x, y) s.from = { point, rel, x, y } end
	l.SetEndPoint = function(s, point, rel, x, y) s.to = { point, rel, x, y } end
	l.SetThickness = function(s, n) s.thickness = n end
	self.lines = self.lines or {}
	self.lines[#self.lines + 1] = l
	return l
end
-- events[e]: the frames registered for e, in the order they registered, so every run
-- delivers an event to them in the same order
local function registeredAt(list, fr)
	for i, f in ipairs(list or {}) do if f == fr then return i end end
end
frameMethods.RegisterEvent = function(self, e)
	events[e] = events[e] or {}
	if not registeredAt(events[e], self) then table.insert(events[e], self) end
end
frameMethods.UnregisterEvent = function(self, e)
	local i = registeredAt(events[e], self)
	if i then table.remove(events[e], i) end
end
-- a unit event reaches the frame only for the units it named, as the game's
frameMethods.RegisterUnitEvent = function(self, e, ...)
	frameMethods.RegisterEvent(self, e)
	self.unitEvents = self.unitEvents or {}
	self.unitEvents[e] = { ... }
end
-- an edit box's focus, with the script the game runs when it gains it
frameMethods.SetFocus = function(self)
	self.focused = true
	if self.scripts and self.scripts.OnEditFocusGained then self.scripts.OnEditFocusGained(self) end
end
frameMethods.ClearFocus = function(self) self.focused = false end
frameMethods.HasFocus = function(self) return self.focused == true end
local noop = function() end
-- GAME_METHODS (set by run.py from the pins): the game's widget methods HaploBox calls,
-- name -> documented as protected. One of them without a stub here does nothing; any
-- other missing key is nil, as on a real frame, so calling a method the game does not
-- have fails here as it does in the game.
local frameMeta = { __index = function(_, k)
	return frameMethods[k] or (GAME_METHODS[k] ~= nil and noop) or nil
end }
function newFrame(name)
	local fr = setmetatable({}, frameMeta)
	W.frames[#W.frames + 1] = fr
	if name then _G[name] = fr end
	return fr
end
-- Restricted snippets run as plain Lua with the frame itself as "self".
-- action bars: W.actions[slot] = { texture, count, usable, inRange, current }, W.cooldowns[slot]
-- (a duration object), W.bindings[name] = { keys }; override click bindings in W.overrides
-- (key -> { owner, button name }); W.bar (Shift-scroll page), W.bonusbar, W.form, W.stealth,
-- W.vehicle, W.override, W.possess, W.tempShapeshift drive the macro conditions
local function act(slot) return (W.actions or {})[slot] end
C_ActionBar = C_ActionBar or {}
C_ActionBar.HasAction = function(s) return act(s) ~= nil end
C_ActionBar.GetActionTexture = function(s) return act(s) and act(s).texture end
-- a macro: W.actions[slot].text, its name
C_ActionBar.UsesActionText = function(s) return act(s) ~= nil and act(s).text ~= nil end
C_ActionBar.GetActionText = function(s) return act(s) and act(s).text end
C_ActionBar.GetActionDisplayCount = function(s) return act(s) and act(s).count or "" end
C_ActionBar.IsUsableAction = function(s) local a = act(s) if not a then return false end if a.usable == nil then return true end return a.usable end
C_ActionBar.IsActionInRange = function(s) local a = act(s) return a and a.inRange end
C_ActionBar.IsCurrentAction = function(s) return act(s) and act(s).current or false end
C_ActionBar.IsAutoRepeatAction = function(s) return act(s) and act(s).repeating or false end
C_ActionBar.IsAttackAction = function(s) return act(s) and act(s).attack or false end
-- W.overlayed[spellID]: the game marks the spell (a proc)
C_SpellActivationOverlay = { IsSpellOverlayed = function(id) return (W.overlayed or {})[id] == true end }
C_ActionBar.GetActionCooldownDuration = function(s) return (W.cooldowns or {})[s] or { zero = true } end
C_ActionBar.EnableActionRangeCheck = function(s, on) W.rangeChecked = W.rangeChecked or {} W.rangeChecked[s] = on end
C_ActionBar.GetActionBarPage = function() return W.bar or 1 end
-- an action's kind and spell or item: W.actions[s].spell or .item
function GetActionInfo(s)
	local a = act(s)
	if not a then return nil end
	if a.item then return "item", a.item end
	if a.spell then return "spell", a.spell end
	if a.macroSpell then return "macro", a.macroSpell, "spell" end   -- a macro that casts this spell
	return a.kind
end
-- W.helpful[id]: the spell or item helps
function IsSpellHelpful(id) return (W.helpful or {})[id] == true end
function IsHelpfulItem(id) return (W.helpful or {})[id] == true end
-- W.harmful[id]: the spell or item harms
function IsSpellHarmful(id) return (W.harmful or {})[id] == true end
function IsHarmfulItem(id) return (W.harmful or {})[id] == true end
function GetVehicleBarIndex() return 12 end
function GetOverrideBarIndex() return 14 end
function GetTempShapeshiftBarIndex() return 13 end
function GetBindingKey(name) return unpack((W.bindings or {})[name] or {}) end
-- the command a key is bound to (W.bindings, not the overrides), "" when none
function GetBindingAction(key)
	for command, keys in pairs(W.bindings or {}) do
		for _, k in ipairs(keys) do if k == key then return command end end
	end
	return ""
end
function SetOverrideBindingClick(owner, _, key, button, mouse)
	if W.combat then error("override binding in combat") end
	W.overrides = W.overrides or {}
	W.overrides[key] = { owner = owner, button = button, mouse = mouse }
end
-- a secure handler's own bindings (self:SetBinding in a snippet): W.priority[key] = command
-- for the priority ones, which win over the plain overrides
frameMethods.SetBinding = function(self, priority, key, command)
	if not priority then error("plain snippet bindings not modelled") end
	W.priority = W.priority or {}
	W.priority[key] = { owner = self, command = command }
end
frameMethods.ClearBindings = function(self)
	for k, v in pairs(W.priority or {}) do if v.owner == self then W.priority[k] = nil end end
end
function ClearOverrideBindings(owner)
	if W.combat then error("override bindings cleared in combat") end
	for k, v in pairs(W.overrides or {}) do if v.owner == owner then W.overrides[k] = nil end end
end
function PickupAction(slot) if W.combat then error("PickupAction in combat") end W.picked = slot end
function PlaceAction() if W.combat then error("PlaceAction in combat") end end
-- the client's slot for a secure action button (SecureActionButtonMixin:CalculateAction)
function actionSlotOf(b)
	if (b.id or 0) > 0 then
		local page = b.attrs.actionpage
		if not page and b.attrs["useparent-actionpage"] and b.parentFrame then page = b.parentFrame.attrs.actionpage end
		page = page or C_ActionBar.GetActionBarPage()
		return b.id + (page - 1) * 12
	end
	return b.attrs.action or 1
end
-- macro conditions for state drivers: [a,b]value;...
local function condTrue(c)
	local k, v = c:match("^(%w+):?(.*)$")
	if k == "combat" then return W.combat == true end
	if k == "group" then
		if v == "raid" then return W.raid == true end
		if v == "party" then return IsInGroup() and not W.raid end
		return IsInGroup()
	end
	if k == "bar" then return (W.bar or 1) == tonumber(v) end
	if k == "bonusbar" then return (W.bonusbar or 0) == tonumber(v) end
	if k == "stealth" then return (W.stealth == true) == (v ~= "0") end
	if k == "form" then return (W.form or 0) == tonumber(v) end
	if k == "vehicleui" then return W.vehicle == true end
	if k == "overridebar" then return W.override == true end
	if k == "possessbar" then return W.possess == true end
	if k == "shapeshift" then return W.tempShapeshift == true end
	if k == "petbattle" then return W.petBattle == true end
	if k == "pet" then return W.petActions ~= nil end
	if k == "nopet" then return W.petActions == nil end
	error("condition not modelled: " .. c)
end
function evalDriver(cond)
	for part in (cond .. ";"):gmatch("([^;]*);") do
		part = part:match("^%s*(.-)%s*$")
		local conds, value = part:match("^(.-)%s*([^%]]*)$")
		local ok = true
		for clause in conds:gmatch("%[(.-)%]") do
			ok = true
			local unit
			for c in (clause .. ","):gmatch("([^,]*),") do
				c = c:match("^%s*(.-)%s*$")
				if c:sub(1, 1) == "@" then unit = c:sub(2)
				elseif c == "exists" then
					if unit ~= "vehicle" then error("unit not modelled: " .. tostring(unit)) end
					if not W.vehicle then ok = false break end
				elseif c ~= "" and not condTrue(c) then ok = false break end
			end
			if ok then break end
		end
		if ok then return value end
	end
	return nil
end
-- stances and forms: W.forms = { { texture, active, castable, start, duration } }
function GetNumShapeshiftForms() return #(W.forms or {}) end
function GetShapeshiftFormInfo(i)
	local f = (W.forms or {})[i]
	if not f then return nil end
	return f.texture, f.active == true, f.castable ~= false, f.spell
end
function GetShapeshiftFormCooldown(i)
	local f = (W.forms or {})[i] or {}
	return f.start or 0, f.duration or 0, 1
end
-- pet actions: W.petActions = { [slot] = { name, texture, token, active, autoAllowed, autoOn,
-- usable, start, duration } } (nil: no pet); W.cursor what is on the cursor
function GetPetActionInfo(i)
	local p = (W.petActions or {})[i]
	if not p then return nil end
	return p.name, p.texture, p.token, p.active == true, p.autoAllowed == true, p.autoOn == true, p.spell
end
function GetPetActionCooldown(i)
	local p = (W.petActions or {})[i] or {}
	return p.start or 0, p.duration or 0, 1
end
function GetPetActionSlotUsable(i) local p = (W.petActions or {})[i] return p ~= nil and p.usable ~= false end
function PickupPetAction(i) if W.combat then error("PickupPetAction in combat") end W.pickedPet = i end
function GetCursorInfo() return W.cursor end
-- vehicles and flights: W.canExit, W.onTaxi; W.left counts exits, W.landing early landings
function CanExitVehicle() return W.canExit == true end
function UnitOnTaxi(u) return u == "player" and W.onTaxi == true end
function VehicleExit() W.left = (W.left or 0) + 1 end
function TaxiRequestEarlyLanding() W.landing = (W.landing or 0) + 1 end
function CooldownFrame_Set(cd, start, duration, enable)
	if enable and enable ~= 0 and start > 0 and duration > 0 then cd.cd = { start, duration } else cd.cd = nil end
end
-- PetActionButtonMixin:UpdateButtonState (PetActionBar.lua) as the client runs it
-- W.petActions[i].attack: the pet's attack action
function IsPetAttackAction(i) return W.petActions and W.petActions[i] and W.petActions[i].attack or false end
function petButtonState(self)
	local _, texture, isToken, isActive, autoCastAllowed, autoCastEnabled = GetPetActionInfo(self:GetID())
	self.icon:SetTexture(isToken and _G[texture] or texture)
	-- as the client: an active attack flashes, with the checked art at half strength
	if isActive and IsPetAttackAction(self:GetID()) then
		self:StartFlash()
		self.CheckedTexture:SetAlpha(0.5)
	else
		self:StopFlash()
		if isActive then self.CheckedTexture:SetAlpha(1.0) end
	end
	self:SetChecked(isActive)
	self.AutoCastOverlay:SetShown(autoCastAllowed)
	self.AutoCastOverlay:ShowAutoCastEnabled(autoCastEnabled)
	if texture then
		if GetPetActionSlotUsable(self:GetID()) then self.icon:SetVertexColor(1, 1, 1)
		else self.icon:SetVertexColor(0.4, 0.4, 0.4) end
		self.icon:Show()
	else
		self.icon:Hide()
	end
end
function runSnippet(frame, code, ...)
	local fn = assert(loadstring(code))
	local was = W.secureRun
	W.secureRun = true   -- restricted code may change protected frames in combat
	local r = { fn(frame, ...) }
	W.secureRun = was
	return unpack(r)
end
-- the restricted environment's string functions
strlen, strfind, gsub = strlen or string.len, strfind or string.find, gsub or string.gsub
-- a wrapped OnClick: the pre-body runs with self, button, down before the click
function SecureHandlerWrapScript(frame, script, header, pre)
	frame.wraps, frame.wrapOwners = frame.wraps or {}, frame.wrapOwners or {}
	frame.wraps[script], frame.wrapOwners[script] = pre, header
end
-- a wrapped OnClick's pre-body as the game runs it when a click starts: owner is the
-- frame that wrapped it. Returns false when the body cancels the click.
function runClickWrap(b, button)
	owner = b.wrapOwners.OnClick
	local go = runSnippet(b, "local self, button, down = ... " .. b.wraps.OnClick, button or "LeftButton", false)
	owner = nil
	return go
end
-- W.modified[name]: the modified click (FOCUSCAST, SELFCAST, ...) is held
-- no name: any modified click
function IsModifiedClick(name)
	if name == nil then return next(W.modified or {}) ~= nil end
	return (W.modified or {})[name] == true
end
-- W.modifiedKeys[name]: the key set for a modified click ("NONE" when unset)
function GetModifiedClick(name) return (W.modifiedKeys or {})[name] or "NONE" end
-- SecureCmdOptionParse for the clauses HaploBox uses: @unit, harm, help, nodead,
-- mod:shift and an empty clause. W.hostile[unit] marks enemies, W.dead[unit] the
-- dead, W.shift a held Shift; a unit exists when it is a party token, "player", a
-- member's name, or "<token>target" with W.targets[token] set.
local function unitExists(u)
	if u == "player" or (W.units or {})[u] then return true end
	for _, n in pairs(W.units or {}) do if n == u then return true end end
	local tok = u:match("^(.-)target$")
	return tok ~= nil and (W.targets or {})[tok] ~= nil
end
function SecureCmdOptionParse(msg)
	local conds, action = msg:match("^(.-)%s*([^%]]-)$")
	for clause in conds:gmatch("%[(.-)%]") do
		local unit, ok = nil, true
		for c in (clause .. ","):gmatch("([^,]*),") do
			c = c:match("^%s*(.-)%s*$")
			if c:sub(1, 1) == "@" then unit = c:sub(2)
			elseif c == "harm" then ok = ok and unit ~= nil and unitExists(unit) and (W.hostile or {})[unit] == true
			elseif c == "help" then ok = ok and unit ~= nil and unitExists(unit) and not (W.hostile or {})[unit]
			elseif c == "nodead" then ok = ok and not (W.dead or {})[unit or "target"]
			elseif c == "mod:shift" then ok = ok and W.shift == true
			elseif c ~= "" then error("clause not modelled: " .. c) end
		end
		if ok then return action, unit end
	end
	return nil
end
-- /click <name> <button>: the wrap first, then the button's action. Returns what
-- would be cast: "spell@unit" ("@" alone: the normal target), or nil for nothing.
function clickButton(name, button)
	local b = _G[name]
	if b.wraps and b.wraps.OnClick then
		runSnippet(b, "local self, button, down = ... " .. b.wraps.OnClick, button or "LeftButton", false)
	end
	local a = b.attrs or {}
	if a.type ~= "spell" then return nil end
	return a.spell .. "@" .. (a.unit or "")
end
function SecureHandlerSetFrameRef(f, k, other)
	f.attrs = f.attrs or {}
	f.attrs["frameref-" .. k] = other
end

-- A small SecureGroupHeaderTemplate: party only (the real one also treats a raid as a
-- party when showParty is on, so only the visibility driver hides it there). It rebinds
-- its children on every roster change, in combat too, and never runs addon layout.
local headers = {}
-- the raid header: raid units of the filtered groups, by group then raid index
-- (W.raidGroup[unit], else five to a group in raid order)
local function raidUnits(h)
	if not W.raid then return {} end
	local list = {}
	for i = 1, 40 do
		local u = "raid" .. i
		if W.units[u] then
			local g = (W.raidGroup and W.raidGroup[u]) or math.ceil(i / 5)
			if (h.attrs.groupFilter or ""):find(tostring(g), 1, true) then list[#list + 1] = { u = u, g = g, i = i } end
		end
	end
	table.sort(list, function(a, b) if a.g ~= b.g then return a.g < b.g end return a.i < b.i end)
	local out = {}
	for _, e in ipairs(list) do out[#out + 1] = e.u end
	return out
end
local function headerUnits(h)
	if h.attrs.showRaid then return raidUnits(h) end
	if h.attrs.nameList == nil then return {} end
	local order = {}
	for n in (h.attrs.nameList or ""):gmatch("[^,]+") do order[#order + 1] = n end
	local out = {}
	for _, n in ipairs(order) do
		for _, u in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
			-- the game's key: UnitName plus "-realm" when it has one, compared exactly
			local name, server = UnitName(u)
			if name and server and server ~= "" then name = name .. "-" .. server end
			if name == n and not (u == "player" and h.attrs.showPlayer == false) and (u == "player" or IsInGroup() or h.attrs.showSolo) then
				-- the pet header: the owner's name picks the pet's own unit, shown while it exists
				local pu = u == "player" and "pet" or u:gsub("^party", "partypet")
				if not h.isPet then out[#out + 1] = u
				elseif UnitExists(pu) then out[#out + 1] = pu end
			end
		end
	end
	return out
end
function headerUpdate(h)
	h.kids = h.kids or {}
	h.made = h.made or 0
	-- like the real header: nothing happens while it is not visible (its parent too)
	if h.parent and h.parent.shown == false then return end
	-- drivers: "[group:raid] hide; show" (party headers) or "[group:raid] show; hide"
	local raidOnly = h.driver and h.driver:find("^%[group:raid%] show")
	local hidden = h.shown == false or (h.driver and (raidOnly and not W.raid or not raidOnly and W.raid))
	local units = hidden and {} or headerUnits(h)
	local start = h.attrs.startingIndex or 1
	local cap = (h.attrs.unitsPerColumn or 1) * (h.attrs.maxColumns or 1)
	local need = math.min(cap, #units - start + 1)
	for i = #h.kids + 1, need do
		local c = newFrame((h.name or "Header") .. "UnitButton" .. i)
		h.made = h.made + 1
		if W.combat then W.headerMadeInCombat = (W.headerMadeInCombat or 0) + 1 end
		h.kids[i] = c
		h.attrs["child" .. i] = c
	end
	for i, c in ipairs(h.kids) do
		local u = units[start + i - 1]
		if hidden or i > need then
			c:SetAttribute("unit", nil)
			c.shown = false
		else
			c:SetAttribute("unit", u)
			c.shown = true
			c.headerIndex = i
			-- like the real header: a shown child gets SetPoint for the header's point and
			-- keeps any earlier anchor on another point until ClearAllPoints
			c.anchors = c.anchors or {}
			c.anchors[h.attrs.point or "TOP"] = true
			if c.attrs and type(c.attrs.refreshUnitChange) == "string" then
				runSnippet(c, "local self = ...\n" .. c.attrs.refreshUnitChange)
			end
		end
	end
end
-- visibility drivers on headers; on other frames each driver by its id, as the client's
-- SecureStateDriver resolves it: "visibility" shows or hides the frame, any other sets the
-- state-<id> attribute when the value differs from the attribute now
local stateFrames = {}
local function resolve(f, id, cond)
	local s = evalDriver(cond)
	local was = W.secureRun
	W.secureRun = true   -- the client's own state driver
	if id == "visibility" then
		if s == "show" then f:Show() elseif s == "hide" then f:Hide() end
	elseif s then
		if s == "nil" then s = nil else s = tonumber(s) or s end
		if (f.attrs or {})["state-" .. id] ~= s then f:SetAttribute("state-" .. id, s) end
	end
	W.secureRun = was
end
function evalStates()
	for _, f in ipairs(stateFrames) do
		for id, cond in pairs(f.drivers) do resolve(f, id, cond) end
	end
end
function RegisterStateDriver(f, id, cond)
	if f.isHeader then f.driver = cond headerUpdate(f) return end
	if W.combat then error("RegisterStateDriver in combat") end
	if not f.drivers then
		f.drivers = {}
		stateFrames[#stateFrames + 1] = f
	end
	f.drivers[id] = cond
	resolve(f, id, cond)
end
function UnregisterStateDriver(f, id)
	if f.isHeader then f.driver = nil return end
	if W.combat then error("UnregisterStateDriver in combat") end
	if f.drivers then f.drivers[id] = nil end
end
local tooltipModel   -- a GameTooltip's lines, NineSlice and methods (with the game's tooltips below)
function CreateFrame(kind, name, parent, template)
	if kind == "AuraContainer" and W.noAuraContainer then error("unknown frame type AuraContainer") end
	if template == "SecureGroupHeaderTemplate" or template == "SecureGroupPetHeaderTemplate" then
		if not W.header then error("unknown template " .. template) end
		local h = newFrame(name)
		h.isHeader, h.name, h.attrs, h.parent = true, name, {}, parent
		h.isPet = template == "SecureGroupPetHeaderTemplate"
		headers[#headers + 1] = h
		return h
	end
	local f = newFrame(name)
	f.frameName, f.objectType = name, kind
	f:SetParent(parent)
	if template == "LargeSideTabButtonTemplate" then   -- SidePanelTabButtonMixin's calls used here
		f.SetChecked = function(self, checked) self.checked = checked end
		f.SetCustomOnMouseUpHandler = function(self, fn) self.customMouseUpHandler = fn end
	end
	if kind == "GameTooltip" then tooltipModel(f, name or tostring(f)) end
	if kind == "ItemButton" then   -- the intrinsic's children (ItemButtonTemplate.xml); their globals need a name
		f.icon, f.Count, f.Stock = newFrame(), newFrame(), newFrame()
		f.Stock.shown = false
	end
	if kind == "SimpleHTML" then   -- fonts and colours per tag (P, H1, H2, H3)
		f.tagFont, f.tagColor = {}, {}
		f.SetFontObject = function(self, tag, font) self.tagFont[tag] = font end
		f.SetTextColor = function(self, tag, r, g, b) self.tagColor[tag] = { r, g, b } end
		f.GetTextColor = function(self, tag)
			local c = self.tagColor[tag] or { 1, 1, 1 }
			return c[1], c[2], c[3]
		end
		f.GetContentHeight = function(self) return W.htmlHeight or 100 end
	end
	if template and template:find("Secure") then
		f.protected = true
		protectUp(f)
	end
	if template and (template:find("ActionButtonTemplate") or template == "StanceButtonTemplate") then
		-- the template's children (ActionButtonTemplate.xml)
		f.icon, f.Count, f.HotKey, f.cooldown, f.Name = newFrame(), newFrame(), newFrame(), newFrame(), newFrame()
		-- its art: the frame round the icon and its pressed, hover and checked twins, the slot
		-- art and background, the icon's rounded mask
		for _, key in ipairs({ "NormalTexture", "PushedTexture", "HighlightTexture", "CheckedTexture", "SlotArt", "SlotBackground", "IconMask" }) do
			f[key] = newFrame()
		end
		f.icon:AddMaskTexture(f.IconMask)
		-- its geometry: the icon fills the button; an action button is 45 with the cooldown 3
		-- inside the icon, a small one (stance, pet, vehicle exit) 30 with its own cooldown place
		local small = template ~= "ActionButtonTemplate, SecureActionButtonTemplate" and template ~= "ActionButtonTemplate"
		f:SetSize(small and 30 or 45, small and 30 or 45)
		f.icon:SetAllPoints()
		f.cooldown:SetPoint("TOPLEFT", f.icon, "TOPLEFT", small and 1.7 or 3, small and -1.7 or -3)
		f.cooldown:SetPoint("BOTTOMRIGHT", f.icon, "BOTTOMRIGHT", small and -1 or -3, small and 1 or 3)
		-- new art replaces whatever the texture drew
		f.SetNormalAtlas = function(self, atlas) self.NormalTexture.atlas, self.NormalTexture.color = atlas, nil end
		f.SetPushedAtlas = function(self, atlas) self.PushedTexture.atlas, self.PushedTexture.color = atlas, nil end
		-- the client's art update for a button on none of its bars (ActionButtonOverrides.lua)
		f.UpdateButtonArt = function(self)
			self.SlotArt:Hide()
			self.SlotBackground:Show()
			self:SetNormalAtlas("UI-HUD-ActionBar-IconFrame-AddRow")
			self.NormalTexture:SetDrawLayer("OVERLAY")
			self.NormalTexture:SetSize(51, 51)
			self:SetPushedAtlas("UI-HUD-ActionBar-IconFrame-AddRow-Down")
			self.PushedTexture:SetDrawLayer("OVERLAY")
			self.PushedTexture:SetSize(51, 51)
		end
		if small then
			-- the small template's own update sets these two after the shared one (ActionButton.lua)
			local shared = f.UpdateButtonArt
			f.UpdateButtonArt = function(self)
				shared(self)
				self.NormalTexture:SetSize(35, 35)
				self.PushedTexture:SetSize(35, 35)
			end
		end
		f:UpdateButtonArt()   -- as the template's OnLoad does
		if template == "StanceButtonTemplate" or template == "PetActionButtonTemplate" then
			f.templateClick = function() end   -- the template's own OnClick (cast, autocast, Shift pickup)
			Mixin(f, QuickKeybindButtonTemplateMixin)   -- both inherit QuickKeybindButtonTemplate
		end
		-- each listed template that has an OnClick sets it, the last one winning:
		-- ActionButtonTemplate's comes from FlyoutButtonTemplate and only opens a popup
		for t in template:gmatch("[^,%s]+") do
			if t == "SecureActionButtonTemplate" then f.onClickFrom = "SecureActionButton_OnClick"
			elseif t == "ActionButtonTemplate" then f.onClickFrom = "Flyout_OnClick" end
		end
		if template == "PetActionButtonTemplate" then
			f.AutoCastOverlay = newFrame()
			f.AutoCastOverlay.ShowAutoCastEnabled = function(o, on) o.autoCastOn = on end
			f.UpdateButtonState = petButtonState
			-- the attack flash (PetActionBar.lua): its texture blinks every 0.4 seconds while flashing
			f.Flash = newFrame()
			f.Flash:Hide()
			f.StartFlash = function(self) self.flashing, self.flashtime = true, 0 end
			f.StopFlash = function(self) self.flashing = false self.Flash:Hide() end
			f.petOnUpdate = function(self, elapsed)
				if not self.flashing then return end
				self.flashtime = self.flashtime - elapsed
				if self.flashtime <= 0 then
					self.flashtime = 0.4
					self.Flash:SetShown(not self.Flash:IsShown())
				end
			end
		end
		-- its attribute script: a button on one of the game's bars (self.bar) asks that bar
		-- for the flyout direction unless the button names one; other frames lack the method
		f.scripts = { OnAttributeChanged = function(self)
			if self.bar and not (self.attrs or {}).flyoutDirection then error("GetSpellFlyoutDirection: not one of the game's bars") end
		end }
	end
	return f
end
-- The game's quick keybind mode (Blizzard_QuickKeybind): W.quickKeybind is the mode;
-- a hovered button's command is W.keybindCommand, a mouse button it passed on
-- W.keybindButton; fireRegistry(event, ...) runs the EventRegistry callbacks with the event's arguments.
function KeybindFrames_InQuickKeybindMode() return W.quickKeybind == true end
function CreateFromMixins(...) return Mixin({}, ...) end
-- The map canvas's provider base, as Forever's (Blizzard_MapCanvas/MapCanvas_DataProviderBase.lua)
MapCanvasDataProviderMixin = {
	OnAdded = function(self, map) self.owningMap = map end,
	OnRemoved = function(self) self.owningMap = nil end,
	RemoveAllData = function() end,
	RefreshAllData = function() end,
	GetMap = function(self) return self.owningMap end,
}
function Mixin(o, ...)
	for _, m in ipairs({ ... }) do for k, v in pairs(m) do o[k] = v end end
	return o
end
QuickKeybindButtonTemplateMixin = {
	QuickKeybindButtonOnEnter = function(self) if W.quickKeybind then W.keybindCommand = self.commandName end end,
	QuickKeybindButtonOnLeave = function() W.keybindCommand = nil end,
	QuickKeybindButtonOnClick = function(_, button)
		if W.quickKeybind and button ~= "LeftButton" and button ~= "RightButton" then W.keybindButton = button end
	end,
	DoModeChange = function(self, on) self.keybindLook = on end,
	UpdateMouseWheelHandler = function() end,
}
local registry = {}
EventRegistry = {}
function EventRegistry:RegisterCallback(event, fn, owner)
	registry[event] = registry[event] or {}
	table.insert(registry[event], { fn, owner })
end
function fireRegistry(event, ...)
	for _, c in ipairs(registry[event] or {}) do c[1](c[2], ...) end
end
QuickKeybindFrame = newFrame("QuickKeybindFrame")
QuickKeybindFrame.shown = false

-- a named point of a frame, in UIParent units (nil when the frame has no position)
function anchorX(f, point)
	local l = f:GetLeft()
	if not l then return nil end
	if point:find("RIGHT") then return l + (f.width or 0) end
	return l
end
function anchorY(f, point)
	local t = f:GetTop()
	if not t then return nil end
	if point:find("BOTTOM") then return t - (f.height or 0) end
	return t
end
UIParent = newFrame()
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
-- 768 lines: at UI scale 1 one unit is one screen pixel, so a place a test gives in whole
-- units is on a pixel; a test of pixel sizes sets W.screenH
function GetPhysicalScreenSize() return W.screenW or 1366, W.screenH or 768 end
function CreateFont(name) return newFrame(name) end
-- the game's shared font objects; W.gameFontChanged counts SetFont calls on them
for _, n in ipairs({ "GameFontHighlight", "GameFontHighlightSmall", "GameFontNormal", "GameFontNormalSmall",
	"GameFontNormalLarge", "GameFontDisableSmall", "GameTooltipHeaderText", "GameTooltipText", "GameTooltipTextSmall" }) do
	local o = newFrame(n)
	o.font, o.fontSize, o.isGameFont = STANDARD_TEXT_FONT, n:find("Large") and 16 or n:find("Small") and 10 or 12, true
	if n == "GameFontDisableSmall" then o.fontFlags = "OUTLINE" end
end
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 }, PALADIN = { r = 0.96, g = 0.55, b = 0.73 } }
-- OnEnable and OnDisable are modelled only on the kinds that can be enabled (the client's
-- SetEnabled: Button, CheckButton, EditBox, Slider); whether a plain Frame has them was not
-- read from the client, so the stricter case is the one modelled. A hook on a script the
-- frame lacks is an error, as in the client.
local ENABLE_KINDS = { Button = true, CheckButton = true, EditBox = true, Slider = true }
frameMethods.HasScript = function(self, k)
	if k == "OnEnable" or k == "OnDisable" then return ENABLE_KINDS[self.objectType] == true end
	return true
end
frameMethods.HookScript = function(self, k, fn)
	if not self:HasScript(k) then error(tostring(self.objectType) .. " doesn't have a " .. k .. " script") end
	self.hooks = self.hooks or {}
	self.hooks[k] = self.hooks[k] or {}
	table.insert(self.hooks[k], fn)
end
frameMethods.GetCenter = function(self) return self.cx, self.cy end
-- a hook on an empty script is that script
frameMethods.GetScript = function(self, k)
	return self.scripts and self.scripts[k] or self.hooks and self.hooks[k] and self.hooks[k][1] or nil
end
frameMethods.GetObjectType = function(self) return self.objectType end
-- a frame's textures, in the order they were made
frameMethods.GetRegions = function(self) return unpack(self.textures or {}) end
frameMethods.GetVertexColor = function(self) return unpack(self.vertex or { 1, 1, 1 }) end
frameMethods.SetRotation = function(self, turn) self.rotation = turn end
-- a button's state textures and enabled state
frameMethods.SetNormalTexture = function(self, t) self.normalTex = newFrame() self.normalTex.texture = t end
frameMethods.GetNormalTexture = function(self) return self.normalTex end
frameMethods.SetPushedTexture = function(self, t) self.pushedTex = newFrame() self.pushedTex.texture = t end
frameMethods.GetPushedTexture = function(self) return self.pushedTex end
frameMethods.Enable = function(self) self.enabled = true end
-- a disabled button still gets OnEnter and OnLeave only with this set, as the game's
frameMethods.SetMotionScriptsWhileDisabled = function(self, on) self.motionWhileDisabled = on end
frameMethods.Disable = function(self) self.enabled = false end
frameMethods.GetOwner = function(self) return self.owner end
frameMethods.IsOwned = function(self, f) return self.owner == f and self.shown ~= false end
-- as the game: a new owner starts an empty tooltip
frameMethods.SetOwner = function(self, o) self.owner, self.lines, self.text = o, {}, nil end
frameMethods.SetTexture = function(self, t) self.texture, self.atlas, self.fileID = t, nil, nil end
frameMethods.GetTexture = function(self) return self.texture end
frameMethods.GetTextureFileID = function(self) return self.fileID end
frameMethods.AddLine = function(self, t) self.lines = self.lines or {} table.insert(self.lines, t) end
frameMethods.AddDoubleLine = function(self, l, r) self.lines = self.lines or {} table.insert(self.lines, l .. " | " .. r) end

-- minimap and map position: W.map = { id, x, y, w, h }, W.zoom, W.rotate, W.facing
Minimap = newFrame("Minimap")
WorldFrame = newFrame("WorldFrame")
WorldFrame.frameName = "WorldFrame"
Minimap.width, Minimap.height, Minimap.cx, Minimap.cy = 140, 140, 1000, 700
Minimap.GetZoom = function() return W.zoom or 0 end
-- a mask (SetMaskTexture) is kept as frame.mask
frameMethods.SetMaskTexture = function(self, t) self.mask = t end
-- the game's minimap frame (an Edit Mode frame) round the minimap, its buttons and art;
-- its re-layout puts the game's round mask back, as the client does
MinimapCluster = newFrame("MinimapCluster")
MinimapCluster:SetParent(UIParent)
MinimapCluster.Tracking = newFrame()
MinimapCluster.IndicatorFrame = newFrame()
MinimapCluster.UpdateMinimapConfig = function() Minimap:SetMaskTexture("round") end
MinimapCluster.SetHeaderUnderneath = function() end
Minimap:SetParent(MinimapCluster)
for _, n in ipairs({ "GameTimeFrame", "AddonCompartmentFrame", "MinimapCompassTexture", "MinimapCompassTextureUnderlay" }) do
	newFrame(n):SetParent(MinimapCluster)
end
-- the game's micro menu (an Edit Mode frame) and its buttons: layoutIndex when the game
-- offers the button (the shop is not offered here)
MicroMenuContainer = newFrame("MicroMenuContainer")
MicroMenuContainer:SetParent(UIParent)
MicroMenu = MicroMenu or newFrame("MicroMenu")
MicroMenu:SetParent(MicroMenuContainer)
for i, n in ipairs({ "Character", "Profession", "Spellbook", "Talent", "Legacy", "QuestLog", "Housing", "Guild",
	"LFD", "Collections", "EJ", "Help", "Store", "MainMenu" }) do
	local b = newFrame(n .. "MicroButton")
	b:SetParent(MicroMenu)
	b.tooltipText = n .. " (key)"
	if n ~= "Store" then b.layoutIndex = i end
end
-- the zone name and its kind (W.zone, W.pvp), the clock text (W.clock)
function GetMinimapZoneText() return W.zone or "Goldshire" end
C_PvP = C_PvP or {}
C_PvP.GetZonePVPInfo = function() return W.pvp end
function GameTime_GetTime() return W.clock or "12:00" end
GameTooltip = newFrame("GameTooltip")
function GameTooltip_SetDefaultAnchor(tip, parent) tip:SetOwner(parent, "ANCHOR_NONE") end
GameTooltipTextLeft1 = newFrame("GameTooltipTextLeft1")
-- tooltips with their own lines and NineSlice; W.tipPostCalls[type] = { fn, ... }
function tooltipModel(tip, n)
	tip.frameName = n
	-- methods of the game's tooltips the API documentation does not list
	for _, m in ipairs({ "SetAction", "SetBagItem", "SetInventoryItem" }) do tip[m] = tip[m] or noop end
	tip.NineSlice = newFrame()
	tip.NineSlice.SetCenterColor = function(self, r, g, b, a) self.center = { r, g, b, a } end
	tip.NineSlice.SetBorderColor = function(self, r, g, b, a) self.borderColor = { r, g, b, a } end
	tip.NumLines = function(self) return self.numLines or 0 end
	-- as the game: a line added goes below the shown ones, in its own font string
	tip.AddLine = function(self, t)
		self.lines = self.lines or {}
		table.insert(self.lines, t)
		self.numLines = (self.numLines or 0) + 1
		local fs = _G[n .. "TextLeft" .. self.numLines] or newFrame(n .. "TextLeft" .. self.numLines)
		fs.text = t
	end
	tip.GetUnit = function(self) return self.unitName, self.unit end
	for i = 1, 3 do
		for _, side in ipairs({ "Left", "Right" }) do
			local fs = _G[n .. "Text" .. side .. i] or newFrame(n .. "Text" .. side .. i)
			fs.font, fs.fontSize = STANDARD_TEXT_FONT, i == 1 and 14 or 12
			fs.SetTextColor = function(self, r, g, b) self.color = { r, g, b } end
		end
	end
end
for _, n in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2",
	"ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2" }) do
	tooltipModel(_G[n] or newFrame(n), n)
end
function SharedTooltip_SetBackdropStyle(tip) if tip.NineSlice then tip.NineSlice:SetCenterColor(0.1, 0.1, 0.1, 1) end end
TooltipDataProcessor = {
	AllTypes = "ALL",
	AddTooltipPostCall = function(t, fn)
		W.tipPostCalls = W.tipPostCalls or {}
		W.tipPostCalls[t] = W.tipPostCalls[t] or {}
		table.insert(W.tipPostCalls[t], fn)
	end,
}
-- shows tip with n lines like the game: backdrop style, OnShow, the post-calls, then its own
-- Show (TooltipDataHandlerMixin:InternalProcessInfo)
function showTooltip(tip, n, dataType, data)
	tip.numLines = n
	tip.shown = true
	SharedTooltip_SetBackdropStyle(tip)
	for _, fn in ipairs((tip.hooks or {}).OnShow or {}) do fn(tip) end
	for _, t in ipairs({ "ALL", dataType }) do
		for _, fn in ipairs((W.tipPostCalls or {})[t] or {}) do fn(tip, data) end
	end
	tip:Show()
end
function IsShiftKeyDown() return W.shift end
function IsControlKeyDown() return W.ctrl end
function GetCursorPosition() return W.cursorX or 0, W.cursorY or 0 end
function GetServerTime() return math.floor(W.now) + 1000000 end
-- W.cvarSaved[k]: the saved value; W.cvarTemp[k]: a temporary value over it
C_CVar = { SetCVar = function() end, GetCVarDefault = function() end,
	SetTempCVar = function(k, v) W.cvarTemp = W.cvarTemp or {} W.cvarTemp[k] = v end,
	RemoveTempCVar = function(k) if W.cvarTemp then W.cvarTemp[k] = nil end end,
	GetCVarBool = function(k) return (W.cvars or {})[k] end, GetCVar = function(k)
	if W.cvarTemp and W.cvarTemp[k] ~= nil then return W.cvarTemp[k] end
	if W.cvarSaved and W.cvarSaved[k] ~= nil then return W.cvarSaved[k] end
	if k == "rotateMinimap" then return W.rotate and "1" or "0" end
	if k == "minimapZoom" then return tostring(W.outZoom or 0) end
	if k == "minimapInsideZoom" then return tostring(W.inZoom or 0) end
end }
function GetPlayerFacing() return W.facing or 0 end
function IsIndoors() return false end
function IsInInstance() return W.instance or false end
function UnitInVehicle() return W.vehicle == true end
-- the player's current and running speed in yards a second: W.speed (0 when standing), W.runSpeed
function GetUnitSpeed(u) if u == "player" then return W.speed or 0, W.runSpeed end end
function IsFlying() return W.flying == true end
-- W.taxiMap[mapID]: the flight masters C_TaxiMap.GetTaxiNodesForMap gives for that map
C_TaxiMap = { GetTaxiNodesForMap = function(id) return W.taxiMap and W.taxiMap[id] or {} end }
function IsSwimming() return W.swimming == true end
function IsFalling() return W.falling == true end
function CreateVector2D(x, y) return { x = x, y = y } end
-- the game's walk up a map's parents to the first (or, topMost, the last) of mapType
MapUtil = {
	GetMapParentInfo = function(id, mapType, topMost)
		local found
		local info = C_Map.GetMapInfo(id)
		while info do
			if info.mapType == mapType then
				if not topMost then return info end
				found = info
			end
			info = info.parentMapID and C_Map.GetMapInfo(info.parentMapID)
		end
		return found
	end,
}
C_Map = {
	-- W.areaNames[areaID]: the client's name of an area; nil when not readable
	GetAreaInfo = function(id) return W.areaNames and W.areaNames[id] end,
	-- W.mapInfo: the UiMapIDs the client has (all of them when unset)
	-- a table in W.mapInfo adds its fields (parentMapID, mapType)
	GetMapInfo = function(id)
		if W.mapInfo ~= nil and not W.mapInfo[id] then return nil end
		local info = { mapID = id, name = "Map " .. id }
		if W.mapInfo and type(W.mapInfo[id]) == "table" then for k, v in pairs(W.mapInfo[id]) do info[k] = v end end
		return info
	end,
	-- W.mapRects["S>M"]: { left, right, top, bottom } of map S on its ancestor M
	GetMapRectOnMap = function(id, top)
		local r = W.mapRects and W.mapRects[id .. ">" .. top]
		if r then return r[1], r[2], r[3], r[4] end
	end,
	GetBestMapForUnit = function() return W.map and W.map.id end,
	-- W.zones[continent]: the zone IDs on it (W.mapInfo gives their names and parents)
	GetMapChildrenInfo = function(id)
		local out = {}
		for _, z in ipairs(W.zones and W.zones[id] or {}) do out[#out + 1] = C_Map.GetMapInfo(z) end
		return out
	end,
	CanSetUserWaypointOnMap = function(id) return not (W.noWaypointMaps and W.noWaypointMaps[id]) end,
	SetUserWaypoint = function(p) W.waypoint = p end,
	GetUserWaypoint = function() return W.waypoint end,
	ClearUserWaypoint = function() W.waypoint, W.onWaypoint = nil, false end,
	GetPlayerMapPosition = function(id) if W.map and W.map.id == id then return { x = W.map.x, y = W.map.y } end end,
	GetWorldPosFromMapPos = function(id, v)
		-- W.worldOf[id]: { continent, ox, oy, xx, xy, yx, yy }, world = o + x * (xx, xy) + y * (yx, yy)
		local a = W.worldOf and W.worldOf[id]
		if a then return a[1], { x = a[2] + v.x * a[4] + v.y * a[6], y = a[3] + v.x * a[5] + v.y * a[7] } end
		if not (W.map and W.map.id == id) then return nil end
		-- world x runs north (down the map is smaller x), world y runs west
		return 0, { x = -v.y * W.map.h, y = -v.x * W.map.w }
	end,
}
-- hover: the game shows its minimap tooltip while the player's cursor is on a node
-- px, py: offset from the minimap centre in its own pixels; the cursor is in screen
-- pixels (times the effective scale). owner: Minimap by default; "UIParent" as on
-- WoW Forever. viaSetText: the tooltip text arrives through SetText, not OnShow.
Minimap.GetEffectiveScale = function() return W.minimapScale or 1 end
-- visible unless it or a parent is hidden (W.minimapParentHidden)
Minimap.IsVisible = function() return Minimap.shown ~= false and not W.minimapParentHidden end
Minimap.IsMouseOver = function()
	local s = W.minimapScale or 1
	local x, y = (W.cursorX or 0) / s, (W.cursorY or 0) / s
	return math.abs(x - Minimap.cx) <= Minimap.width / 2 and math.abs(y - Minimap.cy) <= Minimap.height / 2
end
function hoverMinimap(text, px, py, owner, viaSetText)
	local s = W.minimapScale or 1
	W.cursorX, W.cursorY = (Minimap.cx + px) * s, (Minimap.cy + py) * s
	GameTooltip.owner = owner == "UIParent" and UIParent or owner or Minimap
	GameTooltipTextLeft1.text = text
	if viaSetText then
		GameTooltip:SetText(text)
	else
		for _, fn in ipairs((GameTooltip.hooks or {}).OnShow or {}) do fn(GameTooltip) end
	end
end
-- every event some frame registered since the addon loaded
function registeredEvents()
	local t = {}
	for e, frames in pairs(events) do if next(frames) then t[#t + 1] = e end end
	return t
end

-- /reload: frames made before it never get another event
function clearEvents()
	for e in pairs(events) do events[e] = nil end
	for e in pairs(registry) do registry[e] = nil end
end

function fire(e, ...)
	if e == "GROUP_ROSTER_UPDATE" or e == "UNIT_NAME_UPDATE" or e == "UNIT_PET" then
		evalStates()
		for _, h in ipairs(headers) do headerUpdate(h) end  -- the game's header goes first
	end
	local unit = ...
	-- a copy: a handler may register or unregister while the event goes round
	for _, fr in ipairs({ unpack(events[e] or {}) }) do
		local units = fr.unitEvents and fr.unitEvents[e]
		local wanted = not units
		for _, u in ipairs(units or {}) do if u == unit then wanted = true end end
		if wanted and fr.scripts and fr.scripts.OnEvent then fr.scripts.OnEvent(fr, e, ...) end
	end
end

-- sounds
W.sounds = {}
function PlaySound(kit) W.sounds[#W.sounds + 1] = kit end
function PlaySoundFile(f) W.sounds[#W.sounds + 1] = f end
-- the client's bit library (Lua 5.1 has none): bitwise and on whole numbers
bit = { band = function(a, b)
	local r, p = 0, 1
	while a > 0 and b > 0 do
		if a % 2 == 1 and b % 2 == 1 then r = r + p end
		a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
	end
	return r
end }
SOUNDKIT = { RAID_WARNING = 8959, PVP_THROUGH_QUEUE = 8459, IG_CHARACTER_INFO_OPEN = 839, IG_CHARACTER_INFO_CLOSE = 840, IG_QUEST_LIST_OPEN = 875, IG_QUEST_LIST_CLOSE = 876,
	IG_QUEST_LIST_SELECT = 877, IG_QUEST_LIST_COMPLETE = 878, IG_QUEST_CANCEL = 879 }

-- popups
function StaticPopup_Hide(which, data)
	if W.popup and W.popup.which == which and (data == nil or W.popup.data == data) then W.popup = nil end
end
-- HaploBox's own questions (HB.UI.Ask) show as W.popup
setmetatable(W, { __index = function(_, k)
	if k == "popup" then return HaploBox and HaploBox.UI and HaploBox.Test.UIAsking() end
end })
-- automations
function AcceptGroup() W.accepted = W.accepted + 1 end
function AcceptQuest() W.questAccepted = W.questAccepted + 1 end
-- As the game's: nothing for a panel that is not shown; in combat an addon's call is
-- refused with the blocked-action message (counted in W.panelRefused).
function HideUIPanel(frame)
	if not frame or not frame:IsShown() then return end
	if InCombatLockdown() then W.panelRefused = (W.panelRefused or 0) + 1 return end
	frame:Hide()
end
function GetQuestID() return W.questID or 42 end
-- a quest greeting panel: W.greeting lists the offered quest IDs; W.greetPicks the
-- indexes picked
W.greeting, W.greetPicks = {}, {}
function GetNumAvailableQuests() return #W.greeting end
function GetAvailableQuestInfo(i) return false, 0, false, false, W.greeting[i] end
function SelectAvailableQuest(i) W.greetPicks[#W.greetPicks + 1] = i end
-- finished quests in the greeting panel: W.active = { { id, complete }, ... }; W.activePicks
-- the indexes picked. The open quest window: W.questID (default 42), W.completable,
-- W.choices, W.money (nil: the game call fails); W.completes, W.rewards what was done.
W.active, W.activePicks, W.completes, W.rewards = {}, {}, 0, {}
function GetNumActiveQuests() return #W.active end
function GetActiveTitle(i) return "Quest " .. i, W.active[i][2] end
function GetActiveQuestID(i) return W.active[i][1] end
function SelectActiveQuest(i) W.activePicks[#W.activePicks + 1] = i end
function IsQuestCompletable() return W.completable end
function CompleteQuest() W.completes = W.completes + 1 end
function GetNumQuestChoices() if W.choices == nil then error("no reward panel") end return W.choices end
function GetQuestMoneyToGet() if W.money == nil then error("no reward panel") end return W.money end
function GetQuestReward(choice) W.rewards[#W.rewards + 1] = choice end
-- the open quest offer: W.questPvP, W.questAuto, W.questFromMap
function QuestFlagsPVP() return W.questPvP == true end
function QuestGetAutoAccept() return W.questAuto == true end
function QuestIsFromAdventureMap() return W.questFromMap == true end
-- the escort prompt: W.popup names the open static popup; W.confirms counts confirms
W.confirms = 0
function ConfirmAcceptQuest() W.confirms = W.confirms + 1 end
function StaticPopup_FindVisible(which) if W.popup == which then return {} end end
-- The installed QuestieDB (LibQuestieDB): flags maps a quest ID to its questFlags (a
-- quest not in it has no record); contractOk false refuses every contract; fields:
-- quest ID -> { other field = value }. more: Npc, Object, Item = { [id] = { field =
-- value } }, zones = { base, over } (the area-to-map tables as Lua source); keys: the
-- quest schema (Meta.QuestMeta.questKeys); races: Enum.raceMaskById; contract: the newest
-- contract it passes (every one by default); factionTemplate: Support's faction templates
-- (id -> hostile group mask); petFood: Support's PetFood tables; every quest in flags is
-- listed by GetAllIds.
function questieDB(flags, contractOk, fields, more)
	more = more or {}
	local function reader(rows)
		return {
			Exists = function(id) return rows[id] ~= nil end,
			Get = function(id, key) return rows[id] and rows[id][key] end,
			GetAllIds = function()
				local ids = {}
				for id in pairs(rows) do ids[#ids + 1] = id end
				table.sort(ids)
				return ids
			end,
			IdsByName = function(name)
				local ids = {}
				for id, row in pairs(rows) do if row.name == name then ids[#ids + 1] = id end end
				table.sort(ids)
				return ids[1] and ids or nil
			end,
		}
	end
	local zones = more.zones or { base = "return {}", over = "return {}" }
	LibQuestieDB = {
		RequireContract = function(v)
			if contractOk == false or (more.contract and v > more.contract) then return false, "too old" end
			return true
		end,
		Meta = more.keys and { QuestMeta = { questKeys = more.keys } },
		Enum = (more.races or more.npcFlags) and { raceMaskById = more.races, npcFlags = more.npcFlags },
		Quest = {
			Exists = function(id) return flags[id] ~= nil end,
			GetAllIds = function()
				local ids = {}
				for id in pairs(flags) do ids[#ids + 1] = id end
				table.sort(ids)
				return ids
			end,
			Get = function(id, key)
				if key == "questFlags" then return flags[id] end
				return fields and fields[id] and fields[id][key]
			end,
		},
		Npc = reader(more.Npc or {}), Object = reader(more.Object or {}), Item = reader(more.Item or {}),
		Support = { Get = function(name)
			if name == "ZoneDB" then return { private = { areaIdToUiMapId = zones.base, areaIdToUiMapIdOverride = zones.over, dungeons = zones.dungeons } } end
			if name == "QuestieDB" then return { factionTemplate = more.factionTemplate } end
			if name == "PetFood" then return more.petFood end
		end },
	}
end
-- loot: W.loot is the method (Enum value); W.lootSets lists every change asked for;
-- W.lootRefused makes the server ignore changes; W.noLootApi removes both calls.
W.loot, W.lootSets = 0, {}
-- W.promotes lists PromoteToLeader calls; W.promoteError throws, W.promoteIgnored
-- does nothing (a client that wants a click)
W.promotes = {}
C_PartyInfo = {
	PromoteToLeader = function(unit, exact)
		if W.promoteError then error("protected") end
		W.promotes[#W.promotes + 1] = { unit = unit, exact = exact }
		if not W.promoteIgnored then W.partyLeader = unitName(unit) end
	end,
	LeaveParty = function() W.left = W.left + 1 end,
	GetLootMethod = function() if not W.noLootApi then return W.loot end end,
	SetLootMethod = function(m)
		if W.noLootApi then error("no loot API") end
		assert(type(m) == "number", "enum expected")
		W.lootSets[#W.lootSets + 1] = m
		if not W.lootRefused then W.loot = m end
	end,
}
function SetLFGRoles(...) W.lfgRoles = { ... } end
function GetLFGRoles() return false end
function CompleteLFGRoleCheck() end
SlashCmdList = {}
ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."

-- Protected frames (made from a secure template) and their parents up to UIParent: in
-- combat only restricted code may call their protected methods: those the API
-- documentation marks protected (GAME_METHODS), and SetAttribute, which the game refuses
-- on them in combat without saying so in its documentation.
function protectUp(f)
	local p = f.parentFrame
	while type(p) == "table" and p ~= UIParent do
		p.protectedTree = true
		p = p.parentFrame
	end
end
-- A frame that a protected frame is anchored to is protected too, not explicitly (read in
-- the client: a plain frame answered IsProtected "false false" before a secure button was
-- anchored to it and "true false" after). Only that is modelled: the direct target is
-- marked, and stays marked when the protected frame is anchored elsewhere or its points
-- are cleared, which the client was not read on. The screen is never marked.
function protectAnchor(f, to)
	if type(to) == "table" and to ~= UIParent and (f.protected or f.protectedTree) then to.protectedTree = true end
end
local guarded = { SetAttribute = true }
for m, protected in pairs(GAME_METHODS) do if protected then guarded[m] = true end end
for m in pairs(guarded) do
	local base = frameMethods[m] or noop
	frameMethods[m] = function(self, ...)
		if W.combat and not W.secureRun and (self.protected or self.protectedTree) then
			error(m .. " on a protected frame in combat", 2)
		end
		return base(self, ...)
	end
end

-- the game's functions our hooks hook, where no stub above gives one: they do nothing
for _, name in ipairs(HOOKED_FUNCTIONS) do
	if _G[name] == nil then _G[name] = function() end end
end
