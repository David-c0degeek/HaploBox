-- TEMPORARY probe (removed once the owner's in-game run has shown whether HaploBox can keep
-- the game's socketing window shut): /hb socketprobe take stops the game's two openers of the
-- socketing window (the game's event router and, once loaded, ItemSocketingFrame itself)
-- without hiding anything, then logs every socketing event with the item, its sockets and
-- whether the game's window shows. click N and apply drive the socketing calls from add-on
-- code. Nothing undoes take: /reload gives the game's socketing back.
local HB = HaploBox

local M = HB.NewModule("socketprobe", {
	title = "Socketing probe",
	help = "Temporary: /hb socketprobe take tests how a HaploBox window could take over the game's socketing window; /reload undoes it.",
})

local GAME_EVENTS = { "SOCKET_INFO_UPDATE", "SOCKET_INFO_CLOSE" }
local LOGGED = { "SOCKET_INFO_UPDATE", "SOCKET_INFO_CLOSE", "SOCKET_INFO_ACCEPT", "SOCKET_INFO_SUCCESS", "SOCKET_INFO_FAILURE",
	"SOCKET_INFO_BIND_CONFIRM", "SOCKET_INFO_REFUNDABLE_CONFIRM" }
local SLOTS = { "left", "center", "right", "doublewide", "fullscreen" }
local MAX_LOG = 500
local taken = false

-- every line is also kept in the saved data (socketProbeLog, newest 500), to read from the
-- SavedVariables file after a logout
local function say(text)
	HB.print("socket probe: " .. text)
	local log = HB.db.socketProbeLog or {}
	HB.db.socketProbeLog = log
	log[#log + 1] = ("%.1f [%s] "):format(GetTime(), taken and "taken" or "not taken") .. text
	while #log > MAX_LOG do table.remove(log, 1) end
end

-- blizzard: socket-probe
local function gameFrame()
	local f = rawget(_G, "ItemSocketingFrame")
	if type(f) == "table" and type(f.IsShown) == "function" then return f end
end

-- blizzard: socket-probe
local function report(why)
	say(why .. " (in combat: " .. (InCombatLockdown() and "yes" or "no") .. ")")
	local f = gameFrame()
	say("socketing addon loaded: " .. tostring(C_AddOns.IsAddOnLoaded("Blizzard_ItemSocketingUI"))
		.. "; ItemSocketingFrame: " .. (f and ("shown=" .. tostring(f:IsShown())) or "none"))
	local busy = {}
	for _, slot in ipairs(SLOTS) do
		local p = GetUIPanel and GetUIPanel(slot)
		if p then busy[#busy + 1] = slot .. "=" .. tostring(p.GetName and p:GetName()) end
	end
	say("panel slots: " .. (#busy > 0 and table.concat(busy, ", ") or "none"))
	local name = C_ItemSocketInfo.GetSocketItemInfo()
	local n = C_ItemSocketInfo.GetNumSockets() or 0
	say("item: " .. tostring(name) .. "; sockets: " .. n)
	for i = 1, n do
		say(("socket %d: type %s, existing %s, new %s"):format(i, tostring(C_ItemSocketInfo.GetSocketTypes(i)),
			tostring((C_ItemSocketInfo.GetExistingSocketInfo(i))), tostring((C_ItemSocketInfo.GetNewSocketInfo(i)))))
	end
end

-- the loaded game window's own openers off
-- blizzard: socket-probe
local function quietGameFrame()
	local f = gameFrame()
	if not f then return end
	for _, e in ipairs(GAME_EVENTS) do f:UnregisterEvent(e) end
	say("ItemSocketingFrame's events unregistered")
end

-- blizzard: socket-probe
local function take()
	if taken then say("already taken; /reload to undo") return end
	local f = gameFrame()
	if f and f:IsShown() then say("close the game's socketing window first, then take again") return end
	GameEvent.UnregisterInternalEvent("SOCKET_INFO_UPDATE")
	taken = true
	say("the game's router no longer opens socketing")
	quietGameFrame()
	say("now Shift-right-click an item with sockets; /reload gives the game's socketing back")
end

-- blizzard: socket-probe
local function command(arg)
	local words = {}
	for w in HB.Trim(arg or ""):lower():gmatch("%S+") do words[#words + 1] = w end
	local m = words[1] or "report"
	if (m == "click" or m == "apply" or m == "close") and not taken then
		say(m .. " works only after take: the game's own socketing window is left alone")
		return
	end
	if m == "take" then take()
	elseif m == "report" then report("report")
	elseif m == "click" then
		local i = tonumber(words[2])
		local n = C_ItemSocketInfo.GetNumSockets() or 0
		if not (i and i == math.floor(i) and i >= 1 and i <= n) then
			say("click needs a socket number from 1 to " .. n)
			return
		end
		C_ItemSocketInfo.ClickSocketButton(i)
		report("after click " .. i)
	elseif m == "apply" then
		-- the empty-socket trial only: a gem replacing another needs the game's confirmation
		for s = 1, C_ItemSocketInfo.GetNumSockets() or 0 do
			if C_ItemSocketInfo.GetNewSocketInfo(s) and C_ItemSocketInfo.GetExistingSocketInfo(s) then
				say("apply refused: socket " .. s .. " would replace a gem; use close")
				return
			end
		end
		C_ItemSocketInfo.AcceptSockets()
		say("apply called")
	elseif m == "close" then
		C_ItemSocketInfo.CloseSocketInfo()
		say("close called")
	elseif m == "clear" then
		HB.db.socketProbeLog = nil
		HB.print("socket probe: log cleared")
	else
		say("commands: take; report; click N; apply; close; clear")
	end
end

-- blizzard: socket-probe
function M:OnEnable()
	self:RegisterSlash("socketprobe", command, "take | report | click N | apply | close | clear - socketing probe")
	for _, e in ipairs(LOGGED) do
		self:RegisterEvent(e, function() if taken then report(e) end end)
	end
	for _, e in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
		self:RegisterEvent(e, function(addon, call)
			if taken and addon == "HaploBox" then say(e .. " " .. tostring(call)) end
		end)
	end
	self:RegisterEvent("ADDON_LOADED", function(addon)
		if taken and addon == "Blizzard_ItemSocketingUI" then quietGameFrame() end
	end)
end
