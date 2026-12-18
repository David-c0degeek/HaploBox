-- Interact glow: the object the game's soft targeting picks for the Interact key glows on
-- its nameplate, coloured by kind (read from its interact cursor), dim while out of reach,
-- brighter with a flash once usable, grey while the game refuses it. The drawing is the
-- chosen effect of Glow/Effects.lua; this file keeps the state every effect shares.
-- Adapted from Lueur 2.2.1 (MIT License): see Licenses/Lueur-LICENSE.txt.
local HB = HaploBox
local FX = HB.GlowEffects
local Lerp, Sized, Tint, Place = FX.Lerp, FX.Sized, FX.Tint, FX.Place

local KINDS = { "ore", "herb", "quest", "chest", "bobber", "other" }
local KIND_LABEL = { ore = "Ore", herb = "Herbs", quest = "Quest objects", chest = "Chests and crates",
	bobber = "My fishing bobber", other = "Other objects (doors, mailboxes, books...)" }
local COLOR = {
	ore = { 1.00, 0.60, 0.18 }, herb = { 0.40, 1.00, 0.42 }, quest = { 1.00, 0.84, 0.15 },
	chest = { 0.45, 0.78, 1.00 }, bobber = { 1.00, 0.45, 0.40 }, other = { 0.90, 0.90, 0.94 },
}

local defaults = { glowEffect = "aura", glowSize = 120, glowBrightness = 100, glowHeight = -45, glowRange = 15,
	glowSkipUntrained = true }
local items = {
	{ "glowEffect", "cycle", "Effect", choices = FX.EFFECT_ORDER, text = { aura = "Aura", subtle = "Subtle", sigil = "Sigil", brackets = "Brackets", vortex = "Vortex", rift = "Rift", flame = "Flame", storm = "Storm", beam = "Beam", geyser = "Geyser", beacon = "Beacon", orbit = "Orbit", spirit = "Spirit", ripple = "Ripple", sparkle = "Sparkle" } },
	{ "glowSize", "slider", "Size", range = { 40, 300 }, step = 5 },
	{ "glowBrightness", "slider", "Brightness (%)", range = { 30, 150 }, step = 5 },
	{ "glowHeight", "slider", "Height over the object's plate", range = { -200, 200 }, step = 5 },
	{ "glowRange", "slider", "Reach of the interact target (yards)", range = { 5, 15 }, step = 1,
		help = "How far the game looks for an object to interact with." },
}
for _, kind in ipairs(KINDS) do
	local key = "glow" .. kind:sub(1, 1):upper() .. kind:sub(2)
	defaults[key] = kind ~= "other"
	items[#items + 1] = { key, "toggle", KIND_LABEL[kind] }
end
items[#items + 1] = { "glowSkipUntrained", "toggle", "Skip herbs and ore this character cannot gather",
	help = "Without Herbalism no herb glows, without Mining no ore." }

local M = HB.NewModule("interactglow", {
	title = "Interact glow",
	help = "The object your Interact key would use glows: herbs, ore, quest objects, chests, your bobber. Dim while out of reach, bright once usable, grey while the game refuses it. While on, the game's interact key and its icons on objects are on, only until the game closes; switched off, your own settings come back after a /reload.",
	default = false,
	defaults = defaults,
	options = { nodes = items },
})

local function kindOn(kind) return HB.db["glow" .. kind:sub(1, 1):upper() .. kind:sub(2)] == true end

-- ---------------------------------------------------------------- CVars
-- The soft-interact object gets a nameplate only while these hold. They are temporary
-- values, which the game never saves; the game's own UI load resets only the gamepad's
-- (GAMEPAD), so the rest are given back at logout and /reload. The gamepad mode keeps
-- temporary values of its own in GAMEPAD, which are then left to it. SoftTargetInteract 3
-- also targets friendly NPCs: their icon and plate stay off. A value someone else changed
-- after ours is left alone, and stays at logout.
-- blizzard: interact-glow
local GAMEPAD = { SoftTargetInteract = true, SoftTargetInteractRange = true, SoftTargetInteractArc = true,
	SoftTargetIconGameObject = true, SoftTargetIconInteract = true, SoftTargetNameplateInteract = true }
local PLATE_RANGE = 60   -- yards an object's plate shows at, for a bobber the game picks farther out
local held = {}   -- name -> { was = its value before ours, asked = the value we set, ours = what the client kept of it }
local holdAfterCombat = false

local function wanted()
	local mine = held.nameplateGameObjectMaxDistance
	local plates = tonumber(mine and mine.was or HB.Call(C_CVar.GetCVar, "nameplateGameObjectMaxDistance") or "") or 0
	return {
		SoftTargetInteract = "3", SoftTargetIconGameObject = "1",
		SoftTargetInteractRange = tostring(HB.db.glowRange), SoftTargetInteractArc = "2",
		SoftTargetInteractOnlyInRange = "0", SoftTargetInteractRangeIsHard = "0",
		SoftTargetNameplateInteract = "0", SoftTargetIconInteract = "0",
		nameplateGameObjectMaxDistance = tostring(math.max(plates, PLATE_RANGE)),
	}
end

-- blizzard: interact-glow
local function gamepadMode()
	local types = Enum and Enum.InputDeviceInterfaceType
	local style = C_InputInterfaceStyle and HB.Call(C_InputInterfaceStyle.GetCurrentStyle)
	return types ~= nil and style ~= nil and style == types.Gamepad
end

-- The client may clamp a value it is given (the reach): what it kept counts as ours. Not
-- written in combat: held once it ends.
-- blizzard: interact-glow
local function holdCVars()
	if InCombatLockdown() then
		holdAfterCombat = true
		return
	end
	local pad = gamepadMode()
	for name, want in pairs(wanted()) do
		local mine = held[name]
		if mine and mine.asked ~= want and C_CVar.GetCVar(name) == mine.ours then
			C_CVar.SetTempCVar(name, want)
			mine.asked, mine.ours = want, C_CVar.GetCVar(name)
		elseif not mine and not (pad and GAMEPAD[name]) then
			local was = C_CVar.GetCVar(name)
			if was then
				C_CVar.SetTempCVar(name, want)
				held[name] = { was = was, asked = want, ours = C_CVar.GetCVar(name) }
			end
		end
	end
end

-- Only a value still ours goes; what lay under it comes back, a temporary value of
-- someone else's included.
-- blizzard: interact-glow
local function giveBackCVars()
	for name, mine in pairs(held) do
		if C_CVar.GetCVar(name) == mine.ours then
			C_CVar.RemoveTempCVar(name)
			if C_CVar.GetCVar(name) ~= mine.was then C_CVar.SetTempCVar(name, mine.was) end
		end
	end
	held = {}
end

-- ---------------------------------------------------------------- what the target is
-- The game's interact cursors (Interface\Cursor\*.blp) and their kinds; an "Unable"
-- variant means the game refuses it for now. "service" names what the object is.
local CURSOR_KIND = {
	Mine = "ore", GatherHerbs = "herb",
	Quest = "quest", QuestRepeatable = "quest", QuestTurnIn = "quest", QuestInteract = "quest",
	PickLock = "chest", LootAll = "chest", Pickup = "chest",
	Fishing = "bobber", FishingCursor = "bobber",
	Interact = "other", GamepadInteract = "other", Inspect = "other",
	Mail = "service", Speak = "service", Buy = "service", Trainer = "service", Taxi = "service",
	Innkeeper = "service", Repair = "service", RepairNPC = "service", Stablemaster = "service",
}
-- a texture name or atlas that is no cursor file of the list: the first word it holds
local CURSOR_WORDS = {
	{ "gather", "herb" }, { "herb", "herb" }, { "mine", "ore" }, { "mining", "ore" }, { "quest", "quest" }, { "lootall", "chest" }, { "pickup", "chest" },
	{ "picklock", "chest" }, { "fishing", "bobber" }, { "mail", "service" }, { "speak", "service" },
	{ "buy", "service" }, { "trainer", "service" }, { "taxi", "service" }, { "innkeeper", "service" },
	{ "repair", "service" }, { "stable", "service" }, { "interact", "other" }, { "inspect", "other" },
}
local byFile   -- cursor file ID -> { kind, blocked }
local probe    -- a hidden texture the game draws the object's interact cursor on

-- blizzard: interact-glow
local function cursorFiles()
	byFile = {}
	if not GetFileIDFromPath then return end
	for name, kind in pairs(CURSOR_KIND) do
		for _, prefix in ipairs({ "", "Unable" }) do
			local path = "Interface\\Cursor\\" .. prefix .. name
			local id = HB.Read("number", GetFileIDFromPath, path)
			if not (id and id > 0) then id = HB.Read("number", GetFileIDFromPath, path .. ".blp") end
			if id and id > 0 then byFile[id] = { kind, prefix ~= "" } end
		end
	end
end

local function fromName(text)
	if type(text) ~= "string" or HB.secret(text) then return nil end
	text = text:lower()
	local blocked = text:find("unable", 1, true) ~= nil
	for _, w in ipairs(CURSOR_WORDS) do
		if text:find(w[1], 1, true) then return w[2], blocked end
	end
	return nil, blocked
end

-- what the object's interact cursor says: its kind (nil when unknown) and whether the game
-- refuses it now; first false when nothing of the cursor reads
-- blizzard: interact-glow
local function readCursor(unit)
	if HB.Call(SetUnitCursorTexture, probe, unit, nil, true, false) ~= true then return false end
	local id = probe.GetTextureFileID and HB.Read("number", probe.GetTextureFileID, probe)
	local texture = HB.Read("string", probe.GetTexture, probe)
	local atlas = probe.GetAtlas and HB.Read("string", probe.GetAtlas, probe)
	local known = id and byFile[id]
	if known then return true, known[1], known[2] end
	local kind, blocked = fromName(texture)
	if not kind then
		local k, b = fromName(atlas)
		kind, blocked = k, blocked or b
	end
	return (id or texture or atlas) ~= nil, kind, blocked or false
end

-- ---------------------------------------------------------------- quests, chests, the bobber
local BOBBER = 35591   -- the fishing bobber's object ID, the same for every line: the player's while fishing
local FISHING_ICON = 136245   -- the Fishing spell's icon, in every client language
local CHEST_WORDS = { "chest", "footlocker", "strongbox", "lockbox", "coffer" }
local LEARN_DELAY = 10   -- seconds at most between picking an object and opening its loot
local questIDs, questNames = {}, {}   -- objects an unfinished objective of a quest in the log needs
local lastObject   -- { id, guid, at } of the object last picked: loot that opens next may be its
local gathered = {}   -- IDs of the herbs and ore picked since the UI loaded

local OBJECT = { GameObject = true }

-- blizzard: interact-glow
-- the object ID (nil when not a readable game object GUID) and the GUID
local function objectID(unit)
	local guid = HB.Read("string", UnitGUID, unit)
	return guid and HB.NpcIDFromGUID(guid, OBJECT), guid
end

local function readQuests()
	questIDs, questNames = {}, {}
	local T = HB.QuestTargets
	for _, q in ipairs(T.Quests()) do
		if q.complete == false then
			for _, rec in ipairs(q.records) do
				local row = T.ObjectiveRow(rec)
				if not (row and row.finished) then
					for _, id in ipairs(rec.objects) do
						questIDs[id] = true
						local name = rec.names[id]
						if type(name) == "string" then questNames[name:lower()] = true end
					end
				end
			end
		end
	end
end

-- the game ties it to a quest in the log, or an unfinished objective needs an object of
-- its ID or name
-- blizzard: interact-glow
local function questObject(unit, id, name)
	if HB.Read("boolean", C_QuestLog.UnitIsRelatedToActiveQuest, unit) == true then return true end
	return id ~= nil and questIDs[id] == true or name ~= nil and questNames[name:lower()] == true
end

-- the player is fishing: a channel known by the spell's icon
-- blizzard: interact-glow
local function fishing()
	local ok, _, _, icon = pcall(UnitChannelInfo, "player")
	if not ok or HB.secret(icon) then return false end
	return icon == FISHING_ICON or (type(icon) == "string" and icon:lower():find("trade_fishing", 1, true) ~= nil)
end

-- A chest has no cursor of its own: an object this character looted before, or a word of
-- its name that begins or ends like a chest's
local function container(id, name)
	local learned = HaploBoxDB.glowContainers
	if id and learned and learned[id] then return true end
	if not name then return false end
	for word in name:lower():gmatch("[^%s%p]+") do
		for _, chest in ipairs(CHEST_WORDS) do
			if word:sub(1, #chest) == chest or word:sub(-#chest) == chest then return true end
		end
	end
	return false
end

-- Loot opened within a few seconds of picking an object, with slots from that object: the
-- object is a container (a crate or barrel says so by nothing else) when a slot of it is
-- surely no quest item, and none when all of them are quest items (a quest crate). Not
-- fishing loot, the bobber, a herb or ore; a slot whose quest flag does not read decides
-- nothing.
-- blizzard: interact-glow
local function learnContainer()
	local id = lastObject and GetTime() - lastObject.at <= LEARN_DELAY and lastObject.id
	if not id or id == BOBBER or gathered[id] or HB.Read("boolean", IsFishingLoot) ~= false then return end
	local found, plain = false, false
	for slot = 1, HB.Read("number", GetNumLootItems) or 0 do
		if HB.Read("string", GetLootSourceInfo, slot) == lastObject.guid then
			local ok, _, _, _, _, _, _, isQuestItem = pcall(GetLootSlotInfo, slot)
			if not ok or HB.secret(isQuestItem) or type(isQuestItem) ~= "boolean" then return end
			found, plain = true, plain or not isQuestItem
		end
	end
	if not found then return end
	local learned = HaploBoxDB.glowContainers or {}
	learned[id] = plain or nil
	HaploBoxDB.glowContainers = learned
end

-- the skill line a kind is gathered with
local GATHER_LINE = { herb = 182, ore = 186 }

-- the object's kind and whether the game refuses it now; nil kind: none to glow, also when
-- nothing tells what it is
local function classify(unit)
	local readable, kind, blocked = readCursor(unit)
	local name = HB.Read("string", GetUnitName, unit, false)
	local id, guid = objectID(unit)
	local service = kind == "service"
	if id == BOBBER or kind == "bobber" then
		kind = fishing() and "bobber" or "other"   -- not fishing: someone else's
	elseif kind ~= "ore" and kind ~= "herb" and kind ~= "bobber" then
		if questObject(unit, id, name) then
			kind = "quest"
		elseif service then
			kind = "other"
		elseif (kind == nil or kind == "other") and container(id, name) then
			kind = "chest"
		end
	end
	if kind == "service" or (not kind and readable) then kind = "other" end
	if id then
		lastObject = { id = id, guid = guid, at = GetTime() }
		if kind == "ore" or kind == "herb" then gathered[id] = true end
	end
	return kind, blocked or false
end

-- not known before the game has listed this character's skills (just after login): trained
-- blizzard: interact-glow
local function trained(kind)
	local line = GATHER_LINE[kind]
	if not line or HB.Read("number", C_SkillInfo.GetNumSkillLines) == 0 then return true end
	return HB.SkillRank(line) ~= 0
end

-- "ready": in reach; "locked": in reach but refused; "far": out of reach, or the game
-- does not say
-- blizzard: interact-glow
local function stateOf(unit, blocked)
	if HB.Read("boolean", UnitIsInInteractRange, unit) ~= true then return "far" end
	return blocked and "locked" or "ready"
end

-- the soft-interact object's token and its plate: the soft token itself when the game
-- gives its plate, else the shown plate whose unit it is
local platesShown = {}   -- nameplate tokens the game shows now
-- blizzard: interact-glow
local function target()
	local plate = HB.Call(C_NamePlate.GetNamePlateForUnit, "softinteract")
	if plate and HB.Call(UnitIsGameObject, "softinteract") == true then return "softinteract", plate end
	for token in pairs(platesShown) do
		if HB.Call(UnitIsUnit, token, "softinteract") == true and HB.Call(UnitIsGameObject, token) == true then
			return token, HB.Call(C_NamePlate.GetNamePlateForUnit, token)
		end
	end
end

-- ---------------------------------------------------------------- the glow
local MEDIA = "Interface\\AddOns\\HaploBox\\Media\\Glow\\"
local FALLBACK = "Interface\\Cooldown\\star4"
local APPEAR_TIME, BLEND_TIME, FLASH_TIME = 0.45, 0.30, 0.65
local STATE_DELAY, LOCK_DELAY = 0.15, 0.60   -- a state shows once it held this long (no flicker at the edge of reach)
local POLL = 0.12   -- reach has no event: the shown glow reads it this often
local TWO_PI = 2 * math.pi

local glow = {}   -- frame, effect, anchor, kind, state and the animation's values
local evaluate

local function approach(value, goal, step)
	if value < goal then return math.min(value + step, goal) end
	return math.max(value - step, goal)
end

local function ease(t) return t * t * (3 - 2 * t) end

local function newLayer(effect, file, drawLayer, subLevel, blend)
	local t = glow.frame:CreateTexture(nil, drawLayer, nil, subLevel)
	if t:SetTexture(MEDIA .. file .. ".tga") == false then
		t:SetTexture(FALLBACK)
		effect.missing = true
	end
	t:SetBlendMode(blend or "ADD")
	t:SetPoint("CENTER")
	t:SetVertexColor(1, 1, 1, 0)
	HB.Style.Unsnapped(t)
	effect.layers[#effect.layers + 1] = t
	return t
end

local function build(effect)
	effect.fx, effect.layers = { waves = {} }, {}
	local function layer(...) return newLayer(effect, ...) end
	effect.Build(effect.fx, layer)
	if effect.wave then
		for i = 1, 2 do effect.fx.waves[i] = { texture = layer(effect.wave, "BORDER") } end
	end
end

-- the chosen effect, built on first use; the fallback when its images are missing
local function useEffect()
	local effect = FX.EFFECTS[HB.db.glowEffect] or FX.EFFECTS.aura
	if not effect.fx then build(effect) end
	if effect.missing then
		effect = FX.EFFECTS.fallback
		if not effect.fx then build(effect) end
	end
	if effect ~= glow.effect then
		if glow.effect then for _, t in ipairs(glow.effect.layers) do t:Hide() end end
		for _, t in ipairs(effect.layers) do t:Show() end
		for _, wave in ipairs(effect.fx.waves) do
			wave.age = nil
			Tint(wave.texture, 1, 1, 1, 0)
		end
		glow.effect = effect
	end
	return effect
end

-- a ring that widens and fades, or closes in on the glow
local function startWave(from, to, duration, peak, inward)
	local chosen
	for _, wave in ipairs(glow.effect.fx.waves) do
		if not wave.age then chosen = wave break end
		if not chosen or wave.age > chosen.age then chosen = wave end
	end
	if not chosen then return end
	chosen.age, chosen.from, chosen.to, chosen.duration, chosen.peak, chosen.inward = 0, from, to, duration, peak, inward
end

local function setState(state)
	if state == glow.state then return end
	if state == "ready" then
		glow.flash = 1
		startWave(1.50, 1.00, 0.35, 0.9, true)
	end
	glow.state = state
end

local c = {}   -- what the effect gets each frame
local sincePoll = 0

local function animate(frame, elapsed)
	elapsed = math.min(elapsed or 0, 0.1)
	sincePoll = sincePoll + elapsed
	if sincePoll >= POLL then
		sincePoll = 0
		evaluate()
		if not frame:IsShown() then return end
	end
	local effect = useEffect()
	local fx = effect.fx
	glow.appear = approach(glow.appear, 1, elapsed / APPEAR_TIME)
	glow.ready = approach(glow.ready, glow.state == "ready" and 1 or 0, elapsed / BLEND_TIME)
	glow.locked = approach(glow.locked, glow.state == "locked" and 1 or 0, elapsed / BLEND_TIME)
	glow.flash = math.max(glow.flash - elapsed / FLASH_TIME, 0)
	local ready, locked = ease(glow.ready), ease(glow.locked)
	glow.phase = glow.phase + elapsed * TWO_PI / Lerp(3.4, 1.7, ready)
	glow.spin = glow.spin - elapsed * Lerp(0.55, 1.6, ready) * (1 - 0.7 * locked)

	c.frame, c.elapsed, c.size = frame, elapsed, HB.db.glowSize
	c.arrive = 1 - (1 - glow.appear) ^ 3
	c.alpha = c.arrive * HB.db.glowBrightness / 100 * (1 - 0.5 * locked)
	c.ready, c.locked, c.flash, c.phase, c.spin = ready, locked, glow.flash * glow.flash, glow.phase, glow.spin
	c.breath = 0.5 + 0.5 * math.sin(glow.phase)
	c.twinkle = 0.5 + 0.5 * math.sin(glow.phase * 2.3 + 1.3)
	-- greyed while refused; fine lines and spark cores lean to white
	local color = COLOR[glow.kind]
	local r, g, b = Lerp(color[1], 0.62, 0.75 * locked), Lerp(color[2], 0.62, 0.75 * locked), Lerp(color[3], 0.62, 0.75 * locked)
	c.r, c.g, c.b = r, g, b
	c.hr, c.hg, c.hb = Lerp(r, 1, 0.55), Lerp(g, 1, 0.55), Lerp(b, 1, 0.55)
	c.wr, c.wg, c.wb = Lerp(r, 1, 0.75), Lerp(g, 1, 0.75), Lerp(b, 1, 0.75)
	effect.Update(fx, c)

	-- a regular ping outward, silent while refused
	glow.nextPing = glow.nextPing - elapsed
	if glow.nextPing <= 0 then
		glow.nextPing = Lerp(2.4, 3.8, ready)
		if glow.state ~= "locked" and effect.ping ~= false then startWave(0.55, 1.45, 1.0, 0.55) end
	end
	local base, flat, gain = fx.waveSize or c.size, effect.flat or 1, c.alpha * (effect.waveGain or 1)
	for _, wave in ipairs(fx.waves) do
		if wave.age then
			wave.age = wave.age + elapsed
			local progress = wave.age / wave.duration
			if progress >= 1 then
				wave.age = nil
				Tint(wave.texture, 1, 1, 1, 0)
			else
				local fade = wave.inward and math.sin(math.pi * progress ^ 1.5) or (1 - progress) ^ 1.5
				local width = base * Lerp(wave.from, wave.to, 1 - (1 - progress) ^ 2)
				Sized(wave.texture, width, width * flat)
				if fx.waveY then Place(wave.texture, frame, 0, fx.waveY) end
				if fx.waveAngle then wave.texture:SetRotation(fx.waveAngle) end
				Tint(wave.texture, c.hr, c.hg, c.hb, gain * wave.peak * fade)
			end
		end
	end
end

local function release()
	if not glow.anchor then return end
	glow.frame:Hide()
	glow.frame:ClearAllPoints()
	glow.anchor, glow.kind, glow.state = nil, nil, nil
end

local function attach(plate, kind, state)
	local frame = glow.frame
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", plate, "CENTER", 0, HB.db.glowHeight)
	glow.anchor, glow.kind, glow.state, glow.pending = plate, kind, state, nil
	glow.ready, glow.locked = state == "ready" and 1 or 0, state == "locked" and 1 or 0
	glow.appear, glow.flash, glow.phase, glow.nextPing = 0, 0, 0, 1.6
	glow.spin = math.random() * TWO_PI
	for _, wave in ipairs(useEffect().fx.waves) do
		wave.age = nil
		Tint(wave.texture, 1, 1, 1, 0)
	end
	startWave(0.50, 1.50, 0.9, 0.8)
	sincePoll = 0
	frame:Show()
end

local function proposeState(state)
	if state == glow.state then glow.pending = nil return end
	local now = GetTime()
	if glow.pending ~= state then
		glow.pending, glow.pendingSince = state, now
	elseif now - glow.pendingSince >= (state == "locked" and LOCK_DELAY or STATE_DELAY) then
		glow.pending = nil
		setState(state)
	end
end

function evaluate()
	if not glow.frame then return end
	local unit, plate = target()
	local kind, blocked
	if unit then kind, blocked = classify(unit) end
	if not (kind and kindOn(kind) and (trained(kind) or not HB.db.glowSkipUntrained)
		and plate and HB.Skins.AnchorSafe(plate)) then
		release()
		return
	end
	local state = stateOf(unit, blocked)
	if glow.anchor ~= plate or glow.kind ~= kind then
		release()
		attach(plate, kind, state)
	else
		proposeState(state)
	end
end

local function create()
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(1, 1)
	frame:SetFrameStrata("BACKGROUND")
	frame:Hide()
	frame:SetScript("OnUpdate", animate)
	glow.frame = frame
	probe = frame:CreateTexture()
	probe:Hide()
	cursorFiles()
end

function HB.Test.InteractGlow() return glow end

function M:OnEnable()
	create()
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if switching or not key:match("^glow") then return end
		if key == "glowRange" then holdCVars() end
		release()
		evaluate()
	end)
	self:RegisterCallback("ProfileChanged", function()
		holdCVars()
		release()
		evaluate()
	end)
	-- blizzard: interact-glow
	self:RegisterEvent("NAME_PLATE_UNIT_ADDED", function(token)
		platesShown[token] = true
		evaluate()
	end)
	self:RegisterEvent("NAME_PLATE_UNIT_REMOVED", function(token)
		platesShown[token] = nil
		evaluate()
	end)
	self:RegisterEvent("PLAYER_SOFT_INTERACT_CHANGED", evaluate)
	self:RegisterEvent("LOOT_READY", learnContainer)
	HB.QuestTargets.Use(function()
		readQuests()
		evaluate()
	end)
	-- after the game's own setup of these CVars at VARIABLES_LOADED
	self:RegisterEvent("PLAYER_LOGIN", holdCVars)
	-- an input mode change hands the gamepad's CVars to the game's own transition; held
	-- again on the next frame, after its handlers
	self:RegisterEvent("PLAYER_LOGOUT", giveBackCVars)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function()
		if holdAfterCombat then
			holdAfterCombat = false
			holdCVars()
		end
	end)
	self:RegisterEvent("INPUT_DEVICE_INTERFACE_TRANSITION", function()
		for name in pairs(GAMEPAD) do held[name] = nil end
		C_Timer.After(0, holdCVars)
	end)
end
