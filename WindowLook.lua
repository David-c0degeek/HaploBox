-- Game windows in the HaploBox look (WindowSkin.lua), in groups, each with its own
-- switch that applies at once. A window of a load-on-demand addon is skinned when its addon
-- has loaded, never loaded by us; one that loads in combat is skinned when combat ends.
-- The quest group keeps the parchment the game prints quest text on; the quest log beside
-- the world map is part of the map window, not skinned here.
local HB = HaploBox

-- the game's art per window template (WindowSkin specs), with the window's buttons, close
-- button and scroll bars
local PANEL_ART = { "NineSlice", "Bg", "TopTileStreaks" }
local INSET = { "Inset.NineSlice", "Inset.Bg" }
local TITLE = "TitleContainer.TitleText"
-- blizzard: window-look
local QUEST = { art = PANEL_ART, extra = INSET, title = TITLE, close = "CloseButton", buttons = {
	"QuestFrameAcceptButton", "QuestFrameDeclineButton", "QuestFrameCompleteQuestButton",
	"QuestFrameGoodbyeButton", "QuestFrameCompleteButton", "QuestFrameGreetingGoodbyeButton" },
	scrollbars = { "QuestDetailScrollFrame.ScrollBar", "QuestRewardScrollFrame.ScrollBar",
		"QuestProgressScrollFrame.ScrollBar", "QuestGreetingScrollFrame.ScrollBar" } }
local GOSSIP = { art = PANEL_ART, extra = INSET, title = TITLE, close = "CloseButton",
	buttons = { "GreetingPanel.GoodbyeButton" }, scrollbars = { "GreetingPanel.ScrollBar" } }
-- a quest opened from the log: its Bg is the quest parchment (QuestFramePanelTemplate), kept
local QUEST_POPUP = { art = { "NineSlice", "TopTileStreaks" }, extra = INSET, title = TITLE, close = "CloseButton",
	buttons = { "AbandonButton", "TrackButton", "ShareButton" }, scrollbars = { "ScrollFrame.ScrollBar" } }
local LEGACY = { art = PANEL_ART, title = TITLE, close = "CloseButton" }

-- group -> its switch and its windows (frame name -> spec, and addon when load-on-demand)
-- blizzard: window-look
local GROUPS = {
	quest = { setting = "windowLookQuest", windows = {
		QuestFrame = { spec = QUEST }, GossipFrame = { spec = GOSSIP }, QuestLogPopupDetailFrame = { spec = QUEST_POPUP },
		LegacySystemFrame = { spec = LEGACY, addon = "Blizzard_LegacySystem" },
	} },
}

local M = HB.NewModule("windowlook", { title = "Window look", default = false,
	help = "Game windows in the HaploBox look, each group on its own switch.",
	defaults = { windowLookQuest = false },
	options = {
		screen = {
			{ "windowLookQuest", "toggle", "Window look: quest windows",
				help = "The quest and gossip dialogs, a quest opened from the quest log and the Legacy window. The quest log beside the world map keeps the game's look." },
		},
	},
})

local function loaded(addon) return HB.Readable(HB.Call(C_AddOns.IsAddOnLoaded, addon), "boolean") == true end  -- blizzard: window-look

local function allowed(name) return HB.db[GROUPS[name].setting] == true end

local specs = {}   -- frame name -> its spec with allowed, made once
local waiting = {} -- frame name -> true while its addon's load in combat waits for the end of combat

-- blizzard: window-look
local function skin(groupName, frameName, def)
	local frame = _G[frameName]
	if type(frame) ~= "table" then return end
	local spec = specs[frameName]
	if not spec then
		spec = setmetatable({ allowed = function() return allowed(groupName) end }, { __index = def.spec })
		specs[frameName] = spec
	end
	HB.WindowSkin.Apply(frame, spec)
end

local function skinGroup(groupName)
	for frameName, def in pairs(GROUPS[groupName].windows) do
		if not waiting[frameName] and (not def.addon or loaded(def.addon)) then skin(groupName, frameName, def) end
	end
end

local function skinAll()
	for groupName in pairs(GROUPS) do
		if allowed(groupName) then skinGroup(groupName) end
	end
end

-- a group switched: its windows in our look at once, or back in the game's
-- blizzard: window-look
local function switched(key)
	for groupName, group in pairs(GROUPS) do
		if key == group.setting then
			if allowed(groupName) then
				skinGroup(groupName)
			else
				for frameName in pairs(group.windows) do HB.WindowSkin.Remove(_G[frameName]) end
			end
		end
	end
end

-- a load-on-demand addon loaded: its windows, after combat when it loads in combat
local function addonLoaded(addon)
	for groupName, group in pairs(GROUPS) do
		for frameName, def in pairs(group.windows) do
			if def.addon == addon then
				local function now()
					waiting[frameName] = nil
					if allowed(groupName) then skin(groupName, frameName, def) end
				end
				if InCombatLockdown() then
					waiting[frameName] = true
					HB.AfterCombat("windowlook:" .. frameName, now)
				else
					now()
				end
			end
		end
	end
end

function M:OnEnable()
	skinAll()
	self:RegisterEvent("ADDON_LOADED", addonLoaded)
	self:RegisterCallback("StyleChanged", skinAll)
	self:RegisterCallback("SettingChanged", switched)
end
