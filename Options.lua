-- HaploBox settings: one window (/hb options [page], or the button under Esc >
-- Options > AddOns > HaploBox) with a sidebar of pages: the core's own pages, then one
-- page per part (module) with its switch and its settings, and search over all of
-- them. Plus a quick settings popup on the team frame (/hb quick). Every view reads
-- the same lists and changes settings only through HB.SetOption, so they always show
-- the same values.
local HB = HaploBox

-- who: whom a setting affects. Settings are saved in HaploBoxDB, which WoW keeps per
-- account (every character on this WoW account shares them), and never sent to the team.
local WHO = {
	me = "",
	leader = "on the leader",
	followers = "on followers",
}

-- kinds: toggle (checkbox), cycle (button through choices), scale, text, action (button).
-- Sections with content of their own are the core's pages. The others (Team frame,
-- Follow & alerts, Gathering, Quests & travel, Whispers) only name and order the
-- settings that modules declare in HB.NewModule(id, { options = { [section id] =
-- { items } } }); a module's page shows them under those headings while it runs.
local SECTIONS = {
	{ id = "team", title = "Team & roles", team = true,
		search = { "My role: tank, healer or damage", "Leader and team", "Make this character the leader" } },
	{ id = "look", title = "Look", items = {
		{ "styleFont", "cycle", "Font", choices = { "fira", "game" }, text = { fira = "Fira Sans", game = "game font" },
			help = "HaploBox frames and, with the Tooltips part on, the game's tooltips." },
		{ "styleAccent", "cycle", "Accent colour", choices = { "teal", "class" }, text = { teal = "teal", class = "class colour" },
			help = "Headers, highlights and names. Class colour: each character's own." },
	} },
	{ id = "frame", title = "Team frame" },
	{ id = "follow", title = "Follow & alerts" },
	{ id = "nodes", title = "Gathering" },
	{ id = "group", title = "Group & loot", items = {
		{ "autoAcceptInvite", "toggle", "Accept group invites from the leader", who = "followers" },
		{ "autoLeaveWithLeader", "toggle", "Leave the group when the leader leaves", who = "followers" },
		{ "autoRoleCheck", "toggle", "Answer group finder role checks with my team role" },
		{ "autoPartyRole", "toggle", "Set my party role and group finder role from my team role" },
		{ "ammoLow", "cycle", "Ammo is low at", choices = { "100", "200", "400", "1000" },
			text = { ["100"] = "100", ["200"] = "200", ["400"] = "400", ["1000"] = "1000" }, who = "leader",
			help = "Shots left, for the leader's alert and the team frame. The count reaches the leader within about 5 seconds." },
	} },
	{ id = "quests", title = "Quests & travel" },
	{ id = "whispers", title = "Whispers" },
	{ id = "sounds", title = "Sounds", sounds = {
		{ "followOn", "Follow started (this character)" },
		{ "followOff", "Follow stopped (this character)" },
		{ "leaderAlert", "A follower stopped following", who = "leader" },
		{ "shareError", "Quest share failed" },
		{ "inviteAccept", "Invite accepted" },
		{ "whisperIn", "Forwarded whisper", who = "leader" },
		{ "bagsFull", "A character's bags are full", who = "leader" },
		{ "ammoLow", "A character's ammo is low or out", who = "leader" },
		{ "mountOn", "Passenger mount: on" },
		{ "mountOff", "Passenger mount: off" },
	} },
	{ id = "modules", title = "Parts on or off", modules = true },
	{ id = "advanced", title = "Advanced", items = {
		{ "debug", "toggle", "Debug messages in chat (ignored addon messages, failed sends)" },
	} },
}
HB.SETTINGS = SECTIONS
local sectionById = {}
for _, sec in ipairs(SECTIONS) do sectionById[sec.id] = sec end

-- a core page: a section with content of its own
local function isCorePage(sec) return sec.team or sec.sounds or sec.modules or (sec.items and #sec.items > 0) end

-- a module's settings in section order: { { sec = section, items = items }, ... }
local function moduleGroups(m)
	local out = {}
	for _, sec in ipairs(SECTIONS) do
		local items = m.options and m.options[sec.id]
		if items and #items > 0 then out[#out + 1] = { sec = sec, items = items } end
	end
	return out
end

-- every section a module names must exist
local function checkModuleSections()
	for _, m in ipairs(HB.modules) do
		for secId in pairs(m.options or {}) do
			assert(sectionById[secId], "module " .. m.id .. ": no settings section " .. tostring(secId))
		end
	end
end

-- The window's pages in sidebar order: the core's pages, then one per module. A
-- module that is not running has a page with its switch only.
function HB.SettingPages()
	local pages = {}
	for _, sec in ipairs(SECTIONS) do
		if isCorePage(sec) then pages[#pages + 1] = { id = sec.id, title = sec.title, sec = sec } end
	end
	for _, m in ipairs(HB.modules) do
		pages[#pages + 1] = { id = m.id, title = m.title or m.id, module = m, groups = m.enabled and moduleGroups(m) or {} }
	end
	return pages
end

-- the quick settings popup: display settings of the team frame on this account
local QUICK = {
	"teamView", "teamFrame", "teamLocked", "partyScale", "teamClassColors", "teamShowXP", "teamShowGold", "teamShowBags",
	"teamShowAmmo", "teamShowBuffs", "teamHealPrediction", "teamCastBars", "teamManaRule", "teamShowHots",
	"teamBuffOverview", "teamDebuffOverview",
}

-- a setting's item, its section and its module; nil for a module that is not running
local function findItem(key)
	for _, sec in ipairs(SECTIONS) do
		for _, it in ipairs(sec.items or {}) do if it[1] == key then return it, sec end end
	end
	for _, m in ipairs(HB.modules) do
		if m.enabled then
			for _, g in ipairs(moduleGroups(m)) do
				for _, it in ipairs(g.items) do if it[1] == key then return it, g.sec, m end end
			end
		end
	end
end
HB.FindSetting = findItem

local function nextChoice(it)
	local cur = HB.db[it[1]]
	for i, m in ipairs(it.choices) do
		if m == cur then return it.choices[i % #it.choices + 1] end
	end
	return it.choices[1]
end

local function whoText(who) return who and WHO[who] ~= "" and (" |cff888888(" .. WHO[who] .. ")|r") or "" end

local function themed(f, color)
	local t = f:CreateTexture(nil, "BACKGROUND")
	t:SetAllPoints()
	t:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
	return t
end

local function tooltip(owner, title, text)
	owner:SetScript("OnEnter", function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title)
		if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	owner:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- Builds one setting control inside parent at y. Returns the new y and a refresher.
local function control(parent, it, y, width)
	local key, kind, label = it[1], it[2], it[3]
	if kind == "toggle" then
		local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
		cb:SetPoint("TOPLEFT", 4, y)
		cb:SetSize(24, 24)
		local text = (type(cb.Text) == "table" and cb.Text) or (type(cb.text) == "table" and cb.text)
			or cb:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
		text:ClearAllPoints()
		text:SetPoint("LEFT", cb, "RIGHT", 2, 0)
		text:SetWidth(width - 34)
		text:SetJustifyH("LEFT")
		text:SetText(label .. whoText(it.who))
		cb:SetScript("OnClick", function(self) HB.SetOption(key, self:GetChecked() and true or false) end)
		cb.key = key
		return y - 26, function() cb:SetChecked(HB.db[key] and true or false) end, cb
	elseif kind == "cycle" then
		local l = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
		l:SetPoint("TOPLEFT", 8, y - 5)
		l:SetText(label .. ":")
		local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
		b:SetSize(96, 22)
		b:SetPoint("LEFT", l, "RIGHT", 10, 0)
		b:SetScript("OnClick", function() HB.SetOption(key, nextChoice(it)) end)
		b.key = key
		tooltip(b, label, it.help or "Click to change.")
		return y - 28, function() b:SetText(it.text[HB.db[key]] or tostring(HB.db[key])) end, b
	elseif kind == "scale" then
		local l = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
		l:SetPoint("TOPLEFT", 8, y - 5)
		l:SetText(label .. ":")
		local minus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
		minus:SetSize(24, 22)
		minus:SetPoint("LEFT", l, "RIGHT", 10, 0)
		minus:SetText("-")
		local value = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
		value:SetPoint("LEFT", minus, "RIGHT", 6, 0)
		value:SetWidth(40)
		local plus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
		plus:SetSize(24, 22)
		plus:SetPoint("LEFT", value, "RIGHT", 6, 0)
		plus:SetText("+")
		minus:SetScript("OnClick", function() HB.SetOption(key, (HB.db[key] or 1) - 0.1) end)
		plus:SetScript("OnClick", function() HB.SetOption(key, (HB.db[key] or 1) + 0.1) end)
		minus.key, plus.key = key, key
		return y - 28, function() value:SetText(string.format("%.0f%%", (HB.db[key] or 1) * 100)) end, plus, minus
	elseif kind == "text" then
		local l = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
		l:SetPoint("TOPLEFT", 8, y - 4)
		l:SetText(label .. ":")
		local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
		eb:SetSize(width - 30, 20)
		eb:SetPoint("TOPLEFT", 14, y - 20)
		eb:SetAutoFocus(false)
		local function save(self)
			HB.SetOption(key, self:GetText() or "")
			self:ClearFocus()
		end
		eb:SetScript("OnEnterPressed", save)
		eb:SetScript("OnEditFocusLost", save)
		eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		eb.key = key
		local hint = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontDisableSmall")
		hint:SetPoint("TOPLEFT", 8, y - 42)
		hint:SetWidth(width - 16)
		hint:SetJustifyH("LEFT")
		hint:SetText(it.help or "")
		return y - 70, function()
			if eb.HasFocus and eb:HasFocus() then return end
			eb:SetText(HB.db[key] or "")
			eb:SetCursorPosition(0)
		end, eb
	elseif kind == "action" then
		local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
		b:SetSize(math.min(width - 16, 190), 22)
		b:SetPoint("TOPLEFT", 8, y - 2)
		b:SetText(label)
		b:SetScript("OnClick", it.run)
		b.key = key
		return y - 30, nil, b
	end
	return y
end

-- ---------------------------------------------------------------- full settings
local views = {}  -- open views: { refresh = fn }
local controls = {}  -- key -> list of controls, for tests and focus
HB.SettingControls = controls

function HB.RefreshSettingsViews()
	for _, v in ipairs(views) do if v.shown() then v.refresh() end end
end

-- open views show whether team frame changes wait for the end of combat
local combatWatch = CreateFrame("Frame")
combatWatch:SetScript("OnEvent", function() HB.RefreshSettingsViews() end)
pcall(combatWatch.RegisterEvent, combatWatch, "PLAYER_REGEN_DISABLED")
pcall(combatWatch.RegisterEvent, combatWatch, "PLAYER_REGEN_ENABLED")

local function note(parent, y, width, text)
	local n = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontDisableSmall")
	n:SetPoint("TOPLEFT", 8, y)
	n:SetWidth(width - 16)
	n:SetJustifyH("LEFT")
	n:SetText(text)
	return y - 30
end

local function teamSection(pane, width, refreshers)
	local y = -4
	local roleLabel = pane:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
	roleLabel:SetPoint("TOPLEFT", 8, y - 5)
	roleLabel:SetText("My role:")
	local roleBtns, prev = {}, nil
	for _, r in ipairs(HB.ROLES) do
		local b = CreateFrame("Button", nil, pane, "UIPanelButtonTemplate")
		b:SetSize(70, 22)
		if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("LEFT", roleLabel, "RIGHT", 10, 0) end
		b:SetScript("OnClick", function() HB.SetMyRole(r) HB.RefreshSettingsViews() end)
		tooltip(b, "Role: " .. r, "Saved for this character and sent to the group.")
		roleBtns[r] = b
		prev = b
	end
	refreshers[#refreshers + 1] = function()
		local mine = HB.MyRole()
		for r, b in pairs(roleBtns) do b:SetText(r == mine and ("|cff33ff33" .. r:upper() .. "|r") or r) end
	end
	y = y - 32
	local leaderLabel = pane:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
	leaderLabel:SetPoint("TOPLEFT", 8, y)
	leaderLabel:SetWidth(width - 16)
	leaderLabel:SetJustifyH("LEFT")
	local teamLabel = pane:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	teamLabel:SetPoint("TOPLEFT", 8, y - 18)
	teamLabel:SetWidth(width - 16)
	teamLabel:SetJustifyH("LEFT")
	refreshers[#refreshers + 1] = function()
		local l = HB.Leader()
		leaderLabel:SetText("Leader: " .. (l and ("|cffffff00" .. l .. "|r" .. (HB.IAmLeader() and " (this character)" or "")) or "|cffff5555none|r"))
		teamLabel:SetText("Team: " .. HB.TeamSummary())
	end
	y = y - 52
	-- a team action, not a setting: kept apart and coloured
	local head = pane:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormal")
	head:SetPoint("TOPLEFT", 8, y)
	head:SetText("Team action")
	y = y - 20
	local leaderBtn = CreateFrame("Button", nil, pane, "UIPanelButtonTemplate")
	leaderBtn:SetSize(math.min(width - 16, 220), 22)
	leaderBtn:SetPoint("TOPLEFT", 8, y)
	leaderBtn:SetText("Make this character the leader")
	leaderBtn:SetScript("OnClick", function() HB.MakeMeLeader() HB.RefreshSettingsViews() end)
	tooltip(leaderBtn, "Make this character the leader",
		"Sends to the group: in a party, the group becomes the team and every character gets it. New members are confirmed in a popup first.")
	y = y - 28
	return note(pane, y, width, "Each follower accepts a new leader once in a popup (or /hb accept). The healer is the character with the healer role.")
end

-- One switch per module. A change takes effect at the next /reload.
local function moduleSection(pane, width, refreshers)
	local y = note(pane, -4, width, "Switch a part of HaploBox off or on. Takes effect after /reload.")
	for _, m in ipairs(HB.modules) do
		local cb = CreateFrame("CheckButton", nil, pane, "UICheckButtonTemplate")
		cb:SetPoint("TOPLEFT", 4, y)
		cb:SetSize(24, 24)
		local text = (type(cb.Text) == "table" and cb.Text) or (type(cb.text) == "table" and cb.text)
			or cb:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
		text:ClearAllPoints()
		text:SetPoint("LEFT", cb, "RIGHT", 2, 0)
		text:SetWidth(width - 34)
		text:SetJustifyH("LEFT")
		cb:SetScript("OnClick", function(self)
			HB.SetModuleOn(m.id, self:GetChecked() and true or false)
			HB.RefreshSettingsViews()
		end)
		cb.key = "module:" .. m.id
		controls[cb.key] = { cb }
		refreshers[#refreshers + 1] = function()
			local on = HB.IsModuleOn(m.id)
			cb:SetChecked(on)
			text:SetText((m.title or m.id) .. (m.default and "" or " |cff888888(off by default)|r")
				.. (on ~= m.enabled and " |cffffaa00(after /reload)|r" or ""))
		end
		y = y - 26
	end
	return y
end

local function soundSection(pane, width, sec, refreshers)
	local y = note(pane, -4, width, "A SOUNDKIT name (RAID_WARNING), a sound kit id, file:<id> or a file path. Empty = off.")
	for _, s in ipairs(sec.sounds) do
		local key, label = s[1], s[2]
		local l = pane:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
		l:SetPoint("TOPLEFT", 8, y - 4)
		l:SetWidth(math.max(120, width - 250))
		l:SetJustifyH("LEFT")
		l:SetWordWrap(false)
		l:SetText(label .. whoText(s.who))
		local test = CreateFrame("Button", nil, pane, "UIPanelButtonTemplate")
		test:SetSize(44, 20)
		test:SetPoint("TOPRIGHT", pane, "TOPRIGHT", -8, y)
		test:SetText("Test")
		test:SetScript("OnClick", function() HB.lastSound = {} HB.PlaySound(key) end)
		local eb = CreateFrame("EditBox", nil, pane, "InputBoxTemplate")
		eb:SetSize(170, 20)
		eb:SetPoint("RIGHT", test, "LEFT", -8, 0)
		eb:SetAutoFocus(false)
		local function save(self)
			HB.SetSound(key, self:GetText())
			self:ClearFocus()
		end
		eb:SetScript("OnEnterPressed", save)
		eb:SetScript("OnEditFocusLost", save)
		eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		refreshers[#refreshers + 1] = function()
			if eb:HasFocus() then return end
			local v = HB.db.sounds[key]
			eb:SetText(v and tostring(v) or "")
			eb:SetCursorPosition(0)
		end
		y = y - 26
	end
	return y
end

-- ---------------------------------------------------------------- the window
local WIN_W, WIN_H, SIDE_W, HEAD_H, ROW_H = 760, 560, 190, 58, 20
local CONTENT_W = WIN_W - SIDE_W - 50

-- old section names still open the page that holds those settings now
local ALIASES = { frame = "teamframe", follow = "alerts", config = "team" }

local win, scroll, sideRows, searchBox, results
local pages, pageById, panes, current, lastPage = nil, {}, {}, nil, "team"
local refreshers = {}  -- page id -> list of refreshers of that page

local function accentText(fs) fs:SetTextColor(HB.Style.Color("accent")) end

-- the module page: its switch, then its settings under their section headings
local function modulePage(body, page, list)
	local m = page.module
	local cb = CreateFrame("CheckButton", nil, body, "UICheckButtonTemplate")
	cb:SetPoint("TOPLEFT", 4, -4)
	cb:SetSize(24, 24)
	local text = (type(cb.Text) == "table" and cb.Text) or (type(cb.text) == "table" and cb.text)
		or cb:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
	text:ClearAllPoints()
	text:SetPoint("LEFT", cb, "RIGHT", 2, 0)
	text:SetWidth(CONTENT_W - 34)
	text:SetJustifyH("LEFT")
	cb:SetScript("OnClick", function(self)
		HB.SetModuleOn(m.id, self:GetChecked() and true or false)
		HB.RefreshSettingsViews()
	end)
	cb.key = "module:" .. m.id
	controls[cb.key] = controls[cb.key] or {}
	table.insert(controls[cb.key], cb)
	list[#list + 1] = function()
		local on = HB.IsModuleOn(m.id)
		cb:SetChecked(on)
		text:SetText("On" .. (m.default and "" or " |cff888888(off by default)|r")
			.. (on ~= m.enabled and " |cffffaa00(after /reload)|r" or ""))
	end
	local y = -32
	if not m.enabled then
		return note(body, y - 4, CONTENT_W, "Switched off. Switch it on and /reload to change its settings.")
	end
	if #page.groups == 0 then return note(body, y - 4, CONTENT_W, "Nothing to set.") end
	for _, g in ipairs(page.groups) do
		local h = body:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormal")
		h:SetPoint("TOPLEFT", 8, y - 6)
		h:SetText(g.sec.title)
		list[#list + 1] = function() accentText(h) end
		y = y - 26
		for _, it in ipairs(g.items) do
			local r, c1, c2
			y, r, c1, c2 = control(body, it, y, CONTENT_W)
			if r then list[#list + 1] = r end
			controls[it[1]] = controls[it[1]] or {}
			if c1 then table.insert(controls[it[1]], c1) end
			if c2 then table.insert(controls[it[1]], c2) end
		end
	end
	if m.id == "teamframe" then
		y = note(body, y - 4, CONTENT_W, "Team frame changes made in combat apply when combat ends. /hb quick opens these on the frame.")
	end
	return y
end

-- builds a page the first time it is shown
local function buildPage(page)
	local pane = CreateFrame("Frame", nil, scroll)
	pane:SetSize(CONTENT_W, 400)
	pane:Hide()
	local head = pane:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormalLarge")
	head:SetPoint("TOPLEFT", 8, -4)
	head:SetText(page.title)
	local list = { function() accentText(head) end }
	local body = CreateFrame("Frame", nil, pane)
	body:SetPoint("TOPLEFT", 0, -30)
	body:SetPoint("RIGHT", pane, "RIGHT")
	body:SetHeight(1)
	local y
	if page.module then
		y = modulePage(body, page, list)
	elseif page.sec.team then
		y = teamSection(body, CONTENT_W, list)
	elseif page.sec.sounds then
		y = soundSection(body, CONTENT_W, page.sec, list)
	elseif page.sec.modules then
		y = moduleSection(body, CONTENT_W, list)
	else
		y = -4
		for _, it in ipairs(page.sec.items) do
			local r, c1, c2
			y, r, c1, c2 = control(body, it, y, CONTENT_W)
			if r then list[#list + 1] = r end
			controls[it[1]] = controls[it[1]] or {}
			if c1 then table.insert(controls[it[1]], c1) end
			if c2 then table.insert(controls[it[1]], c2) end
		end
	end
	pane:SetHeight(-y + 40)
	panes[page.id], refreshers[page.id] = pane, list
	return pane
end

local function refreshSide()
	local r, g, b = HB.Style.Color("accent")
	for id, row in pairs(sideRows) do
		row.bg:SetColorTexture(r, g, b, id == current and 0.35 or 0)
		local m = pageById[id].module
		if m then
			local on = HB.IsModuleOn(m.id)
			local mark = on ~= m.enabled and " |cffffaa00*|r" or ""
			row.label:SetText((on and "" or "|cff777777") .. pageById[id].title .. (on and "" or "|r") .. mark)
		end
	end
end

local function refresh()
	if not win then return end
	win.status:SetText(HB.SettingsDeferred() and "|cffffaa00In combat: team frame changes wait|r" or "")
	accentText(win.title)
	refreshSide()
	for _, fn in ipairs(current and refreshers[current] or {}) do fn() end
end

local function showPage(id)
	local page = pageById[id]
	if not page then return end
	for pid, pane in pairs(panes) do if pid ~= id then pane:Hide() end end
	if results then results:Hide() end
	local pane = panes[id] or buildPage(page)
	pane:Show()
	scroll:SetScrollChild(pane)
	if scroll.SetVerticalScroll then scroll:SetVerticalScroll(0) end
	current, lastPage = id, id
	refresh()
end

-- ---------------------------------------------------------------- search
-- label, help and page title; plain text, any case
local function searchItems(query)
	local q, out = query:lower(), {}
	local function consider(page, sectionTitle, it)
		local hay = ((it[3] or "") .. " " .. (it.help or "") .. " " .. page.title .. " " .. (sectionTitle or "")):lower()
		if hay:find(q, 1, true) then out[#out + 1] = { page = page, item = it } end
	end
	for _, page in ipairs(pages or HB.SettingPages()) do
		if page.module then
			consider(page, nil, { "module:" .. page.module.id, "module", page.title .. ": on or off" })
			for _, g in ipairs(page.groups) do
				for _, it in ipairs(g.items) do consider(page, g.sec.title, it) end
			end
		elseif page.sec.items then
			for _, it in ipairs(page.sec.items) do consider(page, nil, it) end
		elseif page.sec.sounds then
			for _, s in ipairs(page.sec.sounds) do consider(page, nil, { "sound:" .. s[1], "sound", s[2] }) end
		elseif page.sec.search then
			for i, label in ipairs(page.sec.search) do consider(page, nil, { page.id .. ":" .. i, "label", label }) end
		end
	end
	return out
end
HB.SearchSettings = searchItems

local function showResults(query)
	if query == "" then showPage(lastPage) return end
	if not results then
		results = CreateFrame("Frame", nil, scroll)
		results:SetSize(CONTENT_W, 400)
		results.head = results:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormalLarge")
		results.head:SetPoint("TOPLEFT", 8, -4)
		results.rows = {}
	end
	local found = searchItems(query)
	for _, pane in pairs(panes) do pane:Hide() end
	current = nil
	results.head:SetText(#found == 0 and "Nothing found" or ("Found " .. #found))
	accentText(results.head)
	for i = 1, math.max(#found, #results.rows) do
		local row = results.rows[i]
		local hit = found[i]
		if hit then
			if not row then
				row = CreateFrame("Button", nil, results)
				row:SetSize(CONTENT_W - 16, 20)
				row:SetPoint("TOPLEFT", 8, -30 - (i - 1) * 22)
				row.label = row:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
				row.label:SetPoint("LEFT", 4, 0)
				row.label:SetPoint("RIGHT", -4, 0)
				row.label:SetJustifyH("LEFT")
				row:SetScript("OnClick", function(self)
					if searchBox then searchBox:SetText("") searchBox:ClearFocus() end
					showPage(self.pageId)
				end)
				results.rows[i] = row
			end
			row.pageId = hit.page.id
			row.label:SetText(hit.item[3] .. "  |cff888888" .. hit.page.title .. "|r")
			row:Show()
		elseif row then
			row:Hide()
		end
	end
	results:SetHeight(40 + #found * 22)
	results:Show()
	scroll:SetScrollChild(results)
	refreshSide()
end
HB.ShowSettingsSearch = function(q) if win then searchBox:SetText(q) showResults(q) end end

-- ---------------------------------------------------------------- building
local function createWindow()
	pages = HB.SettingPages()
	for _, p in ipairs(pages) do pageById[p.id] = p end
	win = CreateFrame("Frame", "HaploBoxSettings", UIParent)
	win:SetSize(WIN_W, WIN_H)
	win:SetPoint("CENTER")
	win:SetFrameStrata("DIALOG")
	win:SetClampedToScreen(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:Hide()
	HB.Style.Border(win, "bg", "border")
	if UISpecialFrames then table.insert(UISpecialFrames, "HaploBoxSettings") end  -- Esc closes it

	local head = CreateFrame("Frame", nil, win)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(HEAD_H)
	head:EnableMouse(true)
	head:RegisterForDrag("LeftButton")
	head:SetScript("OnDragStart", function() win:StartMoving() end)
	head:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)
	win.title = head:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormalLarge")
	win.title:SetPoint("TOPLEFT", 16, -12)
	win.title:SetText("HaploBox")
	local sub = head:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	sub:SetPoint("TOPLEFT", win.title, "BOTTOMLEFT", 0, -4)
	sub:SetText("Saved for this WoW account, not sent to the team. Grey notes say where a setting does something.")
	win.status = head:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormalSmall")
	win.status:SetPoint("BOTTOMRIGHT", -16, 6)
	local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function() win:Hide() end)
	searchBox = CreateFrame("EditBox", "HaploBoxSettingsSearch", head, "InputBoxTemplate")
	searchBox:SetSize(180, 20)
	searchBox:SetPoint("TOPRIGHT", -40, -14)
	searchBox:SetAutoFocus(false)
	searchBox:SetScript("OnTextChanged", function(self) showResults(self:GetText() or "") end)
	searchBox:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	win.search = searchBox

	local side = CreateFrame("Frame", nil, win)
	side:SetPoint("TOPLEFT", 1, -HEAD_H)
	side:SetPoint("BOTTOMLEFT", 1, 1)
	side:SetWidth(SIDE_W)
	HB.Style.Border(side, "rowBg", "none")
	-- the page list scrolls, so any number of parts fits
	local sideScroll = CreateFrame("ScrollFrame", nil, side, "UIPanelScrollFrameTemplate")
	sideScroll:SetPoint("TOPLEFT", 0, 0)
	sideScroll:SetPoint("BOTTOMRIGHT", -22, 0)
	local list = CreateFrame("Frame", nil, sideScroll)
	list:SetWidth(SIDE_W - 22)
	sideScroll:SetScrollChild(list)
	win.sideList = list
	sideRows = {}
	local y = -6
	local function groupLabel(text)
		local l = list:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontDisableSmall")
		l:SetPoint("TOPLEFT", 10, y - 4)
		l:SetText(text)
		y = y - ROW_H
	end
	local inParts = false
	groupLabel("GENERAL")
	for _, p in ipairs(pages) do
		if p.module and not inParts then inParts = true groupLabel("PARTS") end
		local row = CreateFrame("Button", nil, list)
		row:SetSize(SIDE_W - 30, ROW_H)
		row:SetPoint("TOPLEFT", 4, y)
		row.bg = row:CreateTexture(nil, "BACKGROUND")
		row.bg:SetAllPoints()
		row.label = row:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
		row.label:SetPoint("LEFT", 8, 0)
		row.label:SetPoint("RIGHT", -4, 0)
		row.label:SetJustifyH("LEFT")
		row.label:SetWordWrap(false)  -- one line per row; a long name ends in "..." and shows whole on hover
		row.label:SetText(p.title)
		tooltip(row, p.title)
		row:SetScript("OnClick", function()
			if searchBox:GetText() ~= "" then searchBox:SetText("") end
			showPage(p.id)
		end)
		sideRows[p.id] = row
		y = y - ROW_H
	end
	list:SetHeight(-y + 6)

	scroll = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", side, "TOPRIGHT", 10, -6)
	scroll:SetPoint("BOTTOMRIGHT", -30, 10)

	views[#views + 1] = { shown = function() return win:IsShown() end, refresh = refresh }
	win:SetScript("OnShow", function() if current then refresh() end end)
end

-- the page an id opens: a page id, an old section name, or the last page
local function resolve(id)
	id = id and ALIASES[id] or id
	if id == "nodes" and not (HB.GetModule("nodes") or {}).enabled then id = "modules" end
	if id and pageById[id] then return id end
	return lastPage
end

-- Opens the window at a page (see resolve); also from /hb options [page].
function HB.OpenOptions(id)
	if not win then createWindow() end
	win:Show()
	showPage(resolve(id))
end
HB.OptionsSelect = HB.OpenOptions
HB.SettingsWindow = function() return win end
HB.SettingsPage = function() return current end
HB.SettingsSideRows = function() return sideRows end
HB.SettingsResults = function() return results end

-- The entry under Esc > Options > AddOns: a button that opens the window.
function HB.CreateOptions()
	checkModuleSections()
	local outer = CreateFrame("Frame", "HaploBoxOptions")
	outer.name = "HaploBox"
	local title = outer:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("HaploBox")
	local text = outer:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
	text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	text:SetText("HaploBox has its own settings window (also /hb options).")
	local open = CreateFrame("Button", nil, outer, "UIPanelButtonTemplate")
	open:SetSize(200, 24)
	open:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -12)
	open:SetText("Open HaploBox settings")
	open:SetScript("OnClick", function()
		if SettingsPanel and SettingsPanel.IsShown and SettingsPanel:IsShown() and HideUIPanel then HideUIPanel(SettingsPanel) end
		HB.OpenOptions()
	end)
	outer.open = open
	if Settings and Settings.RegisterCanvasLayoutCategory then
		local category = Settings.RegisterCanvasLayoutCategory(outer, outer.name)
		Settings.RegisterAddOnCategory(category)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(outer)
	end
end

-- ---------------------------------------------------------------- quick settings
local quick

local function createQuick()
	local T = HB.THEME or {}
	quick = CreateFrame("Frame", "HaploBoxQuickSettings", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	quick:SetSize(260, 10)
	quick:SetFrameStrata("DIALOG")
	quick:SetClampedToScreen(true)
	quick:EnableMouse(true)
	quick:Hide()
	themed(quick, T.footer or { 0.10, 0.11, 0.13, 0.97 })
	local edge = quick:CreateTexture(nil, "BORDER")
	edge:SetPoint("TOPLEFT") edge:SetPoint("TOPRIGHT") edge:SetHeight(1)
	quick.edge = edge
	local title = quick:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormal")
	title:SetPoint("TOPLEFT", 10, -8)
	title:SetText("Team frame")
	quick.title = title
	local scope = quick:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontDisableSmall")
	scope:SetPoint("TOPRIGHT", -10, -10)
	scope:SetText("this account only")
	local close = CreateFrame("Button", nil, quick, "UIPanelCloseButton")
	close:SetSize(20, 20)
	close:SetPoint("TOPRIGHT", 2, 2)
	close:SetScript("OnClick", function() quick:Hide() end)

	local refreshers = {}
	quick.controls = {}
	local y = -28
	for _, key in ipairs(QUICK) do
		local it = findItem(key)  -- nil while the team frame module is off
		if it then
			local r, c1, c2
			y, r, c1, c2 = control(quick, it, y, 260)
			if r then refreshers[#refreshers + 1] = r end
			quick.controls[key] = c1
			if c2 then quick.controls[key .. "-"] = c2 end
		end
	end
	quick.deferred = quick:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormalSmall")
	quick.deferred:SetPoint("TOPLEFT", 10, y - 2)
	quick.deferred:SetText("")
	y = y - 18
	local full = CreateFrame("Button", nil, quick, "UIPanelButtonTemplate")
	full:SetSize(240, 22)
	full:SetPoint("TOPLEFT", 10, y)
	full:SetText("Open full settings")
	full:SetScript("OnClick", function()
		quick:Hide()
		if HB.OpenOptions then HB.OpenOptions("frame") end
	end)
	quick.full = full
	quick:SetHeight(-y + 32)

	quick.refresh = function()
		quick.edge:SetColorTexture(HB.Style.Color("accent"))
		quick.title:SetTextColor(HB.Style.Color("accent"))
		quick.deferred:SetText(HB.SettingsDeferred() and "|cffffaa00In combat: changes apply after combat|r" or "")
		for _, r in ipairs(refreshers) do r() end
	end
	views[#views + 1] = { shown = function() return quick:IsShown() end, refresh = quick.refresh }

	if UISpecialFrames then table.insert(UISpecialFrames, "HaploBoxQuickSettings") end  -- Escape closes it
	-- A click anywhere outside closes it. Clicks on its own controls keep it open.
	quick:SetScript("OnEvent", function(self, event)
		if event == "GLOBAL_MOUSE_DOWN" and self:IsShown() and not self:IsMouseOver()
			and not (self.anchor and self.anchor.IsMouseOver and self.anchor:IsMouseOver()) then
			self:Hide()
		end
	end)
	quick:SetScript("OnShow", function(self)
		pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN")
		self.refresh()
	end)
	quick:SetScript("OnHide", function(self) pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
end

-- Opens the quick settings next to anchor (the gear, the TEAM line), or in the middle
-- of the screen. Pressing the same place again closes it.
function HB.ToggleQuickSettings(anchor)
	if not HB.GetModule("teamframe").enabled then HB.print("the team frame is switched off") return end
	if not quick then createQuick() end
	if quick:IsShown() and (anchor == nil or quick.anchor == anchor) then quick:Hide() return end
	quick.anchor = anchor
	quick:ClearAllPoints()
	if anchor then
		quick:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 6, 0)
	else
		quick:SetPoint("CENTER", UIParent, "CENTER")
	end
	quick:Show()
	quick.refresh()
end

function HB.QuickSettingsFrame() return quick end
