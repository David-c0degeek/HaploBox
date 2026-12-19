-- Whisper forwarding. A follower forwards whispers from outside the team to the leader:
--   W|<flags>|<from>|<i>|<n>|<text>   flags: GM (from a GM), H (text hidden by the game)
-- The leader answers with /hb r <text>, which sends Y|<toon>|<to>|<i>|<n>|<text>, or by
-- whispering the toon directly within 5 minutes of the last whisper it forwarded.
-- The toon whispers the text on and answers K|<to>|ok, fail, hidden or off (relaying
-- turned off). "ok" only means the game took the whisper and did not say, within a
-- second, that nobody by that name is online: the game never confirms delivery.
-- W, Y and K are addon whispers between the two toons, never sent to the group; long
-- text goes in pieces (HB.SendText in Core.lua).
local HB = HaploBox

-- W and Y carry no id, so a new first piece starts the text over
local pieces = HB.NewAssembler({ ordered = true })

local M = HB.NewModule("whispers", {
	title = "Whispers",
	help = "Followers pass whispers on to the leader, who can answer through them.",
	defaults = {
		forwardWhispers = true,  -- followers: forward whispers from outside the team to the leader
		relayReplies    = true,  -- followers: pass the leader's replies on to the last whisperer
	},
	options = {
		whispers = {
			{ "forwardWhispers", "toggle", "Forward whispers from outside the team to the leader", who = "followers" },
			{ "relayReplies", "toggle", "Pass the leader's replies on (leader whispers this character, or /hb r)", who = "followers" },
		},
	},
})

local RELAY_WINDOW = 300
-- The leader's forwarded lines by number (HB.relays: n -> { toon, who }, .seq the newest),
-- the last ROUTES_KEPT of them; a leader change drops them (Core.lua) and numbers are never
-- used twice in a login. The whisperer's name on a line links to <login epoch>-<n> (lines
-- shown again after a /reload carry an older epoch and open nothing); a click types
-- "/hb rl <epoch>-<n> ", which answers that line whatever came after it.
local ROUTES_KEPT = 50
local REPLY_LINK = "addon:HaploBox:reply:"
local routeEpoch, routeCount = 0, 0

local lastWhisperer, lastWhisperAt, forwardedTo = nil, 0, nil
local forwardSeq, armedSeq = 0, 0  -- forwards started / the newest one that reached the leader
local relayWatch = {}  -- normalized name -> { who, leader, token } while we wait for "not online"
local notFoundPattern

local function relayTo(who, text, leader)
	local fn = C_ChatInfo and C_ChatInfo.SendChatMessage
	local ok = fn and pcall(fn, text, "WHISPER", nil, who)
	if not ok then HB.Whisper(leader, "K|" .. who .. "|fail") return end
	local key = HB.Norm(who) or who
	local w = { who = who, leader = leader }
	relayWatch[key] = w
	C_Timer.After(1, function()
		if relayWatch[key] ~= w then return end
		relayWatch[key] = nil
		HB.Whisper(leader, "K|" .. who .. "|ok")
	end)
end

-- CHAT_MSG_SYSTEM: "No player named X is currently playing." right after a relay.
local function relayNotFound(msg)
	local name = notFoundPattern and msg:match(notFoundPattern)
	local w = name and relayWatch[HB.Norm(name) or name]
	if not w then return false end
	relayWatch[HB.Norm(name) or name] = nil
	HB.Whisper(w.leader, "K|" .. w.who .. "|fail")
	return true
end

local function onWhisper(text, sender, _, _, _, flag)
	sender = HB.Str(sender)
	local leader = HB.LeaderToTell()
	if not sender or not leader then return end
	if HB.IsLeaderName(sender) then
		-- the leader answers a forwarded whisper by whispering this toon
		if not HB.db.relayReplies or not lastWhisperer or GetTime() - lastWhisperAt > RELAY_WINDOW then return end
		if HB.Norm(sender) ~= HB.Norm(forwardedTo) then return end  -- forwarded to a previous leader
		if HB.secret(text) or type(text) ~= "string" then HB.Whisper(sender, "K|" .. lastWhisperer .. "|hidden") return end
		relayTo(lastWhisperer, text, sender)
		return
	end
	if not HB.db.forwardWhispers or HB.IsTeamName(sender) then return end
	-- The direct-reply window opens only once the whole whisper has gone to the leader
	-- (until then the leader has not seen it), and it runs from the stranger's whisper:
	-- relaying a reply does not extend it. A forward that finishes after a newer one
	-- does not take the window back.
	forwardSeq = forwardSeq + 1
	local seq, at = forwardSeq, GetTime()
	local function done()
		if seq < armedSeq then return end
		armedSeq = seq
		lastWhisperer, lastWhisperAt, forwardedTo = sender, at, leader
	end
	local flags = (flag == "GM" or flag == "DEV") and "GM" or ""
	local function failed() HB.print("|cffff4444could not forward the whisper from " .. HB.ShortName(sender) .. " to the leader|r") end
	local opts = { check = function() return HB.Norm(HB.LeaderToTell() or "") == HB.Norm(leader) end }
	if HB.secret(text) or type(text) ~= "string" then
		HB.SendText(leader, "W|" .. flags .. "H|" .. sender, "", failed, done, opts)
	else
		HB.SendText(leader, "W|" .. flags .. "|" .. sender, text, failed, done, opts)
	end
end

local function onWhisperForward(sender, msg)
	if not HB.IAmLeader() then return end
	local flags, who, i, n, piece = msg:match("^W|([^|]*)|([^|]*)|(%d+)|(%d+)|(.*)$")
	if not who or who == "" then return end
	local text = pieces:Add("W" .. sender, i, n, piece)
	if not text then return end
	routeCount = routeCount + 1
	local relays = HB.relays or {}
	HB.relays = relays
	relays.seq = routeCount
	relays[routeCount], relays[routeCount - ROUTES_KEPT] = { toon = sender, who = who }, nil
	local gm = flags:find("GM") and "|cff00ccff<GM>|r " or ""
	local body = flags:find("H") and "|cff999999(the game hid the text)|r" or text
	local c = (ChatTypeInfo and ChatTypeInfo.WHISPER) or { r = 1, g = 0.5, b = 1 }
	local name = "|H" .. REPLY_LINK .. routeEpoch .. "-" .. routeCount .. "|h[" .. HB.ShortName(who) .. "]|h"
	DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[" .. HB.ShortName(sender) .. "]|r " .. gm .. name
		.. " whispers: " .. body, c.r, c.g, c.b)
	HB.PlaySound("whisperIn")
end

local function onReplyRequest(sender, msg)
	if HB.Norm(HB.LeaderToTell() or "") ~= HB.Norm(sender) then return end
	local toon, who, i, n, piece = msg:match("^Y|([^|]*)|([^|]*)|(%d+)|(%d+)|(.*)$")
	if not who or who == "" or HB.Norm(toon) ~= HB.Norm(HB.UnitIdent("player")) then return end
	local text = pieces:Add("Y" .. sender, i, n, piece)
	if not text or text == "" then return end
	if not HB.db.relayReplies then HB.Whisper(sender, "K|" .. who .. "|off") return end
	relayTo(who, text, sender)
end

local function onRelayResult(sender, msg)
	local _, who, result = strsplit("|", msg)
	if not HB.IAmLeader() then return end
	if result == "ok" then
		HB.print("|cffff80ffreply passed to " .. HB.ShortName(sender) .. " for " .. HB.ShortName(who) .. "|r")
	elseif result == "hidden" then
		HB.print("|cffff4444" .. HB.ShortName(sender) .. " could not read your reply (hidden by the game); use /hb r|r")
	elseif result == "off" then
		HB.print("|cffff4444" .. HB.ShortName(sender) .. " has reply relaying turned off|r")
	else
		HB.print("|cffff4444" .. HB.ShortName(sender) .. " could not whisper " .. HB.ShortName(who) .. "|r")
	end
end

-- route: a kept line { toon, who }, or nil for the newest
local function replyVia(lr, text)
	lr = lr or (HB.relays and HB.relays[HB.relays.seq])
	if not lr then HB.print("no forwarded whisper to reply to") return end
	if not text or text == "" then
		HB.print("/hb r <text> replies to " .. HB.ShortName(lr.who) .. " via " .. HB.ShortName(lr.toon))
		return
	end
	HB.SendText(lr.toon, "Y|" .. lr.toon .. "|" .. lr.who, text, function()
		HB.print("|cffff4444could not send your reply to " .. HB.ShortName(lr.toon) .. " (too long, or the message failed)|r")
	end)
end

local function Reply(text) replyVia(nil, text) end

-- "/hb rl <epoch>-<n> <text>", the draft a click on a line's name opens: that line's route
local function ReplyLine(arg)
	local epoch, id, text = (arg or ""):match("^(%d+)%-(%d+)%s+(.*)$")
	local lr = tonumber(epoch) == routeEpoch and HB.relays and HB.relays[tonumber(id)]
	if not lr then HB.print("that forwarded whisper is too old; use /hb r") return end
	replyVia(lr, text)
end

-- blizzard: error-chat-link
-- blizzard: chat-open
local function onLink(_, link)
	if type(link) ~= "string" or not HB.IAmLeader() then return end
	local epoch, id = link:match("^" .. REPLY_LINK .. "(%d+)%-(%d+)$")
	id = tonumber(id)
	if tonumber(epoch) ~= routeEpoch or not (HB.relays and HB.relays[id]) then return end
	ChatFrameUtil.OpenChat("/hb rl " .. epoch .. "-" .. id .. " ")
end

-- CHAT_MSG_SYSTEM: only the "not online" answer to a relayed reply matters here.
local function onSystem(msg)
	if HB.secret(msg) or type(msg) ~= "string" then return end
	relayNotFound(msg)
end

function M:OnEnable()
	routeEpoch = HB.LoginEpoch("whisperRouteEpoch")
	-- whisper messages carry free text (which may contain "|"), so they are matched whole
	self:RegisterComm("W", function(sender, msg) onWhisperForward(sender, msg) end)
	self:RegisterComm("Y", function(sender, msg) onReplyRequest(sender, msg) end)
	self:RegisterComm("K", function(sender, msg) onRelayResult(sender, msg) end)
	self:RegisterSlash("r", Reply, "<text> - leader: reply to the last forwarded whisper, through the toon that got it")
	self:RegisterSlash("reply", Reply)
	self:RegisterSlash("rl", ReplyLine, "<line> <text> - leader: reply to one forwarded whisper (a click on its name types this)")
	self:RegisterEvent("CHAT_MSG_WHISPER", onWhisper)
	self:RegisterEvent("CHAT_MSG_SYSTEM", onSystem)
	EventRegistry:RegisterCallback("SetItemRef", onLink, M)
	if type(ERR_CHAT_PLAYER_NOT_FOUND_S) == "string" then notFoundPattern = HB.formatToPattern(ERR_CHAT_PLAYER_NOT_FOUND_S) end
end
