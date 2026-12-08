-- Flights: the flight timer bar.

local NAMES = { "Stormwind", "Ironforge", "Darkshire" }
local LEGS = { Stormwind = { Ironforge = 900, Darkshire = 2700 }, Ironforge = { Darkshire = 1800 } }

-- W.hops[slot]: the stops a flight to that slot passes, as slots (the last is the slot)
local function start(db)
	W.onTaxi, W.dead = false, false
	NumTaxiNodes = function() return #NAMES end
	TaxiNodeName = function(i) return NAMES[i] end
	TaxiNodeGetType = function(i) return i == (W.here or 1) and "CURRENT" or "REACHABLE" end
	GetNumRoutes = function(i) return #(W.hops and W.hops[i] or { i }) end
	TaxiGetNodeSlot = function(i, hop, source)
		local hops = W.hops and W.hops[i] or { i }
		if source then return W.sources and W.sources[hop] or hop == 1 and (W.here or 1) or hops[hop - 1] end
		return hops[hop]
	end
	UnitFactionGroup = function() return W.side or "Alliance" end
	TakeTaxiNode = function() end
	TaxiRequestEarlyLanding = function() end
	UnitOnTaxi = function() return W.onTaxi end
	UnitIsDeadOrGhost = function() return W.dead end
	login(db or {}, standardTeam("Haplo"))
	HB.FlightData = { Alliance = W.legs or {} }
	HaploBoxDB.flightTimes = W.times
	W.times, W.legs = nil, nil
end

-- seconds of flight: the clock moves and the bar's update runs
local function fly(seconds)
	local bar = HB.Test.FlightBar()
	advance(seconds)
	local fn = bar.scripts and bar.scripts.OnUpdate
	if fn then fn(bar, seconds) end
end

local function takeOff(index)
	fire("TAXIMAP_OPENED")
	TakeTaxiNode(index)
	W.onTaxi = true
	advance(0.2)
end

local function land()
	W.onTaxi = false
	fly(0.2)
end

local function near(a, b, what) assert(math.abs(a - b) < 1e-6, what .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end

test("flights: a route with no flight data counts up, and its time is learned for the account", function()
	start()
	takeOff(2)
	local bar = HB.Test.FlightBar()
	eq(bar:IsShown(), true, "shown")
	fly(30)
	eq(bar.dest:GetText(), "Ironforge", "destination")
	eq(bar.time:GetText(), "0:30", "counts up")
	eq(bar.fill:GetValue(), 1, "a full bar")
	fly(30)
	land()
	eq(bar:IsShown(), false, "gone after landing")
	eq(HaploBoxDB.flightTimes["Stormwind > Ironforge"], 60, "learned")
end)

test("flights: a route never flown counts down an estimate from the leg's length", function()
	W.legs = LEGS
	start()
	takeOff(3)
	fly(32)
	local bar = HB.Test.FlightBar()
	eq(bar.time:GetText(), "~1:00", "2700 yards: 90 s plus 2 s, 32 s gone")
	near(bar.fill:GetValue(), 60 / 92, "bar left")
	eq(bar.stop:IsShown(), false, "no stop on the way")
end)

test("flights: a flown route counts down its measured time", function()
	W.legs, W.times = LEGS, { ["Stormwind > Ironforge"] = 100 }
	start()
	takeOff(2)
	fly(40)
	local bar = HB.Test.FlightBar()
	eq(bar.time:GetText(), "1:00", "time left, no estimate mark")
	near(bar.fill:GetValue(), 0.6, "bar left")
end)

test("flights: stops on the way are marked, and the next one shows below", function()
	W.legs, W.hops = LEGS, { [3] = { 2, 3 } }
	start()
	takeOff(3)
	fly(10)
	local bar = HB.Test.FlightBar()
	eq(bar.dest:GetText(), "Darkshire", "destination")
	eq(bar.time:GetText(), "~1:24", "32 s + 62 s, 10 s gone")
	eq(bar.stop:IsShown(), true, "a stop to come")
	eq(bar.stop:GetText(), "Ironforge", "next stop")
	eq(bar.stopTime:GetText(), "~0:22", "time to it")
	eq(bar.marks[1]:IsShown(), true, "its mark")
	fly(30)
	eq(bar.stop:IsShown(), false, "no stop left")
	fly(60)
	land()
	eq(HaploBoxDB.flightTimes["Stormwind > Ironforge > Darkshire"], 100, "learned for the whole route")
	W.hops = nil
end)

test("flights: a flown route with stops places them in its measured time", function()
	W.legs, W.hops = LEGS, { [3] = { 2, 3 } }
	W.times = { ["Stormwind > Ironforge > Darkshire"] = 47 }
	start()
	takeOff(3)
	fly(6)
	local bar = HB.Test.FlightBar()
	eq(bar.time:GetText(), "0:41", "measured")
	eq(bar.stopTime:GetText(), "~0:10", "the stop at a third of the route by length: an estimate")
	W.hops = nil
end)

test("flights: hops that do not join up are start and end only", function()
	W.legs, W.hops, W.sources, W.times = LEGS, { [3] = { 2, 3 } }, { 1, 3 }, {}
	start()
	takeOff(3)
	fly(2)
	local bar = HB.Test.FlightBar()
	eq(bar.time:GetText(), "~1:30", "hop 2 starts where hop 1 did not end: the direct leg")
	eq(bar.stop:IsShown(), false, "no stop")
	fly(98)
	land()
	eq(HaploBoxDB.flightTimes["Stormwind > Darkshire"], nil, "a route the map did not tell is not learned")
	W.hops, W.sources = nil, nil
end)

test("flights: a time saved for a route is not used when the map did not tell the route", function()
	W.legs, W.hops, W.sources = LEGS, { [3] = { 2, 3 } }, { 1, 3 }
	W.times = { ["Stormwind > Darkshire"] = 50 }
	start()
	takeOff(3)
	fly(2)
	eq(HB.Test.FlightBar().time:GetText(), "~1:30", "the estimate, not the direct route's time")
	W.hops, W.sources = nil, nil
end)

test("flights: hops that end elsewhere are start and end only", function()
	W.legs, W.hops = LEGS, { [3] = { 2, 2 } }
	start()
	takeOff(3)
	fly(2)
	eq(HB.Test.FlightBar().time:GetText(), "~1:30", "the hops end elsewhere: the direct leg")
	W.hops = nil
end)

test("flights: the other side's legs are not used", function()
	W.legs, W.side = LEGS, "Horde"
	start()
	takeOff(2)
	fly(5)
	eq(HB.Test.FlightBar().time:GetText(), "0:05", "no Horde leg: counts up")
	W.side = nil
end)

test("flights: a route is its start and its end", function()
	W.times = { ["Stormwind > Ironforge"] = 100 }
	W.here = 3
	start()
	takeOff(2)
	fly(5)
	eq(HB.Test.FlightBar().time:GetText(), "0:05", "Darkshire to Ironforge is new")
	W.here = nil
end)

test("flights: a flight cut short or a death on the way teaches nothing", function()
	start()
	takeOff(2)
	fly(20)
	TaxiRequestEarlyLanding()
	land()
	eq(HaploBoxDB.flightTimes["Stormwind > Ironforge"], nil, "cut short")
	takeOff(2)
	fly(20)
	W.dead = true
	land()
	eq(HaploBoxDB.flightTimes["Stormwind > Ironforge"], nil, "died")
end)

test("flights: no flight after the click, or a /reload in the air, shows nothing", function()
	start()
	fire("TAXIMAP_OPENED")
	TakeTaxiNode(2)
	advance(11)
	W.onTaxi = true
	advance(1)
	eq(HB.Test.FlightBar():IsShown(), false, "too late to be that click's flight")
end)

test("flights: switched off, no bar; switched off on the way, gone and nothing learned", function()
	start({ flightBar = false })
	takeOff(2)
	eq(HB.Test.FlightBar():IsShown(), false, "off")
	land()
	HB.SetOption("flightBar", true)
	takeOff(2)
	eq(HB.Test.FlightBar():IsShown(), true, "on")
	HB.SetOption("flightBar", false)
	fly(10)
	eq(HB.Test.FlightBar():IsShown(), false, "gone")
	land()
	eq(HaploBoxDB.flightTimes["Stormwind > Ironforge"], nil, "nothing learned")
end)

test("flights: a second click before the first flight starts is the flight", function()
	start()
	fire("TAXIMAP_OPENED")
	TakeTaxiNode(2)
	advance(0.1)
	TakeTaxiNode(3)
	W.onTaxi = true
	advance(0.2)
	eq(HB.Test.FlightBar().dest:GetText(), "Darkshire", "the second click")
	fly(30)
	land()
	eq(HaploBoxDB.flightTimes["Stormwind > Darkshire"], 30, "the second route")
	eq(HaploBoxDB.flightTimes["Stormwind > Ironforge"], nil, "not the first")
end)

test("flights: switched off right before landing, nothing learned", function()
	start()
	takeOff(2)
	fly(30)
	HB.SetOption("flightBar", false)
	land()
	eq(HaploBoxDB.flightTimes["Stormwind > Ironforge"], nil, "nothing learned")
end)

test("flights: a saved time of zero or less is not a time, and a flight under a second is not kept", function()
	W.times = { ["Stormwind > Ironforge"] = 0, ["Stormwind > Darkshire"] = -5 }
	start()
	takeOff(2)
	fly(0.2)
	local bar = HB.Test.FlightBar()
	eq(bar.time:GetText(), "0:00", "zero is not a time: counts up")
	eq(bar.fill:GetValue(), 1, "a full bar, no 0/0")
	land()
	takeOff(3)
	land()
	eq(bar:IsShown(), false, "landed")
	eq(HaploBoxDB.flightTimes["Stormwind > Darkshire"], -5, "a flight that rounds to 0 s is not saved")
end)

test("flights: the bar moves to the new layout's place", function()
	start()
	local bar = HB.Test.FlightBar()
	local moved = 0
	local place = HB.Unlock.PlaceWindow
	HB.Unlock.PlaceWindow = function(w) if w == bar then moved = moved + 1 end place(w) end
	assert(HB.Profiles.New("B"), "a profile")
	HB.Profiles.Pick("B")
	HB.Unlock.PlaceWindow = place
	assert(moved > 0, "placed again")
end)
