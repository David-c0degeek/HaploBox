-- Follow the leader's flights, and a bar that counts a flight down.
local HB = HaploBox
local Kit = HB.Kit

local M = HB.NewModule("flights", {
	title = "Flights",
	defaults = {
		followFlights = true,  -- followers: fly to the leader's flight destination when their flight map opens
		flightBar = true,
	},
	options = {
		quests = {
			{ "followFlights", "toggle", "Fly to the leader's flight destination when my flight map opens", who = "followers" },
			{ "flightBar", "toggle", "Flight timer bar", help = "Counts a flight down with the time this character took for that route before; the first flight of a route counts up. Move it in unlock mode." },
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
			if HB.Str(name) then list[#list + 1] = { index = i, name = name, ok = kind == nil or kind == "REACHABLE", here = kind == "CURRENT" } end
		end
	end
	if #list == 0 and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and GetTaxiMapID then
		local ok, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, GetTaxiMapID())
		if ok and type(nodes) == "table" then
			local states = Enum and Enum.FlightPathState or {}
			for _, n in ipairs(nodes) do
				if HB.Str(n.name) and n.slotIndex then
					list[#list + 1] = { index = n.slotIndex, name = n.name, ok = states.Reachable == nil or n.state == states.Reachable,
						here = states.Current ~= nil and n.state == states.Current }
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

local taxiHere   -- the flight master's own node, from the open flight map

local function onTaxiMapOpened()
	wipe(taxiNames)
	taxiHere = nil
	for _, n in ipairs(taxiNodes()) do
		taxiNames[n.index] = n.name
		if n.here then taxiHere = n.name end
	end
	if pendingFlight then C_Timer.After(0.2, tryPendingFlight) end
end

local function onLeaderFlight(sender, dest)
	if not HB.db.followFlights or not HB.IsLeaderName(sender) or not HB.Str(dest) then return end
	pendingFlight, pendingFlightUntil = dest, GetTime() + PENDING_FLIGHT
	HB.debug("leader flies to " .. dest)
	tryPendingFlight()
end

-- ---------------------------------------------------------------- flight timer bar
-- A flight's time is learned per route (start and end node names) from a flight that
-- ended by itself, kept per character (the game gives no flight times). A flight cut
-- short, a death on the way or a /reload in the air teaches nothing.
local WAIT_TAXI = 10     -- seconds from the click to the flight starting
local TICK = 0.2
local BAR_COLOUR, LEARN_COLOUR, BACK = { 0.2, 0.55, 0.9 }, { 0.5, 0.5, 0.5 }, { 0, 0, 0, 0.6 }
local bar, flight
local attempt = 0   -- the newest click on a flight; an older one's wait ends

-- a saved time a bar can count down from
local function usable(v)
	v = tonumber(v)
	return v and v > 0 and v < math.huge and v or nil
end

local function routes()
	HaploBoxCharDB.flightTimes = type(HaploBoxCharDB.flightTimes) == "table" and HaploBoxCharDB.flightTimes or {}
	return HaploBoxCharDB.flightTimes
end

local function clock(s)
	s = math.max(0, math.floor(s + 0.5))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local function paintBar()
	local f = flight
	if not f then
		bar:SetShown(HB.Unlock.IsActive())
		bar.text:SetText("Flight timer")
		return
	end
	local took = GetTime() - f.start
	if f.known then
		bar:SetValue(math.max(0, f.known - took) / f.known)
		bar.text:SetText(f.to .. "  " .. clock(f.known - took))
	else
		bar:SetValue(1)
		bar.text:SetText(f.to .. "  " .. clock(took) .. " (first flight)")
	end
end

local function finish()
	local f = flight
	flight = nil
	local took = f and math.floor(GetTime() - f.start + 0.5)
	if f and HB.db.flightBar and not f.early and not UnitIsDeadOrGhost("player") and took > 0 then routes()[f.key] = took end
	bar:SetScript("OnUpdate", nil)
	paintBar()
end

local function startFlight(from, to)
	local key = from .. " > " .. to
	local known = usable(routes()[key])
	flight = { key = key, to = to, start = GetTime(), known = known }
	local c = known and BAR_COLOUR or LEARN_COLOUR
	bar:SetStatusBarColor(c[1], c[2], c[3])
	local wait = 0
	bar:SetScript("OnUpdate", function(_, elapsed)
		wait = wait + elapsed
		if wait < TICK then return end
		wait = 0
		if not HB.db.flightBar then   -- switched off on the way: gone, nothing learned
			flight = nil
			bar:SetScript("OnUpdate", nil)
		elseif not UnitOnTaxi("player") then
			finish()
			return
		end
		paintBar()
	end)
	bar:Show()
	paintBar()
end

-- after a click on a flight: the flight starts within a few seconds
local function onTakeTaxi(index)
	local from, to = taxiHere, taxiNames[index] or (TaxiNodeName and TaxiNodeName(index))
	if not (HB.db.flightBar and HB.Str(from) and HB.Str(to)) or flight then return end
	attempt = attempt + 1
	local mine, until_ = attempt, GetTime() + WAIT_TAXI
	local function check()
		if mine ~= attempt or flight or not HB.db.flightBar then return end
		if UnitOnTaxi("player") then startFlight(from, to)
		elseif GetTime() < until_ then C_Timer.After(TICK, check) end
	end
	check()
end

local function buildBar()
	bar = Kit.Bar(UIParent, BAR_COLOUR, BACK, "HaploBoxFlightBar")
	bar.posKey, bar.defaultPoint = "flightBarPos", { "TOP", 0, -120 }
	bar:SetSize(240, 16)
	bar:SetFrameStrata("MEDIUM")
	HB.Style.Border(bar, nil, "border")
	bar.text = bar:CreateFontString(nil, "OVERLAY")
	bar.text:SetPoint("CENTER")
	HB.Style.SetFont(bar.text, 11, "OUTLINE")
	bar.text:SetTextColor(1, 1, 1)
	bar:Hide()
	HB.Unlock.PlaceWindow(bar)
	HB.Unlock.Register("flightbar", {
		title = "Flight timer",
		frame = function() return bar end,
		place = function(left, top)
			HB.layout.flightBarPos = { left, top }
			HB.Unlock.PlaceWindow(bar)
		end,
		reset = function()
			HB.layout.flightBarPos = nil
			HB.Unlock.PlaceWindow(bar)
		end,
		keys = { "flightBarPos" },
		apply = function() HB.Unlock.PlaceWindow(bar) paintBar() end,
		preview = paintBar,
	})
end

function HB.Test.FlightBar() return bar end

function M:OnEnable()
	self:RegisterComm("P", function(sender, msg) onLeaderFlight(sender, msg:sub(3)) end)
	self:RegisterEvent("TAXIMAP_OPENED", onTaxiMapOpened)
	buildBar()
	self:RegisterCallback("ProfileChanged", function()
		HB.Unlock.PlaceWindow(bar)
		paintBar()
	end)
	if TaxiRequestEarlyLanding then
		hooksecurefunc("TaxiRequestEarlyLanding", function() if flight then flight.early = true end end)
	end
	if TakeTaxiNode then
		hooksecurefunc("TakeTaxiNode", function(index)
			onTakeTaxi(index)
			if not HB.IAmLeader() then return end
			local name = taxiNames[index] or (TaxiNodeName and TaxiNodeName(index))
			local field = HB.CleanField(HB.Str(name))
			if field then HB.SendGroup("P|" .. field) end
		end)
	end
end
