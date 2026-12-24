-- HaploBox settings: one window (/hb options [page], or the button under Esc >
-- Options > AddOns > HaploBox) with a sidebar of pages: the core's own pages, then one
-- page per part (module) with its switch and its settings, and search over all of
-- them. Plus a quick settings popup on the team frame (/hb quick). Every view reads
-- the same lists and changes settings only through HB.SetOption, so they always show
-- the same values.
local HB = HaploBox
local OpenUnlockFromSettings  -- defined further down, called earlier

-- who: whom a setting affects. Settings live in the profile this character uses
-- (Profiles.lua; saved in HaploBoxDB per WoW account) and are never sent to the team
-- except as a profile the player sends.
local WHO = {
	me = "",
	leader = "on the leader",
	followers = "on followers",
}

-- kinds: toggle (checkbox), cycle (a dropdown of choices), scale, text, action (button),
-- custom (a builder function draws the control).
-- Sections with content of their own are the core's pages. An ownPage section is a page
-- of the settings one part declares for it, shown while that part runs. The others (Team frame,
-- Follow & alerts, Gathering, Quests & travel, Whispers) only name and order the
-- settings that modules declare in HB.NewModule(id, { options = { [section id] =
-- { items } } }); a module's page shows them under those headings while it runs.
local SECTIONS = {
	{ id = "team", title = "Team & roles", shortTitle = "Leader & roles", team = true,
		search = { { "team:role", "My role: tank, healer or damage" }, { "team:leader", "Leader and team" },
			{ "team:makeleader", "Make this character the leader" } } },
	{ id = "profiles", title = "Profiles", shortTitle = "Manage profiles", profiles = true,
		search = { { "profile:pick", "Profile in use on this character" }, { "profile:roles", "Profile by role: main view, tank, healer, damage" },
			{ "profile:view", "Main view or Follower view" }, { "profile:manage", "New, rename, delete, reset or copy a profile" },
			{ "profile:string", "Export or import a profile string" } } },
	{ id = "look", title = "Look", items = {
		{ "styleFont", "cycle", "Font", choices = { "fira", "liberation", "atkinson", "arialn", "morpheus", "skurri", "game" },
			text = { fira = "Fira Sans", liberation = "Liberation Sans (like Arial)", atkinson = "Atkinson Hyperlegible",
				arialn = "Arial Narrow (game)", morpheus = "Morpheus (game)", skurri = "Skurri (game)", game = "game font" },
			help = "HaploBox frames and, with the Tooltips part on, the game's tooltips. Liberation Sans has Arial's full-width letter shapes and widths; Atkinson Hyperlegible is made for low vision." },
		{ "styleAccent", "cycle", "Accent colour", choices = { "teal", "class" }, text = { teal = "teal", class = "class colour" },
			help = "Headers, highlights and names. Class colour: each character's own." },
		{ "unlock", "action", "Move frames (unlock mode)", run = function() OpenUnlockFromSettings() end,
			help = "Move and resize HaploBox frames on screen. Also /hb unlock or a key binding." },
		{ "stateSample", "custom", "Control states (sample)", build = function(...) return HB.UI.StateSample(...) end },
	} },
	{ id = "frame", title = "Team frame" },
	{ id = "buffwatch", title = "Buff watch", ownPage = true },
	{ id = "unitframes", title = "Unit frames" },
	{ id = "actionbars", title = "Action bars" },
	{ id = "screen", title = "Minimap & screen" },
	{ id = "chat", title = "Chat" },
	{ id = "combat", title = "Combat" },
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
	{ id = "give", title = "Amounts to give" },
	{ id = "bags", title = "Bags" },
	{ id = "vendor", title = "Vendor & trainer" },
	{ id = "system", title = "Interface & camera" },
	{ id = "quests", title = "Quests & travel" },
	{ id = "town", title = "Town services" },
	{ id = "trainers", title = "Profession trainers" },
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
		{ "suppliesLow", "A character's water or food is low or out", who = "leader" },
		{ "petAlert", "A character's pet is hungry, unhappy, dead or missing", who = "leader" },
		{ "hazardSelf", "I stand in something harmful (file path or file:<id>)" },
		{ "hazardFollower", "A team follower stands in something harmful (file path or file:<id>)", who = "leader" },
		{ "aggroPulled", "A team member pulled aggro from the tank", who = "leader" },
		{ "enemyKos", "A kill-on-sight enemy player is seen (Enemy players part)" },
		{ "interactGlow", "An object starts to glow (Interact glow part)" },
		{ "mountOn", "Passenger mount: on" },
		{ "mountOff", "Passenger mount: off" },
	} },
	{ id = "modules", title = "Parts on or off", modules = true },
	{ id = "advanced", title = "Advanced", shortTitle = "General", items = {
		{ "debug", "toggle", "Debug messages in chat (ignored addon messages, failed sends)" },
		{ "questFacts", "cycle", "Quest facts from", choices = { "questie", "haplobox" },
			text = { questie = "QuestieDB", haplobox = "HaploBox's own (testing)" },
			help = "Where the guide, quest pins and quest automation read quests, NPCs and places. HaploBox's own facts come from players' recordings: class limits and quest gates are not known yet, so quests are shown with that doubt and none is taken for you automatically. /hb questfacts switches too." },
	} },
}
for _, section in ipairs(SECTIONS) do HB.RegisterChoices(section.items) end   -- their allowed values
local categories = {
	{ title = "Appearance", "look", "system" },
	{ title = "Frames & bars", "unitframes", "actionbars" },
	{ title = "Combat", "combat" },
	{ title = "Bags & loot", "bags", "give" },
	{ title = "Towns & NPCs", "vendor", "town", "trainers" },
	{ title = "Maps & travel", "screen", "nodes" },
	{ title = "Quests & guides", "quests" },
	{ title = "Chat & sound", "chat", "whispers", "sounds" },
	{ title = "Team & roles", "team", "group", "frame", "buffwatch", "follow" },
	{ title = "Profiles", "profiles" },
	{ title = "Advanced", "advanced" },
	{ title = "Modules", "modules" },
}
local bySection = {}
for _, group in ipairs(categories) do
	for _, id in ipairs(group) do bySection[id] = group end
end
local sectionById = {}
for _, sec in ipairs(SECTIONS) do sectionById[sec.id] = sec end

-- a core page: a section with content of its own
local function isCorePage(sec) return sec.team or sec.profiles or sec.sounds or sec.modules or (sec.items and #sec.items > 0) end

-- a module's settings in section order: { { sec = section, items = items }, ... }; those of an
-- ownPage section too, which its own page shows
local function moduleGroups(m)
	local out = {}
	for _, sec in ipairs(SECTIONS) do
		local items = m.options and m.options[sec.id]
		if items and #items > 0 then out[#out + 1] = { sec = sec, items = items } end
	end
	return out
end

-- A module keeps its place even when disabled. Its first section in display
-- order supplies the home unless the module specifies a different one.
local function homeSection(m)
	if m.home then return m.home end
	for _, sec in ipairs(SECTIONS) do
		if m.options and m.options[sec.id] then return sec.id end
	end
end

-- every section a module names must exist
local function checkModuleSections()
	for _, m in ipairs(HB.modules) do
		for secId in pairs(m.options or {}) do
			assert(sectionById[secId], "module " .. m.id .. ": no settings section " .. tostring(secId))
		end
		local home = homeSection(m)
		assert(sectionById[home] and bySection[home], "module " .. m.id .. ": no settings category for " .. tostring(home))
	end
end

-- the parts by title, for the sidebar and the parts list; HB.modules keeps load order
local function partsByTitle()
	local list = {}
	for i, m in ipairs(HB.modules) do list[i] = m end
	table.sort(list, function(a, b) return (a.title or a.id):lower() < (b.title or b.id):lower() end)
	return list
end

-- The window's pages in sidebar order: the core's pages, then one per module by
-- title. A module that is not running has a page with its switch only.
local function settingPages()
	local pages = {}
	for _, sec in ipairs(SECTIONS) do
		if isCorePage(sec) then pages[#pages + 1] = { id = sec.id, title = sec.title, sec = sec } end
		if sec.ownPage then
			for _, m in ipairs(HB.modules) do
				if m.options and m.options[sec.id] then
					pages[#pages + 1] = { id = sec.id, title = sec.title, sec = sec, owner = m,
						items = m.enabled and m.options[sec.id] or nil }
				end
			end
		end
	end
	for _, m in ipairs(partsByTitle()) do
		local groups = {}
		for _, g in ipairs(m.enabled and moduleGroups(m) or {}) do
			if not g.sec.ownPage then groups[#groups + 1] = g end
		end
		pages[#pages + 1] = { id = m.id, title = m.title or m.id, module = m, groups = groups }
	end
	for _, page in ipairs(pages) do
		page.shortTitle = (page.module or page.sec).shortTitle or page.title:gsub(" %(.+%)$", "")
	end
	return pages
end

-- the quick settings popup: display settings of the team frame on this account
local QUICK = {
	"teamFrameView", "teamFrame", "partyScale", "teamClassColors", "teamShowXP", "teamShowGold", "teamShowBags",
	"teamShowAmmo", "teamShowBuffs", "teamShowFollow", "teamShowFocus", "teamShowHealthText", "teamShowPower",
	"teamShowPartyLead", "teamHealPrediction", "teamCastBars", "teamShowHots",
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
HB.Test.FindSetting = findItem

local UI = HB.UI

local function whoText(who) return who and WHO[who] ~= "" and (" |cff888888(" .. WHO[who] .. ")|r") or "" end

local function showTooltip(owner, title, text)
	if not GameTooltip then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(title)
	if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
	GameTooltip:Show()
end

-- adds a tooltip; a widget's own hover look (UI.Button) stays
local function tooltip(owner, title, text)
	local set = owner:GetScript("OnEnter") and owner.HookScript or owner.SetScript
	set(owner, "OnEnter", function(self) showTooltip(self, title, text) end)
	set(owner, "OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- Where a search result leads: the rows of key on a page's body run from y down to
-- bottom, less the gap under them.
local function setTarget(body, key, y, bottom)
	body.targets[key] = { top = -y, height = y - bottom - 2 }
end

-- A setting's row: the label on the left (one line, whole in the tooltip with the
-- help), the control on the right (ctrlW wide), a faint highlight under the mouse.
local function settingRow(parent, y, width, h, ctrlW)
	local row = CreateFrame("Frame", nil, parent)
	row:SetPoint("TOPLEFT", 0, y)
	row:SetSize(width, h)
	row:EnableMouse(true)
	row.hl = row:CreateTexture(nil, "BACKGROUND")
	row.hl:SetAllPoints()
	row.hl:SetColorTexture(1, 1, 1, 0)
	row.label = row:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
	row.label:SetPoint("LEFT", 8, 0)
	row.label:SetPoint("RIGHT", row, "RIGHT", -(ctrlW + 16), 0)
	row.label:SetJustifyH("LEFT")
	row.label:SetWordWrap(false)
	row:SetScript("OnEnter", function(self)
		self.hl:SetColorTexture(1, 1, 1, 0.04)
		if self.tip then showTooltip(self, self.tip, self.help) end
	end)
	row:SetScript("OnLeave", function(self)
		self.hl:SetColorTexture(1, 1, 1, 0)
		if GameTooltip then GameTooltip:Hide() end
	end)
	return row
end

-- Builds one setting control inside parent at y. Returns the new y, a refresher and
-- the control(s).
local function control(parent, it, y, width)
	local key, kind, label = it[1], it[2], it[3]
	if kind == "toggle" then
		local row = settingRow(parent, y, width, 26, 34)
		row.label:SetText(label .. whoText(it.who))
		row.tip, row.help = label, it.help
		local t = UI.Toggle(row)
		t:SetPoint("RIGHT", -8, 0)
		t:SetScript("OnClick", function(self) HB.SetOption(key, self:GetChecked() and true or false) end)
		t.key = key
		return y - 28, function() t:SetChecked(HB.Option(key) and true or false) end, t
	elseif kind == "cycle" then
		local row = settingRow(parent, y, width, 26, 130)
		row.label:SetText(label .. whoText(it.who))
		row.tip, row.help = label, it.help
		local d = UI.Dropdown(row, 130, it.choices, it.text, function(v) HB.SetOption(key, v) end)
		d:SetPoint("RIGHT", -8, 0)
		d.key = key
		return y - 28, function() d:SetValue(HB.Option(key)) end, d
	elseif kind == "scale" then
		local row = settingRow(parent, y, width, 26, 100)
		row.label:SetText(label .. whoText(it.who))
		row.tip, row.help = label, it.help
		local plus = UI.Button(row, "+", 22)
		plus:SetPoint("RIGHT", -8, 0)
		local value = row:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
		value:SetPoint("RIGHT", plus, "LEFT", -4, 0)
		value:SetWidth(48)
		local minus = UI.Button(row, "-", 22)
		minus:SetPoint("RIGHT", value, "LEFT", -4, 0)
		minus:SetScript("OnClick", function() HB.SetOption(key, (HB.Option(key) or 1) - 0.1) end)
		plus:SetScript("OnClick", function() HB.SetOption(key, (HB.Option(key) or 1) + 0.1) end)
		minus.key, plus.key = key, key
		return y - 28, function() value:SetText(string.format("%.0f%%", (HB.Option(key) or 1) * 100)) end, plus, minus
	elseif kind == "slider" then
		local row = settingRow(parent, y, width, 26, 190)
		row.label:SetText(label .. whoText(it.who))
		row.tip, row.help = label, it.help
		local value = row:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
		value:SetPoint("RIGHT", -8, 0)
		value:SetWidth(48)
		value:SetJustifyH("RIGHT")
		local s = UI.Slider(row, 130, it.range[1], it.range[2], it.step, function(v) HB.SetOption(key, v) end)
		s:SetPoint("RIGHT", value, "LEFT", -6, 0)
		s.key = key
		local show = it.format or tostring
		return y - 28, function()
			local v = HB.Option(key)
			s:SetValue(v)
			value:SetText(show(v))
		end, s
	elseif kind == "text" then
		local l = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
		l:SetPoint("TOPLEFT", 8, y - 4)
		l:SetText(label .. whoText(it.who))
		local eb = UI.Input(parent, width - 16)
		eb:SetPoint("TOPLEFT", 8, y - 22)
		-- saved once, when the box loses focus (Enter only drops the focus); hooked so
		-- the box's own focus painting stays
		eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		eb:HookScript("OnEditFocusLost", function(self) HB.SetOption(key, self:GetText() or "") end)
		eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		eb.key = key
		local hint = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontDisableSmall")
		hint:SetPoint("TOPLEFT", 8, y - 46)
		hint:SetWidth(width - 16)
		hint:SetJustifyH("LEFT")
		hint:SetText(it.help or "")
		return y - 72, function()
			if eb.HasFocus and eb:HasFocus() then return end
			eb:SetText(HB.Option(key) or "")
			eb:SetCursorPosition(0)
			eb:Paint()
		end, eb
	elseif kind == "custom" then
		-- a part's own block of controls: it.build(parent, y, width) returns y, refresh, controls
		return it.build(parent, y, width)
	elseif kind == "action" then
		local b = UI.Button(parent, label, math.min(width - 16, 200))
		b:SetPoint("TOPLEFT", 8, y - 2)
		b:SetScript("OnClick", it.run)
		b.key = key
		return y - 30, nil, b
	end
	return y
end

-- ---------------------------------------------------------------- full settings
local views = {}  -- open views: { refresh = fn }
local controls = {}  -- key -> list of controls, for tests and focus
HB.Test.SettingControls = controls

function HB.RefreshSettingsViews()
	for _, v in ipairs(views) do if v.shown() then v.refresh() end end
end

-- open views show whether team frame changes wait for the end of combat
local combatWatch = CreateFrame("Frame")
local refreshQueued = false
-- one redraw for a burst of events (roster, connection, names, profile checks)
function HB.RefreshSettingsViewsSoon()
	if refreshQueued then return end
	refreshQueued = true
	C_Timer.After(0.2, function()
		refreshQueued = false
		HB.RefreshSettingsViews()
	end)
end
combatWatch:SetScript("OnEvent", function(_, event, unit)
	if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then HB.RefreshSettingsViews() return end
	if event == "UNIT_NAME_UPDATE" and (unit == "player" or not HB.IsGroupUnit(unit)) then
		return   -- names of group members only (the team list), not every nameplate
	end
	HB.RefreshSettingsViewsSoon()
end)
pcall(combatWatch.RegisterEvent, combatWatch, "PLAYER_REGEN_DISABLED")
pcall(combatWatch.RegisterEvent, combatWatch, "PLAYER_REGEN_ENABLED")
-- and the team list who is in the group and online
pcall(combatWatch.RegisterEvent, combatWatch, "GROUP_ROSTER_UPDATE")
pcall(combatWatch.RegisterEvent, combatWatch, "UNIT_CONNECTION")
pcall(combatWatch.RegisterEvent, combatWatch, "UNIT_NAME_UPDATE")

local function note(parent, y, width, text)
	local n = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontDisableSmall")
	n:SetPoint("TOPLEFT", 8, y)
	n:SetWidth(width - 16)
	n:SetJustifyH("LEFT")
	n:SetText(text)
	return y - 30
end

-- A button that asks for a second click before it acts. target() names what it acts
-- on; when that changed between the clicks (another profile came into use), the
-- second click asks again instead of acting on the new one.
local function sureButton(parent, text, w, target, run)
	local b = UI.Button(parent, text, w)
	local function disarm(self)
		self.armedFor = nil
		self:SetText(text)
	end
	b:SetScript("OnClick", function(self)
		local now = target()
		if self.armedFor ~= now then
			self.armedFor = now
			self:SetText("Sure? Click again")
			return
		end
		disarm(self)
		run()
	end)
	b:HookScript("OnLeave", disarm)
	b:HookScript("OnHide", disarm)
	return b
end

-- The team list: every member in team order with class colour, leader, role and where
-- they are; the leader also orders, removes, adds group members and sends the list.
local TEAM_STATE_TEXT = { here = "here", offline = "|cffff5555offline|r", away = "|cff888888not in the group|r" }
-- the name without its realm, unless another name shown has the same one
local function classText(n, clash)
	local text = clash[HB.ShortName(n):lower()] and tostring(n) or HB.ShortName(n)
	return HB.Style.ClassText(HB.ClassOf(n), text)
end
local function editTeam(op, name)
	local ok, why = HB.EditTeam(op, name)
	if not ok then HB.print("team: " .. why) end
	HB.RefreshSettingsViews()
end

local function teamList(pane, y, width, refreshers)
	local view = { rows = {}, extra = {} }
	HB.Test.TeamListView = view
	local top = y
	local function row(list, i, add)
		local r = list[i]
		if r then return r end
		r = CreateFrame("Frame", nil, pane)
		r:SetSize(width - 16, 22)
		r.name = r:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
		r.name:SetPoint("LEFT", 0, 0)
		r.name:SetWidth(140)
		r.name:SetJustifyH("LEFT")
		r.info = r:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
		r.info:SetPoint("LEFT", 146, 0)
		r.info:SetWidth(200)
		r.info:SetJustifyH("LEFT")
		local function target() return r.forName end
		if add then
			r.add = sureButton(r, "Add", 70, target, function() editTeam("add", r.forName) end)
			r.add:SetPoint("RIGHT", 0, 0)
			tooltip(r.add, "Add to the team", "Only your own characters. Then press Send.")
		else
			r.remove = sureButton(r, "Remove", 70, target, function() editTeam("remove", r.forName) end)
			r.remove:SetPoint("RIGHT", 0, 0)
			tooltip(r.remove, "Remove from the team", "That character is not told: it keeps its old team until it gets a new one. Then press Send.")
			r.down = UI.Button(r, "v", 24)
			r.down:SetPoint("RIGHT", r.remove, "LEFT", -4, 0)
			r.down:SetScript("OnClick", function() editTeam("down", r.forName) end)
			tooltip(r.down, "Move down", "The team frame shows the team in this order.")
			r.up = UI.Button(r, "^", 24)
			r.up:SetPoint("RIGHT", r.down, "LEFT", -4, 0)
			r.up:SetScript("OnClick", function() editTeam("up", r.forName) end)
			tooltip(r.up, "Move up", "The team frame shows the team in this order.")
		end
		list[i] = r
		return r
	end
	local unsent = pane:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	unsent:SetJustifyH("LEFT")
	unsent:SetWidth(width - 120)
	local sendBtn = UI.Button(pane, "Send", 90)
	sendBtn:SetScript("OnClick", function() HB.SendTeamList() HB.RefreshSettingsViews() end)
	tooltip(sendBtn, "Send this list to the team",
		"Only the characters on the list get it (in a raid by whisper). Unlike Make this character the leader, the group does not become the team.")
	view.send, view.unsent = sendBtn, unsent
	local outsideHead = pane:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
	outsideHead:SetText("In the group, not in the team")
	refreshers[#refreshers + 1] = function()
		local lead = HB.IAmLeader()
		local yy = top
		local order = HaploBoxTeam and HaploBoxTeam.order or {}
		local _, _, outsiders = HB.GroupStatus()
		outsiders = lead and outsiders or {}
		if lead and not HB.InTeamOrder(HB.UnitIdent("player")) and #order > 0 then
			table.insert(outsiders, 1, HB.UnitIdent("player"))   -- the leader is missing from its own list
		end
		local count, clash = {}, {}
		for _, list in ipairs({ order, outsiders }) do
			for _, n in ipairs(list) do
				local k = HB.ShortName(n):lower()
				count[k] = (count[k] or 0) + 1
				if count[k] > 1 then clash[k] = true end
			end
		end
		for i, n in ipairs(order) do
			local r = row(view.rows, i)
			r.forName = n
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 8, yy)
			r.name:SetText(classText(n, clash))
			r.info:SetText((HB.IsLeaderName(n) and "|cffffff00leader|r, " or "") .. (HB.RoleOf(n) or "no role")
				.. ", " .. (TEAM_STATE_TEXT[HB.TeamMemberState(n)] or ""))
			r.up:SetShown(lead)
			r.down:SetShown(lead)
			r.remove:SetShown(lead and not HB.IsLeaderName(n))
			r:Show()
			yy = yy - 24
		end
		for i = #order + 1, #view.rows do view.rows[i]:Hide() view.rows[i].forName = nil end
		if #order == 0 then
			local r = row(view.rows, 1)
			r.forName = nil
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 8, yy)
			r.name:SetText("|cff888888no team yet|r")
			r.info:SetText("")
			r.up:Hide() r.down:Hide() r.remove:Hide()
			r:Show()
			yy = yy - 24
		end
		sendBtn:ClearAllPoints()
		sendBtn:SetPoint("TOPLEFT", 8, yy - 4)
		sendBtn:SetShown(lead)
		unsent:ClearAllPoints()
		unsent:SetPoint("LEFT", sendBtn, "RIGHT", 10, 0)
		unsent:SetText(HB.TeamUnsent() and "|cffffaa00changed since it was last sent|r" or "")
		unsent:SetShown(lead)
		if lead then yy = yy - 32 end
		outsideHead:ClearAllPoints()
		outsideHead:SetPoint("TOPLEFT", 8, yy - 4)
		outsideHead:SetShown(#outsiders > 0)
		if #outsiders > 0 then yy = yy - 24 end
		for i, n in ipairs(outsiders) do
			local r = row(view.extra, i, true)
			r.forName = n
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 8, yy)
			r.name:SetText(classText(n, clash))
			r.info:SetText("")
			r:Show()
			yy = yy - 24
		end
		for i = #outsiders + 1, #view.extra do view.extra[i]:Hide() view.extra[i].forName = nil end
		local holder = pane:GetParent()
		if holder and holder.SetHeight then holder:SetHeight(-yy + 70) end
	end
	return y
end

local function teamSection(pane, width, refreshers)
	local y = -4
	setTarget(pane, "team:role", y, y - 28)
	local roleLabel = pane:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
	roleLabel:SetPoint("TOPLEFT", 8, y - 5)
	roleLabel:SetText("My role:")
	local roleBtns, prev = {}, nil
	for _, r in ipairs(HB.ROLES) do
		local b = UI.Button(pane, r, 70)
		if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("LEFT", roleLabel, "RIGHT", 10, 0) end
		b:SetScript("OnClick", function() HB.SetMyRole(r) HB.RefreshSettingsViews() end)
		tooltip(b, "Role: " .. r, "Saved for this character and sent to the group.")
		roleBtns[r] = b
		prev = b
	end
	refreshers[#refreshers + 1] = function()
		local mine = HB.MyRole()
		for r, b in pairs(roleBtns) do
			b:SetText(r == mine and r:upper() or r)
			b.highlight = r == mine
			b:Paint()
		end
	end
	y = y - 32
	setTarget(pane, "team:leader", y, y - 36)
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
	y = UI.SectionHeader(pane, "Team action", y + 8, width)
	local leaderBtn = UI.Button(pane, "Make this character the leader", math.min(width - 16, 240))
	leaderBtn:SetPoint("TOPLEFT", 8, y)
	setTarget(pane, "team:makeleader", y, y - UI.BUTTON_H - 2)
	leaderBtn:SetScript("OnClick", function() HB.MakeMeLeader() HB.RefreshSettingsViews() end)
	tooltip(leaderBtn, "Make this character the leader",
		"Sends to the group: in a party, the group becomes the team and every character gets it. New members are confirmed in a popup first.")
	y = y - 28
	y = note(pane, y, width, "Each follower accepts a new leader once in a popup (or /hb accept). The healer is the character with the healer role.")
	y = UI.SectionHeader(pane, "Team members", y, width)
	return teamList(pane, y, width, refreshers)
end

-- ---------------------------------------------------------------- profiles page
local ROLE_TEXT = {
	leader = "Main view", ["lead:tank"] = "Main view as tank", ["lead:healer"] = "Main view as healer",
	["lead:dps"] = "Main view as damage", tank = "Tank", healer = "Healer", dps = "Damage",
}
local WHY_TEXT = {
	picked = "picked for this character", ["main view"] = "Main view",
	tank = "tank role", healer = "healer role", dps = "damage role", ["no role"] = "no role set",
}
local function profileSection(pane, width, refreshers)
	local P = HB.Profiles
	local y = -4
	setTarget(pane, "profile:view", y, y - 44)
	local status = pane:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
	status:SetPoint("TOPLEFT", 8, y)
	status:SetWidth(width - 16)
	status:SetJustifyH("LEFT")
	local view = UI.Button(pane, "", 160)
	view:SetPoint("TOPLEFT", 8, y - 18)
	view:SetScript("OnClick", function() HB.ToggleMainView() HB.RefreshSettingsViews() end)
	controls["profile:view"] = { view }
	local viewText = pane:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	viewText:SetPoint("LEFT", view, "RIGHT", 8, 0)
	viewText:SetJustifyH("LEFT")
	refreshers[#refreshers + 1] = function()
		local name, why = P.Active()
		status:SetText("In use: |cffffff00" .. name .. "|r (" .. (WHY_TEXT[why] or why) .. ")"
			.. (P.Waiting() and (" |cffffaa00- another one " .. P.WaitText() .. "|r") or ""))
		local main = P.IsMainView()
		view:SetText(main and "Switch to Follower view" or "Switch to Main view")
		local pending = P.PendingView()
		viewText:SetText("This character: " .. (main and "Main view" or "Follower view")
			.. (pending ~= nil and (" |cffffaa00- " .. (pending and "Main" or "Follower") .. " view after combat|r") or ""))
	end
	y = y - 48
	local msg  -- the last action's result, made below
	local function say(ok, err)
		msg:SetText(ok and "" or ("|cffff5555" .. tostring(err) .. "|r"))
		HB.RefreshSettingsViews()
	end
	local function dropdown(key, label, help, choices, text, current, pick)
		local row = settingRow(pane, y, width, 26, 170)
		row.label:SetText(label)
		row.tip, row.help = label, help
		local d = UI.Dropdown(row, 170, choices(), text, pick)
		d:SetPoint("RIGHT", -8, 0)
		d.key = key
		controls[key] = { d }
		refreshers[#refreshers + 1] = function()
			d.choices = choices()
			d:SetValue(current())
		end
		y = y - 28
		return d
	end
	local function pickChoices()
		local out = { "auto" }
		for _, n in ipairs(P.List()) do out[#out + 1] = n end
		return out
	end

	y = UI.SectionHeader(pane, "This character", y, width)
	setTarget(pane, "profile:pick", y, y - 28)
	dropdown("profile:pick", "Profile on this character", "Automatic: the Main view's profile in the Main view, else its role's.",
		pickChoices, { auto = "automatic" }, function() return P.Picked() or "auto" end,
		function(v) say(P.Pick(v ~= "auto" and v or nil)) end)

	y = UI.SectionHeader(pane, "Profile by role", y - 4, width)
	local top = y
	for _, role in ipairs(P.ROLES) do
		if role:match("^lead:") then
			dropdown("profile:role:" .. role, ROLE_TEXT[role],
				"A character of this role uses it in the Main view. Same as Main view: the Main view profile.",
				function() local out = { false } for _, n in ipairs(P.List()) do out[#out + 1] = n end return out end,
				{ [false] = "same as Main view" }, function() return P.For(role) or false end,
				function(v) say(P.Assign(role, v or nil)) end)
		else
			dropdown("profile:role:" .. role, ROLE_TEXT[role], "Every character of the team with this role uses it, unless it has its own pick.",
				P.List, nil, function() return P.For(role) or P.DEFAULT end, function(v) say(P.Assign(role, v)) end)
		end
	end

	setTarget(pane, "profile:roles", top, y)

	y = UI.SectionHeader(pane, "The profile in use", y - 4, width)
	top = y
	local nameBox = UI.Input(pane, 200, "name for New, Rename, Import")
	nameBox:SetPoint("TOPLEFT", 8, y - 2)
	nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	controls["profile:name"] = { nameBox }
	y = y - 30
	local bw = math.floor((width - 16 - 12) / 4)
	local function place(b, i, key)
		b:SetPoint("TOPLEFT", 8 + (i - 1) * (bw + 4), y)
		controls[key] = { b }
	end
	local function typed() return nameBox:GetText() or "" end
	local new = UI.Button(pane, "New copy", bw)
	new:SetScript("OnClick", function() say(P.New(typed())) end)
	tooltip(new, "New copy", "A new profile, a copy of the one in use, named as typed above.")
	place(new, 1, "profile:new")
	local rename = UI.Button(pane, "Rename", bw)
	rename:SetScript("OnClick", function() say(P.Rename(P.Active(), typed())) end)
	place(rename, 2, "profile:rename")
	local function inUse() return (P.Active()) end
	local reset = sureButton(pane, "Reset", bw, inUse, function() say(P.Reset()) end)
	tooltip(reset, "Reset", "Settings and sounds back to the defaults (layouts and part switches stay).")
	place(reset, 3, "profile:reset")
	local delete = sureButton(pane, "Delete", bw, inUse, function() say(P.Delete(P.Active())) end)
	place(delete, 4, "profile:delete")
	y = y - 30
	local copySrc
	local copyFrom = dropdown("profile:copyfrom", "Copy settings from", "Pick a profile, then click Copy into this one.",
		P.List, nil, function() return copySrc or "" end, function(v) copySrc = v HB.RefreshSettingsViews() end)
	local copy = sureButton(pane, "Copy into this one", 200, function() return inUse() .. "\n" .. tostring(copySrc) end,
		function() say(P.CopyFrom(copySrc)) end)
	copy:SetPoint("TOPLEFT", 8, y - 2)
	controls["profile:copy"] = { copy }
	copyFrom.SetValue = function(self, v) self.value = v self:SetText(v ~= "" and v or "pick one") end
	y = y - 32
	setTarget(pane, "profile:manage", top, y)

	local share = HB.GetModule("profileshare")
	if share and share.enabled then
		y = UI.SectionHeader(pane, "Team", y - 4, width)
		local which  -- nil: the profile in use
		local function whichNow() if which and which ~= false and not P.Content(which) then which = nil end return which end
		local sendWhich = dropdown("profile:sendwhich", "Profile to send", "One profile, or all of them (not Default: each toon keeps its own).",
			function()
				local out = { false }
				for _, n in ipairs(P.List()) do if n ~= P.DEFAULT then out[#out + 1] = n end end
				return out
			end, { [false] = "all profiles" },
			function()
				local w = whichNow()
				if w == nil then local a = P.Active() return a ~= P.DEFAULT and a or false end
				return w
			end,
			function(v) which = v HB.RefreshSettingsViews() end)
		local send = UI.Button(pane, "Send to the team", 200)
		send:SetPoint("TOPLEFT", 8, y - 2)
		send:SetScript("OnClick", function() HB.SendProfilesToTeam(sendWhich.value or nil) end)
		tooltip(send, "Send to the team",
			"The picked profile (or all), and the roles that use it, to each team member in the group. Each one asks before taking them.")
		controls["profile:send"] = { send }
		local undo = UI.Button(pane, "Undo received", 140)
		undo:SetPoint("LEFT", send, "RIGHT", 6, 0)
		undo:SetScript("OnClick", function() HB.UndoReceivedProfiles() HB.RefreshSettingsViews() end)
		tooltip(undo, "Undo received", "Puts back what the last profiles taken from a team member replaced.")
		controls["profile:undo"] = { undo }
		y = y - 32
		local sendLayouts = UI.Button(pane, "Send layouts to the team", 200)
		sendLayouts:SetPoint("TOPLEFT", 8, y - 2)
		sendLayouts:SetScript("OnClick", function() HB.SendLayoutsToTeam() end)
		tooltip(sendLayouts, "Send layouts to the team",
			"Frame positions and sizes: the Main view's layout and each role's Follower view layout, to each team member in the group. Each one asks before taking them. Set them up in unlock mode (Layout picks which one you edit).")
		controls["profile:sendlayouts"] = { sendLayouts }
		local undoLayouts = UI.Button(pane, "Undo received layouts", 160)
		undoLayouts:SetPoint("LEFT", sendLayouts, "RIGHT", 6, 0)
		undoLayouts:SetScript("OnClick", function() HB.UndoReceivedLayouts() end)
		tooltip(undoLayouts, "Undo received layouts", "Puts back the layouts the last ones taken from a team member replaced (a layout changed since stays).")
		controls["profile:undolayouts"] = { undoLayouts }
		y = y - 32
	end

	y = UI.SectionHeader(pane, "Profile string", y - 4, width)
	top = y
	local box = UI.Input(pane, width - 16, "export fills this; paste one here to import")
	box:SetPoint("TOPLEFT", 8, y - 2)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	controls["profile:string"] = { box }
	y = y - 30
	local export = UI.Button(pane, "Export", bw)
	export:SetScript("OnClick", function()
		local text, err = P.Export()
		if not text then say(nil, err) return end
		box:SetText(text)
		box:SetFocus()
		box:HighlightText()
		msg:SetText("Copy it with Ctrl+C.")
	end)
	place(export, 1, "profile:export")
	local import = UI.Button(pane, "Import as new", bw)
	import:SetScript("OnClick", function() say(P.Import(box:GetText() or "", typed())) end)
	tooltip(import, "Import as new", "A new profile from the string, named as typed above. Only known settings come in; anything else is left out.")
	place(import, 2, "profile:import")
	y = y - 30
	setTarget(pane, "profile:string", top, y)
	msg = pane:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	msg:SetPoint("TOPLEFT", 8, y)
	msg:SetWidth(width - 16)
	msg:SetJustifyH("LEFT")
	controls["profile:message"] = { msg }
	y = y - 20
	return note(pane, y, width, "A profile holds every HaploBox setting and the sounds. "
		.. "The same in every profile: the part switches, frame positions and sizes (one layout for the Main view and one per role for the Follower view; edit them in unlock mode), spell macros, profile picks and roles, each character's view, the team frame view, the buff watch's switches per member and trade amounts. Not in combat.")
end

-- A part's on/off switch, with what the part does in a line under it; a change takes
-- effect at the next /reload. text: the row's label (the part's title by default).
local function moduleSwitch(parent, m, y, width, refreshers, text)
	setTarget(parent, "module:" .. m.id, y, y - 28)
	local row = settingRow(parent, y, width, 26, 34)
	row.tip, row.help = m.title or m.id, m.help
	local t = UI.Toggle(row)
	t:SetPoint("RIGHT", -8, 0)
	t:SetScript("OnClick", function(self)
		HB.SetModuleOn(m.id, self:GetChecked() and true or false)
		HB.RefreshSettingsViews()
	end)
	t.key = "module:" .. m.id
	controls[t.key] = controls[t.key] or {}
	table.insert(controls[t.key], t)
	refreshers[#refreshers + 1] = function()
		local on = HB.IsModuleOn(m.id)
		t:SetChecked(on)
		row.label:SetText((text or m.title or m.id) .. (m.default and "" or " |cff888888(off by default)|r")
			.. (on ~= m.enabled and " |cffffaa00(after /reload)|r" or ""))
	end
	-- under the row, in the row's own frame
	local about = row:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontDisableSmall")
	about:SetPoint("TOPLEFT", 8, -24)
	about:SetWidth(width - 16)
	about:SetJustifyH("LEFT")
	about:SetText(m.help)
	row.about = about
	return y - 32 - math.ceil(about:GetStringHeight() or 12)
end

-- One switch per part.
local function moduleSection(pane, width, refreshers)
	local y = note(pane, -4, width, "Switch a part of HaploBox off or on. Takes effect after /reload.")
	for _, m in ipairs(partsByTitle()) do y = moduleSwitch(pane, m, y, width, refreshers) end
	return y
end

local function soundSection(pane, width, sec, refreshers)
	local y = note(pane, -4, width, "A SOUNDKIT name (RAID_WARNING), a sound kit id, file:<id> or a file path. Empty = off.")
	for _, s in ipairs(sec.sounds) do
		local key, label = s[1], s[2]
		setTarget(pane, "sound:" .. key, y, y - 26)
		local l = pane:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
		l:SetPoint("TOPLEFT", 8, y - 4)
		l:SetWidth(math.max(120, width - 250))
		l:SetJustifyH("LEFT")
		l:SetWordWrap(false)
		l:SetText(label .. whoText(s.who))
		local test = UI.Button(pane, "Test", 44)
		test:SetPoint("TOPLEFT", width - 52, y)
		test:SetScript("OnClick", function()
			local v = HB.db.sounds[key]
			if not v or v == "" then HB.print(key .. " is off: type a sound in the box first") return end
			HB.PlaySound(key, true)
		end)
		local eb = UI.Input(pane, 170)
		eb:SetPoint("RIGHT", test, "LEFT", -8, 0)
		eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		eb:HookScript("OnEditFocusLost", function(self) HB.SetSound(key, self:GetText()) end)
		eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		refreshers[#refreshers + 1] = function()
			if eb:HasFocus() then return end
			local v = HB.db.sounds[key]
			eb:SetText(v and tostring(v) or "")
			eb:SetCursorPosition(0)
			eb:Paint()
		end
		y = y - 26
	end
	return y
end

-- ---------------------------------------------------------------- the window
local WIN_W, WIN_H, SIDE_W, HEAD_H, FOOT_H, ROW_H = 820, 580, 208, 58, 44, 24
local CONTENT_W = WIN_W - SIDE_W - 44

-- old section names still open the page that holds those settings now
local ALIASES = { frame = "teamframe", follow = "alerts", config = "team", profile = "profiles" }

local win, scroll, sideRows, searchBox, results, sideScroll, expanded
local pages, pageById, panes, current, lastPage = nil, {}, {}, nil, "team"
local refreshers = {}  -- page id -> list of refreshers of that page

-- settings items as rows from y down; their refreshers go to list
local function addItems(body, items, y, list)
	for _, it in ipairs(items) do
		local r, c1, c2
		if it.heading then y = UI.SectionHeader(body, it.heading, y, CONTENT_W) end
		local top = y
		y, r, c1, c2 = control(body, it, y, CONTENT_W)
		setTarget(body, it[1], top, y)
		if r then list[#list + 1] = r end
		controls[it[1]] = controls[it[1]] or {}
		if c1 then table.insert(controls[it[1]], c1) end
		if c2 then table.insert(controls[it[1]], c2) end
	end
	return y
end

-- the module page: its switch, then its settings under their section headings
local function modulePage(body, page, list)
	local m = page.module
	local y = moduleSwitch(body, m, -4, CONTENT_W, list, "On")
	if not m.enabled then
		return note(body, y - 4, CONTENT_W, "Switched off. Switch it on and /reload to change its settings.")
	end
	if m.id == "streamer" then
		y = UI.SectionHeader(body, "Keybindings", y, CONTENT_W)
		local values = {}
		HB.Test.StreamerBindings = values
		local function binding(command, label)
			local row = settingRow(body, y, CONTENT_W, 28, 200)
			row.label:SetText(label)
			local value = row:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
			value:SetPoint("RIGHT", -8, 0)
			values[command] = value
			list[#list + 1] = function()
				local keys = { GetBindingKey(command) }
				value:SetText(#keys > 0 and table.concat(keys, " / ") or "Unbound")
			end
			y = y - 28
		end
		binding("HAPLOBOX_STREAMER", BINDING_NAME_HAPLOBOX_STREAMER)
		binding("HAPLOBOX_STREAMER_TEAM", BINDING_NAME_HAPLOBOX_STREAMER_TEAM)
		return y
	end
	if #page.groups == 0 then return y end
	for _, g in ipairs(page.groups) do
		y = UI.SectionHeader(body, g.sec.title, y, CONTENT_W)
		y = addItems(body, g.items, y, list)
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
	local head = HB.Style.Title(pane, "Large")
	head:SetPoint("TOPLEFT", 8, -4)
	head:SetText(page.title)
	local list = {}
	local body = CreateFrame("Frame", nil, pane)
	body:SetPoint("TOPLEFT", 0, -30)
	body:SetPoint("RIGHT", pane, "RIGHT")
	body:SetHeight(1)
	body.targets = {}
	pane.body, pane.targets = body, body.targets
	local y
	if page.module then
		y = modulePage(body, page, list)
	elseif page.sec.team then
		y = teamSection(body, CONTENT_W, list)
	elseif page.sec.profiles then
		y = profileSection(body, CONTENT_W, list)
	elseif page.sec.sounds then
		y = soundSection(body, CONTENT_W, page.sec, list)
	elseif page.sec.modules then
		y = moduleSection(body, CONTENT_W, list)
	elseif page.owner then
		y = page.items and addItems(body, page.items, -4, list)
			or note(body, -4, CONTENT_W, "Part of " .. (page.owner.title or page.owner.id) .. ", which is switched off.")
	else
		y = addItems(body, page.sec.items, -4, list)
	end
	pane:SetHeight(-y + 40)
	panes[page.id], refreshers[page.id] = pane, list
	return pane
end

-- Sidebar rows: the open page has an accent bar and accent text. A part's dot is
-- accent while on, grey while off, amber while a switch waits for /reload.
local function refreshSide()
	local r, g, b = HB.Style.Color("accent")
	for _, group in ipairs(categories) do
		local button = group.button
		button.highlight = button == expanded
		button:Paint()
	end
	for id, row in pairs(sideRows) do
		local open = id == current
		row.bg:SetColorTexture(r, g, b, open and 0.12 or 0)
		row.bar:SetShown(open)
		row.bar:SetColorTexture(r, g, b, 1)
		local m = pageById[id].module
		local on = not m or HB.IsModuleOn(m.id)
		if open then row.label:SetTextColor(r, g, b)
		elseif on then row.label:SetTextColor(HB.Style.Color("text"))
		else row.label:SetTextColor(HB.Style.Color("textDim")) end
		if m then
			if on ~= m.enabled then row.dot:SetColorTexture(UI.AMBER[1], UI.AMBER[2], UI.AMBER[3], 1)
			elseif on then row.dot:SetColorTexture(r, g, b, 1)
			else row.dot:SetColorTexture(HB.Style.Color("unknown")) end
			row.dot.state = on ~= m.enabled and "reload" or (on and "on" or "off")
		end
	end
end

-- a search mark's colours: the accent, as the sidebar's open page
local function paintMark(m)
	local r, g, b = HB.Style.Color("accent")
	m:SetColorTexture(r, g, b, 0.12)
	m.bar:SetColorTexture(r, g, b, 1)
end

local function refresh()
	if not win then return end
	local pending = HB.ModulesWaitReload()
	win.status:SetText(HB.SettingsDeferred() and "|cffffaa00In combat: team frame changes wait|r"
		or pending and "|cffffaa00Parts switched on or off: reload to apply|r" or "")
	win.reload.highlight = pending
	win.reload:Paint()

	refreshSide()
	local pane = current and panes[current]
	if pane and pane.mark then paintMark(pane.mark) end   -- the accent may be another
	for _, fn in ipairs(current and refreshers[current] or {}) do fn() end
end

local function expand(category, selected)
	expanded = category
	local y, target = 6, 0
	for _, group in ipairs(categories) do
		local button = group.button
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", 4, -y)
		if category == button then target = y end
		y = y + 31
		for _, row in ipairs(group.rows) do
			local visible = category == button and #group.rows > 1
			row:SetShown(visible)
			if visible then
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", 14, -y)
				if row == selected then target = y end
				y = y + ROW_H
			end
		end
	end
	win.sideList:SetHeight(y + 6)
	local top = sideScroll:GetVerticalScroll() or 0
	local height = WIN_H - HEAD_H - 10
	sideScroll:SetVerticalScroll(math.max(0, math.min(y + 6 - height, target, math.max(top, target + 40 - height))))
	sideScroll:UpdateBar()
end

-- Marks the rows a search result led to (t: their target), in the look of the sidebar's
-- open page, or clears the mark (nil). One mark per page, so it cannot stay on other rows.
local function markTarget(pane, t)
	local m = pane.mark
	if not t then
		if m then m:Hide() m.bar:Hide() end
		return
	end
	if not m then
		m = pane.body:CreateTexture(nil, "BACKGROUND")
		m.bar = pane.body:CreateTexture(nil, "BORDER")
		m.bar:SetPoint("TOPLEFT", m)
		m.bar:SetPoint("BOTTOMLEFT", m)
		m.bar:SetWidth(2)
		pane.mark = m
	end
	paintMark(m)
	m:SetPoint("TOPLEFT", 0, -t.top)
	m:SetSize(CONTENT_W, t.height)
	m:Show()
	m.bar:Show()
end

local clearingSearch = false
local function showPage(id, key)
	local page = pageById[id]
	if not page then return end
	if searchBox:GetText() ~= "" then
		clearingSearch = true
		searchBox:SetText("")
		clearingSearch = false
	end
	UI.CloseMenus()
	for pid, pane in pairs(panes) do if pid ~= id then pane:Hide() end end
	if results then results:Hide() end
	local pane = panes[id] or buildPage(page)
	pane:Show()
	scroll:SetScrollChild(pane)
	local row = sideRows[id]
	expand(row.category, row)
	current, lastPage = id, id
	refresh()  -- before the scroll: a page's refreshers may change its height
	local t = pane.targets[key]
	markTarget(pane, t)
	scroll:SetVerticalScroll(math.min(t and t.top or 0, math.max(0, pane:GetHeight() - (WIN_H - HEAD_H - FOOT_H - 14))))
	scroll:UpdateBar()
end

-- ---------------------------------------------------------------- search
-- label, help and page title; plain text, any case. The settings whose label holds the
-- query come first, then the rest, each in page order.
local function searchItems(query)
	local q, named, mentioned = query:lower(), {}, {}
	local function consider(page, sectionTitle, it)
		local hay = table.concat({ page.id, sectionTitle or "", it[3] or "", it.help or "", page.title, page.shortTitle }, " "):lower()
		if hay:find(q, 1, true) then
			local list = (it[3] or ""):lower():find(q, 1, true) and named or mentioned
			list[#list + 1] = { page = page, item = it }
		end
	end
	for _, page in ipairs(pages or settingPages()) do
		if page.module then
			consider(page, nil, { "module:" .. page.module.id, "module", page.title .. ": on or off", help = page.module.help })
			for _, g in ipairs(page.groups) do
				local heading = ""
				for _, it in ipairs(g.items) do
					heading = it.heading or heading
					consider(page, g.sec.title .. " " .. heading, it)
				end
			end
		elseif page.owner then
			for _, it in ipairs(page.items or {}) do consider(page, nil, it) end
		elseif page.sec.items then
			for _, it in ipairs(page.sec.items) do consider(page, nil, it) end
		elseif page.sec.sounds then
			for _, s in ipairs(page.sec.sounds) do consider(page, nil, { "sound:" .. s[1], "sound", s[2] }) end
		elseif page.sec.search then
			for _, s in ipairs(page.sec.search) do consider(page, nil, { s[1], "label", s[2] }) end
		end
	end
	for _, hit in ipairs(mentioned) do named[#named + 1] = hit end
	return named
end
HB.Test.SearchSettings = searchItems

local function showResults(query)
	if clearingSearch then return end
	if query == "" then showPage(lastPage) return end
	if not results then
		results = CreateFrame("Frame", nil, scroll)
		results:SetSize(CONTENT_W, 400)
		results.head = HB.Style.Title(results, "Large")
		results.head:SetPoint("TOPLEFT", 8, -4)
		results.rows = {}
	end
	local found = searchItems(query)
	for _, pane in pairs(panes) do pane:Hide() end
	current = nil
	results.head:SetText(#found == 0 and "Nothing found" or ("Found " .. #found))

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
				row.label:SetWordWrap(false)
				row.hl = row:CreateTexture(nil, "BACKGROUND")
				row.hl:SetAllPoints()
				row.hl:SetColorTexture(1, 1, 1, 0)
				row:SetScript("OnEnter", function(self) local r, g, b = HB.Style.Color("accent") self.hl:SetColorTexture(r, g, b, 0.12) end)
				local function clear(self) self.hl:SetColorTexture(1, 1, 1, 0) end
				row:SetScript("OnLeave", clear)
				row:SetScript("OnHide", clear)  -- hidden under the pointer: no OnLeave before its next showing
				row:SetScript("OnClick", function(self)
					searchBox:ClearFocus()
					showPage(self.pageId, self.key)
				end)
				results.rows[i] = row
			end
			row.pageId, row.key = hit.page.id, hit.item[1]
			row.label:SetText(hit.item[3] .. "  |cff888888" .. hit.page.title .. "|r")
			row:Show()
		elseif row then
			row:Hide()
		end
	end
	results:SetHeight(40 + #found * 22)
	UI.CloseMenus()
	results:Show()
	scroll:SetScrollChild(results)
	scroll:SetVerticalScroll(0)
	scroll:UpdateBar()
	refreshSide()
end
HB.Test.ShowSettingsSearch = function(q) if win then searchBox:SetText(q) showResults(q) end end

-- ---------------------------------------------------------------- building
local function createWindow()
	pages = settingPages()
	for _, p in ipairs(pages) do pageById[p.id] = p end
	win = CreateFrame("Frame", "HaploBoxSettings", UIParent)
	win:SetSize(WIN_W, WIN_H)
	win:SetPoint("CENTER")
	win:SetFrameStrata("DIALOG")
	win:SetClampedToScreen(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:Hide()
	HB.Style.Border(win, "bgSolid", "border")
	if UISpecialFrames then table.insert(UISpecialFrames, "HaploBoxSettings") end  -- Esc closes it

	local head = CreateFrame("Frame", nil, win)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(HEAD_H)
	head:EnableMouse(true)
	head:RegisterForDrag("LeftButton")
	head:SetScript("OnDragStart", function() win:StartMoving() end)
	head:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)
	win.title = HB.Style.Title(head, "Large")
	win.title:SetPoint("TOPLEFT", 16, -12)
	win.title:SetText("HaploBox")
	local sub = head:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	sub:SetPoint("TOPLEFT", win.title, "BOTTOMLEFT", 0, -4)
	sub:SetText("Saved for this WoW account, not sent to the team.")
	local line = head:CreateTexture(nil, "ARTWORK")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	line:SetHeight(1)
	line:SetColorTexture(HB.Style.Color("unknown"))
	win.head = head
	-- on the header, so the header's drag area does not take its clicks
	local close = UI.CloseButton(head)
	close:SetPoint("TOPRIGHT", -12, -12)
	close:SetHitRectInsets(-2, -2, -2, -2)   -- clicks land as far out as the header's corner allows
	close:SetScript("OnClick", function() win:Hide() end)
	win.close = close
	searchBox = UI.Input(head, 200, "Search settings")
	searchBox:SetPoint("RIGHT", close, "LEFT", -12, 0)
	searchBox:HookScript("OnTextChanged", function(self) showResults(self:GetText() or "") end)
	searchBox:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	win.search = searchBox

	local side = CreateFrame("Frame", nil, win)
	side:SetPoint("TOPLEFT", 1, -HEAD_H)
	side:SetPoint("BOTTOMLEFT", 1, 1)
	side:SetWidth(SIDE_W)
	HB.Style.Border(side, "footer", "none")
	-- the page list scrolls, so any number of parts fits
	sideScroll = UI.ScrollArea(side)
	sideScroll:SetPoint("TOPLEFT", 0, -4)
	sideScroll:SetPoint("BOTTOMRIGHT", -12, 4)
	local list = CreateFrame("Frame", nil, sideScroll)
	list:SetWidth(SIDE_W - 12)
	sideScroll:SetScrollChild(list)
	win.sideList = list
	sideRows = {}
	for _, group in ipairs(categories) do
		local button = UI.Button(list, group.title, SIDE_W - 20, 28)
		button.label:SetJustifyH("LEFT")
		group.button, group.rows = button, {}
		button:SetScript("OnClick", function()
			if not current or #group.rows == 1 then
				local last = sideRows[lastPage]
				showPage(last.category == button and lastPage or group.rows[1].pageId)
			else
				expand(expanded ~= button and button or nil)
				refreshSide()
			end
		end)
	end
	for _, p in ipairs(pages) do
		local section = p.sec and p.sec.id or homeSection(p.module)
		local group = assert(bySection[section], "no settings category for " .. p.id)
		local row = CreateFrame("Button", nil, list)
		row.category, row.pageId = group.button, p.id
		table.insert(group.rows, row)
		row:SetSize(SIDE_W - 30, ROW_H)
		row.bg = row:CreateTexture(nil, "BACKGROUND")
		row.bg:SetAllPoints()
		row.bar = row:CreateTexture(nil, "ARTWORK")
		row.bar:SetPoint("TOPLEFT")
		row.bar:SetPoint("BOTTOMLEFT")
		row.bar:SetWidth(2)
		if p.module then
			row.dot = row:CreateTexture(nil, "ARTWORK")
			row.dot:SetSize(6, 6)
			row.dot:SetPoint("RIGHT", -8, 0)
		end
		row.label = row:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
		row.label:SetPoint("LEFT", 12, 0)
		row.label:SetPoint("RIGHT", p.module and -20 or -4, 0)
		row.label:SetJustifyH("LEFT")
		row.label:SetWordWrap(false)  -- one line per row; a long name ends in "..." and shows whole on hover
		row.label:SetText(p.shortTitle)
		tooltip(row, p.title)
		row:SetScript("OnClick", function() showPage(p.id) end)
		sideRows[p.id] = row
	end

	local foot = CreateFrame("Frame", nil, win)
	foot:SetPoint("BOTTOMLEFT", side, "BOTTOMRIGHT", 0, 0)
	foot:SetPoint("BOTTOMRIGHT", -1, 1)
	foot:SetHeight(FOOT_H)
	HB.Style.Border(foot, "footer", "none")
	win.reload = UI.Button(foot, "Reload UI", 120)
	win.reload:SetPoint("LEFT", 12, 0)
	win.reload:SetHitRectInsets(0, 0, -1, -1)   -- a pixel more above and below takes the click
	win.reload:SetScript("OnClick", function() if ReloadUI then ReloadUI() end end)
	win.status = foot:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormalSmall")
	win.status:SetPoint("LEFT", win.reload, "RIGHT", 12, 0)

	scroll = UI.ScrollArea(win)
	scroll:SetPoint("TOPLEFT", side, "TOPRIGHT", 12, -8)
	scroll:SetPoint("BOTTOMRIGHT", -20, FOOT_H + 6)

	views[#views + 1] = { shown = function() return win:IsShown() end, refresh = refresh }
	win:SetScript("OnShow", function() if current then refresh() end end)
	win:SetScript("OnHide", function() UI.CloseMenus() end)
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

-- closes the window so the frames behind it can be moved
function OpenUnlockFromSettings()
	if HB.Unlock.Open() and win then win:Hide() end
end
HB.Test.SettingsWindow = function() return win end
HB.Test.SettingsPage = function() return current end
HB.Test.SettingsSideRows = function() return sideRows end
HB.Test.SettingsResults = function() return results end
HB.Test.SettingsPane = function() return current and panes[current] end

-- The entry under Esc > Options > AddOns: a button that opens the window.
function HB.CreateOptions()
	checkModuleSections()
	local outer = CreateFrame("Frame", "HaploBoxOptions")
	outer.name = "HaploBox"
	local title = HB.Style.Title(outer, "Large")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("HaploBox")
	local text = outer:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
	text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	text:SetText("HaploBox has its own settings window (also /hb options).")
	local open = UI.Button(outer, "Open HaploBox settings", 200)
	open:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -13)
	open:SetHitRectInsets(0, 0, -1, -1)   -- a pixel more above and below takes the click
	open:SetScript("OnClick", function()
		-- in combat the game refuses an addon's hide of a panel, so its settings stay open behind
		if SettingsPanel and SettingsPanel.IsShown and SettingsPanel:IsShown() and HideUIPanel and not InCombatLockdown() then HideUIPanel(SettingsPanel) end  -- blizzard: settings-panel
		HB.OpenOptions()
	end)
	outer.open = open
	Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(outer, outer.name))
end

-- ---------------------------------------------------------------- quick settings
local quick
local QUICK_W = 360

local function createQuick()
	quick = CreateFrame("Frame", "HaploBoxQuickSettings", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)  -- blizzard: backdrop
	quick:SetSize(QUICK_W, 10)
	quick:SetFrameStrata("DIALOG")
	quick:SetClampedToScreen(true)
	quick:EnableMouse(true)
	quick:Hide()
	HB.Style.Border(quick, "bg", "border")
	local edge = quick:CreateTexture(nil, "BORDER")
	edge:SetPoint("TOPLEFT") edge:SetPoint("TOPRIGHT") edge:SetHeight(1)
	quick.edge = edge
	local title = HB.Style.Title(quick)
	title:SetPoint("TOPLEFT", HB.Style.INSET, -HB.Style.INSET)
	title:SetText("Team frame")
	quick.title = title
	local scope = quick:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontDisableSmall")
	scope:SetPoint("TOPRIGHT", -28, -10)
	scope:SetText("this account only")
	local close = UI.CloseButton(quick)
	quick.close = close
	close:SetPoint("TOPRIGHT", -4, -4)
	close:SetScript("OnClick", function() quick:Hide() end)

	local quickRefreshers = {}
	quick.controls = {}
	local y = -28
	for _, key in ipairs(QUICK) do
		local it = findItem(key)  -- nil while the team frame module is off
		if it then
			local r, c1, c2
			y, r, c1, c2 = control(quick, it, y, QUICK_W)
			if r then quickRefreshers[#quickRefreshers + 1] = r end
			quick.controls[key] = c1
			if c2 then quick.controls[key .. "-"] = c2 end
		end
	end
	quick.deferred = quick:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontNormalSmall")
	quick.deferred:SetPoint("TOPLEFT", HB.Style.INSET, y - 2)
	quick.deferred:SetText("")
	y = y - 18
	local full = UI.Button(quick, "Open full settings", QUICK_W - 2 * HB.Style.INSET)
	full:SetPoint("TOPLEFT", HB.Style.INSET, y)
	full:SetScript("OnClick", function()
		quick:Hide()
		if HB.OpenOptions then HB.OpenOptions("frame") end
	end)
	quick.full = full
	quick:SetHeight(-y + UI.BUTTON_H + HB.Style.INSET)

	quick.refresh = function()
		quick.edge:SetColorTexture(HB.Style.Color("accent"))

		quick.deferred:SetText(HB.SettingsDeferred() and "|cffffaa00In combat: changes apply after combat|r" or "")
		for _, r in ipairs(quickRefreshers) do r() end
	end
	views[#views + 1] = { shown = function() return quick:IsShown() end, refresh = quick.refresh }

	if UISpecialFrames then table.insert(UISpecialFrames, "HaploBoxQuickSettings") end  -- Escape closes it
	quick:SetScript("OnShow", function(self) self.refresh() end)
	quick:SetScript("OnHide", function() UI.CloseMenus() end)
	-- A click anywhere outside closes it; its own controls, a dropdown list it opened
	-- and the place that opened it count as inside.
	UI.CloseOnOutsideClick(quick, function(self) return UI.OpenMenu(), self.anchor end)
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

function HB.Test.QuickSettingsFrame() return quick end
HB.Test.SettingPages = settingPages
