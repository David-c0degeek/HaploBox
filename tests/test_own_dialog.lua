-- Own windows: the NPC dialog, gossip page, and the event takeover of the game's dialogs.

local GOSSIP_EVENTS = { "GOSSIP_SHOW", "GOSSIP_CLOSED" }
local QUEST_EVENTS = { "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_FINISHED", "QUEST_ITEM_UPDATE" }

-- the game's frames, each counting the events it is given; W.npcTalk: the NPC's data
local function dialogGame(o)
	o = o or {}
	W.calls, W.gameEvents = {}, {}
	local function game(name, evs)
		local f = CreateFrame("Frame", name)
		for _, e in ipairs(evs) do f:RegisterEvent(e) end
		f:SetScript("OnEvent", function(_, e) W.gameEvents[#W.gameEvents + 1] = name .. ":" .. e end)
		f:Hide()
		return f
	end
	CustomGossipFrameManager = game("CustomGossipFrameManager", GOSSIP_EVENTS)
	QuestFrame = game("QuestFrame", QUEST_EVENTS)
	GossipFrame = CreateFrame("Frame", "GossipFrame")
	GossipFrame:Hide()
	W.npcTalk = {
		text = o.text or "Greetings, traveller.",
		available = o.available or { { title = "Wolves", questID = 11, frequency = 0, isTrivial = false, isIgnored = false } },
		active = o.active or { { title = "Boar meat", questID = 12, isComplete = true, frequency = 0 } },
		options = o.options or {
			{ name = "Train me.", icon = 132058, orderIndex = 1, flags = 0, gossipOptionID = 97217 },
			{ name = "The story", icon = 132053, orderIndex = 0, flags = 1, gossipOptionID = 5, spellID = 99 },
		},
		classes = o.classes or {}, friend = o.friend, force = o.force,
	}
	local function log(s) W.calls[#W.calls + 1] = s end
	C_GossipInfo = {
		GetText = function() return W.npcTalk.text end,
		GetAvailableQuests = function() return W.npcTalk.available end,
		GetActiveQuests = function() return W.npcTalk.active end,
		GetNumAvailableQuests = function() return #W.npcTalk.available end,
		GetNumActiveQuests = function() return #W.npcTalk.active end,
		GetOptions = function()
			local copy = {}
			for i, v in ipairs(W.npcTalk.options) do copy[i] = v end
			return copy
		end,
		ForceGossip = function() return W.npcTalk.force end,
		SelectOptionByIndex = function(i) log("option " .. i) if W.onSelect then W.onSelect() end end,
		SelectOption = function(id) log("optionID " .. id) if W.onSelect then W.onSelect() end end,
		SelectAvailableQuest = function(id) log("available " .. id) if W.onSelect then W.onSelect() end end,
		SelectActiveQuest = function(id) log("active " .. id) end,
		CloseGossip = function() log("closeGossip") end,
		GetFriendshipReputation = function() return W.npcTalk.friend or { friendshipFactionID = 0 } end,
		GetFriendshipReputationRanks = function() return { currentLevel = 2, maxLevel = 6 } end,
	}
	CloseQuest = function() log("closeQuest") end
	C_QuestInfoSystem = { GetQuestClassification = function(id) return W.npcTalk.classes[id] or 7 end }
	Enum.QuestClassification = { Important = 0, Legendary = 1, Campaign = 2, Calling = 3, Meta = 4, Recurring = 5, Questline = 6, Normal = 7 }
	Enum.QuestFrequency = { Default = 0, Daily = 1, Weekly = 2, ResetByScheduler = 3 }
	Enum.GossipOptionRecFlags = { QuestLabelPrepend = 1, PlayMovieLabelPrepend = 2 }
	GetTitleText = function() return "Wolves" end
	GetQuestText = function() return "Kill ten wolves." end
	GetGreetingText = function() return "Hail." end
	GetProgressText = function() return "Done yet?" end
	GetRewardText = function() return "Thanks." end
	QUEST_PREPEND, PLAY_MOVIE_PREPEND, GOSSIP_OPTION_PREPEND = "(Quest)", "(Movie)", "%s %s"
	NORMAL_QUEST_DISPLAY, TRIVIAL_QUEST_DISPLAY, IGNORED_QUEST_DISPLAY = "%s", "%s (low)", "%s (ignored)"
	GOODBYE = "Goodbye"
	local function color(r, g, b) return { GetRGB = function() return r, g, b end } end
	PURE_RED_COLOR, FACTION_ORANGE_COLOR, FACTION_YELLOW_COLOR, FACTION_GREEN_COLOR = color(1, 0, 0), color(1, .5, 0), color(1, 1, 0), color(0, 1, 0)
	PlaySound = function(s) W.sound = s end
	local unitName = UnitName
	UnitName = function(u) if u == "npc" or u == "questnpc" then return "Marshal Dughan" end return unitName(u) end
end

local function start(o, db)
	dialogGame(o)
	liveShowHide()
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owDialog == nil then db.owDialog = true end
	login(db)
	advance(0.1)
end

local function ours() return HB.Test.OwnWindow("dialog") end
local function ui() return HB.Test.Dialog() end
local function shown(f) return f ~= nil and f:IsShown() end
local function calls() return table.concat(W.calls, "|") end
local function gameGot() return table.concat(W.gameEvents, "|") end
-- the shown rows' texts, top to bottom
local function texts()
	local out = {}
	for _, r in ipairs(ui().rows) do if r.item then out[#out + 1] = r.text:GetText() end end
	return table.concat(out, " / ")
end
local function rowOf(text)
	for _, r in ipairs(ui().rows) do if r.item and r.text:GetText() == text then return r end end
end

test("dialog: off (the default): the game's frames keep their events", function()
	dialogGame()
	login({ modules = { ownwindows = true } })
	fire("GOSSIP_SHOW")
	fire("QUEST_DETAIL")
	eq(gameGot(), "CustomGossipFrameManager:GOSSIP_SHOW|QuestFrame:QUEST_DETAIL", "the game's dialogs answer")
	eq(ours(), nil, "ours never built")
end)

test("dialog: on, ours answers gossip; the game's frames get nothing", function()
	start()
	fire("GOSSIP_SHOW")
	eq(gameGot(), "", "the game's frames get no events")
	eq(shown(ours()), true, "ours shows")
	eq(W.sound, SOUNDKIT.IG_QUEST_LIST_OPEN, "the game's sound")
	eq(ui().header:GetText(), "Marshal Dughan", "the NPC's name")
	eq(texts(), "Greetings, traveller. / Wolves / Boar meat / (Quest) The story / Train me.", "text, offered, to hand in, options by orderIndex")
	rowOf("Wolves").scripts.OnClick(rowOf("Wolves"))
	rowOf("Boar meat").scripts.OnClick(rowOf("Boar meat"))
	rowOf("Train me.").scripts.OnClick(rowOf("Train me."))
	eq(calls(), "available 11|active 12|option 1", "the game's selections")
	GameTooltip.SetSpellByID = function(_, id) W.tipSpell = id end
	local story = rowOf("(Quest) The story")
	story.scripts.OnEnter(story)
	eq(W.tipSpell, 99, "an option's spell tooltip")
end)

test("dialog: the game's quest icons", function()
	start({ available = {
		{ title = "A", questID = 1, frequency = 0 }, { title = "B", questID = 2, frequency = 1 },
		{ title = "C", questID = 3, frequency = 0 }, { title = "D", questID = 4, frequency = 0, isTrivial = true },
	}, active = { { title = "E", questID = 5, isComplete = false, frequency = 0 }, { title = "F", questID = 6, isComplete = true, frequency = 0 } },
	classes = { [3] = 1 }, options = {} })
	fire("GOSSIP_SHOW")
	eq(rowOf("A").icon.texture, "Interface/GossipFrame/AvailableQuestIcon", "plain offer")
	eq(rowOf("B").icon.atlas, "Recurringavailablequesticon", "a daily")
	eq(rowOf("C").icon.atlas, "legendaryavailablequesticon", "legendary")
	eq(rowOf("D (low)").icon.vertex[1], 0.5, "trivial: greyed")
	eq(rowOf("E").icon.atlas, "SideInProgressquesticon", "in progress")
	eq(rowOf("F").icon.texture, "Interface/GossipFrame/ActiveQuestIcon", "complete")
end)

test("dialog: closing ours ends the gossip; the game's end closes ours without ending it again", function()
	start()
	fire("GOSSIP_SHOW")
	ui().goodbye.scripts.OnClick(ui().goodbye)
	eq(shown(ours()), false, "Goodbye closes")
	eq(calls(), "closeGossip", "and ends the gossip")
	eq(W.sound, SOUNDKIT.IG_QUEST_LIST_CLOSE, "with the game's sound")
	W.calls = {}
	fire("GOSSIP_SHOW")
	fire("GOSSIP_CLOSED", false)
	eq(shown(ours()), false, "the game ended it")
	eq(calls(), "", "not ended again")
end)

test("dialog: a quest picked from the gossip continues in its own page", function()
	start()
	fire("GOSSIP_SHOW")
	W.sound = nil
	fire("GOSSIP_CLOSED", true)
	eq(shown(ours()), false, "the gossip page goes, as the game's")
	eq(calls(), "", "the talk goes on: no gossip end")
	eq(W.sound, nil, "and no closing sound")
	fire("QUEST_DETAIL")
	eq(shown(ours()), true, "the quest step opens ours")
	eq(texts(), "Wolves / Kill ten wolves.", "the quest's text")
	eq(calls(), "", "no gossip closed")
	fire("QUEST_FINISHED")
	eq(shown(ours()), false, "the quest finished")
	eq(calls(), "", "nothing ended twice")
	fire("QUEST_PROGRESS")
	ours():Hide()
	eq(calls(), "closeQuest", "closing a quest page ends the quest talk")
end)

test("dialog: a continuing gossip end without a quest step: nothing stale acts", function()
	start()
	fire("GOSSIP_SHOW")
	local train = rowOf("Train me.")
	fire("GOSSIP_CLOSED", true)
	eq(shown(ours()), false, "closed")
	train.scripts.OnClick(train)
	ui().goodbye.scripts.OnClick(ui().goodbye)
	fire("GOSSIP_CLOSED", false)
	eq(calls(), "", "no stale choice and no second gossip end")
end)

test("dialog: one answer per GOSSIP_SHOW: the automatic choices first, then the game's single option, then ours", function()
	start(nil, { modules = { ownwindows = true, gossip = true }, autoVendorGossip = true })
	W.npcTalk.available, W.npcTalk.active = {}, {}
	W.npcTalk.options = { { name = "Let me browse your goods.", icon = 132060, gossipOptionID = 7, orderIndex = 0, flags = 0, selectOptionWhenOnlyOption = true } }
	fire("GOSSIP_SHOW")
	eq(calls(), "optionID 7", "the vendor choice only, once")
	eq(shown(ours()), false, "ours stays closed")
	W.calls = {}
	W.npcTalk.options[1].icon = 1
	fire("GOSSIP_SHOW")
	eq(calls(), "option 0", "the game's single-option rule, once")
	eq(shown(ours()), false, "nothing shows")
	W.calls = {}
	W.npcTalk.force = true
	fire("GOSSIP_SHOW")
	eq(calls(), "", "forced gossip: no choice")
	eq(shown(ours()), true, "ours shows the one option")
end)

test("dialog: a quest pick-up takes the gossip; its quest step opens ours once", function()
	start(nil, { modules = { ownwindows = true, quests = true }, pickupQuests = true })
	HB.QuestDB.StartsForGroup = function() return false end
	W.onSelect = function() fire("GOSSIP_CLOSED", true) fire("QUEST_DETAIL") end
	fire("GOSSIP_SHOW")
	W.onSelect = nil
	eq(calls():match("available 11") ~= nil, true, "the pick-up chose the quest")
	eq(select(2, calls():gsub("available", "")), 1, "once")
	eq(shown(ours()), true, "its quest step in ours")
	eq(ui().state.page, "quest", "on the quest page")
	eq(calls():find("closeGossip", 1, true), nil, "no stray gossip end")
end)

test("dialog: a gossip end inside a choice is no stray close", function()
	start(nil, { modules = { ownwindows = true, gossip = true }, autoVendorGossip = true })
	W.npcTalk.available, W.npcTalk.active = {}, {}
	W.npcTalk.options = { { name = "Let me browse your goods.", icon = 132060, gossipOptionID = 7, orderIndex = 0, flags = 0 } }
	W.onSelect = function() fire("GOSSIP_CLOSED", false) end
	fire("GOSSIP_SHOW")
	W.onSelect = nil
	eq(calls(), "optionID 7", "only the choice")
	eq(shown(ours()), false, "ours never opened")
end)

test("dialog: a texture kit's gossip shows the same data in ours", function()
	start()
	fire("GOSSIP_SHOW", "npe-guide")
	eq(shown(ours()), true, "ours")
	eq(texts():find("Train me.", 1, true) ~= nil, true, "with the options")
end)

test("dialog: the switch applies at once; switched on while the game's dialog is open, after it ends", function()
	dialogGame()
	liveShowHide()
	login({ modules = { ownwindows = true } })
	fire("GOSSIP_SHOW")
	GossipFrame:Show()
	W.gameEvents = {}
	HB.SetOption("owDialog", true)
	fire("GOSSIP_CLOSED", false)
	eq(gameGot(), "CustomGossipFrameManager:GOSSIP_CLOSED", "the open game dialog still hears its end")
	GossipFrame:Hide()
	advance(0.1)
	W.gameEvents = {}
	fire("GOSSIP_SHOW")
	eq(gameGot(), "", "then ours takes the route")
	eq(shown(ours()), true, "ours")
	HB.SetOption("owDialog", false)
	eq(shown(ours()), false, "switched off: ours closes")
	eq(calls(), "closeGossip", "ending its gossip")
	fire("GOSSIP_SHOW")
	eq(gameGot(), "CustomGossipFrameManager:GOSSIP_SHOW", "the game's route is back at once")
end)

test("dialog: a stock texture-kit frame open delays the takeover", function()
	dialogGame()
	liveShowHide()
	login({ modules = { ownwindows = true } })
	CustomGossipFrameManager.customFrame = CreateFrame("Frame")
	CustomGossipFrameManager.customFrame:Show()
	HB.SetOption("owDialog", true)
	W.gameEvents = {}
	fire("GOSSIP_CLOSED", false)
	eq(gameGot(), "CustomGossipFrameManager:GOSSIP_CLOSED", "its end reaches the game's manager")
	CustomGossipFrameManager.customFrame:Hide()
	advance(0.1)
	W.gameEvents = {}
	fire("GOSSIP_SHOW")
	eq(gameGot(), "", "then ours")
end)

test("dialog: the NPC's friendship bar", function()
	start({ friend = { friendshipFactionID = 7, reactionThreshold = 0, nextThreshold = 100, standing = 40, name = "Bob", text = "Hi", reaction = "Buddy" } })
	fire("GOSSIP_SHOW")
	eq(shown(ui().friend), true, "shown")
	eq(ui().friend.value, 40, "its standing")
	W.npcTalk.friend = nil
	fire("QUEST_LOG_UPDATE")
	eq(shown(ui().friend), false, "no friendship: hidden")
end)
