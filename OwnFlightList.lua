-- Own windows: a list of the flights you can take, beside the game's flight map (TaxiFrame,
-- Blizzard_UIPanels_Game's Shared TaxiFrame.lua and .xml, which stays the game's): where you are,
-- then each place you can fly to by name with its fare. Hovering a row hovers its node on the map
-- (the route drawn and the tooltip, through the map's own hover); a click takes the flight.
local HB = HaploBox
local OW = HB.OwnWindows

local W, H, ROW, TOP = 260, 580, 18, -58

local list, filter
local borrowed   -- { row, button }: the row whose hover showed that map node's tooltip and route

local function zoneOf(name) return name:match(",%s*(.+)$") or "" end
local function placeOf(name) return name:match("^([^,]+)") or name end

-- the rows: the current node first, then every reachable one by name, those the filter matches
-- blizzard: own-flight-list
local function nodes()
	local here, rest = {}, {}
	local want = (filter and filter:GetText() or ""):lower()
	for _, n in ipairs(HB.TaxiNodes()) do
		local reach = n.kind == "REACHABLE"
		if (reach or n.kind == "CURRENT") and (want == "" or n.name:lower():find(want, 1, true)) then
			local row = { key = n.index, index = n.index, name = n.name, current = not reach,
				cost = reach and HB.Read("number", TaxiNodeCost, n.index) or nil }
			if reach then rest[#rest + 1] = row else here[#here + 1] = row end
		end
	end
	table.sort(rest, function(a, b) return a.name < b.name end)
	for _, r in ipairs(rest) do here[#here + 1] = r end
	return here
end

-- the borrowed hover ends (only this row's, when a row is given): the map's own leave runs while
-- that node still holds the tooltip and the mouse is not on it; another holder keeps its tooltip
-- blizzard: own-flight-list
local function release(row)
	if not borrowed or (row and borrowed.row ~= row) then return end
	local button = borrowed.button
	borrowed = nil
	if GameTooltip:GetOwner() == button and not button:IsMouseOver() then TaxiNodeOnButtonLeave(button) end
end

-- the map's own node hover (TaxiFrame.xml's TaxiButtonTemplate scripts), for this row
-- blizzard: own-flight-list
local function enter(row)
	local button = row.node and _G["TaxiButton" .. row.node.index]
	if not button then return end
	release()
	borrowed = { row = row, button = button }
	TaxiNodeOnButtonEnter(button)
end

local function unhover(row)
	row.hover = false
	row.hl:Hide()
	release(row)
end

-- a flight is taken only while the map is open and the row is still that node, reachable
-- blizzard: own-flight-list
local function take(row)
	local n = row.node
	if not (n and not n.current and TaxiFrame:IsShown()) then return end
	if HB.Read("string", TaxiNodeName, n.index) ~= n.name or HB.Read("string", TaxiNodeGetType, n.index) ~= "REACHABLE" then return end
	TakeTaxiNode(n.index)
end

local function make(row)
	row.name = HB.Style.Text(row, 12)
	row.name:SetPoint("LEFT", 4, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.cost = HB.Style.Text(row, 11)
	row.cost:SetPoint("RIGHT", -4, 0)
	row.name:SetPoint("RIGHT", row.cost, "LEFT", -6, 0)
	row.hl = row:CreateTexture(nil, "BACKGROUND")
	row.hl:SetAllPoints()
	row.hl:SetColorTexture(1, 1, 1, 0.08)
	row.hl:Hide()
	row:SetScript("OnEnter", function(self) self.hover = true self.hl:Show() enter(self) end)
	row:SetScript("OnLeave", unhover)
	row:SetScript("OnHide", unhover)
	row:SetScript("OnClick", take)
end

local function fill(row, node)
	local zone = zoneOf(node.name)
	row.name:SetText(placeOf(node.name) .. (zone ~= "" and ("  |cff808080" .. zone .. "|r") or ""))
	if node.current then
		row.name:SetTextColor(HB.Style.Color("accent"))
		row.cost:SetText(TAXINODEYOUAREHERE)
	else
		row.name:SetTextColor(1, 1, 1)
		row.cost:SetText(node.cost and HB.FormatMoney(node.cost) or "")
	end
	if row.hover then enter(row) end
end

-- a new list: no row keeps a hover from the list before (the mouse moves to hover again)
local function paint()
	if not list then return end
	for _, r in ipairs(list.rows) do unhover(r) end
	list:SetNodes(nodes())
end

local function build(p)
	filter = HB.UI.Input(p, W - 16, SEARCH)
	filter:SetPoint("TOPLEFT", 8, -28)
	filter:HookScript("OnTextChanged", paint)
	filter:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	list = HB.UI.TreeList(p, { rowHeight = ROW, make = make, fill = fill })
	list:SetPoint("TOPLEFT", 8, TOP)
	list:SetPoint("BOTTOMRIGHT", -16, 10)
	p:HookScript("OnHide", function() release() end)
end

-- blizzard: own-flight-list
OW.Register({
	id = "flightlist", kind = "beside", settings = { "owFlightList" }, title = FLIGHT_MAP, name = "FlightList",
	frame = "TaxiFrame", size = { W, H },
	place = function(p, game) p:SetPoint("TOPLEFT", game, "TOPRIGHT", 4, 0) end,
	build = build, refresh = function() paint() end,
})

function HB.Test.FlightList() return { list = list, filter = filter } end
