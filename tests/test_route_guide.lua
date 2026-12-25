-- Levelling routes read from a made-up HaploLeveling: two short routes of this file's own.
-- The player: level 5, at 50, 50 on map 1429.

local PLACE = { map = 1429, x = 40, y = 50 }

-- the route "HumanSolo": a quest in two objective steps, errands, a level, a dungeon, an unknown action
local function madeUp()
	return {
		{ action = "A", quest = 101, at = PLACE },                                          -- 1
		{ action = "O", jobs = { { quest = 101, index = 1 } }, at = { map = 1429, x = 45, y = 50 } },   -- 2
		{ action = "O", jobs = { { quest = 101, index = 2 } }, at = { map = 1429, x = 46, y = 50 } },   -- 3
		{ action = "T", quest = 101, at = PLACE },                                          -- 4
		{ action = "R", ways = {}, at = { map = 1429, x = 60, y = 60 } },                   -- 5
		{ action = "F", id = 5, at = { map = 1429, x = 61, y = 60 } },                      -- 6
		{ action = "A", quest = 102, at = { map = 1429, x = 62, y = 60 } },                 -- 7
		{ action = "G", id = 12 },                                                          -- 8
		{ action = "D", dungeon = "X1", quests = { 103 }, at = { map = 1429, x = 70, y = 70 } },   -- 9
		{ action = "B", at = { map = 1429, x = 71, y = 70 } },                              -- 10
		{ action = "Z" },                                                                   -- 11
		{ action = "A", quest = 104 },                                                      -- 12
	}
end

local L   -- what the made-up addon was asked: standby calls, route builds
-- opts: api, ready (false: every read answers nil), usable ({ [quest] = false }), steps, absent (no addon)
local function addon(opts)
	opts = opts or {}
	L = { standby = {}, built = 0, ready = opts.ready ~= false }
	if opts.absent then
		HaploLeveling = nil
		return
	end
	local function ready(fn) return function(...) if L.ready then return fn(...) end end end
	HaploLeveling = {
		API = opts.api or 1,
		Routes = ready(function() return { { key = "HumanSolo", hours = 3, quests = 4 }, { key = "HumanTeam", hours = 4, quests = 4 } } end),
		DefaultRoute = ready(function(team) return team and "HumanTeam" or "HumanSolo" end),
		Route = ready(function(key)
			L.built = L.built + 1
			if key ~= "HumanSolo" and key ~= "HumanTeam" then return nil end
			local steps = opts.steps or madeUp()
			return { key = key, hours = 3, quests = 4, steps = steps,
				chapters = { { title = "Start", from = 1, to = 10, minutes = 30, first = 1, last = 6 },
					{ title = "On", from = 10, to = 20, minutes = 30, first = 7, last = #steps } } }
		end),
		Quest = ready(function(id)
			return { id = id, title = "Made-up " .. id, objectives = { { name = "Wolf" }, { name = "Wolf Pelt" } } }
		end),
		Usable = ready(function(id) return not (opts.usable and opts.usable[id] == false) end),
		Dungeons = ready(function() return { { id = "X1", name = "The Made-up Mine" } } end),
		StandBy = function(on) L.standby[#L.standby + 1] = on end,
	}
end

-- opts: addon's, plus log (W.quests), level, modules, db, pick (false: none)
local function start(opts)
	opts = opts or {}
	addon(opts)
	W.quests, W.questsDone = opts.log or {}, opts.done or {}
	W.levels = { player = opts.level or 5 }
	giverDB({}, { zones = { base = "return { [12] = 1429 }", over = "return {}" } })
	W.map = { id = 1429, x = 0.5, y = 0.5, w = 3000, h = 2000 }
	W.clock = function() return 0 end
	HaploBoxCharDB = nil   -- each start is a character with nothing saved
	local db = opts.db or {}
	db.modules = opts.modules or { guides = true, routeguide = true, guidewindow = true, questlog = true }
	login(db, standardTeam("Haplo"))
	reloadUI(1)
	advance(1)
	fire("QUEST_LOG_UPDATE")
	advance(1)
	if opts.pick ~= false then
		HB.Guide.SetPick({ route = "HumanSolo" })
		advance(1)
	end
end

local function kinds()
	local out = {}
	for _, s in ipairs(HB.Guide.Steps()) do out[#out + 1] = s.kind .. s.index end
	return table.concat(out, " ")
end
local function changed()
	fire("QUEST_LOG_UPDATE")
	advance(1)
end
local function position() return HaploBoxCharDB.guideRoute and HaploBoxCharDB.guideRoute.step end
local function quest(id, more)
	local q = { title = "Quest " .. id, id = id }
	for k, v in pairs(more or {}) do q[k] = v end
	return q
end
-- everything the guide saved for this character, as sorted "key=value" text
local function savedGuide()
	local out = {}
	local function walk(prefix, t)
		for k, v in pairs(t) do
			if type(v) == "table" then walk(prefix .. k .. ".", v) else out[#out + 1] = prefix .. k .. "=" .. tostring(v) end
		end
	end
	for k, v in pairs(HaploBoxCharDB) do
		if tostring(k):find("^guide") and k ~= "guideEpoch" then   -- guideEpoch: the team queue's own counter
			if type(v) == "table" then walk(k .. ".", v) else out[#out + 1] = k .. "=" .. tostring(v) end
		end
	end
	table.sort(out)
	return table.concat(out, " ")
end

test("a route's shown name: its key with a space before the last word", function()
	start()
	eq(HB.RouteGuide.Name("HumanSolo"), "Human Solo", "solo")
	local steps = HB.Guide.Steps()
	eq(steps[1].total .. " " .. steps[#steps].total .. " " .. tostring(steps[1].total > #steps), #madeUp() .. " " .. #madeUp() .. " true", "each step knows the route's whole length, more than the list holds")
	eq(HB.RouteGuide.Name("NightElfTeam"), "NightElf Team", "only the last word is set apart")
end)

test("routes are read only from a HaploLeveling of API 1 that answers, with the part on", function()
	start({ pick = false })
	eq(#HB.RouteGuide.Routes(), 2, "both routes")
	eq(HB.RouteGuide.Routes()[1].key .. " " .. HB.RouteGuide.Routes()[1].hours, "HumanSolo 3", "key and hours")
	eq(HB.RouteGuide.Default(false) .. " " .. HB.RouteGuide.Default(true), "HumanSolo HumanTeam", "this character's")
	eq(HB.RouteGuide.Valid("HumanSolo"), true, "a listed key")
	eq(HB.RouteGuide.Valid("Nowhere"), false, "an unknown key")
	start({ pick = false, absent = true })
	eq(#HB.RouteGuide.Routes(), 0, "no addon")
	eq(HB.RouteGuide.Default(false), nil, "no default")
	start({ pick = false, api = 2 })
	eq(#HB.RouteGuide.Routes(), 0, "another API number")
	start({ pick = false, ready = false })
	eq(#HB.RouteGuide.Routes(), 0, "not answering yet")
	start({ pick = false, modules = { guides = true } })
	eq(#HB.RouteGuide.Routes(), 0, "the part off")
	HaploLeveling = { API = 1, Routes = function() return { { key = 7 }, "x", { key = "Ok", hours = "many" } } end }
	start({ pick = false, absent = true })
	HaploLeveling = { API = 1, Routes = function() return { { key = 7 }, "x", { key = "Ok", hours = "many" } } end }
	eq(#HB.RouteGuide.Routes(), 1, "rows of another shape are left out")
	eq(HB.RouteGuide.Routes()[1].hours, nil, "a value of another type is not taken")
	HaploLeveling = { API = 1, Routes = function() error("boom") end }
	eq(#HB.RouteGuide.Routes(), 0, "a failing read is no routes")
	HaploLeveling = nil
end)

test("a picked route: its steps from the chapter above the toon's level, as guide steps; only key and step are saved", function()
	start()
	eq(kinds(), "accept1 do2 do3 turnin4 travel5 flight6", "the first steps, the current one first")
	local s = HB.Guide.Steps()[1]
	eq(s.questID .. " " .. s.title, "101 Made-up 101", "the quest and its title, read from the addon")
	eq(s.place.map .. " " .. s.place.x .. " " .. s.place.y, "1429 0.4 0.5", "the place in the guide's units")
	eq(HB.Guide.Text(s), "Take: Made-up 101", "worded as the guide words it")
	eq(savedGuide(), "guidePick.route=HumanSolo guideRoute.key=HumanSolo guideRoute.step=1", "nothing of the route saved but its key and the step")
	start({ level = 10 })
	eq(kinds():match("^%S+"), "accept7", "level 10: the second chapter")
end)

test("the position moves on by what the game reports: taken, objectives by name, handed in", function()
	start()
	W.quests = { quest(101, { objs = { { 0, 5, text = "Wolf Pelt collected: 0/5" }, { 0, 8, text = "Wolf slain: 0/8" } } }) }
	changed()
	eq(position(), 2, "taken: the first objective step")
	-- the game lists the objectives the other way round: found by name, the shortest line for "Wolf"
	W.quests[1].objs[2][1] = 8
	changed()
	eq(position(), 3, "its first objective done, by name: the second step of the same quest")
	W.quests[1].objs[1][1] = 5
	W.quests[1].complete = true
	changed()
	eq(position(), 4, "both done: hand in")
	eq(HB.Guide.Steps()[1].kind, "turnin", "the hand-in step")
	W.quests = {}
	W.questsDone = { [101] = true }
	fire("QUEST_TURNED_IN", 101)
	advance(1)
	eq(position(), 5, "handed in: the travel step, which the game does not confirm")
	eq(HB.Guide.Text(HB.Guide.Steps()[1]), "Travel on", "its text")
end)

test("an objective is matched by its number only when the game's list is whole and as long as the addon's", function()
	start()
	W.quests = { quest(101, { objs = { { 3, 3, text = "Bears: 3/3" }, { 0, 2, text = "Hides: 0/2" } } }) }
	changed()
	eq(position(), 3, "no name fits: number 1 of two, finished")
	start()
	W.quests = { quest(101, { objs = { { 3, 3, text = "Bears: 3/3" } } }) }
	changed()
	eq(position(), 2, "a list of another length: not by number")
end)

test("errands, a level, a dungeon and an unknown action", function()
	start({ level = 10, log = { quest(102) } })
	eq(kinds():match("^%S+"), "level8", "quest 102 is in the log: its accept step is passed")
	W.levels.player = 12
	fire("PLAYER_LEVEL_UP", 12)
	advance(1)
	eq(kinds():match("^%S+"), "dungeon9", "the level reached")
	eq(HB.Guide.Text(HB.Guide.Steps()[1]), "Dungeon: The Made-up Mine", "the dungeon's name from the addon")
	W.quests = { quest(102), quest(103, { complete = true }) }
	changed()
	eq(kinds():match("^%S+"), "bind10", "its quest complete: the inn, which the game does not confirm")
	HB.Guide.Skip(HB.Guide.Steps()[1])
	advance(1)
	local s = HB.Guide.Steps()[1]
	eq(s.kind .. s.index, "other11", "an action this file does not know")
	eq(HB.Guide.Text(s), "A route step this HaploBox does not know", "said so")
	HB.Guide.Skip(s)
	advance(1)
	eq(kinds(), "accept12", "and it can be skipped")
	start({ steps = { { action = "D", dungeon = "X1", quests = {} }, { action = "A", quest = 104 } } })
	eq(kinds():match("^%S+"), "dungeon1", "a dungeon step without quests is not passed by itself")
end)

test("an errand before a step that is done already is passed; one before an open step stays", function()
	start()
	HaploBoxCharDB.guideRoute = { key = "HumanSolo", step = 5 }
	W.quests = { quest(102) }
	changed()
	eq(kinds():match("^%S+"), "level8", "travel and flight master on the way to a quest already taken")
	start()
	HaploBoxCharDB.guideRoute = { key = "HumanSolo", step = 5 }
	changed()
	eq(kinds():match("^%S+"), "travel5", "the quest not taken: the travel step stays")
end)

test("Skip moves a route on without any skip key, undo brings the step back, and later steps of a quest not taken are passed", function()
	start()
	local first = HB.Guide.Steps()[1]
	eq(HB.Guide.CanSkip(first), true, "can be skipped")
	HB.Guide.Skip(first)
	advance(1)
	eq(kinds():match("^%S+"), "travel5", "the accept skipped: its objectives and hand-in are passed, the quest being neither taken nor done")
	HB.Guide.Skip(HB.Guide.Steps()[1])
	advance(1)
	eq(kinds():match("^%S+"), "flight6", "a travel step skipped")
	eq(savedGuide(), "guidePick.route=HumanSolo guideRoute.key=HumanSolo guideRoute.step=6", "still only key and step: no quest, no place, no skip key")
	eq(HB.Guide.CanUndo(), true, "an undo")
	HB.Guide.UndoSkip()
	advance(1)
	eq(kinds():match("^%S+"), "travel5", "back at the travel step")
	HB.Guide.UndoSkip()
	advance(1)
	eq(kinds():match("^%S+"), "accept1", "back at the accept step")
	HB.Guide.Skip(HB.Guide.Steps()[1])
	advance(1)
	HB.Guide.SetPick(nil)
	advance(1)
	eq(HB.Guide.CanUndo(), false, "the pick left the route: its undo is gone")
end)

test("/hb guide unskip on a route goes back to where this session's first skip was", function()
	start()
	HB.Guide.Skip(HB.Guide.Steps()[1])
	advance(1)
	HB.Guide.Skip(HB.Guide.Steps()[1])
	advance(1)
	eq(position(), 6, "two skips on")
	SlashCmdList.HAPLOBOX("guide unskip")
	advance(1)
	eq(position(), 1, "back at the first skipped step")
	eq(HB.Guide.CanUndo(), false, "nothing left to undo")
end)

test("a listed route whose steps cannot be read is not followed: the default guide, and HaploLeveling does not stand by", function()
	for what, broken in pairs({
		["no answer"] = function() return nil end,
		["an error"] = function() error("boom") end,
		["another shape"] = function() return { steps = "none", chapters = {} } end,
		["no steps"] = function() return { steps = {}, chapters = {} } end,
	}) do
		start({ pick = false })
		HaploLeveling.Route = broken
		HB.Guide.SetPick({ route = "HumanSolo" })
		advance(1)
		eq(HB.Guide.Pick(), nil, what .. ": the default guide")
		eq(HB.RouteGuide.Valid("HumanSolo"), false, what .. ": not a route to follow")
	end
	-- a route already saved, whose steps stop answering: the saved pick stays
	start()
	HaploLeveling = { API = 1, Routes = HaploLeveling.Routes, Route = function() return nil end, StandBy = HaploLeveling.StandBy }
	changed()
	eq(HB.Guide.Pick(), nil, "the default guide meanwhile")
	eq(HaploBoxCharDB.guidePick.route, "HumanSolo", "the saved pick stays")
end)

test("a quest the addon says this character may not take is passed", function()
	start({ usable = { [101] = false } })
	eq(kinds():match("^%S+"), "travel5", "its take, objectives and hand-in")
end)

test("before the game has reported the quest log nothing of a quest not seen in it is passed", function()
	addon()
	W.quests, W.questsDone, W.levels = {}, {}, { player = 5 }
	giverDB({}, { zones = { base = "return { [12] = 1429 }", over = "return {}" } })
	W.map = { id = 1429, x = 0.5, y = 0.5, w = 3000, h = 2000 }
	W.clock = function() return 0 end
	login({ modules = { guides = true, routeguide = true } }, standardTeam("Haplo"))
	HaploBoxCharDB.guidePick, HaploBoxCharDB.guideRoute = { route = "HumanSolo" }, { key = "HumanSolo", step = 2 }
	reloadUI(1)
	advance(1)
	eq(position(), 2, "the log not reported yet: the objective step stays")
	W.quests = { quest(101, { objs = { { 0, 5, text = "Wolf slain" }, { 0, 5, text = "Wolf Pelt" } } }) }
	changed()
	eq(position(), 2, "reported, the quest in it: still that step")
end)

test("a saved route waits while the addon does not answer, and nothing saved changes meanwhile", function()
	start()
	HaploBoxCharDB.guideRoute = { key = "HumanSolo", step = 7 }
	local saved = savedGuide()
	L.ready = false
	changed()
	eq(HB.Guide.Pick(), nil, "the default guide meanwhile")
	eq(savedGuide(), saved, "the saved pick and position untouched")
	-- the addon learns the character in its own handler of the event, which runs after HaploBox's
	local late = CreateFrame("Frame")
	late:RegisterEvent("PLAYER_ENTERING_WORLD")
	late:SetScript("OnEvent", function() L.ready = true end)
	fire("PLAYER_ENTERING_WORLD")
	advance(1)
	late:UnregisterAllEvents()
	eq(kinds():match("^%S+"), "accept7", "answering a moment later: the route from its saved step")
end)

test("without the addon a saved route gives the default guide and the pick list has no routes", function()
	start()
	HaploLeveling = nil
	changed()
	eq(HB.Guide.Pick(), nil, "the default")
	eq(#HB.RouteGuide.Routes(), 0, "none to list")
	eq(HaploBoxCharDB.guidePick.route, "HumanSolo", "the saved pick stays for when it is back")
end)

test("with the part on HaploLeveling stands by for the whole session, whatever the guide shows", function()
	-- start logs in and reloads once: the part starts twice
	local function told() return table.concat({ tostring(L.standby[1]), tostring(L.standby[2]), #L.standby }, " ") end
	start()
	eq(told(), "true true 2", "told as the part starts, again after a reload")
	changed()
	HB.Guide.SetOff(true)
	advance(1)
	HB.Guide.SetOff(false)
	HB.Guide.SetPick(nil)
	advance(1)
	eq(told(), "true true 2", "the guide off, on, or on another pick: not told again, and never told to show itself")
	start({ pick = false })
	eq(told(), "true true 2", "no route picked: it stands by all the same")
	start({ modules = { guides = true, guidewindow = true, questlog = true } })
	eq(#L.standby, 0, "the part off: HaploLeveling is left alone")
	start({ api = 2 })
	eq(#L.standby, 0, "another API number: not called")
end)

test("the route is asked for once per key, not at every working out", function()
	start()
	local built = L.built
	changed()
	changed()
	eq(L.built, built, "kept while the same addon table is loaded")
end)

test("a route step of another shape is a step to skip, never a guess", function()
	start({ steps = { "text", { action = "A" }, { action = "O", jobs = { { quest = 1 } } }, { action = "G", id = "ten" }, { action = "A", quest = 105, at = { map = 1429, x = 400, y = 2 } } } })
	local s = HB.Guide.Steps()[1]
	eq(s.kind .. " " .. #s.quests, "other 0", "not a table")
	for _ = 1, 3 do
		HB.Guide.Skip(HB.Guide.Steps()[1])
		advance(1)
		eq(HB.Guide.Steps()[1].kind, "other", "a quest step without its quest, an objective without its number, a level that is no number")
	end
	HB.Guide.Skip(HB.Guide.Steps()[1])
	advance(1)
	s = HB.Guide.Steps()[1]
	eq(s.kind .. " " .. tostring(s.place), "accept nil", "a place outside the map is no place")
end)

test("the guide's arrow on a route: the waypoint set for a step is the guide's own after a reload, a player's is left", function()
	start()
	eq(W.waypoint.uiMapID .. " " .. W.waypoint.position.x, "1429 0.4", "the waypoint at the step")
	eq(HaploBoxCharDB.guidePoint, nil, "not saved")
	reloadUI(1)
	advance(1)
	fire("QUEST_LOG_UPDATE")
	advance(1)
	W.quests = { quest(101, { complete = true }) }
	changed()
	eq(position(), 4, "moved on to the hand-in")
	eq(W.superTracked, 101, "the arrow follows: the waypoint was the guide's own")
	start()
	W.waypoint = { uiMapID = 1429, position = { x = 0.9, y = 0.9 } }   -- the player's own
	reloadUI(1)
	advance(1)
	fire("QUEST_LOG_UPDATE")
	advance(1)
	HB.Guide.Skip(HB.Guide.Steps()[1])
	advance(1)
	eq(W.waypoint.position.x, 0.9, "a waypoint the player set is not moved")
end)
