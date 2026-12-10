-- NPC gossip: talking to a vendor opens its goods, to a flight master the flight map,
-- to a banker the bank and to a trainer its list, at once: when that option is the only
-- one of its kind and the NPC has no quests for you. Hold Shift to see the gossip as
-- usual. Settings autoVendorGossip, autoTaxiGossip, autoBankGossip, autoTrainerGossip.
local HB = HaploBox

local M = HB.NewModule("gossip", {
	title = "NPC gossip",
	help = "Talking to a vendor opens its goods, to a flight master its flight map, to a banker the bank and to a trainer its list, at once. Hold Shift to talk instead.",
	defaults = {
		autoVendorGossip = true,  -- pick "Let me browse your goods" by itself
		autoTaxiGossip = true,    -- pick "I need a ride" by itself
		autoBankGossip = true,    -- pick "I would like to check my deposit box" by itself
		autoTrainerGossip = true, -- pick "Train me" by itself
	},
	options = {
		quests = {
			{ "autoVendorGossip", "toggle", "Open a vendor's goods without the gossip",
				help = "Only when the NPC has no quests for you and one option that sells. Hold Shift to see the gossip." },
			{ "autoTaxiGossip", "toggle", "Open a flight master's map without the gossip",
				help = "Only when the NPC has no quests for you and one flight option. Hold Shift to see the gossip." },
			{ "autoBankGossip", "toggle", "Open the bank without the gossip",
				help = "Only when the NPC has no quests for you and one bank option. Hold Shift to see the gossip." },
			{ "autoTrainerGossip", "toggle", "Open a trainer's list without the gossip",
				help = "Only when the NPC has no quests for you and one training option. Hold Shift to see the gossip." },
		},
	},
})

-- the game's gossip option icons, with the setting that picks each
local KINDS = {
	{ icon = 132060, setting = "autoVendorGossip" },   -- Interface/GossipFrame/VendorGossipIcon
	{ icon = 132057, setting = "autoTaxiGossip" },     -- Interface/GossipFrame/TaxiGossipIcon
	{ icon = 132050, setting = "autoBankGossip" },     -- Interface/GossipFrame/BankerGossipIcon
	{ icon = 132058, setting = "autoTrainerGossip" },  -- Interface/GossipFrame/TrainerGossipIcon
}

-- the only option with this icon; nil when there is none or more than one
local function only(options, icon)
	local found
	for _, o in ipairs(options) do
		if o.icon == icon and o.gossipOptionID then
			if found then return nil end   -- more than one: the player picks
			found = o
		end
	end
	return found
end

local function onGossipShow()
	if IsShiftKeyDown() then return end
	local G = C_GossipInfo
	if not (G and G.GetOptions and G.SelectOption) then return end
	-- only when the game says both counts are zero (a failed read is not known zero)
	if not (HB.Call(G.GetNumAvailableQuests) == 0 and HB.Call(G.GetNumActiveQuests) == 0) then return end
	local ok, options = pcall(G.GetOptions)
	if not ok or type(options) ~= "table" then return end
	local pick
	for _, kind in ipairs(KINDS) do
		local o = HB.db[kind.setting] and only(options, kind.icon)
		if o then
			if pick then return end   -- a vendor that also flies: the player picks
			pick = o
		end
	end
	if pick then G.SelectOption(pick.gossipOptionID) end
end

function M:OnEnable()
	self:RegisterEvent("GOSSIP_SHOW", onGossipShow)
end
