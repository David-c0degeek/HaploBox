-- Pets: hunter pet happiness and missing pets (hunters and warlocks), on the team
-- frame and as messages for the leader. Only a character can read its own pet, so
-- each toon adds its pet state to the stats it already sends (Core.lua, the "pet"
-- field). Display and messages only: nothing here summons, feeds or casts.
local HB = HaploBox
local secret = HB.secret

local M = HB.NewModule("pets", {
	title = "Pets",
	defaults = {
		teamShowPets = true,  -- team frame: hunter pet happiness, and a mark for a missing or dead pet
		petAlert = true,      -- leader: message when a pet gets hungry, unhappy, dies or is missing
	},
	options = {
		frame = {
			{ "teamShowPets", "toggle", "Hunter pet happiness, and missing pets (hunters and warlocks)",
				help = "A face by the health of each hunter: green happy, yellow content (feed it), red unhappy. A red pet icon for a hunter or warlock with no pet or a dead one. Not on Mini Heal tiles." },
		},
		group = {
			{ "petAlert", "toggle", "Tell me when a pet gets hungry, unhappy, dies or is missing", who = "leader",
				help = "When a hunter's pet drops to content or unhappy, and when a pet dies or is gone. When a fight starts, once more for each member in the group still without a pet." },
		},
	},
})

-- The pet state a toon sends:
--   1, 2, 3  hunter pet unhappy, content, happy
--   4        a pet is out (a demon, or a hunter pet whose happiness is unknown)
--   0        no pet, though this character should have one
--   5        the pet is dead
--   nil      not a pet class, the pet spell not learned yet, a warlock who sacrificed
--            the demon on purpose, or nothing can be read
local NONE, OUT, DEAD = 0, 4, 5
local CALL_PET, SUMMON_IMP = 883, 688
-- Demonic Sacrifice buffs: the warlock gave up the demon for them
local SACRIFICE = { [18789] = true, [18790] = true, [18791] = true, [18792] = true, [35701] = true }

local function safe(fn, ...)
	if not fn then return nil end
	local ok, a, b = pcall(fn, ...)
	if ok and not secret(a) then return a, b end
end

local function knows(id)
	return safe(IsPlayerSpell, id) == true or safe(IsSpellKnown, id) == true
end

-- true when a sacrifice buff is on, false when every buff was read and none is one;
-- nil when that cannot be told (the buffs or a spell ID unreadable, or more buffs
-- than the scan reads)
local function spellIdOf(a)
	local ok, id = pcall(function() return a.spellId end)
	if ok and type(id) == "number" and not secret(id) then return id end
end
local function sacrificed()
	local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
	if not get then return nil end
	local unsure = false
	for i = 1, 40 do
		local ok, a = pcall(get, "player", i, "HELPFUL")
		if not ok or secret(a) then return nil end
		if a == nil then
			if unsure then return nil end
			return false
		end
		local id = type(a) == "table" and spellIdOf(a)
		if not id then unsure = true elseif SACRIFICE[id] then return true end
	end
	return nil
end

local function happiness()
	local get = (C_PetInfo and C_PetInfo.GetPetHappiness) or GetPetHappiness
	local h = safe(get)
	if type(h) == "number" and h >= 1 and h <= 3 and h == math.floor(h) then return h end
end

local function myClass()
	local ok, _, class = pcall(UnitClass, "player")
	return ok and type(class) == "string" and not secret(class) and class or nil
end

local function petState()
	local class = myClass()
	if class == "HUNTER" then
		if not knows(CALL_PET) then return nil end
	elseif class == "WARLOCK" then
		if not knows(SUMMON_IMP) then return nil end
	else
		return nil
	end
	local ok, exists = pcall(UnitExists, "pet")
	if not ok or secret(exists) then return nil end
	if not exists then
		if class == "WARLOCK" and sacrificed() ~= false then return nil end
		return NONE
	end
	if safe(UnitIsDead or UnitIsDeadOrGhost, "pet") == true then return DEAD end
	if class == "HUNTER" then return happiness() or OUT end
	return OUT
end
HB.PetState = nil  -- set while the module runs; Core leaves the field empty without it

-- the state last read for the stats; the events below fire often, so the stats are
-- read again only when the state differs from it
local lastState
local function readState()
	lastState = petState()
	return lastState
end
local function recheck()
	if petState() == lastState then return end
	if HB.RecheckStats then HB.RecheckStats() end
end

-- ---------------------------------------------------------------- team frame
local ATLAS = { "UI-PetMad", "UI-PetNeutral", "UI-PetHappiness" }
-- the older texture, in case an atlas is missing: unhappy, content, happy
local FACE_TEXTURE = "Interface\\PetPaperDollFrame\\UI-PetHappiness"
local FACE_COORDS = { { 0.375, 0.5625, 0, 0.359375 }, { 0.1875, 0.375, 0, 0.359375 }, { 0, 0.1875, 0, 0.359375 } }
local PET_ICON = {
	HUNTER = "Interface\\Icons\\Ability_Hunter_BeastCall",
	WARLOCK = "Interface\\Icons\\Spell_Shadow_SummonImp",
}

local function classOf(name)
	local cache = HB.db.classCache
	return cache and cache[HB.Norm(name)]
end

local function setFace(ic, v)
	if ic.SetDesaturated then ic:SetDesaturated(false) end
	ic:SetVertexColor(1, 1, 1)
	ic:SetTexCoord(0, 1, 0, 1)
	local ok, res = false, nil
	if ic.SetAtlas then ok, res = pcall(ic.SetAtlas, ic, ATLAS[v]) end
	if not ok or res == false then
		ic:SetTexture(FACE_TEXTURE)
		ic:SetTexCoord(unpack(FACE_COORDS[v]))
	end
end

local function setMissing(ic, class)
	ic:SetTexture(PET_ICON[class] or PET_ICON.HUNTER)
	ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	if ic.SetDesaturated then ic:SetDesaturated(true) end
	ic:SetVertexColor(1, 0.3, 0.3)
end

local function update(r)
	local ic = r.petIcon
	if not ic then return end
	local s = not r.stale and r.name and HB.stats and HB.stats[HB.Norm(r.name)]
	local v = M.enabled and HB.db.teamShowPets and HB.AppliedView() ~= "mini" and s and s.pet
	if not v or v == OUT then
		r.petShown = nil
		ic:Hide()
		return
	end
	if v >= 1 and v <= 3 then setFace(ic, v) else setMissing(ic, classOf(r.name)) end
	r.petShown = v
	ic:Show()
end

local function create(r)
	local ic = r.health:CreateTexture(nil, "OVERLAY")
	ic:SetSize(12, 12)
	ic:SetPoint("RIGHT", r.pctText, "LEFT", -3, 0)
	ic:Hide()
	r.petIcon = ic
end

local function clear(r)
	r.petShown = nil
	if r.petIcon then r.petIcon:Hide() end
end

-- ---------------------------------------------------------------- leader messages
local reminded = {}  -- members already reminded at a pull, until they have a pet again

local function say(text, color)
	HB.print(color .. text .. "|r")
	HB.PlaySound("petAlert")
end

local function hasPet(v) return v ~= nil and v >= 1 and v <= OUT end
local function missing(v) return v == NONE or v == DEAD end

-- Only on a change between two known states; the first state heard never warns.
local function onStatsChanged(name, s, old)
	local key = HB.Norm(name)
	for _, r in ipairs(HB.ShownRows and HB.ShownRows() or {}) do
		if HB.Norm(r.name) == key then update(r) end
	end
	local now, was = s and s.pet, old and old.pet
	if hasPet(now) then reminded[key] = nil end
	if not (HB.db.petAlert and HB.IAmLeader()) or now == nil or was == nil or now == was then return end
	local who = HB.ShortName(name)
	if now == 2 and was == 3 then
		say(who .. "'s pet is content: feed it", "|cffffaa33")
	elseif now == 1 and (was == 2 or was == 3) then
		say(who .. "'s pet is unhappy", "|cffff4444")
	elseif missing(now) and hasPet(was) then
		say(who .. (now == DEAD and ": pet is dead" or ": no pet"), "|cffff4444")
	end
end

-- the team members in my group now and online, me included
local function onlineMembers()
	local out, seen = {}, {}
	local function add(u)
		if not UnitExists(u) or safe(UnitIsConnected, u) == false then return end
		local n = HB.UnitIdent(u)
		local key = type(n) == "string" and not secret(n) and HB.Norm(n)
		if key and not seen[key] and HB.IsTeamName(n) then
			seen[key] = true
			out[#out + 1] = n
		end
	end
	add("player")
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do add("raid" .. i) end
	elseif IsInGroup() then
		for i = 1, 4 do add("party" .. i) end
	end
	return out
end

-- a fight starts: once for each member still without a pet
local function onPull()
	if not (HB.db.petAlert and HB.IAmLeader()) then return end
	local any = false
	for _, n in ipairs(onlineMembers()) do
		local key = HB.Norm(n)
		local s = HB.stats and HB.stats[key]
		if s and missing(s.pet) and not reminded[key] then
			reminded[key] = true
			HB.print("|cffffaa33" .. HB.ShortName(n) .. (s.pet == DEAD and "'s pet is dead|r" or " has no pet|r"))
			any = true
		end
	end
	if any then HB.PlaySound("petAlert") end
end

function M:OnEnable()
	HB.PetState = readState
	self:RegisterEvent("UNIT_PET", function(unit) if unit == "player" then recheck() end end)
	self:RegisterEvent("UNIT_HAPPINESS", recheck)
	self:RegisterEvent("PET_UI_UPDATE", recheck)
	self:RegisterEvent("SPELLS_CHANGED", recheck)
	self:RegisterEvent("UNIT_AURA", function(unit) if unit == "player" then recheck() end end)
	for _, e in ipairs({ "UNIT_HEALTH", "UNIT_FLAGS" }) do
		self:RegisterEvent(e, function(unit) if unit == "pet" then recheck() end end)
	end
	self:RegisterEvent("PLAYER_REGEN_DISABLED", onPull)
	self:RegisterCallback("StatsChanged", onStatsChanged)
	table.insert(HB.RowHooks.create, create)
	table.insert(HB.RowHooks.refresh, update)
	table.insert(HB.RowHooks.clear, clear)
end
