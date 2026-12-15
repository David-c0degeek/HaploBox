-- The guide window: the guide's current step as directions, from HB.Guide's steps.

local function open()
	SlashCmdList.HAPLOBOX("guide window")
	local win = HB.Test.GuideWindow()
	if win and win:IsShown() then win.scripts.OnShow(win) end
	return win
end

local function texts(win)
	local out = {}
	for _, fs in ipairs(win.lines) do if fs:IsShown() then out[#out + 1] = fs.text end end
	return table.concat(out, "|")
end

-- the player at 50, 50 on map 1429, 3000 by 2000 yards
local function setup(opts)
	opts = opts or {}
	W.map = { id = 1429, x = 0.5, y = 0.5, w = 3000, h = 2000 }
	W.quests = { { title = "Bear Hides", id = 35, objs = { { 3, 10 }, { 5, 5 } } } }
	login({ modules = opts.modules or { guides = true, guidewindow = true } }, standardTeam("Haplo"))
	advance(1)
	HB.QuestDB.Name = function(kind, id) return (opts.names or { npc = { [7] = "Marshal Dughan" }, object = { [9] = "Wanted Poster" } })[kind][id] end
	HB.Guide.Steps = function() return opts.steps or {
		{ kind = "accept", titles = { "Kobold Camp", "Wolves" }, quests = { 33, 34 }, escort = false,
			place = { map = 1429, x = 0.53, y = 0.54, kind = "npc", id = 7 } },
		{ kind = "do", titles = { "Bear Hides" }, quests = { 35 }, place = { map = 1431, x = 0.2, y = 0.3, kind = "area" } },
		{ kind = "turnin", titles = { "The Letter" }, quests = { 36 }, place = { map = 1429, x = 0.4, y = 0.4, kind = "object", id = 9 } },
	} end
end

test("an accept step: whom to talk to, each quest to take, where with the distance, then the next steps", function()
	setup()
	local win = open()
	assert(win and win:IsShown(), "open")
	-- 0.03 of 3000 yards across and 0.04 of 2000 down: 90 and 80 yards, 120 apart
	eq(texts(win), "Take: Kobold Camp, Wolves|Talk to Marshal Dughan|Accept: Kobold Camp|Accept: Wolves|Map 1429 53.0, 54.0  (120 yd)"
		.. "|Then:|Do: Bear Hides|Hand in: The Letter", "the directions")
	assert(win.skip:IsShown(), "Skip on the step")
	local skipped
	HB.Guide.Skip = function(s) skipped = s end
	win.skip.scripts.OnClick(win.skip)
	eq(skipped and skipped.quests[1], 33, "Skip skips the current step")
end)

test("a do step: each objective with this toon's progress; another map: no distance", function()
	setup({ steps = { { kind = "do", titles = { "Bear Hides" }, quests = { 35 }, place = { map = 1431, x = 0.2, y = 0.3, kind = "area" } } } })
	local win = open()
	eq(texts(win), "Do: Bear Hides|Bear Hides|3/10|5/5|Map 1431 20.0, 30.0", "the objectives, the place without yards")
end)

test("objectives the client keeps secret: an unreadable count is left out, a readable one shown", function()
	setup({ steps = { { kind = "do", titles = { "Bear Hides" }, quests = { 35 }, place = { map = 1431, x = 0.2, y = 0.3, kind = "area" } } } })
	W.quests[1].objs = { { 333, 888 }, { 2, 4 } }
	W.secrets = { [333] = true }
	local win = open()
	eq(texts(win), "Do: Bear Hides|Bear Hides|2/4|Map 1431 20.0, 30.0", "only the readable row")
end)

test("a map size the client cannot give: coordinates without yards", function()
	setup()
	C_Map.GetWorldPosFromMapPos = function() return 0, {} end
	local win = open()
	eq(win.where.text, "Map 1429 53.0, 54.0", "no yards")
end)

test("a hand-in at an object; a place whose NPC is not known has no talk line", function()
	setup({ steps = {
		{ kind = "turnin", titles = { "The Letter" }, quests = { 36 }, place = { map = 1429, x = 0.5, y = 0.5, kind = "object", id = 9 } },
		{ kind = "turnin", titles = { "Old Bones" }, quests = { 37 }, place = { map = 1429, x = 0.5, y = 0.5, kind = "npc", id = 8 } },
	} })
	local win = open()
	eq(texts(win), "Hand in: The Letter|Use Wanted Poster|Hand in: The Letter|Map 1429 50.0, 50.0  (0 yd)|Then:|Hand in: Old Bones", "the object")
	HB.Guide.Steps = function() return { { kind = "turnin", titles = { "Old Bones" }, quests = { 37 }, place = { map = 1429, x = 0.5, y = 0.5, kind = "npc", id = 8 } } } end
	HB.Notify("GuideChanged")
	advance(1)
	eq(texts(win), "Hand in: Old Bones|Hand in: Old Bones|Map 1429 50.0, 50.0  (0 yd)", "redrawn on a guide change; no name, no talk line")
end)

test("no steps; the distance ticks only while the window shows", function()
	setup({ steps = {} })
	local win = open()
	eq(texts(win), "No guide steps", "nothing to do")
	eq(win.skip:IsShown(), false, "no Skip")
	local _, ticker = HB.Test.GuideWindow()
	assert(ticker and not ticker.cancelled, "ticking while shown")
	win:Hide()
	for _, fn in ipairs(win.hooks.OnHide) do fn(win) end
	eq(ticker.cancelled, true, "stopped on hide")
	eq(select(2, HB.Test.GuideWindow()), nil, "no ticker while hidden")
end)

test("the distance line follows the player", function()
	setup()
	local win = open()
	W.map.x, W.map.y = 0.53, 0.54
	local _, ticker = HB.Test.GuideWindow()
	ticker.fn()
	eq(win.where.text, "Map 1429 53.0, 54.0  (0 yd)", "there")
end)

test("the window drags, keeps its place and closes by Esc", function()
	setup()
	checkWindowDrag(open(), "guideWindowPos")
end)

test("/hb guide window without the guides part or the window part opens nothing", function()
	setup({ modules = { guidewindow = true } })
	eq(open(), nil, "no guides: no window")
	setup({ modules = { guides = true } })
	eq(open(), nil, "the window part off: no window")
end)

