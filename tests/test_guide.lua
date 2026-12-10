-- Guide steps for one toon, worked out from a QuestieDB stub. The player: level 10, at
-- 50, 50 on map 1429 (area 12); area 13 is map 1431.

local WOLF, GUARD = 299, 301

local function at(x, y, area) return { { spawns = { [area or 12] = { { x, y } } } } } end

-- rows: quests to take (giverDB rows); log: { title, id, complete } of quests in the log,
-- each also a row, killing wolves and turned in at the guard
local function start(rows, opts)
	opts = opts or {}
	W.quests = opts.log or {}
	giverDB(rows, {
		npcs = { [WOLF] = { name = "Young Wolf", spawns = { [12] = { { 55, 50 } } } },
			[GUARD] = { name = "Guard", spawns = { [12] = { { 47, 50 } } } } },
		zones = { base = "return { [12] = 1429, [13] = 1431 }", over = "return {}" },
	})
	W.map = { id = 1429, x = 0.5, y = 0.5, w = 3000, h = 2000 }
	if opts.before then opts.before() end
	local db = { modules = opts.off and {} or { guides = true } }
	login(db, standardTeam("Haplo"))
	reloadUI(1)
	advance(1)
end

local function logRow(id, level)
	return { id = id, questLevel = level or 9, objectives = { { { WOLF } } }, finishedBy = { { GUARD } }, givers = at(30, 30) }
end

local function steps()
	local out = {}
	for _, s in ipairs(HB.Guide.Steps()) do out[#out + 1] = s.id end
	return table.concat(out, ";")
end

local function changed()
	fire("QUEST_LOG_UPDATE")
	advance(1)
end

local function accept(id)
	W.quests[#W.quests + 1] = { title = "Quest " .. id, id = id }
	fire("QUEST_ACCEPTED", id)
	advance(1)
end

test("the guide is off until switched on", function()
	start({ { id = 1, questLevel = 10, givers = at(52, 50) } }, { off = true })
	eq(HB.GetModule("guides").enabled, false, "off by default")
	eq(steps(), "", "no steps")
	eq(W.superTracked, nil, "no arrow")
	eq(W.waypoint, nil, "no waypoint")
end)

test("quests to take: the band from two levels under to three over, only those the toon can take now", function()
	start({
		{ id = 1, questLevel = 8, givers = at(60, 50) },
		{ id = 2, questLevel = 7, givers = at(64, 50) },                       -- three under
		{ id = 3, questLevel = 13, requiredLevel = 10, givers = at(68, 50) },
		{ id = 4, questLevel = 14, requiredLevel = 10, givers = at(72, 50) },  -- four over
		{ id = 5, questLevel = 12, requiredLevel = 11, givers = at(76, 50) },  -- not yet
		{ id = 6, questLevel = 10, specialFlags = 1, givers = at(80, 50) },    -- can be done again
	})
	eq(steps(), "accept:1;accept:3", "8 and 13")
end)

test("the toon's map first, nearest first; other maps after; close givers make one run", function()
	start({
		{ id = 1, questLevel = 10, givers = at(70, 50) },
		{ id = 2, questLevel = 10, givers = at(52, 50) },
		{ id = 3, questLevel = 9, givers = at(50, 50, 13) },
		{ id = 4, questLevel = 10, givers = at(71, 50) },
	})
	eq(steps(), "accept:2;accept:1,4;accept:3", "2 nearest, then the run of 1 and 4, then the other map")
	local run = HB.Guide.Steps()[2]
	eq(run.kind .. " " .. #run.quests, "accept 2", "one run, two quests")
end)

test("quests in the log: a do step, a turn-in once complete; turn-ins at one NPC make one run", function()
	start({ logRow(33), logRow(34), { id = 1, questLevel = 10, givers = at(90, 50) } },
		{ log = { { title = "Wolves", id = 33 }, { title = "More Wolves", id = 34, complete = true } } })
	eq(steps(), "turnin:34;do:33;accept:1", "the guard (3 away) before the wolves (5 away), the far giver last")
	eq(HB.Guide.Current().title, "More Wolves", "the current step names its quest")
	W.quests[1].complete = true
	changed()
	eq(steps(), "turnin:33,34;accept:1", "both at the guard")
end)

test("worked out again on a quest change and a new zone, not while the toon only moves", function()
	start({ { id = 1, questLevel = 10, givers = at(60, 50) }, { id = 2, questLevel = 10, givers = at(40, 50) } })
	W.map.x = 0.55
	eq(steps(), "accept:1;accept:2", "1 first: the order from where the toon stood")
	W.map.x = 0.35
	advance(5)
	eq(steps(), "accept:1;accept:2", "moving alone changes nothing")
	fire("ZONE_CHANGED_NEW_AREA")
	eq(steps(), "accept:2;accept:1", "a new zone: worked out again")
end)

test("the arrow: a waypoint at the giver for a quest to take, the quest itself once in the log", function()
	local one = logRow(1, 10)
	one.givers = at(52, 50)
	start({ logRow(33), one })
	eq(steps(), "accept:1;accept:33", "")
	eq(W.onWaypoint, true, "the arrow on the waypoint")
	eq(W.waypoint.uiMapID .. " " .. W.waypoint.position.x .. " " .. W.waypoint.position.y, "1429 0.52 0.5", "at the giver")
	W.superTracked, W.onWaypoint = 1, false   -- the game picks the quest it just accepted
	accept(1)
	eq(HB.Guide.Current().id, "do:1", "the wolves at 55 before the giver of 33 at 30")
	eq(W.superTracked, 1, "the quest")
	W.quests[1].complete = true
	changed()
	eq(HB.Guide.Current().id, "turnin:1", "")
	eq(W.superTracked, 1, "still the quest: it is in the log")
end)

test("the arrow is left alone when the player picked another target, a quest or a new waypoint", function()
	start({ logRow(33), { id = 1, questLevel = 10, givers = at(52, 50) }, { id = 2, questLevel = 10, givers = at(60, 50) } },
		{ log = { { title = "Wolves", id = 33 } } })
	eq(HB.Guide.Current().id, "accept:1", "")
	W.waypoint = { uiMapID = 1429, position = { x = 0.1, y = 0.1 } }   -- another pin, still on the waypoint
	accept(1)
	eq(HB.Guide.Current().id ~= "accept:1", true, "a new step")
	eq(W.waypoint.position.x .. " " .. tostring(W.onWaypoint), "0.1 true", "the player's waypoint stays")
	W.waypoint, W.onWaypoint, W.superTracked = nil, false, 77
	W.quests[2].complete = true
	changed()
	eq(W.superTracked, 77, "the player's quest stays")
	changed()
	eq(W.superTracked, 77, "the same step: not set again")
end)

test("a pin of the player's own stays when the guide's next step wants a pin, also while a quest holds the arrow", function()
	start({ logRow(33), { id = 1, questLevel = 10, givers = at(80, 50) } }, { log = { { title = "Wolves", id = 33 } } })
	eq(HB.Guide.Current().id, "do:33", "")
	eq(W.superTracked, 33, "the quest")
	W.waypoint = { uiMapID = 1429, position = { x = 0.1, y = 0.1 } }   -- a pin of the player's; the quest keeps the arrow
	W.quests = {}
	fire("QUEST_TURNED_IN", 33)
	advance(1)
	eq(HB.Guide.Current().id, "accept:1", "")
	eq(W.waypoint.position.x, 0.1, "the player's pin stays")
end)

test("a step with no place sets no arrow, and takes the guide's own arrow and pin away", function()
	start({ { id = 40, questLevel = 10, givers = at(30, 30) } }, { log = { { title = "Nowhere", id = 40 } } })
	eq(steps(), "do:40", "no objective places")
	eq(W.superTracked, nil, "no quest arrow")
	eq(W.waypoint, nil, "no pin")
end)

test("the guide's pin and the quest the game picked go when the next step has no place", function()
	start({ { id = 1, questLevel = 10, givers = at(52, 50) } })
	eq(W.onWaypoint, true, "the guide's pin at the giver")
	W.superTracked, W.onWaypoint = 1, false   -- the game picks the quest it just accepted
	accept(1)
	eq(HB.Guide.Current().id, "do:1", "quest 1 names no objective places")
	eq(W.superTracked, 0, "the game's pick of the guide's quest is taken away")
	eq(W.waypoint, nil, "and the guide's pin")
end)

test("after a reload the guide still knows its own pin and moves it on", function()
	start({ { id = 1, questLevel = 10, givers = at(52, 50) }, { id = 2, questLevel = 10, givers = at(60, 50) } })
	eq(W.waypoint.position.x, 0.52, "at the first giver")
	reloadUI(1)
	advance(1)
	accept(1)
	eq(HB.Guide.Current().id, "accept:2", "")
	eq(W.waypoint.position.x, 0.6, "moved to the next giver")
end)

test("after a reload a quest the player picked stays; the guide's own quest is still the guide's", function()
	start({ logRow(33), logRow(34) }, { log = { { title = "Wolves", id = 33 }, { title = "More Wolves", id = 34 } } })
	eq(W.superTracked, 33, "the guide's quest")
	reloadUI(1)
	advance(1)
	W.quests[1].complete = true
	changed()
	eq(HB.Guide.Current().id, "turnin:33", "")
	eq(W.superTracked, 33, "still the guide's: moved on to the turn-in (the same quest)")
	W.superTracked = 77
	reloadUI(1)
	advance(1)
	eq(W.superTracked, 77, "the player's pick stays after a reload")
end)

test("no steps left: the guide's pin goes; the same step coming back gets it again", function()
	start({ { id = 1, questLevel = 8, givers = at(52, 50) } })
	eq(W.waypoint.position.x, 0.52, "the guide's pin")
	W.levels = { player = 11 }
	fire("PLAYER_LEVEL_UP", 11)
	advance(1)
	eq(steps(), "", "8 is under the band now")
	eq(W.waypoint, nil, "the pin goes")
	W.levels = { player = 10 }
	fire("PLAYER_LEVEL_UP", 10)
	advance(1)
	eq(steps(), "accept:1", "")
	eq(W.waypoint.position.x, 0.52, "the pin again")
end)

-- the tracker's shown lines
local function tracker()
	local out = {}
	for _, b in ipairs(HB.Test.QuestTrackerLines()) do out[#out + 1] = b.text.text end
	return out
end
local function skipButton() return HB.Test.QuestTracker().skip end

test("the tracker shows the guide: the current step with Skip, then the next three", function()
	start({ { id = 1, name = "Lost Pages", questLevel = 10, givers = at(52, 50) },
		{ id = 2, name = "Bear Hides", questLevel = 10, givers = at(53, 50) },
		{ id = 3, questLevel = 10, givers = at(60, 50) }, { id = 4, questLevel = 10, givers = at(65, 50) },
		{ id = 5, questLevel = 10, givers = at(70, 50) }, { id = 6, questLevel = 10, givers = at(75, 50) } })
	advance(1)
	eq(table.concat(tracker(), ";"), "Guide;Take: Lost Pages, Bear Hides;  Take: Quest 3;  Take: Quest 4;  Take: Quest 5",
		"a run names both quests; only three next")
	eq(HB.Test.QuestTracker():IsShown(), true, "shown with nothing watched")
	eq(skipButton():IsShown(), true, "Skip")
	eq(skipButton().step.id, "accept:1,2", "for the current step")
	local row = HB.Test.QuestTrackerLines()[2]
	eq(row:GetWidth() + 4 + skipButton():GetWidth(), HB.Test.QuestTracker().content:GetWidth(), "the row ends where Skip starts: no shared click area")
	eq(row.text:GetWidth(), row:GetWidth(), "the text fits the row")
end)

test("Skip drops the step's quests for this character, also after a reload; /hb guide unskip brings them back", function()
	start({ { id = 1, questLevel = 10, givers = at(52, 50) }, { id = 2, questLevel = 10, givers = at(53, 50) },
		{ id = 3, questLevel = 10, givers = at(60, 50) } })
	advance(1)
	skipButton().scripts.OnClick(skipButton())
	advance(1)
	eq(steps(), "accept:3", "both quests of the run skipped")
	eq(W.waypoint.position.x, 0.6, "the arrow on the new step")
	eq(tracker()[2], "Take: Quest 3", "the tracker follows")
	reloadUI(1)
	advance(1)
	eq(steps(), "accept:3", "kept after a reload")
	SlashCmdList.HAPLOBOX("guide unskip")
	advance(1)
	eq(steps(), "accept:1,2;accept:3", "back")
end)

test("a skipped quest leaves its run; the rest of the run stays", function()
	start({ { id = 1, questLevel = 10, givers = at(52, 50) }, { id = 2, name = "Bear Hides", questLevel = 10, givers = at(53, 50) } },
		{ before = function() HaploBoxCharDB = { guideSkips = { ["accept:1"] = true } } end })
	eq(steps(), "accept:2", "")
	eq(HB.Guide.Current().titles[1], "Bear Hides", "")
end)

test("a guide line used again for a watched quest has its full width, its click and no Skip", function()
	start({ logRow(33), { id = 1, questLevel = 10, givers = at(52, 50) } },
		{ log = { { title = "Wolves", id = 33, objs = { { 3, 10 } } } }, before = function() W.watched = { 33 } end })
	advance(1)
	eq(tracker()[2], "Take: Quest 1", "")
	local narrow = HB.Test.QuestTrackerLines()[2].text.width
	skipButton().scripts.OnClick(skipButton())
	advance(1)
	eq(tracker()[2], "Do: Wolves", "")
	skipButton().scripts.OnClick(skipButton())
	advance(1)
	eq(steps(), "", "every step skipped")
	eq(tracker()[1], "Wolves", "the watched quest")
	local lines = HB.Test.QuestTrackerLines()
	eq(lines[2].text.width > narrow, true, "the full width again")
	eq(lines[2]:GetWidth(), HB.Test.QuestTracker().content:GetWidth(), "the row too")
	eq(skipButton():IsShown(), false, "no Skip")
	W.superTracked = 0
	lines[1].scripts.OnClick(lines[1], "LeftButton")
	eq(W.superTracked, 33, "a click points the arrow at the quest")
end)

test("no guide section with the guides part off", function()
	start({ logRow(33), { id = 1, questLevel = 10, givers = at(52, 50) } },
		{ off = true, log = { { title = "Wolves", id = 33 } }, before = function() W.watched = { 33 } end })
	advance(1)
	eq(tracker()[1], "Wolves", "only the watched quest")
end)

test("with Zygor loaded the steps are worked out but the arrow is not touched; it says so once", function()
	start({ { id = 1, questLevel = 10, givers = at(52, 50) }, { id = 2, questLevel = 10, givers = at(60, 50) } },
		{ before = function() W.addonsLoaded = { ZygorGuidesViewerForever = true } end })
	eq(steps(), "accept:1;accept:2", "steps")
	accept(1)
	eq(HB.Guide.Current().id, "accept:2", "the next step")
	eq(W.superTracked, nil, "no quest arrow")
	eq(W.waypoint, nil, "no waypoint")
	eq(printedMatching("arrow is off while Zygor"), 1, "said once")
end)
