-- Flights: the flight timer bar.

local NAMES = { "Stormwind", "Ironforge", "Darkshire" }

local function start(db)
	W.onTaxi, W.dead = false, false
	NumTaxiNodes = function() return #NAMES end
	TaxiNodeName = function(i) return NAMES[i] end
	TaxiNodeGetType = function(i) return i == (W.here or 1) and "CURRENT" or "REACHABLE" end
	TakeTaxiNode = function() end
	TaxiRequestEarlyLanding = function() end
	UnitOnTaxi = function() return W.onTaxi end
	UnitIsDeadOrGhost = function() return W.dead end
	login(db or {}, standardTeam("Haplo"))
	HaploBoxCharDB.flightTimes = W.times
	W.times = nil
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

test("flights: a first flight counts up and its time is learned for the route", function()
	start()
	takeOff(2)
	local bar = HB.Test.FlightBar()
	eq(bar:IsShown(), true, "shown")
	fly(30)
	assert(bar.text:GetText():find("Ironforge  0:30 (first flight)", 1, true), bar.text:GetText())
	fly(30)
	land()
	eq(bar:IsShown(), false, "gone after landing")
	eq(HaploBoxCharDB.flightTimes["Stormwind > Ironforge"], 60, "learned")
end)

test("flights: a known route counts down", function()
	W.times = { ["Stormwind > Ironforge"] = 100 }
	start()
	takeOff(2)
	fly(40)
	local bar = HB.Test.FlightBar()
	eq(bar.text:GetText(), "Ironforge  1:00", "time left")
	assert(math.abs(bar:GetValue() - 0.6) < 1e-9, "bar left")
end)

test("flights: a route is its start and its end", function()
	W.times = { ["Stormwind > Ironforge"] = 100 }
	W.here = 3
	start()
	takeOff(2)
	fly(5)
	assert(HB.Test.FlightBar().text:GetText():find("first flight", 1, true), "Darkshire to Ironforge is new")
	W.here = nil
end)

test("flights: a flight cut short or a death on the way teaches nothing", function()
	start()
	takeOff(2)
	fly(20)
	TaxiRequestEarlyLanding()
	land()
	eq(HaploBoxCharDB.flightTimes["Stormwind > Ironforge"], nil, "cut short")
	takeOff(2)
	fly(20)
	W.dead = true
	land()
	eq(HaploBoxCharDB.flightTimes["Stormwind > Ironforge"], nil, "died")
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
	eq(HaploBoxCharDB.flightTimes["Stormwind > Ironforge"], nil, "nothing learned")
end)

test("flights: a second click before the first flight starts is the flight", function()
	start()
	fire("TAXIMAP_OPENED")
	TakeTaxiNode(2)
	advance(0.1)
	TakeTaxiNode(3)
	W.onTaxi = true
	advance(0.2)
	assert(HB.Test.FlightBar().text:GetText():find("Darkshire", 1, true), HB.Test.FlightBar().text:GetText())
	fly(30)
	land()
	eq(HaploBoxCharDB.flightTimes["Stormwind > Darkshire"], 30, "the second route")
	eq(HaploBoxCharDB.flightTimes["Stormwind > Ironforge"], nil, "not the first")
end)

test("flights: switched off right before landing, nothing learned", function()
	start()
	takeOff(2)
	fly(30)
	HB.SetOption("flightBar", false)
	land()
	eq(HaploBoxCharDB.flightTimes["Stormwind > Ironforge"], nil, "nothing learned")
end)

test("flights: a saved time of zero or less counts up, and a flight under a second is not kept", function()
	W.times = { ["Stormwind > Ironforge"] = 0, ["Stormwind > Darkshire"] = -5 }
	start()
	takeOff(2)
	fly(0.2)
	local bar = HB.Test.FlightBar()
	assert(bar.text:GetText():find("first flight", 1, true), "zero is not a time")
	eq(bar:GetValue(), 1, "a full bar, no 0/0")
	land()
	takeOff(3)
	land()
	eq(bar:IsShown(), false, "landed")
	eq(HaploBoxCharDB.flightTimes["Stormwind > Darkshire"], -5, "a flight that rounds to 0 s is not saved")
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
