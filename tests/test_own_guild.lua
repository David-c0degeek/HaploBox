-- Own windows: the guild view, HaploBox's read-only guild window beside the game's.

-- W.guild: the club. members[i] = { id = ..., info = { name, presence, level, classID, zone, guildRank,
-- guildRankOrder, memberNote, race, faction, lastOnline* } }; clubId, inGuild.
local P
local function guildGame(o)
	o = o or {}
	Enum.ClubMemberPresence = { Unknown = 0, Online = 1, OnlineMobile = 2, Offline = 3, Away = 4, Busy = 5 }
	P = Enum.ClubMemberPresence
	W.guild = { inGuild = o.inGuild ~= false, clubId = o.clubId == nil and 77 or o.clubId, members = o.members or {
		{ id = 1, info = { name = "Ann", presence = P.Online, level = 60, classID = 8, zone = "Orgrimmar", guildRank = "Officer",
			guildRankOrder = 2, memberNote = "alt", race = 2, faction = 0 } },
		{ id = 2, info = { name = "Bob", presence = P.Offline, level = 40, classID = 2, guildRank = "Member", guildRankOrder = 4,
			lastOnlineYear = 0, lastOnlineMonth = 1, lastOnlineDay = 2, lastOnlineHour = 3 } },
		{ id = 3, info = { name = "Cid", presence = P.Away, level = 60, classID = 2, zone = "Durotar", guildRank = "Leader",
			guildRankOrder = 1 } },
		{ id = 4, info = { name = "Dee", presence = P.OnlineMobile, level = 20, classID = 8, guildRank = "Member", guildRankOrder = 4 } },
	} }
	W.calls, W.cvars = {}, { communitiesShowOffline = o.offline == true }
	local function call(s) W.calls[#W.calls + 1] = s end
	function IsInGuild() return W.guild.inGuild end
	C_Club = {
		GetGuildClubId = function() return W.guild.clubId end,
		GetClubMembers = function()
			if W.guild.membersOverride then return W.guild.membersOverride end
			local ids = {}
			for _, m in ipairs(W.guild.members) do ids[#ids + 1] = m.id end
			return ids
		end,
		GetMemberInfo = function(_, id)
			for _, m in ipairs(W.guild.members) do if m.id == id then return m.info end end
		end,
	}
	C_GuildInfo = { GuildRoster = function() call("roster") end }
	C_CVar.SetCVar = function(k, v) W.cvars[k] = v == "1" call("cvar " .. k .. " " .. v) end
	C_CreatureInfo = {
		GetClassInfo = function(id) return ({ [2] = { classFile = "PALADIN", className = "Paladin" }, [8] = { classFile = "MAGE", className = "Mage" } })[id] end,
		GetRaceInfo = function(id) return ({ [2] = { raceName = "Orc" } })[id] end,
	}
	function strcmputf8i(a, b)
		a, b = a:lower(), b:lower()
		if a == b then return 0 end
		return a < b and -1 or 1
	end
	function AbbreviateNumbers(n) return tostring(n) end
	TimeUtil = { GetRecentTimeDate = function(y, m, d, h) return y .. "-" .. m .. "-" .. d .. " " .. h end }
	COMMUNITIES_ROSTER_COLUMN_TITLE_LEVEL, COMMUNITIES_ROSTER_COLUMN_TITLE_CLASS = "Level", "Class"
	COMMUNITIES_ROSTER_COLUMN_TITLE_NAME, COMMUNITIES_ROSTER_COLUMN_TITLE_ZONE = "Name", "Zone"
	COMMUNITIES_ROSTER_COLUMN_TITLE_RANK, COMMUNITIES_ROSTER_COLUMN_TITLE_NOTE = "Rank", "Note"
	COMMUNITIES_PRESENCE_MOBILE_CHAT, COMMUNITIES_PRESENCE_OFFLINE = "Mobile", "Offline"
	COMMUNITIES_MEMBER_LIST_MEMBER_COUNT_FORMAT, COMMUNITIES_MEMBER_LIST_SHOW_OFFLINE = "%s / %s online", "Show offline"
	COMMUNITY_MEMBER_CHARACTER_INFO_FORMAT, COMMUNITY_MEMBER_NOTE_FORMAT = "Level %d %s %s", "Note: %s"
	COMMUNITY_MEMBER_LIST_CROSS_FACTION = "Cross faction: %s"
	PLAYER_FACTION_GROUP = { [0] = "Horde", [1] = "Alliance" }
	FACTION_LABELS = { [0] = "Horde", [1] = "Alliance" }
	local hex = { GenerateHexColorMarkup = function() return "|cff" end }
	PLAYER_FACTION_BRIGHT_COLORS = { [0] = hex, [1] = hex }
	W.factionGroup = o.factionGroup or "Horde"
	function UnitFactionGroup() return W.factionGroup end
	function GameTooltip_AddBlankLineToTooltip() W.tipLines[#W.tipLines + 1] = "" end
	local function color(r, g, b) return { r = r, g = g, b = b, GetRGB = function() return r, g, b end } end
	HIGHLIGHT_FONT_COLOR, DISABLED_FONT_COLOR, NORMAL_FONT_COLOR = color(1, 1, 1), color(0.5, 0.5, 0.5), color(1, 0.82, 0)
	W.tipLines = {}
	GameTooltip.AddLine = function(_, text) W.tipLines[#W.tipLines + 1] = text end
	-- the info page: W.guild.motd, info, challenges[i] = { id, current, max }, events[i] (calendar),
	-- news[i] (GuildNewsInfo), filters[id]
	W.guild.motd, W.guild.info = o.motd or "Raid at 8 |cffff0000now|r", o.info or "Be nice."
	W.guild.challenges = o.challenges or {}
	W.guild.events, W.guild.news = o.events or {}, o.news or {}
	W.guild.filters = { true, true, true, false, true, true, nil, nil, true }
	C_GuildInfo.GetMOTD = function() return W.guild.motd end
	C_GuildInfo.GetInfoText = function() return W.guild.info end
	C_GuildInfo.GetGuildNewsInfo = function(i) return W.guild.news[i] end
	C_GuildInfo.IsEncounterGuildNewsEnabled = function() return W.guild.encounters == true end
	function GetNumGuildChallenges() return #W.guild.challenges end
	function GetGuildChallengeInfo(i) local c = W.guild.challenges[i] if c then return c[1], c[2], c[3], "" end end
	GUILD_CHALLENGE_ORDER = nil   -- Blizzard_Communities loads on demand
	function RequestGuildChallengeInfo() call("challenges") end
	C_Calendar = { OpenCalendar = function() call("calendar") end, GetNumGuildEvents = function() return #W.guild.events end,
		GetGuildEventInfo = function(i) return W.guild.events[i] end }
	function QueryGuildNews() call("news") end
	function GuildNewsSort(n) call("sort " .. n) end
	function GetNumGuildNews() return #W.guild.news end
	function GetGuildNewsFilters() return unpack(W.guild.filters, 1, 9) end
	function SetGuildNewsFilter(id, v) call("filter " .. id .. " " .. v) W.guild.filters[id] = v == 1 end
	C_AchievementInfo = { AreGuildAchievementsEnabled = function() return false end }
	function CanShowAchievementUI() return true end
	function GetDifficultyInfo(d) if d == 2 then return nil, nil, nil, nil, true, false end return nil, nil, nil, nil, false, false end
	function GetAchievementInfo(id) return id, "Deadly", nil, nil, nil, nil, nil, "Kill it" end
	function GetAchievementNumCriteria() return 3 end
	function GetAchievementCriteriaInfo(_, i) return "c" .. i, nil, nil, nil, nil, nil, i == 2 and 1 or 0 end
	EVALUATION_TREE_FLAG_PROGRESS_BAR = 1
	function GetRealZoneText(id) return "Zone" .. id end
	function GameTime_GetFormattedTime(h, m) return h .. ":" .. m end
	GameTooltip.SetHyperlink = function(_, link) W.tipLines[#W.tipLines + 1] = "link " .. link end
	GameTooltip.SetText = function(_, text) W.tipLines[#W.tipLines + 1] = text end
	GameTooltip.AddDoubleLine = function(_, l, r) W.tipLines[#W.tipLines + 1] = l .. "+" .. r end
	NEWS_MOTD, NEWS_GUILD_ACHIEVEMENT, NEWS_PLAYER_ACHIEVEMENT, NEWS_DUNGEON_ENCOUNTER = -1, 0, 1, 2
	NEWS_ITEM_LOOTED, NEWS_ITEM_CRAFTED, NEWS_ITEM_PURCHASED, NEWS_GUILD_LEVEL, NEWS_GUILD_CREATE = 3, 4, 5, 6, 7
	NEWS_LEGENDARY_LOOTED = 8
	for t = 0, 8 do _G["GUILD_NEWS_FORMAT" .. t] = "F" .. t .. " %s %s" end
	GUILD_NEWS_FORMAT0, GUILD_NEWS_FORMAT7 = "F0 %s", "F7 %s"
	GUILD_NEWS_MOTD, GUILD_NEWS_DATE, GUILD_EVENT_FORMAT = "MOTD: %s", "%s %d/%d", "%s %s %s"
	GUILD_EVENT_TODAY, NORMAL_FONT_COLOR_CODE, FONT_COLOR_CODE_CLOSE = "Today", "<", ">"
	CALENDAR_WEEKDAY_NAMES = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
	ACHIEVEMENT_COLOR_CODE, UNKNOWN, QUEST_DASH = "{a}", "Unknown", "-"
	GUILD_NEWS_DUNGEON_ENCOUNTER_HEROIC, GUILD_NEWS_DUNGEON_ENCOUNTER_MYTHIC = "%s (H)", "%s (M)"
	GUILD_NEWS_DUNGEON_ENCOUNTER_NORMAL = "%s"
	GUILD_MOTD_LABEL, GUILD_FRAME_CHALLENGES, GUILD_INFORMATION, GUILD_NEWS = "MOTD", "Challenges", "Information", "News"
	GUILD_SET_FILTERS_LINK, GUILD_NEWS_FILTERS, GUILD_NO_GUILD_NEWS = "Filters", "News filters", "No news"
	GUILD_CHALLENGE_PROGRESS_FORMAT = "%d/%d"
	for id = 1, 4 do _G["GUILD_CHALLENGE_TYPE" .. id] = "Type" .. id end
	for id = 1, 9 do _G["GUILD_NEWS_FILTER" .. id] = "Filter" .. id end
	SOUNDKIT.IG_CHARACTER_INFO_TAB = SOUNDKIT.IG_CHARACTER_INFO_TAB or 841
	SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON = SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856
	SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF = SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or 857
	PlaySound = function(s) W.sound = s end
	date, time = os.date, os.time
	-- the log and benefits: W.guild.events log entries { type, p1, p2, rank, y, m, d, h }, perks
	-- { name, spellID, icon }, rewards { achievementID, itemID, name, icon, repLevel, cost }, faction
	W.guild.log, W.guild.perks, W.guild.rewards = o.log or {}, o.perks or {}, o.rewards or {}
	W.guild.rep, W.guild.faction = o.rep or false, o.faction
	function QueryGuildEventLog() call("eventlog") end
	function GetNumGuildEvents() return #W.guild.log end
	function GetGuildEventInfo(i) local e = W.guild.log[i] return e[1], e[2], e[3], e[4], e[5], e[6], e[7], e[8] end
	function GetNumGuildPerks() return #W.guild.perks end
	function GetGuildPerkInfo(i) local p = W.guild.perks[i] return p[1], p[2], p[3] end
	function GetNumGuildRewards() return #W.guild.rewards end
	function GetGuildRewardInfo(i) local r = W.guild.rewards[i] return r[1], r[2], r[3], r[4], r[5], r[6] end
	function RequestGuildRewards() call("rewards") end
	C_GuildInfo.IsGuildReputationEnabled = function() return W.guild.rep end
	C_Reputation = { GetGuildFactionData = function() return W.guild.faction end }
	C_Spell = C_Spell or {}
	C_Spell.GetSpellLink = function(id) return "spell:" .. id end
	ChatFrameUtil = { LinkItem = function(id, link) call("link " .. tostring(id) .. " " .. tostring(link)) end }
	IsModifiedClick = function() return W.modified == true end
	function GetText(name) return name end
	function UnitSex() return 2 end
	function GetMoney() return W.money or 0 end
	function GetTotalAchievementPoints() return 1234 end
	function BreakUpLargeNumbers(n) return tostring(n) end
	function GameTooltip_SetTitle(tip, text) tip:SetText(text) end
	for _, k in ipairs({ "INVITE", "JOIN", "PROMOTE", "DEMOTE", "REMOVE", "QUIT" }) do
		_G["GUILDEVENT_TYPE_" .. k] = k .. " %s %s %s"
	end
	GUILDEVENT_TYPE_JOIN = "JOIN %s"
	GUILD_BANK_LOG_TIME, GUILD_EVENT_LOG = " (%s)", "Guild log"
	GUILD_PERKS_TITLE, GUILD_REWARDS_TITLE, GUILD_POINTS_TT = "Perks", "Rewards", "Points"
	REQUIRES_LABEL, YELLOW_FONT_COLOR_CODE = "Requires:", "{y}"
	REQUIRES_GUILD_FACTION, REQUIRES_GUILD_FACTION_TOOLTIP = "Needs %s", "Requires %s"
	REQUIRES_GUILD_ACHIEVEMENT, INSPECT_REQUIREMENTS = "Requires achievement", "Requirements"
	GUILD_REPUTATION, GUILD_EXPERIENCE_LABEL, GUILD_EXPERIENCE_CURRENT = "Guild Reputation", "%s / %s", "%s / %s (%d%%)"
end

local function start(o, db)
	guildGame(o)
	liveShowHide()
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owGuild == nil then db.owGuild = true end
	login(db)
end

local function ours() return HB.Test.OwnWindow("guild") end
local function ui() return HB.Test.GuildView() end
local function calls() return table.concat(W.calls, "|") end
local function open()
	HB.OwnWindows.Toggle("guild")
	W.calls = {}
end
-- the names in the rows shown, top to bottom
local function names()
	local out = {}
	for _, item in ipairs(ui().list.flat) do out[#out + 1] = item.node.member.name end
	return table.concat(out, " ")
end
local function sortBy(k) ui().headers[k].scripts.OnClick(ui().headers[k]) end
local function rowOf(name)
	for _, row in ipairs(ui().list.rows) do if row:IsShown() and row.member and row.member.name == name then return row end end
end

test("guild view: off (the default): its key and command do nothing", function()
	guildGame()
	login({ modules = { ownwindows = true } })
	HB.OwnWindows.Toggle("guild")
	eq(ours(), nil, "never built")
end)

test("guild view: its key, /hb guild and a second press; the game's windows are not touched", function()
	start()
	HB.OwnWindows.Toggle("guild")
	eq(ours():IsShown(), true, "the key opens ours")
	eq(calls(), "roster", "and asks the game for the roster, as its roster page does")
	HB.OwnWindows.Toggle("guild")
	eq(ours():IsShown(), false, "a second press closes it")
	SlashCmdList.HAPLOBOX("guild")
	eq(ours():IsShown(), true, "/hb guild opens it")
end)

test("guild view: the roster in the game's order, offline members only with Show offline", function()
	start()
	open()
	eq(names(), "Ann Dee Cid", "online, mobile, away; the offline member hidden")
	eq(ui().count:GetText(), "2 / 4 online", "online counts Online, Away and Busy, of all members")
	ui().offline:SetChecked(true)
	ui().offline.scripts.OnClick(ui().offline)
	eq(calls(), "cvar communitiesShowOffline 1", "the game's own setting")
	eq(names(), "Ann Dee Cid Bob", "the offline member last")
	local bob, dee, ann = rowOf("Bob"), rowOf("Dee"), rowOf("Ann")
	eq(bob.zone:GetText(), "0-1-2 3", "offline: the last time online")
	eq(dee.zone:GetText(), "Mobile", "mobile")
	eq(ann.zone:GetText(), "Orgrimmar", "the zone")
	eq(ann.level:GetText(), 60, "the level")
	eq(ann.rank:GetText(), "Officer", "the rank")
	eq(ann.note:GetText(), "alt", "the note")
	eq(ann.class:IsShown(), true, "the class icon")
	eq(bob.name.textColor[1], DISABLED_FONT_COLOR.r, "offline greyed")
end)

test("guild view: a column's title sorts by it as the game's, a second click reverses", function()
	start({ offline = true })
	open()
	sortBy(1)
	eq(names(), "Dee Bob Ann Cid", "level: the game's first click puts low first, ties in the member order")
	sortBy(1)
	eq(names(), "Ann Cid Bob Dee", "reversed")
	sortBy(3)
	eq(names(), "Ann Bob Cid Dee", "name: the server's order")
	sortBy(3)
	eq(names(), "Dee Cid Bob Ann", "reversed")
	sortBy(4)
	eq(names(), "Bob Cid Ann Dee", "zone: a last time online first, then the zone from A; none last")
	sortBy(5)
	eq(names(), "Cid Ann Dee Bob", "rank")
	sortBy(6)
	eq(names(), "Ann Dee Cid Bob", "note: the game's first click puts text from Z down; no note last")
	sortBy(6)
	eq(names(), "Ann Dee Cid Bob", "reversed, a missing note still last")
	eq(ui().headers[6].highlight, true, "the sorted column marked")
end)

test("guild view: the tooltip as the game's", function()
	start({ factionGroup = "Alliance" })
	open()
	W.tipLines = {}
	local row = rowOf("Ann")
	row.scripts.OnEnter(row)
	local text = table.concat(W.tipLines, "|")
	eq(text:find("Ann", 1, true) ~= nil, true, "the name")
	eq(text:find("Officer", 1, true) ~= nil, true, "the rank")
	eq(text:find("Level 60 Orc Mage", 1, true) ~= nil, true, "level, race and class")
	eq(text:find("Orgrimmar", 1, true) ~= nil, true, "the zone")
	eq(text:find("Note: alt", 1, true) ~= nil, true, "the note")
	eq(text:find("Cross faction", 1, true) ~= nil, true, "the other faction")
end)

test("guild view: not in a guild, and a roster that cannot be read, say so differently", function()
	start({ inGuild = false })
	open()
	eq(ui().message:GetText(), "You are not in a guild.", "not in a guild")
	eq(ui().message:IsShown(), true, "shown")
	eq(names(), "", "no rows")
	eq(calls(), "", "no roster asked for")
	W.guild.inGuild, W.guild.clubId = true, false
	fire("PLAYER_GUILD_UPDATE")
	eq(ui().message:GetText(), "The guild roster cannot be read right now.", "in a guild, no club ID")
	W.guild.clubId = 77
	fire("GUILD_ROSTER_UPDATE", false)
	eq(ui().message:IsShown(), false, "a readable roster later clears it")
	eq(names(), "Ann Dee Cid", "and the list is built")
end)

test("guild view: secret data is never compared or shown", function()
	start({ offline = true })
	W.secrets = {}
	W.guild.membersOverride = {}
	W.secrets[W.guild.membersOverride] = true
	open()
	eq(ui().message:GetText(), "The guild roster cannot be read right now.", "a secret member list")
	W.secrets = {}
	local secretTables = { [W.guild.membersOverride] = true }
	issecrettable = function(t) return secretTables[t] == true end
	fire("CLUB_MEMBERS_UPDATED")
	eq(ui().message:GetText(), "The guild roster cannot be read right now.", "a secret table of members")
	eq(ui().message:IsShown(), true, "shown")
	issecrettable = nil
	W.guild.members[5] = { id = "x", info = { name = "Xan", presence = P.Online, level = 10 } }
	W.guild.membersOverride = { 1, "x", 3, 4, 2 }
	W.secrets.x = true
	W.secrets[W.guild.members[3].info] = true
	W.secrets[W.guild.members[4].info.name] = true
	fire("CLUB_MEMBERS_UPDATED")
	eq(names(), "Ann Bob", "a secret ID, record or name: left out")
	eq(ui().unread:GetText(), "3 members could not be read.", "and counted")
	W.guild.members[5] = nil
	W.secrets = {}
	W.guild.membersOverride = nil
	W.guild.members[1].info.level = 61
	W.secrets[61] = true
	fire("CLUB_MEMBERS_UPDATED")
	sortBy(1)
	eq(names():sub(-3), "Ann", "a secret level sorts last")
	sortBy(1)
	eq(names():sub(-3), "Ann", "in both directions")
	eq(rowOf("Ann").level:GetText(), "", "and is not shown")
	eq(ui().unread:GetText(), "", "nothing left out now")
end)

test("guild view: the game's roster updates repaint only while it shows; asks again when the game allows", function()
	start()
	open()
	ours():Hide()
	W.guild.members[2].info.presence = P.Online
	fire("GUILD_ROSTER_UPDATE", true)
	eq(calls(), "", "closed: nothing asked")
	HB.OwnWindows.Toggle("guild")
	W.calls = {}
	fire("GUILD_ROSTER_UPDATE", true)
	eq(calls(), "roster", "shown: asked again, as the game's")
	eq(names(), "Ann Bob Dee Cid", "and repainted")
	fire("CLUB_MEMBER_PRESENCE_UPDATED")
	eq(ui().count:GetText(), "3 / 4 online", "a presence change repaints")
end)

test("guild view: one member's unreadable level never makes the order depend on the server's", function()
	local members = function(order)
		local all = {
			{ id = 1, info = { name = "Zed", presence = 1, level = 70 } },
			{ id = 2, info = { name = "Mia", presence = 1, level = 65 } },
			{ id = 3, info = { name = "Amy", presence = 1, level = 60 } },
		}
		local out = {}
		for _, i in ipairs(order) do out[#out + 1] = all[i] end
		return out
	end
	start({ members = members({ 1, 2, 3 }) })
	W.secrets = { [65] = true }
	open()
	eq(names(), "Zed Amy Mia", "the unreadable level after both readable ones")
	for _, order in ipairs({ { 2, 1, 3 }, { 3, 2, 1 }, { 2, 3, 1 }, { 1, 3, 2 }, { 3, 1, 2 } }) do
		W.guild.members = members(order)
		fire("GUILD_ROSTER_UPDATE", false)
		eq(names(), "Zed Amy Mia", "the same whatever order the server sends")
	end
	W.secrets = {}
end)

local function infoPage()
	ui().pages.info.scripts.OnClick(ui().pages.info)
end
-- the news rows' texts, top to bottom
local function newsTexts()
	local out = {}
	for _, item in ipairs(ui().news.flat) do out[#out + 1] = item.node.text end
	return table.concat(out, " | ")
end
local function newsRow(k)
	for _, row in ipairs(ui().news.rows) do if row:IsShown() and row.node == ui().news.flat[k].node then return row end end
end

test("guild view: the info page asks the game for its texts and news, and is offered only in a guild", function()
	start()
	open()
	infoPage()
	eq(calls(), "roster|challenges|calendar|news|sort 0", "as the game's info and news frames on show")
	eq(ui().infoPage:IsShown(), true, "the info page")
	eq(ui().rosterPage:IsShown(), false, "the roster hidden")
	eq(ui().pages.info.highlight, true, "its button marked")
	ours():Hide()
	W.calls = {}
	HB.OwnWindows.Toggle("guild")
	eq(ui().infoPage:IsShown(), true, "opened again on the same page")
	W.guild.inGuild = false
	fire("PLAYER_GUILD_UPDATE")
	eq(ui().rosterPage:IsShown(), true, "out of a guild: back to the roster")
	eq(ui().pages.info:IsEnabled(), false, "info not offered")
	eq(ui().message:GetText(), "You are not in a guild.", "with the roster's message")
end)

test("guild view: the message shown as text, the information, the challenges", function()
	start({ challenges = { { 1, 3, 3 }, { 2, 1, 5 }, { 3, 0, 2 }, { 4, 7, 10 } } })
	open()
	infoPage()
	eq(ui().motd:GetText(), "Raid at 8 ||cffff0000now||r", "the message's markup as text")
	eq(ui().info:GetText(), "Be nice.", "the information")
	eq(ui().challengeHeader:IsShown(), true, "challenges with some")
	local c = ui().challenges
	eq(c[1].label:GetText(), "Type1", "first in the game's order: 1")
	eq(c[2].label:GetText(), "Type4", "then 4")
	eq(c[1].label.textColor[2], 1, "a done challenge green")
	eq(c[2].count:GetText(), "7/10", "progress")
	W.guild.challenges = {}
	fire("GUILD_CHALLENGE_UPDATED")
	eq(ui().challengeHeader:IsShown(), false, "none: hidden")
	eq(c[1]:IsShown(), false, "with its lines")
	W.secrets = { ["Be nice."] = true }
	fire("GUILD_ROSTER_UPDATE", false)
	eq(ui().info:GetText(), "", "an unreadable text shows blank")
	W.secrets = {}
end)

test("guild view: the news rows in the game's order and words", function()
	local now = os.date("*t")
	start({ motd = "Hi", events = {
		{ monthDay = now.day, month = now.month, weekday = 1, hour = 20, minute = 0, title = "Raid", texture = 99 },
		{ monthDay = 1, weekday = 2, hour = 1, minute = 2, title = "Broken" },
	}, news = {
		{ isHeader = true, weekday = 1, day = 4, month = 0, newsType = 0, data = {} },
		{ newsType = 3, whoText = "Ann", whatText = "[Sword]", isSticky = true, data = {} },
		{ newsType = 1, whoText = "Bob", whatText = "Deadly", newsDataID = 7, data = {} },
		{ newsType = 0, whatText = "Guildly", newsDataID = 8, data = {} },
		{ newsType = 2, whoText = "Cid", whatText = "Boss", data = { 5, 0, 2 } },
		{ newsType = 3, whoText = "Dee", data = {} },
		{ newsType = 7, whoText = "Eve", data = {} },
	} })
	open()
	infoPage()
	eq(newsTexts(), "MOTD: Hi | <Today> 20:0 Raid | Mon 5/1 | F3 Ann [Sword] | F1 Bob {a}[Deadly]|r"
		.. " | F0 {a}[Guildly]|r | F2 Cid Boss (H) | F3 Dee Unknown | F7 Eve", "message, events, then news, as the game words them")
	eq(newsRow(4).icon:IsShown(), true, "a sticky item's icon")
	eq(newsRow(5).dash:IsShown(), true, "the others' dash")
	eq(newsRow(3).dash:IsShown(), false, "no dash on a date")
	eq(newsRow(2).icon:IsShown(), true, "an event's icon")
	eq(ui().noNews:IsShown(), false, "news shown")
	W.guild.motd, W.guild.events, W.guild.news = "", {}, {}
	fire("GUILD_NEWS_UPDATE")
	eq(ui().noNews:IsShown(), true, "none: the game's no-news text")
end)

test("guild view: news tooltips as the game's, refreshed when a row takes another entry", function()
	start({ motd = "Hi", news = {
		{ newsType = 3, whoText = "Ann", whatText = "[Sword]", data = {} },
		{ newsType = 1, whoText = "Bob", whatText = "Deadly", newsDataID = 7, data = {} },
		{ newsType = 2, whoText = "Cid", whatText = "Boss", data = { 5, 0, 2 } },
		{ newsType = 3, whoText = "Dee", data = {} },
	} })
	open()
	infoPage()
	local function tip(k)
		W.tipLines = {}
		local row = newsRow(k)
		row.scripts.OnEnter(row)
		local text = table.concat(W.tipLines, "|")
		row.scripts.OnLeave(row)
		return text
	end
	eq(tip(1), "MOTD|Hi", "the whole message")
	eq(tip(2), "link [Sword]", "the item")
	eq(tip(3), "{a}Deadly>|Kill it| |c1+c3", "the achievement, its criteria in pairs, no progress bar")
	eq(tip(4), "Boss|Zone5", "the boss and its zone")
	eq(tip(5), "", "an unresolved item: none")
	W.tipLines = {}
	local row = newsRow(2)
	row.scripts.OnEnter(row)
	table.remove(W.guild.news, 1)
	W.tipLines = {}
	fire("GUILD_NEWS_UPDATE")
	eq(table.concat(W.tipLines, "|"), "{a}Deadly>|Kill it| |c1+c3", "the row under the mouse now shows the next entry's")
	row.scripts.OnLeave(row)
end)

test("guild view: the news filters, as the game offers them here", function()
	start()
	open()
	infoPage()
	ui().filters.scripts.OnClick(ui().filters)
	local m = HaploBoxMenu
	local labels = {}
	for _, it in ipairs(m.items) do labels[#labels + 1] = it.title or it.text end
	eq(table.concat(labels, ","), "News filters,Filter2,Filter4,Filter5,Filter6,Filter9",
		"guild achievements and encounters off here, as the game hides them")
	eq(m.items[2].checked(), true, "ticked as the game's filters")
	eq(m.items[3].checked(), false, "unticked")
	W.calls = {}
	m.items[3].toggle()
	eq(calls(), "filter 4 1", "the game's own filter")
	eq(m.items[3].checked(), true, "now ticked")
	m.items[2].toggle()
	eq(calls(), "filter 4 1|filter 2 0", "and off")
	HB.UI.CloseMenus()
end)

test("guild view: the info page repaints only while it shows", function()
	start({ motd = "Old" })
	open()
	infoPage()
	ui().pages.roster.scripts.OnClick(ui().pages.roster)
	W.guild.motd = "New"
	fire("GUILD_MOTD")
	eq(ui().motd:GetText(), "Old", "the roster page shows: no repaint")
	infoPage()
	eq(ui().motd:GetText(), "New", "painted when shown")
end)

test("guild view: at most seven guild events, as the game's", function()
	local events = {}
	for i = 1, 9 do events[i] = { monthDay = 1, month = 1, weekday = 1, hour = i, minute = 0, title = "E" .. i } end
	start({ motd = "", events = events })
	open()
	infoPage()
	eq(#ui().news.flat, 7, "seven rows")
end)

test("guild view: a tooltip goes with its row when the list shrinks or the page changes", function()
	start({ motd = "Hi" })
	open()
	infoPage()
	local row = newsRow(1)
	row.scripts.OnEnter(row)
	eq(GameTooltip:IsOwned(row), true, "the message's tooltip")
	W.guild.motd = ""
	fire("GUILD_MOTD")
	eq(GameTooltip:IsShown(), false, "the row went: its tooltip too")
	eq(row.hover, false, "no longer hovered")
	W.guild.motd = "Hi"
	fire("GUILD_MOTD")
	row = newsRow(1)
	row.scripts.OnEnter(row)
	ui().pages.roster.scripts.OnClick(ui().pages.roster)
	eq(GameTooltip:IsShown(), false, "another page: gone")
	local member = ui().list.rows[1]
	member.scripts.OnEnter(member)
	eq(GameTooltip:IsOwned(member), true, "a member's tooltip")
	W.guild.members = {}
	fire("CLUB_MEMBERS_UPDATED")
	eq(GameTooltip:IsShown(), false, "the roster shrank: gone")
end)

local function page(key) ui().pages[key].scripts.OnClick(ui().pages[key]) end

test("guild view: the log and benefits pages, offered as the game's", function()
	start()
	open()
	eq(ui().pages.log:IsEnabled(), true, "the log in a guild")
	eq(ui().pages.benefits:IsEnabled(), false, "no perks, no reputation: no benefits, as the game hides its tab")
	page("benefits")
	eq(ui().rosterPage:IsShown(), true, "not offered: the roster")
	W.guild.perks = { { "Fast Track", 78631, 100 } }
	fire("PLAYER_GUILD_UPDATE")
	eq(ui().pages.benefits:IsEnabled(), true, "perks: offered")
	W.calls = {}
	page("benefits")
	eq(ui().benefitsPage:IsShown(), true, "the benefits page")
	eq(calls(), "", "no reputation: no rewards asked for")
	W.guild.perks, W.guild.rep = {}, true
	W.calls = {}
	page("log")
	eq(calls(), "eventlog", "the log asked for, as its OnShow")
	page("benefits")
	eq(calls(), "eventlog|rewards", "reputation: the rewards asked for")
	W.guild.inGuild = false
	fire("PLAYER_GUILD_UPDATE")
	eq(ui().rosterPage:IsShown(), true, "out of a guild: back to the roster")
end)

test("guild view: the event log, newest first, as the game words it", function()
	start({ log = {
		{ "invite", "Ann", "Bob", nil, 1, 2, 3, 4 },
		{ "join", "Bob", nil, nil, 0, 0, 1, 2 },
		{ "promote", "Ann", nil, "Officer", 0, 0, 0, 5 },
		{ "party", "Cid", "Dee", nil, 0, 0, 0, 1 },
		{ "quit", "Secret", nil, nil, 0, 0, 0, 1 },
	} })
	W.secrets = { Secret = true }
	open()
	page("log")
	eq(ui().log:GetText(), "PROMOTE Ann Unknown Officer (0-0-0 5)\nJOIN Bob (0-0-1 2)\nINVITE Ann Bob Unknown (1-2-3 4)",
		"newest first; a missing name Unknown; an unknown kind and an unreadable entry add nothing")
	W.secrets = {}
	W.guild.log = { { "remove", "Ann", "Eve", nil, 0, 0, 0, 0 } }
	fire("GUILD_EVENT_LOG_UPDATE")
	eq(ui().log:GetText(), "REMOVE Ann Eve Unknown (0-0-0 0)", "repainted on the game's update")
	page("roster")
	W.guild.log = {}
	fire("GUILD_EVENT_LOG_UPDATE")
	eq(ui().log:GetText(), "REMOVE Ann Eve Unknown (0-0-0 0)", "another page: no repaint")
end)

test("guild view: perks with their spell tooltip and link", function()
	start({ perks = { { "Fast Track", 78631, 100 }, { "Mount Up", 78633, 101 } }, rewards = { { 0, 11, "Cloak", 1, 4, 100 } } })
	open()
	page("benefits")
	eq(ui().perks:IsShown(), true, "perks shown")
	eq(#ui().perks.flat, 2, "each perk")
	local row = ui().perks.rows[1]
	eq(row.name:GetText(), "Fast Track", "its name")
	W.tipLines = {}
	row.scripts.OnEnter(row)
	eq(W.tipLines[1], "link spell:78631", "the spell's tooltip")
	row.scripts.OnLeave(row)
	W.calls = {}
	row.scripts.OnClick(row)
	eq(calls(), "", "a plain click: nothing")
	W.modified = true
	row.scripts.OnClick(row)
	W.modified = false
	eq(calls(), "link nil spell:78631", "a modified click links it, as the game's")
	eq(ui().rewards:IsShown(), false, "no reputation: no rewards")
	eq(#ui().rewards.flat, 0, "none listed")
	eq(ui().faction:IsShown(), false, "nor the bar")
end)

local FACTION = { reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = 4500,
	description = "Your guild" }

test("guild view: rewards with their cost and what they still need", function()
	W.money = 500
	start({ rep = true, faction = FACTION, rewards = {
		{ 0, 11, "Cloak", 1, 4, 100 },
		{ 0, 12, "Banner", 2, 7, 1000 },
		{ 55, 13, "Mount", 3, 4, 0 },
		{ nil, 14, "Gone", 4, 4, 0 },
	} })
	open()
	page("benefits")
	local rows = ui().rewards.rows
	eq(#ui().rewards.flat, 3, "a reward the game does not hand out is left out")
	eq(rows[1].name:GetText(), "Cloak", "its name")
	eq(rows[1].money.textColor[1], 1, "affordable: white")
	eq(rows[1].money.textColor[2], 1, "affordable: white")
	eq(rows[2].money.textColor[2], 0.1, "too dear: red")
	eq(rows[1].sub:GetText(), "", "nothing more needed")
	eq(rows[2].sub:GetText(), "Needs FACTION_STANDING_LABEL7", "a standing above the guild's")
	eq(rows[3].sub:GetText(), "Requires: |TInterface\\AchievementFrame\\UI-Achievement-Guild:18:16:0:1:512:512:324:344:67:85|t {y}Deadly>",
		"a guild achievement")
	eq(rows[3].money:IsShown(), false, "free: no cost")
	W.tipLines = {}
	rows[3].scripts.OnEnter(rows[3])
	eq(table.concat(W.tipLines, "|"), "link item:13| |Requires achievement|{a}Deadly>| |Requirements", "the achievement's tooltip")
	rows[3].scripts.OnLeave(rows[3])
	W.tipLines = {}
	rows[2].scripts.OnEnter(rows[2])
	eq(table.concat(W.tipLines, "|"), "link item:12| |Requires FACTION_STANDING_LABEL7", "the standing's tooltip")
	rows[2].scripts.OnLeave(rows[2])
	W.modified, W.calls = true, {}
	rows[1].scripts.OnClick(rows[1])
	W.modified = false
	eq(calls(), "link 11 nil", "a modified click links the item, as the game's")
	W.guild.rewards = { { 0, 12, "Banner", 2, 7, 1000 } }
	fire("GUILD_REWARDS_LIST")
	eq(#ui().rewards.flat, 1, "repainted on the game's list")
	W.money = nil
end)

test("guild view: rewards and their tooltip without the guild's reputation record", function()
	start({ rep = true, faction = nil, rewards = { { 0, 12, "Banner", 2, 7, 1000 } } })
	open()
	page("benefits")
	local row = ui().rewards.rows[1]
	eq(row.sub:GetText(), "", "no standing known: nothing claimed")
	W.tipLines = {}
	row.scripts.OnEnter(row)
	eq(table.concat(W.tipLines, "|"), "link item:12", "the tooltip, without the standing line")
	row.scripts.OnLeave(row)
	eq(ui().faction:IsShown(), false, "no bar")
end)

test("guild view: the reputation bar and the achievement points", function()
	start({ rep = true, faction = FACTION })
	C_AchievementInfo.AreGuildAchievementsEnabled = function() return true end
	open()
	page("benefits")
	local bar = ui().faction
	bar:SetWidth(204)
	fire("UPDATE_FACTION")
	eq(bar:IsShown(), true, "shown with reputation")
	eq(bar.label:GetText(), "FACTION_STANDING_LABEL5", "the standing")
	eq(bar.progress:GetWidth(), 50, "a quarter of the way")
	W.tipLines = {}
	bar.scripts.OnEnter(bar)
	eq(bar.label:GetText(), "1500 / 6000", "hovered: the progress")
	eq(table.concat(W.tipLines, "|"), "Guild Reputation|Your guild|1500 / 6000 (25%)", "the game's tooltip")
	bar.scripts.OnLeave(bar)
	eq(bar.label:GetText(), "FACTION_STANDING_LABEL5", "the standing again")
	W.guild.faction = { reaction = 8, currentReactionThreshold = 42000, nextReactionThreshold = 42000, currentStanding = 42000 }
	fire("UPDATE_FACTION")
	eq(bar.progress:GetWidth(), 200, "at the top: full, as the game's")
	eq(ui().points:IsShown(), true, "guild achievements: the points")
	eq(ui().points.text:GetText(), "1234", "the guild's points")
	C_AchievementInfo.AreGuildAchievementsEnabled = function() return false end
	fire("UPDATE_FACTION")
	eq(ui().points:IsShown(), false, "none here: hidden")
end)

test("guild view: the reputation bar's and the points' tooltips go when they do", function()
	start({ rep = true, faction = FACTION })
	C_AchievementInfo.AreGuildAchievementsEnabled = function() return true end
	open()
	page("benefits")
	local bar = ui().faction
	bar.scripts.OnEnter(bar)
	eq(GameTooltip:IsOwned(bar), true, "the bar's tooltip")
	W.guild.faction = nil
	fire("UPDATE_FACTION")
	eq(bar:IsShown(), false, "no record: no bar")
	eq(GameTooltip:IsShown(), false, "its tooltip gone")
	eq(bar.hover, false, "no longer hovered")
	W.guild.faction = FACTION
	fire("UPDATE_FACTION")
	bar.scripts.OnEnter(bar)
	page("roster")
	eq(GameTooltip:IsShown(), false, "another page: the bar's tooltip gone")
	page("benefits")
	local points = ui().points
	points.scripts.OnEnter(points)
	eq(GameTooltip:IsOwned(points), true, "the points' tooltip")
	C_AchievementInfo.AreGuildAchievementsEnabled = function() return false end
	fire("UPDATE_FACTION")
	eq(GameTooltip:IsShown(), false, "points hidden: their tooltip gone")
	C_AchievementInfo.AreGuildAchievementsEnabled = function() return true end
	fire("UPDATE_FACTION")
	points.scripts.OnEnter(points)
	page("log")
	eq(GameTooltip:IsShown(), false, "another page: the points' tooltip gone")
end)
