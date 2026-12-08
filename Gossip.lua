-- Vendor gossip: talking to a vendor opens its goods at once when the vendor option is
-- the only one that sells and the NPC has no quests for you. Hold Shift to see the
-- gossip as usual. Setting autoVendorGossip.
local HB = HaploBox

local M = HB.NewModule("gossip", {
	title = "Vendor gossip",
	help = "Talking to a vendor opens its goods at once. Hold Shift to talk instead.",
	defaults = {
		autoVendorGossip = true,  -- pick "Let me browse your goods" by itself
	},
	options = {
		quests = {
			{ "autoVendorGossip", "toggle", "Open a vendor's goods without the gossip",
				help = "Only when the NPC has no quests for you and one option that sells. Hold Shift to see the gossip." },
		},
	},
})

local VENDOR_ICON = 132060   -- Interface/GossipFrame/VendorGossipIcon

-- true only when the game says the count is zero (a failed read is not known zero)
local function none(fn)
	if not fn then return false end
	local ok, n = pcall(fn)
	return ok and n == 0
end

local function onGossipShow()
	if not HB.db.autoVendorGossip or IsShiftKeyDown() then return end
	local G = C_GossipInfo
	if not (G and G.GetOptions and G.SelectOption) then return end
	if not (none(G.GetNumAvailableQuests) and none(G.GetNumActiveQuests)) then return end
	local ok, options = pcall(G.GetOptions)
	if not ok or type(options) ~= "table" then return end
	local vendor
	for _, o in ipairs(options) do
		if o.icon == VENDOR_ICON and o.gossipOptionID then
			if vendor then return end   -- more than one: the player picks
			vendor = o
		end
	end
	if vendor then G.SelectOption(vendor.gossipOptionID) end
end

function M:OnEnable()
	self:RegisterEvent("GOSSIP_SHOW", onGossipShow)
end
