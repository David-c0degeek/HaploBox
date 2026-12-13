-- Own windows: the guild view, HaploBox's read-only window beside the game's communities
-- window (Blizzard_Communities stays the game's, in the Window look). The roster follows
-- CommunitiesMemberList's guild columns, order, texts and tooltip, read from C_Club with the
-- member collection, each member and each field checked readable first: the game marks the
-- member data secret in chat messaging lockdown, so nothing unreadable is compared or shown.
-- Opened by HaploBox's own key, /hb guild and the minimap's Guild view button; the game's
-- key and micro button still open the communities window.
local HB = HaploBox

local W, H = 640, 470
local ROW = 18
local LEFT, TOP = 14, -74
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
local headers = {}
local rows, skipped = {}, 0
-- sort: the column clicked (nil: the game's member order), reverse: clicked twice
local state = { sort = nil, reverse = false }

local function shown() return win ~= nil and win:IsShown() end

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
	row:SetScript("OnEnter", tooltip)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- the roster as the game shows it: offline members only with Show offline, the count of
-- online (Online, Away, Busy) and all members, and how many could not be read
-- blizzard: own-guild-view
local function paint()
	if not shown() then return end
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
	if not shown() then return end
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

local function build(w)
	win = w
	count = HB.Style.Text(w, 12)
	count:SetPoint("TOPLEFT", LEFT, -38)
	unread = HB.Style.Text(w, 11, "gold")
	unread:SetPoint("LEFT", count, "RIGHT", 16, 0)
	offline = HB.UI.Toggle(w)
	offline:SetPoint("TOPRIGHT", -14, -34)
	offline:SetScript("OnClick", function(self)
		C_CVar.SetCVar("communitiesShowOffline", self:GetChecked() and "1" or "0")
		paint()
	end)
	local offlineLabel = HB.Style.Text(w, 12)
	offlineLabel:SetPoint("RIGHT", offline, "LEFT", -6, 0)
	offlineLabel:SetText(COMMUNITIES_MEMBER_LIST_SHOW_OFFLINE)
	local x = LEFT
	for k, c in ipairs(COLUMNS) do
		local h = HB.UI.Button(w, _G[c.title], c.width - 2, 20)   -- blizzard: own-guild-view
		h:SetPoint("TOPLEFT", x, TOP + 24)
		h.key = c.key
		h:SetScript("OnClick", function() clickColumn(c.key) end)
		headers[k] = h
		x = x + c.width
	end
	list = HB.UI.TreeList(w, { rowHeight = ROW, make = makeRow, fill = fill })
	list:SetPoint("TOPLEFT", LEFT, TOP)
	list:SetSize(W - LEFT - 24, H + TOP - 14)
	message = HB.Style.Text(w, 13, "gold")
	message:SetPoint("TOP", 0, TOP - 40)
	message:Hide()
end

-- blizzard: own-guild-view
local function start(part)
	part:RegisterSlash("guild", function() HB.OwnWindows.Toggle("guild") end, "- the guild view (own windows): show or hide")
	-- the game asks for the roster again when it may (CommunitiesMemberListMixin:OnEvent)
	part:RegisterEvent("GUILD_ROSTER_UPDATE", function(canRequest)
		if not shown() then return end
		if canRequest then C_GuildInfo.GuildRoster() end
		reload()
	end)
	for _, e in ipairs({ "CLUB_MEMBER_ADDED", "CLUB_MEMBER_REMOVED", "CLUB_MEMBER_UPDATED", "CLUB_MEMBERS_UPDATED",
		"CLUB_MEMBER_PRESENCE_UPDATED", "PLAYER_GUILD_UPDATE" }) do
		part:RegisterEvent(e, reload)
	end
end

HB.OwnWindows.Register({
	id = "guild", kind = "keys", settings = { "owGuild" }, title = "Guild", name = "Guild",
	posKey = "owGuildPos", size = { W, H },
	start = start, build = build,
	-- the game's roster request on opening (CommunitiesFrameMixin's roster mode)
	-- blizzard: own-guild-view
	refresh = function()
		if IsInGuild() then C_GuildInfo.GuildRoster() end
		reload()
	end,
})

function HB.Test.GuildView()
	return { list = list, count = count, unread = unread, message = message, offline = offline, headers = headers,
		state = state }
end
