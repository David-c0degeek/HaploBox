-- Professions: what a profession window shows, kept per character for the profession
-- guides: the toon's skill and, per recipe, its colour (difficulty), the level it turns grey
-- at, whether it is learned and how many points it gives. The game lists only what its window
-- shows (a search or a filter shows less), so each read adds to what was seen before and
-- never removes a recipe; each recipe keeps the skill and time it was last seen at.
-- /hb profdump prints a summary per profession.
local HB = HaploBox

local M = HB.NewModule("professions", {
	title = "Professions",
	help = "Keeps what each profession window shows (recipes, their colours and your skill) for the profession guides. /hb profdump sums it up.",
	default = false,
	home = "trainers",
})

local COLOURS = { [0] = "orange", [1] = "yellow", [2] = "green", [3] = "grey" }

local session = 0   -- grows when a profession window opens or closes
local open = false

local function number(v) return type(v) == "number" and v == v and v > -math.huge and v < math.huge end

local function records()
	if type(HaploBoxCharDB.profRecords) ~= "table" then HaploBoxCharDB.profRecords = {} end
	return HaploBoxCharDB.profRecords
end

-- the profession the window shows: its ID, name, skill and highest skill; nil when unreadable
-- blizzard: tradeskill-records
local function shown()
	if not C_TradeSkillUI then return nil end
	local ok, info = HB.PCall(C_TradeSkillUI.GetBaseProfessionInfo)
	info = ok and HB.Readable(info, "table")
	if not info then return nil end
	local p = {
		id = HB.ReadField(info, "professionID", "number"), name = HB.ReadField(info, "professionName", "string"),
		skill = HB.ReadField(info, "skillLevel", "number"), max = HB.ReadField(info, "maxSkillLevel", "number"),
	}
	if p.id and p.id > 0 and p.name and p.skill then return p end
end

-- one recipe as kept: { name, d (0-3, nil when unknown), grey, learned, ups, skill, at }; nil
-- when even its name cannot be read
-- blizzard: tradeskill-records
local function recipe(id, p, now)
	local ok, info = HB.PCall(C_TradeSkillUI.GetRecipeInfo, id)
	info = ok and HB.Readable(info, "table")
	local name = info and HB.ReadField(info, "name", "string")
	if not name then return nil end
	return { name = name, d = HB.ReadField(info, "relativeDifficulty", "number"),
		grey = HB.ReadField(info, "maxTrivialLevel", "number"), learned = HB.ReadField(info, "learned", "boolean"),
		ups = HB.ReadField(info, "numSkillUps", "number"), skill = p.skill, at = now }
end

-- reads the window, when it is still the one the read was asked for and shows the same
-- profession; an unreadable list adds nothing
-- blizzard: tradeskill-records
local function record(asked, profession)
	if not (M.enabled and open and session == asked) or InCombatLockdown() then return end
	if HB.Read("boolean", C_TradeSkillUI.IsNPCCrafting) ~= false then return end
	local p = shown()
	if not (p and p.id == profession) then return end
	local ok, ids = HB.PCall(C_TradeSkillUI.GetFilteredRecipeIDs)
	ids = ok and HB.Readable(ids, "table")
	if not ids then return end
	local all = records()
	local r = type(all[p.id]) == "table" and all[p.id] or {}
	if type(r.recipes) ~= "table" then r.recipes = {} end
	local now = GetServerTime()
	r.name, r.skill, r.max, r.at = p.name, p.skill, p.max, now
	for _, id in ipairs(ids) do
		id = HB.Readable(id, "number")
		local seen = id and recipe(id, p, now)
		if seen then r.recipes[id] = seen end
	end
	all[p.id] = r
	HB.Notify("ProfessionRecordsChanged")
end

-- What this character's profession window last showed of a recipe, damaged fields left out:
-- { d (0-3, 3 grey), skill (the toon's then), grey, ups }; nil when never seen
function HB.ProfessionRecord(line, spell)
	local all = HaploBoxCharDB.profRecords
	local list = type(all) == "table" and type(all[line]) == "table" and all[line].recipes
	local c = type(list) == "table" and list[spell]
	if not (type(c) == "table" and number(c.skill)) then return nil end
	return { d = c.d, skill = c.skill, grey = number(c.grey) and c.grey > 0 and c.grey or nil, ups = number(c.ups) and c.ups or nil }
end

-- one read a frame, bound to this window and the profession of its latest change (read
-- again then: a profession shown without a change of its own is not read)
local scheduled, wanted
local function changed()
	if not open then return end
	local p = shown()
	if not p then return end
	wanted = p.id
	if scheduled == session then return end
	local asked = session
	scheduled = asked
	C_Timer.After(0, function()
		if scheduled == asked then scheduled = nil end
		record(asked, wanted)
	end)
end

-- a recorded profession as one line, nil when the record is damaged. Each recipe counts as
-- last seen, maybe at another skill (a filter shows some recipes only now and then).
local function summary(r)
	if not (type(r) == "table" and type(r.name) == "string" and number(r.skill) and number(r.at)
		and (r.max == nil or number(r.max)) and type(r.recipes) == "table") then return nil end
	local learned, unlearned, coloured, unsure, by = 0, 0, 0, 0, {}
	for _, c in pairs(r.recipes) do
		if type(c) == "table" then
			local colour = COLOURS[c.d]
			if c.learned == true then
				learned = learned + 1
				by[colour or "unknown"] = (by[colour or "unknown"] or 0) + 1
			elseif c.learned == false then
				unlearned = unlearned + 1
				if colour then coloured = coloured + 1 end
			else
				unsure = unsure + 1
			end
		end
	end
	local parts = {}
	for _, colour in ipairs({ "orange", "yellow", "green", "grey", "unknown" }) do
		if by[colour] then parts[#parts + 1] = by[colour] .. " " .. colour end
	end
	return ("%s %d/%s (seen %s): %d learned%s; %d not learned, %d of them with a colour%s; colours as last seen"):format(
		r.name, r.skill, r.max and tostring(r.max) or "?", HB.Training.Ago(r.at), learned,
		#parts > 0 and (": " .. table.concat(parts, ", ")) or "", unlearned, coloured,
		unsure > 0 and ("; " .. unsure .. " not known whether learned") or "")
end

local function dump()
	local any = false
	for _, r in pairs(records()) do
		local line = summary(r)
		if line then
			any = true
			HB.print(line)
		end
	end
	if not any then HB.print("profdump: no profession window seen yet on this character; open each one once") end
end

HB.Test.ProfRecords = records

function M:OnEnable()
	self:RegisterEvent("TRADE_SKILL_SHOW", function()
		session, open = session + 1, true
		changed()
	end)
	self:RegisterEvent("TRADE_SKILL_LIST_UPDATE", changed)
	self:RegisterEvent("TRADE_SKILL_CLOSE", function() session, open = session + 1, false end)
	self:RegisterSlash("profdump", dump, "- what this character's profession windows showed, per profession")
end
