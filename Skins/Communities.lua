-- The guild and communities window and the guild log. Avatars, the guild tabard, the club finder and the
-- roster rows keep the game's look.
local K = HaploBox.Skins

local BUTTONS = { "InviteButton", "GuildLogButton", "CommunitiesControlFrame.GuildControlButton",
	"CommunitiesControlFrame.GuildRecruitmentButton", "InvitationFrame.AcceptButton", "InvitationFrame.DeclineButton",
	"GuildPreferredPlaySettingsFrame.LocaleApplyButton", "GuildPreferredPlaySettingsFrame.DatacenterApplyButton",
	"GuildMemberDetailFrame.RemoveButton", "GuildMemberDetailFrame.GroupInviteButton" }
local TABS = { "ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab", "GuildPreferredPlaySettingsTab" }
local DROPDOWNS = { "GuildPreferredPlaySettingsFrame.LocaleDropdown", "GuildPreferredPlaySettingsFrame.DatacenterDropdown",
	"StreamDropdown", "CommunitiesListDropdown", "GuildMemberListDropdown", "CommunityMemberListDropdown" }
local SCROLLBARS = { "CommunitiesList.ScrollBar", "MemberList.ScrollBar", "Chat.ScrollBar",
	"GuildBenefitsFrame.Perks.ScrollBar", "GuildBenefitsFrame.Rewards.ScrollBar", "GuildDetailsFrame.News.ScrollBar" }
local ART = { "CommunitiesList", "CommunitiesList.FilligreeOverlay", "CommunitiesList.InsetFrame", "MemberList",
	"MemberList.InsetFrame", "MemberList.ColumnDisplay", "Chat.InsetFrame", "GuildBenefitsFrame", "GuildDetailsFrame",
	"GuildDetailsFrame.Info", "GuildDetailsFrame.News" }
local AREAS = { "Chat", "MemberList", "GuildDetailsFrame.Info", "GuildDetailsFrame.News" }

-- blizzard: skins-communities
K.Add("Blizzard_Communities", function()
	local f = CommunitiesFrame
	K.Panel(f)
	K.MaxMin(K.Find(f, "MaximizeMinimizeFrame"))
	K.Title(K.Find(f, "GuildPreferredPlaySettingsFrame.Title"))
	for _, path in ipairs(ART) do K.Strip(K.Find(f, path)) end
	-- the stripped areas get our inner background. The list shares the window's frame level,
	-- so its backdrop goes on its scroll box, one level up and under the rows, inside the
	-- list's 2-pixel edge.
	K.Backdrop(K.Find(f, "CommunitiesList.ScrollBox"), "footer", -2)
	for _, path in ipairs(AREAS) do K.Backdrop(K.Find(f, path), "footer") end
	for _, path in ipairs(BUTTONS) do K.Button(K.Find(f, path)) end
	for _, path in ipairs(TABS) do K.SideTab(K.Find(f, path)) end
	for _, path in ipairs(DROPDOWNS) do K.Dropdown(K.Find(f, path)) end
	for _, path in ipairs(SCROLLBARS) do K.ScrollBar(K.Find(f, path)) end
	K.Edit(K.Find(f, "ChatEditBox"))
	K.Check(K.Find(f, "MemberList.ShowOfflineButton"))
	K.Rows(K.Find(f, "CommunitiesList.ScrollBox"), function(row)
		K.Fade(K.Find(row, "Background"))
		local selection = K.Find(row, "Selection")
		if selection then selection:SetAlpha(0.45) end
	end)
	K.Pool(K.Find(f, "MemberList.ColumnDisplay"), "LayoutColumns", "columnHeaders", K.Button)

	-- the guild log: its title and Close button have only global names; the log's box stays
	local log = CommunitiesGuildLogFrame
	if not K.Panel(log) then return end
	K.Title(CommunitiesGuildLogFrameTitle)
	K.Button(CommunitiesGuildLogFrameCloseButton)
	K.ScrollBar(K.Find(log, "Container.ScrollFrame.ScrollBar"))
end)
