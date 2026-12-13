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
