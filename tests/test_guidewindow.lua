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
	login({ modules = opts.modules or { guides = true, guidewindow = true }, questFacts = opts.facts }, standardTeam("Haplo"))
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
	eq(texts(win), "Map 1429 53.0, 54.0  (120 yd)|Talk to Marshal Dughan|Accept: Kobold Camp|Accept: Wolves"
		.. "|Then:|Do: Bear Hides|Hand in: The Letter", "the directions")
	eq(win.nav.text, "Map 1429  (3 steps)", "the step's zone and the steps left")
	eq(win.nav.fontFlags, "", "plain on the window's own background")
	eq(win.lines[1].fontFlags, "", "its lines too")
	eq(win.icon.atlas, "QuestNormal", "the accept icon")
	eq(win.bar:IsShown(), false, "no bar on an accept step")
	local skipped
	HB.Guide.Skip = function(s) skipped = s end
	win.forward.scripts.OnClick(win.forward)
	eq(skipped and skipped.quests[1], 33, "> skips the current step")
end)

test("a do step: each objective with this toon's progress; another map: no distance", function()
	setup({ steps = { { kind = "do", titles = { "Bear Hides" }, quests = { 35 }, place = { map = 1431, x = 0.2, y = 0.3, kind = "area" } } } })
	local win = open()
	eq(texts(win), "Map 1431 20.0, 30.0|Bear Hides|3/10|5/5", "the objectives, the place without yards")
	eq(win.icon.atlas, "bonusobjectives-title-icon", "the do icon")
	eq(win.bar:IsShown() and win.bar.value, 0.5, "one of two objectives finished")
	eq(win.bar.point[3], -(4 * 14 + 4), "the bar under the step's four lines")
end)

test("objectives the client keeps secret: an unreadable count is left out, a readable one shown", function()
	setup({ steps = { { kind = "do", titles = { "Bear Hides" }, quests = { 35 }, place = { map = 1431, x = 0.2, y = 0.3, kind = "area" } } } })
	W.quests[1].objs = { { 333, 888 }, { 2, 4 } }
	W.secrets = { [333] = true }
	local win = open()
	eq(texts(win), "Map 1431 20.0, 30.0|Bear Hides|2/4", "only the readable row")
	eq(win.bar:IsShown(), false, "a row left out: no bar")
end)

test("the objectives' bar: full when every objective is finished; hidden when a finished flag is unreadable", function()
	local step = { { kind = "do", titles = { "Bear Hides" }, quests = { 35 }, place = { map = 1431, x = 0.2, y = 0.3, kind = "area" } } }
	setup({ steps = step })
	W.quests[1].objs = { { 10, 10 }, { 5, 5 } }
	local win = open()
	eq(win.bar:IsShown() and win.bar.value, 1, "complete")
	win:Hide()
	setup({ steps = step })
	W.secrets = { [true] = true }   -- every finished flag that reads true is secret
	win = open()
	eq(texts(win), "Map 1431 20.0, 30.0|Bear Hides|3/10|5/5", "the rows still shown")
	eq(win.bar:IsShown(), false, "no bar")
end)

test("< undoes the last skip and is off with none to undo", function()
	setup()
	local undone = 0
	HB.Guide.CanUndo = function() return false end
	HB.Guide.UndoSkip = function() undone = undone + 1 end
	local win = open()
	eq(win.back:IsEnabled(), false, "nothing to undo")
	HB.Guide.CanUndo = function() return true end
	HB.Notify("GuideChanged")
	advance(1)
	eq(win.back:IsEnabled(), true, "a skip to undo")
	win.back.scripts.OnClick(win.back)
	eq(undone, 1, "undone")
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
	eq(texts(win), "Map 1429 50.0, 50.0  (0 yd)|Use Wanted Poster|Hand in: The Letter|Then:|Hand in: Old Bones", "the object")
	eq(win.icon.atlas, "QuestTurnin", "the hand-in icon")
	HB.Guide.Steps = function() return { { kind = "turnin", titles = { "Old Bones" }, quests = { 37 }, place = { map = 1429, x = 0.5, y = 0.5, kind = "npc", id = 8 } } } end
	HB.Notify("GuideChanged")
	advance(1)
	eq(texts(win), "Map 1429 50.0, 50.0  (0 yd)|Hand in: Old Bones", "redrawn on a guide change; no name, no talk line")
	eq(win.lines[3]:IsShown(), false, "the lines the shorter layout did not use are hidden")
	eq(win.band.height, 2 * 14 + 2, "the band covers the two lines of the step")
end)

test("no steps; the distance ticks only while the window shows", function()
	setup({ steps = {} })
	local win = open()
	eq(texts(win), "No guide steps", "nothing to do")
	eq(win.forward:IsEnabled(), false, "nothing to skip")
	eq(win.nav.text, "", "no zone, no count")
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

local DO_STEP = { { kind = "do", titles = { "Bear Hides" }, quests = { 35 }, place = { map = 1431, x = 0.2, y = 0.3, kind = "area" } } }

test("a quest in the log: the game's objective text under its title", function()
	setup({ steps = DO_STEP })
	GetQuestLogQuestText = function(index) if index == 1 then return "A long story.", "Bring 10 bear hides to Marshal Dughan." end end
	local win = open()
	eq(texts(win), "Map 1431 20.0, 30.0|Bear Hides|Bring 10 bear hides to Marshal Dughan.|3/10|5/5", "the log's text under the title")
	GetQuestLogQuestText = nil
end)

test("a quest to take: QuestieDB's objective text under it", function()
	setup()
	HB.QuestDB.Details = function(id) return id == 33 and { text = { "Kill 10 kobolds." } } or nil end
	local win = open()
	eq(texts(win), "Map 1429 53.0, 54.0  (120 yd)|Talk to Marshal Dughan|Accept: Kobold Camp|Kill 10 kobolds.|Accept: Wolves"
		.. "|Then:|Do: Bear Hides|Hand in: The Letter", "QuestieDB's text under a quest to take")
end)

test("a quest's tip under its text, in gold; none for a quest without one", function()
	setup({ steps = DO_STEP })
	HB.GuideTips[35] = "Skin the bears by the river."
	local win = open()
	eq(texts(win), "Map 1431 20.0, 30.0|Bear Hides|Tip: Skin the bears by the river.|3/10|5/5", "the tip under the title")
	local tipLine = win.lines[3]
	eq(tipLine.textColor and tipLine.textColor[1], HB.Style.COLORS.gold[1], "in gold")
	HB.GuideTips[35] = nil
end)

test("the shipped tips: whole quest IDs, one line of text each", function()
	local n = 0
	for id, tip in pairs(HB.GuideTips) do
		n = n + 1
		eq(HB.QuestDB.IsID(id) and type(tip) == "string" and #tip > 10 and not tip:find("\n"), true, "tip " .. tostring(id))
	end
	eq(n > 0, true, "some tips ship")
end)

-- items: 6000 the game's quest item; QuestieDB names 5880 (twice), 5897, 999 and 7000
local function itemSetup()
	setup({ steps = DO_STEP })
	W.itemSpell = { [6000] = "Throw", [5880] = "Command", [5897] = "Open", [7000] = "Use" }
	local counts = { [6000] = 1, [5880] = 1, [5897] = 2, [999] = 1, [7000] = 0 }
	local getCount, special = C_Item.GetItemCount, GetQuestLogSpecialItemInfo
	C_Item.GetItemCount = function(id) return counts[id] end
	GetQuestLogSpecialItemInfo = function(index) if index == 1 then return "|cffffffff|Hitem:6000::|h[Bomb]|h|r", "icon" end end
	HB.QuestDB.Items = function(id) return id == 35 and { 5880, 5880, 5897, 999, 7000 } or nil end
	return counts, function() C_Item.GetItemCount, GetQuestLogSpecialItemInfo, W.itemSpell = getCount, special, nil end
end

local function items(holder)
	local out = {}
	for _, b in ipairs(holder.buttons) do if b:IsShown() then out[#out + 1] = b:GetAttribute("item") .. "x" .. (b.count.text or "") end end
	return table.concat(out, " ")
end

test("item buttons: the step's usable quest items in the bags, each once, at most three, on their own secure frame", function()
	local _, restore = itemSetup()
	local win = open()
	local _, _, holder = HB.Test.GuideWindow()
	assert(holder and holder:IsShown(), "shown")
	eq(items(holder), "item:6000x item:5880x item:5897x2", "the game's item first; no spell, none in the bags or a repeat: left out")
	eq(holder:GetParent() == UIParent and holder.buttons[1].attrs.type, "item", "on UIParent; a click uses the item")
	eq(holder.point[1] .. holder.point[3], "TOPLEFTBOTTOMLEFT", "placed by screen position, not on the window")
	eq(holder:GetFrameLevel(), win:GetFrameLevel() + 5, "above the window")
	eq(win.scroll.point[3], -(28 + 20 + 6 + 24 + 6), "the steps move down under the buttons")
	win:Hide()
	for _, fn in ipairs(win.hooks.OnHide) do fn(win) end
	eq(holder:IsShown(), false, "hidden with the window")
	restore()
end)

test("item buttons in combat stay as they are and follow the step when combat ends", function()
	local counts, restore = itemSetup()
	open()
	local _, _, holder = HB.Test.GuideWindow()
	W.combat, counts[5897] = true, 0
	fire("BAG_UPDATE_DELAYED")
	advance(0.1)
	eq(items(holder), "item:6000x item:5880x item:5897x2", "unchanged in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(items(holder), "item:6000x item:5880x", "used up: gone when combat ends")
	counts[6000], counts[5880] = 0, 0
	fire("BAG_UPDATE_DELAYED")
	advance(0.1)
	eq(holder:IsShown(), false, "none left: hidden")
	local win = HB.Test.GuideWindow()
	eq(win.scroll.point[3], -(28 + 20 + 6), "the steps move back up")
	restore()
end)

test("HaploBox's own quest facts: a line says what they do not know, and each quest to take is marked not sure", function()
	setup({ facts = "haplobox" })
	local win = open()
	eq(texts(win), "HaploBox facts: class limits and quest gates are not known yet"
		.. "|Map 1429 53.0, 54.0  (120 yd)|Talk to Marshal Dughan|Accept: Kobold Camp|not sure this character can take it"
		.. "|Accept: Wolves|not sure this character can take it|Then:|Do: Bear Hides|Hand in: The Letter", "the directions")
end)
