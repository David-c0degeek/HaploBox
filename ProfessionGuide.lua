-- Profession guide: the way from a toon's skill in one of its professions to 300, as steps
-- for the guide (Guide.lua) when the player picks a profession there. It is worked out from
-- what the toon knows now, the recipes trainers and vendors teach (ProfessionRecipes.lua) and
-- what its profession windows showed (ProfessionRecords.lua). The skill at which a recipe
-- turns yellow or green is not known, so every count is an estimate: one point a craft unless
-- the game said more. A recipe that asks for reputation, favor, a quest or luck is used once
-- the toon knows it and never sent for. Nothing is made, bought or learned here.
local HB = HaploBox

local M = HB.NewModule("professionguide", {
	home = "quests",
	title = "Profession guide",
	help = "Steps to raise a profession to 300: what to make or gather, and when to visit a trainer. Pick a profession on the quest log's Guide page. Needs the Guides part. Counts are estimates.",
	default = false,
})

local P = {}
HB.ProfessionGuide = P

local TOP = 300
-- A new recipe is worth a visit once it is this far above the one being made: our own
-- spacing, so that not every recipe sends the toon to a trainer.
local WORTH = 25
local HERBALISM, MINING, SKINNING, FISHING = HB.GatherSkills.LINE.h, HB.GatherSkills.LINE.o, HB.GatherSkills.SKINNING, 356
-- the professions by the name the trainer pins use
local TRAINER = { [129] = "First Aid", [164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy", [HERBALISM] = "Herbalism",
	[185] = "Cooking", [MINING] = "Mining", [197] = "Tailoring", [202] = "Engineering", [333] = "Enchanting", [FISHING] = "Fishing",
	[SKINNING] = "Skinning" }
local MOST_NODES = 3   -- node names in one gathering step
-- The skill limit a trainer is taken to teach up to, by the first word of a title of two words
-- ("Expert Alchemist"). Estimates from the titles: nothing here says what a trainer teaches.
local GRADE = { Apprentice = 75, Journeyman = 150, Expert = 225, Artisan = 225, Master = 300 }

-- This toon's professions the guide knows, as the game lists them: { line, name, skill (without
-- bonuses), max }; nil when one cannot be read
-- blizzard: profession-guide
function P.Mine()
	local out = {}
	local listed = { pcall(GetProfessions) }
	if not listed[1] then return nil end
	for i = 2, 8 do   -- two primary professions and up to five others
		if listed[i] ~= nil then
			local ok, name, _, skill, max, _, _, line = pcall(GetProfessionInfo, listed[i])
			name, line = ok and HB.Readable(name, "string"), HB.Readable(line, "number")
			skill, max = HB.Readable(skill, "number"), HB.Readable(max, "number")
			if not (name and line and skill and max) then return nil end
			if HB.PROFESSIONS[line] then out[#out + 1] = { line = line, name = name, skill = skill, max = max } end
		end
	end
	return out
end

-- a profession's English name by its skill line
function P.Name(line) return TRAINER[line] end

-- Whether a pick's profession can be used: 0 (all of the toon's) or a skill line known here
function P.Valid(line) return M.enabled and (line == 0 or HB.PROFESSIONS[line] ~= nil) end

local function myFaction() return HB.Read("string", UnitFactionGroup, "player") end

-- ---------------------------------------------------------------- the recipes
-- A recipe on the way: { spell, skill, how ("trainer", "vendor", or nil once known), cost,
-- vendors, grey (the skill it turns grey at, when recorded), ups (points a craft, when recorded) }

-- the recipes this toon knows and those it can learn; nil when the game does not say which it knows
-- blizzard: profession-guide
local function recipes(line, skips)
	local data, side = HB.PROFESSIONS[line], myFaction()
	local known, learn, unread = {}, {}, false
	local function add(spell, skill, how, cost, vendors)
		if skips["craft:" .. spell] then return end
		local knows = HB.Read("boolean", C_SpellBook.IsSpellKnown, spell, Enum.SpellBookSpellBank.Player)
		if knows == nil then unread = true return end
		local seen = HB.ProfessionRecord(line, spell)
		local r = { spell = spell, skill = skill, how = how, cost = cost, vendors = vendors }
		if seen then
			r.grey = seen.d == 3 and math.min(seen.skill, seen.grey or seen.skill) or seen.grey
			r.ups = seen.ups and seen.ups > 1 and seen.ups or nil
		end
		if knows then
			r.how = nil
			known[#known + 1] = r
		elseif how then
			learn[#learn + 1] = r
		end
	end
	for i = 1, #data.trainer, 3 do add(data.trainer[i], data.trainer[i + 1], "trainer", data.trainer[i + 2]) end
	for _, v in ipairs(data.vendor) do add(v[1], v[2], v[side] and "vendor", nil, v[side]) end
	for i = 1, #data.other, 2 do add(data.other[i], data.other[i + 1]) end
	if unread then return nil end
	return known, learn
end

-- the recipe of a list needing the most skill that gives points at s, passing ok; the first on a tie
local function best(list, s, ok)
	local out
	for _, r in ipairs(list) do
		if r.skill <= s and not (r.grey and s >= r.grey) and (not out or r.skill > out.skill) and (not ok or ok(r)) then out = r end
	end
	return out
end

-- the recipe worth learning at s with cur being made (nil: none), from a trainer first
local function upgrade(learn, s, cur)
	local function worth(how)
		return function(r) return r.how == how and (not cur or r.skill >= cur.skill + WORTH) end
	end
	return best(learn, s, worth("trainer")) or best(learn, s, worth("vendor"))
end

-- ---------------------------------------------------------------- the steps

local function step(p, kind, id, text, more)
	local s = { kind = kind, id = kind .. ":" .. p.line .. ":" .. id, quests = {}, titles = { text }, places = {}, title = text,
		level = 0, profession = p.name, line = p.line }
	for k, v in pairs(more or {}) do s[k] = v end
	return s
end

-- the next rank past max: its row, nil at the last one
local function nextRank(line, max)
	for _, r in ipairs(HB.PROFESSIONS[line].ranks) do if r.cap > max then return r end end
end

local book   -- the last rank book named by its number, its name not loaded yet

-- a cost without its zero parts at the end: whole gold as gold, whole silver without copper
local function price(copper)
	copper = copper or 0
	return HB.FormatMoney(copper, nil, copper % 10000 == 0 and 1 or copper % 100 == 0 and 2 or 3)
end

-- a rank's step, for a toon of this level at skill of max on the way
local function rankStep(p, rank, level, skill, max)
	local what = p.name .. " up to " .. rank.cap
	local why = ("At %d of %d %s: this lifts the limit to %d"):format(skill, max, p.name, rank.cap)
	if level < rank.level then
		return step(p, "wait", "rank" .. rank.cap, ("Reach level %d to learn %s"):format(rank.level, what), { stop = true })
	end
	local side = myFaction()
	if rank.vendors or rank.quests then
		local list = (rank.vendors or rank.quests)[side]
		if not list then return step(p, "wait", "rank" .. rank.cap, "No known way to learn " .. what, { stop = true }) end
		if rank.vendors then
			local name = HB.ItemInfo(rank.item)
			if not name then book = rank.item end
			return step(p, "buy", "rank" .. rank.cap, ("Buy and read %s for %s"):format(name or "item " .. rank.item, what), { vendors = list, why = why })
		end
		return step(p, "train", "rank" .. rank.cap, ("Do the quest %s for %s"):format(HB.QuestTargets.Title(list[1]), what), { quest = list[1], why = why })
	end
	return step(p, "train", "rank" .. rank.cap, "Learn " .. what .. " (" .. price(rank.cost) .. ")", { trainer = rank.cap, why = why })
end

-- the way from the toon's skill to TOP for a crafting profession; none when its recipes cannot be read
local function crafting(p, level, skips, pause)
	local out = {}
	local known, learn = recipes(p.line, skips)
	if not known then return out end
	local s, max = p.skill, p.max
	while s < TOP do
		pause()
		local cur = best(known, s)
		local rank = nextRank(p.line, max)
		if rank and s >= rank.skill and (level >= rank.level or s >= max) then
			out[#out + 1] = rankStep(p, rank, level, s, max)
			if out[#out].stop then return out end
			max = rank.cap
			rank = nextRank(p.line, max)
		end
		local new = upgrade(learn, s, cur)
		if new then
			local name = HB.SpellName(new.spell) or ("recipe " .. new.spell)
			if new.how == "vendor" then
				out[#out + 1] = step(p, "buy", new.spell, "Buy the recipe " .. name, { vendors = new.vendors, spell = new.spell, skip = "craft:" .. new.spell })
			else
				out[#out + 1] = step(p, "train", new.spell, "Learn " .. name .. " (" .. price(new.cost) .. ")",
					{ trainer = new.skill + 1, spell = new.spell, skip = "craft:" .. new.spell })
			end
			known[#known + 1] = new
			cur = new
		end
		if not cur then
			out[#out + 1] = step(p, "wait", "none" .. s, "No recipe known here gives points at " .. s, { stop = true })
			return out
		end
		-- up to the cap, the next rank, the recipe's grey level or the next recipe worth learning
		-- or already known
		local to = math.min(max, TOP)
		if rank and rank.skill > s and level >= rank.level then to = math.min(to, rank.skill) end
		if cur.grey then to = math.min(to, cur.grey) end
		for _, r in ipairs(known) do
			if r.skill > s and r.skill < to and r.skill >= cur.skill + WORTH then to = r.skill end
		end
		for _, r in ipairs(learn) do
			local at = math.max(r.skill, s + 1)
			if at < to and r.skill >= cur.skill + WORTH and upgrade(learn, at, cur) == r then to = at end
		end
		if to <= s then return out end
		local crafts = math.ceil((to - s) / (cur.ups or 1))
		local name = HB.SpellName(cur.spell) or ("recipe " .. cur.spell)
		out[#out + 1] = step(p, "craft", cur.spell .. ":" .. to, ("Make %s to %d (about %d)"):format(name, to, crafts),
			{ spell = cur.spell, crafts = crafts, skip = "craft:" .. cur.spell })
		s = to
	end
	return out
end

-- the nodes of a kind that give points at skill s, the highest first
local function nodesAt(kind, s)
	local out = {}
	for name, n in pairs(HB.GatherSkills.NODES) do
		if n.kind == kind and #n == 4 and n[1] <= s and s < n[4] then out[#out + 1] = { name = name, need = n[1], late = s >= n[3] } end
	end
	table.sort(out, function(a, b)
		if a.late ~= b.late then return b.late end   -- those past their green step last
		if a.need ~= b.need then return a.need > b.need end
		return a.name < b.name
	end)
	while #out > MOST_NODES do table.remove(out) end
	return out
end

-- the way for a gathering profession: what to gather until its next change or rank
local function gathering(p, level, pause)
	local out = {}
	local kind = p.line == HERBALISM and "h" or p.line == MINING and "o" or nil
	local s, max = p.skill, p.max
	while s < TOP do
		pause()
		local rank = nextRank(p.line, max)
		if rank and s >= rank.skill and (level >= rank.level or s >= max) then
			out[#out + 1] = rankStep(p, rank, level, s, max)
			if out[#out].stop then return out end
			max = rank.cap
			rank = nextRank(p.line, max)
		end
		local to = math.min(max, TOP)
		if rank and rank.skill > s and level >= rank.level then to = math.min(to, rank.skill) end
		if to <= s then return out end
		if kind then
			for _, n in pairs(HB.GatherSkills.NODES) do
				if n.kind == kind and #n == 4 and n[1] > s then to = math.min(to, n[1]) end
			end
			local names = {}
			for i, n in ipairs(nodesAt(kind, s)) do names[i] = n.name end
			out[#out + 1] = step(p, "gather", s, ("Gather %s to %d"):format(table.concat(names, ", "), to), { nodes = names })
		elseif p.line == SKINNING then
			out[#out + 1] = step(p, "gather", s, ("Skin beasts to %d, level %d at most now"):format(to, HB.GatherSkills.SkinLevel(s)))
		else
			out[#out + 1] = step(p, "gather", s, "Fish to " .. to)
		end
		s = to
	end
	return out
end

-- ---------------------------------------------------------------- where

-- Of the places given, the one on this map nearest the player; else the nearest on its
-- continent, else the first
local function closest(places, pause)
	local map, x, y = HB.MinimapMath.PlayerMapPosition()
	local w, h = HB.MinimapMath.MapSize(map)
	local best1, bestD
	for _, p in ipairs(places) do
		if p.map == map and x and w then
			local d = ((p.x - x) * w) ^ 2 + ((p.y - y) * h) ^ 2
			if not bestD or d < bestD then best1, bestD = p, d end
		end
	end
	if best1 then return best1 end
	local c, wx, wy
	if x then c, wx, wy = HB.MinimapMath.WorldPos(map, x, y) end
	local seen = {}
	for _, p in ipairs(c and places or {}) do
		local key = p.map .. ":" .. (p.id or 0)   -- one of each NPC or node on a map is near enough to choose the map
		if not seen[key] then
			seen[key] = true
			pause()
			local c2, u, v = HB.MinimapMath.WorldPos(p.map, p.x, p.y)
			local d = c2 == c and (u - wx) ^ 2 + (v - wy) ^ 2
			if d and (not bestD or d < bestD) then best1, bestD = p, d end
		end
	end
	return best1 or places[1]
end

local function spawns(kind, ids)
	local out = {}
	for _, id in ipairs(HB.QuestDB.ForMyFaction(kind, ids)) do
		for _, p in ipairs(HB.QuestDB.Spawns(kind, id) or {}) do
			p.kind, p.id = kind, id
			out[#out + 1] = p
		end
	end
	return out
end

local function changed() HB.Notify("ProfessionPathChanged") end

-- Of a trade's trainer places, as a new list: those whose title reaches limit, and true; when
-- none does, those whose title has no grade, and false (a title known to be too low never).
local function teachers(places, limit)
	local graded, rest = {}, {}
	for _, p in ipairs(places) do
		local _, title = HB.QuestDB.Services(p.id)
		local reach = GRADE[title and title:match("^(%a+) %a+$") or ""]
		if not reach then rest[#rest + 1] = p
		elseif reach >= limit then graded[#graded + 1] = p end
	end
	if #graded > 0 then return graded, true end
	return rest, false
end

-- the place of the current step, nil when none is known
local function place(s, pause)
	local list
	if s.trainer then
		list = HB.TownServices.Places("trainer:" .. TRAINER[s.line], changed)
		if list then list, s.byTitle = teachers(list, s.trainer) end
	elseif s.vendors then
		list = spawns("npc", s.vendors)
	elseif s.quest then
		local givers = HB.QuestDB.Givers(s.quest)
		list = givers and spawns("npc", givers.npcs)
	elseif s.nodes then
		list = {}
		for _, name in ipairs(s.nodes) do
			pause()
			for _, p in ipairs(spawns("object", HB.QuestDB.ObjectsNamed(name) or {})) do list[#list + 1] = p end
		end
	end
	return list and closest(list, pause)
end

-- The steps for a pick: a skill line's whole way, or for 0 the current step of each of the
-- toon's professions, those that cannot go on last, then the lowest skill first. skips: the guide's skips; pause is called
-- between parts of the work. {} when the toon has not the profession or it cannot be read.
function P.Steps(pick, skips, pause)
	local level, mine = HB.Read("number", UnitLevel, "player"), P.Mine()
	if not (level and mine) then return {} end
	table.sort(mine, function(a, b)
		if a.skill ~= b.skill then return a.skill < b.skill end
		return a.line < b.line
	end)
	local out, blocked = {}, {}
	for _, p in ipairs(mine) do
		if pick == 0 or pick == p.line then
			local gathers = p.line == HERBALISM or p.line == MINING or p.line == SKINNING or p.line == FISHING
			local way = gathers and gathering(p, level, pause) or not gathers and crafting(p, level, skips, pause)
			if pick == 0 then
				local into = way[1] and way[1].stop and blocked or out
				into[#into + 1] = way[1]
			else
				out = way
			end
		end
	end
	for _, s in ipairs(blocked) do out[#out + 1] = s end
	local head = out[1]
	if head then
		head.place = place(head, pause)
		head.places[1] = head.place
	end
	return out
end

-- ---------------------------------------------------------------- a step's lines in the guide window

-- a recipe's reagents, { item, need } each; nil when the game does not give them
-- blizzard: profession-guide
local function reagents(spell)
	local ok, schematic = HB.PCall(C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic, spell, false)
	local slots = ok and HB.ReadField(schematic, "reagentSlotSchematics", "table")
	if not slots then return nil end
	local out = {}
	for _, slot in ipairs(slots) do
		local list = HB.ReadField(slot, "reagents", "table")
		local item = list and HB.ReadField(list[1], "itemID", "number")
		local need = HB.ReadField(slot, "quantityRequired", "number")
		if HB.ReadField(slot, "required", "boolean") and item and need then out[#out + 1] = { item = item, need = need } end
	end
	return out
end

-- The lines under a step: for a recipe to make its reagents, have and need, and what a vendor
-- sells; for one to learn its reagents a craft
function P.Lines(s)
	local out = {}
	for _, r in ipairs(s.spell and reagents(s.spell) or {}) do
		local name = HB.ItemInfo(r.item) or ("item " .. r.item)
		if s.crafts then
			local have = HB.Read("number", C_Item.GetItemCount, r.item) or 0
			out[#out + 1] = ("%s %d/%d%s"):format(name, have, r.need * s.crafts, HB.QuestDB.ItemSale(r.item) and " (vendors sell it)" or "")
		else
			out[#out + 1] = ("%s x%d a craft"):format(name, r.need)
		end
	end
	if s.crafts then out[#out + 1] = "The count is an estimate; skip a recipe that costs too much" end
	if s.trainer then
		out[#out + 1] = s.byTitle and "Picked by the trainer's title; if it does not teach this, try another"
			or "The nearest trainer: it may not teach this, then try another"
	end
	return out
end

function M:OnEnable()
	local soon = HB.NextFrame(changed)
	for _, e in ipairs({ "SKILL_LINES_CHANGED", "SPELLS_CHANGED", "PLAYER_LEVEL_UP" }) do self:RegisterEvent(e, soon) end
	self:RegisterCallback("ProfessionRecordsChanged", soon)
	self:RegisterCallback("ItemInfoLoaded", function(id) if id == book then soon() end end)
end
