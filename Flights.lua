-- Follow the leader's flights, and a bar that counts a flight down.
local HB = HaploBox
local Kit = HB.Kit

local M = HB.NewModule("flights", {
	home = "screen",
	title = "Flights",
	help = "Followers take the leader's flight, and a bar counts the flight down.",
	defaults = {
		followFlights = true,  -- followers: fly to the leader's flight destination when their flight map opens
		flightBar = true,
	},
	options = {
		quests = {
			{ "followFlights", "toggle", "Fly to the leader's flight destination when my flight map opens", who = "followers" },
			{ "flightBar", "toggle", "Flight timer bar", help = "Counts a flight down, with a mark for each stop on the way and the next stop below. The time is the last measured flight of that route on this account, else InFlight's measured time, else an estimate (~) from the length of the flight path. Move it in unlock mode." },
		},
	},
})

-- When the leader takes a flight, it sends the destination name ("P|<name>").
-- A follower flies there as soon as its own flight map is open: right away when it
-- already is, or when it opens within PENDING_FLIGHT seconds. Names are sent instead
-- of node indexes, because the index list differs per toon (known flight paths).
local PENDING_FLIGHT = 120
local pendingFlight, pendingFlightUntil, pendingFrom
local taxiNames = {}  -- node index -> name, from the open flight map

-- The open flight map's nodes: { index, name, ok (reachable, or the client gives no type), here
-- (the current node), kind (TaxiNodeGetType's, when the client has it) }, from the flight map's
-- node calls, else C_TaxiMap; empty while no flight map is open
-- blizzard: taxi-nodes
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

-- the checks the leader's flight passed on arrival, again before it is taken: the
-- setting may be off by then, or the leader another or out of the group
local function pendingHolds()
	return HB.db.followFlights and HB.IsLeaderName(pendingFrom) and HB.InGroup(pendingFrom) and not HB.IAmLeader()
end

local function tryPendingFlight()
	if not pendingFlight then return end
	if GetTime() > pendingFlightUntil or not pendingHolds() then pendingFlight = nil return end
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
	pendingFlight, pendingFlightUntil, pendingFrom = dest, GetTime() + PENDING_FLIGHT, sender
	HB.debug("leader flies to " .. dest)
	tryPendingFlight()
end

-- ---------------------------------------------------------------- flight timer bar
-- The game gives no flight times. A route's time is the one measured on the last
-- flight of that exact route (every stop on the way) by any character on the account,
-- else the one InFlight's users measured from its start to its end, else an estimate
-- from the length of its legs, shown with a "~" (FlightData.lua). Times are kept
-- without speed bonuses. A flight cut short, a death on the way or a /reload in the
-- air teaches nothing.
local WAIT_TAXI = 10     -- seconds from the click to the flight starting
local TICK = 0.2
local SPEED, LEG_EXTRA = 30, 2   -- yards a second along the path; seconds a leg for take-off and landing
local WIDTH, PAD, BAR_H, ROW = 260, HB.Style.INSET, 6, 16
local BAR_COLOUR, LEARN_COLOUR, BACK = { 0.25, 0.55, 0.95 }, { 0.5, 0.5, 0.5 }, { 0, 0, 0, 0.5 }
local STOP_COLOUR = { 0.65, 0.65, 0.65 }
local FREQUENT_FLIER, FREQUENT_FLIER_SPEED = 110300, 1.2   -- WoW Forever's legacy perk: flights 20% faster
local bar, flight
local attempt = 0   -- the newest click on a flight; an older one's wait ends

-- a saved time a bar can count down from
local function usable(v)
	v = tonumber(v)
	return v and v > 0 and v < math.huge and v or nil
end

local function routes()
	HaploBoxDB.flightBase = type(HaploBoxDB.flightBase) == "table" and HaploBoxDB.flightBase or {}
	return HaploBoxDB.flightBase
end

local function clock(s) return HB.MinSec(math.max(0, s + 0.5)) end
local function short(name) return name:match("^([^,]+)") or name end

-- a time without speed bonuses times this is the flight's time: 1 / 1.2 with the
-- Frequent Flier perk (Adventure legacy tree), else 1
local function speedFactor()
	local legacy = Constants.LegacyConsts
	local config = legacy and C_Traits.GetConfigIDByTreeID(legacy.LEGACY_TREE_ADVENTURE_ID)
	local node = config and C_Traits.GetNodeInfo(config, FREQUENT_FLIER)
	return node and node.activeRank > 0 and 1 / FREQUENT_FLIER_SPEED or 1
end

-- this side's part of a FlightData table, [from][to]
local function data(kind, from, to)
	local side = HB.FlightData[kind][UnitFactionGroup("player")]
	return side and side[from] and side[from][to]
end

-- seconds a leg takes by its length; nil when the table has no such leg
local function legSeconds(from, to)
	local yards = data("legs", from, to)
	return yards and yards / SPEED + LEG_EXTRA
end

-- The route's time without speed bonuses (nil: not known, the flight counts up),
-- whether that is an estimate, and when each stop on the way comes, in seconds from
-- the start (always an estimate: a measured time is the whole route's). exact: the
-- stops are the map's own, so a measured time of that key is this route's.
local function plan(stops, key, exact)
	local at, sum = {}, 0
	for i = 2, #stops do
		local s = legSeconds(stops[i - 1], stops[i])
		if not s then at, sum = nil, nil break end
		sum = sum + s
		at[i - 1] = sum
	end
	local total = exact and usable(routes()[key]) or usable(data("times", stops[1], stops[#stops]))
	local guess = not total and sum ~= nil
	total = total or sum
	local stopsAt = {}
	if at then for i = 1, #at - 1 do stopsAt[i] = at[i] / sum * total end end
	return total, guess, stopsAt
end

-- the flight masters this toon knows on the continent of map: { name, x, y } in world yards,
-- those of its side or neutral that the flight data has legs for
-- blizzard: guide-arrow-frame
local function known(map)
	local types = HB.ReadField(Enum, "UIMapType", "table")
	local parentOf = HB.ReadField(MapUtil, "GetMapParentInfo", "function")
	local get = HB.ReadField(C_TaxiMap, "GetTaxiNodesForMap", "function")
	local factions = HB.ReadField(Enum, "FlightPathFaction", "table")
	local side = HB.Str(HB.Call(UnitFactionGroup, "player"))
	local legs = side and HB.FlightData.legs[side]
	local continentType = types and HB.Readable(types.Continent, "number")
	if not (parentOf and get and factions and legs and continentType) then return {} end
	local okC, info = pcall(parentOf, map, continentType)
	local continentMap = okC and HB.ReadField(info, "mapID", "number")
	if not continentMap then return {} end
	local ok, nodes = pcall(get, continentMap)
	local out = {}
	for _, n in ipairs(ok and HB.Readable(nodes, "table") or {}) do
		local name, faction = HB.ReadField(n, "name", "string"), HB.ReadField(n, "faction", "number")
		local pos = HB.ReadField(n, "position", "table")
		local x, y = HB.Finite(HB.ReadField(pos, "x", "number"), 0, 1), HB.Finite(HB.ReadField(pos, "y", "number"), 0, 1)
		if name and legs[name] and x and y and HB.ReadField(n, "isUndiscovered", "boolean") == false
			and (faction == factions.Neutral or faction == factions[side]) then
			local c, wx, wy = HB.MinimapMath.WorldPos(continentMap, x, y)
			if c then out[#out + 1] = { name = name, x = wx, y = wy } end
		end
	end
	return out
end

-- for the guide arrow's route, also while this part is off: a leg's seconds and a route's
-- (stops in order: measured on the account, else InFlight's, else the legs), all without
-- speed bonuses and nil when not known; the factor the toon's bonuses give; a flight
-- master's short name; the flight masters this toon knows on a map's continent
HB.Flights = {
	LegSeconds = legSeconds,
	Known = known,
	RouteSeconds = function(stops) return (plan(stops, table.concat(stops, " > "), true)) end,
	Factor = speedFactor,
	Short = short,
	-- seconds left of the flight under way; nil with no known time or once that time has run out
	Left = function()
		local left = flight and flight.total and flight.total - (GetTime() - flight.start)
		return left and left > 0 and left or nil
	end,
}

local function showStopRow(on)
	bar.stopIcon:SetShown(on)
	bar.stop:SetShown(on)
	bar.stopTime:SetShown(on)
	bar:SetHeight(PAD + ROW + BAR_H + PAD + (on and ROW or 0))
end

-- a mark on the bar for each stop on the way, where the bar will be when it is reached
local function placeMarks(f)
	local width = WIDTH - 2 * PAD
	for i, mark in ipairs(bar.marks) do mark:SetShown(f ~= nil and f.at[i] ~= nil) end
	if not (f and f.total) then return end
	for i, t in ipairs(f.at) do
		local mark = bar.marks[i]
		if not mark then
			mark = Kit.Solid(bar.fill, "OVERLAY", { 0, 0, 0, 0.85 })
			mark:SetSize(2, BAR_H)
			bar.marks[i] = mark
		end
		mark:ClearAllPoints()
		mark:SetPoint("CENTER", bar.fill, "LEFT", width * (1 - t / f.total), 0)
		mark:Show()
	end
end

local function paintBar()
	local f = flight
	if not f then
		bar:SetShown(HB.Unlock.IsActive())
		bar.dest:SetText("Flight timer")
		bar.time:SetText("")
		bar.fill:SetValue(1)
		showStopRow(false)
		return
	end
	local took = GetTime() - f.start
	bar.dest:SetText(short(f.to))
	if not f.total then
		bar.fill:SetValue(1)
		bar.time:SetText(clock(took))
		showStopRow(false)
		return
	end
	bar.fill:SetValue(math.max(0, f.total - took) / f.total)
	-- a time that ran out before landing (the route's flight data is off) counts the extra up
	local left = f.total - took
	bar.time:SetText((f.guess and "~" or "") .. (left < 0 and "+" .. clock(-left) or clock(left)))
	local nextStop
	for i, t in ipairs(f.at) do
		if t > took then nextStop = i break end
	end
	if nextStop then
		bar.stop:SetText(short(f.stops[nextStop + 1]))
		bar.stopTime:SetText("~" .. clock(f.at[nextStop] - took))
	end
	showStopRow(nextStop ~= nil)
end

local function finish()
	local f = flight
	flight = nil
	local took = f and math.floor((GetTime() - f.start) / f.speed + 0.5)
	if f and HB.db.flightBar and not f.early and f.exact and not UnitIsDeadOrGhost("player") and took > 0 then routes()[f.key] = took end
	bar:SetScript("OnUpdate", nil)
	placeMarks(nil)
	paintBar()
end

local function startFlight(stops, exact)
	local key = table.concat(stops, " > ")
	local total, guess, at = plan(stops, key, exact)
	local speed = speedFactor()
	if total then
		total = total * speed
		for i, t in ipairs(at) do at[i] = t * speed end
	end
	flight = { key = key, stops = stops, exact = exact, to = stops[#stops], start = GetTime(), total = total, guess = guess, at = at, speed = speed }
	local c = total and BAR_COLOUR or LEARN_COLOUR
	bar.fill:SetStatusBarColor(c[1], c[2], c[3])
	placeMarks(flight)
	local wait = 0
	bar:SetScript("OnUpdate", function(_, elapsed)
		wait = wait + elapsed
		if wait < TICK then return end
		wait = 0
		if not HB.db.flightBar then   -- switched off on the way: gone, nothing learned
			flight = nil
			bar:SetScript("OnUpdate", nil)
			placeMarks(nil)
		elseif not UnitOnTaxi("player") then
			finish()
			return
		end
		paintBar()
	end)
	bar:Show()
	paintBar()
end

-- The stops of the flight to the clicked node, start first, read from the open flight
-- map: each hop must start where the one before it ended; true when they do. Start and
-- end only (false) when the map cannot tell.
local function routeStops(index, from, to)
	local hops = GetNumRoutes and TaxiGetNodeSlot and GetNumRoutes(index) or 0
	local stops, slot = { from }, nil
	for hop = 1, hops do
		local src, dst = TaxiGetNodeSlot(index, hop, true), TaxiGetNodeSlot(index, hop, false)
		local name = dst and (taxiNames[dst] or TaxiNodeName(dst))
		if (hop == 1 and taxiNames[src] ~= from) or (hop > 1 and src ~= slot) or not HB.Str(name) then return { from, to }, false end
		stops[#stops + 1], slot = name, dst
	end
	if slot ~= index then return { from, to }, false end
	return stops, true
end

-- after a click on a flight: the flight starts within a few seconds
local function onTakeTaxi(index)
	local from, to = taxiHere, taxiNames[index] or (TaxiNodeName and TaxiNodeName(index))
	if not (HB.db.flightBar and HB.Str(from) and HB.Str(to)) or flight then return end
	local stops, exact = routeStops(index, from, to)
	attempt = attempt + 1
	local mine, until_ = attempt, GetTime() + WAIT_TAXI
	local function check()
		if mine ~= attempt or flight or not HB.db.flightBar then return end
		if UnitOnTaxi("player") then startFlight(stops, exact)
		elseif GetTime() < until_ then C_Timer.After(TICK, check) end
	end
	check()
end

local function buildBar()
	bar = CreateFrame("Frame", "HaploBoxFlightBar", UIParent)
	bar.posKey, bar.defaultPoint = "flightBarPos", { "TOP", 0, -120 }
	bar:SetSize(WIDTH, PAD + ROW + BAR_H + PAD)
	bar:SetFrameStrata("MEDIUM")
	HB.Style.Border(bar, nil, "border")
	bar.dest = HB.Style.Text(bar, 13)
	bar.dest:SetPoint("TOPLEFT", PAD, -PAD + 2)
	bar.time = HB.Style.Text(bar, 13)
	bar.time:SetPoint("TOPRIGHT", -PAD, -PAD + 2)
	bar.fill = Kit.Bar(bar, BAR_COLOUR, BACK)
	bar.fill:SetPoint("TOPLEFT", PAD, -(PAD + ROW))
	bar.fill:SetPoint("TOPRIGHT", -PAD, -(PAD + ROW))
	bar.fill:SetHeight(BAR_H)
	bar.spark = bar.fill:CreateTexture(nil, "OVERLAY", nil, 1)
	bar.spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
	bar.spark:SetBlendMode("ADD")
	bar.spark:SetSize(12, BAR_H * 3)
	bar.spark:SetPoint("CENTER", bar.fill:GetStatusBarTexture(), "RIGHT")
	bar.marks = {}
	bar.stopIcon = bar:CreateTexture(nil, "ARTWORK")
	bar.stopIcon:SetTexture("Interface\\Minimap\\Tracking\\FlightMaster")
	bar.stopIcon:SetDesaturated(true)
	bar.stopIcon:SetSize(12, 12)
	bar.stopIcon:SetPoint("TOPLEFT", PAD, -(PAD + ROW + BAR_H + 3))
	bar.stop = HB.Style.Text(bar, 11, STOP_COLOUR)
	bar.stop:SetPoint("LEFT", bar.stopIcon, "RIGHT", 4, 0)
	bar.stopTime = HB.Style.Text(bar, 11, STOP_COLOUR)
	bar.stopTime:SetPoint("TOPRIGHT", -PAD, -(PAD + ROW + BAR_H + 3))
	bar:Hide()
	paintBar()
	HB.Unlock.PlaceWindow(bar)
	HB.Unlock.Register("flightbar", HB.Unlock.CornerElement("Flight timer", "flightBarPos", function() return bar end, {
		apply = function() HB.Unlock.PlaceWindow(bar) paintBar() end,
		preview = paintBar,
	}))
end

function HB.Test.FlightBar() return bar end

function M:OnEnable()
	self:RegisterComm("P", function(sender, msg) onLeaderFlight(sender, msg:sub(3)) end)
	self:RegisterEvent("TAXIMAP_OPENED", onTaxiMapOpened)
	-- a leader that left, even for a moment, or another leader: the waiting flight goes
	local function dropPending() if pendingFlight and not pendingHolds() then pendingFlight = nil end end
	self:RegisterEvent("GROUP_ROSTER_UPDATE", dropPending)
	self:RegisterCallback("TeamChanged", dropPending)
	buildBar()
	self:RegisterCallback("ProfileChanged", function()
		HB.Unlock.PlaceWindow(bar)
		paintBar()
	end)
	if TaxiRequestEarlyLanding then
		hooksecurefunc("TaxiRequestEarlyLanding", function() if flight then flight.early = true end end)  -- blizzard: taxi-hooks
	end
	if TakeTaxiNode then
		hooksecurefunc("TakeTaxiNode", function(index)  -- blizzard: taxi-hooks
			onTakeTaxi(index)
			if not HB.IAmLeader() then return end
			local name = taxiNames[index] or (TaxiNodeName and TaxiNodeName(index))
			local field = HB.CleanField(HB.Str(name))
			if field then HB.SendGroup("P|" .. field) end
		end)
	end
end
