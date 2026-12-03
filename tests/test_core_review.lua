-- Core fixes from the 2026-12-04 code review: send queue, stats checks, leader and team checks.

test("a leader change drops only the whispers queued for the old leader, and tells their senders", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	W.sent = {}
	W.sendResults = { 3 }   -- throttled: both stay queued until the next drain
	local failed = {}
	HB.Whisper("Haplo", "W|x|y|1|1|hi", function() failed[#failed + 1] = "to old leader" end)
	HB.Whisper("Nyra", "B|done|x", function() failed[#failed + 1] = "to Nyra" end)
	HB.SetLeaderRaw("Elya")
	eq(table.concat(failed, ","), "to old leader", "only the old leader's whisper, with its callback")
	advance(10)
	eq(#sentMatching("^B|done", "WHISPER"), 1, "the other whisper still goes")
	eq(#sentMatching("^W|x", "WHISPER"), 0, "the old leader's does not")
end)

test("stats with negative, fractional or huge numbers are dropped field by field", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	addon("Elya", "S|-3|1.5|99999999999|5|100|10|20|-1|||||")
	local s = HB.stats[HB.Norm("Elya")]
	eq(s.lvl, nil, "negative level")
	eq(s.xp, nil, "fraction")
	eq(s.xpMax, nil, "too big")
	eq(s.rest, 5, "fine")
	eq(s.copper, 100, "fine")
	eq(s.ammo, nil, "negative ammo")
	addon("Elya", "S|60|0|0|0|99999990000|10|20|0|||||")
	eq(HB.stats[HB.Norm("Elya")].copper, 99999990000, "a balance near the gold cap")
end)

test("short names are one value; /hb leader refuses a target that is not a player", function()
	login({}, standardTeam("Haplo"))
	eq(select("#", HB.ShortName("Elya-Realm")), 1, "one return value")
	eq(HB.ShortName("Elya-Realm"), "Elya", "the name")
	W.units.target = "Hogger"
	UnitIsPlayer = function(u) return u ~= "target" end
	SlashCmdList.HAPLOBOX("leader")
	eq(HaploBoxTeam.leader, "Haplo", "/hb leader on an NPC target: unchanged")
	assert(W.printed[#W.printed]:find("player character"), "says why")
	HB.SetLeaderName(HB.UnitIdent("target"), true)
	eq(HaploBoxTeam.leader, "Haplo", "the key binding: unchanged")
	SlashCmdList.HAPLOBOX("leader Hogger")
	eq(HaploBoxTeam.leader, "Hogger", "a typed name does not look at the target")
end)

test("a module cannot take the window-size message kind from the core", function()
	HB.NewModule("probeV", { OnEnable = function(m) m:RegisterComm("V", function() end) end })
	login({}, standardTeam("Haplo"))
	eq(HB.GetModule("probeV").enabled, false, "the core keeps V")
end)

test("leaving with the leader waits while a name cannot be read", function()
	party("Elya", "Nyra")
	W.me = "Elya"
	W.units = { party1 = "Haplo", party2 = "Nyra" }
	login({ autoLeaveWithLeader = true }, standardTeam("Haplo"))
	fire("GROUP_ROSTER_UPDATE")
	W.units.party1 = "Unknown"
	fire("GROUP_ROSTER_UPDATE")
	eq(W.left, 0, "an unreadable leader name is not the leader leaving")
	W.units.party1 = "Zed"   -- the unreadable name was a stranger: the leader left
	fire("UNIT_NAME_UPDATE", "party1")
	eq(W.left, 1, "checked again when the name resolves")
end)

test("/hb team refuses a team whose names do not fit one message", function()
	local names = {}
	for i = 1, 4 do names[i] = "Averyveryverylongcharactername" .. i .. "-Averyveryverylongrealmname" end
	party(unpack(names))
	login({}, { leader = "Haplo", order = { "Haplo" }, roles = {} })
	W.sent = {}
	HB.SetTeamFromGroup()
	-- four new names ask first; confirm with the same group
	local _, key = HB.GroupStatus()
	HB.SetTeamFromGroup(key)
	advance(5)
	eq(#sentMatching("^M|"), 0, "nothing sent")
end)

test("/hb team: a send still queued when someone else joins does not go out", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	W.sent = {}
	W.sendResults = { 3, 3 }
	HB.SetTeamFromGroup()
	W.units.party3 = "Mallory"
	fire("GROUP_ROSTER_UPDATE")
	advance(10)
	eq(#sentMatching("^M|", "PARTY"), 0, "the queued team never reaches the new party")
	assert(HB.TeamUnsent(), "and it is not marked as sent")
end)

test("leaving with the leader: a new leader outside the group is not someone leaving", function()
	W.me = "Elya"
	W.units = { party1 = "Haplo", party2 = "Nyra" }
	login({ autoLeaveWithLeader = true }, standardTeam("Haplo"))
	fire("GROUP_ROSTER_UPDATE")
	HB.SetLeaderName("Zed")
	fire("UNIT_NAME_UPDATE", "party2")
	fire("UNIT_CONNECTION", "party1")
	eq(W.left, 0, "stays")
end)

test("an unknown error code from a team member is not printed", function()
	party("Elya", "Nyra")
	login({ showRelayedErrors = true }, standardTeam("Haplo"))
	W.printed = {}
	addon("Elya", "E|\124cffff0000you are hacked")
	eq(#W.printed, 0, "nothing printed")
end)

test("two leader changes in the same second still order: the second one is newer", function()
	login({}, standardTeam("Haplo"))
	HB.SetLeaderName("Elya")
	local first = HaploBoxTeam.leaderEpoch
	HB.SetLeaderName("Nyra")
	assert(HaploBoxTeam.leaderEpoch > first, "epoch went up")
end)

test("the role keys update once for a burst of name events, and not for other units", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	local calls, upd = 0, HB.UpdateRoleControls
	HB.UpdateRoleControls = function(...) calls = calls + 1 return upd(...) end
	for _ = 1, 5 do fire("UNIT_NAME_UPDATE", "party1") end
	fire("UNIT_NAME_UPDATE", "nameplate3")
	advance(1)
	eq(calls, 1, "one update")
	fire("UNIT_NAME_UPDATE", "target")
	advance(1)
	eq(calls, 1, "a target's name changes nothing")
	HB.UpdateRoleControls = upd
end)

test("a team member outside the group gets a plain row, never a secure row without a unit", function()
	party("Elya")
	login({ teamHeader = false }, standardTeam("Haplo"))
	for i = 1, 3 do
		local r = _G["HaploBoxPartyRow" .. i]
		if r and r:IsShown() then assert(r.attrs.unit, "shown secure row " .. i .. " has a unit") end
	end
	eq(HaploBoxAwayRow1.name, "Nyra", "Nyra on a plain row")
	assert(HaploBoxAwayRow1:IsShown(), "shown")
end)

test("an absent early team member: every secure row is listed, and all go when the header takes over", function()
	W.header = true   -- the client has group headers (switched on below)
	W.units = { party1 = "Nyra" }   -- Elya (before Nyra in the order) is not in the group
	login({ teamHeader = false }, standardTeam("Haplo"))
	local seen = {}
	for _, r in ipairs(HB.AllPartyRows()) do if r.unit then seen[r.unit] = true end end
	assert(seen.player and seen.party1, "both secure rows listed")
	HB.SetOption("teamHeader", true)
	advance(1)
	HB.LayoutPartyFrame()
	for i = 1, 3 do
		local r = _G["HaploBoxPartyRow" .. i]
		if r then
			eq(r:IsShown(), false, "secure row " .. i .. " hidden")
			eq(r.attrs.unit, nil, "secure row " .. i .. " unbound")
		end
	end
end)

test("hazards: a list that would pass the setting's limit changes neither list", function()
	login({}, standardTeam("Haplo"))
	local ids = {}
	for i = 1, 40 do ids[#ids + 1] = tostring(100000 + i) end
	HB.SetOption("hazardAdd", table.concat(ids, ","):sub(1, 196))
	HB.SetOption("hazardIgnore", "555")
	local add, ign = HB.db.hazardAdd, HB.db.hazardIgnore
	SlashCmdList.HAPLOBOX("hazards add 999999")
	eq(HB.db.hazardAdd, add, "add list unchanged")
	eq(HB.db.hazardIgnore, ign, "ignore list unchanged")
end)

test("hazards: only whole spell IDs are taken", function()
	login({}, standardTeam("Haplo"))
	HB.SetOption("hazardAdd", "")
	for _, bad in ipairs({ "1.5", "1e3", "-4", "0", "99999999999" }) do
		SlashCmdList.HAPLOBOX("hazards add " .. bad)
		eq(HB.db.hazardAdd, "", bad .. " refused")
	end
	SlashCmdList.HAPLOBOX("hazards add 1234")
	eq(HB.db.hazardAdd, "1234", "a whole ID taken")
end)
