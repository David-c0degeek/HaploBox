-- Training data. Class spells: the trainer tables in Training/ (from What's Training,
-- MIT) register here, one per class, before this file's readers are used. Profession
-- trainers: what each one offers is recorded per toon while its window is open (the
-- game lists a trainer's services only then): the last complete list, and a newer
-- partial one (a service type filter off, or a value the game hid) beside it, so a
-- partial look never erases what a complete one saw.
local HB = HaploBox

local M = HB.NewModule("training", {
	title = "Training",
	help = "What this character can train: class spells now and at the next levels, and recipes its profession trainers offered. /hb training lists them.",
	defaults = {
		trainingNotice = true,   -- a chat line on level up: spells to learn now and their cost
		trainingTab = true,      -- the Training tab on the spellbook (TrainingTab.lua)
		trainingRanks = true,    -- after training, offer the new spell ranks for the action bars (TrainingRanks.lua)
	},
	options = {
		vendor = {
			{ "trainingNotice", "toggle", "Say on level up how many class spells I can train, and their cost" },
			{ "trainingTab", "toggle", "Training tab on the spellbook", help = "A tab beside the spellbook opens the class spells and recipes you can train, with their cost." },
			{ "trainingRanks", "toggle", "After training, offer new spell ranks for the action bars",
				help = "When you close a trainer, a window lists the action bar spells you now know a higher rank of. Update puts the higher rank on the ones switched on; a rank switched off stays and is not offered again. /hb training ranks opens it at any time." },
		},
	},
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
			if (s.faction == nil or s.faction == faction) and (s.race == nil or s.race == race) then list[#list + 1] = CopyTable(s) end
		end
		out[level] = list
	end
	return out
end

-- ---------------------------------------------------------------- trainer visits
local FILTERS = { "available", "unavailable", "used" }
local recount   -- the team counts, worked out again (below)
local session = 0   -- grows when a trainer window opens or closes; 0 is never open
local open = false


local NPC_GUIDS = { Creature = true, Vehicle = true }

-- the GUID of the trainer we talk to and its NPC ID, or nil
local function trainer()
	local guid = HB.Read("string", UnitGUID, "npc")
	if not guid then return nil end
	local id = HB.NpcIDFromGUID(guid, NPC_GUIDS)
	if id then return guid, id end
end

local function tradeskills()
	local kind = HB.Read("number", C_Trainer and C_Trainer.GetTrainerType)
	return kind ~= nil and Enum and Enum.TrainerType and kind == Enum.TrainerType.Tradeskills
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
	local ok, name, kind, _, level, sub = HB.PCall(GetTrainerServiceInfo, i)
	local okC, cost = HB.PCall(GetTrainerServiceCost, i)
	local okS, skill, rank = HB.PCall(GetTrainerServiceSkillReq, i)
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
		local ok, on = HB.PCall(GetTrainerServiceTypeFilter, f)
		if not (ok and HB.Readable(on, "boolean")) then complete = false end
	end
	local services = {}
	local n = HB.Read("number", GetNumTrainerServices) or 0
	for i = 1, n do
		local s = service(i)
		if s then services[#services + 1] = s else complete = false end
	end
	if #services == 0 then complete = false end
	HaploBoxCharDB.trainers = HaploBoxCharDB.trainers or {}
	local t = HaploBoxCharDB.trainers[id] or {}
	t.name = HB.Read("string", UnitName, "npc") or t.name
	local seen = { at = GetServerTime(), services = services }
	if complete then
		t.full, t.latest = seen, nil
	else
		seen.partial = true
		t.latest = seen
	end
	HaploBoxCharDB.trainers[id] = t
	recount()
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

-- ---------------------------------------------------------------- this toon
local SOON = 2   -- levels ahead listed as coming
HB.Training.SOON = SOON

-- known: in the spellbook, or a later rank of the same ability is (ranks that replace
-- each other: the class table's overriddenGroups)
local function knownIn(groups)
	local byId = {}
	for _, g in ipairs(groups or {}) do
		for _, id in ipairs(g) do byId[id] = g end
	end
	return function(id)
		if HB.SpellKnown(id, "book") then return true end
		local g = byId[id]
		if not g then return false end
		local at
		for i, other in ipairs(g) do
			if other == id then at = i end
			if at and i > at and HB.SpellKnown(other, "book") then return true end
		end
		return false
	end
end

local function spellRow(s)
	return { id = s.id, cost = s.cost, name = HB.SpellName(s.id) or ("spell " .. s.id),
		rank = HB.Read("string", C_Spell and C_Spell.GetSpellSubtext, s.id) }
end

-- This toon's class spells: { level, now = { spells, cost }, soon = { [level] = spells },
-- talent = spells up to the next two levels that need a talent first (never in now or
-- soon), missing = spells whose earlier rank is not known }; nil when the class, faction, race or level cannot be read. level: the
-- character's level when the caller knows it better than UnitLevel (on level up).
function HB.Training.Mine(atLevel)
	local _, class = UnitClass("player")
	local faction = UnitFactionGroup("player")
	local _, _, race = UnitRace("player")
	local level = HB.Readable(atLevel, "number") or HB.Readable(UnitLevel("player"), "number")
	class, faction, race = HB.Readable(class, "string"), HB.Readable(faction, "string"), HB.Readable(race, "number")
	local byLevel = class and faction and race and level and HB.Training.Spells(class, faction, race)
	if not byLevel then return nil end
	local known = knownIn(classes[class].overriddenGroups)
	local out = { level = level, now = { spells = {}, cost = 0 }, soon = {}, talent = {}, missing = {} }
	local levels = {}
	for l in pairs(byLevel) do levels[#levels + 1] = l end
	table.sort(levels)
	for _, l in ipairs(levels) do
		for _, s in ipairs(byLevel[l]) do
			if not known(s.id) then
				if s.requiredTalentId and not HB.SpellKnown(s.requiredTalentId, "book") then
					if l <= level + SOON then out.talent[#out.talent + 1] = spellRow(s) end
				elseif l > level then
					if l <= level + SOON then
						out.soon[l] = out.soon[l] or {}
						table.insert(out.soon[l], spellRow(s))
					end
				else
					local ready = true
					for _, req in ipairs(s.requiredIds or {}) do ready = ready and known(req) end
					if ready then
						table.insert(out.now.spells, spellRow(s))
						out.now.cost = out.now.cost + (s.cost or 0)
					else
						out.missing[#out.missing + 1] = spellRow(s)
					end
				end
			end
		end
	end
	return out
end

local KIND_RANK = { used = 3, unavailable = 2, available = 1 }   -- at the same second, used wins

-- The profession trainers this toon has seen: { [npcID] = { name, full = { at, services },
-- latest = { at, services, partial } } }; full is the last complete list, latest a newer
-- partial one.
local function trainers() return HaploBoxCharDB.trainers or {} end

-- Recipes from the profession trainers this toon has seen, each service decided by its
-- newest sighting (at the same second: used over unavailable over available): { now =
-- { { name, skill, cost, trainer, at } }, later = { ... }, cost }.
-- "now" is what a trainer last listed as available: seen, not confirmed live.
function HB.Training.Recipes()
	local newest = {}
	for _, t in pairs(trainers()) do
		for _, key in ipairs({ "full", "latest" }) do
			local seen = t[key]
			for _, s in ipairs(seen and seen.services or {}) do
				local id = (s.skill or "") .. "|" .. s.name .. "|" .. (s.sub or "")
				local old = newest[id]
				local newer = not old or seen.at > old.at
					or (seen.at == old.at and (KIND_RANK[s.kind] or 0) > (KIND_RANK[old.s.kind] or 0))
				if newer then newest[id] = { s = s, at = seen.at, trainer = t.name } end
			end
		end
	end
	local out = { now = {}, later = {}, cost = 0 }
	for _, o in pairs(newest) do
		local s = o.s
		local row = { name = s.name, skill = s.skill, cost = s.cost, trainer = o.trainer, at = o.at }
		if s.kind == "available" then
			out.now[#out.now + 1] = row
			out.cost = out.cost + s.cost
		elseif s.kind == "unavailable" then
			out.later[#out.later + 1] = row
		end
	end
	local function order(a, b)
		if (a.skill or "") ~= (b.skill or "") then return (a.skill or "") < (b.skill or "") end
		return a.name < b.name
	end
	table.sort(out.now, order)
	return out
end

-- for the team summary: class spells and recipes to learn now and their total cost
-- (level as for Mine)
-- the counts, and the lists they come from
local function summary(atLevel)
	local mine, recipes = HB.Training.Mine(atLevel), HB.Training.Recipes()
	return { spells = mine and #mine.now.spells or 0, recipes = #recipes.now,
		cost = (mine and mine.now.cost or 0) + recipes.cost, known = mine ~= nil }, mine, recipes
end

-- ---------------------------------------------------------------- the team
-- This toon's counts go to the leader in its stats (Core.lua S: tspells, trecipes, tcost),
-- worked out again only when spells, the level or a trainer list change.
local counts

-- quiet: at login the first stats send carries them anyway
function recount(level, quiet)
	local s, mine, recipes = summary(level)
	local old = counts
	counts = s.known and { s.spells, s.recipes, s.cost } or nil
	local same = (old and counts and old[1] == counts[1] and old[2] == counts[2] and old[3] == counts[3]) or old == counts
	if not same and not quiet and HB.RecheckStats then HB.RecheckStats() end
	-- the shown tab takes these lists rather than working them out again; at a level-up
	-- (level given) it reads its own, at the level the game reports
	if level then HB.Training.RedrawTab() else HB.Training.RedrawTab(mine, recipes) end
end

local function myCounts()
	if counts then return counts[1], counts[2], counts[3] end
end

-- "3 spells, 2 recipes, 1g 20s" from a toon's stats, or nil when not known
local function teamLine(s)
	if not (s and s.tspells and s.trecipes and s.tcost) then return nil end
	return s.tspells .. " spell" .. (s.tspells == 1 and "" or "s") .. ", " .. s.trecipes .. " recipe"
		.. (s.trecipes == 1 and "" or "s") .. ", " .. HB.FormatMoney(s.tcost)
end

-- a toon that left the group: its training counts are old news (rejoining, it shows
-- unknown until it sends fresh ones); its other stats stay for their own parts
local function forgetLeavers()
	local here = { [HB.Norm(HB.UnitIdent("player")) or ""] = true }
	for _, n in ipairs(HB.TeamMembersInGroup("any")) do here[HB.Norm(n)] = true end
	for key, s in pairs(HB.stats) do
		if not here[key] then s.tspells, s.trecipes, s.tcost = nil, nil, nil end
	end
end

-- the leader's tooltip of a teammate in the group
local function onUnitTooltip(tip)
	if not (M.enabled and tip == GameTooltip and tip.GetUnit and HB.IAmLeader()) then return end
	local ok, _, unit = pcall(tip.GetUnit, tip)
	unit = ok and HB.Readable(unit, "string")
	if not unit then return end
	local name = HB.Readable(HB.UnitIdent(unit), "string")
	local key = name and HB.Norm(name)
	local inGroup = false
	for _, n in ipairs(HB.TeamMembersInGroup("any")) do inGroup = inGroup or HB.Norm(n) == key end
	if not inGroup then return end
	local line = teamLine(HB.stats[key])
	if line then tip:AddLine("Training: " .. line, 0.8, 0.8, 0.8) end
end

function HB.Training.Ago(at)
	local days = math.floor((GetServerTime() - at) / 86400)
	return days <= 0 and "today" or days == 1 and "1 day ago" or (days .. " days ago")
end

local function spellText(s) return s.name .. (s.rank and (" (" .. s.rank .. ")") or "") .. " " .. HB.FormatMoney(s.cost) end

local function command(rest)
	if HB.Trim(rest or ""):lower() == "ranks" then HB.Training.ShowRanks() return end
	local mine = HB.Training.Mine()
	if not mine then
		HB.print("training: this class, faction, race or level cannot be read")
	elseif #mine.now.spells == 0 then
		HB.print("class spells: nothing to train now")
	else
		local parts = {}
		for _, s in ipairs(mine.now.spells) do parts[#parts + 1] = spellText(s) end
		HB.print("class spells now (" .. HB.FormatMoney(mine.now.cost) .. "): " .. table.concat(parts, ", "))
	end
	for l = (mine and mine.level or 0) + 1, (mine and mine.level or 0) + SOON do
		local list = mine and mine.soon[l]
		if list then
			local parts = {}
			for _, s in ipairs(list) do parts[#parts + 1] = spellText(s) end
			HB.print("at level " .. l .. ": " .. table.concat(parts, ", "))
		end
	end
	if mine and #mine.talent > 0 then HB.print(#mine.talent .. " more need a talent first") end
	if mine and #mine.missing > 0 then HB.print(#mine.missing .. " more need an earlier rank first") end
	local r = HB.Training.Recipes()
	for _, row in ipairs(r.now) do
		HB.print((row.skill or "recipe") .. ": " .. row.name .. " " .. HB.FormatMoney(row.cost)
			.. " (available at " .. (row.trainer or "a trainer") .. ", seen " .. HB.Training.Ago(row.at) .. ")")
	end
	if #r.later > 0 then HB.print(#r.later .. " recipes seen at trainers are not available yet") end
	if HB.IAmLeader() then
		for _, name in ipairs(HB.TeamMembersInGroup("any")) do
			HB.print(HB.ShortName(name) .. ": " .. (teamLine(HB.stats[HB.Norm(name)]) or "unknown"))
		end
	end
end

local function onLevelUp(level)
	recount(level)
	if not HB.db.trainingNotice then return end
	local mine = HB.Training.Mine(level)   -- the event's level: UnitLevel may lag behind it
	if not mine then return end
	local n = #mine.now.spells
	if n > 0 then
		HB.print("Training: " .. n .. " class spell" .. (n == 1 and "" or "s") .. " to learn now ("
			.. HB.FormatMoney(mine.now.cost) .. "). /hb training lists them.")
	end
end

function M:OnEnable()
	self:RegisterEvent("TRAINER_SHOW", function()
		session, open = session + 1, true
		changed()
	end)
	self:RegisterEvent("TRAINER_UPDATE", changed)
	self:RegisterEvent("TRAINER_CLOSED", function()
		session, open = session + 1, false
		HB.Training.OfferRanks()
	end)
	self:RegisterEvent("PLAYER_LEVEL_UP", onLevelUp)
	local recountSoon = HB.NextFrame(function() recount() end)
	for _, e in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB" }) do self:RegisterEvent(e, recountSoon) end
	self:RegisterEvent("GROUP_ROSTER_UPDATE", forgetLeavers)
	HB.TrainingCounts = myCounts
	recount(nil, true)
	local types = Enum and Enum.TooltipDataType
	if types and types.Unit and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
		TooltipDataProcessor.AddTooltipPostCall(types.Unit, onUnitTooltip)
	end
	self:RegisterSlash("training", command, "[ranks] - class spells and recipes this character can train; ranks: the action bar spells it knows a higher rank of")
	HB.Training.AttachTab()
	HB.Training.EnableRanks(self)
	self:RegisterEvent("ADDON_LOADED", function(name)
		if name == "Blizzard_PlayerSpells" then HB.Training.AttachTab() end
	end)
	self:RegisterCallback("SettingChanged", function(key)
		if key == "trainingTab" then HB.Training.AttachTab() end
	end)
end
