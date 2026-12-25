-- Levelling routes of the HaploLeveling addon, read while the game runs. Its routes, quest
-- records and dungeon list stay its own: nothing of them is copied into HaploBox's files or
-- saved data. Saved per character: the route's key and the step number, nothing else.
-- HaploLeveling is an optional dependency: missing, with another API number, or not answering
-- yet (it answers nil until it knows the character), every read here is nil or empty and
-- the guide works as without it.
-- A route's steps become guide steps (Guide.lua). Take, hand in and objectives keep the
-- guide's kinds accept, turnin and do; the others are level, dungeon, travel, flight, bind,
-- hearth, and other for an action this file does not know. The position moves on by what
-- the game reports for accept, turnin, do, level and dungeon; a later step of a quest that
-- is neither in the log nor turned in is passed. travel, flight, bind and hearth are not
-- confirmed from the game: such a step is passed when the next step of another kind is done
-- already, or with the guide's Skip.
local HB = HaploBox

local M = HB.NewModule("routeguide", {
	home = "quests",
	title = "Levelling routes",
	help = "With the HaploLeveling addon installed, the guide can follow one of its levelling routes: pick it on the quest log's Guide page. While this part is on, HaploLeveling's own window, waypoint, quest taking and team messages stand by. Needs the Guides part.",
	default = false,
})

local R = {}
HB.RouteGuide = R

local API = 1     -- the HaploLeveling.API number this file reads
local AHEAD = 6   -- steps handed to the guide: the current one and the next ones
local whole = HB.QuestDB.IsID

-- looked up at every read, never kept: with HaploLeveling enabled it loads first (OptionalDeps)
local function library()
	local lib = rawget(_G, "HaploLeveling")
	if type(lib) == "table" and lib.API == API then return lib end
end

-- one read of the API; nil when the part is off, the addon or the function is missing, the
-- call fails or it has no answer
local function read(name, ...)
	local lib = M.enabled and library()
	local ok, v = HB.PCall(lib and lib[name], ...)
	if ok then return v end
end

-- The routes that can be read now: { { key, hours, quests } }, hours and quests nil when
-- not numbers; {} when none.
function R.Routes()
	local out = {}
	local list = read("Routes")
	for _, r in ipairs(type(list) == "table" and list or {}) do
		if type(r) == "table" and type(r.key) == "string" and r.key ~= "" then
			out[#out + 1] = { key = r.key, hours = type(r.hours) == "number" and r.hours or nil,
				quests = type(r.quests) == "number" and r.quests or nil }
		end
	end
	return out
end

-- a route as the API hands it out, kept per key while the same HaploLeveling table is loaded
-- (each call of its Route builds a new copy); nil when it has no steps or is of another shape
local routes, routesOf = {}, nil
local function route(key)
	local lib = library()
	if routesOf ~= lib then routes, routesOf = {}, lib end
	if not routes[key] then
		local r = read("Route", key)
		if type(r) == "table" and type(r.steps) == "table" and #r.steps > 0 and type(r.chapters) == "table" then routes[key] = r end
	end
	return routes[key]
end

-- whether the guide can follow route key now: it is listed and its steps can be read
function R.Valid(key)
	if type(key) ~= "string" then return false end
	for _, r in ipairs(R.Routes()) do
		if r.key == key then return route(key) ~= nil end
	end
	return false
end

-- a route's name to show: its key with a space before the last word ("HumanSolo": "Human Solo")
function R.Name(key) return (key:gsub("(%u%l+)$", " %1")) end

-- this character's route as HaploLeveling names it (team: its team form), nil when it has none
function R.Default(team)
	local key = read("DefaultRoute", team == true)
	return R.Valid(key) and key or nil
end

-- the API's place ({ map, x, y }, x and y 0-100) as the guide's (0-1), nil when it is not one
local function place(at)
	if type(at) ~= "table" then return nil end
	local map, x, y = at.map, at.x, at.y
	if not (whole(map) and type(x) == "number" and type(y) == "number" and x >= 0 and x <= 100 and y >= 0 and y <= 100) then return nil end
	return { map = map, x = x / 100, y = y / 100 }
end

local function questTitle(id)
	local q = read("Quest", id)
	local title = type(q) == "table" and q.title
	if type(title) == "string" and title ~= "" then return title end
	return HB.QuestTargets.Title(id)
end

local function dungeonName(id)
	local list = read("Dungeons")
	for _, d in ipairs(type(list) == "table" and list or {}) do
		if type(d) == "table" and d.id == id and type(d.name) == "string" then return d.name end
	end
	return tostring(id)
end

local ERRAND = { R = "travel", F = "flight", B = "bind", H = "hearth" }
local ERRAND_TEXT = { travel = "Travel on", flight = "Learn the flight path", bind = "Make this inn your home", hearth = "Use your hearthstone" }
local ERRAND_KIND = {}
for _, kind in pairs(ERRAND) do ERRAND_KIND[kind] = true end

-- The API's step i of a route as a guide step: id, kind, quests, titles, places, questID,
-- title, place and level as Guide.lua describes them, with route (the key) and index (i). A
-- do step carries jobs ({ quest, index }: an objective of that quest as the API numbers
-- them), a level step goal, a dungeon step inside (its quests). A step whose shape is not
-- the API's is of kind other and can only be skipped.
local function guideStep(key, i, st)
	local s = { id = "route:" .. key .. ":" .. i, route = key, index = i, level = 0, quests = {}, titles = {}, places = {},
		kind = "other", title = "A route step this HaploBox does not know" }
	if type(st) ~= "table" then return s end
	local action = st.action
	s.place = place(st.at)
	local quests
	if (action == "A" or action == "T") and whole(st.quest) then
		s.kind, quests = action == "A" and "accept" or "turnin", { st.quest }
	elseif action == "O" and type(st.jobs) == "table" then
		local jobs, list, seen = {}, {}, {}
		for _, job in ipairs(st.jobs) do
			if not (type(job) == "table" and whole(job.quest) and whole(job.index)) then return s end
			jobs[#jobs + 1] = { quest = job.quest, index = job.index }
			if not seen[job.quest] then
				seen[job.quest] = true
				list[#list + 1] = job.quest
			end
		end
		if #jobs == 0 then return s end
		s.kind, s.jobs, quests = "do", jobs, list
	elseif action == "G" and whole(st.id) then
		s.kind, s.goal, s.title = "level", st.id, "Reach level " .. st.id
	elseif action == "D" and type(st.quests) == "table" and st.dungeon ~= nil then
		s.kind, s.inside, s.title = "dungeon", {}, "Dungeon: " .. dungeonName(st.dungeon)
		for _, id in ipairs(st.quests) do
			if whole(id) then s.inside[#s.inside + 1] = id end
		end
	elseif ERRAND[action] then
		s.kind = ERRAND[action]
		s.title = ERRAND_TEXT[s.kind]
	end
	if quests then
		s.quests, s.questID = quests, quests[1]
		for n, id in ipairs(quests) do s.titles[n], s.places[n] = questTitle(id), s.place end
		s.title = s.titles[1]
	end
	return s
end

-- ---------------------------------------------------------------- what is done

local logSeen = false   -- the game has reported its quest log once this session

local function turnedIn(id) return HB.QuestTargets.TurnedIn(id) == true end

-- a quest HaploLeveling says this character may not take
local function barred(id) return read("Usable", id) == false end

-- a quest known to be neither in the log nor turned in: skipped or dropped. Never before the
-- game has reported the log, when every quest still reads as not there.
local function absent(id)
	return logSeen and HB.QuestTargets.LogIndex(id) == 0 and HB.QuestTargets.TurnedIn(id) == false
end

local function over(id) return turnedIn(id) or barred(id) or absent(id) end

-- One objective of a quest. The API numbers a quest's objectives in its own order, which
-- need not be the game's: the game's line is found by the objective's name (the shortest
-- line holding it, since one name can be part of another), and by its number only when the
-- game's list was read whole and is as long as the API's.
local function jobDone(job)
	local id = job.quest
	if over(id) then return true end
	if not HB.QuestTargets.InLog(id) then return false end
	if HB.Read("boolean", C_QuestLog.IsComplete, id) == true then return true end
	local q = read("Quest", id)
	local ours = type(q) == "table" and type(q.objectives) == "table" and q.objectives or {}
	local name = type(ours[job.index]) == "table" and ours[job.index].name
	local list, all = HB.QuestTargets.Objectives(id)
	local best
	if type(name) == "string" and name ~= "" then
		for _, o in ipairs(list) do
			if o.text:lower():find(name:lower(), 1, true) and (not best or #o.text < #best.text) then best = o end
		end
	end
	if not best and all and #list == #ours then best = list[job.index] end
	return best ~= nil and best.finished
end

local function stepDone(s)
	if s.kind == "accept" then
		return HB.QuestTargets.InLog(s.questID) or turnedIn(s.questID) or barred(s.questID)
	elseif s.kind == "turnin" then
		return over(s.questID)
	elseif s.kind == "do" then
		for _, job in ipairs(s.jobs) do
			if not jobDone(job) then return false end
		end
		return true
	elseif s.kind == "level" then
		local level = HB.Read("number", UnitLevel, "player")
		return level ~= nil and level >= s.goal
	elseif s.kind == "dungeon" then   -- its quests may be taken inside: one not in the log does not pass it
		for _, id in ipairs(s.inside) do
			if not (turnedIn(id) or barred(id) or HB.Read("boolean", C_QuestLog.IsComplete, id) == true) then return false end
		end
		return #s.inside > 0
	end
	return false
end

-- an errand on the way to a step that is done already has lost its purpose
local function overtaken(key, r, i)
	for j = i + 1, #r.steps do
		local s = guideStep(key, j, r.steps[j])
		if not ERRAND_KIND[s.kind] then return stepDone(s) end
	end
	return false
end

-- ---------------------------------------------------------------- the position

local function saved(key)
	local p = HaploBoxCharDB.guideRoute
	if type(p) == "table" and p.key == key and whole(p.step) then return p.step end
end

-- where a route is entered: the first step of the first chapter that ends above the toon's level
local function entry(r)
	local level = HB.Read("number", UnitLevel, "player")
	if not level then return nil end
	for _, c in ipairs(r.chapters) do
		if type(c) == "table" and type(c.to) == "number" and whole(c.first) and c.to > level then return c.first end
	end
	return math.max(#r.steps, 1)
end

-- The guide's steps of route key from this toon's position on: the current step and the
-- next ones, AHEAD at most. Moves the saved position past every step that
-- is done. {} when the route cannot be read. pause is called between parts of the work.
function R.Steps(key, pause)
	local r = route(key)
	local at = r and (saved(key) or entry(r))
	if not at then return {} end
	local n = #r.steps
	local s = at <= n and guideStep(key, at, r.steps[at])
	while s and (stepDone(s) or ERRAND_KIND[s.kind] and overtaken(key, r, at)) do
		pause()
		at = at + 1
		s = at <= n and guideStep(key, at, r.steps[at])
	end
	HaploBoxCharDB.guideRoute = { key = key, step = at }
	local out = {}
	for i = at, math.min(n, at + AHEAD - 1) do
		out[#out + 1] = i == at and s or guideStep(key, i, r.steps[i])
		out[#out].total = n   -- the list holds AHEAD steps at most: the window says "Step 12 of 55"
		pause()
	end
	return out
end

-- The step at the saved position of route key, as a guide step (nil: none), and whether
-- the route could be read.
function R.Current(key)
	local r = route(key)
	if not r then return nil, false end
	local at = saved(key)
	return at and r.steps[at] and guideStep(key, at, r.steps[at]) or nil, true
end

-- The guide's Skip on the current route step s: the position moves one on. Returns the
-- position before (for R.GoTo), nil when s is not the current step.
function R.Skip(s)
	local p = HaploBoxCharDB.guideRoute
	if not (type(p) == "table" and p.key == s.route and p.step == s.index) then return nil end
	p.step = s.index + 1
	return s.index
end

function R.GoTo(key, step)
	if type(key) == "string" and whole(step) then HaploBoxCharDB.guideRoute = { key = key, step = step } end
end

function M:OnEnable()
	-- With this part on HaploLeveling stands by for the session: its window, waypoint, quest
	-- taking and team messages stop, whatever the guide shows. Asked here, before it first
	-- shows its window; its stand-by ends with a reload by itself.
	local lib = library()
	if lib then HB.PCall(lib.StandBy, true) end
	-- HaploLeveling learns the character on this event too; a frame later each of its
	-- handlers has run and its reads answer
	self:RegisterEvent("PLAYER_ENTERING_WORLD", function()
		C_Timer.After(0, function() HB.Notify("RoutesChanged") end)
	end)
	self:RegisterEvent("QUEST_LOG_UPDATE", function()
		if logSeen then return end
		logSeen = true
		HB.Notify("RoutesChanged")
	end)
end
