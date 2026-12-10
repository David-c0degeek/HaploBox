-- The game's quest, gossip and Legacy windows and the quest log in the HaploBox look
-- (WindowSkin.lua). The parchment the game prints quest text on stays: only the window
-- around it changes. The Legacy window loads when first opened; it is skinned then,
-- never loaded by us.
local HB = HaploBox

local M = HB.NewModule("questwindows", { title = "Quest window look", default = false,
	help = "The quest and gossip dialogs, the quest log and the Legacy window in the HaploBox look." })

local PANEL = { art = { "NineSlice", "Bg", "TopTileStreaks" }, extra = { "Inset.NineSlice", "Inset.Bg" },
	title = "TitleContainer.TitleText" }
-- the quest log beside the world map: only its own edge art, nothing of the map
local QUEST_LOG = { art = { "QuestsFrame.ScrollFrame.BorderFrame.Border" }, extra = {
	"QuestsFrame.ScrollFrame.BorderFrame.TopDetail", "QuestsFrame.DetailsFrame.BorderFrame.Border",
	"QuestsFrame.DetailsFrame.BorderFrame.TopDetail" } }
-- a quest opened from the log: its Bg is the quest parchment (QuestFramePanelTemplate), kept
local QUEST_POPUP = { art = { "NineSlice", "TopTileStreaks" }, extra = { "Inset.NineSlice", "Inset.Bg" },
	title = "TitleContainer.TitleText" }
local LEGACY = { art = { "NineSlice", "Bg", "TopTileStreaks" }, title = "TitleContainer.TitleText" }
-- blizzard: quest-window-skin
local WINDOWS = { QuestFrame = PANEL, GossipFrame = PANEL, QuestLogPopupDetailFrame = QUEST_POPUP,
	QuestMapFrame = QUEST_LOG, LegacySystemFrame = LEGACY }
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
