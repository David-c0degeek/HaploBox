-- Sending profiles to the team. Every toon is its own game account, so a profile made
-- on one toon is on that toon only. "Send profiles to the team" whispers every profile
-- of this account except Default, and the role assignments that name them, to each
-- team member in the group. The receiver gets a popup naming the sender and what would
-- be added or replaced; Accept takes all of it at once, and /hb profile undo puts back
-- what it replaced. "Send layouts to the team" does the same for the frame layouts (the
-- Main view's and each role's Follower view one); positions travel as offsets from the
-- screen's anchors (left, centre, right; bottom, middle, top), so they keep their place
-- beside the centred bars on a small and a big game window. "Send to the team" on the Buff
-- watch page (the leader only) does the same for the buff watch: its list, in the profile in
-- use, and each member's switches, which are the account's.
local HB = HaploBox
local P = HB.Profiles
P.AccountKey("watchBackup")

local M = HB.NewModule("profileshare", {
	title = "Profile sharing",
	help = "Send your profiles and frame layouts to the other toons.",
	defaults = { acceptSharedProfiles = true },
	options = { profiles = {
		{ "acceptSharedProfiles", "toggle", "Take profiles that team members send",
			help = "A popup names the sender and what changes; nothing changes without Accept." },
	} },
})

local MAX_PIECES = 64           -- a whole batch, about 15 000 characters
local LIFE = 900               -- a batch not put together this long after its first piece is dropped
local SEEN = 8

-- ---------------------------------------------------------------- batch text
-- "HBP1,<count>" then records separated by "!": "P,<name>,<profile string>" and
-- "R,<role>,<name>"; layouts: "HBL2,<count>" then "L,<layout>,<layout string>"; the buff
-- watch: "HBW1,<count>" then "W,<list>" and per member "O,<member>,<key>,<key>...". Names,
-- the list and the keys are percent-escaped, profile and layout strings never hold , or !.
-- only: one profile's name, or nil for all of them
local function batchText(only)
	local records, names, sent = {}, {}, {}
	for _, name in ipairs(P.List()) do
		local wanted = name ~= P.DEFAULT and (not only or name == only)
		if wanted and not P.FreeName(name) then
			HB.print("profile |cffffff00" .. name .. "|r not sent: that name is a command word now; rename it to send it")
		elseif wanted then
			records[#records + 1] = "P," .. P.Escape(name) .. "," .. P.Encode(P.Content(name))
			names[#names + 1], sent[name] = name, true
		end
	end
	for _, role in ipairs(P.ROLES) do
		local n = P.For(role)
		if n and sent[n] then records[#records + 1] = "R," .. role .. "," .. P.Escape(n) end
	end
	return "HBP1," .. #records .. "!" .. table.concat(records, "!"), names
end

-- the buff watch's switches as "O" records joined by "!", members and keys in order: the
-- same switches give the same text
local function offText(off)
	local members = {}
	for member, keys in pairs(type(off) == "table" and off or {}) do
		if type(member) == "string" and type(keys) == "table" then members[#members + 1] = member end
	end
	table.sort(members)
	local records = {}
	for _, member in ipairs(members) do
		local keys = {}
		for k, v in pairs(off[member]) do
			if type(k) == "string" and v == true then keys[#keys + 1] = P.Escape(k) end
		end
		table.sort(keys)
		if #keys > 0 then records[#records + 1] = "O," .. P.Escape(member) .. "," .. table.concat(keys, ",") end
	end
	return table.concat(records, "!")
end

local function watchText()
	local off = offText(HB.db.teamWatchOff)
	local records = { "W," .. P.Escape(HB.db.teamWatchList or "") }
	if off ~= "" then records[2] = off end
	local text = table.concat(records, "!")
	local count = select(2, text:gsub("!", "!")) + 1
	return "HBW1," .. count .. "!" .. text
end

-- a list entry's key is "list:" and the entry, which a text setting keeps up to HB.TEXT_MAX
local MAX_MEMBERS, MAX_KEYS, MAX_KEY = 40, 64, HB.TEXT_MAX + #"list:"

-- a field as the sender escapes it, or nil (a malformed or loose escape)
local function unescaped(field)
	local v = P.Unescape(field)
	if P.Escape(v) == field then return v end
end
-- "O" records back to switches: { member = { key = true } }; nil when one is malformed, a
-- member twice or not in its canonical form, a key empty or twice, or (unless local: the
-- toon's own saved switches, which have no such limits) past the sending bounds
local function readOff(recs, isLocal)
	local most = isLocal and math.huge
	if #recs > (most or MAX_MEMBERS) then return nil end
	local off = {}
	for _, r in ipairs(recs) do
		local fields = {}
		for f in (r .. ","):gmatch("([^,]*),") do fields[#fields + 1] = f end
		if fields[1] ~= "O" or #fields < 3 or #fields > (most or MAX_KEYS + 2) then return nil end
		local member = unescaped(fields[2])
		if not member or member == "" or HB.Norm(member) ~= member or off[member] then return nil end
		local keys = {}
		for i = 3, #fields do
			local k = unescaped(fields[i])
			if not k or k == "" or #k > (most or MAX_KEY) or keys[k] then return nil end
			keys[k] = true
		end
		off[member] = keys
	end
	return off
end

local function parseWatch(recs, count)
	if count ~= #recs - 1 or count > MAX_MEMBERS + 1 then return nil end
	local field = recs[2] and recs[2]:match("^W,([^,]*)$")
	local list = field and unescaped(field)
	if not list or HB.CheckOption("teamWatchList", list) ~= list then return nil end
	local off = readOff({ unpack(recs, 3) })
	return off and { watch = { list = list, off = off } }
end

-- every layout, positions as offsets from this screen's anchors
local function layoutText()
	local w, h = HB.ScreenSize()
	if not w then return nil end
	local records = {}
	for _, kind in ipairs(P.LAYOUTS) do
		local c = P.LayoutContent(kind)
		P.ToReference(c, w, h)
		records[#records + 1] = "L," .. kind .. "," .. P.EncodeLayout(c)
	end
	return "HBL2," .. #records .. "!" .. table.concat(records, "!")
end

local ROLE_OK = {}
for _, r in ipairs(P.ROLES) do ROLE_OK[r] = true end
local LAYOUT_OK = {}
for _, k in ipairs(P.LAYOUTS) do LAYOUT_OK[k] = true end

-- a layouts batch, every record checked, or nil
local function parseLayouts(recs, count)
	local b = { layouts = {}, order = {} }
	for i = 2, #recs do
		local kind, v = recs[i]:match("^L,([^,]*),([^,]*)$")
		if not LAYOUT_OK[kind] or b.layouts[kind] then return nil end
		b.layouts[kind] = P.DecodeLayout(v)
		if not b.layouts[kind] then return nil end
		b.order[#b.order + 1] = kind
	end
	if #b.order == 0 or #b.order ~= count then return nil end
	return b
end

-- the batch, every record checked, or nil
local function parse(text)
	local recs = {}
	for r in text:gmatch("[^!]+") do recs[#recs + 1] = r end
	local layouts = tonumber(recs[1] and recs[1]:match("^HBL2,(%d+)$"))
	if layouts then return parseLayouts(recs, layouts) end
	local watch = tonumber(recs[1] and recs[1]:match("^HBW1,(%d+)$"))
	if watch then return parseWatch(recs, watch) end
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
local waiting = {}   -- { what, again }: sends of other kinds, one per kind, run in turn once the one going out is done; again makes the batch anew then
local sendBatch
local function sending(t)
	if not t then return false end
	for _, state in pairs(t.members) do if state == "sending" then return true end end
	return false
end
-- the waiting sends in turn until one goes out (one that cannot go says why and the next runs)
local function drain()
	while #waiting > 0 and not sending(transfer) do table.remove(waiting, 1).again() end
end
local function finish(t, name, state)
	if transfer ~= t or t.members[name] ~= "sending" then return end
	t.members[name] = state
	HB.print(t.what .. " to |cffffff00" .. HB.ShortName(name) .. "|r: " .. (STATE_TEXT[state] or state))
	if #waiting > 0 and not sending(t) then C_Timer.After(0, drain) end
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

local function unqueue(what)
	for i, w in ipairs(waiting) do
		if w.what == what then table.remove(waiting, i) return end
	end
end

-- Whispers a batch to every team member in the group. what: "profiles", "layouts" or
-- "buff watch" (for the chat lines); names: what is in it, for the chat line; again: the
-- send to run while another kind goes out first.
function sendBatch(text, what, names, again)
	-- each kind goes whole: one of another kind still going out first
	if sending(transfer) and transfer.what ~= what then
		unqueue(what)
		waiting[#waiting + 1] = { what = what, again = again }
		HB.print(what .. " go out once the " .. transfer.what .. " are sent")
		return
	end
	unqueue(what)   -- this send is newer than a waiting one of its kind
	local now = HB.ServerTime()
	local id = math.max((tonumber(HB.db.profileShareLastId) or 0) + 1, now)
	local pieces = HB.SplitText("G|" .. id, text, MAX_PIECES)
	if not pieces then HB.print("too many profiles to send at once: delete some, or send single ones with Export") return end
	local to, me = {}, HB.Norm(HB.UnitIdent("player"))
	for _, n in ipairs(HaploBoxTeam.order or {}) do
		if HB.Norm(n) ~= me and stillTarget(n) then to[#to + 1] = n end
	end
	if #to == 0 then HB.print("no team member in the group to send " .. what .. " to") return end
	HB.db.profileShareLastId = id
	local t = { id = id, pieces = pieces, members = {}, what = what }
	transfer = t  -- a newer send replaces the old one
	local short = {}
	for i, n in ipairs(to) do
		t.members[n] = "sending"
		short[i] = HB.ShortName(n)
		sendPiece(t, n, 1)
	end
	HB.print("sending " .. what .. " " .. table.concat(names, ", ") .. " to " .. table.concat(short, ", ")
		.. " (" .. #pieces .. " messages each)")
	C_Timer.After(LIFE, function()  -- a send the game never took: say so
		for n, state in pairs(t.members) do if state == "sending" then finish(t, n, "failed") end end
	end)
end

-- only: one profile's name; nil sends all of them
function HB.SendProfilesToTeam(only)
	if not M.enabled then HB.print("profile sharing is switched off") return end
	if only == P.DEFAULT then HB.print("Default is each toon's own and is not sent; send a copy of it under another name") return end
	if only and not P.Content(only) then HB.print("no profile " .. tostring(only)) return end
	local text, names = batchText(only)
	if not text or #names == 0 then HB.print("no profiles to send (each toon keeps its own Default)") return end
	sendBatch(text, "profiles", names, function() HB.SendProfilesToTeam(only) end)
end

local LAYOUT_NAMES = { main = "Main view", tank = "tank", healer = "healer", dps = "damage" }
-- the Main view's layout and every role's Follower view layout
function HB.SendLayoutsToTeam()
	if not M.enabled then HB.print("profile sharing is switched off") return end
	local text = layoutText()
	if not text then return end
	local names = {}
	for i, kind in ipairs(P.LAYOUTS) do names[i] = LAYOUT_NAMES[kind] end
	sendBatch(text, "layouts", names, HB.SendLayoutsToTeam)
end

-- the buff watch's list and each member's switches; the leader's only
function HB.SendWatchToTeam()
	if not M.enabled then HB.print("profile sharing is switched off") return end
	if not HB.IAmLeader() then HB.print("only the team's leader sends the buff watch") return end
	local text = watchText()
	if not parse(text) then HB.print("the buff watch has more members or switches than can be sent") return end
	sendBatch(text, "buff watch", { "list and switches" }, HB.SendWatchToTeam)
end

function HB.Test.ProfileTransfer() return transfer end

-- ---------------------------------------------------------------- receiving
local incoming = HB.NewAssembler({ pieces = MAX_PIECES, life = LIFE, keep = 4 })
-- one offer per kind ("profiles", "layouts"): { kind, sender, id, batch, shown } waiting for Accept
local offers = {}
local POPUP = { profiles = "HAPLOBOX_PROFILES", layouts = "HAPLOBOX_LAYOUTS", ["buff watch"] = "HAPLOBOX_WATCH" }

-- a team member here; the buff watch only from the leader
local function senderOk(sender, kind)
	return HB.FromTeamHere(sender) and (kind ~= "buff watch" or HB.IsLeaderName(sender))
end

local seen = HB.SeenIds("profileShareNewest", SEEN)

-- the name a received profile takes here: an existing one in any case, else its own
local function target(name) return P.Find(name) or name end

-- what Accept would do, as text: new profiles, replaced ones, role changes (with what
-- each role uses now, so a change while the popup is open shows)
local function describe(b)
	if b.watch then
		local n = 0
		for _ in pairs(b.watch.off) do n = n + 1 end
		return "Replaces your buff watch: its list in profile " .. P.Active() .. ", and the switches for " .. n .. " members"
	end
	if b.layouts then
		local names = {}
		for i, kind in ipairs(b.order) do names[i] = LAYOUT_NAMES[kind] end
		return "Replaces your layouts: " .. table.concat(names, ", ")
	end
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

-- Layouts: each replaces this toon's own, fitted to its screen; the undo record keeps
-- each as it was and as written, both as offsets from the screen anchors (the same at any screen size).
local function applyLayouts(o)
	local b = o.batch
	local w, h = HB.ScreenSize()
	if not w then return end
	if HB.Unlock and HB.Unlock.IsActive() then HB.Unlock.Close() end   -- a resize still going is undone first
	local backup = { from = o.sender, layouts = {} }
	for _, kind in ipairs(b.order) do
		local before = P.LayoutString(kind)
		local c = b.layouts[kind]
		P.FromReference(c, w, h)
		P.PutLayout(kind, c)
		backup.layouts[kind] = { before = before, wrote = P.LayoutString(kind) }
	end
	HB.db.layoutBackup = backup
	HB.print("layouts from |cffffff00" .. HB.ShortName(o.sender) .. "|r taken (|cffffff00/hb layout undo|r puts back what they replaced)")
end

-- The buff watch: the switches first, so every view redraws with both once the list is set.
-- The undo record keeps each as it was and as written, and the profile the list went to.
local function applyWatch(o)
	local w = o.batch.watch
	local before = { list = HB.db.teamWatchList or "", off = offText(HB.db.teamWatchOff) }
	HB.db.teamWatchOff = w.off
	HB.SetOption("teamWatchList", w.list)
	HB.db.watchBackup = { from = o.sender, profile = P.Active(),
		list = { before = before.list, wrote = HB.db.teamWatchList }, off = { before = before.off, wrote = offText(w.off) } }
	HB.print("buff watch from |cffffff00" .. HB.ShortName(o.sender) .. "|r taken (Undo on the Buff watch page puts back what it replaced)")
end

local function apply(o)
	local b = o.batch
	if b.layouts then applyLayouts(o) return end
	if b.watch then applyWatch(o) return end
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
	local kind = data and data.kind
	local o = kind and offers[kind]
	if not o or data ~= o then return end  -- a popup for an older offer
	if InCombatLockdown() then
		HB.AfterCombat(kind .. "Offer", function() showOffer(kind) end)  -- shown again when combat ends
		HB.print("not in combat: the " .. kind .. " popup comes back after combat")
		return
	end
	if not (M.enabled and HB.db.acceptSharedProfiles and senderOk(o.sender, kind)) then
		offers[kind] = nil
		HB.print(kind .. " from " .. HB.ShortName(o.sender) .. " not taken: no longer a team member here, or turned off")
		return
	end
	if describe(o.batch) ~= o.shown then showOffer(kind) return end  -- changed while the popup was open: ask again
	offers[kind] = nil
	apply(o)
end

-- a long list of names, shortened for the popup (the chat gets all of it)
local function short(text)
	return (text:gsub("([^:\n]+: )([^\n]+)", function(head, list)
		local names = {}
		for n in list:gmatch("[^,]+") do names[#names + 1] = HB.Trim(n) end
		if #names <= 6 then return head .. list end
		return head .. table.concat(names, ", ", 1, 6) .. " and " .. (#names - 6) .. " more"
	end))
end

function showOffer(kind)
	local offer = offers[kind]
	if not offer then return end
	if InCombatLockdown() then HB.AfterCombat(kind .. "Offer", function() showOffer(kind) end) return end
	HB.CancelAfterCombat(kind .. "Offer")
	offer.shown = describe(offer.batch)
	local from = HB.ShortName(offer.sender)
	if short(offer.shown) ~= offer.shown then HB.print(kind .. " from " .. from .. ": " .. offer.shown:gsub("\n", "; ")) end
	local function gone(data) if offers[kind] == data then offers[kind] = nil end end
	HB.UI.Ask({
		id = POPUP[kind],
		text = from .. " sends " .. kind .. ".\n\n" .. short(offer.shown),
		data = offer,
		accept = accept,
		decline = gone,
		dismiss = gone,  -- Esc or another question: not asked again
	})
end

local function onBatch(sender, id, text)
	seen.remember(sender, id)  -- before anything else: this id is never taken again
	if not (HB.db.acceptSharedProfiles and senderOk(sender)) then return end
	local b = parse(text)
	if not b then HB.print("profiles from " .. HB.ShortName(sender) .. " could not be read; nothing changed") return end
	local kind = b.layouts and "layouts" or b.watch and "buff watch" or "profiles"
	if not senderOk(sender, kind) then return end
	offers[kind] = { kind = kind, sender = sender, id = id, batch = b }  -- a newer one of its kind replaces a waiting one
	showOffer(kind)
end

local function onPiece(sender, msg)
	local id, i, n, piece = msg:match("^G|(%d+)|(%d+)|(%d+)|(.*)$")
	id, i, n = tonumber(id), tonumber(i), tonumber(n)
	if not (id and i and n) or id > 9999999999 or n < 1 or n > MAX_PIECES or i < 1 or i > n then return end
	if seen.old(sender, id) then return end  -- old or seen: never again
	local text = incoming:Add(HB.Norm(sender) .. ":" .. id, i, n, piece)
	if text then onBatch(sender, id, text) end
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

-- Puts back the layouts the last accepted ones replaced; a layout changed since (a frame
-- moved after Accept) stays as it is and is named.
function HB.UndoReceivedLayouts()
	local b = HB.db.layoutBackup
	if type(b) ~= "table" or type(b.layouts) ~= "table" then HB.print("no received layouts to undo") return end
	if InCombatLockdown() then HB.print("not in combat") return end
	-- a record that cannot be read is dropped whole
	for _, e in pairs(b.layouts) do
		if type(e) ~= "table" or not P.DecodeLayout(e.wrote) then
			HB.db.layoutBackup = nil
			HB.print("no received layouts to undo")
			return
		end
	end
	if HB.Unlock and HB.Unlock.IsActive() then HB.Unlock.Close() end
	local w, h = HB.ScreenSize()
	if not w then return end
	local kept = {}
	for _, kind in ipairs(P.LAYOUTS) do
		local e = b.layouts[kind]
		if type(e) == "table" then
			local before = type(e.before) == "string" and P.DecodeLayout(e.before)
			-- compared as this build reads a layout: a field it does not keep is no change
			if P.LayoutString(kind) ~= P.EncodeLayout(P.DecodeLayout(e.wrote)) or not before then
				kept[#kept + 1] = LAYOUT_NAMES[kind]
			else
				P.FromReference(before, w, h)
				P.PutLayout(kind, before)
			end
		end
	end
	HB.db.layoutBackup = nil
	HB.print("received layouts undone" .. (#kept > 0 and ("; kept as changed since: " .. table.concat(kept, ", ")) or ""))
end

-- Puts back the buff watch the last accepted one replaced: the list in the profile it went
-- to (in use or not) while it is as written there, the switches while they are as written;
-- what changed since, or a list whose profile was deleted, stays and is named.
function HB.UndoReceivedWatch()
	if InCombatLockdown() then HB.print("not in combat") return end
	local b = HB.db.watchBackup
	local ok = type(b) == "table" and type(b.list) == "table" and type(b.off) == "table"
		and (b.profile == nil or type(b.profile) == "string")
		and type(b.list.before) == "string" and type(b.list.wrote) == "string"
		and type(b.off.before) == "string" and type(b.off.wrote) == "string"
	local recs = {}
	for r in (ok and b.off.before or ""):gmatch("[^!]+") do recs[#recs + 1] = r end
	local before = ok and readOff(recs, true)
	local list = ok and HB.CheckOption("teamWatchList", b.list.before)
	HB.db.watchBackup = nil
	if not (before and list) then HB.print("no received buff watch to undo") return end
	local kept = {}
	if offText(HB.db.teamWatchOff) == b.off.wrote then HB.db.teamWatchOff = before else kept[#kept + 1] = "the switches" end
	local where = b.profile
	if where == P.Active() and (HB.db.teamWatchList or "") == b.list.wrote then
		HB.SetOption("teamWatchList", list)
	else
		local there = where and where ~= P.Active() and (P.Setting(where, "teamWatchList") or "") == b.list.wrote
		if not (there and P.SetSetting(where, "teamWatchList", list)) then kept[#kept + 1] = "the list" end
		if HB.RefreshSettingsViews then HB.RefreshSettingsViews() end
	end
	HB.print("received buff watch undone" .. (#kept > 0 and ("; kept as changed since: " .. table.concat(kept, ", ")) or ""))
end

function HB.Test.ProfileOffer(kind) return offers[kind or "profiles"] end

local function layoutCommand(rest)
	local word = (rest or ""):match("^%s*(%S*)"):lower()
	if word == "send" then HB.SendLayoutsToTeam()
	elseif word == "undo" then HB.UndoReceivedLayouts()
	else HB.print("/hb layout send | undo") end
end

function M:OnEnable()
	self:RegisterComm("G", onPiece)
	self:RegisterSlash("layout", layoutCommand, "send | undo - send the frame layouts to the team, or undo the last ones received")
end
