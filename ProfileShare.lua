-- Sending profiles to the team. Every toon is its own game account, so a profile made
-- on one toon is on that toon only. "Send profiles to the team" whispers every profile
-- of this account except Default, and the role assignments that name them, to each
-- team member in the group. The receiver gets a popup naming the sender and what would
-- be added or replaced; Accept takes all of it at once, and /hb profile undo puts back
-- what it replaced. Frame positions travel as fractions of the screen, so they land in
-- the same place on a small and a big game window.
local HB = HaploBox
local P = HB.Profiles

local M = HB.NewModule("profileshare", {
	title = "Profile sharing",
	defaults = { acceptSharedProfiles = true },
	options = { profiles = {
		{ "acceptSharedProfiles", "toggle", "Take profiles that team members send",
			help = "A popup names the sender and what changes; nothing changes without Accept." },
	} },
})

local MAX_PIECES = 64           -- a whole batch, about 15 000 characters
local IDLE, LIFE = 60, 900      -- an assembly is dropped this long after its last piece, or its first
local MAX_ASSEMBLIES, SEEN = 4, 8

-- ---------------------------------------------------------------- positions
local screen = HB.ScreenSize

-- Team frame and Lead button offsets as fractions of the screen and back. The team
-- frame's offsets are in its own scale. Any point pair: the anchor on the screen moves
-- with the screen's size.
local CORNERS = { "decursePos", "meterPos1", "meterPos2", "meterPos3" }   -- { left, top }
local function scaleOf(c) return tonumber(c.partyScale) or HB.DEFAULTS.partyScale or 1 end
local function toFractions(c, w, h)
	local s = scaleOf(c)
	if c.partyPos then c.partyPos[3], c.partyPos[4] = c.partyPos[3] * s / w, c.partyPos[4] * s / h end
	if c.leadPos then c.leadPos[3], c.leadPos[4] = c.leadPos[3] / w, c.leadPos[4] / h end
	for _, k in ipairs(CORNERS) do
		if c[k] then c[k][1], c[k][2] = c[k][1] / w, c[k][2] / h end
	end
end
local function fromFractions(c, w, h)
	local s = scaleOf(c)
	if c.partyPos then c.partyPos[3], c.partyPos[4] = c.partyPos[3] * w / s, c.partyPos[4] * h / s end
	if c.leadPos then c.leadPos[3], c.leadPos[4] = c.leadPos[3] * w, c.leadPos[4] * h end
	for _, k in ipairs(CORNERS) do
		if c[k] then c[k][1], c[k][2] = c[k][1] * w, c[k][2] * h end
	end
end

-- ---------------------------------------------------------------- batch text
-- "HBP1,<count>" then records separated by "!": "P,<name>,<profile string>" and
-- "R,<role>,<name>". Names are percent-escaped, profile strings never hold , or !.
-- only: one profile's name, or nil for all of them
local function batchText(only)
	local w, h = screen()
	if not w then return nil end
	local records, names, sent = {}, {}, {}
	for _, name in ipairs(P.List()) do
		if only and name ~= only then  -- not this one
		elseif name ~= P.DEFAULT and not P.FreeName(name) then
			HB.print("profile |cffffff00" .. name .. "|r not sent: that name is a command word now; rename it to send it")
		elseif name ~= P.DEFAULT then
			local c = P.Content(name)
			toFractions(c, w, h)
			records[#records + 1] = "P," .. P.Escape(name) .. "," .. P.Encode(c)
			names[#names + 1], sent[name] = name, true
		end
	end
	for _, role in ipairs(P.ROLES) do
		local n = P.For(role)
		if n and sent[n] then records[#records + 1] = "R," .. role .. "," .. P.Escape(n) end
	end
	return "HBP1," .. #records .. "!" .. table.concat(records, "!"), names
end

local ROLE_OK = {}
for _, r in ipairs(P.ROLES) do ROLE_OK[r] = true end

-- the batch, every record checked, or nil
local function parse(text)
	local recs = {}
	for r in text:gmatch("[^!]+") do recs[#recs + 1] = r end
	local count = tonumber(recs[1] and recs[1]:match("^HBP1,(%d+)$"))
	if not count or count ~= #recs - 1 then return nil end
	local b = { profiles = {}, order = {}, roles = {}, lower = {} }
	for i = 2, #recs do
		local kind, a, v = recs[i]:match("^([PR]),([^,]*),([^,]*)$")
		if kind == "P" then
			local name = P.Unescape(a)
			if not P.FreeName(name) or b.lower[name:lower()] then return nil end
			b.lower[name:lower()] = true
			local content = P.Decode(v)
			if not content then return nil end
			b.profiles[name] = content
			b.order[#b.order + 1] = name
		elseif kind == "R" then
			local name = P.Unescape(v)
			if not ROLE_OK[a] or b.roles[a] or not b.profiles[name] then return nil end
			b.roles[a] = name
		else
			return nil
		end
	end
	if #b.order == 0 then return nil end
	return b
end

-- ---------------------------------------------------------------- sending
local transfer  -- the newest: { id, pieces, members = { name = state } }

local stillTarget = HB.TeamMemberHere

local STATE_TEXT = { sent = "sent", left = "left the group, not sent", failed = "could not be sent" }
local function report(name, state)
	HB.print("profiles to |cffffff00" .. HB.ShortName(name) .. "|r: " .. (STATE_TEXT[state] or state))
end
local function finish(t, name, state)
	if transfer ~= t or t.members[name] ~= "sending" then return end
	t.members[name] = state
	report(name, state)
end

-- one piece at a time per toon, so other messages still go out in between
local function sendPiece(t, name, k)
	if transfer ~= t or t.members[name] ~= "sending" then return end
	if not stillTarget(name) then finish(t, name, "left") return end
	HB.Whisper(name, "G|" .. t.id .. "|" .. k .. "|" .. #t.pieces .. "|" .. t.pieces[k], function()
		finish(t, name, stillTarget(name) and "failed" or "left")
	end, function()
		if k == #t.pieces then finish(t, name, "sent") return end
		C_Timer.After(0, function() sendPiece(t, name, k + 1) end)
	end, function() return transfer == t and stillTarget(name) end)
end

-- only: one profile's name; nil sends all of them
function HB.SendProfilesToTeam(only)
	if not M.enabled then HB.print("profile sharing is switched off") return end
	if only == P.DEFAULT then HB.print("Default is each toon's own and is not sent; send a copy of it under another name") return end
	if only and not P.Content(only) then HB.print("no profile " .. tostring(only)) return end
	local text, names = batchText(only)
	if not text or #names == 0 then HB.print("no profiles to send (each toon keeps its own Default)") return end
	local now = math.floor((GetServerTime and GetServerTime()) or (time and time()) or 0)
	local id = math.max((tonumber(HB.db.profileShareLastId) or 0) + 1, now)
	local pieces = HB.SplitText("G|" .. id, text, MAX_PIECES)
	if not pieces then HB.print("too many profiles to send at once: delete some, or send single ones with Export") return end
	local to, me = {}, HB.Norm(HB.UnitIdent("player"))
	for _, n in ipairs(HaploBoxTeam.order or {}) do
		if HB.Norm(n) ~= me and stillTarget(n) then to[#to + 1] = n end
	end
	if #to == 0 then HB.print("no team member in the group to send profiles to") return end
	HB.db.profileShareLastId = id
	local t = { id = id, pieces = pieces, members = {} }
	transfer = t  -- a newer send replaces the old one
	local short = {}
	for i, n in ipairs(to) do
		t.members[n] = "sending"
		short[i] = HB.ShortName(n)
		sendPiece(t, n, 1)
	end
	HB.print("sending profiles " .. table.concat(names, ", ") .. " to " .. table.concat(short, ", ")
		.. " (" .. #pieces .. " messages each)")
	C_Timer.After(LIFE, function()  -- a send the game never took: say so
		for n, state in pairs(t.members) do if state == "sending" then finish(t, n, "failed") end end
	end)
end

function HB.ProfileTransfer() return transfer end

-- ---------------------------------------------------------------- receiving
local assemblies = {}  -- sender:id -> { first, last, n, pieces, count }
local offer            -- { sender, id, batch, shown } waiting for Accept
local POPUP = "HAPLOBOX_PROFILES"

local senderOk = HB.FromTeamHere

local function newest()
	if type(HB.db.profileShareNewest) ~= "table" then HB.db.profileShareNewest = {} end
	return HB.db.profileShareNewest
end
local function remember(sender, id)
	local t, key = newest(), HB.Norm(sender)
	t[key] = id
	local count, oldest, oldestKey = 0, nil, nil
	for k, x in pairs(t) do
		count = count + 1
		if not oldest or x < oldest then oldest, oldestKey = x, k end
	end
	if count > SEEN then t[oldestKey] = nil end
end

-- the name a received profile takes here: an existing one in any case, else its own
local function target(name) return P.Find(name) or name end

-- what Accept would do, as text: new profiles, replaced ones, role changes (with what
-- each role uses now, so a change while the popup is open shows)
local function describe(b)
	local new, replaced, roles = {}, {}, {}
	for _, name in ipairs(b.order) do
		local here = target(name)
		if P.Content(here) then
			replaced[#replaced + 1] = here ~= name and (here .. " (as " .. name .. ")") or here
		else
			new[#new + 1] = name
		end
	end
	for _, role in ipairs(P.ROLES) do
		local to = b.roles[role] and target(b.roles[role])
		if to and P.For(role) ~= to then roles[#roles + 1] = role .. " uses " .. to .. " (now " .. (P.For(role) or "none") .. ")" end
	end
	local out = {}
	if #new > 0 then out[#out + 1] = "New: " .. table.concat(new, ", ") end
	if #replaced > 0 then out[#out + 1] = "Replaces: " .. table.concat(replaced, ", ") end
	if #roles > 0 then out[#out + 1] = "Roles: " .. table.concat(roles, ", ") end
	return table.concat(out, "\n")
end

local function apply(o)
	local b = o.batch
	local w, h = screen()
	if not w then return end
	-- replacing the profile in use: unlock mode closes first, so a resize still going is
	-- undone before the backup reads that profile
	for _, name in ipairs(b.order) do
		if target(name) == P.Active() and HB.Unlock and HB.Unlock.IsActive() then P.Hold(HB.Unlock.Close) break end
	end
	local backup = { from = o.sender, profiles = {}, roles = {} }
	for _, name in ipairs(b.order) do
		local here = target(name)
		backup.profiles[here] = { before = P.Content(here) or false }
	end
	for role in pairs(b.roles) do backup.roles[role] = { before = P.For(role) or false } end
	-- the whole batch is written before any automatic switch may come
	P.Hold(function()
		for _, name in ipairs(b.order) do
			local here = target(name)
			fromFractions(b.profiles[name], w, h)
			P.Put(here, b.profiles[name])
			backup.profiles[here].wrote = P.Export(here)
		end
		for role, name in pairs(b.roles) do
			P.SetFor(role, target(name))
			backup.roles[role].wrote = target(name)
		end
		HB.db.profileBackup = backup
	end)
	P.Check(true)
	HB.print("profiles from |cffffff00" .. HB.ShortName(o.sender) .. "|r taken: " .. table.concat(b.order, ", ")
		.. " (|cffffff00/hb profile undo|r puts back what they replaced)")
end

local showOffer
local function accept(data)
	local o = offer
	if not o or (data and data ~= o) then return end  -- a popup for an older offer
	if InCombatLockdown() then
		o.waiting = true  -- PLAYER_REGEN_ENABLED shows it again
		HB.print("not in combat: the profiles popup comes back after combat")
		return
	end
	if not (M.enabled and HB.db.acceptSharedProfiles and senderOk(o.sender)) then
		offer = nil
		HB.print("profiles from " .. HB.ShortName(o.sender) .. " not taken: no longer a team member here, or turned off")
		return
	end
	if describe(o.batch) ~= o.shown then showOffer() return end  -- changed while the popup was open: ask again
	offer = nil
	apply(o)
end

-- a long list of names, shortened for the popup (the chat gets all of it)
local function short(text)
	return (text:gsub("([^:\n]+: )([^\n]+)", function(head, list)
		local names = {}
		for n in list:gmatch("[^,]+") do names[#names + 1] = n:match("^%s*(.-)%s*$") end
		if #names <= 6 then return head .. list end
		return head .. table.concat(names, ", ", 1, 6) .. " and " .. (#names - 6) .. " more"
	end))
end

function showOffer()
	if not offer then return end
	if InCombatLockdown() then offer.waiting = true return end  -- PLAYER_REGEN_ENABLED shows it
	offer.waiting = false
	offer.shown = describe(offer.batch)
	local from = HB.ShortName(offer.sender)
	if short(offer.shown) ~= offer.shown then HB.print("profiles from " .. from .. ": " .. offer.shown:gsub("\n", "; ")) end
	local function gone(data) if offer == data then offer = nil end end
	HB.UI.Ask({
		id = POPUP,
		text = from .. " sends profiles.\n\n" .. short(offer.shown),
		data = offer,
		accept = accept,
		decline = gone,
		dismiss = gone,  -- Esc or another question: not asked again
	})
end

local function onBatch(sender, id, text)
	remember(sender, id)  -- before anything else: this id is never taken again
	if not (HB.db.acceptSharedProfiles and senderOk(sender)) then return end
	local b = parse(text)
	if not b then HB.print("profiles from " .. HB.ShortName(sender) .. " could not be read; nothing changed") return end
	offer = { sender = sender, id = id, batch = b }  -- a newer one replaces a waiting one
	showOffer()
end

local function onPiece(sender, msg)
	local id, i, n, piece = msg:match("^G|(%d+)|(%d+)|(%d+)|(.*)$")
	id, i, n = tonumber(id), tonumber(i), tonumber(n)
	if not (id and i and n) or id > 9999999999 or n < 1 or n > MAX_PIECES or i < 1 or i > n then return end
	local last = newest()[HB.Norm(sender)]
	if last and id <= last then return end  -- old or seen: never again
	local now = GetTime()
	for key, a in pairs(assemblies) do
		if now - a.last > IDLE or now - a.first > LIFE then assemblies[key] = nil end
	end
	local key = HB.Norm(sender) .. ":" .. id
	local a = assemblies[key]
	if not a then
		local count, oldest, oldestKey = 0, nil, nil
		for k, x in pairs(assemblies) do
			count = count + 1
			if not oldest or x.last < oldest then oldest, oldestKey = x.last, k end
		end
		if count >= MAX_ASSEMBLIES then assemblies[oldestKey] = nil end
		a = { first = now, last = now, n = n, pieces = {}, count = 0 }
		assemblies[key] = a
	end
	if a.n ~= n or a.pieces[i] then return end
	a.pieces[i], a.count, a.last = piece, a.count + 1, now
	if a.count < n then return end
	assemblies[key] = nil
	onBatch(sender, id, table.concat(a.pieces, "", 1, n))
end

-- ---------------------------------------------------------------- undo
-- Puts back what the last accepted profiles replaced. Anything changed since (a
-- profile edited, a role given another profile) stays as it is and is named; a new
-- profile that a pick or role now uses stays too.
function HB.UndoReceivedProfiles()
	local b = HB.db.profileBackup
	if type(b) ~= "table" then HB.print("no received profiles to undo") return end
	if InCombatLockdown() then HB.print("not in combat") return end
	local kept = {}
	-- undoing the profile in use: unlock mode closes first, so a resize still going is
	-- undone before the edited-since check reads that profile
	if type(b.profiles) == "table" and b.profiles[P.Active()] and HB.Unlock and HB.Unlock.IsActive() then
		P.Hold(HB.Unlock.Close)
	end
	P.Hold(function()
		for role, e in pairs(b.roles or {}) do
			if P.For(role) == e.wrote then P.SetFor(role, e.before or nil) else kept[#kept + 1] = role end
		end
		for name, e in pairs(b.profiles or {}) do
			if P.Export(name) ~= e.wrote then   -- changed since: kept
				kept[#kept + 1] = name
			elseif e.before then
				P.Put(name, P.Clean(e.before))
			elseif P.Used(name) then
				kept[#kept + 1] = name
			else
				P.Put(name, nil)
			end
		end
		HB.db.profileBackup = nil
	end)
	P.Check(true)
	HB.print("received profiles undone" .. (#kept > 0 and ("; kept as changed since: " .. table.concat(kept, ", ")) or ""))
end

function HB.ProfileOffer() return offer end

function M:OnEnable()
	self:RegisterComm("G", onPiece)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function() if offer and offer.waiting then showOffer() end end)
end
