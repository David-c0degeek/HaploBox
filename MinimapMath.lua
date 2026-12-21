-- Where a map position is on the minimap, and back: the player's map position, the
-- minimap's zoom and rotation, and whether an offset is on the visible map (round or
-- square). Shared by every part that draws pins on the minimap or reads a spot on it.
-- Not yet checked in the game: the zoom table (a "verify" item in docs/design-notes.md).
local HB = HaploBox

-- Minimap diameter in yards per zoom level (as in HereBeDragons). verify on Forever.
local OUTDOOR = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local INDOOR = { [0] = 300, 240, 180, 120, 80, 50 }
-- A map position (0..1) in world yards: the continent, then world x (north) and world y
-- (west); nil when the client cannot place it.
local function worldPos(mapID, x, y)
	if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
	local ok, continent, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
	if not ok then return end
	continent = HB.Readable(continent, "number")
	local wx, wy = HB.Finite(HB.ReadField(pos, "x", "number")), HB.Finite(HB.ReadField(pos, "y", "number"))
	if not (continent and wx and wy) then return end
	return continent, wx, wy
end

local sizes = {}  -- map sizes do not change
local function mapSize(mapID)
	if sizes[mapID] then return sizes[mapID][1], sizes[mapID][2] end
	local _, tx, ty = worldPos(mapID, 0, 0)
	local _, bx, by = worldPos(mapID, 1, 1)
	if not (tx and bx) then return end
	local w, h = math.abs(ty - by), math.abs(tx - bx)  -- world y runs along map x
	if w > 0 and h > 0 and w < math.huge and h < math.huge then
		sizes[mapID] = { w, h }
		return w, h
	end
end

-- The player's map (or the given one) and position on it (0..1), as the world map
-- counts it, or nil where the game gives none (most instances, a map the player is not on).
local function playerMapPosition(onMap)
	if IsInInstance and HB.Readable(IsInInstance(), "boolean") ~= false then return end
	if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
	local mapID = HB.Finite(HB.Readable(onMap or C_Map.GetBestMapForUnit("player"), "number"))
	if not (mapID and mapID > 0) then return end
	local pos = HB.Readable(C_Map.GetPlayerMapPosition(mapID, "player"), "table")
	local x, y = HB.Finite(pos and HB.ReadField(pos, "x", "number")), HB.Finite(pos and HB.ReadField(pos, "y", "number"))
	if not (x and y) or (x == 0 and y == 0) or x < 0 or x > 1 or y < 0 or y > 1 then return end
	return mapID, x, y
end

-- The player's map, position (0..1) and the map's size in yards, or nil.
local function playerPos()
	local mapID, x, y = playerMapPosition()
	if not mapID then return end
	local w, h = mapSize(mapID)
	if not w then return end
	return mapID, x, y, w, h
end

-- walking: not flying, swimming, falling, on a taxi or in a vehicle, dead or in an instance; a
-- state the client does not give counts as not walking
-- blizzard: guide-arrow-frame
local function no(fn, ...) return HB.Read("boolean", fn, ...) == false end
local function onFoot()
	return no(IsFlying) and no(IsSwimming) and no(IsFalling) and no(IsInInstance)
		and no(UnitOnTaxi, "player") and no(UnitInVehicle, "player") and no(UnitIsDeadOrGhost, "player")
end

local GAP = 3   -- seconds: samples further apart are no one move
local STILL = 0.5   -- yards a standing player's position may wobble between samples

-- Whether the player's move from the sample before (prev: { c, x, y, at, speed }, world yards
-- on continent c) to continent c, x, y at time now fits its own speed: false when it moved
-- farther than the larger of the two speeds allows in the time between (a ride on a boat,
-- zeppelin, lift or tram moves the player while its own speed stays 0; a teleport jumps), or
-- when the samples are more than GAP seconds apart or on two continents; nil when either speed
-- is not known (the client hides it in some places); also the speed now (yards a second), nil
-- when not known.
-- blizzard: guide-arrow
local function walked(prev, c, x, y, now)
	local ok, speed = HB.PCall(GetUnitSpeed, "player")
	speed = ok and HB.Finite(HB.Readable(speed, "number")) or nil
	if speed and speed < 0 then speed = nil end
	if not (prev and speed and prev.speed) then return nil, speed end
	local dt = now - prev.at
	if prev.c ~= c or dt <= 0 or dt > GAP then return false, speed end
	local yards, fastest = math.sqrt((x - prev.x) ^ 2 + (y - prev.y) ^ 2), math.max(prev.speed, speed)
	if fastest == 0 then return yards <= STILL, speed end   -- standing: any drift is a ride
	return yards <= fastest * dt * 1.25 + 3, speed
end

-- the player's facing in radians counter-clockwise from north; nil while it is not known
-- blizzard: guide-arrow-frame
local function facingNow() return HB.Finite(HB.Call(GetPlayerFacing)) end

-- Yards per minimap pixel, and the facing to rotate by (0 when the minimap is fixed).
-- blizzard: minimap-frame
local function minimapScale()
	if not (Minimap and Minimap.GetZoom) then return end
	local width = Minimap:GetWidth()
	if not width or width <= 0 then return end
	local yards
	if C_Minimap and C_Minimap.GetViewRadius then
		local r = C_Minimap.GetViewRadius()
		yards = type(r) == "number" and r > 0 and r * 2 or nil
	else
		local zoom = Minimap:GetZoom() or 0
		-- indoor or outdoor zoom, as HereBeDragons reads it: whichever CVar the
		-- current zoom matches; IsIndoors only when both match
		local out, inside = tonumber(HB.CVar("minimapZoom")), tonumber(HB.CVar("minimapInsideZoom"))
		local indoors
		if out ~= inside and (out == zoom or inside == zoom) then
			indoors = inside == zoom
		else
			indoors = IsIndoors and IsIndoors() or false
		end
		yards = (indoors and INDOOR or OUTDOOR)[zoom]
	end
	if not yards then return end
	local facing = 0
	if HB.CVar("rotateMinimap") == "1" then
		facing = facingNow()
		if not facing then return end
	end
	return yards / width, facing, width
end

-- Screen offset on the minimap (pixels, y up) to a map position.
local function offsetToMap(sx, sy)
	local mapID, px, py, w, h = playerPos()
	if not mapID then return end
	local ypp, f = minimapScale()
	if not ypp then return end
	local c, s = math.cos(f), math.sin(f)
	local east = (sx * c - sy * s) * ypp
	local north = (sx * s + sy * c) * ypp
	return mapID, px + east / w, py - north / h
end

-- Where the player and the minimap are now, read once per refresh. One table, filled again
-- by each call: read it before the next.
local current = {}
local function snapshot()
	local m, px, py, w, h = playerPos()
	if not m then return end
	local ypp, f, width = minimapScale()
	if not ypp then return end
	local s = current
	s.map, s.px, s.py, s.w, s.h, s.ypp = m, px, py, w, h, ypp
	s.c, s.s, s.radius = math.cos(f), math.sin(f), width / 2
	return s
end

-- A map position to a minimap offset in pixels, or nil when off this map.
local function mapToOffset(mapID, x, y, snap)
	snap = snap or snapshot()
	if not snap or snap.map ~= mapID then return end
	local east, north = (x - snap.px) * snap.w, (snap.py - y) * snap.h
	return (east * snap.c + north * snap.s) / snap.ypp, (-east * snap.s + north * snap.c) / snap.ypp
end

-- Is an offset from the minimap centre on the visible map: inside the circle on a round
-- minimap, anywhere in the frame on a square one (GetMinimapShape, the contract minimap
-- addons share; HaploBox's own minimap answers "SQUARE").
local function onMap(sx, sy, half)
	if GetMinimapShape and GetMinimapShape() == "SQUARE" then
		return math.abs(sx) <= half and math.abs(sy) <= half
	end
	return sx * sx + sy * sy <= half * half
end

-- How far from the centre a pin of the given size may float on the edge and still be
-- wholly on the minimap: half its side in from the frame on a square minimap, half its
-- diagonal in from the circle on a round one; never below 0.
local function edgeReach(half, size)
	local inset = (size or 0) / 2
	if not (GetMinimapShape and GetMinimapShape() == "SQUARE") then inset = inset * math.sqrt(2) end
	return math.max(0, half - inset)
end

-- An offset outside the visible map moved onto its edge along the same direction (the
-- circle on a round minimap, the frame on a square one), so a pin of that size stays
-- wholly on it; one on the map stays.
local function toEdge(sx, sy, half, size)
	if onMap(sx, sy, half) then return sx, sy end
	half = edgeReach(half, size)
	local reach
	if GetMinimapShape and GetMinimapShape() == "SQUARE" then
		reach = math.max(math.abs(sx), math.abs(sy))
	else
		reach = math.sqrt(sx * sx + sy * sy)
	end
	return sx * half / reach, sy * half / reach
end

-- Every frame between a part's redraws: each shown pin of these lists that has mapPos =
-- { map, x, y, edge } moves to where that spot is now, the minimap read once for all. Off
-- the visible map it goes on the edge when edge is set, else it hides (and so does its
-- tooltip); a pin of another map than the player's stays as it is until the part's next
-- redraw.
local function follow(...)
	local snap
	for k = 1, select("#", ...) do
		for _, f in ipairs((select(k, ...))) do
			local at = f.mapPos
			if at and f:IsShown() then
				snap = snap or snapshot()
				if not snap then return end
				local sx, sy = mapToOffset(at.map, at.x, at.y, snap)
				if sx then
					local inside = onMap(sx, sy, snap.radius)
					if inside or at.edge then
						if not inside then sx, sy = toEdge(sx, sy, snap.radius, f:GetWidth()) end
						f:ClearAllPoints()
						f:SetPoint("CENTER", Minimap, "CENTER", sx, sy)
					else
						f:Hide()
						if GameTooltip and GameTooltip:GetOwner() == f then GameTooltip:Hide() end
					end
				end
			end
		end
	end
end

-- The direction from px, py to tx, ty (x north, y west, as world positions) in radians
-- counter-clockwise from facing (as GetPlayerFacing gives it), the shortest turn: -pi..pi.
local function turnTo(px, py, tx, ty, facing)
	local turn = (math.atan2(ty - py, tx - px) - facing) % (2 * math.pi)
	if turn > math.pi then turn = turn - 2 * math.pi end
	return turn
end

HB.MinimapMath = { PlayerMapPosition = playerMapPosition, PlayerPos = playerPos, Snapshot = snapshot, ToOffset = mapToOffset, ToMap = offsetToMap, Inside = onMap,
	Edge = toEdge, Follow = follow, MapSize = mapSize, WorldPos = worldPos, TurnTo = turnTo, Facing = facingNow,
	OnFoot = onFoot, Walked = walked }
