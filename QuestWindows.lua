-- The game's quest and gossip windows, a quest opened from the log and the Legacy
-- window in the HaploBox look (WindowSkin.lua). The quest log beside the world map is
-- left alone: it is part of the map window, skinned only with it. The parchment the game prints quest text on stays: only the window
-- around it changes. The Legacy window loads when first opened; it is skinned then,
-- never loaded by us.
local HB = HaploBox

local M = HB.NewModule("questwindows", { title = "Quest window look", default = false,
	help = "The quest and gossip dialogs, a quest opened from the quest log and the Legacy window in the HaploBox look. The quest log beside the world map keeps the game's look." })

local PANEL = { art = { "NineSlice", "Bg", "TopTileStreaks" }, extra = { "Inset.NineSlice", "Inset.Bg" },
	title = "TitleContainer.TitleText" }
-- a quest opened from the log: its Bg is the quest parchment (QuestFramePanelTemplate), kept
local QUEST_POPUP = { art = { "NineSlice", "TopTileStreaks" }, extra = { "Inset.NineSlice", "Inset.Bg" },
	title = "TitleContainer.TitleText" }
local LEGACY = { art = { "NineSlice", "Bg", "TopTileStreaks" }, title = "TitleContainer.TitleText" }
-- blizzard: quest-window-skin
local WINDOWS = { QuestFrame = PANEL, GossipFrame = PANEL, QuestLogPopupDetailFrame = QUEST_POPUP,
	LegacySystemFrame = LEGACY }
local LEGACY_ADDON = "Blizzard_LegacySystem"

-- blizzard: quest-window-skin
local function skin(name)
	local frame = _G[name]
	if type(frame) == "table" then HB.WindowSkin.Apply(frame, WINDOWS[name]) end
end

local function skinAll()
	for name in pairs(WINDOWS) do
		if name ~= "LegacySystemFrame" or C_AddOns.IsAddOnLoaded(LEGACY_ADDON) then skin(name) end  -- blizzard: quest-window-skin
	end
end

function M:OnEnable()
	skinAll()
	self:RegisterEvent("ADDON_LOADED", function(name)
		if name == LEGACY_ADDON then skin("LegacySystemFrame") end  -- blizzard: quest-window-skin
	end)
	self:RegisterCallback("StyleChanged", skinAll)
end
