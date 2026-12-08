-- NPC gossip: talking to a vendor opens its goods, and talking to a flight master opens
-- the flight map, at once: when that option is the only one of its kind and the NPC has
-- no quests for you. Hold Shift to see the gossip as usual. Settings autoVendorGossip,
-- autoTaxiGossip.
local HB = HaploBox

local M = HB.NewModule("gossip", {
	title = "NPC gossip",
	help = "Talking to a vendor opens its goods, and to a flight master its flight map, at once. Hold Shift to talk instead.",
	defaults = {
		autoVendorGossip = true,  -- pick "Let me browse your goods" by itself
		autoTaxiGossip = true,    -- pick "I need a ride" by itself
	},
	options = {
		quests = {
			{ "autoVendorGossip", "toggle", "Open a vendor's goods without the gossip",
				help = "Only when the NPC has no quests for you and one option that sells. Hold Shift to see the gossip." },
			{ "autoTaxiGossip", "toggle", "Open a flight master's map without the gossip",
				help = "Only when the NPC has no quests for you and one flight option. Hold Shift to see the gossip." },
		},
	},
})

-- the game's gossip option icons, with the setting that picks each
local KINDS = {
	{ icon = 132060, setting = "autoVendorGossip" },   -- Interface/GossipFrame/VendorGossipIcon
	{ icon = 132057, setting = "autoTaxiGossip" },     -- Interface/GossipFrame/TaxiGossipIcon
}

-- true only when the game says the count is zero (a failed read is not known zero)
local function none(fn)
	if not fn then return false end
	local ok, n = pcall(fn)
	return ok and n == 0
end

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
	if not (none(G.GetNumAvailableQuests) and none(G.GetNumActiveQuests)) then return end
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
