-- Own windows: one NPC dialog for gossip and quests, in place of the game's GossipFrame and
-- QuestFrame (Blizzard_UIPanels_Game, Mainline files as Camelot loads them). The gossip page:
-- the NPC's text, the quests it offers and those you can hand in, its options, its friendship.
-- The quest pages: the greeting, a quest's details, its progress and its rewards, with the
-- game's buttons. Opened from the game's own events (the "event" kind of OwnWindows).
local HB = HaploBox
local OW = HB.OwnWindows

local W, H = 380, 520
local ICON = 16
local TILE_W, TILE_H = (W - 40) / 2, 40
local ASK_PVP, ASK_TURNIN = "HaploBoxDialogPvp", "HaploBoxDialogTurnIn"

local win, header, scroll, content, friend, goodbye, primary
-- what a reward is: its kind and ID together (an item's and a currency's IDs overlap)
local function rewardKey(s) return s and (s.object .. ":" .. tostring(s.id)) end
local rows, tiles = {}, {}
-- serial: one per page shown, so a question asked on a page acts only while that page stays;
-- choice, pickID: the reward picked, by index and by what it is (rewardKey); auto: the
-- quest ID of the auto-accepted quest shown
local state = { page = nil, quest = nil, continuing = false, serial = 0, choice = 0, pickID = nil, auto = nil }
local paint

-- a game call's results, none when it is missing or fails
local function get(fn, ...)
	return (function(ok, ...) if ok then return ... end end)(HB.PCall(fn, ...))
end
local function num(v) return HB.Readable(v, "number") or 0 end

-- blizzard: own-dialog
local GOSSIP_ROUTES = { frame = "CustomGossipFrameManager", events = { "GOSSIP_SHOW", "GOSSIP_CLOSED" } }
-- blizzard: own-dialog
local QUEST_ROUTES = { frame = "QuestFrame", events = { "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS",
	"QUEST_COMPLETE", "QUEST_FINISHED", "QUEST_ITEM_UPDATE" } }

-- a quest's icon as the game's QuestUtil picks it from its classification (GetQuestIconOffer,
-- GetQuestIconActive): an atlas, or a file at 16x16
-- blizzard: own-dialog
local function questIcon(q, active)
	local c = C_QuestInfoSystem.GetQuestClassification(q.questID, q.questInfoID)
	local K = Enum.QuestClassification
	local campaign, calling, legendary = c == K.Campaign, c == K.Calling, c == K.Legendary
	local important, meta = c == K.Important, c == K.Meta
	local F = Enum.QuestFrequency
	local recurring = not meta and (q.frequency == F.Daily or q.frequency == F.Weekly or q.frequency == F.ResetByScheduler)
	if not active then
		if campaign then return "CampaignAvailableQuestIcon", true
		elseif legendary then return "legendaryavailablequesticon", true
		elseif calling then return "CampaignAvailableDailyQuestIcon", true
		elseif important then return "importantavailablequesticon", true
		elseif meta then return "Wrapperavailablequesticon", true
		elseif recurring then return "Recurringavailablequesticon", true
		elseif c == K.Recurring then return "Interface/GossipFrame/DailyActiveQuestIcon", false end
		return "Interface/GossipFrame/AvailableQuestIcon", false
	end
	if q.isComplete then
		if campaign then return "CampaignActiveQuestIcon", true
		elseif calling then return "CampaignActiveDailyQuestIcon", true
		elseif recurring then return "Recurringactivequesticon", true
		elseif legendary then return "legendaryactivequesticon", true
		elseif important then return "importantactivequesticon", true
		elseif meta then return "Wrapperactivequesticon", true end
		return "Interface/GossipFrame/ActiveQuestIcon", false
	end
	if campaign or calling then return "CampaignInProgressQuestIcon", true
	elseif recurring then return "RepeatableInProgressquesticon", true
	elseif legendary then return "legendaryInProgressquesticon", true
	elseif important then return "importantInProgressquesticon", true
	elseif meta then return "WrapperInProgressquesticon", true end
	return "SideInProgressquesticon", true
end

-- an option's text with the game's prepends (GossipOptionButtonMixin:Setup)
-- blizzard: own-dialog
local function optionText(o)
	local F = Enum.GossipOptionRecFlags
	local flags = o.flags or 0
	local pre = {}
	if bit.band(flags, F.QuestLabelPrepend) ~= 0 then pre[#pre + 1] = QUEST_PREPEND end
	if bit.band(flags, F.PlayMovieLabelPrepend) ~= 0 then pre[#pre + 1] = PLAY_MOVIE_PREPEND end
	if #pre == 0 then return o.name end
	return GOSSIP_OPTION_PREPEND:format(table.concat(pre, " "), o.name)
end

-- the game's rule: no quests and one option it marks so: that option is chosen, nothing shows
-- (GossipFrameSharedMixin:HandleShow)
-- blizzard: own-dialog
local function soleOption()
	local G = C_GossipInfo
	if G.GetNumAvailableQuests() ~= 0 or G.GetNumActiveQuests() ~= 0 then return false end
	local options = G.GetOptions()
	local o = #options == 1 and options[1]
	if not (o and o.selectOptionWhenOnlyOption and not G.ForceGossip()) then return false end
	G.SelectOptionByIndex(o.orderIndex)
	return true
end

-- the friendship colour (NPCFriendshipStatusBarMixin:GetColorIndex, four colours)
local function colorIndex(rank, ranks)
	local n = 4
	if ranks < n then
		if rank == 1 then return 1 elseif rank == ranks then return n end
		return 3
	end
	local small, large = math.floor(ranks / n), math.ceil(ranks / n)
	local bigChunks = ranks % n
	local top = bigChunks * large
	if rank <= top then return math.ceil(rank / large) end
	return bigChunks + math.ceil((rank - top) / small)
end

-- blizzard: own-dialog
local function paintFriend()
	local f = C_GossipInfo.GetFriendshipReputation(0)
	local id = f and f.friendshipFactionID
	friend:SetShown(id ~= nil and id > 0)
	if not friend:IsShown() then return end
	local lo, hi, v = f.reactionThreshold, f.nextThreshold, f.standing
	if not hi then lo, hi, v = 0, 1, 1 end
	friend.icon:SetTexture(f.texture or "Interface\\Common\\friendship-heart")
	local c
	if f.overrideColor then
		c = f.overrideColor
	else
		local r = C_GossipInfo.GetFriendshipReputationRanks(id)
		c = colorIndex(r.currentLevel, r.maxLevel)
	end
	local color = ({ PURE_RED_COLOR, FACTION_ORANGE_COLOR, FACTION_YELLOW_COLOR, FACTION_GREEN_COLOR })[c]
	friend:SetMinMaxValues(lo, hi)
	friend:SetValue(v)
	if color then friend:SetStatusBarColor(color:GetRGB()) end
end

local function row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, content)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetPoint("TOPLEFT", 0, -1)
	r.text = HB.Style.Text(r, 13)
	r.text:SetPoint("TOPLEFT", ICON + 6, 0)
	r.text:SetPoint("RIGHT")
	r.text:SetJustifyH("LEFT")
	-- a choice only from the page shown now: a closed window's rows do nothing
	r:SetScript("OnClick", function(self) if self.click and win:IsShown() then self.click() end end)
	r:SetScript("OnEnter", function(self)
		if not self.spellID then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetSpellByID(self.spellID)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	rows[i] = r
	return r
end

-- blizzard: own-dialog
local function tileEnter(self)
	local s = self.spec
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if s.object == "item" then
		GameTooltip:SetQuestItem(s.type, s.index)
		GameTooltip_ShowCompareItem(GameTooltip)
	elseif s.object == "currency" then
		GameTooltip:SetQuestCurrency(s.type, s.index)
	else
		GameTooltip:SetSpellByID(s.spellID)
	end
	GameTooltip:Show()
end

-- a linked item (a modified click), or on the reward page the reward chosen
-- blizzard: own-dialog
local function tileClick(self)
	local s = self.spec
	if not win:IsShown() then return end
	if IsModifiedClick() and s.object == "item" then
		HandleModifiedItemClick(GetQuestItemLink(s.type, s.index))
	elseif s.choose then
		state.choice, state.pickID = s.index, rewardKey(s)
		HB.UI.HideAsk(ASK_TURNIN)
		paint()
	end
end

local function tile(i)
	local t = tiles[i]
	if t then return t end
	t = CreateFrame("Button", nil, content)
	t:SetSize(TILE_W - 4, TILE_H)
	t.mark = t:CreateTexture(nil, "BACKGROUND")
	t.mark:SetAllPoints()
	t.mark:SetColorTexture(1, 0.82, 0, 0.25)
	t.icon = t:CreateTexture(nil, "ARTWORK")
	t.icon:SetSize(36, 36)
	t.icon:SetPoint("LEFT", 2, 0)
	t.count = HB.Style.Text(t, 12)
	t.count:SetPoint("BOTTOMRIGHT", t.icon, "BOTTOMRIGHT", -1, 2)
	t.name = HB.Style.Text(t, 12)
	t.name:SetPoint("LEFT", t.icon, "RIGHT", 6, 0)
	t.name:SetPoint("RIGHT", -2, 0)
	t.name:SetJustifyH("LEFT")
	t:SetScript("OnEnter", tileEnter)
	t:SetScript("OnLeave", function() GameTooltip:Hide() end)
	t:SetScript("OnClick", tileClick)
	tiles[i] = t
	return t
end

-- an item, currency or spell: { type, index, object, name, icon, count, quality, usable,
-- spellID, choose (a reward to pick) }; not usable is red, as the game's
local function paintTile(t, s)
	t.spec = s
	t.icon:SetTexture(s.icon)
	local red = s.usable == false
	t.icon:SetVertexColor(red and 0.9 or 1, red and 0 or 1, red and 0 or 1)
	t.count:SetText((s.count or 0) > 1 and s.count or "")
	t.name:SetText(s.name or "")
	local c = s.quality and ITEM_QUALITY_COLORS[s.quality]
	if red then t.name:SetTextColor(0.9, 0, 0)
	elseif c then t.name:SetTextColor(c.r, c.g, c.b)
	else t.name:SetTextColor(HB.Style.Color("text")) end
	t.mark:SetShown(s.choose == true and state.choice == s.index and state.pickID == rewardKey(s))
	t:Show()
end

-- a text row at y: { text, icon, atlas, grey, click, spellID, head, red } (head: a heading;
-- no click: plain text); its height with the gap after it
local function placeRow(it, i, y)
	local r = row(i)
	r:ClearAllPoints()
	r:SetPoint("LEFT", content, "LEFT", 0, 0)
	r:SetPoint("RIGHT", content, "RIGHT", 0, 0)
	r:SetPoint("TOP", content, "TOP", 0, -y)
	r.click, r.spellID = it.click, it.spellID
	r:EnableMouse(it.click ~= nil)
	r.text:ClearAllPoints()
	r.text:SetPoint("TOPLEFT", it.click and (ICON + 6) or 0, 0)
	r.text:SetPoint("RIGHT")
	r.text:SetText(it.text)
	if it.red then r.text:SetTextColor(1, 0.1, 0.1) else r.text:SetTextColor(HB.Style.Color(it.head and "gold" or "text")) end
	r.icon:SetShown(it.icon ~= nil)
	if it.atlas then
		r.icon:SetAtlas(it.icon, true)
	elseif it.icon then
		r.icon:SetSize(ICON, ICON)
		r.icon:SetTexture(it.icon)
	end
	if it.icon then r.icon:SetVertexColor(it.grey and 0.5 or 1, it.grey and 0.5 or 1, it.grey and 0.5 or 1) end
	local h = math.max((r.text:GetStringHeight() or 13) + 4, it.click and ICON + 2 or 0)
	r:SetHeight(h)
	r.item = it
	r:Show()
	return h + (it.gap or 4)
end

-- the page top to bottom: text rows, and { tiles } (items two to a row)
local function layout(items)
	local y, n, t = 0, 0, 0
	for _, it in ipairs(items) do
		if it.tiles then
			for k, s in ipairs(it.tiles) do
				t = t + 1
				local f = tile(t)
				f:ClearAllPoints()
				f:SetPoint("TOPLEFT", content, "TOPLEFT", (k - 1) % 2 * TILE_W, -(y + math.floor((k - 1) / 2) * (TILE_H + 4)))
				paintTile(f, s)
			end
			y = y + math.ceil(#it.tiles / 2) * (TILE_H + 4) + (it.gap or 4)
		else
			n = n + 1
			y = y + placeRow(it, n, y)
		end
	end
	for i = n + 1, #rows do rows[i]:Hide() rows[i].item = nil end
	for i = t + 1, #tiles do tiles[i]:Hide() tiles[i].spec = nil end
	content:SetHeight(math.max(y, 1))
end

-- blizzard: own-dialog
-- click: the greeting's own choice; the gossip's by quest ID otherwise
local function questRow(q, active, click)
	local icon, atlas = questIcon(q, active)
	local fmt = q.isIgnored and IGNORED_QUEST_DISPLAY or q.isTrivial and TRIVIAL_QUEST_DISPLAY or NORMAL_QUEST_DISPLAY
	local G = C_GossipInfo
	return { text = fmt:format(q.title), icon = icon, atlas = atlas, grey = q.isIgnored or q.isTrivial,
		click = click or function()
			if active then G.SelectActiveQuest(q.questID) else G.SelectAvailableQuest(q.questID) end
		end }
end

-- the gossip page in the game's order (GossipFrameSharedMixin:Update): the text, the quests
-- offered, the quests to hand in, then the options by orderIndex
-- blizzard: own-dialog
local function gossipItems()
	local G = C_GossipInfo
	local items = { { text = G.GetText() or "", gap = 14 } }
	local available, active = G.GetAvailableQuests(), G.GetActiveQuests()
	for _, q in ipairs(available) do items[#items + 1] = questRow(q, false) end
	if #available > 0 then items[#items].gap = 12 end
	for _, q in ipairs(active) do items[#items + 1] = questRow(q, true) end
	if #active > 0 then items[#items].gap = 12 end
	local options = G.GetOptions()
	table.sort(options, function(a, b) return a.orderIndex < b.orderIndex end)
	for _, o in ipairs(options) do
		items[#items + 1] = { text = optionText(o), icon = o.overrideIconID or o.icon, spellID = o.spellID,
			click = function() G.SelectOptionByIndex(o.orderIndex) end }
	end
	return items
end

-- the greeting: the NPC's text, its quests to hand in, then those it offers
-- (QuestFrameGreetingPanel_OnShow)
-- blizzard: own-dialog
local function greetingItems()
	local items = { { text = get(GetGreetingText) or "", gap = 14 } }
	local active, available = num(get(GetNumActiveQuests)), num(get(GetNumAvailableQuests))
	local function pick(fn, i)
		return function()
			PlaySound(SOUNDKIT.IG_QUEST_LIST_SELECT)
			fn(i)
		end
	end
	if active > 0 then
		items[#items + 1] = { text = CURRENT_QUESTS, head = true }
		for i = 1, active do
			local title, isComplete = get(GetActiveTitle, i)
			local q = { title = title or "", isComplete = isComplete, questID = get(GetActiveQuestID, i),
				isTrivial = get(IsActiveQuestTrivial, i) }
			items[#items + 1] = questRow(q, true, pick(SelectActiveQuest, i))
		end
		items[#items].gap = 12
	end
	if available > 0 then
		items[#items + 1] = { text = AVAILABLE_QUESTS, head = true }
		for i = 1, available do
			local isTrivial, frequency, _, _, questID, _, _, questInfoID = get(GetAvailableQuestInfo, i)
			local q = { title = get(GetAvailableTitle, i) or "", isTrivial = isTrivial, frequency = frequency,
				questID = questID, questInfoID = questInfoID }
			items[#items + 1] = questRow(q, false, pick(SelectAvailableQuest, i))
		end
	end
	return items
end

-- an offered item or currency (kind: "choice", "reward" or "required"), by the game's loot
-- type for a choice (QuestInfo_ShowRewards)
-- blizzard: own-dialog
local function currencyTile(kind, i, c)
	if type(c) ~= "table" then return nil end
	return { type = kind, index = i, object = "currency", name = c.name, icon = c.texture,
		count = kind == "required" and c.requiredAmount or c.totalRewardAmount, quality = c.quality, id = c.currencyID }
end
-- blizzard: own-dialog
local function rewardTile(kind, i)
	if kind == "choice" and num(get(GetQuestItemInfoLootType, kind, i)) == 1 then
		return currencyTile(kind, i, get(C_QuestOffer.GetQuestRewardCurrencyInfo, kind, i))
	end
	local name, texture, count, quality, usable, itemID = get(GetQuestItemInfo, kind, i)
	return { type = kind, index = i, object = "item", name = name, icon = texture, count = count,
		quality = quality, usable = usable, id = itemID }
end

-- the reward at a choice's index, to tell one the game replaced there
local function choiceKey(i)
	return i > 0 and rewardKey(rewardTile("choice", i)) or nil
end

-- a pick stays only while its index still holds the reward picked
local function checkPick()
	if state.choice > 0 and choiceKey(state.choice) ~= state.pickID then
		state.choice, state.pickID = 0, nil
		HB.UI.HideAsk(ASK_TURNIN)
	end
end

-- the spells the game shows: learnable ones, in its groups under its headings
-- (QuestInfo_ShowRewards with GetRewardSpellBucketType)
-- blizzard: own-dialog
local SPELL_ORDER, SPELL_HEADER
local function spellBucket(s)
	local T = Enum.QuestCompleteSpellType
	if s.type and s.type ~= T.LegacyBehavior then return s.type
	elseif s.isTradeskillSpell then return T.Tradeskill
	elseif s.isBoostSpell then return T.Ability
	elseif s.garrFollowerID then return T.Follower
	elseif s.isSpellLearned then return T.Spell
	elseif s.genericUnlock then return T.Unlock end
	return T.Aura
end
-- blizzard: own-dialog
local function spellItems(items, questID, spells)
	if not SPELL_ORDER then
		local T = Enum.QuestCompleteSpellType
		SPELL_ORDER = { T.Follower, T.Companion, T.Tradeskill, T.Ability, T.Aura, T.Spell, T.Unlock,
			T.QuestlineUnlock, T.QuestlineReward, T.QuestlineUnlockPart, T.PossibleReward }
		SPELL_HEADER = { [T.Follower] = REWARD_FOLLOWER, [T.Companion] = REWARD_COMPANION,
			[T.Tradeskill] = REWARD_TRADESKILL_SPELL, [T.Ability] = REWARD_ABILITY, [T.Aura] = REWARD_AURA,
			[T.Spell] = REWARD_SPELL, [T.Unlock] = REWARD_UNLOCK, [T.QuestlineUnlock] = REWARD_QUESTLINE_UNLOCK,
			[T.QuestlineReward] = REWARD_QUESTLINE_REWARD, [T.QuestlineUnlockPart] = REWARD_QUESTLINE_UNLOCK_PART,
			[T.PossibleReward] = REWARD_POSSIBLE_QUEST_REWARD }
	end
	local buckets = {}
	for _, id in ipairs(spells) do
		local s = get(C_QuestInfoSystem.GetQuestRewardSpellInfo, questID, id)
		local known = get(C_SpellBook.IsSpellInSpellBook, id, Enum.SpellBookSpellBank.Player, true)
		if type(s) == "table" and s.texture and not known and (not s.isBoostSpell or get(IsCharacterNewlyBoosted))
			and not (s.garrFollowerID and get(C_Garrison.IsFollowerCollected, s.garrFollowerID)) then
			local b = spellBucket(s)
			buckets[b] = buckets[b] or {}
			table.insert(buckets[b], { object = "spell", name = s.name, icon = s.texture, spellID = id, quiet = s.hideSpellLearnText })
		end
	end
	for _, b in ipairs(SPELL_ORDER) do
		local list = buckets[b]
		if list then
			if not list[1].quiet then items[#items + 1] = { text = SPELL_HEADER[b], head = true } end
			items[#items + 1] = { tiles = list, gap = 10 }
		end
	end
end

-- a quest's rewards as the game lists them for an NPC's quest (QuestInfo_ShowRewards):
-- the choices, the spells, the title, then what comes with it. choose: the reward page,
-- where a choice is picked.
-- blizzard: own-dialog
local function rewardItems(items, choose)
	local questID = get(GetQuestID)
	local choices = num(get(GetNumQuestChoices))
	local fixed = num(get(GetNumQuestRewards))
	local currencies = questID and get(C_QuestInfoSystem.GetQuestRewardCurrencies, questID) or {}
	local spells = questID and get(C_QuestInfoSystem.GetQuestRewardSpells, questID) or {}
	local money, xp = num(get(GetRewardMoney)), num(get(GetRewardXP))
	local skillName, _, skillPoints = get(GetRewardSkillPoints)
	local artifactXP, honor = num(get(GetRewardArtifactXP)), num(get(GetRewardHonor))
	local title = get(GetRewardTitle)
	local reps = get(C_QuestOffer.GetQuestOfferMajorFactionReputationRewards) or {}
	local warMode = questID and get(C_QuestLog.QuestCanHaveWarModeBonus, questID) and get(C_PvP.IsWarModeDesired)
	if artifactXP > 0 then items[#items + 1] = { text = ARTIFACT_POWER .. " " .. BreakUpLargeNumbers(artifactXP) } end
	if choices > 0 then
		local several = choose and choices > 1
		items[#items + 1] = { text = choices == 1 and REWARD_ITEMS_ONLY or several and REWARD_CHOOSE or REWARD_CHOICES, head = true }
		local list = {}
		for i = 1, choices do
			local s = rewardTile("choice", i)
			if s then
				s.choose = several
				list[#list + 1] = s
			end
		end
		items[#items + 1] = { tiles = list, gap = 10 }
	end
	if questID and #spells > 0 then spellItems(items, questID, spells) end
	if title then
		items[#items + 1] = { text = REWARD_TITLE, head = true }
		items[#items + 1] = { text = title, gap = 10 }
	end
	if not (fixed > 0 or #currencies > 0 or money > 0 or xp > 0 or honor > 0 or #reps > 0) then return end
	items[#items + 1] = { text = (choices > 0 or #spells > 0 or title) and REWARD_ITEMS or REWARD_ITEMS_ONLY, head = true }
	if money > 0 then items[#items + 1] = { text = HB.FormatMoney(money) } end
	if xp > 0 then items[#items + 1] = { text = EXPERIENCE_COLON .. " " .. BreakUpLargeNumbers(xp) } end
	if skillPoints then
		items[#items + 1] = { text = (skillName and BONUS_SKILLPOINTS:format(skillName) or "") .. " " .. skillPoints }
	end
	local list = {}
	for i = 1, fixed do list[#list + 1] = rewardTile("reward", i) end
	for i, c in ipairs(currencies) do list[#list + 1] = currencyTile("reward", i, c) end
	if #list > 0 then items[#items + 1] = { tiles = list } end
	for _, r in ipairs(reps) do
		local f = get(C_MajorFactions.GetMajorFactionData, r.factionID)
		items[#items + 1] = { text = QUEST_REPUTATION_REWARD_TITLE:format(f and f.name or "") .. " " .. BreakUpLargeNumbers(r.rewardAmount or 0) }
	end
	if warMode then items[#items + 1] = { text = WAR_MODE_BONUS .. " " .. PLUS_PERCENT_FORMAT:format(num(get(C_PvP.GetWarModeRewardBonus))) } end
	if honor > 0 then items[#items + 1] = { text = HONOR .. " " .. BreakUpLargeNumbers(honor) } end
end

local function titled(text)
	return { { text = get(GetTitleText) or "", head = true, gap = 8 }, { text = text or "", gap = 14 } }
end

-- a quest's details (QUEST_TEMPLATE_DETAIL): its text, what to do, the group it needs, its rewards
-- blizzard: own-dialog
local function detailItems()
	local items = titled(get(GetQuestText))
	items[#items + 1] = { text = QUEST_OBJECTIVES, head = true }
	items[#items + 1] = { text = get(GetObjectiveText) or "", gap = 10 }
	local group = num(get(GetSuggestedGroupSize))
	if group > 0 then items[#items + 1] = { text = QUEST_SUGGESTED_GROUP_NUM:format(group), gap = 10 } end
	rewardItems(items, false)
	return items
end

-- what the quest asks to be brought: money (red when short), items the game does not hide,
-- currencies (QuestFrameProgressItems_Update)
-- blizzard: own-dialog
local function progressItems()
	local items = titled(get(GetProgressText))
	local money = num(get(GetQuestMoneyToGet))
	local list = {}
	if not get(C_QuestOffer.GetHideRequiredItems) then
		for i = 1, num(get(GetNumQuestItems)) do
			if num(get(IsQuestItemHidden, i)) == 0 then list[#list + 1] = rewardTile("required", i) end
		end
	end
	for i = 1, num(get(GetNumQuestCurrencies)) do
		list[#list + 1] = currencyTile("required", i, get(C_QuestOffer.GetQuestRequiredCurrencyInfo, i))
	end
	if #list > 0 then items[#items + 1] = { text = TURN_IN_ITEMS, head = true } end
	if money > 0 then
		items[#items + 1] = { text = REQUIRED_MONEY .. " " .. HB.FormatMoney(money), red = money > num(get(GetMoney)) }
	end
	if #list > 0 then items[#items + 1] = { tiles = list } end
	return items
end

-- blizzard: own-dialog
local function rewardPageItems()
	checkPick()
	local items = titled(get(GetRewardText))
	rewardItems(items, true)
	return items
end

-- true while the page a question was asked on is still the one shown, for the same quest
-- (and on the reward page, the same reward and price): its answer may act
-- blizzard: own-dialog
local function current(t)
	if not (win:IsShown() and state.page == "quest" and state.serial == t.serial and state.quest == t.page
		and get(GetQuestID) == t.questID) then return false end
	return t.page ~= "QUEST_COMPLETE" or (state.choice == t.choice and state.pickID == t.reward
		and choiceKey(t.choice) == t.reward and num(get(GetQuestMoneyToGet)) == t.money)
end

-- Accept (QuestDetailAcceptButton_OnClick): a PvP quest asks first, as the game's
-- CONFIRM_ACCEPT_PVP_QUEST; its Cancel declines the quest
-- blizzard: own-dialog
local function accept()
	if get(QuestFlagsPVP) then
		local t = { serial = state.serial, page = "QUEST_DETAIL", questID = get(GetQuestID) }
		HB.UI.Ask({ id = ASK_PVP, text = CONFIRM_ACCEPT_PVP_QUEST, acceptText = ACCEPT, declineText = CANCEL,
			accept = function() if current(t) then AcceptQuest() end end,
			decline = function()
				if not current(t) then return end
				DeclineQuest()
				PlaySound(SOUNDKIT.IG_QUEST_CANCEL)
			end })
	elseif state.auto then
		AcknowledgeAutoAcceptQuest()
	else
		AcceptQuest()
	end
end

-- Complete Quest (QuestRewardCompleteButton_OnClick): a sole choice is taken, several need
-- one picked, money to pay asks first (CONFIRM_COMPLETE_EXPENSIVE_QUEST)
-- blizzard: own-dialog
local function turnIn()
	local choices = num(get(GetNumQuestChoices))
	if choices == 1 then state.choice, state.pickID = 1, choiceKey(1) end
	checkPick()
	if state.choice == 0 and choices > 0 then
		QuestChooseRewardError()
		return
	end
	local money = num(get(GetQuestMoneyToGet))
	if money <= 0 then
		GetQuestReward(state.choice)
		return
	end
	local t = { serial = state.serial, page = "QUEST_COMPLETE", questID = get(GetQuestID), choice = state.choice,
		reward = state.pickID, money = money }
	HB.UI.Ask({ id = ASK_TURNIN, text = CONFIRM_COMPLETE_EXPENSIVE_QUEST .. "\n" .. HB.FormatMoney(money),
		acceptText = COMPLETE_QUEST, declineText = CANCEL,
		accept = function()
			if not current(t) then return end
			GetQuestReward(t.choice)
			PlaySound(SOUNDKIT.IG_QUEST_LIST_COMPLETE)
		end,
		decline = function()
			if not current(t) then return end
			DeclineQuest()
			PlaySound(SOUNDKIT.IG_QUEST_CANCEL)
		end })
end

-- Continue (QuestProgressCompleteButton_OnClick)
-- blizzard: own-dialog
local function continue()
	CompleteQuest()
	PlaySound(SOUNDKIT.IG_QUEST_LIST_OPEN)
end

-- each quest page: its rows, its first button (and when it is live), its second button's text
-- blizzard: own-dialog
local PAGES = {
	QUEST_GREETING = { items = greetingItems, close = function() return GOODBYE end },
	QUEST_DETAIL = { items = detailItems, act = accept, label = function() return ACCEPT end,
		close = function() return not state.auto and DECLINE end },
	QUEST_PROGRESS = { items = progressItems, act = continue, label = function() return CONTINUE end,
		live = function() return get(IsQuestCompletable) and true or false end,
		close = function() return CANCEL end },
	QUEST_COMPLETE = { items = rewardPageItems, act = turnIn, label = function() return COMPLETE_QUEST end,
		close = function() return CANCEL end },
}

-- blizzard: own-dialog
paint = function()
	if not win then return end
	if state.page == "gossip" then
		header:SetText(UnitName("npc") or "")
		paintFriend()
		primary:Hide()
		goodbye:SetText(GOODBYE)
		goodbye:Show()
		layout(gossipItems())
		return
	end
	local p = PAGES[state.quest]
	header:SetText(UnitName("questnpc") or "")
	friend:Hide()
	primary:SetShown(p.act ~= nil)
	if p.act then
		primary:SetText(p.label())
		primary:SetEnabled(not p.live or p.live())
	end
	local close = p.close()
	goodbye:SetShown(close ~= false)
	if close then goodbye:SetText(close) end
	layout(p.items())
end

local function build(w)
	win = w
	header = HB.Style.Text(w, 14, "gold")
	header:SetPoint("TOPLEFT", 14, -34)
	friend = CreateFrame("StatusBar", nil, w)
	friend:SetSize(160, 12)
	friend:SetPoint("TOPRIGHT", -14, -36)
	friend:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
	HB.Style.Border(friend)
	friend.icon = friend:CreateTexture(nil, "OVERLAY")
	friend.icon:SetSize(18, 18)
	friend.icon:SetPoint("RIGHT", friend, "LEFT", -2, 0)
	friend:EnableMouse(true)
	friend:SetScript("OnEnter", function(self) HB.FriendshipTooltip(self, 0, "ANCHOR_BOTTOMRIGHT") end)
	friend:SetScript("OnLeave", function() GameTooltip:Hide() end)
	friend:Hide()
	scroll = HB.UI.ScrollArea(w)
	scroll:SetPoint("TOPLEFT", 14, -58)
	scroll:SetPoint("BOTTOMRIGHT", -14, 44)
	content = CreateFrame("Frame", nil, scroll)
	content:SetSize(W - 40, 1)
	scroll:SetScrollChild(content)
	goodbye = HB.UI.Button(w, GOODBYE, 110, 22)
	goodbye:SetPoint("BOTTOMRIGHT", -14, 12)
	goodbye:SetScript("OnClick", function()
		if state.page == "quest" then PlaySound(SOUNDKIT.IG_QUEST_CANCEL) end
		w:Hide()
	end)
	primary = HB.UI.Button(w, ACCEPT, 120, 22)
	primary:SetPoint("BOTTOMLEFT", 14, 12)
	primary:SetScript("OnClick", function()
		local p = state.page == "quest" and PAGES[state.quest]
		if w:IsShown() and p and p.act then p.act() end
	end)
end

local function shown() return win ~= nil and win:IsShown() end

-- ours answers the game's events only while it owns their route
local function owns() return OW.Owns("dialog") end

-- a new page: questions asked on the one before go unanswered
local function newPage()
	state.serial, state.choice, state.pickID = state.serial + 1, 0, nil
	HB.UI.HideAsk(ASK_PVP)
	HB.UI.HideAsk(ASK_TURNIN)
end

-- an auto-accepted quest's page is left: its tracker popup goes, with the game's sound
-- (QuestFrame_OnHide)
-- blizzard: own-dialog
local function leaveAuto()
	if not state.auto then return end
	QuestObjectiveTracker:RemoveAutoQuestPopUp(state.auto)
	PlayAutoAcceptQuestSound()
	state.auto = nil
end

-- the latest quest event delivery seen: one delivered inside another's handlers (a quest
-- accepted or handed in by another part at once) makes the outer one stale
local latest = 0
local function stale()
	local n = HB.EventNumber()
	if n < latest then return true end
	latest = n
	return false
end

-- blizzard: own-dialog
local function questPage(event)
	return function()
		if stale() or not owns() then return end
		newPage()
		leaveAuto()
		state.page, state.quest = "quest", event
		if event == "QUEST_DETAIL" and get(QuestGetAutoAccept) then state.auto = get(GetQuestID) end
		OW.OpenSession("dialog")
	end
end

local function start(part)
	-- after the automatic choices (Quests.lua 10, Gossip.lua 20): one answer per GOSSIP_SHOW
	part:RegisterClaim("GOSSIP_SHOW", 90, function()
		if not owns() then return false end
		if soleOption() then return true end
		newPage()
		leaveAuto()
		state.page = "gossip"
		OW.OpenSession("dialog")
		return true
	end)
	part:RegisterEvent("GOSSIP_CLOSED", function(continuing)
		-- the gossip page goes either way (as the game's hides); continuing: the talk goes on
		-- (a quest step may follow and opens its own page), so no closing sound
		if not (owns() and state.page == "gossip") then return end
		state.continuing = continuing == true
		OW.EndSession("dialog")
		state.continuing = false
	end)
	for event in pairs(PAGES) do part:RegisterEvent(event, questPage(event)) end
	part:RegisterEvent("QUEST_FINISHED", function()
		if stale() then return end
		if owns() and state.page == "quest" then OW.EndSession("dialog") end
	end)
	for _, e in ipairs({ "QUEST_ITEM_UPDATE", "QUEST_LOG_UPDATE" }) do
		part:RegisterEvent(e, function() if shown() then paint() end end)
	end
end

-- blizzard: own-dialog
OW.Register({
	id = "dialog", kind = "event", settings = { "owDialog" }, title = "NPC", name = "Dialog",
	posKey = "owDialogPos", size = { W, H },
	routes = { GOSSIP_ROUTES, QUEST_ROUTES },
	-- a game dialog open now (its own, or a texture kit's frame such as the guide)
	busy = function()
		local custom = CustomGossipFrameManager.customFrame
		return GossipFrame:IsShown() or QuestFrame:IsShown() or (custom ~= nil and custom:IsShown())
	end,
	ends = { "GOSSIP_CLOSED", "QUEST_FINISHED" },
	finish = function()
		if state.page == "gossip" then C_GossipInfo.CloseGossip() else CloseQuest() end
	end,
	opened = function(w) if not w:IsShown() then PlaySound(SOUNDKIT.IG_QUEST_LIST_OPEN) end end,
	ended = function()
		newPage()
		leaveAuto()
		state.page = nil
		if not state.continuing then PlaySound(SOUNDKIT.IG_QUEST_LIST_CLOSE) end
	end,
	start = start, build = build, refresh = function() paint() end,
})

function HB.Test.Dialog()
	return { header = header, rows = rows, tiles = tiles, friend = friend, goodbye = goodbye, primary = primary,
		state = state }
end
