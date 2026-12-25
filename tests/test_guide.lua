-- Guide steps for one toon, worked out from a QuestieDB stub. The player: level 10, at
-- 50, 50 on map 1429 (area 12); area 13 is map 1431.

local WOLF, GUARD = 299, 301

local function at(x, y, area) return { { spawns = { [area or 12] = { { x, y } } } } } end

-- rows: quests to take (giverDB rows); log: { title, id, complete } of quests in the log,
-- each also a row, killing wolves and turned in at the guard
local function start(rows, opts)
	opts = opts or {}
	W.quests = opts.log or {}
	local npcs = { [WOLF] = { name = "Young Wolf", spawns = { [12] = { { 55, 50 } } } },
		[GUARD] = { name = "Guard", spawns = { [12] = { { 47, 50 } } } } }
	for id, def in pairs(opts.npcs or {}) do npcs[id] = def end
	giverDB(rows, { npcs = npcs, items = opts.items,
		zones = opts.zones or { base = "return { [12] = 1429, [13] = 1431 }", over = "return {}" },
	})
	W.map = { id = 1429, x = 0.5, y = 0.5, w = 3000, h = 2000 }
	W.clock = function() return 0 end   -- a rebuild ends in its first beat unless a test moves this clock
	if opts.team then party("Elya", "Nyra") end
	if opts.before then opts.before() end
	local db = opts.db or {}
	db.modules = opts.off and {} or opts.modules or { guides = true }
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
	eq(HB.Guide.Steps()[1].title, "More Wolves", "the current step names its quest")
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
	eq(HB.Guide.Steps()[1].id, "do:1", "the wolves at 55 before the giver of 33 at 30")
	eq(W.superTracked, 1, "the quest")
	W.quests[1].complete = true
	changed()
	eq(HB.Guide.Steps()[1].id, "turnin:1", "")
	eq(W.superTracked, 1, "still the quest: it is in the log")
end)

test("the arrow is left alone when the player picked another target, a quest or a new waypoint", function()
	start({ logRow(33), { id = 1, questLevel = 10, givers = at(52, 50) }, { id = 2, questLevel = 10, givers = at(60, 50) } },
		{ log = { { title = "Wolves", id = 33 } } })
	eq(HB.Guide.Steps()[1].id, "accept:1", "")
	W.waypoint = { uiMapID = 1429, position = { x = 0.1, y = 0.1 } }   -- another pin, still on the waypoint
	accept(1)
	eq(HB.Guide.Steps()[1].id ~= "accept:1", true, "a new step")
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
	eq(HB.Guide.Steps()[1].id, "do:33", "")
	eq(W.superTracked, 33, "the quest")
	W.waypoint = { uiMapID = 1429, position = { x = 0.1, y = 0.1 } }   -- a pin of the player's; the quest keeps the arrow
	W.quests = {}
	fire("QUEST_TURNED_IN", 33)
	advance(1)
	eq(HB.Guide.Steps()[1].id, "accept:1", "")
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
	eq(HB.Guide.Steps()[1].id, "do:1", "quest 1 names no objective places")
	eq(W.superTracked, 0, "the game's pick of the guide's quest is taken away")
	eq(W.waypoint, nil, "and the guide's pin")
end)

test("after a reload the guide still knows its own pin and moves it on", function()
	start({ { id = 1, questLevel = 10, givers = at(52, 50) }, { id = 2, questLevel = 10, givers = at(60, 50) } })
	eq(W.waypoint.position.x, 0.52, "at the first giver")
	reloadUI(1)
	advance(1)
	accept(1)
	eq(HB.Guide.Steps()[1].id, "accept:2", "")
	eq(W.waypoint.position.x, 0.6, "moved to the next giver")
end)

test("after a reload a quest the player picked stays; the guide's own quest is still the guide's", function()
	start({ logRow(33), logRow(34) }, { log = { { title = "Wolves", id = 33 }, { title = "More Wolves", id = 34 } } })
	eq(W.superTracked, 33, "the guide's quest")
	reloadUI(1)
	advance(1)
	W.quests[1].complete = true
	changed()
	eq(HB.Guide.Steps()[1].id, "turnin:33", "")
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

test("undo brings back only the last skip of the session, and only the keys it added", function()
	start({ { id = 1, questLevel = 10, givers = at(52, 50) }, { id = 2, questLevel = 10, givers = at(53, 50) },
		{ id = 3, questLevel = 10, givers = at(60, 50) }, { id = 4, questLevel = 10, givers = at(65, 50) } },
		{ before = function() HaploBoxCharDB = { guideSkips = { ["accept:1"] = true } } end })
	advance(1)
	eq(steps(), "accept:2;accept:3;accept:4", "quest 1 skipped before this session")
	eq(HB.Guide.CanUndo(), false, "nothing to undo yet")
	-- a step naming quest 1 again: its skip is not this one's, so undo leaves it
	HB.Guide.Skip({ kind = "accept", quests = { 1, 2 } })
	HB.Guide.Skip(HB.Guide.Steps()[1])
	advance(1)
	eq(steps(), "accept:4", "two skips")
	HB.Guide.UndoSkip()
	advance(1)
	eq(steps(), "accept:3;accept:4", "the last skip back")
	HB.Guide.UndoSkip()
	advance(1)
	eq(steps(), "accept:2;accept:3;accept:4", "the first back; quest 1 still skipped")
	eq(HB.Guide.CanUndo(), false, "nothing left to undo")
	HB.Guide.Skip(HB.Guide.Steps()[1])
	SlashCmdList.HAPLOBOX("guide unskip")
	eq(HB.Guide.CanUndo(), false, "unskip empties the undo list")
end)

test("a skipped quest leaves its run; the rest of the run stays", function()
	start({ { id = 1, questLevel = 10, givers = at(52, 50) }, { id = 2, name = "Bear Hides", questLevel = 10, givers = at(53, 50) } },
		{ before = function() HaploBoxCharDB = { guideSkips = { ["accept:1"] = true } } end })
	eq(steps(), "accept:2", "")
	eq(HB.Guide.Steps()[1].titles[1], "Bear Hides", "")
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
	eq(HB.Guide.Steps()[1].id, "accept:2", "the next step")
	eq(W.superTracked, nil, "no quest arrow")
	eq(W.waypoint, nil, "no waypoint")
	eq(printedMatching("arrow is off while Zygor"), 1, "said once")
end)

-- ---------------------------------------------------------------- the team

local function asks() return sentMatching("^V|%?|") end
local function lastAsk() local a = asks() return a[#a] and a[#a].msg end
local function reply(from, state, msg)
	local e, s = (msg or lastAsk()):match("^V|%?|(%d+)|(%d+)|")
	addon(from, "V|" .. e .. "|" .. s .. "|" .. state, "WHISPER")
end
local function payload(msg) return (msg or lastAsk()):match("^V|%?|%d+|%d+|(.+)|%d+$") end

-- a follower (Elya) asked by its leader about a step
local function asFollower(rows, log)
	W.me = "Elya"
	party("Haplo", "Nyra")
	W.quests = log or {}
	giverDB(rows, { zones = { base = "return { [12] = 1429 }", over = "return {}" } })
	login({ modules = { guides = true } }, standardTeam("Haplo"))
	advance(1)
end
local seqNo = 0
local function askMe(kind, ids)
	seqNo = seqNo + 1
	addon("Haplo", "V|?|50|" .. seqNo .. "|" .. kind .. "|" .. ids .. "|" .. GetServerTime(), "PARTY")
	advance(1)
	local a = sentMatching("^V|50|" .. seqNo .. "|")
	return a[1] and a[1].msg:match("|(%a+)$")
end

test("a toon answers for itself: done, behind, can never take it, unknown", function()
	asFollower({ { id = 1, questLevel = 10 }, { id = 2, questLevel = 10 }, { id = 3, requiredRaces = 8 },
		{ id = 4, questLevel = 10, exclusiveTo = { 5 } }, { id = 5, questLevel = 10 } },
		{ { title = "Quest 1", id = 1 }, { title = "Quest 5", id = 5 } })
	eq(askMe("accept", "1"), "done", "in the log: taken")
	eq(askMe("do", "1"), "behind", "objectives not done")
	eq(askMe("turnin", "1"), "behind", "not turned in")
	W.quests[1].complete = true
	eq(askMe("do", "1"), "done", "complete")
	eq(askMe("accept", "2"), "behind", "not taken")
	W.questsDone = { [2] = true }
	eq(askMe("turnin", "2"), "done", "turned in: ahead counts as done")
	eq(askMe("accept", "3"), "cannot", "another race's")
	eq(askMe("accept", "4"), "cannot", "the other quest of its pair is taken")
	eq(askMe("accept", "1,2"), "done", "a run: every quest done")
	eq(askMe("accept", "1,4,6"), "unknown", "quest 6 is not known to QuestieDB")
	W.questsDone = nil
	eq(askMe("accept", "2,1"), "behind", "a run: one behind")
	eq(askMe("accept", "0"), nil, "no quest 0")
	eq(askMe("accept", "1,2,3,4,5,6,7,8,9"), nil, "more quests than a run holds")
	W.quests = { { title = "Quest 1", id = 1 } }
	fire("QUEST_TURNED_IN", 5)
	advance(1)
	eq(askMe("turnin", "5"), "done", "turned in a moment ago, before the game flags it")
end)

-- the leader's first ask settles; then a fresh ask about the head goes out now
local function settle()
	advance(3)
	HB.Notify("TeamQuestsChanged", "Elya")
end

local function teamRows(n, first)
	local rows = {}
	for i = 1, n do rows[i] = { id = (first or 0) + i, questLevel = 10, givers = at(50 + 8 * i, 50) } end
	return rows
end

test("the leader's step waits for every toon, names who is behind, and moves on when all are past it", function()
	start(teamRows(2), { team = true })
	settle()
	eq(payload(), "accept|1", "the team is asked about the head")
	reply("Elya", "done")
	advance(3)
	eq(table.concat(HB.Guide.Waiting(), ","), "Haplo,Nyra", "the leader has not taken it; Nyra did not answer")
	eq(tracker()[3], "  Waiting for: Haplo, Nyra", "")
	accept(1)
	HB.Notify("TeamQuestsChanged", "Elya")
	reply("Elya", "done")
	reply("Nyra", "cannot")
	advance(3)
	eq(HB.Guide.Steps()[1].id, "accept:2", "everyone past it: the next step")
	eq(payload(), "accept|2", "asked about the next one")
	eq(tracker()[3], "  Asking the team", "no answers yet")
end)

test("a switch of the quest facts' source starts the team's queue again with the new source's steps, and tells the team", function()
	start(teamRows(2), { team = true })
	settle()
	eq(payload(), "accept|1", "QuestieDB's first quest")
	local function step() return sentMatching("^O|%d+|%d+|")[#sentMatching("^O|%d+|%d+|")].msg end
	ownFacts({ quests = { [600] = { level = 10, minLevel = 8, starts = { npcs = { 9100 } } } },
		npcs = { [9100] = { name = "Recorded Giver", points = { { 1429, 0.52, 0.5 } } } }, objects = {}, items = {} })
	HB.SetOption("questFacts", "haplobox")
	eq(steps(), "accept:600", "own facts' step at once, though the team was still on QuestieDB's")
	assert(step():find("^O|%d+|%d+|accept|600|"), "the followers are sent it: " .. step())
	settle()
	eq(payload(), "accept|600", "the team is asked about it")
	HB.SetOption("questFacts", "questie")
	eq(HB.Guide.Steps()[1].id, "accept:1", "QuestieDB's again")
	assert(step():find("^O|%d+|%d+|accept|1|"), "sent: " .. step())
	settle()
	eq(payload(), "accept|1", "asked about it")
end)

test("a switch of the quest facts' source works the logged quests' steps out from the new source at once", function()
	start({ logRow(1) }, { team = true, log = { { title = "Quest 1", id = 1 }, { title = "Six Hundred", id = 600 } } })
	settle()
	eq(steps(), "do:1", "QuestieDB knows quest 1 only")
	ownFacts({ quests = { [600] = { level = 10, minLevel = 8, objectives = { { type = "monster", objectId = 9100, amount = 2 } },
		ends = { npcs = { 9100 } } } },
		npcs = { [9100] = { name = "Recorded Wolf", points = { { 1429, 0.52, 0.5 } } } }, objects = {}, items = {} })
	HB.SetOption("questFacts", "haplobox")
	eq(steps(), "do:600", "own facts know quest 600 only: no step of quest 1 left")
	advance(1)
	eq(steps(), "do:600", "the next frame keeps it")
	HB.SetOption("questFacts", "questie")
	eq(steps(), "do:1", "back")
	advance(1)
	eq(steps(), "do:1", "and stays")
end)

test("a switch of the quest facts' source in combat moves a hand-in step to the new source too", function()
	start({ logRow(1) }, { log = { { title = "Quest 1", id = 1, complete = true }, { title = "Six Hundred", id = 600, complete = true } } })
	eq(steps(), "turnin:1", "QuestieDB's hand-in")
	ownFacts({ quests = { [600] = { level = 10, minLevel = 8, objectives = {}, ends = { npcs = { 9100 } } } },
		npcs = { [9100] = { name = "Recorded Guard", points = { { 1429, 0.48, 0.5 } } } }, objects = {}, items = {} })
	W.combat = true
	HB.SetOption("questFacts", "haplobox")
	eq(steps(), "turnin:600", "own facts' hand-in at once")
	advance(1)
	W.combat = false
	eq(steps(), "turnin:600", "and after combat")
end)

-- the guide window's lines (the Guide window part on too)
local function windowLines()
	SlashCmdList.HAPLOBOX("guide window")
	local win = HB.Test.GuideWindow()
	if not win:IsShown() then SlashCmdList.HAPLOBOX("guide window") end
	win.scripts.OnShow(win)
	local out = { win.head:IsShown() and win.head.text or nil }
	for _, fs in ipairs(win.lines) do if fs:IsShown() then out[#out + 1] = fs.text end end
	return out
end
local function teamLines()
	local out = {}
	for _, l in ipairs(windowLines()) do if l:find(": ") and l:find("|c", 1, true) == 1 then out[#out + 1] = l end end
	return table.concat(out, ";")
end
local function coloured(name) return HB.Style.ClassText(HB.ClassOf(name), name) end

test("the guide window names each team toon's answer about the current step on the leader", function()
	start(teamRows(2), { team = true, modules = { guides = true, guidewindow = true } })
	settle()
	eq(teamLines(), "", "a fresh ask runs: no answers shown")
	reply("Elya", "done")
	advance(3)
	eq(teamLines(), coloured("Elya") .. ": |cff4ce64cdone|r;" .. coloured("Nyra") .. ": no answer", "one done, one silent")
	accept(1)
	HB.Notify("TeamQuestsChanged", "Elya")
	reply("Elya", "behind")
	reply("Nyra", "cannot")
	advance(3)
	eq(teamLines(), coloured("Elya") .. ": to take;" .. coloured("Nyra") .. ": cannot take it", "behind on an accept step; cannot")
end)

test("the guide window drops the answers while a new ask about the same step runs", function()
	start(teamRows(2), { team = true, modules = { guides = true, guidewindow = true } })
	settle()
	reply("Elya", "done")
	advance(3)
	assert(HB.Guide.TeamStates(), "answers in")
	HB.Notify("TeamQuestsChanged", "Elya")
	eq(payload(), "accept|1", "asked again")
	eq(HB.Guide.TeamStates(), nil, "the old answers are gone while it runs")
	eq(teamLines(), "", "no team lines")
	local asking = false
	for _, l in ipairs(windowLines()) do if l == "Asking the team" then asking = true end end
	eq(asking, true, "the window says it asks")
	reply("Elya", "done")
	advance(3)
	eq(teamLines(), coloured("Elya") .. ": |cff4ce64cdone|r;" .. coloured("Nyra") .. ": no answer", "the new answers")
end)

test("the guide window: a do step's toon behind shows its objectives from its report", function()
	start({ logRow(33) }, { team = true, modules = { guides = true, guidewindow = true }, log = { { title = "Wolves", id = 33, objs = { { 1, 5 } } } } })
	addon("Elya", "U|5|1|" .. GetServerTime() .. "|1|1|#33:0:3/5#", "WHISPER")
	settle()
	reply("Elya", "behind")
	reply("Nyra", "unknown")
	advance(3)
	eq(teamLines(), coloured("Elya") .. ": 3/5;" .. coloured("Nyra") .. ": not known", "")
end)

test("the guide window shows no team lines with the team mode off", function()
	start(teamRows(2), { team = true, modules = { guides = true, guidewindow = true }, db = { guideTeam = false } })
	settle()
	eq(teamLines(), "", "team mode off")
end)

test("the guide window shows no team lines on a follower", function()
	start(teamRows(2), { team = true, modules = { guides = true, guidewindow = true },
		before = function() W.me = "Elya" party("Haplo", "Nyra") end })
	settle()
	assert(not HB.IAmLeader(), "a follower")
	eq(teamLines(), "", "its own state only: the directions")
end)

test("a run taken or handed in a quest at a time stays one step; the rest is not queued again", function()
	start({ logRow(33), logRow(34), { id = 1, questLevel = 10, givers = at(80, 50) }, { id = 2, questLevel = 10, givers = at(80.5, 50) } },
		{ team = true, log = { { title = "Wolves", id = 33, complete = true }, { title = "More Wolves", id = 34, complete = true } } })
	settle()
	eq(steps(), "turnin:33,34;accept:1,2", "")
	table.remove(W.quests, 1)
	fire("QUEST_TURNED_IN", 33)
	advance(1)
	eq(steps(), "turnin:33,34;accept:1,2", "34 left in the new order: not a step of its own")
	table.remove(W.quests, 1)
	fire("QUEST_TURNED_IN", 34)
	advance(3)   -- the leader's own change: asked again
	reply("Elya", "done")
	reply("Nyra", "done")
	advance(3)
	eq(HB.Guide.Steps()[1].id, "accept:1,2", "handed in by all (the leader's turn-ins count before the game flags them)")
	accept(1)
	eq(steps(), "accept:1,2;do:1", "2 left to take: not a step of its own")
end)

test("a quest that starts for the whole group is marked as an escort", function()
	start({ { id = 1, name = "Protect", questLevel = 10, flags = 2, givers = at(52, 50) } })
	advance(1)
	eq(tracker()[2], "Take: Protect (escort)", "")
end)

test("a step the leader finished stays queued for the team; two steps ahead clear in order", function()
	start(teamRows(2), { team = true })
	settle()
	-- the leader takes both before the team answers
	accept(1)
	accept(2)
	eq(HB.Guide.Steps()[1].id, "accept:1", "still the first accept step")
	HB.Notify("TeamQuestsChanged", "Elya")
	reply("Elya", "done")
	reply("Nyra", "behind")
	advance(3)
	eq(HB.Guide.Steps()[1].id, "accept:1", "Nyra is behind: it stays")
	HB.Notify("TeamQuestsChanged", "Nyra")
	reply("Elya", "done")
	reply("Nyra", "done")
	advance(3)
	eq(HB.Guide.Steps()[1].id, "accept:2", "the second, still queued though the leader has it")
	reply("Elya", "done")
	reply("Nyra", "done")
	advance(3)
	eq(HB.Guide.Steps()[1].id:match("^do:"), "do:", "then the leader's own next step")
end)

test("a change while the team is asked makes the answers stale: the same step is asked again", function()
	start(teamRows(2), { team = true })
	settle()
	accept(1)
	HB.Notify("TeamQuestsChanged", "Elya")
	local old = lastAsk()
	reply("Elya", "done")
	reply("Nyra", "done")
	addon("Elya", "U|5|1|" .. GetServerTime() .. "|1|1|#1:0:#", "WHISPER")   -- Elya's quest report changes
	advance(3)
	eq(HB.Guide.Steps()[1].id, "accept:1", "not released by stale answers")
	local new = lastAsk()
	eq(new ~= old and payload(new) == payload(old), true, "asked again about the same step")
	reply("Elya", "done", old)
	reply("Nyra", "done", old)
	advance(3)
	eq(HB.Guide.Steps()[1].id, "accept:1", "answers to the first ask do not count")
	HB.Notify("TeamQuestsChanged", "Nyra")
	reply("Elya", "done")
	reply("Nyra", "done")
	advance(3)
	eq(HB.Guide.Steps()[1].id, "accept:2", "fresh answers: moved on")
end)

test("a run fits one message: at most eight quests; every quest stays in a step and the team moves on", function()
	local rows = {}
	for i = 1, 10 do rows[i] = { id = i, questLevel = 10, givers = at(52, 50) } end
	start(rows, { team = true })
	settle()
	eq(steps(), "accept:1,2,3,4,5,6,7,8;accept:9,10", "split")
	eq(#lastAsk() < 255, true, "the ask fits")
	eq(payload(), "accept|1,2,3,4,5,6,7,8", "")
	for i = 1, 10 do W.quests[i] = { title = "Quest " .. i, id = i } end
	fire("QUEST_ACCEPTED", 1)
	advance(3)   -- the leader's own change made the open ask stale: asked again
	reply("Elya", "done")
	reply("Nyra", "done")
	advance(3)
	eq(HB.Guide.Steps()[1].id, "accept:9,10", "the rest of the givers")
	eq(payload(), "accept|9,10", "")
end)

test("with the team mode, undo puts the restored step back at the queue's head and the team is asked about it", function()
	start(teamRows(3), { team = true })
	settle()
	local first = HB.Guide.Steps()[1].id
	HB.Guide.Skip(HB.Guide.Steps()[1])
	advance(1)
	local second = HB.Guide.Steps()[1].id
	assert(second ~= first, "skipped")
	local n = #asks()
	HB.Guide.UndoSkip()
	advance(1)
	eq(HB.Guide.Steps()[1].id, first, "the restored step leads again")
	eq(HB.Guide.Steps()[2].id, second, "the rest of the queue as it was")
	local count = 0
	for _, s in ipairs(HB.Guide.Steps()) do if s.id == first then count = count + 1 end end
	eq(count, 1, "once in the queue")
	assert(#asks() > n, "the team asked about the restored step")
end)

test("a toon that left no longer counts; Skip takes the head off the queue; the team mode off is the solo guide", function()
	start(teamRows(3), { team = true })
	settle()
	accept(1)
	advance(3)   -- the leader's own change made the open ask stale: asked again
	reply("Elya", "done")
	advance(3)
	eq(table.concat(HB.Guide.Waiting(), ","), "Nyra", "")
	party("Elya")
	fire("GROUP_ROSTER_UPDATE")
	eq(HB.Guide.Waiting(), "asking", "the names were for the old group")
	advance(1)
	reply("Elya", "done")
	advance(3)
	eq(HB.Guide.Steps()[1].id, "accept:2", "Nyra left: only Elya counts")
	HB.Guide.Skip(HB.Guide.Steps()[1])
	advance(1)
	eq(HB.Guide.Steps()[1].id, "accept:3", "skipped")
	local n = #asks()
	HB.SetOption("guideTeam", false)
	advance(4)
	eq(HB.Guide.Waiting(), nil, "no team mode")
	eq(steps(), "accept:3;do:1", "the solo guide (quest 1 has no objective places)")
	eq(#asks(), n, "nobody asked")
end)

-- ---------------------------------------------------------------- the pick
local function continent()
	W.mapInfo = {
		[1415] = { name = "Eastern Kingdoms", mapType = 2 },
		[1429] = { name = "Elwynn Forest", mapType = 3, parentMapID = 1415 },
		[1431] = { name = "Duskwood", mapType = 3, parentMapID = 1415 },
		[1433] = { name = "Redridge Mountains", mapType = 3, parentMapID = 1415 },
		[1414] = { name = "Kalimdor", mapType = 2 },
		[1438] = { name = "Teldrassil", mapType = 3, parentMapID = 1414 },
	}
	W.zones = { [1415] = { 1429, 1431, 1433 }, [1414] = { 1438 } }
end
local function zoneNames()
	local out = {}
	for _, z in ipairs(HB.Guide.Zones()) do out[#out + 1] = z.name end
	return table.concat(out, ",")
end

test("the picker's zones: the toon's continent by name, with or without steps there, and a saved zone from elsewhere", function()
	start({ { id = 1, questLevel = 10, givers = at(52, 50) } }, { before = continent })
	eq(zoneNames(), "Duskwood,Elwynn Forest,Redridge Mountains", "the continent's zones")
	HB.Guide.SetPick({ map = 1433 })
	eq(HB.Guide.Pick().map, 1433, "a zone with no steps in the band can be picked")
	HB.Guide.SetPick({ map = 1438 })
	eq(zoneNames(), "Duskwood,Elwynn Forest,Redridge Mountains,Teldrassil", "the saved zone from another continent stays")
end)

test("a picked zone comes first, in level order, while the toon stands elsewhere", function()
	local rows = {
		{ id = 1, questLevel = 10, givers = at(52, 50) },
		{ id = 2, questLevel = 10, givers = at(30, 50, 13) },
		{ id = 3, questLevel = 9, givers = at(70, 50, 13) },
	}
	start(rows, { before = continent })
	eq(steps(), "accept:1;accept:3;accept:2", "the default: the toon's map first")
	HB.Guide.SetPick({ map = 1431 })
	eq(steps(), "accept:3;accept:2;accept:1", "the picked map first, lowest level first")
	eq(HaploBoxCharDB.guidePick.map, 1431, "saved per character")
	reloadUI(1)
	advance(1)
	eq(steps(), "accept:3;accept:2;accept:1", "still after a reload")
	HB.Guide.SetPick(nil)
	eq(steps(), "accept:1;accept:3;accept:2", "back to the default")
	eq(HaploBoxCharDB.guidePick, nil, "nothing saved")
end)

test("picking a zone takes a quest's place there, and the arrow follows it", function()
	start({ { id = 1, questLevel = 10, givers = { { spawns = { [12] = { { 52, 50 } }, [13] = { { 40, 40 } } } } } } }, { before = continent })
	eq(W.waypoint.uiMapID .. " " .. W.waypoint.position.x, "1429 0.52", "the giver on the toon's map")
	HB.Guide.SetPick({ map = 1431 })
	eq(steps(), "accept:1", "the same step")
	eq(HB.Guide.Steps()[1].place.map, 1431, "at its place on the picked map")
	eq(W.waypoint.uiMapID .. " " .. W.waypoint.position.x, "1431 0.4", "the arrow moved")
	W.waypoint = { uiMapID = 1429, position = { x = 0.1, y = 0.1 } }   -- the player's own pin
	HB.Guide.SetPick(nil)
	eq(W.waypoint.position.x, 0.1, "a target the player picked stays")
end)

test("a picked level band takes that band's quests; a stored pick the client does not take is ignored", function()
	start({
		{ id = 1, questLevel = 10, givers = at(52, 50) },
		{ id = 2, questLevel = 3, givers = at(54, 50) },
	})
	eq(steps(), "accept:1", "the default band 8-13")
	HB.Guide.SetPick({ min = 1, max = 5 })
	eq(steps(), "accept:2", "the band 1-5")
	eq(W.waypoint.position.x, 0.54, "the arrow at its giver")
	HB.Guide.SetPick({ min = 40, max = 45 })
	eq(steps(), "", "a band with no quest")
	eq(W.waypoint, nil, "the guide's waypoint goes with its step")
	HaploBoxCharDB.guidePick = { map = 0.5, min = 5, max = 2 }
	eq(HB.Guide.Pick(), nil, "no whole map, a band upside down: the default")
end)

test("a new pick starts the team's queue again", function()
	start({
		{ id = 1, questLevel = 10, givers = at(52, 50) },
		{ id = 3, questLevel = 9, givers = at(70, 50, 13) },
	}, { team = true, before = continent })
	eq(HB.Guide.Steps()[1].id, "accept:1", "the head")
	HB.Guide.SetPick({ map = 1431 })
	eq(HB.Guide.Steps()[1].id, "accept:3", "the picked zone's step heads the queue")
end)

test("with the guide arrow on, the game's waypoint is left alone; a quest the player or the game picked stays", function()
	start({ { id = 1, questLevel = 10, givers = at(52, 50) } }, { modules = { guides = true, guidearrow = true } })
	eq(steps(), "accept:1", "")
	eq(W.waypoint, nil, "no pin")
	eq(W.onWaypoint == true, false, "no marker")
	W.superTracked = 1   -- the game picks the quest it just accepted, one of the step's
	accept(1)
	eq(HB.Guide.Steps()[1].id, "do:1", "")
	eq(W.superTracked, 1, "not the guide's to take away")
end)

test("switching the guide arrow on lets go of the guide's own pin and quest, not the player's", function()
	start({ { id = 1, questLevel = 10, givers = at(52, 50) } })
	eq(W.waypoint.position.x, 0.52, "the guide's pin")
	HB.db.modules.guidearrow = true
	reloadUI(1)
	advance(1)
	eq(W.waypoint, nil, "the guide's pin goes")
	start({ logRow(33) }, { log = { { title = "Wolves", id = 33 } } })
	eq(W.superTracked, 33, "the guide's quest")
	HB.db.modules.guidearrow = true
	reloadUI(1)
	advance(1)
	eq(W.superTracked, 0, "the guide's quest goes")
	W.waypoint, W.onWaypoint = { uiMapID = 1429, position = { x = 0.1, y = 0.1 } }, true
	W.superTracked = 0
	HB.db.guideArrowGameWaypoint = false
	reloadUI(1)
	advance(1)
	eq(W.waypoint.position.x, 0.1, "the player's pin stays")
end)

test("with the arrow on, 'Also use the game's waypoint' sets it as without the arrow", function()
	start({ { id = 1, questLevel = 10, givers = at(52, 50) } }, { modules = { guides = true, guidearrow = true } })
	eq(W.waypoint, nil, "off: no pin")
	HB.db.guideArrowGameWaypoint = true
	HB.Notify("SettingChanged", "guideArrowGameWaypoint")
	advance(1)
	eq(W.waypoint.position.x, 0.52, "on: the pin at the giver")
	eq(W.onWaypoint, true, "and the marker")
	HB.db.guideArrowGameWaypoint = false
	HB.Notify("SettingChanged", "guideArrowGameWaypoint")
	advance(1)
	eq(W.waypoint, nil, "off again: the guide's pin goes")
end)

test("switching the guide arrow on with no step left still lets go of the guide's pin", function()
	start({ { id = 1, questLevel = 8, givers = at(52, 50) } })
	eq(W.waypoint.position.x, 0.52, "the guide's pin")
	W.levels = { player = 11 }   -- 8 is under the band after the reload: no step
	HB.db.modules.guidearrow = true
	reloadUI(1)
	advance(1)
	eq(steps(), "", "no step")
	eq(W.waypoint, nil, "the guide's pin goes")
end)

-- ---------------------------------------------------------------- the leader's step on a follower

local function leaderSays(seq, rest, epoch, from, channel)
	addon(from or "Haplo", "O|" .. (epoch or 60) .. "|" .. seq .. "|" .. rest, channel or "PARTY")
	advance(1)
end
local function followerSteps()
	asFollower({ { id = 1, questLevel = 10, givers = at(52, 50) }, { id = 2, questLevel = 10, givers = at(60, 50) } })
	eq(steps(), "accept:1;accept:2", "its own steps")
end

test("a follower shows the leader's step first, then its own, and its arrow points there", function()
	followerSteps()
	leaderSays(1, "do|7|1429|0.3000|0.4000|area|-")
	local s = HB.Guide.Steps()[1]
	eq(steps(), "do:7;accept:1;accept:2", "the leader's step first")
	eq(s.leader, true, "marked as the leader's")
	eq(s.place.x .. "," .. s.place.y, "0.3,0.4", "its place")
	eq(W.waypoint.position.x, 0.3, "the arrow at the leader's step")
	leaderSays(2, "accept|2|1429|0.6000|0.5000|npc|-")
	eq(steps(), "accept:2;accept:1", "the same step once")
end)

test("a step that keeps its ID but moves is pointed at again", function()
	followerSteps()
	leaderSays(1, "do|7|1429|0.3000|0.4000|area|-")
	eq(W.waypoint.position.x, 0.3, "")
	leaderSays(2, "do|7|1429|0.7000|0.4000|area|-")
	eq(HB.Guide.Steps()[1].place.x, 0.7, "the new place")
	eq(W.waypoint.position.x, 0.7, "the pin moved")
end)

test("only a newer step from the stored leader counts; a reload's new epoch does", function()
	followerSteps()
	leaderSays(5, "do|7|-|-|-|-|-")
	leaderSays(4, "do|8|-|-|-|-|-")
	eq(HB.Guide.Steps()[1].id, "do:7", "an older sequence is ignored")
	leaderSays(5, "do|8|-|-|-|-|-")
	eq(HB.Guide.Steps()[1].id, "do:7", "the same sequence too")
	W.partyLeader = "Nyra"   -- the game's crown on another toon
	leaderSays(9, "do|9|-|-|-|-|-", 60, "Nyra")
	eq(HB.Guide.Steps()[1].id, "do:7", "not from the crown, only from HaploBox's leader")
	leaderSays(6, "do|8|-|-|-|-|-", 60, "Haplo", "WHISPER")
	eq(HB.Guide.Steps()[1].id, "do:7", "not by whisper")
	leaderSays(1, "do|8|-|-|-|-|-", 61)
	eq(HB.Guide.Steps()[1].id, "do:8", "the leader reloaded: a new epoch from sequence 1")
	eq(HB.Guide.Steps()[1].place, nil, "no place")
end)

test("none clears the leader's step; a lead change, leaving the group and silence drop it", function()
	followerSteps()
	leaderSays(1, "do|7|-|-|-|-|-")
	leaderSays(2, "none")
	eq(steps(), "accept:1;accept:2", "none: its own steps")
	leaderSays(3, "do|7|-|-|-|-|-")
	HB.SetLeaderName("Nyra")
	fire("PARTY_LEADER_CHANGED")
	advance(1)
	eq(steps(), "accept:1;accept:2", "a new leader: dropped")
	HB.SetLeaderName("Haplo")
	leaderSays(4, "do|7|-|-|-|-|-")
	party("Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	eq(steps(), "accept:1;accept:2", "the leader left the group: dropped")
	party("Haplo", "Nyra")
	leaderSays(5, "do|7|-|-|-|-|-")
	advance(88)
	eq(HB.Guide.Steps()[1].id, "do:7", "still held")
	advance(2)
	eq(steps(), "accept:1;accept:2", "90 s without a message: expired")
end)

test("a late joiner asks for the step; the leader answers with the same step, again every 30 s", function()
	followerSteps()   -- asked at login (the login clears the sent list)
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	eq(#sentMatching("^O|%?$"), 1, "asked when the group changed")
	changed()
	eq(#sentMatching("^O|%?$"), 1, "not again within 5 s")
	leaderSays(1, "none")
	advance(6)
	changed()
	eq(#sentMatching("^O|%?$"), 1, "not while it holds the leader's answer")

	W.me = "Haplo"
	start(teamRows(2), { team = true })
	local function sent() return sentMatching("^O|%d+|%d+|") end
	local n0 = #sent()
	assert(n0 >= 1, "the leader sent its step after the reload")
	addon("Elya", "O|?", "PARTY")
	addon("Nyra", "O|?", "PARTY")
	advance(1)
	local a = sent()
	eq(#a, n0 + 1, "answered once for two asks within a second")
	local first = a[#a].msg
	assert(first:find("^O|%d+|%d+|accept|1|"), "its current step: " .. first)
	addon("Nyra", "O|?", "PARTY")
	advance(1)
	local b = sent()
	eq(#b, n0 + 2, "answered again")
	local again = b[#b].msg
	eq(again:match("^O|%d+|%d+|(.+)$"), first:match("^O|%d+|%d+|(.+)$"), "the same step")
	eq(again:match("^O|(%d+)|"), first:match("^O|(%d+)|"), "the same epoch")
	eq(tonumber(again:match("^O|%d+|(%d+)|")), tonumber(first:match("^O|%d+|(%d+)|")) + 1, "the next sequence")
	local beats = 0
	for _, t in ipairs(W.tickers) do
		if t.every == 30 and not t.cancelled then t.fn() beats = beats + 1 end
	end
	eq(beats, 1, "one 30 s resend timer")
	eq(#sent(), n0 + 3, "sent again on its beat")
	advance(1)
	HB.db.guideTeam = false
	HB.Notify("SettingChanged", "guideTeam")
	advance(1)
	local last = sent()[#sent()].msg
	assert(last:find("^O|%d+|%d+|none$"), "none once the team mode is off: " .. last)
	for _, t in ipairs(W.tickers) do if t.every == 30 then eq(t.cancelled, true, "the timer stops") end end
end)

test("the leader's step has no Skip on a follower: only the leader moves it on", function()
	followerSteps()
	leaderSays(1, "do|7|-|-|-|-|-")
	HB.Guide.Skip(HB.Guide.Steps()[1])
	advance(1)
	eq(HB.Guide.Steps()[1].id, "do:7", "skipping it does nothing")
	eq(HB.Guide.CanUndo(), false, "nothing to undo")
end)

test("a HaploBox handover drops the old leader's step without a game event", function()
	followerSteps()
	leaderSays(1, "do|7|-|-|-|-|-")
	HB.SetLeaderRaw("Nyra")
	HB.RefreshTeam()
	advance(1)
	eq(steps(), "accept:1;accept:2", "the old leader's step goes")
end)

test("after expiry an older message cannot bring an old step back; a newer one can", function()
	followerSteps()
	leaderSays(5, "do|7|-|-|-|-|-")
	advance(91)
	eq(steps(), "accept:1;accept:2", "expired")
	leaderSays(4, "do|8|-|-|-|-|-")
	eq(steps(), "accept:1;accept:2", "an older sequence stays out")
	leaderSays(6, "do|9|-|-|-|-|-")
	eq(HB.Guide.Steps()[1].id, "do:9", "a newer one is taken")
end)

test("a follower that leads for a while does not get the old leader's step back", function()
	followerSteps()
	leaderSays(1, "do|7|-|-|-|-|-")
	HB.SetLeaderRaw("Elya")
	HB.RefreshTeam()
	advance(1)
	HB.SetLeaderRaw("Haplo")
	HB.RefreshTeam()
	advance(1)
	eq(steps(), "accept:1;accept:2", "dropped while it led; no new message yet")
end)

-- ---------------------------------------------------------------- dungeons

-- QuestieDB's dungeon table: the Stockade (717), Razorfen Kraul (491, its quests under 1717),
-- Molten Core (2717, a raid: on no list of ours); entrances on area 12 (map 1429)
local function dungeonZones(rows)
	return { base = "return { [12] = 1429, [13] = 1431 }", over = "return {}", dungeons = rows or {
		[717] = { "The Stockade", nil, 1519, { { 12, 40, 60 } } },
		[491] = { "Razorfen Kraul", { 1717 }, 17, { { 12, 20, 80 }, { 99, 10, 10 } } },
		[2717] = { "Molten Core", nil, 51, { { 12, 30, 30 } } },
	} }
end
local function dungeonNames()
	local out = {}
	for _, d in ipairs(HB.QuestDB.Dungeons() or {}) do out[#out + 1] = d.name end
	return table.concat(out, ";")
end

test("dungeons: every dungeon is offered, also one with no quest for this toon; a raid is none", function()
	start({ { id = 4, questLevel = 10, zoneOrSort = 12, givers = at(55, 50) } }, { zones = dungeonZones() })
	eq(dungeonNames(), "Razorfen Kraul;The Stockade", "no quest in either; Molten Core left out")
	local rfk = HB.QuestDB.Dungeons()[1]
	eq(#rfk.entrances, 1, "an entrance on a map the client lacks is left out")
	eq(string.format("%d:%.2f,%.2f", rfk.entrances[1].map, rfk.entrances[1].x, rfk.entrances[1].y), "1429:0.20,0.80", "in 0-1 on map 1429")
end)

test("dungeons: one Forever added is offered with its entrance", function()
	start({ { id = 4, questLevel = 10, zoneOrSort = 12, givers = at(55, 50) } }, { zones = dungeonZones({
		[16919] = { "The Hall of Thanes", nil, 1537, { { 12, 27.63, 47.83 } } },
		[2717] = { "Molten Core", nil, 51, { { 12, 30, 30 } } },
	}) })
	eq(dungeonNames(), "The Hall of Thanes", "")
	local d = HB.QuestDB.Dungeons()[1]
	eq(string.format("%d:%.4f,%.4f", d.entrances[1].map, d.entrances[1].x, d.entrances[1].y), "1429:0.2763,0.4783", "")
end)

test("a dungeon pick takes its quests, also under its other area; raid, world, other faction, done and unknown left out", function()
	W.questsDone = { [6] = true }
	local rows = {
		{ id = 1, questLevel = 10, zoneOrSort = 717, givers = at(52, 50) },
		{ id = 2, questLevel = 10, zoneOrSort = 1717, givers = at(53, 50) },           -- Razorfen Kraul's other area
		{ id = 3, questLevel = 10, zoneOrSort = 2717, givers = at(54, 50) },           -- a raid area
		{ id = 4, questLevel = 10, zoneOrSort = 12, givers = at(55, 50) },             -- a world zone
		{ id = 5, questLevel = 10, zoneOrSort = 717, requiredRaces = 2, givers = at(56, 50) },   -- the other faction
		{ id = 6, questLevel = 10, zoneOrSort = 717, givers = at(57, 50) },            -- done
		{ id = 7, questLevel = 10, zoneOrSort = 9999, givers = at(58, 50) },           -- an area no table knows
		{ id = 8, questLevel = 10, zoneOrSort = 717, flags = 64, givers = at(59, 50) },   -- a raid quest
		{ id = 9, questLevel = 10, zoneOrSort = 717, flags = 72, givers = at(60, 50) },   -- raid among other flags
		{ id = 10, questLevel = 20, zoneOrSort = 717, givers = at(61, 50) },           -- above the band
		{ id = 13, questLevel = 12, requiredLevel = 12, zoneOrSort = 717, givers = at(62, 50) },   -- in the band, not yet takeable
	}
	start(rows, { zones = dungeonZones() })
	HB.Guide.SetPick({ dungeon = 717 })
	advance(1)
	eq(steps(), "accept:1", "the Stockade")
	HB.Guide.SetPick({ dungeon = 491 })
	advance(1)
	eq(steps(), "accept:2", "Razorfen Kraul, by its other area")
	W.questsDone = nil
end)

test("a dungeon pick: a quest in the log counts, a raid quest in the log does not; nothing left, no steps", function()
	local raid = logRow(12)
	raid.flags = 64
	local stock = logRow(11)
	stock.zoneOrSort, raid.zoneOrSort = 717, 717
	start({ stock, raid, { id = 4, questLevel = 10, zoneOrSort = 12, givers = at(55, 50) } }, { log = {}, zones = dungeonZones() })
	HB.Guide.SetPick({ dungeon = 717 })
	advance(1)
	eq(steps(), "accept:11", "to take; the raid quest left out")
	accept(11)
	accept(12)
	eq(steps(), "do:11", "in the log; the raid quest left out there too")
	W.quests = {}
	W.questsDone = { [11] = true, [12] = true }
	fire("QUEST_TURNED_IN", 11)
	advance(1)
	eq(steps(), "", "nothing left there: no steps, not the zone's")
	eq(HB.Guide.Pick().dungeon, 717, "still the dungeon")
	W.questsDone = nil
end)

test("dungeons: the client's name first, QuestieDB's else; a missing or changed table gives none", function()
	W.areaNames = { [717] = "Stormwind Stockade" }
	start({ { id = 1, questLevel = 10, zoneOrSort = 717, givers = at(52, 50) } }, { zones = dungeonZones() })
	eq(dungeonNames(), "Razorfen Kraul;Stormwind Stockade", "the client's name")
	W.areaNames = nil
	start({ { id = 1, questLevel = 10, zoneOrSort = 717, givers = at(52, 50) } },
		{ zones = { base = "return { [12] = 1429 }", over = "return {}" } })
	eq(HB.QuestDB.Dungeons(), nil, "no dungeon table")
	start({ { id = 1, questLevel = 10, zoneOrSort = 717, givers = at(52, 50) } },
		{ zones = dungeonZones({ [717] = { "The Stockade", "not a list", 1519, {} } }) })
	eq(HB.QuestDB.Dungeons(), nil, "a changed row")
	start({ { id = 1, questLevel = 10, zoneOrSort = 717, givers = at(52, 50) } },
		{ zones = dungeonZones({ [717] = { "The Stockade", nil, 1519, { { 12, "x", 60 } } } }) })
	eq(HB.QuestDB.Dungeons(), nil, "a changed entrance")
	start({ { id = 1, questLevel = 10, zoneOrSort = 717, givers = at(52, 50) } },
		{ zones = dungeonZones({ [717] = { "The Stockade", nil, 1519, { primary = { 12, 40, 60 } } } }) })
	eq(HB.QuestDB.Dungeons(), nil, "entrances keyed, not a list")
	W.areaNames = { [717] = "" }
	start({ { id = 1, questLevel = 10, zoneOrSort = 717, givers = at(52, 50) } }, { zones = dungeonZones() })
	eq(dungeonNames(), "Razorfen Kraul;The Stockade", "an empty client name: QuestieDB's")
	start({ { id = 1, questLevel = 10, zoneOrSort = 717, givers = at(52, 50) } },
		{ zones = dungeonZones({ [717] = { "", nil, 1519, {} } }) })
	eq(dungeonNames(), "area 717", "no name at all")
	W.areaNames = nil
end)

test("dungeons: QuestieDB's table is read once for many asks", function()
	start({ { id = 1, questLevel = 10, zoneOrSort = 717, givers = at(52, 50) } }, { zones = dungeonZones() })
	HB.QuestDB.Dungeons()
	local reads, get = 0, LibQuestieDB.Support.Get
	LibQuestieDB.Support.Get = function(name)
		if name == "ZoneDB" then reads = reads + 1 end
		return get(name)
	end
	for _ = 1, 5 do HB.QuestDB.Dungeons() end
	eq(reads, 0, "kept from the first read")
end)

-- ---------------------------------------------------------------- a dungeon pick

local function stockadeRow(id, extra)
	local r = logRow(id)
	r.zoneOrSort = 717
	for k, v in pairs(extra or {}) do r[k] = v end
	return r
end
local function pickStockade(rows, opts)
	opts = opts or {}
	opts.zones = opts.zones or dungeonZones()
	start(rows, opts)
	HB.Guide.SetPick({ dungeon = 717 })
	advance(1)
end
local function wp() return W.waypoint and (W.waypoint.uiMapID .. " " .. W.waypoint.position.x .. " " .. W.waypoint.position.y) end

test("a dungeon pick: its quests to take, then each one inside, then the hand-ins; other quests left out", function()
	pickStockade({
		{ id = 1, questLevel = 10, zoneOrSort = 717, givers = at(70, 50) },
		{ id = 4, questLevel = 10, zoneOrSort = 12, givers = at(52, 50) },   -- a zone quest
		stockadeRow(11), stockadeRow(14), logRow(15),
	}, { log = { { title = "Quest 11", id = 11 }, { title = "Quest 14", id = 14, complete = true }, { title = "Quest 15", id = 15 } } })
	eq(steps(), "accept:1;do:11;turnin:14", "take, inside, hand in; quest 4 and 15 are not the dungeon's")
	local inside = HB.Guide.Steps()[2].place
	eq(inside.kind .. " " .. inside.id .. " " .. inside.map .. " " .. inside.x .. " " .. inside.y, "dungeon 717 1429 0.4 0.6", "the entrance")
	eq(HB.QuestDB.Name("dungeon", 717), "The Stockade", "its name")
	eq(HaploBoxCharDB.guidePick.dungeon, 717, "saved per character")
	reloadUI(1)
	advance(1)
	eq(HB.Guide.Pick().dungeon .. " " .. tostring(HB.Guide.Pick().map), "717 nil", "kept over a reload, no zone with it")
	HB.Guide.SetPick(nil)
	advance(1)
	eq(steps():find("accept:4") ~= nil, true, "back to the zone guide")
end)

test("a dungeon pick with nothing for this toon stays that dungeon, with no steps", function()
	start({ { id = 4, questLevel = 10, zoneOrSort = 12, givers = at(52, 50) } }, { zones = dungeonZones() })
	HB.Guide.SetPick({ dungeon = 491 })
	advance(1)
	eq(steps(), "", "not the zone's quests")
	HB.Guide.SetPick({ dungeon = 2717 })
	eq(HB.Guide.Pick(), nil, "a raid is no dungeon pick")
end)

test("a step inside: the game's waypoint at the entrance outside, gone inside, back outside; the player's own kept", function()
	pickStockade({ stockadeRow(11) }, { log = { { title = "Quest 11", id = 11 } } })
	eq(steps(), "do:11", "")
	eq(wp(), "1429 0.4 0.6", "outside: at the entrance, not the quest")
	W.instance = true
	fire("PLAYER_ENTERING_WORLD")
	advance(1)
	eq(W.waypoint, nil, "inside: the guide's pin goes")
	W.instance = false
	fire("PLAYER_ENTERING_WORLD")
	advance(1)
	eq(wp(), "1429 0.4 0.6", "outside again: back")
	W.waypoint = { uiMapID = 1429, position = { x = 0.1, y = 0.1 } }   -- the player's own
	W.instance = true
	fire("PLAYER_ENTERING_WORLD")
	advance(1)
	eq(wp(), "1429 0.1 0.1", "the player's waypoint stays")
end)

test("a step inside with the guide arrow on: no game waypoint; the arrow to the entrance outside, none inside", function()
	pickStockade({ stockadeRow(11) }, { log = { { title = "Quest 11", id = 11 } },
		modules = { guides = true, guidearrow = true } })
	eq(W.waypoint, nil, "the game's waypoint only with its switch")
	local a = HB.Test.GuideArrow()
	eq(a.where.text, "The Stockade (no known way)", "outside: to the dungeon, over ground no toon walked")
	eq(a.icon:IsShown(), true, "")
	W.instance = true
	select(2, HB.Test.GuideArrow()).fn()
	eq(a.where.text, "Inside The Stockade", "")
	eq(a.icon:IsShown(), false, "no arrow inside")
	eq(a.distance.text, "", "")
end)

test("the leader sends its dungeon step with the dungeon place", function()
	pickStockade({ stockadeRow(11) }, { log = { { title = "Quest 11", id = 11 } }, team = true })
	eq(#sentMatching("do|11|1429|0.4000|0.6000|dungeon|717", "PARTY") > 0, true, "sent with the dungeon place")
end)

test("a follower shows the leader's dungeon step inside the dungeon in its window, and no arrow inside", function()
	W.me = "Elya"
	party("Haplo", "Nyra")
	giverDB({}, { zones = dungeonZones() })
	login({ modules = { guides = true, guidewindow = true, guidearrow = true } }, standardTeam("Haplo"))
	advance(1)
	leaderSays(1, "do|11|1429|0.4000|0.6000|dungeon|717")
	eq(steps(), "do:11", "the leader's step")
	local lines = table.concat(windowLines(), "|")
	eq(lines:find("Inside The Stockade", 1, true) ~= nil, true, "its window: " .. lines)
	local a, beat = HB.Test.GuideArrow()
	eq(a.where.text, "The Stockade", "outside: the arrow to the dungeon")
	W.instance = true
	beat.fn()
	eq(a.icon:IsShown(), false, "inside: no arrow")
end)

test("a dungeon with no known entrance: its steps inside have no place and no arrow, not the quest's own spot", function()
	local zones = dungeonZones()
	zones.dungeons[717][4] = {}
	start({ stockadeRow(11) }, { zones = zones, log = { { title = "Quest 11", id = 11 } }, modules = { guides = true, guidewindow = true } })
	HB.Guide.SetPick({ dungeon = 717 })
	advance(1)
	local s = HB.Guide.Steps()[1]
	eq(s.id .. " " .. tostring(s.place) .. " " .. tostring(s.dungeon), "do:11 nil 717", "no place, the dungeon kept")
	eq(W.waypoint, nil, "no pin at the quest's spawn")
	local lines = table.concat(windowLines(), "|")
	eq(lines:find("Inside The Stockade", 1, true) ~= nil, true, "the window still says where: " .. lines)
end)

test("the leader sends a dungeon step with no entrance known with the dungeon", function()
	local zones = dungeonZones()
	zones.dungeons[717][4] = {}
	pickStockade({ stockadeRow(11) }, { zones = zones, log = { { title = "Quest 11", id = 11 } }, team = true })
	eq(#sentMatching("do|11|%-|%-|%-|dungeon|717", "PARTY") > 0, true, "the leader sends the dungeon without a place")
end)

test("a follower gets a dungeon step without a place: inside the dungeon in its window, no pin", function()
	local zones = dungeonZones()
	W.me = "Elya"
	party("Haplo", "Nyra")
	giverDB({}, { zones = zones })
	login({ modules = { guides = true, guidewindow = true } }, standardTeam("Haplo"))
	advance(1)
	leaderSays(1, "do|11|-|-|-|dungeon|717")
	local s = HB.Guide.Steps()[1]
	eq(s.id .. " " .. tostring(s.place) .. " " .. tostring(s.dungeon), "do:11 nil 717", "")
	eq(W.waypoint, nil, "no pin")
	local lines = table.concat(windowLines(), "|")
	eq(lines:find("Inside The Stockade", 1, true) ~= nil, true, "its window: " .. lines)
end)

-- ---------------------------------------------------------------- dungeon wings

-- Dire Maul (2557), played in wings, with the rows of its East, West and North doors; the
-- Stockade (717) in none
local function wingZones()
	return { base = "return { [12] = 1429, [13] = 1431 }", over = "return {}", dungeons = {
		[2557] = { "Dire Maul", nil, 357, { { 12, 60, 30 } } },
		[10022] = { "Dire Maul", nil, 357, { { 12, 62.5, 24.9 } } },
		[10023] = { "Dire Maul", nil, 357, { { 12, 60.3, 31.3 } } },
		[10026] = { "Dire Maul", nil, 357, { { 12, 64.8, 30.2 } } },
		[717] = { "The Stockade", nil, 1519, { { 12, 40, 60 } } },
	} }
end
local PUSILLIN, TENDRIS, KNOT, GORDOK = 14354, 11489, 14338, 11501   -- East, West, North, North
local EAST, WEST, NORTH = 255701, 255702, 255703

local function wingStart(opts)
	opts = opts or {}
	opts.zones = wingZones()
	opts.npcs = { [TENDRIS] = { name = "Tendris", spawns = { [12] = { { 51, 52 } } } },
		[GORDOK] = { name = "Gordok", spawns = { [12] = { { 51, 52 } } } } }
	opts.items = { [8000] = { name = "Bark", npcDrops = { TENDRIS } }, [8001] = { name = "Tusk", npcDrops = { GORDOK } } }
	start({
		{ id = 1, questLevel = 10, zoneOrSort = 2557, objectives = { { { PUSILLIN } } } },             -- kill in the East
		{ id = 2, questLevel = 10, zoneOrSort = 2557, finishedBy = { { KNOT } } },                      -- hand in in the North
		{ id = 3, questLevel = 10, zoneOrSort = 2557, objectives = { {}, {}, { { 8000 } } } },          -- an item the West drops
		{ id = 4, questLevel = 10, zoneOrSort = 2557, startedBy = { {}, {}, { 8001 } } },               -- started by an item the North drops
		{ id = 5, questLevel = 10, zoneOrSort = 2557, objectives = { { { PUSILLIN }, { GORDOK } } } },  -- East and North
		{ id = 6, questLevel = 10, zoneOrSort = 2557, objectives = { { { WOLF } } } },                  -- no NPC of a wing
		{ id = 7, questLevel = 10, zoneOrSort = 2557, objectives = { { { PUSILLIN } } }, sourceItemId = 8000 },   -- its giver hands over an item the West drops
	}, opts)
end

local function questsShown()
	local out = {}
	for _, s in ipairs(HB.Guide.Steps()) do
		for _, id in ipairs(s.quests) do out[#out + 1] = id end
	end
	table.sort(out)
	return table.concat(out, ",")
end

test("dungeon wings: a dungeon played in wings is offered as its wings, each with its own id and door", function()
	wingStart()
	eq(dungeonNames(), "Dire Maul East;Dire Maul North;Dire Maul West;The Stockade", "the wings replace the dungeon")
	local d = {}
	for _, one in ipairs(HB.QuestDB.Dungeons()) do d[one.name] = one end
	eq(d["Dire Maul East"].id .. " " .. d["Dire Maul West"].id .. " " .. d["Dire Maul North"].id .. " " .. d["The Stockade"].id,
		EAST .. " " .. WEST .. " " .. NORTH .. " 717", "")
	local function door(name)
		local e = d[name].entrances[1]
		return string.format("%d:%.3f,%.3f", e.map, e.x, e.y)
	end
	eq(door("Dire Maul East") .. " " .. door("Dire Maul West") .. " " .. door("Dire Maul North"),
		"1429:0.648,0.302 1429:0.603,0.313 1429:0.625,0.249", "each its own door")
	eq(HB.QuestDB.Name("dungeon", WEST), "Dire Maul West", "named by its id")
	eq(HB.QuestDB.Name("dungeon", 2557), nil, "the whole dungeon is no pick")
end)

test("dungeon wings: a wing takes the quests that touch its NPCs; one touching none is in every wing, marked", function()
	wingStart()
	HB.Guide.SetPick({ dungeon = EAST })
	advance(1)
	eq(questsShown(), "1,5,6,7", "East: its kills, the one of two wings, the unknown one")
	HB.Guide.SetPick({ dungeon = WEST })
	advance(1)
	eq(questsShown(), "3,6", "West: the item its boss drops; not quest 7, whose giver hands that item over")
	HB.Guide.SetPick({ dungeon = NORTH })
	advance(1)
	eq(questsShown(), "2,4,5,6", "North: its hand-in NPC, its start item's dropper, the one of two wings")
	local text = HB.Guide.Text(HB.Guide.Steps()[1])
	eq(text:find("Quest 6 (wing not known)", 1, true) ~= nil, true, text)
	eq(text:find("Quest 5 (", 1, true), nil, "a quest with a known wing is not marked: " .. text)
	eq(HaploBoxCharDB.guidePick.dungeon, NORTH, "the wing saved")
	reloadUI(1)
	advance(1)
	eq(HB.Guide.Pick().dungeon, NORTH, "kept over a reload")
	HB.Guide.SetPick({ dungeon = 2557 })
	eq(HB.Guide.Pick(), nil, "the whole dungeon's area is no pick")
end)

test("dungeon wings: the leader sends a step inside a wing with the wing; a follower shows it inside that wing", function()
	W.questsDone = { [6] = true }
	wingStart({ team = true, log = { { title = "Quest 3", id = 3 } } })
	HB.Guide.SetPick({ dungeon = WEST })
	advance(1)
	eq(steps(), "do:3", "")
	local s = HB.Guide.Steps()[1]
	eq(s.dungeon .. " " .. s.place.id, WEST .. " " .. WEST, "the step and its place carry the wing")
	eq(#sentMatching("do|3|1429|0.6030|0.3130|dungeon|" .. WEST, "PARTY") > 0, true, "sent at the wing's door")
	W.me = "Elya"
	party("Haplo", "Nyra")
	giverDB({}, { zones = wingZones() })
	login({ modules = { guides = true, guidewindow = true } }, standardTeam("Haplo"))
	advance(1)
	leaderSays(1, "do|3|1429|0.6030|0.3130|dungeon|" .. WEST)
	local lines = table.concat(windowLines(), "|")
	eq(lines:find("Inside Dire Maul West", 1, true) ~= nil, true, "its window: " .. lines)
	eq(lines:find("not known", 1, true), nil, "a wing known: no mark")
end)

test("dungeon wings: a quest whose wing is not known is marked on the leader and, through its step, on a follower", function()
	W.questsDone = { [3] = true }
	wingStart({ team = true })
	HB.Guide.SetPick({ dungeon = WEST })
	advance(1)
	eq(steps(), "accept:6", "")
	eq(HB.Guide.Text(HB.Guide.Steps()[1]), "Take: Quest 6 (wing not known)", "")
	eq(#sentMatching("accept|6|1429|[%d.]+|[%d.]+|npc|%d+|6$", "PARTY") > 0, true, "the mark goes with the step")
	W.me = "Elya"
	party("Haplo", "Nyra")
	giverDB({ { id = 5, questLevel = 10 }, { id = 6, questLevel = 10 } }, { zones = wingZones() })
	login({ modules = { guides = true, guidewindow = true } }, standardTeam("Haplo"))
	advance(1)
	leaderSays(1, "accept|5,6|1429|0.5000|0.5000|npc|9001|6,9")
	eq(HB.Guide.Text(HB.Guide.Steps()[1]), "Take: quest 5, quest 6 (wing not known)", "a run: only the marked quest; one not in the step ignored")
	local lines = table.concat(windowLines(), "|")
	eq(lines:find("quest 6 (wing not known)", 1, true) ~= nil, true, "its window: " .. lines)
	leaderSays(2, "accept|5,6|1429|0.5000|0.5000|npc|9001")
	eq(HB.Guide.Text(HB.Guide.Steps()[1]), "Take: quest 5, quest 6", "no list: none marked")
end)

test("going in while the player tracks another quest: the guide's entrance pin goes, the player's quest stays", function()
	pickStockade({ stockadeRow(11) }, { log = { { title = "Quest 11", id = 11 }, { title = "Quest 77", id = 77 } } })
	eq(wp(), "1429 0.4 0.6", "the guide's pin at the entrance")
	C_SuperTrack.SetSuperTrackedQuestID(77)   -- the player's own choice
	W.instance = true
	fire("PLAYER_ENTERING_WORLD")
	advance(1)
	eq(W.waypoint, nil, "the guide's pin goes")
	eq(W.superTracked, 77, "the player's quest stays")
end)

test("a dungeon pick with the team: the leader's step waits for every toon; one that cannot take it is not waited for", function()
	pickStockade({
		{ id = 1, questLevel = 10, zoneOrSort = 717, givers = at(58, 50) },
		{ id = 2, questLevel = 10, zoneOrSort = 717, givers = at(90, 50) },
	}, { team = true })
	settle()
	eq(payload(), "accept|1", "the team is asked about the dungeon's first quest")
	reply("Elya", "done")
	advance(3)
	eq(table.concat(HB.Guide.Waiting(), ","), "Haplo,Nyra", "the leader has not taken it; Nyra did not answer")
	accept(1)
	HB.Notify("TeamQuestsChanged", "Elya")
	reply("Elya", "done")
	reply("Nyra", "cannot")
	advance(3)
	eq(HB.Guide.Steps()[1].id, "accept:2", "everyone past it: the next one")
	eq(payload(), "accept|2", "asked about it")
end)

test("guide window shows a multi-word name once before the objective", function()
	start({ logRow(33) }, { team = true, modules = { guides = true, guidewindow = true },
		log = { { title = "Wolves", id = 33, objs = { { 1, 5 } } } } })
	settle()
	reply("Elya", "behind")
	reply("Nyra", "unknown")
	advance(3)
	HB.Guide.TeamStates()[1].name = "Hapla Dawn"
	local lines = table.concat(windowLines(), ";")
	assert(lines:find("Hapla Dawn", 1, true), lines)
	assert(lines:find("Waiting for 3 of 3", 1, true), lines)
	assert(not lines:find(": Dawn ", 1, true), lines)
end)

-- ---------------------------------------------------------------- off on this character
test("switched off on this character: no steps, the guide's own pin goes, saved; on again points again", function()
	start({ { id = 1, questLevel = 10, givers = at(52, 50) } })
	eq(steps(), "accept:1", "")
	eq(W.onWaypoint, true, "the guide's pin")
	SlashCmdList.HAPLOBOX("guide off")
	eq(steps(), "", "no steps")
	eq(HB.Guide.Off(), true, "")
	eq(W.waypoint, nil, "its pin went")
	eq(HaploBoxCharDB.guideOff, true, "saved for the character")
	W.waypoint, W.onWaypoint = { uiMapID = 1429, position = { x = 0.1, y = 0.1 } }, true   -- the player's own
	changed()
	eq(W.waypoint.position.x, 0.1, "a pin of the player's own stays while off")
	reloadUI(1)
	advance(1)
	eq(steps(), "", "still off after a reload")
	W.waypoint, W.onWaypoint = nil, false
	SlashCmdList.HAPLOBOX("guide on")
	eq(steps(), "accept:1", "on: the steps")
	eq(W.waypoint and W.waypoint.position.x, 0.52, "and the pin again")
end)

test("off on the leader: it sends no step and asks nothing; off on a follower: it still answers", function()
	start(teamRows(2), { team = true })
	settle()
	eq(payload(), "accept|1", "asked while on")
	local before = #asks()
	HB.Guide.SetOff(true)
	local sent = sentMatching("^O|%d+|%d+|")
	eq(sent[#sent].msg:match("|(%a+)$"), "none", "the team is told: no step")
	settle()
	eq(#asks(), before, "no new ask")
	HB.Guide.SetOff(false)
	settle()
	eq(payload(), "accept|1", "on again: asked again")
	asFollower({ { id = 1, questLevel = 10 } }, { { title = "Quest 1", id = 1 } })
	HB.Guide.SetOff(true)
	eq(askMe("accept", "1"), "done", "a follower switched off answers")
	eq(#HB.Guide.Steps(), 0, "and shows no step, not the leader's either")
end)

test("any level: every quest the toon can take, also above the bands and below the default; none it cannot take yet", function()
	start({
		{ id = 1, questLevel = 3, givers = at(60, 50) },                        -- under the default band
		{ id = 2, questLevel = 63, requiredLevel = 10, givers = at(64, 50) },   -- above the highest level
		{ id = 3, questLevel = 12, requiredLevel = 11, givers = at(68, 50) },   -- not yet
	})
	eq(steps(), "", "the default band: none")
	HB.Guide.SetPick({ any = true })
	eq(steps(), "accept:1;accept:2", "any level")
	HB.Guide.SetPick({ any = true, min = 5, max = 9 })
	eq(HB.Guide.Pick().min, nil, "any level takes no band")
end)

-- ---------------------------------------------------------------- the route

-- an Alliance Human or a Horde Orc: the route rules are the same for both
local FACTIONS = { { "Alliance", { "Human", "Human", 1 } }, { "Horde", { "Orc", "Orc", 2 } } }
local function asFaction(f) return function() W.faction, W.race = f[1], f[2] end end

test("route: at one place the turn-ins come before the accepts there; nearest next from the toon, per faction", function()
	for _, f in ipairs(FACTIONS) do
		local row5 = logRow(5)
		start({ { id = 1, questLevel = 10, givers = at(51, 50) }, { id = 6, questLevel = 8, givers = at(47.3, 50) }, row5 },
			{ log = { { title = "Five", id = 5, complete = true } }, before = asFaction(f) })
		eq(steps(), "accept:1;turnin:5;accept:6", f[1] .. ": the near giver, then the guard: hand in, then take")
	end
end)

test("route: other maps after the toon's, entered at the step nearest the last stop; another continent last", function()
	start({
		{ id = 1, questLevel = 10, givers = at(60, 50) },
		{ id = 2, questLevel = 10, givers = at(5, 50, 13) },    -- just across the border
		{ id = 3, questLevel = 9, givers = at(90, 50, 13) },    -- far side, lower level
		{ id = 4, questLevel = 8, givers = at(50, 50, 14) },    -- a map with no world position
	}, {
		zones = { base = "return { [12] = 1429, [13] = 1431, [14] = 1432 }", over = "return {}" },
		before = function() W.worldOf = { [1431] = { 0, 0, -3000, 0, -3000, -2000, 0 } } end,
	})
	eq(steps(), "accept:1;accept:2;accept:3;accept:4", "this map; the next one from its near side; the unknown one last")
	W.worldOf = nil
end)

test("route: a chain's next quest waits while its predecessor is offered or taken", function()
	local five = logRow(5)
	five.nextQuestInChain = 6
	start({
		{ id = 6, questLevel = 10, givers = at(51, 50) },                              -- after 5, nearer
		{ id = 7, questLevel = 10, givers = at(60, 50), nextQuestInChain = 8 },
		{ id = 8, questLevel = 10, givers = at(52, 50) },                              -- after 7, nearer
		{ id = 9, questLevel = 10, givers = at(53, 50), nextQuestInChain = 10 },       -- 9 and 10 name each other
		{ id = 10, questLevel = 10, givers = at(54, 50), nextQuestInChain = 9 },
		{ id = 11, questLevel = 20, requiredLevel = 18, givers = at(55, 50), nextQuestInChain = 12 },
		{ id = 12, questLevel = 10, givers = at(56, 50) },                             -- after 11, out of reach
		five,
	}, { log = { { title = "Five", id = 5 } } })
	local function offered(id)
		for _, s in ipairs(HB.Guide.Steps()) do
			for _, q in ipairs(s.kind == "accept" and s.quests or {}) do if q == id then return true end end
		end
		return false
	end
	eq(offered(6), false, "6 waits for 5, taken")
	eq(offered(8), false, "8 waits for 7, offered")
	eq(offered(7), true, "7 offered")
	eq(offered(9) and offered(10), true, "a loop holds nothing")
	eq(offered(12), true, "11 is out of reach: 12 offered")
	W.quests = {}
	fire("QUEST_TURNED_IN", 5, 0, 0)
	advance(1)
	eq(offered(6), true, "5 turned in: 6 offered")
end)

-- HaploBox's own facts: G1-G3 givers at 51, 52 and 47.3 (x, map 1429); 601 is for Orcs only;
-- 603 is in the log, done, handed in at G3; 700 is in the log and leads to 701, 702 is
-- offered and leads to 703
local G1, G2, G3 = 9101, 9102, 9103
local function ownStart(f, log)
	W.faction, W.race = f[1], f[2]
	W.quests = log
	ownFacts({
		quests = {
			[600] = { level = 10, minLevel = 8, starts = { npcs = { G1 } } },
			[601] = { level = 10, minLevel = 8, races = { 2 }, starts = { npcs = { G2 } } },
			[602] = { level = 8, minLevel = 6, starts = { npcs = { G3 } } },
			[603] = { level = 9, minLevel = 6, ends = { npcs = { G3 } }, objectives = { { type = "monster", objectId = WOLF, amount = 1 } } },
			[700] = { level = 10, minLevel = 8, next = 701, ends = { npcs = { G3 } }, objectives = { { type = "monster", objectId = WOLF, amount = 1 } } },
			[701] = { level = 10, minLevel = 8, starts = { npcs = { G1 } } },
			[702] = { level = 10, minLevel = 8, next = 703, starts = { npcs = { G2 } } },
			[703] = { level = 10, minLevel = 8, starts = { npcs = { G1 } } },
		},
		npcs = { [G1] = { points = { { 1429, 0.51, 0.5 } } }, [G2] = { points = { { 1429, 0.6, 0.5 } } },
			[G3] = { points = { { 1429, 0.473, 0.5 } } } },
		objects = {}, items = {},
	})
	W.map = { id = 1429, x = 0.5, y = 0.5, w = 3000, h = 2000 }
	login({ questFacts = "haplobox", modules = { guides = true } }, standardTeam("Haplo"))
	advance(1)
end
local function offered(id)
	for _, s in ipairs(HB.Guide.Steps()) do
		for _, q in ipairs(s.kind == "accept" and s.quests or {}) do if q == id then return true end end
	end
	return false
end

-- the route under own facts for one faction (one login a test: a second one reads the
-- shipped tables again)
local function ownRoute(f)
	ownStart(f, { { title = "Six Hundred Three", id = 603, complete = true } })
	local want = f[1] == "Horde" and "accept:600,701;turnin:603;accept:602;accept:601,702"
		or "accept:600,701;turnin:603;accept:602;accept:702"
	eq(steps(), want, "the near givers, the hand-in at G3 then its offer, the far giver")
	eq(offered(601), f[1] == "Horde", "the Orcs' quest only for an Orc")
	local uncertain = true
	for _, g in ipairs(HB.QuestTargets.Givers("all")) do uncertain = uncertain and g.uncertain == true end
	eq(uncertain, true, "class limits not known: every quest marked not sure")
end

test("route under own facts, Alliance: hand in before taking at one place; the uncertain quests listed", function()
	ownRoute(FACTIONS[1])
end)

test("route under own facts, Horde: the same, with the Orcs' quest", function()
	ownRoute(FACTIONS[2])
end)

test("route under own facts: a chain's next quest waits for a taken or offered quest before it", function()
	ownStart(FACTIONS[1], { { title = "Seven Hundred", id = 700 } })
	eq(offered(701), false, "701 waits for 700, taken")
	eq(offered(702), true, "702 offered")
	eq(offered(703), false, "703 waits for 702, offered")
	W.quests = {}
	fire("QUEST_TURNED_IN", 700, 0, 0)
	advance(1)
	eq(offered(701), true, "700 handed in: 701 offered")
end)

test("route: the next visit is the nearest to the last step of the one before, not to its first", function()
	W.quests = { { title = "Eight Hundred", id = 800 } }
	ownFacts({
		quests = {
			[600] = { level = 8, minLevel = 6, starts = { npcs = { G1 } } },     -- at the toon
			[601] = { level = 10, minLevel = 8, starts = { npcs = { G2 } } },    -- 66 yards west of it
			[602] = { level = 10, minLevel = 8, starts = { npcs = { G3 } } },    -- 90 yards east of it
			[800] = { level = 10, minLevel = 8, objectives = { { type = "monster", objectId = WOLF, amount = 1, index = 1 } },
				places = { [1] = { { 1429, 0.519, 0.5 } } } },                   -- 57 yards east: the visit's last step
		},
		npcs = { [G1] = { points = { { 1429, 0.5, 0.5 } } }, [G2] = { points = { { 1429, 0.478, 0.5 } } },
			[G3] = { points = { { 1429, 0.53, 0.5 } } } },
		objects = {}, items = {},
	})
	W.map = { id = 1429, x = 0.5, y = 0.5, w = 3000, h = 2000 }
	login({ questFacts = "haplobox", modules = { guides = true } }, standardTeam("Haplo"))
	advance(1)
	eq(steps(), "accept:600;do:800;accept:602;accept:601", "from the wolves, 602 is nearer")
end)

-- a run of a group start (1), an item start with unknown flags (2, not shared), a plain
-- quest (3) and an item start known not to start for the group (4, shared), each at its own giver
local function mixedRun(team)
	start({
		{ id = 1, name = "Protect", questLevel = 10, flags = 2, givers = at(52, 50) },
		{ id = 2, name = "Letter", questLevel = 10, sourceItemId = 5960, givers = at(52.2, 50) },   -- flags 0: not known
		{ id = 3, name = "Wolves", questLevel = 10, givers = at(52.4, 50) },
		{ id = 4, name = "Parcel", questLevel = 10, flags = 8, sourceItemId = 5961, givers = at(52.6, 50) },   -- known: no group start
	}, { team = team })
	return HB.Guide.Steps()[1]
end

test("team: in a run the quests the leader shares come first, then each toon's own, at the shared one's giver", function()
	local s = mixedRun(true)
	eq(s.id, "accept:1,2,3,4", "one run")
	eq(table.concat(s.quests, ","), "3,4,1,2", "shared (also a known item start) first, then each toon's own")
	eq(s.questID, 3, "the run's quest: the first shared one")
	near(s.place.x, 0.524, "its giver's place")
	eq(s.place.id, 20301, "its giver")
	eq(s.escort, true, "a group start in it: marked")
end)

test("solo: a run keeps its order", function()
	local s = mixedRun(false)
	eq(table.concat(s.quests, ","), "1,2,3,4", "no team: nothing to share first")
	eq(s.place.id, 20101, "the first giver")
end)

test("team: a quest that joins a queued run after a level up is pointed at at its own giver", function()
	start({
		{ id = 1, questLevel = 10, givers = at(52, 50) },
		{ id = 2, questLevel = 11, requiredLevel = 11, givers = at(52.5, 50) },
	}, { team = true })
	eq(steps(), "accept:1", "2 not yet")
	W.levels = { player = 11 }
	fire("PLAYER_LEVEL_UP", 11)
	advance(1)
	local s = HB.Guide.Steps()[2]
	eq(s and s.id, "accept:2", "the new quest queued on its own")
	eq(s.place.id, 20201, "at its own giver")
	eq(#s.places, 1, "one place for one quest")
end)

test("team: the route goes to a run's first shared giver, so a nearer place can come first", function()
	start({
		{ id = 1, questLevel = 10, flags = 2, givers = at(52, 50) },      -- each toon's own, 60 yards east
		{ id = 3, questLevel = 10, givers = at(53.9, 50) },               -- shared, 117 yards east, same run
		{ id = 6, questLevel = 10, givers = at(46.5, 50) },               -- 105 yards west
	}, { team = true })
	eq(steps(), "accept:6;accept:1,3", "the run is where its shared quest is: farther than 6")
end)

test("a quest in the log whose objectives the source does not state is handed in, and holds its chain's next quest", function()
	local five = logRow(5)
	five.objectives = false   -- none stated: a talk-to quest
	five.nextQuestInChain = 6
	start({ five, { id = 6, questLevel = 10, givers = at(51, 50) } }, { log = { { title = "Five", id = 5 } } })
	eq(steps(), "do:5", "taken, not done as the log says: 6 waits")
	W.quests[1].complete = true
	changed()
	eq(steps(), "turnin:5", "handed in at the guard; 6 still waits")
	table.remove(W.quests, 1)
	W.questsDone = { [5] = true }
	fire("QUEST_TURNED_IN", 5, 0, 0)
	advance(1)
	eq(steps(), "accept:6", "then the next quest")
	W.questsDone = nil
end)

test("a quest whose objectives the source could not read shows them once it can", function()
	local failing = true
	start({ logRow(5) }, { log = { { title = "Five", id = 5 } }, before = function()
		local get = LibQuestieDB.Quest.Get
		LibQuestieDB.Quest.Get = function(id, key)
			if failing and id == 5 and key == "objectives" then return nil end
			return get(id, key)
		end
	end })
	local s = HB.Guide.Steps()[1]
	eq(s.id .. " " .. tostring(s.place), "do:5 nil", "objectives not read: the step without a place")
	failing = false
	changed()
	s = HB.Guide.Steps()[1]
	eq(s.id, "do:5", "the same step")
	near(s.place.x, 0.55, "read again at the next update: at the wolves")
end)

-- ---------------------------------------------------------------- travel costs

-- the toon at world (-1000, -1500), cell -50:-75; giver 1 100 yards north (cell -45:-75), giver 2
-- 200 yards east (cell -50:-85). The only walked way between them: east to 2, north, west to 1.
local CORRIDOR = { cellRun({ -50, -75 }, { -50, -85 }), cellRun({ -50, -85 }, { -45, -85 }), cellRun({ -45, -85 }, { -45, -75 }),
	cellRun({ -45, -75 }, { -45, -85 }), cellRun({ -45, -85 }, { -50, -85 }), cellRun({ -50, -85 }, { -50, -75 }) }
-- seconds along the route's placed steps from where the toon stands, on the walk graph
local function travelled()
	local c, x, y = HB.MinimapMath.WorldPos(W.map.id, W.map.x, W.map.y)
	local sum = 0
	for _, s in ipairs(HB.Guide.Steps()) do
		local _, tx, ty = HB.MinimapMath.WorldPos(s.place.map, s.place.x, s.place.y)
		sum = sum + HB.WalkGraph.Travel(c, x, y, tx, ty, {}).seconds
		x, y = tx, ty
	end
	return sum
end

test("route: the quickest way on walked ground decides the order, not the straight line", function()
	start({ { id = 1, questLevel = 10, givers = at(50, 45) }, { id = 2, questLevel = 10, givers = at(56.66, 50) } })
	eq(steps(), "accept:1;accept:2", "no walked ground: the straight-nearest first")
	walkedGround(CORRIDOR)
	local before = travelled()
	changed()
	eq(steps(), "accept:2;accept:1", "the corridor: giver 2 is on the way to giver 1")
	local after = travelled()
	-- the givers stand a few yards off their cells' centres: within 3 s of the corridor's lengths
	assert(math.abs(before - 800 / 7) < 3, "before: 500 yards around to giver 1, 300 back to giver 2: " .. before)
	assert(math.abs(after - 500 / 7) < 3, "after: 200 to giver 2, 300 on to giver 1: " .. after)
end)

test("route: one search budget per working out, each a fresh one", function()
	start({ { id = 1, questLevel = 10, givers = at(50, 45) }, { id = 2, questLevel = 10, givers = at(56.66, 50) } })
	local travel, seen = HB.WalkGraph.Travel, {}
	HB.WalkGraph.Travel = function(c, x, y, tx, ty, nodes, opts)
		if not seen[opts.budget] then seen[#seen + 1], seen[opts.budget] = opts.budget.left, true end
		return travel(c, x, y, tx, ty, nodes, opts)
	end
	changed()
	changed()
	eq(#seen, 2, "two workings out, two budgets")
	eq(seen[1] .. " " .. seen[2], "2000 2000", "each full at its start")
	HB.WalkGraph.Travel = travel
end)

test("route: a quick known flight makes a far giver the quickest next, as a scan of every way would pick", function()
	-- giver 1 1200 yards east, giver 2 600 yards north; masters A where the toon stands and B at giver 1,
	-- the measured flight between them 1 s
	start({ { id = 1, questLevel = 10, givers = at(90, 50) }, { id = 2, questLevel = 10, givers = at(50, 20) } })
	eq(steps(), "accept:2;accept:1", "no flight known: the straight-nearest first")
	local nodes = { { name = "A", x = -1000, y = -1500 }, { name = "B", x = -1000, y = -2700 } }
	HB.FlightData = { legs = { Alliance = { A = { B = 1200 } } }, times = { Alliance = {} } }
	HaploBoxDB.flightBase = { ["A > B"] = 1 }
	local known = HB.Flights.Known
	HB.Flights.Known = function() return nodes end
	changed()
	local c, x, y = HB.MinimapMath.WorldPos(W.map.id, W.map.x, W.map.y)
	local best, least = {}, math.huge
	for _, f in ipairs(HB.WalkGraph.Flights(nodes)) do least = math.min(least, f.fly) end
	for _, s in ipairs(HB.Guide.Steps()) do
		local _, tx, ty = HB.MinimapMath.WorldPos(s.place.map, s.place.x, s.place.y)
		local t = HB.WalkGraph.Travel(c, x, y, tx, ty, nodes)
		assert(t.seconds >= math.min(math.sqrt((tx - x) ^ 2 + (ty - y) ^ 2) / HB.WalkGraph.RUN, least),
			"the least the guide orders by is never above the way's seconds: " .. s.id)
		if not best.seconds or t.seconds < best.seconds then best = { id = s.id, seconds = t.seconds } end
	end
	eq(steps(), "accept:1;accept:2", "the flight to giver 1 first")
	eq(best.id, "accept:1", "the quickest of every way")
	HB.Flights.Known = known
end)

-- ---------------------------------------------------------------- the rebuild in beats

-- 806 walked cells far from every place: building their graph pauses the working out
local FAR_BLOCK = {}
for ax = -200, -175 do FAR_BLOCK[#FAR_BLOCK + 1] = cellRun({ ax, -95 }, { ax, -65 }) end
local function slowGround(extra)
	local walks = {}
	for _, w in ipairs(FAR_BLOCK) do walks[#walks + 1] = w end
	for _, w in ipairs(extra or {}) do walks[#walks + 1] = w end
	walkedGround(walks)
end

-- the beats held (C_Timer.After(0) kept, not run: the rebuild's and the quest events') and a
-- clock one ms on at each read; beat() runs the next one (false when none is left); each
-- GuideChanged's steps kept in order; done() puts it all back
local function inBeats()
	local held, after, notify, clock, t = {}, C_Timer.After, HB.Notify, W.clock, 0
	local seen = {}
	W.clock = function() t = t + 1 return t end
	C_Timer.After = function(d, fn) if d == 0 then held[#held + 1] = fn else after(d, fn) end end
	HB.Notify = function(name, ...)
		if name == "GuideChanged" then seen[#seen + 1] = steps() end
		return notify(name, ...)
	end
	function seen.beat()
		local fn = table.remove(held, 1)
		if fn then fn() end
		return fn ~= nil
	end
	function seen.all()
		local n = 0
		while seen.beat() do n = n + 1 end
		return n
	end
	function seen.done() C_Timer.After, HB.Notify, W.clock = after, notify, clock end
	return seen
end

test("rebuild: a long working out runs in beats; the steps change once, when it ends, as worked out at once", function()
	start({ { id = 1, questLevel = 10, givers = at(50, 45) }, { id = 2, questLevel = 10, givers = at(56.66, 50) } })
	eq(steps(), "accept:1;accept:2", "no walked ground: the straight-nearest first")
	slowGround(CORRIDOR)
	local seen = inBeats()
	fire("QUEST_LOG_UPDATE")
	seen.beat()   -- the quest event's rebuild starts
	eq(steps(), "accept:1;accept:2", "the old steps while it runs")
	eq(#seen, 0, "no change told yet")
	local n = seen.all()
	assert(n >= 2, "more beats: " .. n)
	eq(table.concat(seen, " / "), "accept:2;accept:1", "told once, the travel order")
	seen.done()
	changed()
	eq(steps(), "accept:2;accept:1", "the same as worked out at once")
end)

test("rebuild: a new pick during a working out drops it; only the new pick's steps land", function()
	start({ { id = 1, questLevel = 10, givers = at(50, 45) }, { id = 2, questLevel = 10, givers = at(56.66, 50) } })
	slowGround(CORRIDOR)
	local seen = inBeats()
	fire("QUEST_LOG_UPDATE")
	seen.beat()
	assert(seen.beat() and #seen == 0, "under way")
	HB.Guide.SetPick({ map = 1429, min = 1, max = 2 })   -- no quest in that band
	seen.all()
	assert(#seen > 0, "told")
	for _, s in ipairs(seen) do eq(s, "", "only the new pick's steps") end
	seen.done()
end)

test("rebuild: quest log updates that change nothing during a working out leave it running", function()
	start({ { id = 1, questLevel = 10, givers = at(50, 45) }, { id = 2, questLevel = 10, givers = at(56.66, 50) } })
	slowGround(CORRIDOR)
	local seen = inBeats()
	fire("QUEST_LOG_UPDATE")
	local beats = 0
	while #seen == 0 and beats < 100 do
		fire("QUEST_LOG_UPDATE")   -- an event every beat
		seen.beat()
		beats = beats + 1
	end
	assert(#seen > 0 and beats < 100, "ended in " .. beats .. " beats")
	seen.all()
	for _, s in ipairs(seen) do eq(s, "accept:2;accept:1", "the travel order") end
	seen.done()
end)

test("rebuild: switched off during a working out: off at once; the job's steps never land", function()
	start({ { id = 1, questLevel = 10, givers = at(50, 45) }, { id = 2, questLevel = 10, givers = at(56.66, 50) } })
	slowGround(CORRIDOR)
	local seen = inBeats()
	fire("QUEST_LOG_UPDATE")
	seen.beat()
	assert(seen.beat() and #seen == 0, "under way")
	HB.Guide.SetOff(true)
	eq(steps(), "", "off at once")
	seen.all()
	eq(steps(), "", "still off")
	for _, s in ipairs(seen) do eq(s, "", "the job's steps never told") end
	seen.done()
end)

test("rebuild: a skip, a quest taken or a level up during a working out: its old result is never told", function()
	local rows = { { id = 1, questLevel = 10, givers = at(50, 45) }, { id = 2, questLevel = 10, givers = at(56.66, 50) } }
	local function underWay()
		W.levels = nil
		start(rows)
		slowGround(CORRIDOR)
		local seen = inBeats()
		fire("QUEST_LOG_UPDATE")
		seen.beat()
		assert(seen.beat() and #seen == 0, "under way")
		return seen
	end
	local seen = underWay()
	HB.Guide.Skip(HB.Guide.Steps()[1])   -- accept:1, as the old steps show it
	seen.all()
	eq(table.concat(seen, " / "), "accept:2", "the skip holds in every change told")
	seen.done()

	seen = underWay()
	W.quests[#W.quests + 1] = { title = "Quest 1", id = 1 }
	fire("QUEST_ACCEPTED", 1)
	seen.all()
	assert(#seen > 0, "told")
	for _, s in ipairs(seen) do assert(not s:find("accept:1", 1, true), "never the taken quest's giver: " .. s) end
	seen.done()

	seen = underWay()
	W.levels = { player = 1 }
	fire("PLAYER_LEVEL_UP", 1)
	seen.all()
	assert(#seen > 0, "told")
	for _, s in ipairs(seen) do eq(s, "", "level 1: no quest in the band") end
	seen.done()
end)

test("rebuild: an objective's places read during a working out: only the steps with them are told", function()
	local failing = true
	start({ logRow(5), { id = 1, questLevel = 10, givers = at(50, 45) }, { id = 2, questLevel = 10, givers = at(56.66, 50) } },
		{ log = { { title = "Five", id = 5 } }, before = function()
		local get = LibQuestieDB.Quest.Get
		LibQuestieDB.Quest.Get = function(id, key)
			if failing and id == 5 and key == "objectives" then return nil end
			return get(id, key)
		end
	end })
	slowGround(CORRIDOR)
	local seen = inBeats()
	local fives = {}   -- the place of the step of quest 5 at each change told
	local notify = HB.Notify
	HB.Notify = function(name, ...)
		if name == "GuideChanged" then
			for _, s in ipairs(HB.Guide.Steps()) do if s.id == "do:5" then fives[#fives + 1] = s.place or false end end
		end
		return notify(name, ...)
	end
	fire("QUEST_LOG_UPDATE")
	seen.beat()
	fire("QUEST_LOG_UPDATE")   -- the same log: the job goes on
	assert(seen.beat() and #seen == 0, "under way")
	failing = false
	fire("QUEST_LOG_UPDATE")
	seen.all()
	HB.Notify = notify
	assert(#fives > 0, "told")
	for _, p in ipairs(fives) do assert(p and near(p.x, 0.55, "at the wolves") == nil, "never without its place") end
	seen.done()
end)

test("rebuild: a turn-in's place read during a working out: only the steps with it are told", function()
	local failing = true
	start({ logRow(5), { id = 1, questLevel = 10, givers = at(50, 45) }, { id = 2, questLevel = 10, givers = at(56.66, 50) } },
		{ log = { { title = "Five", id = 5, complete = true } }, before = function()
			local get = LibQuestieDB.Quest.Get
			LibQuestieDB.Quest.Get = function(id, key)
				if failing and id == 5 and key == "finishedBy" then return nil end
				return get(id, key)
			end
		end })
	slowGround(CORRIDOR)
	local seen = inBeats()
	local turnIns = {}   -- the place of the hand-in of quest 5 at each change told
	local notify = HB.Notify
	HB.Notify = function(name, ...)
		if name == "GuideChanged" then
			for _, s in ipairs(HB.Guide.Steps()) do if s.id == "turnin:5" then turnIns[#turnIns + 1] = s.place or false end end
		end
		return notify(name, ...)
	end
	fire("QUEST_LOG_UPDATE")
	seen.beat()
	assert(seen.beat() and #seen == 0, "under way")
	failing = false
	fire("QUEST_LOG_UPDATE")
	seen.all()
	HB.Notify = notify
	assert(#turnIns > 0, "told")
	for _, p in ipairs(turnIns) do assert(p and math.abs(p.x - 0.47) < 0.001, "never without its place") end
	seen.done()
end)

test("rebuild: an event just before a working out's last beat: it waits for the targets' update, which drops it", function()
	local rows = { { id = 1, questLevel = 10, givers = at(50, 45) }, { id = 2, questLevel = 10, givers = at(56.66, 50) } }
	-- beats from the start of the job to its end; at beat levelAt the level drops to 1 first
	local function follow(levelAt)
		W.levels = nil
		start(rows)
		slowGround(CORRIDOR)
		local seen = inBeats()
		fire("QUEST_LOG_UPDATE")
		seen.beat()   -- the update starts the job
		local n = 0
		while #seen == 0 do
			n = n + 1
			if n == levelAt then
				W.levels = { player = 1 }
				fire("PLAYER_LEVEL_UP", 1)
			end
			if not seen.beat() then break end
		end
		seen.all()
		seen.done()
		return n, seen
	end
	local last = follow(nil)
	assert(last >= 2, "a job of more beats: " .. last)
	local _, seen = follow(last)
	assert(#seen > 0, "told")
	for _, s in ipairs(seen) do eq(s, "", "level 1: the job's old result never told") end
end)

test("rebuild: a switch of the quest facts with an ask out: its answers do not count; the new source's steps are told", function()
	start(teamRows(2), { team = true })
	settle()
	ownFacts({ quests = { [600] = { level = 10, minLevel = 8, starts = { npcs = { 9100 } } } },
		npcs = { [9100] = { name = "Recorded Giver", points = { { 1429, 0.52, 0.5 } } } }, objects = {}, items = {} })
	slowGround()
	local seen = inBeats()
	HB.SetOption("questFacts", "haplobox")
	reply("Elya", "done")
	reply("Nyra", "done")
	advance(3)
	eq(#seen, 0, "the old step's answers tell nothing")
	seen.all()
	assert(#seen > 0, "told")
	for _, s in ipairs(seen) do eq(s, "accept:600", "only the new source's steps") end
	seen.done()
end)

test("rebuild: a step request after a skip, before the working out ends, is answered with the new head", function()
	start(teamRows(3), { team = true })
	settle()
	slowGround()
	advance(10)   -- past the gap between answers
	local function sent() return sentMatching("^O|%d+|%d+|") end
	local n0, old = #sent(), HB.Guide.Steps()[1]
	local seen = inBeats()
	HB.Guide.Skip(old)
	addon("Elya", "O|?", "PARTY")
	eq(#sent(), n0, "not the skipped step")
	seen.all()
	local head = HB.Guide.Steps()[1]
	assert(head.id ~= old.id, "skipped")
	eq(#sent(), n0 + 1, "answered once the new steps apply")
	eq(sent()[#sent()].msg:match("^O|%d+|%d+|(%a+|[%d,]+)|"), head.kind .. "|" .. table.concat(head.quests, ","), "the new head")
	seen.done()
end)

test("rebuild: while a new group's working out runs, the old step is not sent, asked about or moved on", function()
	start(teamRows(2), { team = true })
	settle()
	slowGround()
	advance(10)   -- past the gap between answers
	local function sent() return sentMatching("^O|%d+|%d+|") end
	local n0, a0 = #sent(), #asks()
	local seen = inBeats()
	party("Elya")
	fire("GROUP_ROSTER_UPDATE")
	addon("Elya", "O|?", "PARTY")
	HB.Notify("TeamQuestsChanged", "Elya")
	for _, t in ipairs(W.tickers) do if t.every == 30 and not t.cancelled then t.fn() end end
	eq(#sent(), n0, "no step sent for the old group")
	eq(#asks(), a0, "no ask for the old group")
	reply("Elya", "done")
	advance(3)
	eq(#seen, 0, "an answer to the old group's ask is not counted (the ask went with the group)")
	seen.all()
	eq(#sent(), n0 + 1, "sent once the new steps apply")
	seen.done()
end)

test("rebuild: the team's step after a group change is sent once the working out ends, with the new head", function()
	start(teamRows(2), { team = true })
	settle()
	slowGround()
	local seen = inBeats()
	local function sent() return sentMatching("^O|%d+|%d+|") end
	local n0 = #sent()
	advance(10)   -- past the gap between answers
	fire("GROUP_ROSTER_UPDATE")
	eq(#sent(), n0, "not before the steps are worked out")
	seen.all()
	eq(#sent(), n0 + 1, "sent once it ends")
	assert(sent()[#sent()].msg:find("^O|%d+|%d+|" .. HB.Guide.Steps()[1].kind .. "|"), "the head: " .. sent()[#sent()].msg)
	seen.done()
end)
