-- Quest sharing and team abandon.
-- Sharing: quests this toon accepts are shared with the group (setting autoShareQuests),
-- quests a team member shares are accepted, and a failed share plays a sound.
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
	defaults = {
		autoAcceptShared    = true,     -- accept quests that a team member shares
		autoShareQuests     = "leader", -- "leader", "all" or "off"
		askAbandonQuests    = true,     -- leader: abandoning a quest asks whether the followers abandon it too
		followAbandonQuests = true,     -- followers: abandon a quest when the leader asks
		shareErrorAlert     = true,
		reportQuestAccepts  = true,     -- a follower tells the leader which quests it takes
	},
	options = {
		quests = {
			{ "autoAcceptShared", "toggle", "Accept quests shared by a team member" },
			{ "autoShareQuests", "cycle", "Share quests I accept", choices = { "leader", "all", "off" },
				text = { leader = "if I lead", all = "always", off = "never" } },
			{ "askAbandonQuests", "toggle", "When I abandon a quest, ask to abandon it on the followers", who = "leader" },
			{ "followAbandonQuests", "toggle", "Abandon a quest when the leader asks", who = "followers" },
			{ "shareErrorAlert", "toggle", "Sound and message when a quest share fails" },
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
	if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
		local n = C_QuestLog.GetNumQuestLogEntries() or 0
		for i = 1, n do
			local info = C_QuestLog.GetInfo(i)
			if info and not info.isHeader and info.title then
				list[#list + 1] = { index = i, id = info.questID, title = info.title }
			end
		end
	elseif GetNumQuestLogEntries and GetQuestLogTitle then
		local n = GetNumQuestLogEntries() or 0
		for i = 1, n do
			local title, _, _, isHeader, _, _, _, id = GetQuestLogTitle(i)
			if title and not isHeader then list[#list + 1] = { index = i, id = id, title = title } end
		end
	end
	return list
end

-- The quest this toon has that matches. By id when both sides know it; by title
-- only when exactly one quest has that title.
local function find(id, title)
	local list, byTitle = entries(), {}
	for _, q in ipairs(list) do
		if id and q.id and q.id == id then return q end
		if q.title == title then byTitle[#byTitle + 1] = q end
	end
	if not id or not list[1] or not list[1].id then
		if #byTitle == 1 then return byTitle[1] end
	end
end

-- The quest log's selection, by something that survives entries moving (in the
-- classic log indexes shift when one goes): { id = quest ID, title = title }.
local function selection(modern)
	if modern then
		local ok, id = pcall(C_QuestLog.GetSelectedQuest)
		return ok and id and id ~= 0 and { id = id } or nil
	end
	local ok, i = pcall(GetQuestLogSelection)
	if not ok or not i or i == 0 then return nil end
	local ok2, title, _, _, header, _, _, _, id = pcall(GetQuestLogTitle, i)
	if not ok2 or not title or header then return nil end
	return { id = id, title = title }
end
local function reselect(modern, before)
	if not before then return end
	if modern then pcall(C_QuestLog.SetSelectedQuest, before.id) return end
	local ok, n = pcall(GetNumQuestLogEntries)
	local byTitle = {}
	for i = 1, ok and n or 0 do
		local ok2, title, _, _, header, _, _, _, id = pcall(GetQuestLogTitle, i)
		if ok2 and not header then
			if before.id and id == before.id then pcall(SelectQuestLogEntry, i) return end
			if title == before.title then byTitle[#byTitle + 1] = i end
		end
	end
	-- without an ID, only a title that names one quest
	if not before.id and #byTitle == 1 then pcall(SelectQuestLogEntry, byTitle[1]) end
end
local function same(a, q)
	if a.id and q.id then return a.id == q.id end
	return a.title == q.title
end

-- Abandons the quest and puts the quest log's selection back as it was, also when
-- abandoning failed.
local function abandon(q)
	abandoning = true
	local modern = C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.SetAbandonQuest
		and C_QuestLog.AbandonQuest and q.id and true or false
	local before = selection(modern)
	if before and same(before, q) then before = nil end
	local ok = pcall(function()
		if modern then
			C_QuestLog.SetSelectedQuest(q.id)
			C_QuestLog.SetAbandonQuest()
			C_QuestLog.AbandonQuest()
		else
			SelectQuestLogEntry(q.index)
			SetAbandonQuest()
			AbandonQuest()
		end
	end)
	reselect(modern, before)
	abandoning = false
	return ok
end

-- ---------------------------------------------------------------- leader
local function teamInGroup() return #HB.TeamMembersInGroup("any") > 0 end

local function capture()
	if abandoning then return end
	captured = nil
	if C_QuestLog and C_QuestLog.GetAbandonQuest then
		local ok, id = pcall(C_QuestLog.GetAbandonQuest)
		local title = ok and id and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
		if title then captured = { id = id, title = title } return end
	end
	local i = GetQuestLogSelection and GetQuestLogSelection()
	if i and GetQuestLogTitle then
		local title, _, _, isHeader, _, _, _, id = GetQuestLogTitle(i)
		if title and not isHeader then captured = { id = id, title = title } return end
	end
	local name = GetAbandonQuestName and GetAbandonQuestName()
	if type(name) == "string" and name ~= "" then captured = { title = name } end
end

local function sendAbandon(q)
	local title = HB.CleanField(q and q.title)
	if not title or title == "" then return end
	HB.SendGroup("Q|" .. (tonumber(q.id) or "") .. "|" .. title)
	HB.print("asked the team to abandon |cffffff00" .. title .. "|r")
end

local function afterAbandon()
	if abandoning then return end
	local q = captured
	captured = nil
	if not q or not HB.db or not HB.db.askAbandonQuests then return end
	if not (HB.IAmLeader() and IsInGroup() and teamInGroup()) then return end
	offer = q
	HB.UI.Ask({
		id = POPUP,
		text = "Abandon \"" .. q.title .. "\" on all followers too?",
		acceptText = YES or "Yes",
		declineText = NO or "No",
		accept = function()
			local o = offer
			offer = nil
			if o then sendAbandon(o) end
		end,
		decline = function() offer = nil end,
	})
end


-- ---------------------------------------------------------------- follower
local RESULT = { done = "abandoned it", missing = "did not have it", off = "has this turned off", failed = "could not abandon it" }

local function onQuestAbandon(sender, msg)
	local id, title = msg:match("^Q|(%d*)|(.+)$")
	if not title then return end
	id = tonumber(id)
	local result
	if not HB.db.followAbandonQuests then
		result = "off"
	else
		local q = find(id, title)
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
	local result, title = msg:match("^B|(%a+)|(.+)$")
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
local suppressShareQuest, suppressUntil = nil, 0
local shareErrorPatterns = {}

local function questFromPlayer()
	return UnitExists("questnpc") and UnitIsPlayer("questnpc")
end

local function onQuestDetail()
	if not questFromPlayer() then return end
	-- Quests shared by a player are never shared back.
	local id = GetQuestID and GetQuestID()
	if id and id > 0 then suppressShareQuest, suppressUntil = id, GetTime() + 5 end
	-- only quests from the team; a quest from anyone else stays open to decide
	if HB.db.autoAcceptShared and HB.IsTeamName(HB.UnitIdent("questnpc")) then
		AcceptQuest()
		HideUIPanel(QuestFrame)
	end
end

local shareQuest, reportAccepted   -- below
local function onQuestAccepted(a, b)
	-- Classic sends (questLogIndex, questID), newer clients only (questID).
	local questID = b or a
	reportAccepted(b and a or nil, questID)
	local mode = HB.db.autoShareQuests
	if mode == "off" or (mode == "leader" and not HB.IAmLeader()) or not IsInGroup() then return end
	if questID and questID == suppressShareQuest and GetTime() < suppressUntil then return end
	HB.debug("QUEST_ACCEPTED " .. tostring(a) .. " " .. tostring(b) .. ", sharing")
	C_Timer.After(0.5, function() shareQuest(b and a or nil, questID, true) end)
end

local function questTitle(questID, index)
	if questID and C_QuestLog and C_QuestLog.GetTitleForQuestID then
		local ok, t = pcall(C_QuestLog.GetTitleForQuestID, questID)
		if ok and t then return t end
	end
	if index and GetQuestLogTitle then
		local t = GetQuestLogTitle(index)
		if t then return t end
	end
	return "quest " .. tostring(questID or index)
end

-- Share one quest with the party. Tries the modern API, then the log-index API.
-- retry: try once more a second later (the quest log can lag behind QUEST_ACCEPTED).
shareQuest = function(index, questID, retry)
	if not IsInGroup() then return end
	-- with the quest's id, its log index is looked up now: an index from earlier may
	-- point at another quest after the log changed
	local modern = questID and C_QuestLog and C_QuestLog.GetLogIndexForQuestID
	if modern then
		local ok, i = pcall(C_QuestLog.GetLogIndexForQuestID, questID)
		index = (ok and type(i) == "number" and i > 0) and i or nil
	end
	local pushed = false
	if modern and index and C_QuestLog.IsPushableQuest and C_QuestLog.IsPushableQuest(questID) then
		-- as the game's own share button: select the quest, then push it by its index
		if C_QuestLog.SetSelectedQuest then C_QuestLog.SetSelectedQuest(questID) end
		QuestLogPushQuest(index)
		pushed = true
	elseif not modern and questID and C_QuestLog and C_QuestLog.IsPushableQuest and C_QuestLog.IsPushableQuest(questID) then
		if C_QuestLog.SetSelectedQuest then C_QuestLog.SetSelectedQuest(questID) end
		QuestLogPushQuest()
		pushed = true
	elseif index and SelectQuestLogEntry and GetQuestLogPushable then
		SelectQuestLogEntry(index)
		if GetQuestLogPushable() then
			QuestLogPushQuest(index)
			pushed = true
		end
	end
	if pushed then
		HB.print("shared: " .. questTitle(questID, index))
	elseif retry then
		C_Timer.After(1, function() shareQuest(index, questID, false) end)
	else
		HB.print("|cffffaa00not shareable:|r " .. questTitle(questID, index)
			.. " (followers that get it anyway, as with escort quests, say so)")
	end
end

-- ---------------------------------------------------------------- accepted quests
-- A follower tells the leader which quest it took (A|<title>); the leader prints one
-- line per quest once the reports have come in.
-- the leader to report to now, or nil
local function reportTo()
	if not (HB.db.reportQuestAccepts and IsInGroup()) or HB.IAmLeader() then return nil end
	local leader = HB.Leader()
	if leader and HB.TeamMemberHere(leader) then return leader end
end
reportAccepted = function(index, questID)
	if not reportTo() then return end
	C_Timer.After(0.5, function()   -- the quest log can lag behind QUEST_ACCEPTED
		local leader = reportTo()   -- looked at again: the group can change meanwhile
		local title = HB.CleanField(questTitle(questID, index))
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
	local n = C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries()
		or (GetNumQuestLogEntries and GetNumQuestLogEntries()) or 0
	local i = 0
	C_Timer.NewTicker(0.4, function()
		i = i + 1
		if C_QuestLog and C_QuestLog.GetInfo then
			local info = C_QuestLog.GetInfo(i)
			if info and not info.isHeader then shareQuest(i, info.questID) end
		else
			local _, _, _, isHeader = GetQuestLogTitle(i)
			if not isHeader then shareQuest(i) end
		end
	end, n)
	HB.print("sharing " .. n .. " quest log entries")
end

function M:OnEnable()
	self:RegisterComm("Q", onQuestAbandon)
	self:RegisterComm("B", onAbandonResult)
	self:RegisterComm("A", onAccepted)
	self:RegisterSlash("share", shareAll, "- share every quest in your log with the group")
	self:RegisterEvent("QUEST_DETAIL", onQuestDetail)
	self:RegisterEvent("QUEST_ACCEPTED", onQuestAccepted)
	self:RegisterEvent("CHAT_MSG_SYSTEM", onSystem)
		for _, g in ipairs(QUEST_SHARE_ERRORS) do
		local fmt = _G[g]
		if type(fmt) == "string" then
			shareErrorPatterns[#shareErrorPatterns + 1] = { HB.formatToPattern(fmt), QUEST_SHARE_HARMLESS[g] }
		end
	end
	if C_QuestLog and C_QuestLog.SetAbandonQuest and C_QuestLog.AbandonQuest then
		hooksecurefunc(C_QuestLog, "SetAbandonQuest", capture)
		hooksecurefunc(C_QuestLog, "AbandonQuest", afterAbandon)
	elseif SetAbandonQuest and AbandonQuest then
		hooksecurefunc("SetAbandonQuest", capture)
		hooksecurefunc("AbandonQuest", afterAbandon)
	end
end
