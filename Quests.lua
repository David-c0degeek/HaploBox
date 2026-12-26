-- Quest pickup, hand-in, sharing and team abandon.
-- Pickup: a quest an NPC, an object or a bag item offers is accepted when QuestieDB knows it does not start for
-- the whole group, or when its flags are not known but its starter hands an item over
-- (setting pickupQuests; Shift skips).
-- Hand-in: a finished quest is handed in at an NPC, only when it gives one reward or
-- none and asks no money; a choice of rewards is left to the player (setting
-- turnInQuests; Shift skips). An offered delivery whose items the bags hold is opened
-- at the NPC that takes it, under the same setting.
-- Sharing: quests this toon accepts are shared with the group (setting autoShareQuests),
-- quests the leader shares are accepted, and a failed share plays a sound. Both leave out
-- a quest QuestieDB knows starts for the whole group (an escort); a quest it cannot
-- classify is shared and accepted.
-- Escort: the leader accepting a quest that starts for the whole group makes the followers
-- say Yes to the game's prompt to join it (setting escortYes; see "escort: Yes for the team").
--   C|<questID>|<server time>  leader -> group
-- Abandon a quest on the whole team. When the leader abandons a quest, a popup asks
-- whether the followers should abandon it too. Yes sends it to the group; No does
-- nothing on the followers. A follower acts only on its own stored leader's message,
-- only for a quest it has, and only with "Abandon quests when the leader does" on.
--   Q|<questID>|<title>      leader -> group
--   B|<result>|<title>       toon -> leader, addon whisper: done, missing, off, failed
--   A|<title>                follower -> leader, addon whisper: a quest it took
local HB = HaploBox

local M = HB.NewModule("quests", {
	title = "Quests",
	help = "Pick up and hand in quests at NPCs, share quests with the team, accept shared ones, and abandon a quest on every toon.",
	defaults = {
		pickupQuests        = true,     -- accept the quests NPCs, objects and bag items offer
		turnInQuests        = true,     -- hand in finished quests at NPCs
		autoAcceptShared    = true,     -- accept quests that the leader shares
		autoShareQuests     = "leader", -- "leader", "all" or "off"
		askAbandonQuests    = true,     -- leader: abandoning a quest asks whether the followers abandon it too
		followAbandonQuests = true,     -- followers: abandon a quest when the leader asks
		shareErrorAlert     = true,
		reportQuestAccepts  = true,     -- a follower tells the leader which quests it takes
		escortYes           = false,    -- the leader's escort: the followers say Yes to its prompt
	},
	options = {
		quests = {
			{ "pickupQuests", "toggle", "Accept quests from NPCs and objects",
				help = "Also quests an object you click or an item you open offers. Only quests the QuestieDB addon knows do not start for the whole group, such as escorts, and quests QuestieDB has no flags for that hand you an item (not shared: followers accept those from the NPC themselves). Hold Shift to skip. Works with Zygor loaded too." },
			{ "turnInQuests", "toggle", "Hand in finished quests at NPCs",
				help = "Only when the quest gives one reward or none and costs no money: a choice of rewards waits for you to pick. A delivery an NPC offers is opened too when the bags hold all it asks and it is handed in there. Hold Shift to skip. Works with Zygor loaded too." },
			{ "autoAcceptShared", "toggle", "Accept quests the leader shares", who = "followers",
				help = "Every quest the leader shares, except one QuestieDB knows starts for the whole group (an escort): that one waits for you." },
			{ "autoShareQuests", "cycle", "Share quests I accept", choices = { "leader", "all", "off" },
				text = { leader = "if I lead", all = "always", off = "never" } },
			{ "askAbandonQuests", "toggle", "When I abandon a quest, ask to abandon it on the followers", who = "leader" },
			{ "followAbandonQuests", "toggle", "Abandon a quest when the leader asks", who = "followers" },
			{ "shareErrorAlert", "toggle", "Sound and message when a quest share fails" },
			{ "escortYes", "toggle", "Say Yes to the leader's escort for the followers",
				help = "When the leader accepts a quest that starts for the whole group (an escort; QuestieDB must know it), each follower with this on says Yes to the game's prompt to join, only for that quest and only when the leader started it. Off by default." },
			{ "reportQuestAccepts", "toggle", "Tell the leader which quests I take", who = "followers",
				help = "The leader sees one line per quest with every follower that took it, also for escort quests the game offers without a share." },
		},
	},
})

local POPUP = "HAPLOBOX_ABANDON_TEAM"
local abandoning = false   -- true while this toon abandons for its leader
local captured             -- { id, title } of the quest the player is abandoning
local offer                -- what the popup shows: { id, title }

-- ---------------------------------------------------------------- quest log
local function entries()
	local list = {}
	local ok, n = pcall(C_QuestLog.GetNumQuestLogEntries)
	for i = 1, ok and tonumber(n) or 0 do
		local okInfo, info = pcall(C_QuestLog.GetInfo, i)
		if okInfo and info and not info.isHeader and info.title then
			list[#list + 1] = { id = info.questID, title = info.title }
		end
	end
	return list
end

-- The quest with this ID in this toon's log, or nil.
local function find(id)
	for _, q in ipairs(entries()) do
		if q.id == id then return q end
	end
end

-- The quest log's selected quest ID (it survives entries moving), or nil.
local function selection()
	local ok, id = pcall(C_QuestLog.GetSelectedQuest)
	return ok and type(id) == "number" and id ~= 0 and id or nil
end

-- Abandons the quest and puts the quest log's selection back as it was, also when
-- abandoning failed.
local function abandon(q)
	if not q.id then return false end
	abandoning = true
	local before = selection()
	if before == q.id then before = nil end
	local ok = pcall(function()
		C_QuestLog.SetSelectedQuest(q.id)
		C_QuestLog.SetAbandonQuest()
		-- a selection that did not take would abandon another quest
		if C_QuestLog.GetAbandonQuest() ~= q.id then error("not the quest to abandon") end
		C_QuestLog.AbandonQuest()
	end)
	if before then pcall(C_QuestLog.SetSelectedQuest, before) end
	abandoning = false
	return ok
end

-- ---------------------------------------------------------------- leader
local function teamInGroup() return #HB.TeamMembersInGroup("any") > 0 end

local function capture()
	if abandoning then return end
	captured = nil
	local ok, id = pcall(C_QuestLog.GetAbandonQuest)
	if not ok or type(id) ~= "number" or id == 0 then return end
	local okTitle, title = pcall(C_QuestLog.GetTitleForQuestID, id)
	if okTitle and HB.Str(title) then captured = { id = id, title = title } end
end

-- key: the lead (HB.LeadingKey) the message must still go out under, else nothing is sent
local function sendAbandon(q, key)
	local title, id = HB.CleanField(q.title), tonumber(q.id)
	if not (title and title ~= "" and id) then return end
	local msg = "Q|" .. id .. "|" .. title
	HB.SendGroupChecked(msg,
		function() HB.print("asked the team to abandon |cffffff00" .. title .. "|r") end,
		function() return HB.LeadingKey() == key end,
		function() HB.print("|cffffaa00the team was not asked|r to abandon " .. title .. " (the lead or the group changed)") end)
end

local function notAsked(title, why) HB.print("|cffffaa00the team was not asked|r to abandon " .. title .. " (" .. why .. ")") end

local function afterAbandon()
	if abandoning then return end
	local q = captured
	captured = nil
	if not q or not HB.db or not HB.db.askAbandonQuests then return end
	if not (HB.IAmLeader() and IsInGroup() and teamInGroup()) then return end
	local key = HB.LeadingKey()
	if not key then return end
	offer = q
	HB.UI.Ask({
		id = POPUP,
		text = "Abandon \"" .. q.title .. "\" on all followers too?",
		acceptText = YES or "Yes",
		declineText = NO or "No",
		accept = function()
			local o = offer
			offer = nil
			if not o then return end
			if HB.LeadingKey() ~= key then notAsked(o.title, "the lead or the group changed") return end
			sendAbandon(o, key)
		end,
		decline = function() offer = nil end,
	})
end

-- ---------------------------------------------------------------- the quest log's team actions
local TEAM_POPUP = "HAPLOBOX_ABANDON_ON_TEAM"
local Q = {}
HB.Quests = Q

-- The names of the items abandoning the quest takes away, read as the game's own prompt
-- reads them: with the quest set as the one to abandon. nil when that cannot be read. The
-- log's selection is put back as it was, none included.
local function lostItems(id)
	abandoning = true
	local before = HB.Read("number", C_QuestLog.GetSelectedQuest)
	local names
	local read = pcall(function()
		C_QuestLog.SetSelectedQuest(id)
		C_QuestLog.SetAbandonQuest()
		if C_QuestLog.GetAbandonQuest() ~= id then error("not the quest to abandon") end
		local items = C_QuestLog.GetAbandonQuestItems()
		if items ~= nil and type(items) ~= "table" then error("no item list") end
		names = {}
		for _, item in ipairs(items or {}) do
			names[#names + 1] = HB.Str(HB.Call(C_Item.GetItemNameByID, item)) or ("item " .. tostring(item))
		end
	end)
	if before then pcall(C_QuestLog.SetSelectedQuest, before) end
	abandoning = false
	return read and names or nil
end

-- Abandons the quest here; the followers are asked only once the quest is gone from this
-- log, under the lead key the action was offered in.
local function abandonOnTeam(id, title, key)
	if HB.LeadingKey() ~= key then notAsked(title, "the lead or the group changed") return end
	if (HB.QuestTargets.LogIndex(id) or 0) <= 0 then notAsked(title, "it is not in the log") return end
	if not abandon({ id = id, title = title }) then notAsked(title, "it could not be abandoned") return end
	C_Timer.After(1, function()
		if HB.QuestTargets.LogIndex(id) ~= 0 then notAsked(title, "it is still in the log") return end
		if HB.LeadingKey() ~= key then notAsked(title, "the lead or the group changed") return end
		sendAbandon({ id = id, title = title }, key)
	end)
end

-- Asks once, naming the quest, the items it takes away and the team, then abandons it here
-- and on every follower, all under key (HB.LeadingKey when the action was offered).
function Q.AbandonOnTeam(questID, key)
	local title = HB.QuestTargets.Title(questID)
	if not key or HB.LeadingKey() ~= key then notAsked(title, "the lead or the group changed") return end
	local items = lostItems(questID)
	if not items then
		HB.print("|cffffaa00not abandoned:|r " .. title .. " (the items it would take away cannot be read)")
		return
	end
	local text = "Abandon \"" .. title .. "\" here and on every follower?"
	if #items > 0 then text = text .. "\nItems lost: " .. table.concat(items, ", ") end
	HB.UI.Ask({
		id = TEAM_POPUP,
		text = text,
		acceptText = YES or "Yes",
		declineText = NO or "No",
		accept = function() abandonOnTeam(questID, title, key) end,
	})
end

-- ---------------------------------------------------------------- follower
local RESULT = { done = "abandoned it", missing = "did not have it", off = "has this turned off", failed = "could not abandon it" }

local function onQuestAbandon(sender, msg)
	local id, title = msg:match("^Q|(%d+)|([^|]+)$")
	if not title then return end
	id = tonumber(id)
	local result
	if not HB.db.followAbandonQuests then
		result = "off"
	else
		local q = find(id)
		if not q then
			result = "missing"
		elseif abandon(q) then
			result = "done"
			HB.print("abandoned |cffffff00" .. title .. "|r for the leader")
		else
			result = "failed"
		end
	end
	HB.Whisper(sender, "B|" .. result .. "|" .. title)
end

local function onAbandonResult(sender, msg)
	local result, title = msg:match("^B|(%a+)|([^|]+)$")
	if not RESULT[result] then return end
	HB.print("|cffffff00" .. HB.ShortName(sender) .. "|r " .. RESULT[result] .. ": " .. title)
end

-- ---------------------------------------------------------------- sharing
local QUEST_SHARE_ERRORS = {
	"ERR_QUEST_PUSH_INVALID_S", "ERR_QUEST_PUSH_DECLINED_S", "ERR_QUEST_PUSH_DEAD_S",
	"ERR_QUEST_PUSH_LOG_FULL_S", "ERR_QUEST_PUSH_ACCEPTED_S", "ERR_QUEST_PUSH_ONQUEST_S",
	"ERR_QUEST_PUSH_ALREADY_DONE_S", "ERR_QUEST_PUSH_NOT_DAILY_S", "ERR_QUEST_PUSH_TIMER_EXPIRED_S",
	"ERR_QUEST_PUSH_NOT_IN_PARTY_S", "ERR_QUEST_PUSH_DIFFERENT_SERVER_DAILY_S",
	"ERR_QUEST_PUSH_NOT_ALLOWED_S", "ERR_QUEST_PUSH_PREREQUISITE_S", "ERR_QUEST_PUSH_LOW_LEVEL_S",
	"ERR_QUEST_PUSH_HIGH_LEVEL_S", "ERR_QUEST_PUSH_CLASS_S", "ERR_QUEST_PUSH_RACE_S",
	"ERR_QUEST_PUSH_LOW_FACTION_S", "ERR_QUEST_PUSH_WRONG_FACTION_S", "ERR_QUEST_PUSH_BUSY_S",
}
-- Not errors: the quest was accepted or the target already has it.
local QUEST_SHARE_HARMLESS = { ERR_QUEST_PUSH_ACCEPTED_S = true, ERR_QUEST_PUSH_ONQUEST_S = true }
local sharedIn = {}   -- quest ID -> true while a player's share of it waits to be accepted
local shareErrorPatterns = {}

-- ---------------------------------------------------------------- pickup
local opened = {}     -- quest IDs pickup opened in this visit to an NPC: each is tried once
local handed = {}     -- quest IDs hand-in selected, completed ("done:" ID) or rewarded
                      -- ("reward:" ID) in this visit: each step is tried once
local leftSaid = {}   -- quest IDs already reported as left to the player

-- true only when the game's quest predicate answers no; these older calls answer nil
-- or false for no, and a failed or missing call is not known
local function gameSaysNo(fn)
	if type(fn) ~= "function" then return false end
	local ok, yes = pcall(fn)
	return ok and (yes == nil or yes == false)
end

-- true when the switch (pickupQuests or turnInQuests) lets HaploBox act now: no Shift
local function autoOn(setting)
	return HB.db[setting] and not IsShiftKeyDown() or false
end

-- An NPC's quest whose flags QuestieDB does not know but whose starter hands an item
-- over (a note to deliver, say) is taken too, by the owner's choice; a quest known to
-- start for the whole group never is.
local function itemQuest(id)
	return HB.QuestDB.StartsForGroup(id) == nil and HB.QuestDB.ProvidesItem(id) == true
end
-- whether the leader's automatic share leaves a quest out, so each toon takes it at the
-- giver: an item quest as above, or one known to start for the whole group
function Q.NotShared(id) return itemQuest(id) or HB.QuestDB.StartsForGroup(id) == true end
-- Under HaploBox's own quest facts a quest is taken, opened or confirmed for the player only
-- when the facts say this character may take it (race, class and gates) and whether it
-- starts for the whole group. They state class limits and gates for no quest yet, so every
-- quest is left to the player. (An offered delivery is opened under either source: delivery.)
local function judged(id)
	if not HB.QuestDB.Native() then return true end
	return HB.QuestTargets.CannotTake(id) == false and HB.QuestDB.StartsForGroup(id) ~= nil
end
local function npcSafe(id) return judged(id) and (HB.QuestDB.StartsForGroup(id) == false or itemQuest(id)) end

-- Accepts the open quest offer id (a readable quest ID, else nil): from an NPC (npc) when
-- it is known not to start for the whole group, or is an item quest; shared by the leader
-- when it is not known to start for the whole group. An escort waits for the team;
-- anything else stays open for the player. hide: close the quest window after accepting.
local function takeOffer(id, hide, npc)
	local group = id and HB.QuestDB.StartsForGroup(id)
	local take
	if npc then take = group == false or itemQuest(id) else take = id ~= nil and group ~= true end
	take = take and judged(id)
	if take then
		AcceptQuest()
		-- in combat the game refuses an addon's hide of a panel
		-- blizzard: settings-panel
		if hide and not InCombatLockdown() then HideUIPanel(QuestFrame) end
		return
	end
	local key = id or 0
	if leftSaid[key] then return end
	leftSaid[key] = true
	if group then
		HB.print("this quest starts for the whole group (an escort): accept it yourself when the team is ready")
	elseif not judged(id) then
		HB.print("this quest is left to you: HaploBox's quest facts do not say whether this character can take it")
	else
		HB.print("this quest is left to you: without QuestieDB's record for it, HaploBox cannot tell whether it starts for the whole group")
	end
end

-- true when pickup opens this offered quest: not tried yet and known safe to take
local function opens(id)
	if type(id) ~= "number" or opened[id] or not npcSafe(id) then return false end
	opened[id] = true
	return true
end

-- The visit to the NPC ends when the quest window closes or the gossip closes without
-- going on to a quest; the next visit may try its quests again.
local function onQuestFinished() opened, handed = {}, {} end
local function onGossipClosed(continuing)
	if continuing ~= true then opened, handed = {}, {} end
end

-- true when the unit is a player (one sharing a quest); unreadable is no
local function fromPlayer(unit)
	return HB.Read("boolean", UnitExists, unit) == true
		and HB.Read("boolean", UnitIsPlayer, unit) == true
end

-- a quest ID addons may read and a whole number from 1, else nil
local function positiveID(v)
	v = HB.Readable(v, "number")
	return HB.QuestDB.IsID(v) and v or nil
end
local function openQuestID() return positiveID(HB.Call(GetQuestID)) end

-- true when hand-in takes this step for this quest now: marked before the game is asked,
-- so a repeated event never asks twice
local function handStep(key)
	if handed[key] then return false end
	handed[key] = true
	return true
end

-- a finished quest in the greeting panel, picked before any new one
local function greetingHandIn()
	if not (autoOn("turnInQuests") and HB.UnitIsNpc("questnpc")) then return false end
	for i = 1, HB.Read("number", GetNumActiveQuests) or 0 do
		local ok, _, isComplete = pcall(GetActiveTitle, i)
		local id = positiveID(HB.Call(GetActiveQuestID, i))
		if ok and HB.Readable(isComplete, "boolean") == true and id and handStep(id) then
			SelectActiveQuest(i)
			return true
		end
	end
	return false
end

local function gossipHandIn()
	if not (autoOn("turnInQuests") and HB.UnitIsNpc("npc") and C_GossipInfo and C_GossipInfo.GetActiveQuests) then return false end
	for _, q in ipairs(HB.Read("table", C_GossipInfo.GetActiveQuests) or {}) do
		local id = positiveID(HB.ReadField(q, "questID", "number"))
		if HB.ReadField(q, "isComplete", "boolean") == true and id and handStep(id) then
			C_GossipInfo.SelectActiveQuest(id)
			return true
		end
	end
	return false
end

-- True when the offered quest is a delivery that can be handed in here at once: its
-- objectives are stated, each an item in a stated amount the bags hold, and the NPC talked
-- to is one of its turn-ins. Anything not stated or not readable is no. Read from
-- HaploBox's own quest facts whichever source is picked, since only they state amounts;
-- with QuestieDB picked the first call of a session builds those tables. This opens an
-- offer only: taking a quest stays with the picked source's rules.
local NPC_GUIDS = { Creature = true, Vehicle = true }
local function delivery(id)
	local own = HB.QuestDB.Backend("haplobox")
	local objectives, turnIns = own.Objectives(id), own.TurnIns(id)
	if not (objectives and #objectives > 0 and turnIns) then return false end
	local guid = HB.Read("string", UnitGUID, "npc")
	local npc, here = guid and HB.NpcIDFromGUID(guid, NPC_GUIDS), false
	for _, id2 in ipairs(turnIns.npcs or {}) do here = here or id2 == npc end
	if not (npc and here) then return false end
	for _, o in ipairs(objectives) do
		local item = o.kind == "item" and o.ids[1]
		local have = item and o.amount and HB.Read("number", C_Item.GetItemCount, item)
		if not (have and have >= o.amount) then return false end
	end
	return true
end

-- an offered delivery the bags already hold, picked like a finished quest: once a visit
local function gossipDeliver()
	if not (autoOn("turnInQuests") and HB.UnitIsNpc("npc") and C_GossipInfo and C_GossipInfo.GetAvailableQuests) then return false end
	for _, q in ipairs(HB.Read("table", C_GossipInfo.GetAvailableQuests) or {}) do
		local id = positiveID(HB.ReadField(q, "questID", "number"))
		-- marked as opened, so the ordinary pickup does not open it a second time this visit
		if id and not opened[id] and delivery(id) then
			opened[id] = true
			C_GossipInfo.SelectAvailableQuest(id)
			return true
		end
	end
	return false
end

-- the quest's item check: the game's Continue, when it says the quest can be completed
local function onQuestProgress()
	if not (autoOn("turnInQuests") and HB.UnitIsNpc("questnpc")) then return end
	local id = openQuestID()
	if id and HB.Read("boolean", IsQuestCompletable) == true and handStep("done:" .. id) then CompleteQuest() end
end

-- the reward panel: the game's Complete, only with one reward or none and no money to pay
local function onQuestComplete()
	if not (autoOn("turnInQuests") and HB.UnitIsNpc("questnpc")) then return end
	local id = openQuestID()
	local choices = HB.Read("number", GetNumQuestChoices)
	if not id or (choices ~= 0 and choices ~= 1) or HB.Read("number", GetQuestMoneyToGet) ~= 0 then return end
	if handStep("reward:" .. id) then GetQuestReward(choices) end
end

local function onQuestGreeting()
	if greetingHandIn() or not autoOn("pickupQuests") then return end
	for i = 1, HB.Read("number", GetNumAvailableQuests) or 0 do
		local ok, _, _, _, _, id = HB.PCall(GetAvailableQuestInfo, i)
		id = ok and positiveID(id)
		if id and opens(id) then
			SelectAvailableQuest(i)
			return
		end
	end
end

-- true when it picked a quest (a claim on GOSSIP_SHOW: nothing else answers it then)
local function onGossipShow()
	if gossipHandIn() or gossipDeliver() then return true end
	if not (autoOn("pickupQuests") and C_GossipInfo and C_GossipInfo.GetAvailableQuests) then return false end
	for _, q in ipairs(HB.Read("table", C_GossipInfo.GetAvailableQuests) or {}) do
		local id = positiveID(HB.ReadField(q, "questID", "number"))
		if id and opens(id) then
			C_GossipInfo.SelectAvailableQuest(id)
			return true
		end
	end
	return false
end

-- true for an ordinary quest offer from an NPC, or from no unit at all (an object clicked
-- or a bag item opened: the game's quest window then shows no portrait); not the popup
-- an item starts (the game closes that offer itself), not from the adventure map, not an
-- automatic or a PvP quest (those keep the game's own handling)
local function worldOffer(startItemID)
	return (HB.UnitIsNpc("questnpc") or HB.Read("boolean", UnitExists, "questnpc") == false)
		and (startItemID == nil or startItemID == 0)
		and gameSaysNo(QuestIsFromAdventureMap) and gameSaysNo(QuestGetAutoAccept)
		and gameSaysNo(QuestFlagsPVP)
end

local function onQuestDetail(startItemID)
	local id = openQuestID()
	-- Quests shared by a player are never shared back; an offer from anyone else of
	-- the same quest is this toon's own again.
	if id then sharedIn[id] = fromPlayer("questnpc") or nil end
	if fromPlayer("questnpc") then
		-- only quests the leader shares; one from anyone else stays open to decide
		if HB.db.autoAcceptShared and HB.IsLeaderName(HB.UnitIdent("questnpc")) then takeOffer(id, true) end
	elseif worldOffer(startItemID) and autoOn("pickupQuests") then
		takeOffer(id, false, true)
	end
end

local shareQuest, reportAccepted   -- below
-- true while this toon shares the quests it accepts by itself
local function autoShareOn()
	local mode = HB.db.autoShareQuests
	return IsInGroup() and (mode == "all" or (mode == "leader" and HB.IAmLeader()))
end

local askEscort   -- the escort's Yes for the team, below
local function onQuestAccepted(questID)
	questID = positiveID(questID)
	if not questID then return end
	askEscort(questID)
	reportAccepted(questID)
	local shared = sharedIn[questID]
	sharedIn[questID] = nil
	if shared or not autoShareOn() then return end
	if itemQuest(questID) then
		HB.print("|cffffaa00not shared:|r " .. HB.QuestTargets.Title(questID)
			.. ": HaploBox skipped automatic sharing; followers may need to accept it from the NPC.")
		return
	end
	if HB.QuestDB.StartsForGroup(questID) == true then
		HB.print("|cffffaa00not shared:|r " .. HB.QuestTargets.Title(questID)
			.. " (it starts for the whole group: share it when the team is ready)")
		return
	end
	HB.debug("QUEST_ACCEPTED " .. tostring(questID) .. ", sharing")
	-- dropped when the sharing stops or the group changes before the push; a group whose
	-- names cannot all be read yet is not known to be the same
	local group = HB.GroupKey()
	if not group then
		HB.print("|cffffaa00not shared:|r " .. HB.QuestTargets.Title(questID) .. " (the group's names are not known yet; share it yourself)")
		return
	end
	local function still() return autoShareOn() and HB.GroupKey() == group end
	C_Timer.After(0.5, function()
		if still() then shareQuest(questID, still) end
	end)
end

-- Share one quest with the party: push it by its log index, as the game's own share
-- does, looked up now (an older index may point at another quest after the log
-- changed); HaploBox also selects it first. retryIf: try once more a second later, if
-- it still answers true then (the quest log can lag behind QUEST_ACCEPTED).
shareQuest = function(questID, retryIf)
	if not IsInGroup() then return end
	local index = HB.QuestTargets.LogIndex(questID)
	index = index and index > 0 and index or nil
	local okPush, pushable = pcall(C_QuestLog.IsPushableQuest, questID)
	local pushed = false
	if index and okPush and pushable == true then
		pcall(C_QuestLog.SetSelectedQuest, questID)
		pushed = pcall(QuestLogPushQuest, index)
	end
	if pushed then
		HB.print("shared: " .. HB.QuestTargets.Title(questID))
	elseif retryIf then
		C_Timer.After(1, function() if retryIf() then shareQuest(questID) end end)
	else
		HB.print("|cffffaa00not shareable:|r " .. HB.QuestTargets.Title(questID)
			.. " (followers that get it anyway, as with escort quests, say so)")
	end
end
function Q.Share(questID) shareQuest(questID) end

-- ---------------------------------------------------------------- accepted quests
-- A follower tells the leader which quest it took (A|<title>); the leader prints one
-- line per quest once the reports have come in.
-- the leader to report to now, or nil
local function reportTo()
	if not (HB.db.reportQuestAccepts and IsInGroup()) or HB.IAmLeader() then return nil end
	local leader = HB.Leader()
	if leader and HB.TeamMemberHere(leader) then return leader end
end
reportAccepted = function(questID)
	if not reportTo() then return end
	C_Timer.After(0.5, function()   -- the quest log can lag behind QUEST_ACCEPTED
		local leader = reportTo()   -- looked at again: the group can change meanwhile
		local title = HB.CleanField(HB.QuestTargets.Title(questID))
		if not (leader and title and title ~= "") then return end
		HB.Whisper(leader, "A|" .. title, nil, nil, function() return HB.IsLeaderName(leader) and reportTo() ~= nil end)
	end)
end

local taken = {}   -- title -> { names in arrival order } while the line waits
local function onAccepted(sender, msg)
	if not (HB.IAmLeader() and HB.FromTeamHere(sender)) then return end
	local title = msg:match("^A|(.+)$")
	if not title or HB.CleanField(title) ~= title then return end
	local list = taken[title]
	if not list then
		list = {}
		taken[title] = list
		C_Timer.After(2, function()
			taken[title] = nil
			HB.print("|cffffff00" .. title .. "|r: taken by " .. table.concat(list, ", "))
		end)
	end
	local who = HB.ShortName(sender)
	for _, n in ipairs(list) do if n == who then return end end
	list[#list + 1] = who
end

local function onSystem(msg)
	if HB.secret(msg) or type(msg) ~= "string" then return end
	if not HB.db.shareErrorAlert then return end
	for _, p in ipairs(shareErrorPatterns) do
		local who = msg:match(p[1])
		if who then
			if not p[2] then
				HB.PlaySound("shareError")
				HB.print("|cffff4444quest share failed:|r " .. msg)
			end
			return
		end
	end
end

local function shareAll()
	if not IsInGroup() then HB.print("not in a group") return end
	local list = entries()
	local i = 0
	if #list > 0 then
		C_Timer.NewTicker(0.4, function()
			i = i + 1
			if list[i] and list[i].id then shareQuest(list[i].id) end
		end, #list)
	end
	HB.print("sharing " .. #list .. " quests")
end

-- ---------------------------------------------------------------- escort: Yes for the team
-- When the leader accepts a quest that starts for the whole group, the game asks each
-- follower to join it (QUEST_ACCEPT_CONFIRM). The leader then sends its quest ID to the
-- group (C|<questID>|<server time>), and a follower with escortYes on says Yes
-- (ConfirmAcceptQuest) only to a prompt open now, started by its stored leader, for that
-- quest, with the ask and the prompt within ASK_FRESH seconds of each other in either
-- order, once per prompt. Anything else is left to the follower's own click.
local ASK_FRESH = 5
local prompt   -- { from, id, at } of the escort prompt open now
local asked    -- { id, at } of the leader's last ask
local seenAsks = {}   -- "quest ID|send time" -> send time, for each ask taken while it would still count
local saying   -- the quest ID while this toon's Yes is being watched for a refusal

local function promptOpen()
	return StaticPopup_FindVisible and StaticPopup_FindVisible("QUEST_ACCEPT") ~= nil
end

local function sayYes()
	if not (HB.db.escortYes and prompt and asked and prompt.id == asked.id and HB.IsLeaderName(prompt.from)
		and not HB.IAmLeader() and math.abs(prompt.at - asked.at) <= ASK_FRESH
		and HB.ServerTime() - asked.at <= ASK_FRESH and promptOpen() and judged(prompt.id)) then return end
	local id = prompt.id
	prompt, asked = nil, nil
	saying = id
	ConfirmAcceptQuest()
	saying = nil
end

local function onAcceptConfirm(from, _, id)
	prompt = { from = from, id = positiveID(id), at = HB.ServerTime() }
	sayYes()
	-- the game may show the prompt only after this event has run: once more next frame
	if prompt then C_Timer.After(0, sayYes) end
end

-- the game refused the Yes (it may need the player's own click): said once
local function onBlocked(addon, call)
	if saying and addon == "HaploBox" and tostring(call):find("ConfirmAcceptQuest", 1, true) then
		HB.print("|cffffaa00escort:|r the game did not let HaploBox say Yes to " .. HB.QuestTargets.Title(saying) .. "; click Yes yourself")
		saying = nil
	end
end

local function onEscortAsk(sender, msg)
	local id, at = msg:match("^C|(%d+)|(%d+)$")
	id, at = positiveID(HB.WireNumber(id)), HB.WireNumber(at)
	if not (id and at and HB.IsLeaderName(sender) and HB.FromTeamHere(sender)) then return end
	local now = HB.ServerTime()
	if at > now + 1 or now - at > ASK_FRESH then return end
	-- an ask counts once: a copy is neither used again nor keeps an unused one fresh
	for key, sent in pairs(seenAsks) do
		if now - sent > ASK_FRESH then seenAsks[key] = nil end
	end
	local key = id .. "|" .. at
	if seenAsks[key] then return end
	seenAsks[key] = at
	asked = { id = id, at = now }
	sayYes()
end

-- the leader took a quest that starts for the whole group: the followers say Yes to it
function askEscort(questID)
	if HB.db.escortYes and HB.IAmLeader() and IsInGroup() and HB.QuestDB.StartsForGroup(questID) == true and judged(questID) then
		HB.SendGroup("C|" .. questID .. "|" .. HB.ServerTime())
	end
end

function M:OnEnable()
	self:RegisterComm("Q", onQuestAbandon)
	self:RegisterComm("B", onAbandonResult)
	self:RegisterComm("A", onAccepted)
	self:RegisterComm("C", onEscortAsk)
	self:RegisterEvent("QUEST_ACCEPT_CONFIRM", onAcceptConfirm)
	self:RegisterEvent("ADDON_ACTION_BLOCKED", onBlocked)
	self:RegisterEvent("ADDON_ACTION_FORBIDDEN", onBlocked)
	self:RegisterSlash("share", shareAll, "- share every quest in your log with the group")
	self:RegisterEvent("QUEST_DETAIL", onQuestDetail)
	self:RegisterEvent("QUEST_GREETING", onQuestGreeting)
	self:RegisterClaim("GOSSIP_SHOW", 10, onGossipShow)
	self:RegisterEvent("QUEST_PROGRESS", onQuestProgress)
	self:RegisterEvent("QUEST_COMPLETE", onQuestComplete)
	self:RegisterEvent("QUEST_FINISHED", onQuestFinished)
	self:RegisterEvent("GOSSIP_CLOSED", onGossipClosed)
	self:RegisterEvent("QUEST_ACCEPTED", onQuestAccepted)
	self:RegisterEvent("CHAT_MSG_SYSTEM", onSystem)
		-- blizzard: quest-share-errors
		for _, g in ipairs(QUEST_SHARE_ERRORS) do
		local fmt = _G[g]
		if type(fmt) == "string" then
			shareErrorPatterns[#shareErrorPatterns + 1] = { HB.formatToPattern(fmt), QUEST_SHARE_HARMLESS[g] }
		end
	end
	hooksecurefunc(C_QuestLog, "SetAbandonQuest", capture)  -- blizzard: quest-abandon-hooks
	hooksecurefunc(C_QuestLog, "AbandonQuest", afterAbandon)  -- blizzard: quest-abandon-hooks
end
