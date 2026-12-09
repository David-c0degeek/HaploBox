-- Training data. Class spells: the trainer tables in Training/ (from What's Training,
-- MIT) register here, one per class, before this file's readers are used. Profession
-- trainers: what each one offers is recorded per toon while its window is open (the
-- game lists a trainer's services only then): the last complete list, and a newer
-- partial one (a service type filter off, or a value the game hid) beside it, so a
-- partial look never erases what a complete one saw.
local HB = HaploBox

local M = HB.NewModule("training", {
	title = "Training",
	help = "Remembers what each profession trainer offers when you open it.",
})

local classes = {}

-- the table a class file fills (spellsByLevel, overriddenGroups)
function HB.TrainingClass(token)
	classes[token] = classes[token] or {}
	return classes[token]
end

HB.Training = {}

-- A class's trainer spells for a faction ("Alliance", "Horde") and race ID: { [level] =
-- { { id, cost, requiredIds, requiredTalentId }, ... } }, copies the caller may change;
-- nil for a class without a table.
function HB.Training.Spells(class, faction, race)
	local t = classes[class]
	if not (t and t.spellsByLevel) then return nil end
	local out = {}
	for level, spells in pairs(t.spellsByLevel) do
		local list = {}
		for _, s in ipairs(spells) do
			local races = s.races or (s.race and { s.race })
			local raceOk = not races or races[1] == race or races[2] == race
			if (s.faction == nil or s.faction == faction) and raceOk then list[#list + 1] = CopyTable(s) end
		end
		out[level] = list
	end
	return out
end

-- ---------------------------------------------------------------- trainer visits
local FILTERS = { "available", "unavailable", "used" }
local session = 0   -- grows when a trainer window opens or closes; 0 is never open
local open = false

local function safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	return pcall(fn, ...)
end

-- the GUID of the trainer we talk to and its NPC ID, or nil
local function trainer()
	local ok, guid = safe(UnitGUID, "npc")
	guid = ok and HB.Readable(guid, "string")
	if not guid then return nil end
	local kind, _, _, _, _, id = strsplit("-", guid)
	id = (kind == "Creature" or kind == "Vehicle") and tonumber(id)
	if id then return guid, id end
end

local function tradeskills()
	local ok, kind = safe(C_Trainer and C_Trainer.GetTrainerType)
	return ok and Enum and Enum.TrainerType and HB.Readable(kind, "number") == Enum.TrainerType.Tradeskills
end

-- an optional value: absent (nil) is fine; anything else must be readable and of the type
local function optional(v, kind)
	if HB.secret(v) then return nil, false end
	if v == nil then return nil, true end
	v = HB.Readable(v, kind)
	return v, v ~= nil
end

-- one service as { name, sub, kind, level, cost, skill, rank }, or nil when a part of it
-- cannot be read (a call that fails, or a value the game hides)
local function service(i)
	local ok, name, kind, _, level, sub = safe(GetTrainerServiceInfo, i)
	local okC, cost = safe(GetTrainerServiceCost, i)
	local okS, skill, rank = safe(GetTrainerServiceSkillReq, i)
	if not (ok and okC and okS) then return nil end
	local s = { name = HB.Readable(name, "string"), kind = HB.Readable(kind, "string"), cost = HB.Readable(cost, "number") }
	if not (s.name and s.kind and s.cost) then return nil end
	local fine = true
	for key, v in pairs({ level = { level, "number" }, sub = { sub, "string" }, skill = { skill, "string" }, rank = { rank, "number" } }) do
		local value, readable = optional(v[1], v[2])
		s[key] = value
		fine = fine and readable
	end
	return fine and s or nil
end

-- what the trainer of this window offers, when it is still the one (the same GUID) the
-- read was asked for
local function record(asked, guid, id)
	if not (M.enabled and open and session == asked and tradeskills() and trainer() == guid) then return end
	local complete = true
	for _, f in ipairs(FILTERS) do
		local ok, on = safe(GetTrainerServiceTypeFilter, f)
		if not (ok and HB.Readable(on, "boolean")) then complete = false end
	end
	local services = {}
	local ok, n = safe(GetNumTrainerServices)
	n = ok and HB.Readable(n, "number") or 0
	for i = 1, n do
		local s = service(i)
		if s then services[#services + 1] = s else complete = false end
	end
	if #services == 0 then complete = false end
	HaploBoxCharDB.trainers = HaploBoxCharDB.trainers or {}
	local t = HaploBoxCharDB.trainers[id] or {}
	local okN, name = safe(UnitName, "npc")
	t.name = okN and HB.Readable(name, "string") or t.name
	local seen = { at = GetServerTime(), services = services }
	if complete then
		t.full, t.latest = seen, nil
	else
		seen.partial = true
		t.latest = seen
	end
	HaploBoxCharDB.trainers[id] = t
end

-- one read per frame, bound to this window and this trainer
local scheduled
local function changed()
	if not open or scheduled == session then return end
	local asked = session
	local guid, id = trainer()
	if not guid then return end
	scheduled = asked
	C_Timer.After(0, function()
		if scheduled == asked then scheduled = nil end
		record(asked, guid, id)
	end)
end

-- The profession trainers this toon has seen: { [npcID] = { name, full = { at, services },
-- latest = { at, services, partial } } }; full is the last complete list, latest a newer
-- partial one.
function HB.Training.Trainers() return HaploBoxCharDB.trainers or {} end

function M:OnEnable()
	self:RegisterEvent("TRAINER_SHOW", function()
		session, open = session + 1, true
		changed()
	end)
	self:RegisterEvent("TRAINER_UPDATE", changed)
	self:RegisterEvent("TRAINER_CLOSED", function() session, open = session + 1, false end)
end
