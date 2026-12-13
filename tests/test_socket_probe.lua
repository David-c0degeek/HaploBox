-- The temporary socketing probe: take stops both of the game's openers, logs what the game
-- does after, and drives the socketing calls.

local function start()
	W.unregisteredInternal = {}
	GameEvent = { UnregisterInternalEvent = function(e) W.unregisteredInternal[#W.unregisteredInternal + 1] = e end }
	W.panels = {}
	function GetUIPanel(slot) return W.panels[slot] end
	W.sock = { name = "Helm", types = { "Red", "Meta" }, existing = { "Ruby" }, new = {}, calls = {} }
	C_ItemSocketInfo = {
		GetSocketItemInfo = function() return W.sock.name end,
		GetNumSockets = function() return #W.sock.types end,
		GetSocketTypes = function(i) return W.sock.types[i] end,
		GetExistingSocketInfo = function(i) return W.sock.existing[i] end,
		GetNewSocketInfo = function(i) return W.sock.new[i] end,
		ClickSocketButton = function(i) W.sock.calls[#W.sock.calls + 1] = "click " .. i W.sock.new[i] = "Topaz" end,
		AcceptSockets = function() W.sock.calls[#W.sock.calls + 1] = "apply" end,
		CloseSocketInfo = function() W.sock.calls[#W.sock.calls + 1] = "close" end,
	}
	W.addonsLoaded = {}
	login({}, standardTeam("Haplo"))
end
local function probe(arg) SlashCmdList.HAPLOBOX("socketprobe " .. arg) end
local function socketFrame()
	local f = CreateFrame("Frame", "ItemSocketingFrame", UIParent)
	f.shown, f.listening = false, { SOCKET_INFO_UPDATE = true, SOCKET_INFO_CLOSE = true }
	function f:UnregisterEvent(e) self.listening[e] = nil end
	return f
end
local function listens(f, e) return f.listening[e] == true end

test("not taken: no router change and no logging", function()
	start()
	fire("SOCKET_INFO_UPDATE")
	eq(#W.unregisteredInternal, 0, "router untouched")
	eq(printedMatching("socket probe: item"), 0, "nothing logged")
end)

test("take, cold: the router's opener goes; the socketing addon's frame is quieted when it loads", function()
	start()
	probe("take")
	eq(W.unregisteredInternal[1], "SOCKET_INFO_UPDATE", "router opener removed")
	local f = socketFrame()
	W.addonsLoaded.Blizzard_ItemSocketingUI = true
	fire("ADDON_LOADED", "Blizzard_ItemSocketingUI")
	eq(listens(f, "SOCKET_INFO_UPDATE"), false, "its update unregistered")
	eq(listens(f, "SOCKET_INFO_CLOSE"), false, "its close unregistered")
	fire("SOCKET_INFO_UPDATE")
	eq(printedMatching("socket probe: item: Helm; sockets: 2"), 1, "the item and its sockets")
	eq(printedMatching("socket probe: socket 1: type Red, existing Ruby, new nil"), 1, "socket 1")
	eq(printedMatching("ItemSocketingFrame: shown=false"), 1, "the game's window state")
	eq(printedMatching("socket probe: panel slots: none"), 1, "no slot taken")
end)

test("take, warm: a loaded game window is quieted at once; refused while it shows", function()
	start()
	local f = socketFrame()
	W.addonsLoaded.Blizzard_ItemSocketingUI = true
	f.shown = true
	probe("take")
	eq(#W.unregisteredInternal, 0, "refused while the game's window shows")
	eq(printedMatching("close the game's socketing window first"), 1, "asks to close it")
	f.shown = false
	probe("take")
	eq(W.unregisteredInternal[1], "SOCKET_INFO_UPDATE", "router opener removed")
	eq(listens(f, "SOCKET_INFO_UPDATE"), false, "its own opener too")
	probe("take")
	eq(#W.unregisteredInternal, 1, "a second take changes nothing")
end)

test("click, apply and close call the socketing API and log the result", function()
	start()
	probe("take")
	probe("click 2")
	eq(W.sock.calls[1], "click 2", "clicked")
	eq(printedMatching("socket 2: type Meta, existing nil, new Topaz"), 1, "the new gem logged")
	probe("apply")
	probe("close")
	eq(W.sock.calls[2], "apply", "applied")
	eq(W.sock.calls[3], "close", "closed")
	probe("click")
	probe("click 1.5")
	probe("click 3")
	eq(printedMatching("click needs a socket number from 1 to 2"), 3, "no number, a fraction, out of range: refused")
	eq(#W.sock.calls, 3, "none of them reached the API")
end)

test("before take: click, apply and close leave the game's socketing alone", function()
	start()
	probe("click 1")
	probe("apply")
	probe("close")
	eq(#W.sock.calls, 0, "no socketing call")
	eq(printedMatching("works only after take"), 3, "each refused")
end)

test("apply refuses a gem that would replace another", function()
	start()
	probe("take")
	probe("click 1")
	probe("apply")
	eq(W.sock.calls[2], nil, "no apply")
	eq(printedMatching("apply refused: socket 1 would replace a gem"), 1, "refused")
end)

test("the saved log keeps the newest 500 lines and clears", function()
	start()
	probe("take")
	for _ = 1, 300 do fire("SOCKET_INFO_CLOSE") end
	eq(#HB.db.socketProbeLog, 500, "capped")
	probe("clear")
	eq(HB.db.socketProbeLog, nil, "cleared")
end)

test("a blocked action of HaploBox is logged after take", function()
	start()
	probe("take")
	fire("ADDON_ACTION_BLOCKED", "HaploBox", "AcceptSockets()")
	fire("ADDON_ACTION_BLOCKED", "Other", "X()")
	eq(printedMatching("socket probe: ADDON_ACTION_BLOCKED AcceptSockets"), 1, "ours logged")
	eq(printedMatching("ADDON_ACTION_BLOCKED X"), 0, "others not")
end)
