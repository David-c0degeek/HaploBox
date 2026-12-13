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
	-- the quest talk: W.quest (o.quest) holds the open quest's data
	W.quest = o.quest or {}
	local q = W.quest
	local function list(kind) return (kind == "choice" and q.choices or kind == "reward" and q.rewards or q.required) or {} end
	GetQuestID = function() return q.id or 101 end
	GetObjectiveText = function() return "Ten wolves." end
	GetSuggestedGroupSize = function() return q.group or 0 end
	GetNumQuestChoices = function() return #(q.choices or {}) end
	GetNumQuestRewards = function() return #(q.rewards or {}) end
	GetQuestItemInfo = function(kind, i)
		local it = list(kind)[i]
		if it then return it.name, it.icon, it.count, it.quality, it.usable ~= false, it.id end
	end
	GetQuestItemInfoLootType = function(kind, i) return list(kind)[i].currency and 1 or 0 end
	GetQuestItemLink = function(kind, i) return "link " .. kind .. " " .. i end
	C_QuestOffer = {
		GetQuestRewardCurrencyInfo = function(kind, i) return list(kind)[i].currency end,
		GetQuestOfferMajorFactionReputationRewards = function() return q.reps end,
		GetHideRequiredItems = function() return q.hideRequired end,
		GetQuestRequiredCurrencyInfo = function(i) return (q.requiredCurrencies or {})[i] end,
	}
	C_QuestInfoSystem.GetQuestRewardCurrencies = function() return q.currencies or {} end
	C_QuestInfoSystem.GetQuestRewardSpells = function() return q.spells or {} end
	C_QuestInfoSystem.GetQuestRewardSpellInfo = function(_, id) return (q.spellInfo or {})[id] end
	C_SpellBook = { IsSpellInSpellBook = function(id) return (q.known or {})[id] == true end }
	C_Garrison = { IsFollowerCollected = function() return false end }
	IsCharacterNewlyBoosted = function() return false end
	Enum.SpellBookSpellBank = { Player = 0 }
	Enum.QuestCompleteSpellType = { LegacyBehavior = 0, Follower = 1, Tradeskill = 2, Ability = 3, Aura = 4, Spell = 5,
		Unlock = 6, Companion = 7, QuestlineUnlock = 8, QuestlineReward = 9, QuestlineUnlockPart = 10, PossibleReward = 11 }
	GetRewardMoney = function() return q.money or 0 end
	GetRewardXP = function() return q.xp or 0 end
	GetRewardSkillPoints = function() if q.skill then return "Mining", 136248, q.skill end end
	GetRewardArtifactXP = function() return q.artifact or 0 end
	GetRewardHonor = function() return q.honor or 0 end
	GetRewardTitle = function() return q.title end
	C_QuestLog = C_QuestLog or {}
	C_QuestLog.QuestCanHaveWarModeBonus = function() return q.warMode end
	C_PvP = { IsWarModeDesired = function() return true end, GetWarModeRewardBonus = function() return 10 end }
	C_MajorFactions = { GetMajorFactionData = function(id) return { name = "Faction" .. id } end }
	GetNumQuestItems = function() return #(q.required or {}) end
	IsQuestItemHidden = function(i) return q.required[i].hidden and 1 or 0 end
	GetNumQuestCurrencies = function() return #(q.requiredCurrencies or {}) end
	GetQuestMoneyToGet = function() return q.price or 0 end
	GetMoney = function() return q.purse or 0 end
	IsQuestCompletable = function() return q.completable end
	QuestFlagsPVP = function() return q.pvp end
	QuestGetAutoAccept = function() return q.auto end
	GetNumActiveQuests = function() return #(q.greetActive or {}) end
	GetActiveTitle = function(i) return q.greetActive[i].title, q.greetActive[i].isComplete end
	GetActiveQuestID = function(i) return q.greetActive[i].questID end
	IsActiveQuestTrivial = function(i) return q.greetActive[i].isTrivial end
	GetNumAvailableQuests = function() return #(q.greetAvailable or {}) end
	GetAvailableTitle = function(i) return q.greetAvailable[i].title end
	GetAvailableQuestInfo = function(i)
		local a = q.greetAvailable[i]
		return a.isTrivial, 0, false, false, a.questID, false, false, nil
	end
	SelectActiveQuest = function(i) log("greet active " .. i) end
	SelectAvailableQuest = function(i) log("greet available " .. i) end
	AcceptQuest = function() log("accept") end
	DeclineQuest = function() log("decline") end
	AcknowledgeAutoAcceptQuest = function() log("acknowledge") end
	CompleteQuest = function() log("complete") end
	GetQuestReward = function(c) log("reward " .. c) end
	QuestChooseRewardError = function() log("chooseError") end
	QuestObjectiveTracker = { RemoveAutoQuestPopUp = function(_, id) log("popup " .. id) end }
	PlayAutoAcceptQuestSound = function() log("autoSound") end
	GameTooltip.SetQuestItem = function(_, kind, i) W.tip = "item " .. kind .. " " .. i end
	GameTooltip.SetQuestCurrency = function(_, kind, i) W.tip = "currency " .. kind .. " " .. i end
	GameTooltip.SetSpellByID = function(_, id) W.tip = "spell " .. id end
	GameTooltip_ShowCompareItem = function() W.compared = true end
	HandleModifiedItemClick = function(link) W.linked[#W.linked + 1] = link end
	ITEM_QUALITY_COLORS = { [3] = { r = 0, g = 0.44, b = 0.87 } }
	BreakUpLargeNumbers = tostring
	CURRENT_QUESTS, AVAILABLE_QUESTS, QUEST_OBJECTIVES = "Current Quests", "Available Quests", "Quest Objectives"
	QUEST_SUGGESTED_GROUP_NUM, TURN_IN_ITEMS, REQUIRED_MONEY = "Group: %d", "Required items:", "Required money:"
	REWARD_CHOICES, REWARD_CHOOSE, REWARD_ITEMS_ONLY, REWARD_ITEMS = "Choices", "Choose", "You will receive:", "You will also receive:"
	REWARD_TITLE, EXPERIENCE_COLON, BONUS_SKILLPOINTS, HONOR = "Title:", "Experience:", "%s skill:", "Honor"
	QUEST_REPUTATION_REWARD_TITLE, WAR_MODE_BONUS, PLUS_PERCENT_FORMAT, ARTIFACT_POWER = "%s rep", "War Mode", "+%d%%", "Artifact Power"
	REWARD_SPELL, REWARD_AURA, REWARD_ABILITY, REWARD_FOLLOWER = "You will learn:", "Aura:", "Ability:", "Follower:"
	REWARD_COMPANION, REWARD_TRADESKILL_SPELL, REWARD_UNLOCK = "Companion:", "Recipe:", "Unlock:"
	REWARD_QUESTLINE_UNLOCK, REWARD_QUESTLINE_REWARD, REWARD_QUESTLINE_UNLOCK_PART = "QL unlock:", "QL reward:", "QL part:"
	REWARD_POSSIBLE_QUEST_REWARD = "Possible:"
	ACCEPT, DECLINE, CANCEL, CONTINUE, COMPLETE_QUEST = "Accept", "Decline", "Cancel", "Continue", "Complete Quest"
	CONFIRM_ACCEPT_PVP_QUEST, CONFIRM_COMPLETE_EXPENSIVE_QUEST = "PvP quest?", "Pay?"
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
	eq(table.concat(ui().header.textColor, ","), table.concat(HB.Style.COLORS.gold, ","), "in the gold of a heading")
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
	eq(texts(), "Wolves / Kill ten wolves. / Quest Objectives / Ten wolves.", "the quest's text")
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

-- the shown reward tiles: name, and xN for a count over 1
local function tileNames()
	local out = {}
	for _, t in ipairs(ui().tiles) do
		if t.spec then
			local n = tostring(t.count:GetText() or "")
			out[#out + 1] = t.name:GetText() .. (n ~= "" and " x" .. n or "")
		end
	end
	return table.concat(out, " / ")
end
local function tileOf(name)
	for _, t in ipairs(ui().tiles) do if t.spec and t.name:GetText() == name then return t end end
end
local function click(b) b.scripts.OnClick(b) end
local function asking() return HB.Test.UIAsking() end

test("dialog: the quest greeting: quests to hand in, then those offered, each chosen by the game's index", function()
	start({ quest = { greetActive = { { title = "Boar meat", isComplete = true, questID = 12 } },
		greetAvailable = { { title = "Wolves", questID = 11 }, { title = "Rats", questID = 13, isTrivial = true } } } })
	fire("QUEST_GREETING")
	eq(texts(), "Hail. / Current Quests / Boar meat / Available Quests / Wolves / Rats (low)", "the game's greeting")
	eq(rowOf("Rats (low)").item.grey, true, "a low-level quest greyed")
	eq(shown(ui().primary), false, "no first button")
	eq(ui().goodbye:GetText(), "Goodbye", "Goodbye")
	click(rowOf("Rats (low)"))
	eq(W.sound, SOUNDKIT.IG_QUEST_LIST_SELECT, "the game's sound")
	click(rowOf("Boar meat"))
	eq(calls(), "greet available 2|greet active 1", "by the greeting's own index")
end)

test("dialog: a quest's details: text, objectives, group, every reward kind; Accept takes it", function()
	start({ quest = { group = 3,
		choices = { { name = "Sword", icon = 1, count = 1, quality = 3, id = 501 },
			{ currency = { name = "Coin", texture = 2, totalRewardAmount = 5, quality = 1, currencyID = 77 } } },
		rewards = { { name = "Bread", icon = 3, count = 5, id = 502, usable = false } },
		currencies = { { name = "Marks", texture = 4, totalRewardAmount = 2, currencyID = 78 } },
		money = 150, xp = 1000, skill = 5, honor = 20, artifact = 30, title = "the Brave",
		reps = { { factionID = 9, rewardAmount = 250 } }, warMode = true, spells = { 61, 62 },
		spellInfo = { [61] = { name = "Fireball", texture = 9, isSpellLearned = true },
			[62] = { name = "Frostbolt", texture = 9, isSpellLearned = true } }, known = { [62] = true } } })
	fire("QUEST_DETAIL")
	eq(texts(), "Wolves / Kill ten wolves. / Quest Objectives / Ten wolves. / Group: 3 / Artifact Power 30 / Choices"
		.. " / You will learn: / Title: / the Brave / You will also receive: / " .. HB.FormatMoney(150) .. " / Experience: 1000 / Mining skill: 5"
		.. " / Faction9 rep 250 / War Mode +10% / Honor 20", "the game's order")
	eq(tileNames(), "Sword / Coin x5 / Fireball / Bread x5 / Marks x2", "items, currencies, a spell not known yet")
	eq(tileOf("Bread").icon.vertex[2], 0, "an unusable item is red")
	local function enter(name) local t = tileOf(name) t.scripts.OnEnter(t) return W.tip end
	eq(enter("Sword"), "item choice 1", "an item's tooltip")
	eq(W.compared, true, "compared with what is worn")
	eq(enter("Coin"), "currency choice 2", "a currency choice's tooltip")
	eq(enter("Fireball"), "spell 61", "a spell's tooltip")
	eq(enter("Marks"), "currency reward 1", "a currency reward's tooltip")
	W.linked, W.modified = {}, { CHATLINK = true }
	click(tileOf("Sword"))
	eq(W.linked[1], "link choice 1", "a modified click links the item")
	W.modified = nil
	click(tileOf("Sword"))
	eq(ui().state.choice, 0, "nothing is picked on the details")
	eq(ui().primary:GetText(), "Accept", "Accept")
	eq(ui().goodbye:GetText(), "Decline", "Decline")
	click(ui().primary)
	eq(calls(), "accept", "takes the quest")
end)

test("dialog: Decline ends the quest talk once", function()
	start()
	fire("QUEST_DETAIL")
	click(ui().goodbye)
	eq(shown(ours()), false, "closed")
	eq(calls(), "closeQuest", "one end")
end)

test("dialog: an auto-accepted quest: acknowledged, no Decline; its popup goes when ours closes", function()
	start({ quest = { auto = true, id = 55 } })
	fire("QUEST_DETAIL")
	eq(shown(ui().goodbye), false, "no Decline")
	click(ui().primary)
	eq(calls(), "acknowledge", "the game's acknowledge")
	W.calls = {}
	ours():Hide()
	eq(calls(), "closeQuest|popup 55|autoSound", "closed: the tracker's popup goes, with the game's sound")
	W.calls = {}
	fire("QUEST_DETAIL")
	fire("QUEST_FINISHED")
	eq(calls(), "popup 55|autoSound", "also when the game ends it")
	W.calls = {}
	fire("QUEST_DETAIL")
	W.quest.auto, W.quest.id = false, 56
	fire("QUEST_DETAIL")
	eq(calls(), "popup 55|autoSound", "left for another quest's details: the popup goes")
	eq(shown(ui().goodbye), true, "an ordinary quest has Decline")
	W.calls = {}
	click(ui().primary)
	eq(calls(), "accept", "and Accept takes it")
end)

test("dialog: a PvP quest asks first; a stale answer acts on nothing", function()
	start({ quest = { pvp = true } })
	fire("QUEST_DETAIL")
	click(ui().primary)
	advance(0.1)
	eq(asking() ~= nil, true, "asks")
	eq(calls(), "", "not taken yet")
	HB.Test.Answer(true)
	eq(calls(), "accept", "yes takes it")
	W.calls = {}
	click(ui().primary)
	advance(0.1)
	HB.Test.Answer(false)
	eq(calls(), "decline", "Cancel declines it, as the game's")
	W.calls = {}
	click(ui().primary)
	advance(0.1)
	local a = asking()
	fire("QUEST_DETAIL")
	eq(asking(), nil, "a new page hides the question")
	a.q.accept(a.data)
	a.q.decline(a.data)
	eq(calls(), "", "and its late answer acts on nothing")
end)

test("dialog: a quest's progress: what to bring; Continue only when it can be completed", function()
	start({ quest = { required = { { name = "Pelt", icon = 5, count = 10 }, { name = "Secret", icon = 6, hidden = true } },
		requiredCurrencies = { { name = "Marks", texture = 4, requiredAmount = 3 } }, price = 500, purse = 100 } })
	fire("QUEST_PROGRESS")
	local owed = "Required money: " .. HB.FormatMoney(500)
	eq(texts(), "Wolves / Done yet? / Required items: / " .. owed, "the progress text")
	eq(rowOf(owed).item.red, true, "money short: red")
	eq(tileNames(), "Pelt x10 / Marks x3", "items not hidden, currencies")
	eq(ui().primary:GetText(), "Continue", "Continue")
	eq(ui().primary.disabled, true, "not completable: off")
	eq(ui().goodbye:GetText(), "Cancel", "Cancel")
	W.quest.completable, W.quest.hideRequired = true, true
	fire("QUEST_ITEM_UPDATE")
	eq(ui().primary.disabled, false, "completable: on")
	eq(tileNames(), "Marks x3", "items the game hides are not shown")
	click(ui().primary)
	eq(calls(), "complete", "the game's Continue")
end)

test("dialog: the rewards: several need one picked; a sole one is taken; none hands in", function()
	start({ quest = { choices = { { name = "Sword", icon = 1, id = 501 }, { name = "Axe", icon = 1, id = 503 } } } })
	fire("QUEST_COMPLETE")
	eq(texts(), "Wolves / Thanks. / Choose", "the reward page")
	eq(ui().primary:GetText(), "Complete Quest", "Complete Quest")
	click(ui().primary)
	eq(calls(), "chooseError", "none picked: the game's error")
	click(tileOf("Axe"))
	eq(ui().state.choice, 2, "picked")
	eq(shown(tileOf("Axe").mark), true, "and marked")
	eq(shown(tileOf("Sword").mark), false, "only that one")
	click(ui().primary)
	eq(calls(), "chooseError|reward 2", "hands in with it")
	W.calls = {}
	click(tileOf("Axe"))
	W.quest.choices[2] = { name = "Mace", icon = 1, id = 504 }
	fire("QUEST_ITEM_UPDATE")
	eq(ui().state.choice, 0, "the reward picked was replaced: no pick")
	eq(shown(tileOf("Mace").mark), false, "the new one is not marked")
	click(ui().primary)
	eq(calls(), "chooseError", "Complete asks for a pick again")
	W.calls = {}
	click(tileOf("Mace"))
	W.quest.choices[2] = { name = "Axe", icon = 1, id = 503 }
	click(ui().primary)
	eq(calls(), "chooseError", "replaced between the pick and Complete: not handed in")
	W.calls = {}
	fire("QUEST_ITEM_UPDATE")
	click(tileOf("Axe"))
	W.quest.choices[2] = { currency = { name = "Coin", texture = 2, totalRewardAmount = 5, currencyID = 503 } }
	fire("QUEST_ITEM_UPDATE")
	eq(ui().state.choice, 0, "a currency with the item's number in its place: no pick")
	click(ui().primary)
	eq(calls(), "chooseError", "and not handed in")
	W.quest.choices[2] = { name = "Axe", icon = 1, id = 503 }
	W.calls, W.quest.choices = {}, { { name = "Sword", icon = 1, id = 501 } }
	fire("QUEST_COMPLETE")
	eq(texts(), "Wolves / Thanks. / You will receive:", "a sole choice")
	click(ui().primary)
	eq(calls(), "reward 1", "is taken")
	W.calls, W.quest.choices = {}, {}
	fire("QUEST_COMPLETE")
	click(ui().primary)
	eq(calls(), "reward 0", "no choice: hands in")
end)

test("dialog: a turn-in that costs money asks; only an answer on the same page, reward and price acts", function()
	start({ quest = { price = 300, choices = { { name = "Sword", icon = 1, id = 501 }, { name = "Axe", icon = 1, id = 503 } } } })
	fire("QUEST_COMPLETE")
	click(tileOf("Axe"))
	local function ask()
		W.calls = {}
		click(ui().primary)
		advance(0.1)
		return asking()
	end
	eq(ask().q.text:find(HB.FormatMoney(300), 1, true) ~= nil, true, "asks with the price")
	HB.Test.Answer(true)
	eq(calls(), "reward 2", "yes hands in with the reward picked")
	ask()
	HB.Test.Answer(false)
	eq(calls(), "decline", "Cancel declines, as the game's")
	ask()
	click(tileOf("Sword"))
	eq(asking(), nil, "another reward picked: the question goes")
	click(tileOf("Axe"))
	local a = ask()
	W.quest.price = 400
	a.q.accept(a.data)
	a.q.decline(a.data)
	eq(calls(), "", "the price changed: nothing acts")
	W.quest.price = 300
	a = ask()
	W.quest.choices[2] = { name = "Mace", icon = 1, id = 504 }
	a.q.accept(a.data)
	eq(calls(), "", "another reward in its place: nothing acts")
	W.quest.choices[2] = { name = "Axe", icon = 1, id = 503 }
	a = ask()
	W.quest.id = 202
	fire("QUEST_COMPLETE")
	eq(asking(), nil, "another quest's page: the question goes")
	a.q.accept(a.data)
	eq(calls(), "", "its late answer acts on nothing")
	click(tileOf("Axe"))
	a = ask()
	fire("QUEST_FINISHED")
	eq(asking(), nil, "the talk ended: the question goes")
	a.q.accept(a.data)
	eq(calls(), "", "nothing acts")
end)

-- the game answers at once: an accept or hand-in fires the talk's next event inside the call
local function answeringGame()
	AcceptQuest = function() W.calls[#W.calls + 1] = "accept" fire("QUEST_FINISHED") end
	CompleteQuest = function() W.calls[#W.calls + 1] = "complete" fire("QUEST_COMPLETE") end
	GetQuestReward = function(c) W.calls[#W.calls + 1] = "reward " .. c fire("QUEST_FINISHED") end
end
-- the dialog on at login, or switched on after the quest part started (its handlers then after
-- the quest part's)
local function startBoth(live, db, o)
	db = db or {}
	db.modules = { ownwindows = true, quests = true }
	db.owDialog = not live
	start(o, db)
	if live then HB.SetOption("owDialog", true) advance(0.1) end
	HB.QuestDB.StartsForGroup = function() return false end
	HB.QuestDB.ProvidesItem = function() return false end
	HB.UnitIsNpc = function() return true end
	answeringGame()
end

for _, live in ipairs({ false, true }) do
	local when = live and " (switched on live)" or " (on at login)"
	test("dialog: a quest the quest part accepts at once leaves no stale details" .. when, function()
		startBoth(live, { pickupQuests = true })
		fire("QUEST_DETAIL")
		eq(calls(), "accept", "the quest part took it")
		eq(shown(ours()), false, "ours is closed")
		eq(calls():find("closeQuest", 1, true), nil, "the game ended the talk: not ended again")
	end)
	test("dialog: a hand-in the quest part answers at once leaves no stale page" .. when, function()
		startBoth(live, { turnInQuests = true }, { quest = { completable = true, choices = { { name = "Sword", icon = 1, id = 501 } } } })
		fire("QUEST_PROGRESS")
		eq(calls(), "complete|reward 1", "the quest part handed it in")
		eq(shown(ours()), false, "ours is closed")
		eq(calls():find("closeQuest", 1, true), nil, "not ended again")
	end)
	test("dialog: an accept that does not go through keeps the details shown" .. when, function()
		startBoth(live, { pickupQuests = true })
		AcceptQuest = function() W.calls[#W.calls + 1] = "accept" end
		fire("QUEST_DETAIL")
		eq(calls(), "accept", "tried")
		eq(shown(ours()), true, "the offer stays in ours")
		eq(ui().state.quest, "QUEST_DETAIL", "on its details")
	end)
	test("dialog: a new quest offered inside an earlier part's finish handler stays shown" .. when, function()
		local offered = false
		HB.NewModule("probe", { OnEnable = function(m)
			m:RegisterEvent("QUEST_FINISHED", function()
				if offered then return end
				offered = true
				fire("QUEST_DETAIL")
			end)
		end })
		startBoth(live, { pickupQuests = false })
		fire("QUEST_DETAIL")
		eq(shown(ours()), true, "the first offer shown")
		fire("QUEST_FINISHED")
		eq(offered, true, "the next offer came inside the finish")
		eq(shown(ours()), true, "the next offer stays shown")
		eq(ui().state.quest, "QUEST_DETAIL", "on its details")
	end)
	test("dialog: a leader's shared quest accepted at once leaves ours closed" .. when, function()
		startBoth(live, { autoAcceptShared = true })
		HB.IsLeaderName = function() return true end
		HB.UnitIsNpc = function() return false end
		UnitIsPlayer = function() return true end
		UnitExists = function() return true end
		fire("QUEST_DETAIL")
		eq(calls(), "accept", "taken")
		eq(shown(ours()), false, "ours is closed")
	end)
end
