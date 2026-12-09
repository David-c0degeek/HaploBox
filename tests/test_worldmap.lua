-- World map: coordinates, no fade, drag by the title, size.

local function start(db, opts)
	opts = opts or {}
	W.combat = opts.combat
	W.cvarSet = {}
	W.map = { id = 1429, x = 0.452, y = 0.331 }
	C_CVar.SetCVar = function(k, v) W.cvarSet[k] = v end
	C_CVar.GetCVarDefault = function(k) if k == "mapFade" then return "1" end end
	local w = CreateFrame("Frame", "WorldMapFrame")
	w.ScrollContainer = CreateFrame("Frame", nil, w)
	w.ScrollContainer.IsMouseOver = function() return W.mouseOnMap == true end
	w.BorderFrame = CreateFrame("Frame", nil, w)
	w.GetMapID = function() return W.shownMap or 1429 end
	w.GetNormalizedCursorPosition = function() return W.cursor and W.cursor[1], W.cursor and W.cursor[2] end
	w.IsMaximized = function() return W.maximized == true end
	w.IsProtected = function() return W.protected == true end
	w.GetScale = function(self) return self.scale or 1 end
	w.SynchronizeDisplayState = function() end
	w:SetSize(1000, 700)
	w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 16, 900)
	w:Hide()
	WorldMapFrame = w
	UpdateUIPanelPositions = function() end
	db = db or {}
	if db.modules == nil then db.modules = { worldmap = true } end
	login(db, standardTeam("Haplo"))
end

-- a frame of a drag, when one runs
local function dragTick(handle)
	local fn = handle.scripts.OnUpdate
	if fn then fn(handle, 0.02) end
end

-- the game shows the map: its OnShow, then the hooks after it
local function showMap()
	WorldMapFrame:Show()
	for _, fn in ipairs(WorldMapFrame.hooks and WorldMapFrame.hooks.OnShow or {}) do fn(WorldMapFrame) end
end

local function coordFrame()
	local f = HB.Test.WorldMap()
	return f and f.scripts and f.scripts.OnUpdate and f or nil
end

local function textOf()
	local _, text = HB.Test.WorldMap()
	return text:GetText()
end

test("world map: off by default, nothing on the map, no setting changed", function()
	start({ modules = {} })
	HB.SetOption("wmNoFade", true)
	eq(next(W.cvarSet), nil, "no setting written")
	eq(HB.Test.WorldMap(), nil, "nothing added")
end)

test("world map: coordinates of the player and, over the map, the cursor", function()
	start({ wmCoords = true })
	eq(HB.GetModule("worldmap").enabled, true, "on")
	WorldMapFrame:Show()
	local f = assert(coordFrame(), "coordinate updates")
	f.scripts.OnUpdate(f, 0.2)
	eq(textOf(), "Player 45.2, 33.1", "player only")
	W.mouseOnMap, W.cursor = true, { 0.5, 0.25 }
	f.scripts.OnUpdate(f, 0.2)
	eq(textOf(), "Player 45.2, 33.1    Cursor 50.0, 25.0", "and the cursor")
	W.shownMap = 947   -- a map the player is not on
	W.secrets = { [0.5] = true }
	f.scripts.OnUpdate(f, 0.2)
	eq(textOf(), "Player -", "no position there, a hidden cursor value left out")
	W.secrets = nil
end)

test("world map: coordinates switched off stop their updates", function()
	start({ wmCoords = true })
	HB.SetOption("wmCoords", false)
	eq(coordFrame(), nil, "no updates")
end)

test("world map: no fade holds mapFade off, the game's default back when switched off", function()
	start({ wmNoFade = true })
	eq(W.cvarSet.mapFade, "0", "no fade")
	HB.SetOption("wmNoFade", false)
	eq(W.cvarSet.mapFade, "1", "the game's default")
end)

test("world map: size and kept place on each show, the full-screen map left alone", function()
	start({ wmMove = true, wmScale = "0.8", wmPos = { 200, 800 } })
	WorldMapFrame:Show()
	showMap()
	eq(WorldMapFrame.scale, 0.8, "scaled")
	local p = WorldMapFrame.point
	eq(p[1] .. " " .. p[4] .. " " .. p[5], "TOPLEFT 250 1000", "the kept place in the map's own scale")
	W.maximized = true
	WorldMapFrame:SynchronizeDisplayState()
	eq(WorldMapFrame.scale, 1, "full screen: the game's size back")
	W.maximized = false
	UpdateUIPanelPositions(WorldMapFrame)   -- the game's minimize
	eq(WorldMapFrame.scale, 0.8, "small again: the chosen size")
	HB.SetOption("wmScale", "1")
	eq(WorldMapFrame.scale, 1, "back to the game's size")
end)

test("world map: in combat with the map protected, placing waits for the end of combat", function()
	start({ wmScale = "0.7" }, { combat = true })
	W.protected = true
	WorldMapFrame:Show()
	showMap()
	eq(WorldMapFrame.scale, nil, "not in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(WorldMapFrame.scale, 0.7, "after combat")
end)

test("world map: dragging the title moves the map and keeps its place; never when switched off", function()
	start({ wmMove = true })
	WorldMapFrame:Show()
	local _, _, handle = HB.Test.WorldMap()
	W.cursorX, W.cursorY = 500, 500
	handle.scripts.OnMouseDown(handle, "LeftButton")
	W.cursorX, W.cursorY = 540, 470
	dragTick(handle)
	handle.scripts.OnMouseUp(handle)
	local pos = HB.layout.wmPos
	eq(pos[1] .. "," .. pos[2], "56,870", "moved by the cursor")
	HB.SetOption("wmMove", false)
	handle.scripts.OnMouseDown(handle, "LeftButton")
	eq(handle.scripts.OnUpdate, nil, "no drag when switched off")
end)

test("world map: a drag stops when moving is switched off or the map goes full screen, nothing kept", function()
	start({ wmMove = true })
	showMap()
	local _, _, handle = HB.Test.WorldMap()
	eq(handle.mouse ~= false, true, "the title takes the mouse")
	W.cursorX, W.cursorY = 500, 500
	handle.scripts.OnMouseDown(handle, "LeftButton")
	HB.SetOption("wmMove", false)
	W.cursorX = 600
	dragTick(handle)
	handle.scripts.OnMouseUp(handle)
	eq(HB.layout.wmPos, nil, "not moved, nothing kept")
	eq(WorldMapFrame.point[4], 16, "the map stayed")
	eq(handle.mouse, false, "the title leaves the mouse alone while off")
	HB.SetOption("wmMove", true)
	handle.scripts.OnMouseDown(handle, "LeftButton")
	W.maximized = true
	WorldMapFrame:SynchronizeDisplayState()
	dragTick(handle)
	handle.scripts.OnMouseUp(handle)
	eq(HB.layout.wmPos, nil, "full screen: nothing kept")
	eq(handle.mouse, false, "and the title leaves the mouse alone")
end)

test("world map: a drag that moved, then made invalid, is not kept at release", function()
	start({ wmMove = true })
	showMap()
	local _, _, handle = HB.Test.WorldMap()
	local function moved()
		W.cursorX, W.cursorY = 500, 500
		handle.scripts.OnMouseDown(handle, "LeftButton")
		W.cursorX, W.cursorY = 540, 470
		dragTick(handle)
	end
	moved()
	W.maximized = true
	WorldMapFrame:SynchronizeDisplayState()
	handle.scripts.OnMouseUp(handle)
	eq(HB.layout.wmPos, nil, "full screen before release")
	W.maximized = false
	UpdateUIPanelPositions(WorldMapFrame)
	moved()
	HB.SetOption("wmMove", false)
	handle.scripts.OnMouseUp(handle)
	eq(HB.layout.wmPos, nil, "switched off before release")
	HB.SetOption("wmMove", true)
	moved()
	W.combat, W.protected = true, true
	handle.scripts.OnMouseUp(handle)
	eq(HB.layout.wmPos, nil, "combat before release")
	W.combat, W.protected = false, false
	moved()
	W.maximized = true
	WorldMapFrame:SynchronizeDisplayState()
	W.maximized = false
	UpdateUIPanelPositions(WorldMapFrame)
	handle.scripts.OnMouseUp(handle)
	eq(HB.layout.wmPos, nil, "full screen and back before release: that drag ended")
	moved()
	assert(HB.Profiles.New("B"), "a profile")
	HB.Profiles.Pick("B")
	handle.scripts.OnMouseUp(handle)
	eq(HB.layout.wmPos, nil, "another layout before release")
end)

test("world map: a profile switch that changes the size scales the shown map once", function()
	start({ wmScale = "0.8" })
	showMap()
	HB.Profiles.New("Big")
	HaploBoxDB.profiles.Big.wmScale = "0.6"
	local calls, real = 0, WorldMapFrame.SetScale
	WorldMapFrame.SetScale = function(self, s) calls = calls + 1 return real(self, s) end
	HB.Profiles.Pick("Big")
	eq(WorldMapFrame.scale, 0.6, "the new size")
	eq(calls, 1, "scaled once")
end)
