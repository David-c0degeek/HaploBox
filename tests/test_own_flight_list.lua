-- Own windows: the flight list beside the game's flight map, which stays the game's.

-- the game's flight map: W.nodes = { { name, kind, cost } } by index; the map's node buttons
-- TaxiButton<i> log the map's own hover and leave
local function taxiGame(o)
	o = o or {}
	W.calls = {}
	W.nodes = o.nodes or {
		{ name = "Stormwind, Elwynn Forest", kind = "CURRENT" },
		{ name = "Lakeshire, Redridge Mountains", kind = "REACHABLE", cost = 120 },
		{ name = "Ironforge, Dun Morogh", kind = "REACHABLE", cost = 300 },
		{ name = "Booty Bay, Stranglethorn Vale", kind = "UNREACHABLE" },
		{ name = "Light's Hope Chapel, Eastern Plaguelands", kind = "DISTANT" },
		{ name = "Gone", kind = "NONE" },
	}
	local function log(s) W.calls[#W.calls + 1] = s end
	TaxiFrame = CreateFrame("Frame", "TaxiFrame", UIParent)
	TaxiFrame:Hide()
	NumTaxiNodes = function() return #W.nodes end
	TaxiNodeName = function(i) return W.nodes[i] and W.nodes[i].name end
	TaxiNodeGetType = function(i) return W.nodes[i] and W.nodes[i].kind end
	TaxiNodeCost = function(i) return W.nodes[i] and W.nodes[i].cost end
	TakeTaxiNode = function(i) log("take " .. i) end
	for i = 1, #W.nodes do
		local b = CreateFrame("Button", "TaxiButton" .. i, TaxiFrame)
		b.IsMouseOver = function() return W.overMap == i end
	end
	TaxiNodeOnButtonEnter = function(b) log("enter " .. b:GetName()) GameTooltip:SetOwner(b, "ANCHOR_RIGHT") end
	TaxiNodeOnButtonLeave = function(b) log("leave " .. b:GetName()) GameTooltip:Hide() end
	FLIGHT_MAP, TAXINODEYOUAREHERE, SEARCH = "Flight Map", "You are here", "Search"
end

local function start(o, db)
	taxiGame(o)
	liveShowHide()
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owFlightList == nil then db.owFlightList = true end
	login(db)
	advance(0.1)
end

local function panel() return _G.HaploBoxOwnFlightListPanel end
-- the map opens; the list's scroll area gets a height (the stubs place no anchors)
local function openMap()
	TaxiFrame:Show()
	local l = HB.Test.FlightList().list
	l:SetSize(240, 400)
	l:SetNodes(l.nodes)
end
local function ui() return HB.Test.FlightList() end
local function shown(f) return f ~= nil and f:IsShown() end
local function calls() return table.concat(W.calls, "|") end
local function rows()
	local out = {}
	for _, r in ipairs(ui().list.rows) do
		if r:IsShown() then out[#out + 1] = r.name:GetText() .. " / " .. r.cost:GetText() end
	end
	return table.concat(out, "|")
end
local function row(i) return ui().list.rows[i] end
-- typed into the filter: its text-changed hooks run, as the client runs them
local function typeIn(text)
	local f = ui().filter
	f:SetText(text)
	for _, fn in ipairs(f.hooks.OnTextChanged) do fn(f) end
end

test("flight list: off (the default): nothing beside the map", function()
	taxiGame()
	liveShowHide()
	login({ modules = { ownwindows = true } })
	TaxiFrame:Show()
	eq(shown(panel()), false, "no list")
end)

test("flight list: on, it shows beside the map: where you are, then the reachable places by name with fares", function()
	start()
	openMap()
	eq(shown(panel()), true, "the list shows")
	eq(panel().point[2], TaxiFrame, "beside the map")
	eq(rows(), "Stormwind  |cff808080Elwynn Forest|r / You are here|"
		.. "Ironforge  |cff808080Dun Morogh|r / " .. HB.FormatMoney(300) .. "|"
		.. "Lakeshire  |cff808080Redridge Mountains|r / " .. HB.FormatMoney(120), "unreachable, distant and none left out")
	TaxiFrame:Hide()
	eq(shown(panel()), false, "it hides with the map")
end)

test("flight list: the filter matches a place or its zone", function()
	start()
	openMap()
	typeIn("redridge")
	eq(rows(), "Lakeshire  |cff808080Redridge Mountains|r / " .. HB.FormatMoney(120), "by zone")
	typeIn("iron")
	eq(rows(), "Ironforge  |cff808080Dun Morogh|r / " .. HB.FormatMoney(300), "by name")
end)

test("flight list: hovering a row hovers its node on the map; leaving gives it back unless the map's node holds it", function()
	start()
	openMap()
	row(2).scripts.OnEnter(row(2))
	eq(calls(), "enter TaxiButton3", "the map's own hover for Ironforge")
	row(2).scripts.OnLeave(row(2))
	eq(calls(), "enter TaxiButton3|leave TaxiButton3", "and its leave")
	W.calls = {}
	row(2).scripts.OnEnter(row(2))
	W.overMap = 3
	typeIn("lake")
	eq(calls(), "enter TaxiButton3", "filtered while the map's node is under the mouse: its tooltip stays")
	W.overMap = nil
	W.calls = {}
	row(1).scripts.OnEnter(row(1))
	panel():Hide()
	eq(calls(), "enter TaxiButton2|leave TaxiButton2", "the list hides: the borrowed hover goes")
end)

test("flight list: a hovered row the filter or the scroll area's size takes away gives its hover back, and does not come back", function()
	start()
	openMap()
	row(3).scripts.OnEnter(row(3))
	eq(calls(), "enter TaxiButton2", "Lakeshire hovered")
	typeIn("iron")
	eq(calls(), "enter TaxiButton2|leave TaxiButton2", "filtered away: given back")
	typeIn("")
	eq(calls(), "enter TaxiButton2|leave TaxiButton2", "the filter cleared: no hover again without the mouse")
	W.calls = {}
	row(3).scripts.OnEnter(row(3))
	local l = ui().list
	l:SetSize(240, 10)
	l:SetNodes(l.nodes)
	eq(calls(), "enter TaxiButton2|leave TaxiButton2", "scrolled out of view: given back")
end)

test("flight list: a tooltip another map node holds now stays when the list lets go", function()
	start()
	openMap()
	row(2).scripts.OnEnter(row(2))
	GameTooltip:SetOwner(_G.TaxiButton2, "ANCHOR_RIGHT")
	GameTooltip:Show()
	W.calls = {}
	HB.SetOption("owFlightList", false)
	eq(calls(), "", "no leave for Ironforge's node")
	eq(GameTooltip:GetOwner(), _G.TaxiButton2, "Lakeshire's node keeps its tooltip")
end)

test("flight list: a click flies there only while the map shows the same reachable node", function()
	start()
	openMap()
	row(2).scripts.OnClick(row(2))
	eq(calls(), "take 3", "Ironforge taken")
	W.calls = {}
	row(1).scripts.OnClick(row(1))
	eq(calls(), "", "where you are: nothing")
	W.nodes[3].kind = "UNREACHABLE"
	row(2).scripts.OnClick(row(2))
	W.nodes[3].kind = "REACHABLE"
	W.nodes[3].name = "Other"
	row(2).scripts.OnClick(row(2))
	eq(calls(), "", "no longer reachable, or another node: nothing")
end)

test("flight list: switched off it hides at once; on again while the map shows, it shows", function()
	start()
	openMap()
	HB.SetOption("owFlightList", false)
	eq(shown(panel()), false, "off: gone")
	HB.SetOption("owFlightList", true)
	eq(shown(panel()), true, "on: back beside the open map")
end)

test("flight list: switched on later, it hooks the map then", function()
	taxiGame()
	liveShowHide()
	login({ modules = { ownwindows = true } })
	advance(0.1)
	HB.SetOption("owFlightList", true)
	TaxiFrame:Show()
	eq(shown(panel()), true, "shows with the map")
end)
