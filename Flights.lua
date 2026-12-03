-- Follow the leader's flights.
local HB = HaploBox

local M = HB.NewModule("flights", {
	title = "Flights",
	defaults = {
		followFlights = true,  -- followers: fly to the leader's flight destination when their flight map opens
	},
	options = {
		quests = {
			{ "followFlights", "toggle", "Fly to the leader's flight destination when my flight map opens", who = "followers" },
		},
	},
})

-- When the leader takes a flight, it sends the destination name ("P|<name>").
-- A follower flies there as soon as its own flight map is open: right away when it
-- already is, or when it opens within PENDING_FLIGHT seconds. Names are sent instead
-- of node indexes, because the index list differs per toon (known flight paths).
local PENDING_FLIGHT = 120
local pendingFlight, pendingFlightUntil
local taxiNames = {}  -- node index -> name, from the open flight map

local function taxiNodes()
	local list = {}
	if NumTaxiNodes and TaxiNodeName then
		for i = 1, NumTaxiNodes() do
			local name = TaxiNodeName(i)
			local kind = TaxiNodeGetType and TaxiNodeGetType(i)
			if HB.Str(name) then list[#list + 1] = { index = i, name = name, ok = kind == nil or kind == "REACHABLE" } end
		end
	end
	if #list == 0 and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and GetTaxiMapID then
		local ok, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, GetTaxiMapID())
		if ok and type(nodes) == "table" then
			local reachable = Enum and Enum.FlightPathState and Enum.FlightPathState.Reachable
			for _, n in ipairs(nodes) do
				if HB.Str(n.name) and n.slotIndex then
					list[#list + 1] = { index = n.slotIndex, name = n.name, ok = reachable == nil or n.state == reachable }
				end
			end
		end
	end
	return list
end

local function tryPendingFlight()
	if not pendingFlight then return end
	if GetTime() > pendingFlightUntil then pendingFlight = nil return end
	if UnitOnTaxi and UnitOnTaxi("player") then pendingFlight = nil return end
	local nodes = taxiNodes()
	if #nodes == 0 then return end  -- flight map not open yet
	local want = pendingFlight
	pendingFlight = nil
	for _, n in ipairs(nodes) do
		if n.name == want then
			if n.ok then
				HB.print("flying with the leader to |cffffff00" .. want .. "|r")
				TakeTaxiNode(n.index)
			else
				HB.print("|cffffaa00can't fly to " .. want .. ":|r not reachable from here")
			end
			return
		end
	end
	HB.print("|cffffaa00can't fly to " .. want .. ":|r flight path not known")
end

local function onTaxiMapOpened()
	wipe(taxiNames)
	for _, n in ipairs(taxiNodes()) do taxiNames[n.index] = n.name end
	if pendingFlight then C_Timer.After(0.2, tryPendingFlight) end
end

local function onLeaderFlight(sender, dest)
	if not HB.db.followFlights or not HB.IsLeaderName(sender) or not HB.Str(dest) then return end
	pendingFlight, pendingFlightUntil = dest, GetTime() + PENDING_FLIGHT
	HB.debug("leader flies to " .. dest)
	tryPendingFlight()
end

function M:OnEnable()
	self:RegisterComm("P", function(sender, msg) onLeaderFlight(sender, msg:sub(3)) end)
	self:RegisterEvent("TAXIMAP_OPENED", onTaxiMapOpened)
	if TakeTaxiNode then
		hooksecurefunc("TakeTaxiNode", function(index)
			if not HB.db or not HB.IAmLeader() then return end
			local name = taxiNames[index] or (TaxiNodeName and TaxiNodeName(index))
			local field = HB.CleanField(HB.Str(name))
			if field then HB.SendGroup("P|" .. field) end
		end)
	end
end
