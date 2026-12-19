-- Streamer mode (setting part "streamer"): a clean screen. The game's interface is hidden as
-- the game's own hide-the-interface key does it, except HaploBox's unit frames, action bars,
-- cast bars, team frame and decurse bar, and the game's questions that need an answer (the
-- dialogs: resurrect, summon, trade, invites; the ready check and the dungeon queue's popup),
-- which move to a frame of their own while it lasts.
-- Nameplates are not part of the interface and stay. Each toon has its own key; the leader's
-- team key turns it on or off on the followers (Sm|1, Sm|0). Never saved: every login and
-- /reload starts with the normal screen. Hiding the interface and moving protected frames
-- is refused in combat, so a press in combat takes effect when combat ends.
local HB = HaploBox

local M = HB.NewModule("streamer", {
	home = "advanced",
	title = "Streamer mode",
	help = "Hide the interface while keeping combat frames, action bars, the decurse bar, nameplates and game prompts visible. Each login starts with the normal screen. Assign keys in Esc > Options > Game > Keybindings > AddOns > HaploBox.",
	default = false,
})

-- the interface's frames that stay, by name; every action bar is "HaploBoxActionBar" and its
-- id (lower-case letters and digits)
local KEEP = { HaploBoxPlayerFrame = true, HaploBoxPetFrame = true, HaploBoxTargetFrame = true,
	HaploBoxTargetTargetFrame = true, HaploBoxFocusFrame = true, HaploBoxClassResources = true,
	HaploBoxPlayerCastBar = true, HaploBoxTargetCastBar = true, HaploBoxFocusCastBar = true,
	HaploBoxPartyFrame = true, HaploBoxDecurseBar = true, HaploBoxDeathControls = true,
	StaticPopup1 = true, StaticPopup2 = true, StaticPopup3 = true, StaticPopup4 = true,   -- blizzard: streamer-kept
	ReadyCheckFrame = true, LFGDungeonReadyPopup = true }

local holder           -- the frames that stay, at the interface's scale, while on
local moved = {}       -- frame -> its frame level, while it sits in the holder
local watched = {}     -- the kept frames whose showing is watched
local on = false
local pending          -- the state wanted when combat ends; nil: none
local teamOn = false   -- what the leader's team key sent last
local RESCAN = 1       -- seconds between looks for a kept frame made while on (a bar made later)
local rescan

local function kept(f)
	if HB.Call(f.IsForbidden, f) then return false end
	local name = HB.Str(HB.Call(f.GetName, f))
	return name ~= nil and (KEEP[name] or name:find("^HaploBoxActionBar[%l%d]+$") ~= nil)
end

local function fitHolder()
	if holder then holder:SetScale(UIParent:GetScale()) end
end

-- the kept frames still on the interface into the holder; never in combat, where moving a
-- frame with protected children is refused
local moveKept
local function onKeptShown()
	if not on then return end
	if InCombatLockdown() then HB.AfterCombat("streamer-kept", moveKept) else moveKept() end
end
moveKept = function()
	if InCombatLockdown() then return end
	for _, f in ipairs({ UIParent:GetChildren() }) do
		if kept(f) then
			moved[f] = f:GetFrameLevel()
			f:SetParent(holder)
			f:SetFrameLevel(moved[f])
			-- the game puts a popup back on the interface each time it shows one
			if not watched[f] then
				watched[f] = true
				f:HookScript("OnShow", onKeptShown)   -- blizzard: streamer-kept
			end
		end
	end
end

local function set(want)
	if want == on then return end
	if want then
		if not holder then
			holder = CreateFrame("Frame", "HaploBoxStreamer")
			holder:SetAllPoints(UIParent)
		end
		fitHolder()
		holder:SetFrameLevel(UIParent:GetFrameLevel())
		moveKept()
		UIParent:Hide()
		rescan = C_Timer.NewTicker(RESCAN, moveKept)
	else
		rescan:Cancel()
		rescan = nil
		HB.CancelAfterCombat("streamer-kept")
		UIParent:Show()
		for f, level in pairs(moved) do
			f:SetParent(UIParent)
			f:SetFrameLevel(level)
		end
		wipe(moved)
	end
	on = want
end

-- now, or when combat ends; a second press in combat takes the first back
local function ask(want)
	if not InCombatLockdown() then
		pending = nil
		HB.CancelAfterCombat("streamer")
		set(want)
		return
	end
	if want == on then
		pending = nil
		HB.CancelAfterCombat("streamer")
		HB.print("streamer mode stays " .. (on and "on" or "off"))
		return
	end
	pending = want
	HB.AfterCombat("streamer", function() pending = nil set(want) end)
	HB.print("streamer mode " .. (want and "on" or "off") .. " after combat")
end

local function needsPart()
	if M.enabled then return false end
	HB.print("streamer mode needs the Streamer mode part")
	return true
end

HB.Streamer = {}

-- this toon: the clean screen, or the normal one again
function HB.Streamer.Toggle()
	if needsPart() then return end
	local current = pending
	if current == nil then current = on end
	ask(not current)
end

-- the leader: the clean screen on every follower in the group, or the normal one again
function HB.Streamer.ToggleTeam()
	if needsPart() then return end
	if not HB.IAmLeader() then HB.print("only the team leader can do that") return end
	if not IsInGroup() then HB.print("no group to tell") return end
	teamOn = not teamOn
	HB.SendGroup("Sm|" .. (teamOn and "1" or "0"))
	HB.print("streamer mode " .. (teamOn and "on" or "off") .. " on the followers")
end

function HB.Test.Streamer() return on, holder, pending end

function M:OnEnable()
	self:RegisterComm("Sm", function(_, msg)
		if msg == "Sm|1" then ask(true) elseif msg == "Sm|0" then ask(false) end
	end)
	self:RegisterEvent("UI_SCALE_CHANGED", fitHolder)
	self:RegisterEvent("DISPLAY_SIZE_CHANGED", fitHolder)
end
