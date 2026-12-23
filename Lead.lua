-- Leader handover and role controls.
--
-- Handover: "Take over as leader" (/hb lead, a key binding) makes this toon the
-- HaploBox leader and keeps the team, its order and its roles. It sends
-- H|<epoch>|<rosterHash> to the group. A toon takes it only from an accepted team
-- member who is in its group, only when both have the same team, and only when it
-- is newer than the leader change it has. Two offers with the same epoch: the lower
-- name wins, so every toon picks the same leader. Nothing is replaced automatically
-- when a leader dies or disconnects.
--
-- Role controls: three secure buttons for key bindings, set out of combat only:
--   HaploBoxFollowLeader   /follow <leader>
--   HaploBoxAssistLeader   assist <leader> (type "assist": also works from the player's
--                          own macro, where a type "macro" button would be ignored)
--   HaploBoxFollowHealer   /follow <the team's one healer> (the healer follows the leader;
--                          on the leader it follows the healer, owner decision)
-- They do nothing solo, in a raid and before the group is confirmed; someone outside
-- the team in the party changes nothing. HaploBox never presses them.
local HB = HaploBox
local OnRoleControlsPending  -- defined further down, called earlier

local M = HB.NewModule("lead", {
	shortTitle = "Lead & follow",
	title = "Leader handover and follow/assist keys",
	help = "Hand the leader role to another toon, and keys for follow and assist.",
	defaults = {
		leadButton = true,  -- a Lead button on team members that are not the leader
	},
	options = {
		follow = {
			{ "leadButton", "toggle", "Lead button: click it to take over as leader", who = "followers",
				help = "Shown on team members that are not the leader, in a party (also with someone outside the team in it). Works in combat; move it in unlock mode (/hb unlock). Same as /hb lead." },
		},
	},
})

local AHEAD = 3600   -- seconds a handover's epoch may run ahead of the server's time

local now = HB.ServerTime

-- ---------------------------------------------------------------- roster hash
-- Same team, any order and any roles: names normalized, sorted, length-prefixed.
local function rosterHash(order)
	local keys, seen = {}, {}
	for _, n in ipairs(order or {}) do
		local k = HB.Norm(n)
		if k and not seen[k] then seen[k] = true keys[#keys + 1] = k end
	end
	table.sort(keys)
	local parts = {}
	for i, k in ipairs(keys) do parts[i] = #k .. ":" .. k end
	local s = table.concat(parts, ";")
	local a, b = 1, 0
	for i = 1, #s do
		a = (a + s:byte(i)) % 65521
		b = (b + a) % 65521
	end
	return tostring(b * 65536 + a)
end

local function teamHash() return rosterHash(HaploBoxTeam and HaploBoxTeam.order) end

-- (epoch, name) order: higher epoch wins; equal epoch: lower normalized name wins.
local function newer(epoch, key)
	local have = tonumber(HaploBoxTeam.leaderEpoch) or 0
	if epoch ~= have then return epoch > have end
	local haveKey = HaploBoxTeam.leaderEpochName
	if type(haveKey) ~= "string" then return true end
	return key < haveKey
end

local function record(epoch, name)
	HaploBoxTeam.leaderEpoch = epoch
	HaploBoxTeam.leaderEpochName = HB.Norm(name)
end

-- Called by Core whenever a full team (M) or /hb leader sets the leader: the epoch
-- only ever goes up, so an older handover arriving late cannot undo it.
function HB.BumpLeaderEpoch(name)
	-- a new leader always moves the epoch up; the same leader again (a team message
	-- sent twice) keeps it, so every toon counts the same however many it received
	local have = tonumber(HaploBoxTeam.leaderEpoch) or 0
	local e = HB.Norm(name) ~= HaploBoxTeam.leaderEpochName and math.max(have + 1, now()) or math.max(have, now())
	record(e, name)
end

-- ---------------------------------------------------------------- handover
function HB.TakeLead()
	if not M.enabled then HB.print("leader handover is switched off") return end
	local me = HB.UnitIdent("player")
	if not IsInGroup() then HB.print("join a party with your team first") return end
	if IsInRaid() then HB.print("taking over as leader works in a party, not in a raid") return end
	if not (HaploBoxTeam.order and #HaploBoxTeam.order > 0) then HB.print("no team yet: use /hb team on the leader first") return end
	if not HB.IsTeamName(me) then HB.print("this toon is not in the team") return end
	if HB.IAmLeader() then HB.print("you are already the leader") return end
	local epoch = math.max((tonumber(HaploBoxTeam.leaderEpoch) or 0) + 1, now())
	record(epoch, me)
	HB.SetLeaderRaw(me)
	HB.RefreshTeam()
	HB.SendGroup("H|" .. epoch .. "|" .. teamHash())
	HB.print("you are the leader now; the team keeps its order and roles")
end

-- The toon holding the game's party lead (the crown) passes it to a toon whose
-- handover it just accepted, so loot and the crown match the HaploBox leader. Only
-- the crown holder acts, in a party of the team (someone else in it changes nothing),
-- and only towards the one
-- party member with that name. The client may refuse it (it can need a click): if
-- the crown has not moved two seconds later, the old leader is asked to do it.
local crownSeq = 0
local pendingCrown = nil  -- { seq, sender }: a handover accepted in combat

-- true or false; nil when the client does not say (no API, an error, a secret answer)
local function leads(unit) return HB.Read("boolean", UnitIsGroupLeader, unit) end

local function crownToken(sender)
	if leads("player") ~= true then return end
	if IsInRaid() then return end
	local status = HB.GroupStatus()
	if status ~= "team" and status ~= "mixed" then return end
	local key, token = HB.Norm(sender), nil
	for _, u in ipairs(HB.PartyUnits()) do
		if HB.Norm(HB.UnitIdent(u)) == key then
			if token then return end  -- two fit: do nothing
			token = u
		end
	end
	return token
end

local function promoteNow(sender, token, seq)
	local key = HB.Norm(sender)
	local promote = C_PartyInfo and C_PartyInfo.PromoteToLeader
	if type(promote) == "function" then pcall(promote, token, true) end
	C_Timer.After(2, function()
		if seq ~= crownSeq or not HB.IsLeaderName(sender) then return end
		-- the new leader left, or its party slot is somebody else now: nothing to ask
		if not (UnitExists(token) and HB.Norm(HB.UnitIdent(token)) == key) then return end
		if leads(token) ~= false then return end
		if leads("player") ~= true then return end  -- the crown went elsewhere meanwhile
		HB.print("give the party lead to |cffffff00" .. HB.ShortName(sender)
			.. "|r by hand: right-click its portrait, Promote to Party Leader")
	end)
end

-- The game refuses to pass the party lead in combat (checked in the game), so a
-- handover accepted in combat passes it when combat ends.
-- a party member whose name the game does not know yet ("Unknown")
local function nameUnknown()
	for _, u in ipairs(HB.PartyUnits()) do
		local n = HB.Norm(HB.UnitIdent(u))
		if not n or n == HB.Norm(UNKNOWNOBJECT or "Unknown") then return true end
	end
	return false
end

-- One attempt to pass the party lead for handover seq; in combat it waits for the
-- end of combat. While a name reads Unknown it tries again shortly, then says what
-- to do. Never promotes a guess.
local CROWN_TRIES = 3
local function tryCrown(sender, seq, try)
	if seq ~= crownSeq or not HB.IsLeaderName(sender) then return end   -- a newer handover won
	local token = crownToken(sender)
	if not token then
		if leads("player") == true and not IsInRaid() and nameUnknown() then
			try = (try or 0) + 1
			if try < CROWN_TRIES then
				C_Timer.After(1, function() tryCrown(sender, seq, try) end)
			else
				HB.print("a group member's name is still unknown: pass the party lead to |cffffff00"
					.. HB.ShortName(sender) .. "|r by hand: right-click its portrait, Promote to Party Leader")
			end
		end
		return
	end
	if InCombatLockdown() then
		pendingCrown = { seq = seq, sender = sender }
		HB.print("the party lead goes to |cffffff00" .. HB.ShortName(sender) .. "|r when combat ends")
		return
	end
	promoteNow(sender, token, seq)
end

local function handCrown(sender)
	crownSeq = crownSeq + 1  -- a newer handover makes older checks and pending work obsolete
	pendingCrown = nil
	tryCrown(sender, crownSeq)
end

local function onCombatEnd()
	local p = pendingCrown
	pendingCrown = nil
	if p then tryCrown(p.sender, p.seq) end
end

local function onHandover(sender, msg)
	local epoch, hash = msg:match("^H|(%d+)|(%d+)$")
	epoch = tonumber(epoch)
	if not epoch or #msg > 40 or epoch > now() + AHEAD then
		HB.debug("handover from " .. tostring(sender) .. " ignored: malformed")
		return
	end
	if IsInRaid() then HB.debug("handover from " .. sender .. " ignored: in a raid") return end
	if not HB.InGroup(sender) then HB.debug("handover from " .. sender .. " ignored: not in my group") return end
	if hash ~= teamHash() then
		HB.print("|cffffff00" .. HB.ShortName(sender) .. "|r took the lead, but its team is different from mine. Ask it for /hb team.")
		return
	end
	if not newer(epoch, HB.Norm(sender)) then
		HB.debug("handover from " .. sender .. " ignored: older than the current leader")
		return
	end
	record(epoch, sender)
	if HB.IsLeaderName(sender) then handCrown(sender) return end
	HB.SetLeaderRaw(sender)
	HB.RefreshTeam()
	handCrown(sender)
	HB.print("|cffffff00" .. HB.ShortName(sender) .. "|r is the leader now")
end

-- ---------------------------------------------------------------- role controls
local CONTROLS = {
	{ key = "followLeader", button = "HaploBoxFollowLeader", verb = "/follow", label = "Follow leader" },
	{ key = "assistLeader", button = "HaploBoxAssistLeader", verb = "/assist", label = "Assist leader", action = "assist" },
	{ key = "followHealer", button = "HaploBoxFollowHealer", verb = "/follow", label = "Follow healer" },
}
local buttons, applied, pending = {}, {}, false
local function makeButtons()
	for _, c in ipairs(CONTROLS) do
		local b = CreateFrame("Button", c.button, UIParent, "SecureActionButtonTemplate")  -- blizzard: secure-templates
		b:RegisterForClicks("AnyUp", "AnyDown")
		-- act once, on the up edge: a key binding sends both edges, /click only an up one
		b:SetAttribute("useOnKeyDown", false)
		b:Hide()  -- reached through its key binding, or /click in the player's own macro
		buttons[c.key] = b
	end
end

local function units()
	local out = { "player" }
	for _, u in ipairs(HB.PartyUnits()) do out[#out + 1] = u end
	return out
end

-- The one accepted team member in the group with the Blizzard healer role. Shared
-- by the Follow healer key and the team frame's follow labels. A role that cannot
-- be read makes the answer unknown rather than "not a healer".
local function healer()
	if not UnitGroupRolesAssigned then return nil, "this client has no group roles" end
	if not IsInGroup() then return nil, "solo" end
	local found
	local count = 0
	for _, u in ipairs(units()) do
		local name = HB.UnitIdent(u)
		if name and HB.IsTeamName(name) then
			local role = HB.Read("string", UnitGroupRolesAssigned, u)
			if not role then return nil, "group roles cannot be read" end
			if role == "HEALER" then
				count = count + 1
				found = name
			end
		end
	end
	if count == 0 then return nil, "no healer role in the team" end
	if count > 1 then return nil, count .. " healer roles in the team" end
	return found
end
HB.TeamHealer = healer

-- What each control should do now: { target = name } or { reason = text }.
local function resolveRoleControls()
	local out = {}
	local function all(why)
		for _, c in ipairs(CONTROLS) do out[c.key] = { reason = why } end
		return out
	end
	if not IsInGroup() then return all("solo") end
	if IsInRaid() then return all("in a raid") end
	local status = HB.GroupStatus()
	if status ~= "team" and status ~= "mixed" then return all("group not confirmed yet") end
	-- someone outside the team changes nothing, but this toon itself must be in it
	if not HB.IsTeamName(HB.UnitIdent("player")) then return all("this toon is not in the team") end
	local leader = HB.Leader()
	if not leader then return all("no leader set") end
	if not HB.InTeamOrder(leader) then return all("the leader is not in the team") end
	local meLeader = HB.IAmLeader()
	if not meLeader and not HB.InGroup(leader) then return all("the leader is not in the group") end
	local toLeader = meLeader and { reason = "you are the leader" } or { target = leader }
	out.followLeader, out.assistLeader = toLeader, toLeader
	local h, why = healer()
	local me = HB.Norm(HB.UnitIdent("player"))
	if meLeader then
		-- the leader follows the healer when asked (owner decision); a healer that
		-- also presses its own key follows the leader back: two manual presses
		if not h then
			out.followHealer = { reason = why }
		elseif HB.Norm(h) == me then
			out.followHealer = { reason = "you are the leader and the healer" }
		else
			out.followHealer = { target = h }
		end
	elseif not h then
		out.followHealer = { reason = why }
	elseif HB.Norm(h) == me or HB.IsLeaderName(h) then
		out.followHealer = toLeader  -- the healer follows the leader: no loops, never itself
	else
		out.followHealer = { target = h }
	end
	return out
end

function HB.UpdateRoleControls()
	if not M.enabled then return end
	if InCombatLockdown() then
		if not pending then
			pending = true
			OnRoleControlsPending(true)
		end
		return
	end
	local want = resolveRoleControls()
	for _, c in ipairs(CONTROLS) do
		local w, b = want[c.key], buttons[c.key]
		if w.target and c.action then
			b:SetAttribute("type", c.action)
			b:SetAttribute("unit", w.target)
			b:SetAttribute("macrotext", nil)
		elseif w.target then
			b:SetAttribute("type", "macro")
			b:SetAttribute("macrotext", c.verb .. " " .. w.target)
		else
			b:SetAttribute("type", nil)
			b:SetAttribute("unit", nil)
			b:SetAttribute("macrotext", "")
		end
		applied[c.key] = w
	end
	if pending then
		pending = false
		OnRoleControlsPending(false)
	end
end

function HB.Test.RoleControlsPending() return pending end

function HB.PrintRoleControls()
	for _, c in ipairs(CONTROLS) do
		local a = applied[c.key]
		local text = not a and "not set yet" or a.target and ("|cff66ff66" .. c.verb .. " " .. a.target .. "|r")
			or ("|cff999999does nothing: " .. a.reason .. "|r")
		HB.print(c.label .. ": " .. text)
	end
	if pending then HB.print("|cffffaa00the group changed in combat: updated when combat ends|r") end
	HB.print("Key bindings: Keybindings > AddOns > HaploBox")
end

-- one update for a burst of group events
local controlsQueued = false
local function scheduleControls()
	if controlsQueued then return end
	controlsQueued = true
	C_Timer.After(0.2, function()
		controlsQueued = false
		HB.UpdateRoleControls()
	end)
end

local crown
local function onGroupEvent(event)
	if event == "PARTY_LEADER_CHANGED" then
		for _, r in ipairs(HB.ShownRows()) do if r.partyLead then crown(r) end end
		return
	end
	if event == "PLAYER_ROLES_ASSIGNED" and HB.OnFollowStateChanged then HB.OnFollowStateChanged() end
	if event == "PLAYER_LOGIN" then
		C_Timer.After(3, HB.UpdateRoleControls)  -- after the roster is known
	else
		scheduleControls()
	end
end

-- ---------------------------------------------------------------- team frame
-- The Blizzard party leader gets a small crown on its row (it can differ from the
-- HaploBox leader). Pending controls show as a line under the team frame.
local CROWN = "Interface\\GroupFrame\\UI-Group-LeaderIcon"
local function makeCrown(r)
	r.partyLead = r:CreateTexture(nil, "OVERLAY")
	r.partyLead:SetSize(12, 12)
	r.partyLead:SetTexture(CROWN)
	r.partyLead:SetPoint("TOPRIGHT", r.bg, "TOPRIGHT", -2, -2)
	r.partyLead:Hide()
end
function crown(r)
	local ok, lead = false, false
	if r.unit and UnitIsGroupLeader then ok, lead = pcall(UnitIsGroupLeader, r.unit) end
	r.partyLead:SetShown(HB.db.teamShowPartyLead and ok and not HB.secret(lead) and lead and IsInGroup() and true or false)
end

local note
function OnRoleControlsPending(on)
	if not M.enabled then return end
	local frame = HaploBoxPartyFrame
	if not frame then return end
	if not note then
		note = frame:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
		note:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 2, -2)
		note:SetText("|cffffaa00follow/assist keys: updated after combat|r")
	end
	note:SetShown(on and true or false)
end

-- ---------------------------------------------------------------- Lead button
-- A small button on every team member that is not the leader, in a party (someone
-- outside the team in it changes nothing): clicking it takes over as leader (the same as /hb lead), also in
-- combat. Mouse clicks reach the game even when a window tool keeps the F keys.
-- Not secure: it only sends the handover; the followers' secure buttons follow
-- once combat ends. Unlock mode moves it; its setting hides it.
local leadBtn
local function leadPlace(b)
	b:ClearAllPoints()
	local p = HB.layout.leadPos
	if type(p) == "table" and type(p[3]) == "number" and type(p[4]) == "number" then
		b:SetPoint("CENTER", UIParent, "BOTTOMLEFT", p[3], p[4])
	else
		b:SetPoint("TOP", UIParent, "TOP", 0, -120)
	end
end

local function leadWanted()
	if not HB.db.leadButton then return false end
	if not IsInGroup() or IsInRaid() then return false end
	local status = HB.GroupStatus()
	if status ~= "team" and status ~= "mixed" then return false end
	if not HB.IsTeamName(HB.UnitIdent("player")) then return false end
	return not HB.IAmLeader()
end

local function ensureLeadButton()
	if not leadBtn then
		local b = HB.UI.Button(UIParent, "Lead", 64, nil, "HaploBoxLeadButton")
		b:SetClampedToScreen(true)
		b:SetScript("OnClick", function() HB.TakeLead() HB.UpdateLeadButton() end)
		b:HookScript("OnEnter", function(self)
			if not GameTooltip then return end
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:SetText("Take over as leader")
			GameTooltip:AddLine("The team follows and assists this toon. Move it in unlock mode (/hb unlock).", 1, 1, 1, true)
			GameTooltip:Show()
		end)
		b:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
		leadPlace(b)
		leadBtn = b
	end
	return leadBtn
end


local previewing = false  -- unlock mode shows the button wherever it will appear

function HB.UpdateLeadButton()
	if not M.enabled then return end
	ensureLeadButton():SetShown(previewing or leadWanted())
end

M.unlock = {
	title = "Lead button",
	frame = function() return leadBtn end,
	place = function(left, top)
		local b = ensureLeadButton()
		HB.layout.leadPos = { "CENTER", "BOTTOMLEFT", left + (b:GetWidth() or 0) / 2, top - (b:GetHeight() or 0) / 2 }
		leadPlace(b)
	end,
	reset = function()
		HB.Profiles.ResetLayout({ "leadPos" })
		if leadBtn then leadPlace(leadBtn) end
	end,
	keys = { "leadPos" },
	apply = function() if leadBtn then leadPlace(leadBtn) end end,
	preview = function(on)
		previewing = on
		HB.UpdateLeadButton()
	end,
}

function M:OnEnable()
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if key == "leadButton" and not switching then HB.UpdateLeadButton() end
	end)
	self:RegisterComm("H", onHandover)
	self:RegisterSlash("lead", HB.TakeLead, "- take over as leader; the team keeps its order and roles")
	self:RegisterSlash("controls", HB.PrintRoleControls, "- what the Follow leader, Assist leader and Follow healer keys do now")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", onCombatEnd)
	for _, e in ipairs({ "PLAYER_LOGIN", "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "PLAYER_REGEN_ENABLED",
		"PARTY_LEADER_CHANGED" }) do
		self:RegisterEvent(e, function() onGroupEvent(e) end)
	end
	-- a group member's name read late (not every nameplate or target)
	self:RegisterEvent("UNIT_NAME_UPDATE", function(unit)
		if type(unit) == "string" and (unit == "player" or unit:match("^party%d$") or unit:match("^raid%d+$")) then
			onGroupEvent("UNIT_NAME_UPDATE")
		end
	end)
	for _, e in ipairs({ "PLAYER_LOGIN", "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED" }) do
		self:RegisterEvent(e, function() C_Timer.After(0.2, HB.UpdateLeadButton) end)
	end
	self:RegisterCallback("ProfileChanged", function()
		if leadBtn then leadPlace(leadBtn) end
		HB.UpdateLeadButton()
	end)
	makeButtons()
	HB.Unlock.Register("lead", M.unlock)
	table.insert(HB.RowHooks.create, makeCrown)
	table.insert(HB.RowHooks.refresh, crown)
	table.insert(HB.RowHooks.clear, function(r) r.partyLead:Hide() end)
end
HB.Test.RosterHash = rosterHash
