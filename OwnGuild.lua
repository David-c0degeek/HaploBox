-- Own windows: the guild view, HaploBox's read-only window beside the game's communities
-- window (Blizzard_Communities stays the game's, in the Window look). Four pages. The roster
-- follows CommunitiesMemberList's guild columns, order, texts and tooltip, read from C_Club with
-- the member collection, each member and each field checked readable first: the game marks the
-- member data secret in chat messaging lockdown, so nothing unreadable is compared or shown.
-- The info page follows the game's guild info mode: the message of the day, the challenges and
-- the guild information (CommunitiesGuildInfoFrame) beside the guild news with its filters
-- (CommunitiesGuildNewsFrame, GuildUtil's news rows). The log page is the game's guild event log
-- (CommunitiesGuildLogFrame); the benefits page its perks, rewards, guild reputation and
-- achievement points (GuildBenefitsFrameTemplate). Blizzard_Communities loads on demand, so
-- the values this file takes from it are copies, pinned in the contract.
-- Opened by HaploBox's own key, /hb guild and the minimap's Guild view button; the game's
-- key and micro button still open the communities window.
local HB = HaploBox

local W, H = 640, 470
local ROW = 18
local LEFT, TOP = 14, -74
-- blizzard: own-guild-view (GUILD_CHALLENGE_ORDER and COMMUNITIES_GUILD_REWARDS_ACHIEVEMENT_ICON, copied)
local CHALLENGE_ORDER = { 1, 4, 2, 3 }
local ACHIEVEMENT_ICON = " |TInterface\\AchievementFrame\\UI-Achievement-Guild:18:16:0:1:512:512:324:344:67:85|t "
local PAGES = { { "roster", "Roster" }, { "info", "Info" }, { "log", "Log" }, { "benefits", "Benefits" } }
local CLASS_ICONS = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
-- the guild columns of CommunitiesMemberList (GUILD_COLUMN_INFO): our widths, its titles and sort keys
local COLUMNS = {
	{ key = "level", title = "COMMUNITIES_ROSTER_COLUMN_TITLE_LEVEL", width = 40 },
	{ key = "classID", title = "COMMUNITIES_ROSTER_COLUMN_TITLE_CLASS", width = 45 },
	{ key = "name", title = "COMMUNITIES_ROSTER_COLUMN_TITLE_NAME", width = 130 },
	{ key = "zone", title = "COMMUNITIES_ROSTER_COLUMN_TITLE_ZONE", width = 140 },
	{ key = "guildRankOrder", title = "COMMUNITIES_ROSTER_COLUMN_TITLE_RANK", width = 100 },
	{ key = "memberNote", title = "COMMUNITIES_ROSTER_COLUMN_TITLE_NOTE", width = 130 },
}
-- the fields read from a member's record, each with its Lua type
local FIELDS = { presence = "number", level = "number", classID = "number", zone = "string", guildRank = "string",
	guildRankOrder = "number", memberNote = "string", race = "number", faction = "number", role = "number",
	lastOnlineYear = "number", lastOnlineMonth = "number", lastOnlineDay = "number", lastOnlineHour = "number" }

local win, list, count, unread, message, offline
local motd, challengeHeader, infoArea, infoText, newsList, noNews, filters
local logArea, logText, perksList, rewardsList, factionBar, points
local headers, pages, pageButtons, challenges = {}, {}, {}, {}
local rows, skipped = {}, 0
-- sort: the column clicked (nil: the game's member order), reverse: clicked twice
-- page: a key of PAGES, kept across openings
local state = { sort = nil, reverse = false, page = "roster" }

local function shown() return win ~= nil and win:IsShown() end
local function onPage(key) return shown() and state.page == key end

-- a club or member ID as the game hands it (a number or a string), when readable
local function readId(v) return HB.Readable(v, "number") or HB.Readable(v, "string") end

-- The roster: rows of plain values, or nil and why ("none": not in a guild, "unread": the
-- game's club data cannot be read now). A member without a readable ID, record or name is
-- skipped and counted.
-- blizzard: own-guild-view
local function readRoster()
	if not IsInGuild() then return nil, "none" end
	local clubId = readId(HB.Call(C_Club.GetGuildClubId))
	local ids = clubId and HB.Readable(HB.Call(C_Club.GetClubMembers, clubId), "table")
	if not ids then return nil, "unread" end
	local out, lost = {}, 0
	for _, raw in ipairs(ids) do
		local id = readId(raw)
		local info = id and HB.Readable(HB.Call(C_Club.GetMemberInfo, clubId, id), "table")
		local name = info and HB.ReadField(info, "name", "string")
		if name then
			local r = { id = id, order = #out + 1, name = name }
			for field, kind in pairs(FIELDS) do r[field] = HB.ReadField(info, field, kind) end
			out[#out + 1] = r
		else
			lost = lost + 1
		end
	end
	return out, lost
end

-- one optional number of two members: nil when equal, else whether a goes first; a value
-- that cannot be read goes after one that can, so the order stays one order
local function ranked(x, y, highFirst)
	if x == y then return nil end
	if x == nil or y == nil then return y == nil end
	if highFirst then return x > y end
	return x < y
end

-- the game's member order (CommunitiesUtil's CompareMembers, guild clubs): presence, level
-- (high first), rank, role, name; at each step a value that cannot be read goes last
-- blizzard: own-guild-view
local presenceOrder
local function byDefault(a, b)
	if not presenceOrder then
		local p = Enum.ClubMemberPresence
		presenceOrder = { [p.Online] = 1, [p.OnlineMobile] = 2, [p.Away] = 3, [p.Busy] = 4, [p.Offline] = 5, [p.Unknown] = 6 }
	end
	local before = ranked(presenceOrder[a.presence] or 7, presenceOrder[b.presence] or 7)
	if before == nil then before = ranked(a.level, b.level, true) end
	if before == nil then before = ranked(a.guildRankOrder, b.guildRankOrder) end
	if before == nil then before = ranked(a.role, b.role) end
	if before ~= nil then return before end
	if a.name ~= b.name then return a.name < b.name end
	return a.order < b.order
end

-- one column's values as CompareMembersByAttribute (text by strcmputf8i, numbers high
-- first), flipped as the game flips its arguments; a value that cannot be read goes last
-- either way, and a tie falls back to the member order
-- blizzard: own-guild-view
local function byValue(a, b, key, flip)
	local x, y = a[key], b[key]
	if x == nil or y == nil then
		if x == y then return byDefault(a, b) end
		return y == nil
	end
	if flip then x, y = y, x end
	local before
	if type(x) == "string" then
		local c = strcmputf8i(x, y)
		if c ~= 0 then before = c < 0 end
	elseif x ~= y then
		before = x > y
	end
	if before == nil then return byDefault(a, b) end
	return before
end

-- the last time online, newest first (the game's zone sort)
local function newer(a, b)
	for _, k in ipairs({ "lastOnlineYear", "lastOnlineMonth", "lastOnlineDay", "lastOnlineHour" }) do
		local x, y = a[k] or 0, b[k] or 0
		if x ~= y then return x > y end
	end
end

-- a column clicked as CommunitiesMemberListMixin:SortByColumnIndex: the name in the
-- server's order, the zone by the last time online (members with one first) then the zone,
-- the others by value
-- blizzard: own-guild-view
local function sorter()
	local key, rev = state.sort, state.reverse
	if not key then return byDefault end
	if key == "name" then
		return function(a, b) if rev then return a.order > b.order end return a.order < b.order end
	end
	if key == "zone" then
		return function(a, b)
			local l, r = a, b
			if rev then l, r = b, a end
			if l.lastOnlineYear and r.lastOnlineYear then
				local n = newer(l, r)
				if n ~= nil then return n end
				return byDefault(a, b)
			end
			if l.lastOnlineYear then return true end
			if r.lastOnlineYear then return false end
			return byValue(a, b, "zone", rev)
		end
	end
	return function(a, b) return byValue(a, b, key, not rev) end
end

-- online as the game counts it: Online, Away or Busy
local function online(r)
	local p = Enum.ClubMemberPresence
	return r.presence == p.Online or r.presence == p.Away or r.presence == p.Busy
end

-- the zone column (RefreshExpandedColumns): mobile, the last time online, or the zone
-- blizzard: own-guild-view
local function zoneText(r)
	local p = Enum.ClubMemberPresence
	if r.presence == p.OnlineMobile then return COMMUNITIES_PRESENCE_MOBILE_CHAT end
	if r.presence == p.Offline then
		if r.lastOnlineYear then
			return TimeUtil.GetRecentTimeDate(r.lastOnlineYear, r.lastOnlineMonth, r.lastOnlineDay, r.lastOnlineHour)
		end
		return COMMUNITIES_PRESENCE_OFFLINE
	end
	return r.zone or ""
end

local function classFile(r)
	local info = r.classID and C_CreatureInfo.GetClassInfo(r.classID)
	return info and info.classFile
end

-- the member's tooltip lines (CommunitiesMemberListEntryMixin:OnEnter, guild)
-- blizzard: own-guild-view
local function tooltip(row)
	local r = row.member
	if not r then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:AddLine(r.name)
	GameTooltip:AddLine(r.guildRank or "")
	local hr, hg, hb = HIGHLIGHT_FONT_COLOR:GetRGB()
	if r.level and r.race and r.classID then
		local race, class = C_CreatureInfo.GetRaceInfo(r.race), C_CreatureInfo.GetClassInfo(r.classID)
		if race and class then
			GameTooltip:AddLine(COMMUNITY_MEMBER_CHARACTER_INFO_FORMAT:format(r.level, race.raceName, class.className), hr, hg, hb, true)
		end
	end
	if r.presence == Enum.ClubMemberPresence.OnlineMobile then
		GameTooltip:AddLine(COMMUNITIES_PRESENCE_MOBILE_CHAT, hr, hg, hb, true)
	elseif r.zone then
		GameTooltip:AddLine(r.zone, hr, hg, hb, true)
	end
	local nr, ng, nb = NORMAL_FONT_COLOR:GetRGB()
	if r.memberNote then GameTooltip:AddLine(COMMUNITY_MEMBER_NOTE_FORMAT:format(r.memberNote), nr, ng, nb, true) end
	local side = r.faction and PLAYER_FACTION_GROUP[r.faction]
	if side and UnitFactionGroup("player") ~= side then
		GameTooltip_AddBlankLineToTooltip(GameTooltip)
		GameTooltip:AddLine(COMMUNITY_MEMBER_LIST_CROSS_FACTION:format(
			PLAYER_FACTION_BRIGHT_COLORS[r.faction]:GenerateHexColorMarkup() .. FACTION_LABELS[r.faction]), nr, ng, nb, true)
	end
	GameTooltip:Show()
end

-- one row as the game's expanded entry: colours from UpdatePresence
-- blizzard: own-guild-view
local function fill(row, node)
	local r = node.member
	row.member = r
	row.level:SetText(r.level or "")
	local file = classFile(r)
	row.class:SetShown(file ~= nil and CLASS_ICON_TCOORDS[file] ~= nil)
	if file and CLASS_ICON_TCOORDS[file] then row.class:SetTexCoord(unpack(CLASS_ICON_TCOORDS[file])) end
	row.name:SetText(r.name)
	row.zone:SetText(zoneText(r))
	row.rank:SetText(r.guildRank or "")
	row.note:SetText(r.memberNote or "")
	local gone = r.presence == Enum.ClubMemberPresence.Offline
	local text = gone and DISABLED_FONT_COLOR or HIGHLIGHT_FONT_COLOR
	for _, fs in ipairs({ row.level, row.zone, row.rank, row.note }) do fs:SetTextColor(text:GetRGB()) end
	local nameColor = gone and DISABLED_FONT_COLOR or (file and RAID_CLASS_COLORS[file]) or NORMAL_FONT_COLOR
	row.name:SetTextColor(nameColor.r, nameColor.g, nameColor.b)
	if row.hover then tooltip(row) end   -- the row under the mouse now holds another member
end

-- the mouse left a row (or another widget with a tooltip), or it went (the list shrank, its
-- data went, the page or window closed): its tooltip goes with it
local function leaveRow(row)
	row.hover = false
	if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
end

local function makeRow(row)
	local x = 4
	local function cell(width)
		local fs = HB.Style.Text(row, 12)
		fs:SetPoint("LEFT", x, 0)
		fs:SetWidth(width - 6)
		fs:SetJustifyH("LEFT")
		fs:SetWordWrap(false)
		x = x + width
		return fs
	end
	row.level = cell(COLUMNS[1].width)
	row.class = row:CreateTexture(nil, "ARTWORK")
	row.class:SetTexture(CLASS_ICONS)
	row.class:SetSize(16, 16)
	row.class:SetPoint("LEFT", x + 8, 0)
	x = x + COLUMNS[2].width
	row.name = cell(COLUMNS[3].width)
	row.zone = cell(COLUMNS[4].width)
	row.rank = cell(COLUMNS[5].width)
	row.note = cell(COLUMNS[6].width)
	row:SetScript("OnEnter", function(self) self.hover = true tooltip(self) end)
	row:SetScript("OnLeave", leaveRow)
	row:SetScript("OnHide", leaveRow)
end

-- the roster as the game shows it: offline members only with Show offline, the count of
-- online (Online, Away, Busy) and all members, and how many could not be read
-- blizzard: own-guild-view
local function paint()
	if not onPage("roster") then return end
	local withOffline = C_CVar.GetCVarBool("communitiesShowOffline") == true
	offline:SetChecked(withOffline)
	local p = Enum.ClubMemberPresence
	local nodes, on = {}, 0
	if rows then
		table.sort(rows, sorter())
		for _, r in ipairs(rows) do
			if online(r) then on = on + 1 end
			if withOffline or not (r.presence == p.Offline or r.presence == p.Unknown) then
				nodes[#nodes + 1] = { key = r.id, member = r }
			end
		end
	end
	list:SetNodes(nodes)
	count:SetText(rows and COMMUNITIES_MEMBER_LIST_MEMBER_COUNT_FORMAT:format(AbbreviateNumbers(on), AbbreviateNumbers(#rows)) or "")
	unread:SetText(rows and skipped > 0 and (skipped .. (skipped == 1 and " member" or " members") .. " could not be read.") or "")
	message:SetShown(rows == nil)
	for _, h in ipairs(headers) do
		h.highlight = h.key == state.sort
		h:Paint()
	end
end

-- read again: the game's data changed or the window opened
local function reload()
	if not onPage("roster") then return end
	local why
	rows, why = readRoster()
	if rows then
		skipped = why
	else
		skipped = 0
		message:SetText(why == "none" and "You are not in a guild." or "The guild roster cannot be read right now.")
	end
	paint()
end

-- a column's title: the first click sorts by it, the next reverses (SortByColumnIndex)
local function clickColumn(key)
	state.reverse = state.sort == key and not state.reverse
	state.sort = key
	paint()
end

-- a scrolling text of width w and height h: its area and its font string
local function scrollText(page, w, h)
	local area = HB.UI.ScrollArea(page)
	area:SetSize(w, h)
	area.content = CreateFrame("Frame", nil, area)
	area.content:SetSize(w, h)
	area:SetScrollChild(area.content)
	local text = HB.Style.Text(area.content, 12)
	text:SetPoint("TOPLEFT")
	text:SetWidth(w - 4)
	text:SetJustifyH("LEFT")
	return area, text
end

local function setScrollText(area, text, s)
	text:SetText(s)
	area.content:SetHeight(math.max(area:GetHeight() or 0, text:GetStringHeight() or 0))
	area:UpdateBar()
end

-- text the game hands out, when readable; "" otherwise
local function readText(fn) return HB.Readable(HB.Call(fn), "string") or "" end

-- the message of the day and the guild information (CommunitiesGuildInfoFrame_UpdateText); the
-- message's markup shown as text, as the game's SetText(text, true)
-- blizzard: own-guild-view
local function paintTexts()
	motd:SetText((readText(C_GuildInfo.GetMOTD):gsub("|", "||")))
	setScrollText(infoArea, infoText, readText(C_GuildInfo.GetInfoText))
end

-- the guild's challenges (CommunitiesGuildInfoFrame_UpdateChallenges): hidden with none
-- blizzard: own-guild-view
local function paintChallenges()
	local n = HB.Readable(HB.Call(GetNumGuildChallenges), "number") or 0
	challengeHeader:SetShown(n > 0)
	for i, line in ipairs(challenges) do
		local order = CHALLENGE_ORDER[i]
		local id, current, max
		if n > 0 and order then id, current, max = GetGuildChallengeInfo(order) end
		id, current, max = HB.Readable(id, "number"), HB.Readable(current, "number"), HB.Readable(max, "number")
		local label = id and _G["GUILD_CHALLENGE_TYPE" .. id]
		line:SetShown(label ~= nil and current ~= nil and max ~= nil)
		if line:IsShown() then
			line.label:SetText(label)
			if current == max then
				line.count:SetText("|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t")
				line.label:SetTextColor(0.1, 1, 0.1)
			else
				line.count:SetText(GUILD_CHALLENGE_PROGRESS_FORMAT:format(current, max))
				line.label:SetTextColor(1, 1, 1)
			end
		end
	end
end

-- the news icons (GuildUtil's icon_table)
local ICONS = {
	motd = { "Interface\\GuildFrame\\GuildExtra", 16, 11, 0.56640625, 0.59765625, 0.86718750, 0.95312500 },
	news = { "Interface\\GuildFrame\\GuildFrame", 13, 11, 0.41406250, 0.42675781, 0.96875000, 0.99023438 },
}

-- a calendar event's day as CommunitiesGuildNewsButton_SetEvent: today, a weekday within six
-- days, else the date
-- blizzard: own-guild-view
local SIX_DAYS = 6 * 24 * 60 * 60
local function eventDay(day, month, weekday)
	local today = date("*t")
	if today.day == day and today.month == month then
		return NORMAL_FONT_COLOR_CODE .. GUILD_EVENT_TODAY .. FONT_COLOR_CODE_CLOSE
	end
	local year = today.year
	if month < today.month then year = year + 1 end   -- in December, an event in January
	local name = CALENDAR_WEEKDAY_NAMES[weekday] or ""
	if time({ year = year, month = month, day = day }) - time() < SIX_DAYS then return name end
	return GUILD_NEWS_DATE:format(name, day, month)
end

-- one guild news item as GuildNewsButton_SetNews: a date header, or the item's text with who
-- and what; nil for a record that cannot be read
-- blizzard: own-guild-view
local function newsNode(i)
	local info = HB.Readable(HB.Call(C_GuildInfo.GetGuildNewsInfo, i), "table")
	if not info then return nil end
	local kind = HB.ReadField(info, "newsType", "number")
	local data = HB.ReadField(info, "data", "table") or {}
	local node = { key = "news" .. i, newsType = kind, what = HB.ReadField(info, "whatText", "string"),
		id = HB.ReadField(info, "newsDataID", "number"), zone = HB.Readable(data[1], "number"),
		model = HB.Readable(data[2], "number") }
	if HB.ReadField(info, "isHeader", "boolean") then
		local weekday, day, month = HB.ReadField(info, "weekday", "number"), HB.ReadField(info, "day", "number"),
			HB.ReadField(info, "month", "number")
		node.header = true
		node.text = (weekday and day and month)
			and GUILD_NEWS_DATE:format(CALENDAR_WEEKDAY_NAMES[weekday + 1] or "", day + 1, month + 1) or ""
		return node
	end
	node.icon = HB.ReadField(info, "isSticky", "boolean") and "news" or nil
	local who, what = HB.ReadField(info, "whoText", "string") or UNKNOWN, nil
	if node.what then
		if kind == NEWS_ITEM_LOOTED or kind == NEWS_ITEM_CRAFTED or kind == NEWS_ITEM_PURCHASED or kind == NEWS_LEGENDARY_LOOTED then
			what = node.what
		elseif kind == NEWS_PLAYER_ACHIEVEMENT then
			what = ACHIEVEMENT_COLOR_CODE .. "[" .. node.what .. "]|r"
		elseif kind == NEWS_GUILD_ACHIEVEMENT then
			who = ACHIEVEMENT_COLOR_CODE .. "[" .. node.what .. "]|r"
		elseif kind == NEWS_DUNGEON_ENCOUNTER then
			local difficulty = HB.Readable(data[3], "number")
			local heroic, mythic
			if difficulty then heroic, mythic = select(5, GetDifficultyInfo(difficulty)) end
			local format = heroic and GUILD_NEWS_DUNGEON_ENCOUNTER_HEROIC or mythic and GUILD_NEWS_DUNGEON_ENCOUNTER_MYTHIC
				or GUILD_NEWS_DUNGEON_ENCOUNTER_NORMAL
			what = format:format(node.what)
		end
	elseif kind ~= NEWS_GUILD_CREATE then
		node.newsType, what = nil, UNKNOWN   -- unresolved: no tooltip, as the game's
	end
	local format = kind and _G["GUILD_NEWS_FORMAT" .. kind]
	node.text = format and format:format(who, what or "") or ""
	return node
end

-- the news rows in CommunitiesGuildNews_Update's order: the message, up to seven guild events,
-- then the news
-- blizzard: own-guild-view
local function newsNodes()
	local nodes = {}
	local text = readText(C_GuildInfo.GetMOTD)
	if text ~= "" then
		nodes[#nodes + 1] = { key = "motd", icon = "motd", newsType = NEWS_MOTD, motd = text, text = GUILD_NEWS_MOTD:format(text) }
	end
	local events = HB.Readable(HB.Call(C_Calendar.GetNumGuildEvents), "number") or 0
	for i = 1, math.min(7, events) do
		local e = HB.Readable(HB.Call(C_Calendar.GetGuildEventInfo, i), "table")
		local day, month, weekday = e and HB.ReadField(e, "monthDay", "number"), e and HB.ReadField(e, "month", "number"),
			e and HB.ReadField(e, "weekday", "number")
		local hour, minute = e and HB.ReadField(e, "hour", "number"), e and HB.ReadField(e, "minute", "number")
		if day and month and weekday and hour and minute then
			nodes[#nodes + 1] = { key = "event" .. i, texture = HB.ReadField(e, "texture", "number"),
				text = GUILD_EVENT_FORMAT:format(eventDay(day, month, weekday), GameTime_GetFormattedTime(hour, minute, true),
					HB.ReadField(e, "title", "string") or "") }
		end
	end
	for i = 1, HB.Readable(HB.Call(GetNumGuildNews), "number") or 0 do
		local node = newsNode(i)
		if node then nodes[#nodes + 1] = node end
	end
	return nodes
end

-- a news row's tooltip as CommunitiesGuildNewsButton_OnEnter: the item, the achievement with
-- its criteria in pairs, the boss and its zone, the whole message; nothing for the others
-- blizzard: own-guild-view
local function newsTip(row)
	GameTooltip:Hide()
	local node = row.node
	local kind = node and node.newsType
	if not kind then return end
	if (kind == NEWS_ITEM_LOOTED or kind == NEWS_ITEM_CRAFTED or kind == NEWS_ITEM_PURCHASED or kind == NEWS_LEGENDARY_LOOTED) and node.what then
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink(node.what)
	elseif (kind == NEWS_PLAYER_ACHIEVEMENT or kind == NEWS_GUILD_ACHIEVEMENT) and node.id then
		local _, name, _, _, _, _, _, description = GetAchievementInfo(node.id)
		if not name then return end
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetText(ACHIEVEMENT_COLOR_CODE .. name .. FONT_COLOR_CODE_CLOSE)
		GameTooltip:AddLine(description, 1, 1, 1, true)
		local first, left = true, nil
		for i = 1, GetAchievementNumCriteria(node.id) do
			local criteria, _, _, _, _, _, flags = GetAchievementCriteriaInfo(node.id, i)
			if bit.band(flags or 0, EVALUATION_TREE_FLAG_PROGRESS_BAR) ~= EVALUATION_TREE_FLAG_PROGRESS_BAR then
				if left then
					if first then GameTooltip:AddLine(" ") first = false end
					GameTooltip:AddDoubleLine(left, criteria, 0.8, 0.8, 0.8, 0.8, 0.8, 0.8)
					left = nil
				else
					left = criteria
				end
			end
		end
		if left then
			if first then GameTooltip:AddLine(" ") end
			GameTooltip:AddLine(left, 0.8, 0.8, 0.8)
		end
		GameTooltip:Show()
	elseif kind == NEWS_DUNGEON_ENCOUNTER and node.what then
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetText(node.what)
		if node.zone then GameTooltip:AddLine(GetRealZoneText(node.zone), 1, 1, 1) end
		GameTooltip:Show()
	elseif kind == NEWS_MOTD then
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetText(GUILD_MOTD_LABEL)
		GameTooltip:AddLine(node.motd, 1, 1, 1, true)
		GameTooltip:Show()
	end
end

-- one news row: a date header in the normal colour, else an icon (the message's, an event's,
-- a sticky item's) or the dash, and the text
local function fillNews(row, node)
	row.node = node
	local icon = node.icon and ICONS[node.icon]
	row.icon:SetShown(icon ~= nil or node.texture ~= nil)
	if icon then
		row.icon:SetTexture(icon[1])
		row.icon:SetSize(icon[2], icon[3])
		row.icon:SetTexCoord(icon[4], icon[5], icon[6], icon[7])
	elseif node.texture then
		row.icon:SetTexture(node.texture)
		row.icon:SetSize(14, 14)
		row.icon:SetTexCoord(0, 1, 0, 1)
	end
	row.dash:SetShown(not node.header and not row.icon:IsShown())
	row.text:SetPoint("LEFT", node.header and 4 or 24, 0)
	row.text:SetText(node.text)
	local color = node.header and NORMAL_FONT_COLOR or HIGHLIGHT_FONT_COLOR
	row.text:SetTextColor(color.r, color.g, color.b)
	if row.hover then newsTip(row) end   -- the row under the mouse now holds another entry
end

local function makeNews(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetPoint("LEFT", 6, 0)
	row.dash = HB.Style.Text(row, 12)
	row.dash:SetPoint("LEFT", 8, 0)
	row.dash:SetText(QUEST_DASH)
	row.text = HB.Style.Text(row, 12)
	row.text:SetPoint("RIGHT", -4, 0)
	row.text:SetJustifyH("LEFT")
	row.text:SetWordWrap(false)
	row:SetScript("OnEnter", function(self) self.hover = true newsTip(self) end)
	row:SetScript("OnLeave", leaveRow)
	row:SetScript("OnHide", leaveRow)
end

-- blizzard: own-guild-view
local function paintNews()
	local nodes = newsNodes()
	newsList:SetNodes(nodes)
	noNews:SetShown(#nodes == 0)
end

local function paintInfo()
	if not onPage("info") then return end
	paintTexts()
	paintChallenges()
	paintNews()
end

-- the news filters (CommunitiesGuildNewsFiltersFrame): a tick per kind the game offers here
-- blizzard: own-guild-view
local FILTERS = { 1, 2, 3, 4, 5, 6, 9 }
local function filterItems()
	local items = { { title = GUILD_NEWS_FILTERS } }
	for _, id in ipairs(FILTERS) do
		local offered = true
		if id == 1 then offered = C_AchievementInfo.AreGuildAchievementsEnabled()
		elseif id == 2 then offered = CanShowAchievementUI()
		elseif id == 3 then offered = C_GuildInfo.IsEncounterGuildNewsEnabled() end
		if offered then
			items[#items + 1] = { text = _G["GUILD_NEWS_FILTER" .. id],   -- blizzard: own-guild-view
				checked = function() return (select(id, GetGuildNewsFilters())) and true or false end,
				toggle = function()
					local on = not ((select(id, GetGuildNewsFilters())) and true or false)
					PlaySound(on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
					SetGuildNewsFilter(id, on and 1 or 0)
				end }
		end
	end
	return items
end

-- The log page as CommunitiesGuildLogFrame_Update: newest first, each line worded by its kind
-- with its time; a missing name is UNKNOWN; a kind the game does not word or an unreadable
-- entry adds nothing
-- blizzard: own-guild-view
local EVENT_FORMATS = { invite = "GUILDEVENT_TYPE_INVITE", join = "GUILDEVENT_TYPE_JOIN", promote = "GUILDEVENT_TYPE_PROMOTE",
	demote = "GUILDEVENT_TYPE_DEMOTE", remove = "GUILDEVENT_TYPE_REMOVE", quit = "GUILDEVENT_TYPE_QUIT" }
local function logName(v)
	if v == nil then return UNKNOWN end
	return HB.Readable(v, "string")
end
-- blizzard: own-guild-view
local function eventLine(i)
	local ok, kind, player1, player2, rank, year, month, day, hour = HB.PCall(GetGuildEventInfo, i)
	if not ok then return nil end
	kind = HB.Readable(kind, "string")
	local format = kind and EVENT_FORMATS[kind] and _G[EVENT_FORMATS[kind]]
	player1, player2, rank = logName(player1), logName(player2), logName(rank)
	year, month, day, hour = HB.Readable(year, "number"), HB.Readable(month, "number"), HB.Readable(day, "number"),
		HB.Readable(hour, "number")
	if not (format and player1 and player2 and rank and year and month and day and hour) then return nil end
	return format:format(player1, player2, rank) .. GUILD_BANK_LOG_TIME:format(TimeUtil.GetRecentTimeDate(year, month, day, hour))
end

local function paintLog()
	if not onPage("log") then return end
	local lines = {}
	for i = HB.Readable(HB.Call(GetNumGuildEvents), "number") or 0, 1, -1 do lines[#lines + 1] = eventLine(i) end
	setScrollText(logArea, logText, table.concat(lines, "\n"))
end

-- the guild's reputation (C_Reputation.GetGuildFactionData), when the game hands it out readable:
-- the record, its standing and its progress in this standing (max 0 counts as full, as the game's)
-- blizzard: own-guild-view
local function guildFaction()
	local d = HB.Readable(HB.Call(C_Reputation.GetGuildFactionData), "table")
	local reaction = d and HB.ReadField(d, "reaction", "number")
	local low, high = d and HB.ReadField(d, "currentReactionThreshold", "number"), d and HB.ReadField(d, "nextReactionThreshold", "number")
	local current = d and HB.ReadField(d, "currentStanding", "number")
	if not (reaction and low and high and current) then return nil end
	local value, max = current - low, high - low
	if max == 0 then value, max = 1, 1 end
	return { reaction = reaction, value = value, max = max, description = HB.ReadField(d, "description", "string") }
end

-- blizzard: own-guild-view
local function standingText(reaction) return GetText("FACTION_STANDING_LABEL" .. reaction, UnitSex("player")) end
local function reputationOn() return HB.Call(C_GuildInfo.IsGuildReputationEnabled) == true end

-- the perks as CommunitiesGuildPerks_Update and its buttons' Init
-- blizzard: own-guild-view
local function perkNodes()
	local nodes = {}
	for i = 1, HB.Readable(HB.Call(GetNumGuildPerks), "number") or 0 do
		local ok, name, spellID, icon = HB.PCall(GetGuildPerkInfo, i)
		name, spellID = ok and HB.Readable(name, "string"), ok and HB.Readable(spellID, "number")
		if name and spellID then
			nodes[#nodes + 1] = { key = "perk" .. i, name = name, spellID = spellID,
				icon = HB.Readable(icon, "number") or HB.Readable(icon, "string") }
		end
	end
	return nodes
end

-- the rewards as CommunitiesGuildRewardsFrameMixin:Update and its buttons' Init: each with its
-- item, cost and what it still needs (a guild achievement, or a reputation standing)
-- blizzard: own-guild-view
local function rewardNodes()
	local nodes = {}
	for i = 1, HB.Readable(HB.Call(GetNumGuildRewards), "number") or 0 do
		local ok, achievement, itemID, name, icon, repLevel, cost = HB.PCall(GetGuildRewardInfo, i)
		itemID, name = ok and achievement ~= nil and HB.Readable(itemID, "number"), ok and HB.Readable(name, "string")
		if itemID and name then
			local node = { key = "reward" .. i, itemID = itemID, name = name, icon = HB.Readable(icon, "number") or HB.Readable(icon, "string"),
				repLevel = HB.Readable(repLevel, "number"), cost = HB.Readable(cost, "number") }
			achievement = HB.Readable(achievement, "number")
			if achievement and achievement > 0 then
				local okA, _, achName, _, _, _, _, _, description = HB.PCall(GetAchievementInfo, achievement)
				node.achievement = achievement
				node.achName = okA and HB.Readable(achName, "string") or UNKNOWN
				node.achDescription = okA and HB.Readable(description, "string")
			end
			nodes[#nodes + 1] = node
		end
	end
	return nodes
end

-- a reward still needs a standing above the guild's, when the guild's is known
local function needsStanding(node, faction) return faction ~= nil and node.repLevel ~= nil and node.repLevel > faction.reaction end

-- blizzard: own-guild-view
local function perkTip(row)
	GameTooltip:Hide()
	local link = row.node and HB.Readable(HB.Call(C_Spell.GetSpellLink, row.node.spellID), "string")
	if not link then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT", 36, 0)
	GameTooltip:SetHyperlink(link)
end

-- blizzard: own-guild-view
local function rewardTip(row)
	GameTooltip:Hide()
	local node = row.node
	if not node then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT", 28, 0)
	GameTooltip:SetHyperlink("item:" .. node.itemID)
	if node.achievement then
		GameTooltip:AddLine(" ", 1, 0, 0, true)
		GameTooltip:AddLine(REQUIRES_GUILD_ACHIEVEMENT, 1, 0, 0, true)
		GameTooltip:AddLine(ACHIEVEMENT_COLOR_CODE .. node.achName .. FONT_COLOR_CODE_CLOSE)
	end
	local faction = guildFaction()
	if needsStanding(node, faction) then
		GameTooltip:AddLine(" ", 1, 0, 0, true)
		GameTooltip:AddLine(REQUIRES_GUILD_FACTION_TOOLTIP:format(standingText(node.repLevel)), 1, 0, 0, true)
	end
	if node.achievement then
		GameTooltip:AddLine(" ", 1, 0, 0, true)
		GameTooltip:AddLine(INSPECT_REQUIREMENTS, 0, 1, 0)
	end
	GameTooltip:Show()
end

local function fillPerk(row, node)
	row.node = node
	row.icon:SetTexture(node.icon)
	row.name:SetText(node.name)
	if row.hover then perkTip(row) end
end

-- blizzard: own-guild-view
local function fillReward(row, node)
	row.node = node
	row.icon:SetTexture(node.icon)
	row.name:SetText(node.name)
	if node.cost and node.cost > 0 then
		row.money:SetText(HB.FormatMoney(node.cost))
		if (HB.Readable(HB.Call(GetMoney), "number") or 0) >= node.cost then row.money:SetTextColor(1, 1, 1)
		else row.money:SetTextColor(1, 0.1, 0.1) end
		row.money:Show()
	else
		row.money:Hide()
	end
	local faction = guildFaction()
	row.icon:SetDesaturated(node.achievement ~= nil)
	if node.achievement then
		row.sub:SetText(REQUIRES_LABEL .. ACHIEVEMENT_ICON .. YELLOW_FONT_COLOR_CODE .. node.achName .. FONT_COLOR_CODE_CLOSE)
		row.icon:SetVertexColor(1, 1, 1)
		row.name:SetTextColor(0.5, 0.5, 0.5)
	else
		row.name:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
		if needsStanding(node, faction) then
			row.sub:SetText(REQUIRES_GUILD_FACTION:format(standingText(node.repLevel)))
			row.icon:SetVertexColor(1, 0, 0)
		else
			row.sub:SetText("")
			row.icon:SetVertexColor(1, 1, 1)
		end
	end
	if row.hover then rewardTip(row) end
end

-- a perk's or reward's row: its icon and name, a modified click links it as the game's
local function makeBenefit(tip, link, reward)
	return function(row)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(reward and 32 or 20, reward and 32 or 20)
		row.icon:SetPoint("LEFT", 4, 0)
		row.name = HB.Style.Text(row, 12)
		row.name:SetPoint(reward and "TOPLEFT" or "LEFT", row.icon, reward and "TOPRIGHT" or "RIGHT", 6, 0)
		row.name:SetPoint("RIGHT", -4, 0)
		row.name:SetJustifyH("LEFT")
		row.name:SetWordWrap(false)
		if reward then
			row.sub = HB.Style.Text(row, 11)
			row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 6, 0)
			row.money = HB.Style.Text(row, 11)
			row.money:SetPoint("BOTTOMRIGHT", -4, 2)
		end
		row:SetScript("OnEnter", function(self) self.hover = true tip(self) end)
		row:SetScript("OnLeave", leaveRow)
		row:SetScript("OnHide", leaveRow)
		row:SetScript("OnClick", function(self) if self.node and IsModifiedClick("CHATLINK") then link(self.node) end end)
	end
end

-- blizzard: own-guild-view
local function linkPerk(node)
	local link = HB.Readable(HB.Call(C_Spell.GetSpellLink, node.spellID), "string")
	if link then ChatFrameUtil.LinkItem(nil, link) end
end
-- blizzard: own-guild-view
local function linkReward(node) ChatFrameUtil.LinkItem(node.itemID) end

-- the reputation bar as CommunitiesGuildFactionBarMixin: the standing, or the progress while hovered
-- blizzard: own-guild-view
local function paintFaction()
	local f = reputationOn() and guildFaction()
	factionBar:SetShown(f ~= nil and f ~= false)
	if not f then return end
	if factionBar.hover then
		factionBar.label:SetText(GUILD_EXPERIENCE_LABEL:format(BreakUpLargeNumbers(f.value), BreakUpLargeNumbers(f.max)))
	else
		factionBar.label:SetText(standingText(f.reaction))
	end
	local width = (factionBar:GetWidth() or 0) - 4
	factionBar.progress:SetWidth(math.max(1, math.min(width * f.value / f.max, width)))
end

-- blizzard: own-guild-view
local function factionTip(bar)
	local f = guildFaction()
	if not f then return end
	GameTooltip:SetOwner(bar, "ANCHOR_RIGHT")
	GameTooltip:SetText(GUILD_REPUTATION)
	if f.description then GameTooltip:AddLine(f.description, 1, 1, 1, true) end
	GameTooltip:AddLine(GUILD_EXPERIENCE_CURRENT:format(BreakUpLargeNumbers(f.value), BreakUpLargeNumbers(f.max),
		math.ceil(f.value / f.max * 100)))
	GameTooltip:Show()
end

-- the guild's achievement points (GuildAchievementPointDisplayMixin), where the game has guild achievements
-- blizzard: own-guild-view
local function paintPoints()
	local on = HB.Call(C_AchievementInfo.AreGuildAchievementsEnabled) == true
	local total = on and HB.Readable(HB.Call(GetTotalAchievementPoints, true), "number")
	points:SetShown(total ~= nil and total ~= false)
	if total then points.text:SetText(BreakUpLargeNumbers(total)) end
end

-- blizzard: own-guild-view
local function paintBenefits()
	if not onPage("benefits") then return end
	local perks = perkNodes()
	perksList:SetShown(#perks > 0)
	perksList:SetNodes(perks)
	local rep = reputationOn()
	rewardsList:SetShown(rep)
	rewardsList:SetNodes(rep and rewardNodes() or {})
	paintFaction()
	paintPoints()
end

-- a page offered: the roster always; the others in a guild; the benefits where the guild has
-- perks or reputation, as the game's benefits tab (CommunitiesFrameMixin:UpdateCommunitiesTabs)
-- blizzard: own-guild-view
local function offered(key)
	if key == "roster" then return true end
	if not IsInGuild() then return false end
	if key == "benefits" then
		return (HB.Readable(HB.Call(GetNumGuildPerks), "number") or 0) > 0 or reputationOn()
	end
	return true
end

-- a page shown: a page asks the game for what it shows, as its frames' OnShow (the info:
-- C_GuildInfo.GuildRoster and RequestGuildChallengeInfo, C_Calendar.OpenCalendar,
-- QueryGuildNews and GuildNewsSort(0); the log: QueryGuildEventLog; the rewards:
-- RequestGuildRewards); a page not offered gives way to the roster
-- blizzard: own-guild-view
local function showPage(key)
	if not offered(key) then key = "roster" end
	state.page = key
	for k, page in pairs(pages) do page:SetShown(k == key) end
	for k, b in pairs(pageButtons) do
		b:SetEnabled(offered(k))
		b.highlight = k == key
		b:Paint()
	end
	if key == "info" then
		C_GuildInfo.GuildRoster()
		RequestGuildChallengeInfo()
		C_Calendar.OpenCalendar()
		QueryGuildNews()
		GuildNewsSort(0)
		paintInfo()
	elseif key == "log" then
		QueryGuildEventLog()
		paintLog()
	elseif key == "benefits" then
		if reputationOn() then RequestGuildRewards() end
		paintBenefits()
	else
		if IsInGuild() then C_GuildInfo.GuildRoster() end
		reload()
	end
end

local function header(parent, text)
	local fs = HB.Style.Text(parent, 13, "gold")
	fs:SetText(text)
	return fs
end

local function buildInfo(page)
	local left = 250
	local motdHeader = header(page, GUILD_MOTD_LABEL)
	motdHeader:SetPoint("TOPLEFT", 0, 0)
	motd = HB.Style.Text(page, 12)
	motd:SetPoint("TOPLEFT", motdHeader, "BOTTOMLEFT", 4, -4)
	motd:SetWidth(left - 8)
	motd:SetJustifyH("LEFT")
	motd:SetHeight(48)
	motd:SetJustifyV("TOP")
	challengeHeader = header(page, GUILD_FRAME_CHALLENGES)
	challengeHeader:SetPoint("TOPLEFT", 0, -74)
	for i = 1, 4 do
		local line = CreateFrame("Frame", nil, page)
		line:SetSize(left - 8, 16)
		line:SetPoint("TOPLEFT", 4, -74 - i * 18)
		line.label = HB.Style.Text(line, 12)
		line.label:SetPoint("LEFT")
		line.count = HB.Style.Text(line, 12)
		line.count:SetPoint("RIGHT")
		challenges[i] = line
	end
	local infoHeader = header(page, GUILD_INFORMATION)
	infoHeader:SetPoint("TOPLEFT", 0, -170)
	infoArea, infoText = scrollText(page, left - 16, 150)
	infoArea:SetPoint("TOPLEFT", 4, -190)
	local newsHeader = header(page, GUILD_NEWS)
	newsHeader:SetPoint("TOPLEFT", left + 10, 0)
	filters = HB.UI.Button(page, GUILD_SET_FILTERS_LINK, 90, 20)
	filters:SetPoint("TOPRIGHT", 0, 2)
	filters:SetScript("OnClick", function(self)
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		HB.UI.ShowMenu(self, filterItems(), { point = "TOPRIGHT", relativePoint = "BOTTOMRIGHT" })
	end)
	newsList = HB.UI.TreeList(page, { rowHeight = ROW, make = makeNews, fill = fillNews })
	newsList:SetPoint("TOPLEFT", left + 10, -24)
	newsList:SetSize(W - LEFT - 24 - left - 10, 316)
	noNews = HB.Style.Text(page, 12, "textDim")
	noNews:SetPoint("TOP", newsList, "TOP", 0, -20)
	noNews:SetText(GUILD_NO_GUILD_NEWS)
	noNews:Hide()
end

local function buildLog(page)
	header(page, GUILD_EVENT_LOG):SetPoint("TOPLEFT", 0, 0)
	logArea, logText = scrollText(page, W - LEFT - 24, H - 40 - 44 - 24)
	logArea:SetPoint("TOPLEFT", 0, -24)
end

local function buildBenefits(page)
	local left = 250
	header(page, GUILD_PERKS_TITLE):SetPoint("TOPLEFT", 0, 0)
	perksList = HB.UI.TreeList(page, { rowHeight = 24, make = makeBenefit(perkTip, linkPerk),
		fill = fillPerk })
	perksList:SetPoint("TOPLEFT", 0, -24)
	perksList:SetSize(left - 10, H - 40 - 44 - 24)
	local right = W - LEFT - 24 - left
	header(page, GUILD_REWARDS_TITLE):SetPoint("TOPLEFT", left, 0)
	points = CreateFrame("Frame", nil, page)
	points:SetSize(90, 20)
	points:SetPoint("TOPRIGHT", 0, 2)
	points:EnableMouse(true)
	points.text = HB.Style.Text(points, 12, "gold")
	points.text:SetPoint("RIGHT")
	points:SetScript("OnEnter", function(self)   -- blizzard: own-guild-view
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip_SetTitle(GameTooltip, GUILD_POINTS_TT)
		GameTooltip:Show()
	end)
	points:SetScript("OnLeave", leaveRow)
	points:SetScript("OnHide", leaveRow)
	factionBar = CreateFrame("Frame", nil, page)
	factionBar:SetSize(right, 18)
	factionBar:SetPoint("TOPLEFT", left, -24)
	factionBar:EnableMouse(true)
	HB.Style.Border(factionBar)
	factionBar.progress = factionBar:CreateTexture(nil, "ARTWORK")
	factionBar.progress:SetPoint("TOPLEFT", 2, -2)
	factionBar.progress:SetPoint("BOTTOMLEFT", 2, 2)
	factionBar.progress:SetColorTexture(0.1, 0.6, 0.1)
	factionBar.label = HB.Style.Text(factionBar, 11)
	factionBar.label:SetPoint("CENTER")
	factionBar:SetScript("OnEnter", function(self) self.hover = true paintFaction() factionTip(self) end)
	factionBar:SetScript("OnLeave", function(self) leaveRow(self) paintFaction() end)
	factionBar:SetScript("OnHide", leaveRow)
	rewardsList = HB.UI.TreeList(page, { rowHeight = 40, make = makeBenefit(rewardTip, linkReward, true),
		fill = fillReward })
	rewardsList:SetPoint("TOPLEFT", left, -48)
	rewardsList:SetSize(right, H - 40 - 44 - 48)
end

local function build(w)
	win = w
	for _, p in ipairs(PAGES) do
		local page = CreateFrame("Frame", nil, w)
		if p[1] == "roster" then
			page:SetAllPoints()
		else
			page:SetPoint("TOPLEFT", LEFT, -40)
			page:SetSize(W - LEFT - 24, H - 40 - 44)
			page:Hide()
		end
		pages[p[1]] = page
	end
	local rosterPage = pages.roster
	count = HB.Style.Text(rosterPage, 12)
	count:SetPoint("TOPLEFT", LEFT, -38)
	unread = HB.Style.Text(rosterPage, 11, "gold")
	unread:SetPoint("LEFT", count, "RIGHT", 16, 0)
	offline = HB.UI.Toggle(rosterPage)
	offline:SetPoint("TOPRIGHT", -14, -34)
	offline:SetScript("OnClick", function(self)
		C_CVar.SetCVar("communitiesShowOffline", self:GetChecked() and "1" or "0")
		paint()
	end)
	local offlineLabel = HB.Style.Text(rosterPage, 12)
	offlineLabel:SetPoint("RIGHT", offline, "LEFT", -6, 0)
	offlineLabel:SetText(COMMUNITIES_MEMBER_LIST_SHOW_OFFLINE)
	local x = LEFT
	for k, c in ipairs(COLUMNS) do
		local h = HB.UI.Button(rosterPage, _G[c.title], c.width - 2, 20)   -- blizzard: own-guild-view
		h:SetPoint("TOPLEFT", x, TOP + 24)
		h.key = c.key
		h:SetScript("OnClick", function() clickColumn(c.key) end)
		headers[k] = h
		x = x + c.width
	end
	list = HB.UI.TreeList(rosterPage, { rowHeight = ROW, make = makeRow, fill = fill })
	list:SetPoint("TOPLEFT", LEFT, TOP)
	list:SetSize(W - LEFT - 24, H + TOP - 44)
	message = HB.Style.Text(rosterPage, 13, "gold")
	message:SetPoint("TOP", 0, TOP - 40)
	message:Hide()
	buildInfo(pages.info)
	buildLog(pages.log)
	buildBenefits(pages.benefits)
	for k, p in ipairs(PAGES) do
		local b = HB.UI.Button(w, p[2], 100, 22)
		b:SetPoint("BOTTOMLEFT", LEFT + (k - 1) * 104, 12)
		b:SetScript("OnClick", function()
			if state.page == p[1] then return end
			PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
			showPage(p[1])
		end)
		pageButtons[p[1]] = b
	end
end

-- blizzard: own-guild-view
local function start(part)
	part:RegisterSlash("guild", function() HB.OwnWindows.Toggle("guild") end, "- the guild view (own windows): show or hide")
	-- the game asks for the roster again when it may (CommunitiesFrameMixin and the member
	-- list's OnEvent); the shown page repaints
	part:RegisterEvent("GUILD_ROSTER_UPDATE", function(canRequest)
		if not shown() then return end
		if canRequest then C_GuildInfo.GuildRoster() end
		reload()
		paintInfo()
	end)
	for _, e in ipairs({ "CLUB_MEMBER_ADDED", "CLUB_MEMBER_REMOVED", "CLUB_MEMBER_UPDATED", "CLUB_MEMBERS_UPDATED",
		"CLUB_MEMBER_PRESENCE_UPDATED" }) do
		part:RegisterEvent(e, reload)
	end
	-- joined or left a guild: the pages but the roster are offered only in one
	part:RegisterEvent("PLAYER_GUILD_UPDATE", function() if shown() then showPage(state.page) end end)
	for _, e in ipairs({ "GUILD_MOTD", "GUILD_NEWS_UPDATE", "CALENDAR_UPDATE_GUILD_EVENTS" }) do
		part:RegisterEvent(e, paintInfo)
	end
	part:RegisterEvent("GUILD_CHALLENGE_UPDATED", function() if onPage("info") then paintChallenges() end end)
	part:RegisterEvent("GUILD_EVENT_LOG_UPDATE", paintLog)
	for _, e in ipairs({ "GUILD_REWARDS_LIST", "GUILD_REWARDS_LIST_UPDATE", "UPDATE_FACTION" }) do
		part:RegisterEvent(e, paintBenefits)
	end
end

HB.OwnWindows.Register({
	id = "guild", kind = "keys", settings = { "owGuild" }, title = "Guild", name = "Guild",
	posKey = "owGuildPos", size = { W, H },
	start = start, build = build,
	refresh = function() showPage(state.page) end,
})

function HB.Test.GuildView()
	return { list = list, count = count, unread = unread, message = message, offline = offline, headers = headers,
		state = state, pages = pageButtons, rosterPage = pages.roster, infoPage = pages.info, logPage = pages.log,
		benefitsPage = pages.benefits, motd = motd, info = infoText, challengeHeader = challengeHeader,
		challenges = challenges, news = newsList, noNews = noNews, filters = filters, log = logText, perks = perksList,
		rewards = rewardsList, faction = factionBar, points = points }
end
