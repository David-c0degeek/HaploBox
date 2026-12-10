-- Leader alerts: what the leader hears about the team. A follower that stops (or,
-- with alertOnFollowStart, starts) following; followers' cast errors (E|<code>,
-- sent by each follower with relayErrors on, shown with showRelayedErrors on); a
-- toon's bags filling up; a hunter's ammo running low or out; and, on every team
-- client, a team member's level-up.
local HB = HaploBox

local M = HB.NewModule("alerts", {
	title = "Leader alerts",
	help = "Tells the leader when a follower stops following, cannot cast, fills its bags or runs low on ammo.",
	defaults = {
		alertOnFollowStart = false,  -- leader also gets a (green) message when a follower starts following
		relayErrors        = true,   -- followers send cast errors to the leader
		showRelayedErrors  = true,   -- leader prints them in chat
		bagFullAlert       = true,   -- leader: message when a toon's bags are full
		ammoAlert          = true,   -- leader: message when a toon's ammo runs low or out
		dingAlert          = true,   -- message when another team member levels up
	},
	options = {
		follow = {
			{ "alertOnFollowStart", "toggle", "Also show a message when a follower starts following", who = "leader" },
			{ "relayErrors", "toggle", "Send my cast errors (range, line of sight, mana) to the leader", who = "followers" },
			{ "showRelayedErrors", "toggle", "Show followers' cast errors in chat", who = "leader" },
			{ "bagFullAlert", "toggle", "Message when a character's bags are full", who = "leader" },
			{ "ammoAlert", "toggle", "Message when a character's ammo runs low or out", who = "leader" },
			{ "dingAlert", "toggle", "Message when a team member levels up",
				help = "Read from the stats the team sends; your own level-up the game shows." },
			{ "testAlert", "action", "Test leader alert", run = function() SlashCmdList.HAPLOBOX("test alert") end },
		},
	},
})

local ERRORS = {  -- UI error global -> short code -> text shown to the leader
	{ "ERR_OUT_OF_RANGE", "R", "out of range" },
	{ "ERR_SPELL_OUT_OF_RANGE", "R", "out of range" },
	{ "SPELL_FAILED_LINE_OF_SIGHT", "L", "no line of sight" },
	{ "SPELL_FAILED_MOVING", "V", "can't cast while moving" },
	{ "SPELL_FAILED_BAD_TARGETS", "B", "invalid target" },
	{ "SPELL_FAILED_UNIT_NOT_INFRONT", "F", "target not in front" },
	{ "ERR_BADATTACKFACING", "F", "target not in front" },
	{ "ERR_OUT_OF_MANA", "M", "out of mana" },
	{ "SPELL_FAILED_SILENCED", "S", "silenced" },
	{ "SPELL_FAILED_STUNNED", "S", "stunned" },
	{ "ERR_SPELL_COOLDOWN", "C", "spell on cooldown" },
}
local ERROR_TEXT = {}
for _, e in ipairs(ERRORS) do ERROR_TEXT[e[2]] = e[3] end

local function onFollowChanged(sender, code)
	if not HB.IAmLeader() then return end
	if code == "X" then
		HB.PlaySound("leaderAlert")
		HB.LeaderAlert(HB.ShortName(sender) .. " stopped following!")
	elseif HB.db.alertOnFollowStart then
		HB.LeaderAlert(HB.ShortName(sender) .. " is following", { r = 0.2, g = 1, b = 0.2 })
	end
end

local function onStatsChanged(name, s, old)
	-- a level-up of another team member (the game shows this toon's own)
	if HB.db.dingAlert and old and old.lvl and s.lvl and s.lvl > old.lvl
		and HB.Norm(name) ~= HB.Norm(HB.UnitIdent("player")) then
		HB.print("|cffffff00" .. HB.ShortName(name) .. "|r reached level " .. s.lvl .. "!")
	end
	if HB.db.bagFullAlert and HB.IAmLeader() and s.free == 0 and (s.slots or 0) > 0
		and old and (old.free or 0) > 0 then
		HB.print("|cffff4444" .. HB.ShortName(name) .. ": bags are full|r")
		HB.PlaySound("bagsFull")
	end
	-- ammo: once on going low and once on running out; going back up re-arms
	local low = tonumber(HB.db.ammoLow) or 200
	if HB.db.ammoAlert and HB.IAmLeader() and s.ammo and old and old.ammo then
		if s.ammo == 0 and old.ammo > 0 then
			HB.print("|cffff4444" .. HB.ShortName(name) .. ": out of ammo|r")
			HB.PlaySound("ammoLow")
		elseif s.ammo > 0 and s.ammo <= low and old.ammo > low then
			HB.print("|cffffaa33" .. HB.ShortName(name) .. ": ammo low (" .. s.ammo .. ")|r")
			HB.PlaySound("ammoLow")
		end
	end
end

local errorThrottle = {}
local function onUIError(_, msg)
	if not HB.db.relayErrors or HB.IAmLeader() or HB.secret(msg) then return end
	for _, e in ipairs(ERRORS) do
		if _G[e[1]] and msg == _G[e[1]] then  -- blizzard: ui-error-relay
			local now = GetTime()
			if (errorThrottle[e[2]] or 0) < now then
				errorThrottle[e[2]] = now + 2
				HB.SendGroup("E|" .. e[2])
			end
			return
		end
	end
end

local function onError(sender, msg)
	if not (HB.IAmLeader() and HB.db.showRelayedErrors) then return end
	local _, code = strsplit("|", msg)
	local text = ERROR_TEXT[code]
	if not text then return end   -- only the errors this version knows, never the sender's own text
	HB.print("|cffffaa00" .. HB.ShortName(sender) .. ":|r " .. text)
end

function M:OnEnable()
	self:RegisterCallback("FollowChanged", onFollowChanged)
	self:RegisterCallback("StatsChanged", onStatsChanged)
	self:RegisterEvent("UI_ERROR_MESSAGE", onUIError)
	self:RegisterComm("E", onError)
end
