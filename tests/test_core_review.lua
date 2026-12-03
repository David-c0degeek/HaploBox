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
