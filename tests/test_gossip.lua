-- Vendor gossip: a vendor's goods open without the gossip when that is the only
-- choice that sells and the NPC has no quests.

local function npc(options, available, active)
	W.gossipPicked = nil
	C_GossipInfo = {
		GetOptions = function() return options end,
		GetNumAvailableQuests = function() return available or 0 end,
		GetNumActiveQuests = function() return active or 0 end,
		SelectOption = function(id) W.gossipPicked = id end,
	}
end
local VENDOR = { name = "Let me browse your goods.", icon = 132060, gossipOptionID = 7 }
local INN = { name = "Make this inn your home.", icon = 132052, gossipOptionID = 8 }

test("a vendor's goods open by themselves; Shift, quests, two vendor options or the setting stop it", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	npc({ INN, VENDOR })
	fire("GOSSIP_SHOW")
	eq(W.gossipPicked, 7, "the vendor option")
	npc({ INN, VENDOR }, 1)
	fire("GOSSIP_SHOW")
	eq(W.gossipPicked, nil, "a quest to pick up: the gossip stays")
	npc({ INN, VENDOR }, 0, 1)
	fire("GOSSIP_SHOW")
	eq(W.gossipPicked, nil, "a quest to hand in: the gossip stays")
	npc({ VENDOR, { name = "Other wares", icon = 132060, gossipOptionID = 9 } })
	fire("GOSSIP_SHOW")
	eq(W.gossipPicked, nil, "two that sell: the player picks")
	npc({ VENDOR })
	C_GossipInfo.GetNumAvailableQuests = function() error("not now") end
	fire("GOSSIP_SHOW")
	eq(W.gossipPicked, nil, "the quest count cannot be read: the gossip stays")
	npc({ INN })
	fire("GOSSIP_SHOW")
	eq(W.gossipPicked, nil, "no vendor: nothing")
	npc({ VENDOR })
	W.shift = true
	fire("GOSSIP_SHOW")
	W.shift = nil
	eq(W.gossipPicked, nil, "Shift held: the gossip")
	HB.SetOption("autoVendorGossip", false)
	fire("GOSSIP_SHOW")
	eq(W.gossipPicked, nil, "off: the gossip")
	C_GossipInfo = nil
end)
