-- Gathering nodes: followers' markers, node skills, remembered places, sparkles, compass and arrow.
-- The module is off by default; these tests switch it on in the saved settings.
local baseLogin = login
local function login(db, team)
	db = db or {}
	db.modules = db.modules or {}
	if db.modules.nodes == nil then db.modules.nodes = true end
	baseLogin(db, team)
end

local MAP = 1429
local function where(x, y) W.map = { id = MAP, x = x or 0.5, y = y or 0.5, w = 3000, h = 2000 } end

local function asFollower(db)
	W.me = "Elya"
	party("Haplo", "Nyra")
	login(db or {}, standardTeam("Haplo"))
	where()
end

local function asLeader(db)
	party("Elya", "Nyra")
	login(db or {}, standardTeam("Haplo"))
	where()
end

local function reports() return sentMatching("^N|", "WHISPER") end

local function gather(guid, name, spell, ok)
	fire("UNIT_SPELLCAST_SENT", "player", name, guid, spell or 2366)
	if ok == false then
		fire("UNIT_SPELLCAST_FAILED", "player", guid, spell or 2366)
	else
		fire("UNIT_SPELLCAST_SUCCEEDED", "player", guid, spell or 2366)
	end
end

local function N(kind, x, y, src, ago, name)
	return string.format("N|%s|%d|%d|%d|%s|%d|%s", kind, MAP, x, y, src, GetServerTime() - (ago or 0), name)
end

test("hovering a known node on the minimap reports it to the leader only", function()
	asFollower()
	hoverMinimap("Peacebloom", 30, 0)  -- 30 px east: 100 yards at zoom 0
	advance(2)
	local r = reports()
	eq(#r, 1, "one report")
	eq(r[1].target, "Haplo", "to the leader")
	eq(r[1].msg, "N|h|1429|5333|5000|h|" .. GetServerTime() - 2 .. "|Peacebloom", "type, map, position, source, time, name")
	eq(#sentMatching("^N|", "PARTY"), 0, "never to the group")
end)

test("WoW Forever: a tooltip anchored to UIParent counts only while the cursor is on the round minimap", function()
	asFollower()
	W.minimapScale = 1.25
	hoverMinimap("Earthroot", 30, 0, "UIParent")
	advance(2)
	eq(#reports(), 1, "reported")
	assert(reports()[1].msg:find("^N|h|1429|5333|5000|h|"), reports()[1].msg)
	hoverMinimap("Peacebloom", 200, 0, "UIParent")    -- off the minimap
	hoverMinimap("Silverleaf", 65, 65, "UIParent")    -- in the frame's corner, outside the circle
	local other = CreateFrame("Button", "SomeButton")
	hoverMinimap("Mageroyal", 10, 0, other)          -- a minimap button's own tooltip
	advance(3)
	eq(#reports(), 1, "none of those")
	hoverMinimap("Briarthorn", 0, 30, "UIParent", true)  -- the text arrives through SetText
	advance(2)
	eq(#reports(), 2, "SetText path")
end)

test("WoW Forever: a mouse-over test that wrongly says no cannot stop a hover inside the circle", function()
	asFollower()
	Minimap.IsMouseOver = function() return false end  -- as seen in the game: false at dx 4, dy -1
	MouseIsOver = function() return false end
	hoverMinimap("Earthroot", 4, -1, "UIParent")
	advance(2)
	eq(#reports(), 1, "reported")
	hoverMinimap("Peacebloom", 200, 0, "UIParent")
	hoverMinimap("Silverleaf", 65, 65, "UIParent")
	advance(3)
	eq(#reports(), 1, "outside the circle: nothing")
end)

test("a hidden minimap, or one under a hidden parent, never counts", function()
	asFollower({ debug = true })
	Minimap:Hide()
	hoverMinimap("Earthroot", 30, 0, "UIParent")
	Minimap:Show()
	W.minimapParentHidden = true
	hoverMinimap("Peacebloom", 0, 30, "UIParent")
	advance(3)
	eq(#reports(), 0, "nothing")
	eq(printedMatching("the minimap is hidden"), 1, "said, once per 5 s")
	W.minimapParentHidden = false
	hoverMinimap("Peacebloom", 0, 30, "UIParent")
	advance(2)
	eq(#reports(), 1, "visible again")
end)

test("debug says why a minimap hover was dropped, without spam", function()
	asFollower({ debug = true })
	hoverMinimap("Hogger", 30, 0, "UIParent")       -- any other tooltip: silent
	eq(printedMatching("minimap hover"), 0, "nothing for unrelated UIParent tooltips")
	hoverMinimap("Hogger", 30, 0)                   -- owned by the minimap: say so
	hoverMinimap("Hogger", 30, 0)
	eq(printedMatching("no known herb or ore"), 1, "once")
	W.map = nil
	hoverMinimap("Earthroot", 30, 0, "UIParent")
	eq(printedMatching("no map position here %(Earthroot%)"), 1, "no position, named")
	hoverMinimap("Earthroot", 65, 65, "UIParent")    -- the frame's corner: outside the circle
	hoverMinimap("Earthroot", 66, 64, "UIParent")
	eq(printedMatching("outside the visible minimap %(dx 65, dy 65, half width 70%)"), 1, "outside, with offsets, once")
	Minimap:Hide()
	hoverMinimap("Earthroot", 30, 0, "UIParent")
	eq(printedMatching("the minimap is hidden %(Earthroot%)"), 1, "hidden, named")
end)

test("WoW Forever's marker before a node name is removed; learned names keep every letter", function()
	asFollower()
	hoverMinimap("\226\150\190 Silverleaf", 30, 0, "UIParent")
	hoverMinimap("\226\128\162 Copper Vein", 0, 30, "UIParent")
	advance(3)
	eq(#reports(), 2, "both reported")
	assert(reports()[1].msg:find("|Silverleaf$"), reports()[1].msg)
	assert(reports()[2].msg:find("|Copper Vein$"), reports()[2].msg)
	local accented = "\195\137lune"  -- learned, starts with a non-ASCII letter
	HB.db.nodeNames = HB.db.nodeNames or {}
	HB.db.nodeNames[accented] = "h"
	hoverMinimap("\226\150\190 " .. accented, 0, -30, "UIParent")
	advance(2)
	eq(#reports(), 3, "reported")
	assert(reports()[3].msg:find("|" .. accented .. "$"), "name kept whole")
	eq(HB.Test.NodeCleanName("x Silverleaf"), "x Silverleaf", "other prefixes stay")
end)

test("a rotating minimap is turned back to north", function()
	asFollower()
	W.rotate, W.facing = true, math.pi / 2  -- facing west: up on the minimap is west
	hoverMinimap("Copper Vein", 0, 30)
	advance(2)
	assert(reports()[1].msg:find("^N|o|1429|4667|5000|h|"), reports()[1].msg)
end)

test("a rotating minimap with an unreadable facing places nothing", function()
	asFollower()
	W.rotate, W.facing = true, math.huge
	hoverMinimap("Copper Vein", 0, 30)
	advance(2)
	eq(#reports(), 0, "no place from a facing that cannot be read")
end)

test("facing south turns the minimap half way", function()
	asFollower()
	W.rotate, W.facing = true, math.pi  -- up on the minimap is south
	hoverMinimap("Copper Vein", 30, 0)   -- right of the player is west
	advance(2)
	assert(reports()[1].msg:find("^N|o|1429|4667|5000|h|"), reports()[1].msg)
end)

test("indoor zoom uses the indoor scale; the client's view radius wins when it has one", function()
	asFollower()
	W.zoom, W.inZoom, W.outZoom = 3, 3, 0  -- indoors at zoom 3: 120 yards across
	hoverMinimap("Peacebloom", 35, 0)       -- a quarter of the width: 30 yards east
	advance(2)
	assert(reports()[1].msg:find("^N|h|1429|5100|5000|h|"), reports()[1].msg)
	C_Minimap = { GetViewRadius = function() return 140 end }  -- 280 yards across
	hoverMinimap("Silverleaf", 35, 0)       -- 70 yards east
	advance(2)
	assert(reports()[2].msg:find("^N|h|1429|5233|5000|h|"), reports()[2].msg)
end)

test("unknown tooltip text, instances and missing positions report nothing", function()
	asFollower()
	hoverMinimap("Hogger", 30, 0)
	W.instance = true
	hoverMinimap("Peacebloom", 30, 0)
	W.instance = false
	W.map = nil
	hoverMinimap("Silverleaf", 30, 0)
	advance(3)
	eq(#reports(), 0, "nothing")
end)

test("several names in one tooltip, sent one per second, the same one only once a minute", function()
	asFollower()
	hoverMinimap("|TInterface\\x:0|tPeacebloom\nSilverleaf", 30, 0)
	hoverMinimap("Peacebloom", 30, 0)
	advance(0.5)
	eq(#reports(), 1, "first at once")
	advance(1)
	eq(#reports(), 2, "second a second later, no repeat")
	advance(5)
	eq(#reports(), 2, "still no repeat")
end)

test("gathering reports and learns the node only when that exact cast succeeds", function()
	asFollower()
	gather("Cast-1", "Strange Herb", 2366, false)  -- failed
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 2366)  -- a success with another GUID
	advance(2)
	eq(#reports(), 0, "nothing from a failed or unmatched cast")
	gather("Cast-3", "Strange Herb")
	advance(2)
	eq(reports()[1].msg, "N|h|1429|5000|5000|g|" .. GetServerTime() - 2 .. "|Strange Herb", "gathered here")
	eq(HB.db.nodeNames["Strange Herb"], "h", "learned")
	hoverMinimap("Strange Herb", 0, 30)
	advance(2)
	eq(#reports(), 2, "learned name now counts on hover")
end)

test("a new cast replaces a pending one", function()
	asFollower()
	fire("UNIT_SPELLCAST_SENT", "player", "Peacebloom", "Cast-1", 2366)
	fire("UNIT_SPELLCAST_SENT", "player", "Mob", "Cast-2", 133)
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 2366)
	advance(2)
	eq(#reports(), 0, "old cast no longer pending")
end)

test("sharing off stops at once, also for queued reports", function()
	asFollower()
	hoverMinimap("Peacebloom\nSilverleaf\nEarthroot", 30, 0)
	advance(0.1)
	eq(#reports(), 1, "first sent")
	HB.SetOption("nodeShare", false)
	advance(5)
	eq(#reports(), 1, "nothing more")
	hoverMinimap("Briarthorn", 30, 0)
	advance(2)
	eq(#reports(), 1, "nothing new")
end)

test("queued reports go to whoever leads when they are sent", function()
	asFollower()
	hoverMinimap("Peacebloom\nSilverleaf", 30, 0)
	advance(0.1)
	HaploBoxTeam.leader = "Nyra"
	advance(2)
	local r = reports()
	eq(#r, 2, "both")
	eq(r[1].target, "Haplo", "first to the old leader")
	eq(r[2].target, "Nyra", "second to the new one")
end)

test("no reports solo, in a raid, or on the leader", function()
	asFollower()
	W.raid = true
	hoverMinimap("Peacebloom", 30, 0)
	W.raid = false
	W.units = {}
	hoverMinimap("Peacebloom", 30, 0)
	advance(2)
	eq(#reports(), 0, "none")
	W.me = "Haplo"
	asLeader()
	hoverMinimap("Peacebloom", 30, 0)
	advance(2)
	eq(#reports(), 0, "leader sends none")
end)

test("the leader shows a marker where it was seen, by whom and how long ago", function()
	asLeader()
	addon("Elya", N("h", 5333, 5000, "h", 120, "Peacebloom"), "WHISPER")
	local pins = HB.Test.NodePinsShown()
	eq(#pins, 1, "one pin")
	local pt = pins[1].point
	assert(math.abs(pt[4] - 30) < 0.1, "30 px east, got " .. tostring(pt[4]))
	assert(math.abs(pt[5]) < 1e-6, "same height")
	HB.Test.NodePinTooltip(pins[1])
	eq(GameTooltip.text, "Peacebloom", "name")
	local last = GameTooltip.lines[#GameTooltip.lines]
	assert(last:find("seen by Elya 2 min ago, may be gone"), last)
end)

test("reports are checked: format, age, future, sender, leader, channel", function()
	asLeader()
	addon("Elya", N("h", 5333, 5000, "h", 11 * 60, "Peacebloom"), "WHISPER")  -- older than 10 min
	addon("Elya", N("h", 5333, 5000, "h", -120, "Peacebloom"), "WHISPER")    -- 2 min in the future
	addon("Elya", N("h", 5333, 5000, "h", 0, "Peace\nbloom"), "WHISPER")
	addon("Elya", N("x", 5333, 5000, "h", 0, "Peacebloom"), "WHISPER")
	addon("Elya", N("h", 20000, 5000, "h", 0, "Peacebloom"), "WHISPER")
	addon("Mallory", N("h", 5333, 5000, "h", 0, "Peacebloom"), "WHISPER")
	addon("Elya", N("h", 5333, 5000, "h", 0, "Peacebloom"), "PARTY")
	eq(#HB.Test.NodeMarkers(), 0, "all refused")
	W.me = "Nyra"
	asFollower()
	addon("Elya", N("h", 5333, 5000, "h", 0, "Peacebloom"), "WHISPER")
	eq(#HB.Test.NodeMarkers(), 0, "a follower keeps none")
end)

test("nearby reports merge; gathering removes the marker; an older hover cannot bring it back", function()
	asLeader()
	addon("Elya", N("h", 5333, 5000, "h", 300, "Peacebloom"), "WHISPER")
	addon("Nyra", N("h", 5340, 5005, "h", 60, "Peacebloom"), "WHISPER")
	eq(#HB.Test.NodeMarkers(), 1, "merged")
	eq(HB.Test.NodeMarkers()[1].by, "Nyra", "newest sighting kept")
	addon("Nyra", N("h", 5335, 5000, "g", 30, "Peacebloom"), "WHISPER")
	eq(#HB.Test.NodeMarkers(), 0, "gathered")
	addon("Elya", N("h", 5333, 5000, "h", 200, "Peacebloom"), "WHISPER")  -- seen before the gather, arrived late
	eq(#HB.Test.NodeMarkers(), 0, "not brought back")
	addon("Elya", N("h", 5333, 5000, "h", 0, "Peacebloom"), "WHISPER")    -- seen after the gather
	eq(#HB.Test.NodeMarkers(), 1, "seen again after it")
end)

test("markers expire, herbs and ore can be hidden, and only this map shows", function()
	asLeader()
	addon("Elya", N("h", 5333, 5000, "h", 0, "Peacebloom"), "WHISPER")
	addon("Elya", N("o", 4667, 5000, "h", 0, "Copper Vein"), "WHISPER")
	eq(#HB.Test.NodePinsShown(), 2, "both")
	HB.SetOption("nodeOre", false)
	eq(#HB.Test.NodePinsShown(), 1, "ore hidden")
	W.map.id = 1430
	HB.RefreshNodePins()
	eq(#HB.Test.NodePinsShown(), 0, "other map")
	W.map.id = MAP
	W.now = W.now + 11 * 60
	HB.RefreshNodePins()
	eq(#HB.Test.NodeMarkers(), 0, "expired")
	eq(#HB.Test.NodePinsShown(), 0, "no pins")
end)

test("a gather while markers are hidden still removes the marker", function()
	asLeader()
	addon("Elya", N("h", 5333, 5000, "h", 60, "Peacebloom"), "WHISPER")
	HB.SetOption("nodeShow", false)
	eq(#HB.Test.NodePinsShown(), 0, "hidden")
	addon("Nyra", N("h", 5333, 5000, "g", 30, "Peacebloom"), "WHISPER")
	HB.SetOption("nodeShow", true)
	eq(#HB.Test.NodeMarkers(), 0, "gathered while hidden")
	eq(#HB.Test.NodePinsShown(), 0, "no pin")
end)

test("one refresh reads the map once, however many markers", function()
	asLeader()
	for i = 1, 50 do addon("Elya", N("h", 5000 + i * 40, 5000, "h", 0, "Peacebloom"), "WHISPER") end
	local calls, real = 0, C_Map.GetPlayerMapPosition
	C_Map.GetPlayerMapPosition = function(...) calls = calls + 1 return real(...) end
	HB.RefreshNodePins()
	C_Map.GetPlayerMapPosition = real
	eq(calls, 1, "one position read")
end)

test("on a square minimap the corners count, for hovers and for pins", function()
	GetMinimapShape = function() return "SQUARE" end
	asFollower()
	hoverMinimap("Silverleaf", 65, 65, "UIParent")    -- the frame's corner: on a square map
	advance(2)
	eq(#reports(), 1, "a corner hover is reported")
	GetMinimapShape = nil
end)

test("the leader's pins fill a square minimap's corners, not a round one's", function()
	asLeader()
	addon("Elya", N("h", 5722, 3917, "h", 0, "Peacebloom"), "WHISPER")  -- 65 px east and north
	eq(#HB.Test.NodePinsShown(), 0, "round: the corner is off the map")
	GetMinimapShape = function() return "SQUARE" end
	HB.RefreshNodePins()
	eq(#HB.Test.NodePinsShown(), 1, "square: shown in the corner")
	GetMinimapShape = nil
end)

test("between redraws a gathering pin moves with the leader every frame, and hides off the map", function()
	asLeader()
	addon("Elya", N("h", 5050, 5000, "h", 0, "Peacebloom"), "WHISPER")
	local pin = HB.Test.NodePinsShown()[1]
	eq(tostring(pin.icon.snap) .. ":" .. tostring(pin.icon.snapBias), "false:0", "drawn off the pixel grid")
	local x0 = pin.point[4]
	local u = HB.Test.NodePinsUpdater()
	W.map.x = W.map.x + 0.0025
	u.scripts.OnUpdate(u, 0.01)
	near(pin.point[4], x0 / 2, "moved half way in one frame")
	W.map.x = W.map.x - 0.1   -- 315 yards east of the leader
	u.scripts.OnUpdate(u, 0.01)
	eq(pin:IsShown(), false, "off the minimap: hidden until the next redraw")
end)

test("a marker out of minimap range is not drawn", function()
	asLeader()
	addon("Elya", N("h", 6000, 5000, "h", 0, "Peacebloom"), "WHISPER")  -- 300 yards east
	eq(#HB.Test.NodeMarkers(), 1, "kept")
	eq(#HB.Test.NodePinsShown(), 0, "outside the minimap")
end)

test("debug traces a report end to end; sent only once the game took it", function()
	asFollower({ debug = true })
	W.sendResults = { 3, 3 }  -- the whisper is held back in Core's queue first
	hoverMinimap("Earthroot", 30, 0, "UIParent")
	advance(0.1)
	eq(printedMatching("node: queued Earthroot at 0%.533, 0%.500 %(map 1429%)"), 1, "queued")
	eq(printedMatching("node: sent Earthroot"), 0, "not sent while throttled")
	advance(5)
	eq(printedMatching("node: sent Earthroot to Haplo"), 1, "sent once the game took it")
	hoverMinimap("Earthroot", 30, 0, "UIParent")
	eq(printedMatching("already queued within a minute"), 1, "repeat said")
end)

test("a failing send is reported as failed, not as sent", function()
	asFollower({ debug = true })
	W.sendResults = { 3, 3, 3, 3, 3, 3 }
	hoverMinimap("Earthroot", 30, 0, "UIParent")
	advance(10)
	eq(printedMatching("node: sending Earthroot to Haplo failed"), 1, "failed")
	eq(printedMatching("node: sent "), 0, "never claimed sent")
	hoverMinimap("Earthroot", 30, 0, "UIParent")
	eq(printedMatching("already queued within a minute"), 1, "the repeat does not claim a send")
	eq(printedMatching("already sent"), 0, "no false sent")
end)

test("an error in the hover code shows under debug instead of vanishing", function()
	asFollower({ debug = true })
	local real = C_Map.GetBestMapForUnit
	C_Map.GetBestMapForUnit = function() error("boom") end
	hoverMinimap("Earthroot", 30, 0, "UIParent")
	C_Map.GetBestMapForUnit = real
	eq(printedMatching("minimap hover: error .*boom"), 1, "error shown")
	eq(printedMatching("node: queued"), 0, "nothing claimed")
end)

test("the leader says what it did with each report", function()
	asLeader({ debug = true })
	addon("Elya", N("h", 5333, 5000, "h", 0, "Peacebloom"), "WHISPER")
	eq(printedMatching("node: Peacebloom from Elya stored %(1 markers%)"), 1, "stored")
	addon("Elya", N("h", 5333, 5000, "h", 11 * 60, "Peacebloom"), "WHISPER")
	eq(printedMatching("too old or in the future %(age 660 s%)"), 1, "age given")
	addon("Nyra", N("h", 5333, 5000, "g", 0, "Peacebloom"), "WHISPER")
	eq(printedMatching("node: Peacebloom gathered by Nyra"), 1, "gather")
	party("Nyra")
	addon("Elya", N("h", 5333, 5000, "h", 0, "Peacebloom"), "WHISPER")
	eq(printedMatching("ignored: not in my group"), 1, "not in group")
end)

test("with debug off the trace prints nothing", function()
	asFollower()
	hoverMinimap("Earthroot", 30, 0, "UIParent")
	advance(2)
	eq(printedMatching("node:"), 0, "silent")
end)

-- the shown tooltip's text changes without OnShow or SetText (as on WoW Forever)
local function nativeHover(text, px, py, seconds)
	local s = W.minimapScale or 1
	W.cursorX, W.cursorY = (Minimap.cx + px) * s, (Minimap.cy + py) * s
	GameTooltip.owner = UIParent
	GameTooltipTextLeft1.text = text
	local runs = 0
	for _ = 1, math.floor((seconds or 0.3) / 0.02) do
		advance(0.02)
		for _, fn in ipairs((GameTooltip.hooks or {}).OnUpdate or {}) do fn(GameTooltip, 0.02) runs = runs + 1 end
	end
	return runs
end

test("a minimap tooltip whose text changes natively is read while shown", function()
	asFollower()
	GetMouseFoci = function() return { Minimap } end
	nativeHover("Peacebloom", 30, 0)
	advance(2)
	eq(#reports(), 1, "reported without OnShow or SetText")
	assert(reports()[1].msg:find("|Peacebloom$"), reports()[1].msg)
end)

test("a node hovered in the world is reported where the player stands; other frames do not count", function()
	asFollower({ debug = true })
	where(0.4, 0.6)
	GetMouseFoci = function() return { WorldFrame } end
	hoverMinimap("Earthroot", 300, -200, "UIParent")   -- far from the minimap: the world
	GetMouseFoci = function() return {} end              -- nothing under the mouse: the world too
	hoverMinimap("Silverleaf", 500, 0, "UIParent")
	advance(3)
	local r = reports()
	eq(#r, 2, "both")
	assert(r[1].msg:find("^N|h|" .. MAP .. "|4000|6000|w|%d+|Earthroot$"), r[1].msg)
	assert(r[2].msg:find("|w|%d+|Silverleaf$"), r[2].msg)
	local bag = CreateFrame("Frame", "ContainerFrame1")
	GetMouseFoci = function() return { bag } end
	hoverMinimap("Peacebloom", 30, 0, "UIParent")
	advance(2)
	eq(#reports(), 2, "another frame: nothing")
	eq(printedMatching("over another frame %(ContainerFrame1%) %(Peacebloom%)"), 1, "other frame said")
	local pin = CreateFrame("Frame", nil, Minimap)  -- a pin on the minimap counts as the minimap
	GetMouseFoci = function() return { pin } end
	hoverMinimap("Peacebloom", 30, 0, "UIParent")
	advance(2)
	eq(#reports(), 3, "pin on the minimap")
	assert(reports()[3].msg:find("|h|%d+|Peacebloom$"), "an exact minimap sighting")
end)

test("walking while hovering one node in the world leaves no trail", function()
	asFollower({ debug = true })
	GetMouseFoci = function() return { WorldFrame } end
	for step = 0, 20 do
		where(0.5 + step * 0.002, 0.5)   -- farther than the leader's merge distance each few steps
		nativeHover("Earthroot", 0, 0, 1)
	end
	advance(3)
	eq(#reports(), 1, "one report within 30 seconds")
	assert(printedMatching("hovered in the world again within 30 seconds") >= 1, "said")
	advance(10)
	where(0.6, 0.5)
	nativeHover("Earthroot", 0, 0, 1.5)
	advance(3)
	eq(#reports(), 2, "again after the cooldown")
end)

test("a secret tooltip is never read; on the minimap debug says so", function()
	asFollower({ debug = true })
	local secretText = "Peacebloom"
	W.secrets = { [secretText] = true }
	GetMouseFoci = function() return { Minimap } end
	hoverMinimap(secretText, 30, 0, "UIParent")
	GetMouseFoci = function() return { WorldFrame } end
	hoverMinimap(secretText, 300, 0, "UIParent")
	nativeHover(secretText, 30, 0, 1)
	advance(3)
	eq(#reports(), 0, "nothing")
	eq(printedMatching("minimap tooltip is secret on this client"), 1, "said once, for the minimap only")
end)

test("the leader marks world sightings as near, until an exact one merges in", function()
	asLeader()
	addon("Elya", N("h", 5000, 5000, "w", 0, "Earthroot"), "WHISPER")
	local m = HB.Test.NodeMarkers()[1]
	eq(m.src, "w", "approximate")
	addon("Nyra", N("h", 5010, 5000, "h", 0, "Earthroot"), "WHISPER")
	eq(#HB.Test.NodeMarkers(), 1, "merged")
	eq(HB.Test.NodeMarkers()[1].src, "h", "exact now")
	eq(HB.Test.NodeMarkers()[1].x, 0.501, "at the exact sighting's place")
	addon("Elya", N("h", 5005, 5000, "w", 0, "Earthroot"), "WHISPER")
	eq(HB.Test.NodeMarkers()[1].src, "h", "stays exact")
	eq(HB.Test.NodeMarkers()[1].x, 0.501, "a rough sighting does not move it")
end)

test("a missing, failing or odd focus API falls back to the minimap circle", function()
	asFollower()
	GetMouseFoci = function() error("nope") end
	hoverMinimap("Earthroot", 30, 0, "UIParent")
	GetMouseFoci = function() return "odd" end
	hoverMinimap("Silverleaf", 0, 30, "UIParent")
	GetMouseFoci = nil
	hoverMinimap("Peacebloom", 0, -30, "UIParent")
	hoverMinimap("Copper Vein", 200, 0, "UIParent")  -- outside the circle: still not
	advance(4)
	eq(#reports(), 3, "three inside the circle")
end)

test("the same tooltip becomes valid when the mouse moves onto the minimap; reading is throttled", function()
	asFollower()
	local bag = CreateFrame("Frame", "ContainerFrame1")
	GetMouseFoci = function() return { bag } end
	local runs = nativeHover("Earthroot", 30, 0, 2)
	advance(1)
	eq(#reports(), 0, "another frame: nothing")
	GetMouseFoci = function() return { Minimap } end
	nativeHover("Earthroot", 30, 0, 1.5)
	advance(2)
	eq(#reports(), 1, "on the minimap within a second or so")
	assert(runs >= 90, "OnUpdate ran every frame")
	nativeHover("Earthroot", 30, 0, 10)
	advance(2)
	eq(#reports(), 1, "no repeat report within a minute")
end)

-- a secret value that fails on any use except identity: never read, joined or keyed
local function opaqueSecret()
	local p = setmetatable({}, {
		__index = function() error("secret indexed") end,
		__tostring = function() error("secret turned into text") end,
		__concat = function() error("secret joined") end,
		__eq = function() error("secret compared") end,
		__len = function() error("secret measured") end,
		__call = function() error("secret called") end,
	})
	W.secrets = { [p] = true }
	return p
end

test("unknown minimap icons: off by default; on, a secret minimap tooltip sends only \"?\" and the spot", function()
	asFollower({ debug = true })
	local s = opaqueSecret()
	GetMouseFoci = function() return { Minimap } end
	hoverMinimap(s, 30, 0, "UIParent")
	advance(2)
	eq(#reports(), 0, "off by default")
	eq(printedMatching("minimap tooltip is secret on this client"), 1, "the hint as before")
	asFollower({ debug = true, nodeUnknown = true })
	s = opaqueSecret()
	GetMouseFoci = function() return { Minimap } end
	hoverMinimap(s, 30, 0, "UIParent")
	nativeHover(s, 30, 0, 1)
	advance(2)
	local r = reports()
	eq(#r, 1, "one report, also with the tooltip read again natively")
	eq(r[1].msg, "N|u|1429|5333|5000|h|" .. GetServerTime() - 2 .. "|?", "kind u, the hovered spot, name ?")
	eq(printedMatching("error"), 0, "the secret was never used")
	eq(printedMatching("unknown minimap icon reported"), 1, "debug says so")
end)

test("unknown minimap icons: the world, no focus API, outside the circle or not sharing send nothing", function()
	asFollower({ nodeUnknown = true })
	local s = opaqueSecret()
	GetMouseFoci = function() return { WorldFrame } end
	hoverMinimap(s, 30, 0, "UIParent")
	GetMouseFoci = nil
	hoverMinimap(s, 0, 30, "UIParent")
	GetMouseFoci = function() return { Minimap } end
	hoverMinimap(s, 200, 0, "UIParent")
	HB.db.nodeShare = false
	hoverMinimap(s, 0, -30, "UIParent")
	advance(4)
	eq(#reports(), 0, "nothing")
	eq(printedMatching("error"), 0, "no error")
end)

test("the leader checks unknown reports and shows them as ?", function()
	asLeader()
	where(0.48, 0.5)  -- 60 yards from the markers: arriving would clear a ?
	for _, bad in ipairs({ N("u", 5000, 5000, "h", 0, "Peacebloom"), N("h", 5000, 5000, "h", 0, "?"),
		N("u", 5000, 5000, "g", 0, "?"), N("u", 5000, 5000, "w", 0, "?") }) do
		addon("Elya", bad, "WHISPER")
	end
	eq(#HB.Test.NodeMarkers(), 0, "named unknowns, ? as a name, unknown gathers and world unknowns refused")
	addon("Elya", N("u", 5000, 5000, "h", 0, "?"), "WHISPER")
	addon("Nyra", N("u", 5005, 5000, "h", 0, "?"), "WHISPER")
	eq(#HB.Test.NodeMarkers(), 1, "stored, nearby merged")
	local m = HB.Test.NodeMarkers()[1]
	eq(m.kind, "u", "kind")
	eq(m.name, "?", "name")
	HB.SetOption("nodeHerbs", false)
	HB.SetOption("nodeOre", false)
	eq(#HB.Test.NodePinsShown(), 1, "shown although herbs and ore are hidden")
	eq(HB.Test.NodePinsShown()[1].icon.texture, "Interface\\Icons\\INV_Misc_QuestionMark", "a question mark")
	HB.SetOption("nodeUnknownShow", false)
	eq(#HB.Test.NodePinsShown(), 0, "hidden on its own")
end)

test("a named sighting replaces an unknown one; an unknown never downgrades a named one", function()
	asLeader()
	where(0.48, 0.5)  -- 60 yards from the markers: arriving would clear a ?
	addon("Elya", N("u", 5000, 5000, "h", 0, "?"), "WHISPER")
	addon("Nyra", N("h", 5005, 5000, "w", 0, "Earthroot"), "WHISPER")
	eq(#HB.Test.NodeMarkers(), 1, "one marker")
	eq(HB.Test.NodeMarkers()[1].name, "Earthroot", "named now")
	addon("Elya", N("u", 5003, 5000, "h", 0, "?"), "WHISPER")
	eq(#HB.Test.NodeMarkers(), 1, "no ? added beside it")
	eq(HB.Test.NodeMarkers()[1].kind, "h", "still a herb")
end)

test("a gather removes an unknown marker, and an older unknown cannot bring it back", function()
	asLeader()
	where(0.48, 0.5)  -- 60 yards from the markers: arriving would clear a ?
	addon("Elya", N("u", 5000, 5000, "h", 30, "?"), "WHISPER")
	addon("Nyra", N("h", 5005, 5000, "g", 10, "Earthroot"), "WHISPER")
	eq(#HB.Test.NodeMarkers(), 0, "gathered")
	addon("Elya", N("u", 5002, 5000, "h", 20, "?"), "WHISPER")
	eq(#HB.Test.NodeMarkers(), 0, "an unknown seen before the gather stays gone")
	addon("Elya", N("u", 5002, 5000, "h", 0, "?"), "WHISPER")
	eq(#HB.Test.NodeMarkers(), 1, "a newer one shows (the node may have come back)")
end)

test("unknown icons need the visible round minimap also when the minimap owns the tooltip", function()
	asFollower({ nodeUnknown = true })
	local s = opaqueSecret()
	GetMouseFoci = nil
	hoverMinimap(s, 200, 0)             -- owner Minimap, far outside
	hoverMinimap(s, 60, 60)             -- owner Minimap, a corner of the frame
	Minimap.shown = false
	hoverMinimap(s, 10, 0)              -- owner Minimap, hidden
	Minimap.shown = true
	advance(4)
	eq(#reports(), 0, "nothing")
	hoverMinimap(s, 10, 0)              -- owner Minimap, inside: counts even without a focus API
	advance(2)
	eq(#reports(), 1, "inside")
end)

test("a rejected old named sighting leaves a newer unknown marker alone", function()
	asLeader()
	where(0.48, 0.5)  -- 60 yards from the markers: arriving would clear a ?
	addon("Nyra", N("h", 5000, 5000, "g", 50, "Earthroot"), "WHISPER")
	addon("Elya", N("u", 5003, 5000, "h", 40, "?"), "WHISPER")
	eq(#HB.Test.NodeMarkers(), 1, "newer ? shows")
	addon("Elya", N("h", 5002, 5000, "h", 55, "Earthroot"), "WHISPER")
	eq(#HB.Test.NodeMarkers(), 1, "old named report rejected, ? kept")
	eq(HB.Test.NodeMarkers()[1].kind, "u", "still ?")
end)

test("a follower sends at most one ? every 15 seconds", function()
	asFollower({ nodeUnknown = true, debug = true })
	local s = opaqueSecret()
	GetMouseFoci = function() return { Minimap } end
	hoverMinimap(s, 30, 0, "UIParent")
	advance(5)
	hoverMinimap(s, 0, 30, "UIParent")
	advance(9.9)
	hoverMinimap(s, -30, 0, "UIParent")
	advance(2)
	eq(#reports(), 1, "one within 15 seconds")
	eq(printedMatching("another %? within 15 seconds"), 2, "said why")
	hoverMinimap(s, 0, -30, "UIParent")
	advance(2)
	eq(#reports(), 2, "allowed again after 15 seconds")
end)

test("? markers: 2 minutes, merged when close, at most 3, named markers keep 10 minutes", function()
	asLeader()
	where(0.48, 0.5)
	addon("Elya", N("u", 5000, 5000, "h", 0, "?"), "WHISPER")
	addon("Nyra", N("u", 5100, 5000, "h", 0, "?"), "WHISPER")
	eq(#HB.Test.NodeMarkers(), 1, "close ? merge")
	addon("Elya", N("h", 5000, 6000, "h", 0, "Peacebloom"), "WHISPER")
	W.now = W.now + 121
	HB.RefreshNodePins()
	eq(#HB.Test.NodeMarkers(), 1, "? gone after 2 minutes")
	eq(HB.Test.NodeMarkers()[1].name, "Peacebloom", "the herb stays")
	addon("Elya", N("u", 5000, 5000, "h", 130, "?"), "WHISPER")
	eq(#HB.Test.NodeMarkers(), 1, "a ? older than 2 minutes is refused")
	HB.ClearNodeMarkers()
	for i, ago in ipairs({ 40, 30, 20, 10 }) do
		addon("Elya", N("u", 5000, 5000 + i * 300, "h", ago, "?"), "WHISPER")
	end
	eq(#HB.Test.NodeMarkers(), 3, "at most 3")
	for _, m in ipairs(HB.Test.NodeMarkers()) do assert(GetServerTime() - m.t <= 30, "the newest stay") end
end)

test("the leader arriving within 25 yards clears a ?, not a named marker", function()
	asLeader()
	where(0.4, 0.5)
	addon("Elya", N("u", 5090, 5000, "h", 0, "?"), "WHISPER")
	addon("Elya", N("h", 5000, 5300, "h", 0, "Peacebloom"), "WHISPER")  -- far enough not to replace the ?
	where(0.5, 0.5)            -- 27 yards from the ?
	HB.RefreshNodePins()
	eq(#HB.Test.NodeMarkers(), 2, "27 yards: still there")
	where(0.502, 0.5)          -- 21 yards
	HB.RefreshNodePins()
	eq(#HB.Test.NodeMarkers(), 1, "arrived: ? gone")
	eq(HB.Test.NodeMarkers()[1].name, "Peacebloom", "the herb stays")
	HB.SetOption("nodeShow", false)
	addon("Elya", N("u", 5030, 5000, "h", 0, "?"), "WHISPER")
	HB.RefreshNodePins()
	eq(#HB.Test.NodeMarkers(), 1, "also while markers are hidden")
end)

test("without the server clock, reports, receiving and expiry all use the local clock", function()
	local serverTime = GetServerTime
	GetServerTime = nil   -- time() (epoch) and GetTime() (uptime) differ by far
	asFollower()
	hoverMinimap("Peacebloom", 30, 0)
	advance(2)
	local msg = reports()[1].msg
	eq(msg, "N|h|1429|5333|5000|h|" .. (time() - 2) .. "|Peacebloom", "sent with the local clock")
	W.me = "Haplo"
	asLeader()
	addon("Elya", msg, "WHISPER")
	eq(#HB.Test.NodeMarkers(), 1, "received as a fresh report")
	W.now = W.now + 11 * 60
	HB.RefreshNodePins()
	eq(#HB.Test.NodeMarkers(), 0, "expired on the same clock")
	GetServerTime = serverTime
end)

test("the gatherer map's pins let clicks through, and take the mouse again on the normal minimap", function()
	UIParent:SetSize(1600, 900)
	asLeader({ modules = { nodes = true, minimap = true }, mmGather = "always" })
	setMainView(false)
	addon("Elya", N("h", 5333, 5000, "h", 120, "Peacebloom"), "WHISPER")
	local pins = HB.Test.NodePinsShown()
	eq(#pins, 1, "one pin")
	eq(pins[1].mouse, false, "click-through on the gatherer map")
	HB.SetOption("mmGather", "off")
	eq(HB.Test.NodePinsShown()[1].mouse, true, "the normal minimap: its tooltip again")
	UIParent.width, UIParent.height = nil, nil
	GetMinimapShape = nil
end)

test("a profile switch that turns sharing off drops the queued reports, also when switched back before the next send", function()
	asFollower()
	local P = HB.Profiles
	P.New("Quiet")
	HaploBoxDB.profiles.Quiet.nodeShare = false
	hoverMinimap("Peacebloom\nSilverleaf\nEarthroot", 30, 0)
	advance(0.1)
	eq(#reports(), 1, "first sent")
	P.Pick("Quiet")
	P.Pick("Default")
	eq(HB.db.nodeShare, true, "sharing back on")
	advance(5)
	eq(#reports(), 1, "the queued reports never resume")
end)

-- the skill line: the toon's Herbalism (182) and Mining (186)
local function skills(herb, mine)
	W.skills = {
		[182] = herb and { name = "Herbalism", rank = herb, modifier = 0 } or nil,
		[186] = mine and { name = "Mining", rank = mine, modifier = 0 } or nil,
	}
end
local function worldTip(text)
	GameTooltip.numLines = 1
	GetMouseFoci = function() return { WorldFrame } end
	hoverMinimap(text, 300, 0, "UIParent")
end
local function lastLine() return _G["GameTooltipTextLeft" .. GameTooltip:NumLines()]:GetText() end

test("a herb's tooltip shows the skill it needs, in the game's difficulty colours", function()
	asLeader()
	for _, c in ipairs({ { 140, "|cffff1919Requires Herbalism 150|r" }, { 150, "|cffff7f3fHerbalism 150|r" },
		{ 175, "|cffffd100Herbalism 150|r" }, { 200, "|cff3fbf3fHerbalism 150|r" }, { 250, "|cff7f7f7fHerbalism 150|r" } }) do
		skills(c[1])
		worldTip("Liferoot")
		eq(GameTooltip:NumLines(), 2, "one line added at " .. c[1])
		eq(lastLine(), c[2], "at " .. c[1])
	end
	W.skills = { [182] = { name = "Herbalism", rank = 140, modifier = 10 } }
	worldTip("Liferoot")
	eq(lastLine(), "|cffff7f3fHerbalism 150|r", "bonuses count")
	W.skills = nil
	worldTip("Copper Vein")
	eq(lastLine(), "|cffff1919Requires Mining 1|r", "an ore without the skill: Mining, red")
	W.skills = nil
end)

test("the skill line: several names, a repeat, a learned name, a secret title, other owners and the setting", function()
	asLeader()
	skills(1, 1)
	worldTip("Peacebloom\nCopper Vein")
	eq(lastLine(), "Peacebloom: |cffff7f3fHerbalism 1|r, Copper Vein: |cffff7f3fMining 1|r", "one line for both")
	for _, fn in ipairs(GameTooltip.hooks.OnShow) do fn(GameTooltip) end
	eq(GameTooltip:NumLines(), 2, "shown again: no second line")
	HB.db.nodeNames = { ["Odd Weed"] = "h" }
	worldTip("Odd Weed")
	eq(GameTooltip:NumLines(), 1, "a learned name has no skill")
	W.secrets = { Liferoot = true }
	worldTip("Liferoot")
	eq(GameTooltip:NumLines(), 1, "a secret title is never read")
	W.secrets = nil
	GameTooltip.numLines = 1
	hoverMinimap("Liferoot", 300, 0, CreateFrame("Frame"))
	eq(GameTooltip:NumLines(), 1, "another frame's tooltip")
	HB.SetOption("nodeSkill", false)
	worldTip("Liferoot")
	eq(GameTooltip:NumLines(), 1, "switched off")
	W.skills = nil
end)

test("a tooltip whose title changes in place gets its skill line rewritten, or blanked", function()
	asLeader()
	skills(1, 1)
	GameTooltip.numLines = 1
	GetMouseFoci = function() return { Minimap } end
	nativeHover("Peacebloom", 30, 0, 1.5)
	eq(lastLine(), "|cffff7f3fHerbalism 1|r", "added")
	nativeHover("Copper Vein", 30, 0, 1.5)
	eq(GameTooltip:NumLines(), 2, "still one line")
	eq(lastLine(), "|cffff7f3fMining 1|r", "the current node's")
	nativeHover("Some Chest", 30, 0, 1.5)
	eq(lastLine(), "", "no node now: blanked")
	nativeHover("Peacebloom", 30, 0, 1.5)
	eq(lastLine(), "|cffff7f3fHerbalism 1|r", "written again in its place")
	eq(GameTooltip:NumLines(), 2, "the blank line reused")
	for _ = 1, 3 do
		nativeHover("Some Chest", 30, 0, 1.5)
		nativeHover("Copper Vein", 30, 0, 1.5)
	end
	eq(GameTooltip:NumLines(), 2, "node, no node, node again: still one line")
	eq(lastLine(), "|cffff7f3fMining 1|r", "the current node's")
	W.secrets = { Hidden = true }
	nativeHover("Hidden", 30, 0, 1.5)
	eq(lastLine(), "", "an unreadable title blanks it")
	W.secrets = nil
	W.skills = nil
end)

-- remembered places
local function placesOf(id) return HB.Test.NodePlaces()[id or MAP] or {} end
local function P(kind, x, y, name) return string.format("Np|%s|%d|%d|%d|%s", kind, MAP, x, y, name) end

test("a gather is remembered on this toon and whispered to each team member in the group", function()
	asFollower()
	party("Haplo", "Nyra", "Stranger")
	gather("Cast-1", "Peacebloom")
	local list = placesOf()
	eq(#list, 1, "kept")
	eq(list[1].name .. " " .. list[1].kind .. " " .. list[1].count, "Peacebloom h 1", "name, kind, count")
	advance(2)
	local sent = sentMatching("^Np|", "WHISPER")
	eq(#sent, 2, "to the two team members")
	eq(sent[1].msg, "Np|h|1429|5000|5000|Peacebloom", "kind, map, place, name")
	local to = {}
	for _, s in ipairs(sent) do to[s.target] = true end
	assert(to.Haplo and to.Nyra and not to.Stranger, "never the outsider")
	where(0.5005, 0.5)
	gather("Cast-2", "Peacebloom")
	eq(#placesOf(), 1, "the same node again")
	eq(placesOf()[1].count, 2, "counted")
	eq(HB.Test.NodePlaces()[MAP][1].x, 0.5, "its place kept")
end)

test("the leader remembers too, and nothing is remembered or sent with the setting off", function()
	asLeader()
	gather("Cast-1", "Copper Vein", 2575)
	eq(#placesOf(), 1, "the leader's own gather")
	HB.SetOption("nodePlaces", false)
	gather("Cast-2", "Peacebloom")
	addon("Elya", P("h", 5000, 5100, "Silverleaf"), "WHISPER")
	advance(2)
	eq(#placesOf(), 1, "nothing more kept")
	eq(#sentMatching("^Np|"), 2, "only the first gather's whispers")
end)

test("places from team members are checked: sender, channel, format, kind, map, place", function()
	asLeader()
	party("Elya", "Nyra", "Stranger")
	addon("Stranger", P("h", 5000, 5000, "Peacebloom"), "WHISPER")
	addon("Elya", P("h", 5000, 5000, "Peacebloom"), "PARTY")
	addon("Elya", P("o", 5000, 5000, "Peacebloom"), "WHISPER")
	addon("Elya", P("h", 20000, 5000, "Peacebloom"), "WHISPER")
	addon("Elya", "Np|h|0|5000|5000|Peacebloom", "WHISPER")
	addon("Elya", P("h", 5000, 5000, "Peacebloom") .. "|x", "WHISPER")
	eq(next(HB.Test.NodePlaces()), nil, "all refused")
	addon("Elya", P("h", 5000, 5000, "Peacebloom"), "WHISPER")
	addon("Nyra", P("h", 5010, 5000, "Peacebloom"), "WHISPER")
	eq(#placesOf(), 1, "kept and merged")
	eq(placesOf()[1].count, 2, "twice")
	addon("Elya", P("h", 3000, 5000, "Odd Weed"), "WHISPER")
	eq(#placesOf(), 2, "a name this toon has not learned, kept with the sender's kind")
	eq(placesOf()[2].kind, "h", "its kind")
end)

test("the updater runs only while this map has remembered places or markers", function()
	asFollower()
	HB.RefreshNodePins()
	local u = HB.Test.NodePinsUpdater()
	eq(u:IsShown(), false, "no places at all")
	addon("Nyra", string.format("Np|h|%d|5000|5000|Peacebloom", 1430), "WHISPER")
	eq(u:IsShown(), false, "places on another map only")
	addon("Nyra", P("h", 5000, 5000, "Peacebloom"), "WHISPER")
	eq(u:IsShown(), true, "a place on this map")
	HB.SetOption("nodePlaces", false)
	eq(u:IsShown(), false, "switched off")
end)

test("queued place whispers are dropped when sharing stops, also when it is back on before they go out", function()
	asFollower()
	local Pr = HB.Profiles
	Pr.New("Quiet")
	HaploBoxDB.profiles.Quiet.nodePlaces = false
	W.sendResults = { 3, 3, 3, 3, 3, 3, 3, 3, 3, 3 }   -- held in Core's queue
	gather("Cast-1", "Peacebloom")
	advance(0.1)
	Pr.Pick("Quiet")
	Pr.Pick("Default")
	eq(HB.db.nodePlaces, true, "back on")
	W.sendResults = {}
	advance(30)
	eq(#sentMatching("^Np|"), 0, "none of them went out")
	gather("Cast-2", "Silverleaf")
	advance(5)
	eq(#sentMatching("^Np|"), 2, "a new gather is shared again")
end)

test("a queued place whisper is dropped when its target or this toon left the team", function()
	asFollower()
	W.sendResults = { 3, 3, 3, 3 }
	gather("Cast-1", "Peacebloom")
	advance(0.1)
	party("Haplo")   -- Nyra left the group
	W.sendResults = {}
	advance(30)
	local sent = sentMatching("^Np|")
	eq(#sent, 1, "only the one still here")
	eq(sent[1].target, "Haplo", "the leader")
end)

test("remembered places show on the minimap, smaller and fainter, filtered, never under a live marker", function()
	asLeader()
	addon("Elya", P("h", 5333, 5000, "Peacebloom"), "WHISPER")
	addon("Elya", P("o", 4667, 5000, "Copper Vein"), "WHISPER")
	addon("Elya", P("h", 6000, 5000, "Silverleaf"), "WHISPER")   -- 300 yards away
	local shown = HB.Test.NodePlacePinsShown()
	eq(#shown, 2, "the two in the circle")
	eq(shown[1].alpha, 0.6, "fainter")
	eq(shown[1].width, 9, "smaller")
	HB.Test.NodePlaceTooltip(shown[1])
	eq(GameTooltip.text, "Peacebloom", "its name")
	assert(GameTooltip.lines[#GameTooltip.lines]:find("^gathered here 1 time, last %d+%-%d+%-%d+$"), GameTooltip.lines[#GameTooltip.lines])
	HB.SetOption("nodeOre", false)
	eq(#HB.Test.NodePlacePinsShown(), 1, "ore hidden")
	addon("Nyra", N("h", 5333, 5000, "h", 0, "Peacebloom"), "WHISPER")
	eq(#HB.Test.NodePlacePinsShown(), 0, "a live marker on it: only the marker")
	eq(#HB.Test.NodePinsShown(), 1, "the marker")
	HB.SetOption("nodePlaces", false)
	HB.SetOption("nodeOre", true)
	eq(#HB.Test.NodePlacePinsShown(), 0, "switched off: none")
end)

test("a follower sees the places too, and they follow it between redraws", function()
	asFollower()
	addon("Nyra", P("h", 5050, 5000, "Peacebloom"), "WHISPER")
	local p = HB.Test.NodePlacePinsShown()[1]
	assert(p, "shown on a follower")
	local x0 = p.point[4]
	local u = HB.Test.NodePinsUpdater()
	eq(u:IsShown(), true, "the updater runs while this map has places")
	W.map.x = W.map.x + 0.0025
	u.scripts.OnUpdate(u, 0.01)
	near(p.point[4], x0 / 2, "moved with the toon")
end)

test("saved places are cleaned at load: bad maps and rows dropped, caps kept; forget clears them", function()
	local rows = {}
	for i = 1, 305 do rows[i] = { name = "Peacebloom", kind = "h", x = i / 1000, y = 0.5, count = 1, t = i } end
	rows[306] = { name = "Peacebloom", kind = "x", x = 0.5, y = 0.5, count = 1, t = 1 }
	rows[307] = { name = "Peace|bloom", kind = "h", x = 0.5, y = 0.5, count = 1, t = 1 }
	rows[308] = { name = "Peacebloom", kind = "h", x = 2, y = 0.5, count = 1, t = 1 }
	HaploBoxDB = { gatherPlaces = { [MAP] = rows, [0] = { rows[1] }, bad = {}, [1430] = "x" } }
	W.me = "Elya"
	party("Haplo", "Nyra")
	login(HaploBoxDB, standardTeam("Haplo"))
	where()
	local db = HB.Test.NodePlaces()
	eq(#db[MAP], 300, "at most 300 per map")
	eq(db[MAP][1].t, 6, "the oldest dropped")
	eq(db[0], nil, "map 0 dropped")
	eq(db.bad, nil, "a map that is no number dropped")
	eq(db[1430], nil, "a map that is no list dropped")
	HB.ForgetNodePlaces()
	eq(next(HB.Test.NodePlaces()), nil, "forgotten")
end)

test("at most 3000 places in all: the oldest anywhere goes", function()
	asLeader()
	local db = HB.Test.NodePlaces()
	for m = 1, 10 do
		db[m] = {}
		for i = 1, 300 do db[m][i] = { name = "Peacebloom", kind = "h", x = i / 1000, y = 0.5, count = 1, t = m * 1000 + i } end
	end
	addon("Elya", P("h", 5000, 9000, "Peacebloom"), "WHISPER")
	local n = 0
	for _, list in pairs(db) do n = n + #list end
	eq(n, 3000, "still 3000")
	eq(db[1][1].t, 1002, "map 1's oldest went")
end)

-- the world map
local function mapPinsOf(map)
	local out = {}
	for _, p in ipairs(map.pins) do
		if p.template == "HaploBoxNodeMapPinTemplate" then out[#out + 1] = p end
	end
	return out
end

test("remembered places show on the world map of their own map, filtered, with their tooltip", function()
	WorldMapFrame = mapCanvas(MAP)
	asLeader()
	local map = WorldMapFrame
	addon("Elya", P("h", 2500, 7500, "Peacebloom"), "WHISPER")
	addon("Elya", P("o", 6000, 4000, "Copper Vein"), "WHISPER")
	addon("Elya", string.format("Np|h|%d|5000|5000|Silverleaf", 1430), "WHISPER")
	local pins = mapPinsOf(map)
	eq(#pins, 2, "this map's two")
	eq(pins[1].x .. "," .. pins[1].y, "0.25,0.75", "at its place")
	eq(pins[1].levelType, "PIN_FRAME_LEVEL_AREA_POI", "above the zone's art")
	eq(pins[1].icon.texture, "Interface\\Icons\\INV_Misc_Flower_02", "the herb icon")
	pins[1].scripts.OnEnter(pins[1])
	eq(GameTooltip.text, "Peacebloom", "its tooltip")
	pins[1].scripts.OnLeave(pins[1])
	eq(GameTooltip:IsShown(), false, "hidden on leave")
	HB.SetOption("nodeOre", false)
	eq(#mapPinsOf(map), 1, "ore hidden")
	map.mapID = 1430
	map:Refresh()
	eq(#mapPinsOf(map), 1, "another map: its own place")
	local other = map:AcquirePin("SomeoneElsesPin")
	HB.SetOption("nodePlacesMap", false)
	eq(#mapPinsOf(map), 0, "switched off: the provider went")
	eq(map.pins[1], other, "another addon's pin stays")
	HB.SetOption("nodePlacesMap", true)
	eq(#mapPinsOf(map), 1, "on again")
	HB.SetOption("nodePlaces", false)
	eq(#mapPinsOf(map), 0, "places off: none either")
	WorldMapFrame = nil
end)

test("the world map: at most 300 pins, a closed map is not redrawn, forget empties it, and it is added once the map loads", function()
	WorldMapFrame = nil
	asLeader()
	WorldMapFrame = mapCanvas(MAP)
	fire("ADDON_LOADED", "Blizzard_WorldMap")
	fire("ADDON_LOADED", "Blizzard_WorldMap")
	local map = WorldMapFrame
	local n = 0
	for _ in pairs(map.providers) do n = n + 1 end
	eq(n, 1, "added once the map is there")
	local db = HB.Test.NodePlaces()
	db[MAP] = {}
	for i = 1, 300 do db[MAP][i] = { name = "Peacebloom", kind = "h", x = i / 1000, y = 0.5, count = 1, t = i } end
	addon("Elya", P("o", 5000, 9000, "Copper Vein"), "WHISPER")
	eq(#mapPinsOf(map), 300, "the cap")
	map.shown = false
	addon("Elya", P("h", 9000, 9000, "Silverleaf"), "WHISPER")
	eq(#mapPinsOf(map), 300, "closed: not redrawn")
	map.shown = true
	HB.ForgetNodePlaces()
	eq(#mapPinsOf(map), 0, "forgotten: none")
	WorldMapFrame = nil
end)

-- sparkles: the soft-interact object's nameplate
local HERB_ICON, ORE_ICON = "Interface\\Cursor\\UI-Cursor-Herb", "Interface\\Cursor\\UI-Cursor-Mining"
local function plateFor(token, object)
	W.objects = W.objects or {}
	W.objects[token] = object
	W.plates = W.plates or {}
	W.plates[token] = CreateFrame("Frame")
	W.plates[token].HasAnySecretAspect = function() return false end
	fire("NAME_PLATE_UNIT_ADDED", token)
	return W.plates[token]
end
local function sparkleOn() local s = HB.Test.NodeSparkle() return s ~= nil and s:IsShown() end
local function cvar(k) return C_CVar.GetCVar(k) end

test("sparkles: the herb or ore in front of the toon, tinted by kind, on its plate; filters and the switch", function()
	asLeader()
	local herb = plateFor("nameplate1", { name = "Peacebloom", cursor = HERB_ICON })
	plateFor("nameplate2", { name = "Copper Vein", cursor = ORE_ICON })
	eq(sparkleOn(), false, "no soft target: none")
	W.softInteract = "nameplate1"
	fire("PLAYER_SOFT_INTERACT_CHANGED")
	eq(sparkleOn(), true, "the herb")
	local s = HB.Test.NodeSparkle()
	eq(s.point[2], herb, "on its plate")
	eq(s.stars[1].vertex[2], 1, "green")
	W.softInteract = "nameplate2"
	fire("PLAYER_SOFT_INTERACT_CHANGED")
	eq(s.stars[1].vertex[1] .. "," .. s.stars[1].vertex[2], "1,0.82", "the ore, gold")
	eq(s.point[2], W.plates.nameplate2, "moved to the ore's plate")
	HB.SetOption("nodeOre", false)
	eq(sparkleOn(), false, "ore filtered out")
	HB.SetOption("nodeOre", true)
	eq(sparkleOn(), true, "back")
	fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
	eq(sparkleOn(), false, "its plate went")
	W.softInteract = "nameplate1"
	fire("PLAYER_SOFT_INTERACT_CHANGED")
	HB.SetOption("nodeSparkles", false)
	eq(sparkleOn(), false, "switched off")
	W.objects, W.plates, W.softInteract = nil, nil, nil
end)

test("sparkles: an object that is no herb or ore, a creature, an unsafe plate or a secret answer gets none; a known name without an icon does", function()
	asLeader()
	plateFor("nameplate1", { name = "Mailbox", cursor = "Interface\\Cursor\\UI-Cursor-Mail" })
	W.softInteract = "nameplate1"
	fire("PLAYER_SOFT_INTERACT_CHANGED")
	eq(sparkleOn(), false, "a mailbox")
	W.units = W.units or {}
	W.units.nameplate3 = "Young Wolf"
	W.plates.nameplate3 = CreateFrame("Frame")
	W.plates.nameplate3.HasAnySecretAspect = function() return false end
	fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
	W.softInteract = "nameplate3"
	fire("PLAYER_SOFT_INTERACT_CHANGED")
	eq(sparkleOn(), false, "a creature")
	plateFor("nameplate4", { name = "Silverleaf" })
	W.softInteract = "nameplate4"
	fire("PLAYER_SOFT_INTERACT_CHANGED")
	eq(sparkleOn(), true, "no readable icon: by its known name")
	W.softSecret = {}
	W.secrets = { [W.softSecret] = true }
	fire("PLAYER_SOFT_INTERACT_CHANGED")
	eq(sparkleOn(), false, "a secret answer: none")
	W.softSecret, W.secrets = nil, nil
	W.plates.nameplate4.HasAnySecretAspect = function() return true end
	fire("PLAYER_SOFT_INTERACT_CHANGED")
	eq(sparkleOn(), false, "an unsafe plate: none")
	W.objects, W.plates, W.softInteract = nil, nil, nil
end)

test("sparkles: the interact CVars held as temporary values from login, the player's own back when off", function()
	W.cvarSaved = { SoftTargetInteract = "2", SoftTargetIconGameObject = "0" }
	party("Elya", "Nyra")
	HaploBoxDB = nil
	local db = { modules = { nodes = true }, profilesSeeded = true, layouts = { main = {} } }
	HaploBoxDB, HaploBoxTeam = db, standardTeam("Haplo")
	fire("ADDON_LOADED", "HaploBox")
	eq(W.cvarTemp == nil or W.cvarTemp.SoftTargetInteract == nil, true, "nothing before PLAYER_LOGIN")
	fire("PLAYER_LOGIN")
	eq(cvar("SoftTargetInteract") .. "," .. cvar("SoftTargetIconGameObject"), "3,1", "held at login")
	eq(W.cvarSaved.SoftTargetInteract, "2", "the saved value untouched")
	HB.SetOption("nodeSparkles", false)
	eq(cvar("SoftTargetInteract") .. "," .. cvar("SoftTargetIconGameObject"), "2,0", "the player's own back")
	eq(next(W.cvarTemp), nil, "no temporary value left")
	HB.SetOption("nodeSparkles", true)
	W.cvarTemp.SoftTargetInteract = "1"   -- someone else changes it meanwhile
	HB.SetOption("nodeSparkles", false)
	eq(cvar("SoftTargetInteract"), "1", "someone else's change left alone")
	eq(cvar("SoftTargetIconGameObject"), "0", "ours given back")
	W.cvarSaved, W.cvarTemp = nil, nil
end)

test("sparkles: another temporary value under ours comes back; the gamepad mode owns the CVars, even the same value", function()
	W.cvarSaved = { SoftTargetInteract = "0", SoftTargetIconGameObject = "0" }
	W.cvarTemp = { SoftTargetInteract = "2" }
	asLeader()
	eq(cvar("SoftTargetInteract"), "3", "ours over it")
	HB.SetOption("nodeSparkles", false)
	eq(cvar("SoftTargetInteract"), "2", "the other temporary value back")
	W.cvarTemp = {}
	HB.SetOption("nodeSparkles", true)
	-- the game switches to the gamepad mode: its own setup sets the same "1"
	W.gamepad = true
	W.cvarTemp = { SoftTargetInteract = "1", SoftTargetIconGameObject = "1" }
	fire("INPUT_DEVICE_INTERFACE_TRANSITION", 1, 0)
	advance(1)
	eq(cvar("SoftTargetInteract"), "1", "nothing held in gamepad mode")
	HB.SetOption("nodeSparkles", false)
	eq(cvar("SoftTargetIconGameObject"), "1", "off removes nothing of the gamepad mode's")
	HB.SetOption("nodeSparkles", true)
	eq(cvar("SoftTargetInteract"), "1", "on in gamepad mode: still the game's")
	-- back to the keyboard: the game removes its temporary values, ours come on the next frame
	W.gamepad = nil
	W.cvarTemp = {}
	fire("INPUT_DEVICE_INTERFACE_TRANSITION", 0, 1)
	advance(1)
	eq(cvar("SoftTargetInteract") .. "," .. cvar("SoftTargetIconGameObject"), "3,1", "held again")
	HB.SetOption("nodeSparkles", false)
	eq(cvar("SoftTargetInteract") .. "," .. cvar("SoftTargetIconGameObject"), "0,0", "the saved values")
	W.cvarSaved, W.cvarTemp = nil, nil
end)

test("sparkles: a profile switch hides or shows the shown sparkle by that profile's switch and filters", function()
	asLeader()
	plateFor("nameplate1", { name = "Peacebloom", cursor = HERB_ICON })
	W.softInteract = "nameplate1"
	fire("PLAYER_SOFT_INTERACT_CHANGED")
	eq(sparkleOn(), true, "shown")
	local first = HB.Profiles.Active()
	HB.Profiles.New("Quiet", first)
	HB.Profiles.Pick("Quiet")
	HB.SetOption("nodeSparkles", false)
	HB.Profiles.Pick(first)
	eq(sparkleOn(), true, "back to a profile with sparkles on: shown")
	HB.Profiles.Pick("Quiet")
	eq(sparkleOn(), false, "a profile with sparkles off: hidden")
	HB.SetOption("nodeSparkles", true)
	HB.SetOption("nodeHerbs", false)
	HB.Profiles.Pick(first)
	eq(sparkleOn(), true, "herbs on there")
	HB.Profiles.Pick("Quiet")
	eq(sparkleOn(), false, "herbs filtered out here")
	W.objects, W.plates, W.softInteract = nil, nil, nil
end)

-- the compass bar: as the game, its OnUpdate runs only while it is shown
local function compassTick()
	local c = HB.Test.NodeCompass()
	if c:IsShown() then c.scripts.OnUpdate(c, 0.1) end
	return c
end
local function shownIcons(c)
	local out = {}
	for _, t in ipairs(c.icons) do
		if t:IsShown() then out[#out + 1] = t end
	end
	return out
end
local function mark(c, letter)
	for _, m in ipairs(c.marks) do if m.text == letter then return m end end
end
-- a remembered place yards west (negative: east) and north of the player at 50,50 on the
-- 3000 x 2000 yard map
local function placeAt(kind, west, north)
	local db = HB.Test.NodePlaces()
	db[MAP] = db[MAP] or {}
	table.insert(db[MAP], { name = kind == "h" and "Peacebloom" or "Copper Vein", kind = kind,
		x = 0.5 - west / 3000, y = 0.5 - north / 2000, count = 1, t = GetServerTime() })
end

test("the compass bar: the directions follow the facing; a place west shows left of the middle, in it, or not at all behind", function()
	asLeader()
	placeAt("h", 100, 0)
	W.facing = 0
	local c = compassTick()
	eq(c:IsShown(), true, "shown")
	eq(c.point[1] .. "," .. c.point[4] .. "," .. c.point[5], "TOP,0,-8", "at the top of the screen")
	eq(mark(c, "N").point[4], 0, "N in the middle facing north")
	eq(mark(c, "W").point[4], -200, "W at the left end")
	eq(mark(c, "S"):IsShown(), false, "S behind")
	W.facing = math.pi / 4
	compassTick()
	local icons = shownIcons(c)
	eq(#icons, 1, "the herb")
	eq(math.floor(icons[1].point[4] + 0.5), -100, "facing north-west: left of the middle")
	eq(icons[1].texture, "Interface\\Icons\\INV_Misc_Flower_02", "the herb icon")
	W.facing = math.pi / 2
	compassTick()
	eq(math.floor(shownIcons(c)[1].point[4] + 0.5), 0, "facing west: in the middle")
	eq(math.floor(shownIcons(c)[1].alpha * 100 + 0.5), 87, "100 of 500 yards: bright")
	W.facing = 3 * math.pi / 2
	compassTick()
	eq(#shownIcons(c), 0, "facing east: behind, not shown")
end)

test("the compass bar: the 12 nearest within 500 yards, the filters, its switch, and back once the position can be read", function()
	asLeader()
	for i = 1, 14 do placeAt("o", 0, 20 * i) end
	placeAt("h", 0, 600)
	W.facing = 0
	local c = compassTick()
	eq(#shownIcons(c), 12, "the nearest 12")
	HB.SetOption("nodeOre", false)
	compassTick()
	eq(#shownIcons(c), 0, "ore filtered; the herb is past 500 yards")
	HB.SetOption("nodeOre", true)
	HB.SetOption("nodeCompass", false)
	eq(c:IsShown(), false, "switched off: hidden, nothing runs")
	HB.SetOption("nodeCompass", true)
	W.map = nil
	compassTick()
	eq(c:IsShown() and c.alpha, 0, "no position: still running, unseen")
	where()
	compassTick()
	eq(c.alpha .. "," .. #shownIcons(c), "1,12", "the position back with no event: shown again")
end)

test("the compass bar moves in unlock mode", function()
	asLeader()
	HB.Unlock.Open()
	HB.Test.UnlockMover("nodecompass").el.place(100, 500)
	HB.Unlock.Close()
	local c = HB.Test.NodeCompass()
	eq(c.point[1] .. "," .. c.point[4] .. "," .. c.point[5], "TOPLEFT,100,500", "at its saved corner")
	eq(HB.layout.nodeCompassPos[1], 100, "saved in the layout")
end)

-- the next-node arrow: a place name gathered ago seconds ago, west and north of the player
local function placeNamed(kind, name, west, north, ago)
	local db = HB.Test.NodePlaces()
	db[MAP] = db[MAP] or {}
	table.insert(db[MAP], { name = name, kind = kind, x = 0.5 - west / 3000, y = 0.5 - north / 2000, count = 1,
		t = GetServerTime() - (ago or 3600) })
end
local function arrowTick()
	local a, ticker = HB.Test.NodeArrow()
	if ticker and not ticker.cancelled then ticker.fn() end
	return a
end

test("the next-node arrow: the nearest place this toon can gather, its turn, and the check when there", function()
	W.skills = { [182] = { name = "Herbalism", rank = 60, modifier = 0 } }
	asLeader()
	placeNamed("o", "Copper Vein", 0, 20)       -- nearest, but no Mining
	placeNamed("h", "Mageroyal", 0, -40)        -- needs 50: fine
	placeNamed("h", "Briarthorn", 30, 0)        -- needs 70: too high
	placeNamed("h", "Peacebloom", 0, 25, 60)    -- gathered a minute ago
	W.facing = 0
	local a = arrowTick()
	eq(a:IsShown(), true, "shown")
	eq(a.where.text, "Mageroyal", "the nearest one it can gather")
	eq(a.distance.text, "40 yd", "its distance")
	eq(a.icon.atlas, "Navigation-Tracked-Arrow", "an arrow")
	eq(math.floor(math.abs(a.icon.rotation) * 100 + 0.5), 314, "behind: half a turn")
	W.facing = math.pi
	arrowTick()
	eq(math.floor(math.abs(a.icon.rotation) * 100 + 0.5), 0, "turned round: straight ahead")
	eq(a.distance.color and a.distance.color[2] or a.distance.textColor[2], 0.9, "green")
	W.map.y = 0.5 + 35 / 2000
	arrowTick()
	eq(a.icon.atlas, "common-icon-checkmark", "within 10 yards: there")
	W.skills = nil
end)

test("the next-node arrow: an unreadable skill leaves its kind out until it can be read; no target hides it; off stops it", function()
	local secret = {}
	W.skills = { [182] = { name = "Herbalism", rank = 100, modifier = 0 }, [186] = secret }
	W.secrets = { [secret] = true }
	asLeader()
	placeNamed("o", "Copper Vein", 0, 20)
	placeNamed("h", "Peacebloom", 0, 80)
	W.facing = 0
	local a = arrowTick()
	eq(a.where.text, "Peacebloom", "Mining unreadable: the farther herb")
	W.skills[186] = { name = "Mining", rank = 10, modifier = 0 }
	arrowTick()
	eq(a.where.text, "Copper Vein", "readable on the next tick, with no event: the nearer ore")
	HB.Test.NodePlaces()[MAP] = nil
	arrowTick()
	eq(a:IsShown(), false, "nothing to gather: hidden")
	placeNamed("h", "Peacebloom", 0, 80)
	arrowTick()
	eq(a:IsShown(), true, "a place again, with no event: shown")
	HB.SetOption("nodeArrow", false)
	local _, ticker = HB.Test.NodeArrow()
	eq(a:IsShown() or ticker ~= nil, false, "off: hidden and its ticker stopped")
	W.skills, W.secrets = nil, nil
end)

test("the next-node arrow moves in unlock mode", function()
	W.skills = { [182] = { name = "Herbalism", rank = 100, modifier = 0 } }
	asLeader()
	HB.Unlock.Open()
	HB.Test.UnlockMover("nodearrow").el.place(300, 600)
	HB.Unlock.Close()
	placeNamed("h", "Peacebloom", 0, 80)
	local a = arrowTick()
	eq(a.point[1] .. "," .. a.point[4] .. "," .. a.point[5], "TOPLEFT,300,600", "at its saved corner")
	W.skills = nil
end)

test("the next-node arrow and the guide arrow both fit at their default places", function()
	asLeader({ modules = { nodes = true, guides = true, guidearrow = true } })
	local node, guide = HB.Test.NodeArrow(), HB.Test.GuideArrow()
	assert(guide, "the guide arrow is built")
	eq(node.defaultPoint[1] .. "," .. guide.defaultPoint[1], "TOP,TOP", "both hang from the top middle")
	eq(node.defaultPoint[3] <= guide.defaultPoint[3] - guide:GetHeight(), true, "the node arrow starts below the whole guide arrow")
	local compass = HB.Test.NodeCompass()
	eq(guide.defaultPoint[3] <= compass.defaultPoint[3] - compass:GetHeight(), true, "both under the compass bar")
end)

-- ---------------------------------------------------------------- finder switch
local function trackingWith(herbsOn)
	local list = { { spellID = 2383, active = herbsOn }, { spellID = 999 }, { spellID = 2580, active = not herbsOn } }
	local set = {}
	C_Minimap = {
		GetNumTrackingTypes = function() return #list end,
		GetTrackingInfo = function(i) return { name = "t" .. i, texture = 1, active = list[i].active == true, type = "spell", subType = 0, spellID = list[i].spellID } end,
		SetTracking = function(i, on) set[#set + 1] = tostring(i) .. ":" .. tostring(on) end,
	}
	return set, list
end

local function finderTick()
	for _, t in ipairs(W.tickers) do
		if t.every == 5 and not t.cancelled then t.fn() return true end
	end
	return false
end

test("the finder switch: while travelling, the tracking swaps between Find Herbs and Find Minerals every 5 seconds", function()
	local set, list = trackingWith(true)
	GetUnitSpeed = function() return 7 end
	asLeader()
	eq(finderTick(), false, "off by default: no timer")
	HB.SetOption("nodeFinderSwitch", true)
	assert(finderTick(), "a timer every 5 seconds")
	eq(set[1], "3:true", "herbs on: minerals next")
	list[1].active, list[3].active = false, true
	finderTick()
	eq(set[2], "1:true", "minerals on: herbs next")
	list[3].active = false
	finderTick()
	eq(set[3], "1:true", "neither on: herbs first")
	HB.SetOption("nodeFinderSwitch", false)
	eq(finderTick(), false, "switched off: the timer stops")
	GetUnitSpeed, C_Minimap = nil, nil
end)

test("the finder switch waits in combat, indoors, standing, on a taxi, dead, casting, and without both finders", function()
	local set, list = trackingWith(true)
	local speed = 7
	GetUnitSpeed = function() return speed end
	asLeader()
	HB.SetOption("nodeFinderSwitch", true)
	local function tries(label)
		local before = #set
		finderTick()
		eq(#set, before, label)
	end
	W.combat = true tries("in combat") W.combat = false
	local indoors = IsIndoors
	IsIndoors = function() return true end tries("indoors") IsIndoors = indoors
	speed = 0 tries("standing still") speed = 7
	local taxi = UnitOnTaxi
	UnitOnTaxi = function() return true end tries("on a taxi") UnitOnTaxi = taxi
	local dead = UnitIsDeadOrGhost
	UnitIsDeadOrGhost = function() return true end tries("dead") UnitIsDeadOrGhost = dead
	local cast = UnitCastingInfo
	UnitCastingInfo = function() return "Heal" end tries("casting") UnitCastingInfo = cast
	GetUnitSpeed = function() error("refused") end tries("a speed the client refuses")
	GetUnitSpeed = function() return speed end
	list[3].spellID = 1
	tries("Find Minerals not known")
	list[3].spellID = 2580
	finderTick()
	eq(#set, 1, "all clear: swapped")
	HB.SetOption("nodeFinderSwitch", false)
	GetUnitSpeed, C_Minimap = nil, nil
end)
