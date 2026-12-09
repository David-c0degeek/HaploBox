-- The team list in the settings: everyone sees the team, the leader edits and sends it.

local function openTeamPage()
	HaploBoxOptions.open.scripts.OnClick(HaploBoxOptions.open)
	return HB.Test.TeamListView
end
local function names(rows)
	local out = {}
	for _, r in ipairs(rows) do if r.shown ~= false and r.forName then out[#out + 1] = r.forName end end
	return table.concat(out, ",")
end
-- the second click of a "Sure?" button
local function sure(b) b.scripts.OnClick(b) b.scripts.OnClick(b) end

test("everyone sees the team with the leader, roles and who is here; a follower gets no edit buttons", function()
	W.me = "Elya"
	party("Haplo", "Nyra")
	login({}, standardTeam("Haplo"))
	local v = openTeamPage()
	eq(names(v.rows), "Haplo,Elya,Nyra", "team order")
	assert(v.rows[1].info.text:find("leader"), "the leader is marked")
	assert(v.rows[2].info.text:find("healer"), "roles shown")
	assert(v.rows[3].info.text:find("here"), "in the group")
	eq(v.rows[2].up.shown, false, "no edit buttons on a follower")
	eq(v.send.shown, false, "no Send on a follower")
	W.units.party2 = nil
	fire("GROUP_ROSTER_UPDATE")
	advance(1)   -- one redraw for the burst
	assert(v.rows[3].info.text:find("not in the group"), "Nyra left")
end)

test("the leader orders, removes and adds group members (second click), then sends", function()
	party("Elya", "Nyra", "Mallory")
	login({}, standardTeam("Haplo"))
	local v = openTeamPage()
	eq(names(v.extra), "Mallory", "a group member outside the team")
	v.rows[3].up.scripts.OnClick(v.rows[3].up)
	eq(table.concat(HaploBoxTeam.order, ","), "Haplo,Nyra,Elya", "Nyra moved up")
	eq(names(v.rows), "Haplo,Nyra,Elya", "the list follows")
	assert(v.unsent.text:find("changed"), "marked as not sent")
	eq(v.rows[1].remove.shown, false, "the leader cannot be removed")
	v.extra[1].add.scripts.OnClick(v.extra[1].add)
	eq(#HaploBoxTeam.order, 3, "one click only asks")
	v.extra[1].add.scripts.OnClick(v.extra[1].add)
	eq(table.concat(HaploBoxTeam.order, ","), "Haplo,Nyra,Elya,Mallory", "added on the second click")
	eq(HaploBoxTeam.roles.Nyra, "dps", "roles kept")
	sure(v.rows[3].remove)
	eq(table.concat(HaploBoxTeam.order, ","), "Haplo,Nyra,Mallory", "Elya removed")
	-- a plain team party: the group channel
	W.units.party1 = nil
	fire("GROUP_ROSTER_UPDATE")
	W.sent = {}
	v.send.scripts.OnClick(v.send)
	advance(5)
	eq(#sentMatching("^M|Haplo|Haplo=tank;Nyra=dps;Mallory=none$", "PARTY"), 1, "sent to the team party")
	eq(v.unsent.text, "", "no longer marked")
end)

test("edits are checked: names twice, someone no longer in the group, the size of one message", function()
	party("Elya", "Nyra", "Mallory")
	login({}, standardTeam("Haplo"))
	local ok, why = HB.EditTeam("add", "elya")
	eq(ok, false, "already in the team (any case)")
	W.units.party3 = nil
	ok, why = HB.EditTeam("add", "Mallory")
	eq(ok, false, "Mallory left before the confirming click")
	eq(why, "not in your group now", why)
	HaploBoxTeam.order = { "Haplo" }
	HaploBoxTeam.roles = { Haplo = "tank" }
	for i = 1, 30 do HaploBoxTeam.order[#HaploBoxTeam.order + 1] = "Longcharactername" .. i end
	W.units.party3 = "Mallory"
	ok, why = HB.EditTeam("add", "Mallory")
	eq(ok, false, "too long")
	eq(why, "the team would be too long to send", why)
	W.sent = {}
	eq(HB.SendTeamList(), false, "nothing queued")
	advance(5)
	eq(#sentMatching("^M|"), 0, "nothing sent")
	assert(W.printed[#W.printed]:find("too long to send"), "says why")
end)

test("in a raid with outsiders the list goes by whisper to team members only", function()
	W.raid = true
	W.units = { raid1 = "Haplo", raid2 = "Elya", raid3 = "Nyra", raid4 = "Mallory" }
	login({}, standardTeam("Haplo"))
	W.sent = {}
	eq(HB.SendTeamList(), true, "queued")
	advance(5)
	local m = sentMatching("^M|Haplo|")
	eq(#m, 2, "two whispers")
	for _, s in ipairs(m) do
		eq(s.channel, "WHISPER", "whisper")
		assert(s.target == "Elya" or s.target == "Nyra", "to a team member: " .. tostring(s.target))
	end
	eq(#sentMatching("^M|", "RAID"), 0, "nothing on the raid channel")
	SlashCmdList.HAPLOBOX("team")
	assert(W.printed[#W.printed]:find("Team & roles"), "/hb team in a raid points to the settings")
end)

test("a queued list is dropped when the team or the leader changed before it went out", function()
	W.raid = true
	W.units = { raid1 = "Haplo", raid2 = "Elya", raid3 = "Nyra", raid4 = "Mallory" }
	login({}, standardTeam("Haplo"))
	W.sent = {}
	W.sendResults = { 3, 3, 3, 3 }   -- throttled: still queued
	HB.SendTeamList()
	HB.EditTeam("up", "Nyra")
	advance(10)
	eq(#sentMatching("^M|Haplo|Haplo=tank;Elya"), 0, "the old list never goes out")
	assert(HB.TeamUnsent(), "still marked as not sent")
	W.sent = {}
	W.sendResults = { 3, 3 }
	HB.SendTeamList()
	HB.SetLeaderRaw("Elya")   -- a handover before it went out
	advance(10)
	eq(#sentMatching("^M|"), 0, "not sent after the handover")
end)

test("a follower in a raid takes its leader's whispered list; a new member is asked; a stranger is ignored", function()
	W.me = "Elya"
	W.raid = true
	W.units = { raid1 = "Haplo", raid2 = "Elya", raid3 = "Nyra", raid4 = "Mallory" }
	login({}, standardTeam("Haplo"))
	addon("Haplo", "M|Haplo|Haplo=tank;Nyra=dps;Elya=healer", "WHISPER")
	eq(table.concat(HaploBoxTeam.order, ","), "Haplo,Nyra,Elya", "applied from the leader")
	addon("Mallory", "M|Mallory|Mallory=tank;Elya=healer", "WHISPER")
	eq(HaploBoxTeam.leader, "Haplo", "not applied from someone else")
	eq(HB.Test.PendingTeamText(), "Mallory", "offered instead")
	addon("Zed", "M|Zed|Zed=tank;Elya=healer", "WHISPER")
	eq(HB.Test.PendingTeamText(), "Mallory", "a sender outside the group is ignored")
end)

test("a new raid member accepts the leader's first list", function()
	W.me = "Mallory"
	W.raid = true
	W.units = { raid1 = "Haplo", raid2 = "Elya", raid3 = "Mallory" }
	login({}, {})
	addon("Haplo", "M|Haplo|Haplo=tank;Elya=healer;Mallory=dps", "WHISPER")
	eq(HB.Test.PendingTeamText(), "Haplo", "asked first")
	HB.AcceptTeam()
	eq(HaploBoxTeam.leader, "Haplo", "accepted")
	eq(#HaploBoxTeam.order, 3, "the whole list")
end)

test("two characters with the same name from different realms are shown with their realms", function()
	party("Elya", "Elya-Otherrealm")
	login({}, { leader = "Haplo", order = { "Haplo", "Elya" }, roles = {} })
	local v = openTeamPage()
	assert(v.rows[2].name.text:find("Elya$") or v.rows[2].name.text:find("Elya|r$"), "the team's Elya: " .. v.rows[2].name.text)
	assert(v.extra[1].name.text:find("Elya%-Otherrealm"), "the other one with its realm: " .. v.extra[1].name.text)
end)

test("a list the receivers would refuse is not sent: the leader missing from it", function()
	W.raid = true
	W.units = { raid1 = "Elya", raid2 = "Nyra", raid3 = "Mallory" }
	W.me = "Elya"
	login({}, { leader = "Elya", order = { "Nyra" }, roles = {} })
	W.sent = {}
	eq(HB.SendTeamList(), false, "refused")
	advance(5)
	eq(#sentMatching("^M|"), 0, "nothing sent")
	assert(W.printed[#W.printed]:find("not on the list"), "says why: " .. W.printed[#W.printed])
	assert(HB.TeamUnsent(), "still marked as not sent")
	local v = openTeamPage()
	eq(v.extra[1].forName, "Elya", "the leader can add itself")
	sure(v.extra[1].add)
	eq(table.concat(HaploBoxTeam.order, ","), "Elya,Nyra", "first on the list")
	eq(HB.SendTeamList(), true, "now it goes")
end)

test("a party with someone else: whispers to team members only; a queued party send waits for a team-only party", function()
	party("Elya", "Nyra", "Mallory")
	login({}, standardTeam("Haplo"))
	W.sent = {}
	HB.SendTeamList()
	advance(5)
	eq(#sentMatching("^M|", "PARTY"), 0, "not on the party channel")
	eq(#sentMatching("^M|", "WHISPER"), 2, "a whisper each to Elya and Nyra")
	-- a team-only party, throttled, then an outsider joins before it goes out
	W.units.party3 = nil
	fire("GROUP_ROSTER_UPDATE")
	W.sent = {}
	W.sendResults = { 3, 3, 3 }
	HB.SendTeamList()
	W.units.party3 = "Mallory"
	fire("GROUP_ROSTER_UPDATE")
	advance(10)
	eq(#sentMatching("^M|"), 0, "dropped: the group is no longer only the team")
	assert(table.concat(W.printed, " / "):find("team not sent"), "says so")
end)
