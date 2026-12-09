-- The team: its members and roles, the team message every toon checks, setting the
-- team from the group, the team list the leader edits in the settings, and offers
-- from a new leader. Core.lua holds the protocol table that decides who may send the
-- team (M) and role (R) messages, and the leader itself (HB.SetLeaderRaw).
local HB = HaploBox

local print_, debug, str, shortName = HB.print, HB.debug, HB.Str, HB.ShortName
local send, whisper = HB.SendGroup, HB.Whisper
local clean, validRole = HB.CleanName, HB.ValidRole
local groupUnit, inGroup, isTeamName = HB.GroupUnit, HB.InGroup, HB.IsTeamName
local refreshTeam, setLeader = HB.RefreshTeam, HB.SetLeaderRaw
local ShowTeamOffer, HideTeamOffer  -- the popup, at the end of this file

local function setRole(name, role)
	HaploBoxTeam.roles = HaploBoxTeam.roles or {}
	local key = HB.Norm(name)
	for n in pairs(HaploBoxTeam.roles) do
		if HB.Norm(n) == key then HaploBoxTeam.roles[n] = nil end
	end
	HaploBoxTeam.roles[name] = role
end

-- list: { name = , role = } with role nil when unknown. An unknown role keeps the
-- role this toon has stored for that name.
local function applyTeam(leader, list)
	local old = HaploBoxTeam.roles or {}
	setLeader(leader)
	if HB.BumpLeaderEpoch then HB.BumpLeaderEpoch(leader) end
	HaploBoxTeam.order = {}
	HaploBoxTeam.roles = {}
	for _, m in ipairs(list) do
		HaploBoxTeam.order[#HaploBoxTeam.order + 1] = m.name
		local role = validRole(m.role)
		if not role then
			local key = HB.Norm(m.name)
			for n, r in pairs(old) do
				if HB.Norm(n) == key then role = validRole(r) end
			end
		end
		HaploBoxTeam.roles[m.name] = role
	end
	refreshTeam()
	if HB.ApplyRoles then C_Timer.After(0.5, HB.ApplyRoles) end
end

function HB.TeamSummary()
	local parts = {}
	for _, n in ipairs(HaploBoxTeam.order or {}) do
		local r = HB.RoleOf(n) or "?"
		parts[#parts + 1] = n .. " (" .. (HB.IsLeaderName(n) and "leader, " or "") .. r .. ")"
	end
	return #parts > 0 and table.concat(parts, ", ") or "no team set"
end

-- The team message and the checks every receiver makes (parseTeam), shared by
-- /hb team and the settings list.
local TEAM_MAX_BYTES = 255   -- one addon message

local function teamWire(order, roles)
	local wire = {}
	for _, n in ipairs(order) do
		local r = roles and roles[n]
		if roles == nil then r = HB.RoleOf(n) end
		wire[#wire + 1] = clean(n) .. "=" .. (validRole(r) or "none")
	end
	return "M|" .. clean(HB.UnitIdent("player")) .. "|" .. table.concat(wire, ";")
end
local function currentWire() return teamWire(HaploBoxTeam.order or {}) end

-- What every receiver checks (parseTeam), checked before anything is stored or sent:
-- names usable and unique, this toon (the leader) on the list once, one message long.
local function checkTeam(order, roles)
	if #order == 0 then return false, "the list is empty" end
	local seen, me = {}, HB.Norm(HB.UnitIdent("player"))
	for _, n in ipairs(order) do
		local k = HB.Norm(n)
		if type(n) ~= "string" or n == "" or clean(n) ~= n or not k then return false, "a name on the list cannot be sent" end
		if seen[k] then return false, "the name " .. n .. " is there twice" end
		seen[k] = true
	end
	if not seen[me] then return false, "you lead but are not on the list (Add yourself under In the group, not in the team)" end
	if #teamWire(order, roles) > TEAM_MAX_BYTES then return false, "too long" end
	return true
end

-- Group members who are not in the team yet join it only after the leader confirms
-- them by name in a popup. The popup is tied to the exact group it showed: if the
-- group changed before the click, nothing happens and the leader presses again.
local ENROLL_POPUP = "HAPLOBOX_TEAM_ENROLL"
local enrollKey

function HB.SetTeamFromGroup(confirmedKey)
	if not IsInGroup() or IsInRaid() then
		print_("join a party (not a raid) with your team first; in a raid, add members and send the list under Team & roles in the settings")
		return
	end
	local status, key = HB.GroupStatus()
	if status == "uncertain" then print_("a group member's name is not known yet, try again in a moment") return end
	if confirmedKey and confirmedKey ~= key then
		print_("the group changed; press Send team again to see the new names")
		return
	end
	local me = clean(HB.UnitIdent("player"))
	local list, new = {}, {}
	for _, u in ipairs(HB.PartyUnits(true)) do
		local name = clean(HB.UnitIdent(u))
		if name ~= "" then
			local role = HB.RoleOf(name)
			list[#list + 1] = { name = name, role = role }
			if u ~= "player" and not isTeamName(name) then new[#new + 1] = shortName(name) end
		end
	end
	if #new > 0 and confirmedKey ~= key then
		enrollKey = key
		local text = table.concat(new, ", ")
		print_("add " .. text .. " to the team? Confirm in the popup.")
		if HB.UI then
			HB.UI.Ask({
				id = ENROLL_POPUP,
				text = "Add " .. text .. " to your team? Add only your own characters.",
				declineText = CANCEL or "Cancel",
				accept = function()
					local k = enrollKey
					enrollKey = nil
					if k then HB.SetTeamFromGroup(k) end
				end,
				decline = function() enrollKey = nil end,
			})
		end
		return
	end
	enrollKey = nil
	local order, roles = {}, {}
	for _, m in ipairs(list) do order[#order + 1] = m.name roles[m.name] = m.role end
	local ok, why = checkTeam(order, roles)
	if not ok then
		print_("team not set: " .. (why == "too long" and "the names are too long for one team message" or why))
		return
	end
	applyTeam(me, list)
	print_("team set: " .. HB.TeamSummary())
	HB.SendTeamList()   -- the same checked send as the settings list
end

-- My role, from the options panel or /hb role: stored, sent to the group, applied.
function HB.SetMyRole(r)
	if not validRole(r) then print_("role must be " .. table.concat(HB.ROLES, ", ")) return end
	local me = clean(HB.UnitIdent("player"))
	setRole(me, r)
	send("R|" .. r .. "|" .. me)
	refreshTeam()
	if HB.ApplyRoles then HB.ApplyRoles() end
	print_("role set to " .. r .. (IsInGroup() and " (sent to the group)" or ""))
end

-- This toon becomes the leader. In a party the whole group becomes the team (as /hb team).
function HB.MakeMeLeader()
	if IsInGroup() and not IsInRaid() then HB.SetTeamFromGroup() return end
	setLeader(clean(HB.UnitIdent("player")))
	refreshTeam()
	print_("you are the leader. Group up and press it again (or /hb team) to send the team to every toon.")
end

-- ---------------------------------------------------------------- the team list (settings)
-- The leader edits the team in the settings and sends it. An edit changes this toon's
-- team at once; the others get it with "Send": over the group channel only when every
-- group member is in the team, else as one addon whisper per team member in the group
-- (a raid, or a party with someone else), so nobody outside the team gets the names.
-- A queued send goes out only if the team, the leader and the recipient are still the
-- same when it leaves. A removed character is not told: it keeps its old team until
-- it gets a new one.

-- "here" (in my group and online), "offline" (in my group, offline) or "away"
function HB.TeamMemberState(name)
	local unit = groupUnit(name)
	if HB.Norm(name) == HB.Norm(HB.UnitIdent("player")) then return "here" end
	if not unit then return "away" end
	local ok, on = pcall(UnitIsConnected, unit)
	if ok and on == false then return "offline" end
	return "here"
end

-- the leader changed the list since it last went out
function HB.TeamUnsent()
	return HB.IAmLeader() and #(HaploBoxTeam.order or {}) > 0 and HaploBoxTeam.sentWire ~= currentWire()
end

-- op: "up", "down", "remove" or "add", on the member (or group member) of that name.
-- Returns true, or false and why.
function HB.EditTeam(op, name)
	if not HB.IAmLeader() then return false, "only the leader changes the team" end
	local key = HB.Norm(name)
	if not key then return false, "no name" end
	local me = clean(HB.UnitIdent("player"))
	local order, at = {}, nil
	for _, n in ipairs(HaploBoxTeam.order or {}) do order[#order + 1] = n end
	for i, n in ipairs(order) do if HB.Norm(n) == key then at = i end end
	if op == "add" and not at and key == HB.Norm(me) then
		table.insert(order, 1, me)   -- the leader puts itself back on the list, first
		op = nil
	end
	local hasMe = false
	for _, n in ipairs(order) do if HB.Norm(n) == HB.Norm(me) then hasMe = true end end
	if not hasMe then
		table.insert(order, 1, me)
		if at then at = at + 1 end
	end
	if op == "up" or op == "down" then
		if not at then return false, "not in the team" end
		local to = op == "up" and at - 1 or at + 1
		if to < 1 or to > #order then return false, "already at the " .. (op == "up" and "top" or "bottom") end
		order[at], order[to] = order[to], order[at]
	elseif op == "remove" then
		if not at then return false, "not in the team" end
		if HB.IsLeaderName(order[at]) then return false, "the leader stays in the team" end
		table.remove(order, at)
	elseif op == "add" then
		if at then return false, "already in the team" end
		local unit = groupUnit(name)
		local real = unit and clean(HB.UnitIdent(unit)) or ""
		if real == "" or HB.Norm(real) ~= key or HB.Norm(real) == HB.Norm(UNKNOWNOBJECT or "Unknown") then
			return false, "not in your group now"
		end
		order[#order + 1] = real
	elseif op ~= nil then   -- nil: only the missing self was added above
		return false, "unknown change"
	end
	local roles = {}
	for _, n in ipairs(order) do roles[n] = HB.RoleOf(n) end
	local ok, why = checkTeam(order, roles)
	if not ok then return false, why == "too long" and "the team would be too long to send" or why end
	HaploBoxTeam.order, HaploBoxTeam.roles = order, roles
	refreshTeam()
	return true
end

-- every group member is in the team (a plain team party)
local function onlyTeamHere()
	if IsInRaid() then return false end
	local status = HB.GroupStatus()
	return status == "team"
end

-- "Send": the list to the team. Returns true when something was queued.
function HB.SendTeamList()
	if not HB.IAmLeader() then print_("only the leader sends the team") return false end
	if not IsInGroup() then print_("not in a group: nobody to send the team to") return false end
	if HB.GroupStatus() == "uncertain" then print_("a group member's name is not known yet, try again in a moment") return false end
	local msg = currentWire()
	local ok, why = checkTeam(HaploBoxTeam.order or {})
	if not ok and why == "too long" then
		print_(("the team is too long to send (%d bytes, at most %d): remove a member"):format(#msg, TEAM_MAX_BYTES))
		return false
	elseif not ok then
		print_("team not sent: " .. why)
		return false
	end
	local function same() return HB.IAmLeader() and currentWire() == msg end
	local told = false
	local function failed()
		if told then return end
		told = true
		print_("team not sent: the team or the group changed; press Send again")
		if HB.RefreshSettingsViews then HB.RefreshSettingsViews() end
	end
	local function sent()
		if same() then HaploBoxTeam.sentWire = msg end
		if HB.RefreshSettingsViews then HB.RefreshSettingsViews() end
	end
	if onlyTeamHere() then
		HB.SendGroupChecked(msg, nil, sent, function() return same() and onlyTeamHere() end, failed)
		print_("sending the team to the group: " .. HB.TeamSummary())
		return true
	end
	local to = {}
	for _, n in ipairs(HaploBoxTeam.order or {}) do
		if not HB.IsLeaderName(n) and groupUnit(n) then to[#to + 1] = n end
	end
	if #to == 0 then print_("no other team member is in your group") return false end
	local left, bad = #to, false
	for _, n in ipairs(to) do
		whisper(n, msg, function() bad = true failed() end, function()
			left = left - 1
			if left == 0 and not bad then sent() end
		end, function() return same() and groupUnit(n) ~= nil and HB.InTeamOrder(n) end)
	end
	print_("sending the team to " .. #to .. " team member" .. (#to == 1 and "" or "s") .. " (by whisper): " .. HB.TeamSummary())
	return true
end

-- Parses and checks an M| team. Returns the member list, or nil and the reason.
local MAX_TEAM = 40
local function parseTeam(sender, leader, body)
	if not str(leader) or HB.Norm(sender) ~= HB.Norm(leader) then return nil, "sender is not the leader it names" end
	if not inGroup(sender) then return nil, "sender is not in my group" end
	local list, seen = {}, {}
	for entry in (body or ""):gmatch("[^;]+") do
		local name, role = entry:match("^(.-)=(%a*)$")
		local key = name and HB.Norm(name)
		if not key or key == "" then return nil, "bad entry" end
		if seen[key] then return nil, "duplicate name " .. name end
		seen[key] = true
		list[#list + 1] = { name = name, role = validRole(role) }
	end
	if #list == 0 or #list > MAX_TEAM then return nil, "bad team size" end
	if not seen[HB.Norm(leader)] then return nil, "leader missing from the team" end
	if not seen[HB.Norm(HB.UnitIdent("player"))] then return nil, "this toon is not in the team" end
	return list
end

local pendingTeam  -- a team offered by someone who is not this toon's leader

local function onTeamMessage(sender, leader, body)
	local list, why = parseTeam(sender, leader, body)
	if not list then debug("team from " .. tostring(sender) .. " ignored: " .. why) return end
	if HB.IsLeaderName(sender) then
		pendingTeam = nil
		HideTeamOffer()
		applyTeam(leader, list)
		print_("team set by |cffffff00" .. shortName(leader) .. "|r: " .. HB.TeamSummary())
		return
	end
	-- the first offer stays until answered: another leader's waits for that; a newer
	-- offer from the same leader takes its place; one from a leader who left the group
	-- no longer holds the line
	local p = pendingTeam
	if p and HB.Norm(p.leader) ~= HB.Norm(leader) and inGroup(p.leader) then
		print_("team offer from " .. shortName(leader) .. " ignored: answer " .. shortName(p.leader) .. "'s offer first")
		return
	end
	pendingTeam = { leader = leader, list = list }
	local names = {}
	for i, m in ipairs(list) do names[i] = shortName(m.name) end
	print_("|cffffff00" .. shortName(leader) .. "|r wants to lead the team (" .. table.concat(names, ", ")
		.. "). Accept in the popup, or type |cffffff00/hb accept|r.")
	ShowTeamOffer()
end

-- The waiting offer as text for the popup: leader, member names. nil when none.
local function pendingTeamText()
	local p = pendingTeam
	if not p then return nil end
	local names = {}
	for i, m in ipairs(p.list) do names[i] = shortName(m.name) end
	return shortName(p.leader), table.concat(names, ", ")
end

-- /hb accept, the popup or the key binding: take the team offered by someone who is
-- not (yet) this toon's leader.
function HB.AcceptTeam()
	local p = pendingTeam
	HideTeamOffer()
	if not p then print_("no team offer to accept") return end
	pendingTeam = nil
	if not inGroup(p.leader) then print_(shortName(p.leader) .. " is no longer in your group") return end
	applyTeam(p.leader, p.list)
	print_("team accepted from |cffffff00" .. shortName(p.leader) .. "|r: " .. HB.TeamSummary())
end

local function DeclineTeam()
	if not pendingTeam then return end
	print_("team from " .. shortName(pendingTeam.leader) .. " declined")
	pendingTeam = nil
end

-- /hb leader and the "make my target the leader" key binding.
-- fromTarget: the name was taken from the current target (key binding, /hb leader
-- with no name), which must be a player.
function HB.SetLeaderName(name, fromTarget)
	if fromTarget and not (UnitExists("target") and UnitIsPlayer("target")) then
		print_("target a player character to make it the leader")
		return
	end
	name = str(name) and clean(name)
	if not name or name == "" then print_("no target and no name given") return end
	setLeader(name)
	if HB.BumpLeaderEpoch then HB.BumpLeaderEpoch(name) end
	refreshTeam()
	print_("leader set to |cffffff00" .. name .. "|r")
end

local function onRoleMessage(sender, role, name)
	if HB.Norm(sender) ~= HB.Norm(name) then return end
	role = validRole(role)
	if not role then return end
	setRole(name, role)
	refreshTeam()
	debug(name .. " is now " .. role)
end

-- ---------------------------------------------------------------- team offer popup
-- A team offer from a new leader shows an Accept / Decline popup on this toon, after
-- combat if it arrives in combat. /hb accept and the key binding do the same.
local OFFER_POPUP = "HAPLOBOX_TEAM_OFFER"

function ShowTeamOffer()
	local leader, names = pendingTeamText()
	if not leader or not HB.UI then return end
	if InCombatLockdown() then
		HB.UI.HideAsk(OFFER_POPUP)   -- an older text never stays up for a newer offer
		HB.AfterCombat("teamOffer", ShowTeamOffer)
		return
	end
	HB.CancelAfterCombat("teamOffer")
	-- the popup answers the offer it shows, and no other
	local shown = pendingTeam
	HB.UI.Ask({  -- a newer offer from the same leader takes this one's place
		id = OFFER_POPUP,
		text = leader .. " wants to lead your team (" .. names .. ").",
		data = shown,
		accept = function(d) if pendingTeam == d then HB.AcceptTeam() end end,
		decline = function(d) if pendingTeam == d then DeclineTeam() end end,  -- a click only, not Esc
	})
end

function HideTeamOffer()
	HB.CancelAfterCombat("teamOffer")
	if HB.UI then HB.UI.HideAsk(OFFER_POPUP) end
end

HB.OnTeamMessage, HB.OnRoleMessage = onTeamMessage, onRoleMessage
HB.Test.PendingTeamText = pendingTeamText
