-- Leader handover and role controls.

local function team()
	return { leader = "Haplo", order = { "Haplo", "Elya", "Nyra" },
		roles = { Haplo = "tank", Elya = "healer", Nyra = "dps" } }
end

local function asToon(me, db)
	W.me = me
	local others = {}
	for _, n in ipairs({ "Haplo", "Elya", "Nyra" }) do if n ~= me then others[#others + 1] = n end end
	party(unpack(others))
	login(db or {}, team())
	advance(5)
end

local function attrs(name) return _G[name].attrs or {} end

-- ---------------------------------------------------------------- handover
test("take over as leader keeps the team and tells the group", function()
	asToon("Nyra")
	HB.TakeLead()
	eq(HaploBoxTeam.leader, "Nyra", "leader")
	eq(table.concat(HaploBoxTeam.order, ","), "Haplo,Elya,Nyra", "order kept")
	eq(HaploBoxTeam.roles.Nyra, "dps", "roles kept")
	advance(1)
	local s = sentMatching("^H|")
	eq(#s, 1, "sent")
	eq(s[1].channel, "PARTY", "to the group")
	assert(s[1].msg:match("^H|%d+|" .. HB.Test.RosterHash(HaploBoxTeam.order) .. "$"), "epoch and hash: " .. s[1].msg)
end)

test("a follower takes a handover from a team member in its group with the same team", function()
	asToon("Elya")
	local e = (HaploBoxTeam.leaderEpoch or 0) + 10
	addon("Nyra", "H|" .. e .. "|" .. HB.Test.RosterHash({ "Nyra", "Haplo", "Elya" }), "PARTY")
	eq(HaploBoxTeam.leader, "Nyra", "new leader")
	eq(HaploBoxTeam.roles.Elya, "healer", "roles unchanged")
end)

test("handovers that are refused", function()
	asToon("Elya")
	HaploBoxTeam.leaderEpoch = 1000
	local e = (HaploBoxTeam.leaderEpoch or 0) + 10
	local hash = HB.Test.RosterHash(team().order)
	addon("Mallory", "H|" .. e .. "|" .. hash, "PARTY")
	eq(HaploBoxTeam.leader, "Haplo", "not a team member")
	addon("Nyra", "H|" .. e .. "|" .. HB.Test.RosterHash({ "Nyra", "Haplo" }), "PARTY")
	eq(HaploBoxTeam.leader, "Haplo", "different team")
	eq(printedMatching("its team is different"), 1, "said")
	addon("Nyra", "H|999|" .. hash, "PARTY")
	eq(HaploBoxTeam.leader, "Haplo", "older than the current leader")
	addon("Nyra", "H|99999999999999|" .. hash, "PARTY")
	eq(HaploBoxTeam.leader, "Haplo", "epoch too large")
	addon("Nyra", "H|" .. (GetServerTime() + 7 * 86400) .. "|" .. hash, "PARTY")
	eq(HaploBoxTeam.leader, "Haplo", "an epoch a week ahead of the server's time")
	eq(HaploBoxTeam.leaderEpoch, 1000, "not saved")
	addon("Nyra", "H|" .. e .. "|" .. hash .. "|x", "PARTY")
	eq(HaploBoxTeam.leader, "Haplo", "trailing field")
	W.units.party2 = nil  -- Nyra left the group
	addon("Nyra", "H|" .. e .. "|" .. hash, "PARTY")
	eq(HaploBoxTeam.leader, "Haplo", "not in my group")
end)

test("a late, older handover cannot undo a newer one", function()
	asToon("Haplo")
	local hash = HB.Test.RosterHash(team().order)
	local base = HaploBoxTeam.leaderEpoch or 0
	addon("Nyra", "H|" .. (base + 20) .. "|" .. hash, "PARTY")
	addon("Elya", "H|" .. (base + 10) .. "|" .. hash, "PARTY")  -- sent earlier, arrives later
	eq(HaploBoxTeam.leader, "Nyra", "newest wins")
end)

test("two handovers with the same epoch: every toon picks the lower name", function()
	asToon("Haplo")
	local hash = HB.Test.RosterHash(team().order)
	local e = (HaploBoxTeam.leaderEpoch or 0) + 5
	addon("Nyra", "H|" .. e .. "|" .. hash, "PARTY")
	addon("Elya", "H|" .. e .. "|" .. hash, "PARTY")
	eq(HaploBoxTeam.leader, "Elya", "Elya < Nyra")
	asToon("Haplo")
	e = (HaploBoxTeam.leaderEpoch or 0) + 5
	addon("Elya", "H|" .. e .. "|" .. hash, "PARTY")
	addon("Nyra", "H|" .. e .. "|" .. hash, "PARTY")
	eq(HaploBoxTeam.leader, "Elya", "same result in the other order")
end)

test("a full team never lowers the epoch", function()
	asToon("Elya")
	HaploBoxTeam.leaderEpoch = 4000000000
	addon("Haplo", "M|Haplo|Haplo=tank;Elya=healer;Nyra=dps", "PARTY")
	assert(HaploBoxTeam.leaderEpoch >= 4000000000, "never lower")
end)

test("the roster hash ignores order and roles, and names cannot run together", function()
	eq(HB.Test.RosterHash({ "Haplo", "Elya" }), HB.Test.RosterHash({ "elya", "Haplo" }), "order and case")
	assert(HB.Test.RosterHash({ "ab", "c" }) ~= HB.Test.RosterHash({ "a", "bc" }), "length-delimited")
end)

-- ---------------------------------------------------------------- role controls
test("a follower's keys follow and assist the leader by name", function()
	W.groupRoles = { Elya = "HEALER" }
	asToon("Nyra")
	eq(attrs("HaploBoxFollowLeader").macrotext, "/follow Haplo", "follow leader")
	eq(attrs("HaploBoxAssistLeader").type, "assist", "assist directly, not a macro")
	eq(attrs("HaploBoxAssistLeader").unit, "Haplo", "the leader by name")
	eq(attrs("HaploBoxAssistLeader").macrotext, nil, "no macro text")
	for _, n in ipairs({ "HaploBoxFollowLeader", "HaploBoxAssistLeader", "HaploBoxFollowHealer" }) do
		eq(attrs(n).useOnKeyDown, false, n .. " acts on the up edge")
	end
	eq(attrs("HaploBoxFollowHealer").macrotext, "/follow Elya", "follow the healer")
	eq(attrs("HaploBoxFollowLeader").type, "macro", "active")
end)

test("the healer follows the leader; the leader's keys do nothing", function()
	W.groupRoles = { Elya = "HEALER" }
	asToon("Elya")
	eq(attrs("HaploBoxFollowHealer").macrotext, "/follow Haplo", "healer follows the leader")
	asToon("Haplo")
	eq(attrs("HaploBoxFollowLeader").type, nil, "leader does not follow itself")
	eq(attrs("HaploBoxAssistLeader").type, nil, "nor assists itself")
end)

test("the leader's Follow healer key follows the healer; not itself, not with none or two", function()
	W.groupRoles = { Elya = "HEALER" }
	asToon("Haplo")
	eq(attrs("HaploBoxFollowHealer").macrotext, "/follow Elya", "leader follows the healer")
	W.groupRoles = { Haplo = "HEALER" }
	asToon("Haplo")
	eq(attrs("HaploBoxFollowHealer").type, nil, "the leader is the healer")
	W.groupRoles = {}
	asToon("Haplo")
	eq(attrs("HaploBoxFollowHealer").type, nil, "no healer")
	W.groupRoles = { Elya = "HEALER", Nyra = "HEALER" }
	asToon("Haplo")
	eq(attrs("HaploBoxFollowHealer").type, nil, "two healers")
	HB.PrintRoleControls()
	eq(printedMatching("2 healer roles"), 1, "reason shown")
end)

test("no healer or two healers: Follow healer does nothing and says why", function()
	W.groupRoles = {}
	asToon("Nyra")
	eq(attrs("HaploBoxFollowHealer").type, nil, "no healer")
	W.groupRoles = { Elya = "HEALER", Haplo = "HEALER" }
	asToon("Nyra")
	eq(attrs("HaploBoxFollowHealer").type, nil, "two healers")
	HB.PrintRoleControls()
	eq(printedMatching("2 healer roles"), 1, "reason shown")
end)

test("the keys do nothing solo or in a raid; someone outside the team changes nothing", function()
	asToon("Nyra")
	W.units = {}
	fire("GROUP_ROSTER_UPDATE") advance(1)
	eq(attrs("HaploBoxFollowLeader").type, nil, "solo")
	eq(attrs("HaploBoxAssistLeader").type, nil, "assist off solo")
	eq(attrs("HaploBoxAssistLeader").unit, nil, "no stale unit")
	W.groupRoles = { Elya = "HEALER", Mallory = "HEALER" }  -- an outsider's role does not count
	party("Haplo", "Elya", "Mallory")
	fire("GROUP_ROSTER_UPDATE") advance(1)
	eq(attrs("HaploBoxFollowLeader").type, "macro", "outsider: still follows")
	eq(attrs("HaploBoxFollowLeader").macrotext, "/follow Haplo", "the leader")
	eq(attrs("HaploBoxFollowHealer").macrotext, "/follow Elya", "the team's healer, not the outsider")
	party("Haplo", "Elya")
	W.raid = true
	fire("GROUP_ROSTER_UPDATE") advance(1)
	eq(attrs("HaploBoxFollowLeader").type, nil, "raid")
end)

test("a toon that is not in the team gets no keys, also with the team in its party", function()
	W.me = "Mallory"
	party("Haplo", "Elya", "Nyra")
	login({}, team())
	advance(5)
	eq(attrs("HaploBoxFollowLeader").type, nil, "follow off")
	eq(attrs("HaploBoxAssistLeader").type, nil, "assist off")
end)

test("a change in combat waits, shows it, and applies after combat", function()
	asToon("Nyra")
	W.combat = true
	HB.SetLeaderName("Elya")
	advance(1)
	eq(attrs("HaploBoxFollowLeader").macrotext, "/follow Haplo", "unchanged in combat")
	eq(attrs("HaploBoxAssistLeader").unit, "Haplo", "assist unchanged in combat")
	eq(HB.Test.RoleControlsPending(), true, "pending")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(1)
	eq(attrs("HaploBoxFollowLeader").macrotext, "/follow Elya", "applied")
	eq(attrs("HaploBoxAssistLeader").unit, "Elya", "assist applied")
	eq(HB.Test.RoleControlsPending(), false, "done")
end)

test("the Blizzard party leader gets a crown on its row, and it moves", function()
	W.partyLeader = "Elya"
	asToon("Haplo")
	local rows = {}
	for _, r in ipairs(HB.ShownRows()) do rows[r.name] = r end
	eq(rows.Elya.partyLead.shown, true, "crown")
	W.partyLeader = "Haplo"
	fire("PARTY_LEADER_CHANGED")
	eq(rows.Elya.partyLead.shown, false, "moved away")
	eq(rows.Haplo.partyLead.shown, true, "moved to Haplo")
end)

test("taking over does not work in a raid, sent or received", function()
	asToon("Nyra")
	W.raid = true
	HB.TakeLead()
	eq(HaploBoxTeam.leader, "Haplo", "not taken")
	advance(1)
	eq(#sentMatching("^H|"), 0, "nothing sent")
	addon("Elya", "H|" .. ((HaploBoxTeam.leaderEpoch or 0) + 10) .. "|" .. HB.Test.RosterHash(team().order), "RAID")
	eq(HaploBoxTeam.leader, "Haplo", "not taken from a raid")
end)

test("the frame and the key use the same healer: Blizzard roles, not stored ones", function()
	W.groupRoles = { Nyra = "HEALER" }  -- stored team role says Elya
	asToon("Haplo")
	eq(HB.TeamHealer(), "Nyra", "Blizzard role wins")
	HB.followState.elya, HB.followTarget.elya = "S", "Nyra"
	HB.OnFollowStateChanged()
	local row
	for _, r in ipairs(HB.ShownRows()) do if r.name == "Elya" then row = r end end
	eq(row.box.label.text, "> HEAL", "Elya follows the healer Nyra")
	local function glyph() return (row.box.icon.texture or ""):match("([%w-]+)$") end
	eq(glyph(), "cross", "the healer's glyph while the healer moves")
	local moving = row.box.bg.color[1]
	HB.followState.nyra = "X"
	HB.OnFollowStateChanged()
	eq(row.box.label.text .. " " .. glyph(), "> HEAL pause", "the healer stopped: the same target, the pause glyph")
	eq(row.box.bg.color[1] ~= moving, true, "and another tint")
	HB.followState.nyra = nil
	HB.followState.elya = "X"
	HB.OnFollowStateChanged()
	eq(row.box.label.text .. " " .. glyph(), "BROKEN link-broken", "not following: its own text and glyph")
	HB.followState.elya = nil
	W.groupRoles = { Nyra = "HEALER", Elya = "HEALER" }
	eq(HB.TeamHealer(), nil, "two healers: none")
end)

test("an unreadable group role makes the healer unknown", function()
	W.groupRoles = { Elya = "HEALER" }
	asToon("Nyra")
	W.secrets = W.secrets or {}
	local real = UnitGroupRolesAssigned
	UnitGroupRolesAssigned = function(u) if u == "party1" then error("restricted") end return real(u) end
	local h, why = HB.TeamHealer()
	UnitGroupRolesAssigned = real
	eq(h, nil, "unknown")
	eq(why, "group roles cannot be read", "says why")
end)

-- ---------------------------------------------------------------- Lead button
local function leadShown() return HaploBoxLeadButton and HaploBoxLeadButton:IsShown() end

test("the Lead button shows on team members that are not the leader, also with someone else in the party", function()
	asToon("Nyra")
	advance(1)
	eq(leadShown(), true, "follower")
	asToon("Haplo")
	advance(1)
	eq(leadShown(), false, "not on the leader")
	asToon("Nyra")
	party("Haplo", "Elya", "Mallory")
	fire("GROUP_ROSTER_UPDATE") advance(1)
	eq(leadShown(), true, "someone outside the team changes nothing")
	party("Haplo", "Elya")
	W.raid = true
	fire("GROUP_ROSTER_UPDATE") advance(1)
	eq(leadShown(), false, "raid")
	W.raid = false
	W.units = {}
	fire("GROUP_ROSTER_UPDATE") advance(1)
	eq(leadShown(), false, "solo")
end)

test("clicking Lead takes over, also in combat, and the button moves to the old leader", function()
	asToon("Nyra")
	advance(1)
	W.combat = true
	W.sent = {}
	HaploBoxLeadButton.scripts.OnClick(HaploBoxLeadButton)
	eq(HB.IAmLeader(), true, "leader now")
	eq(#sentMatching("^H|"), 1, "handover sent in combat")
	eq(leadShown(), false, "hidden on the new leader")
	advance(1)
	eq(HB.Test.RoleControlsPending(), true, "secure buttons wait for the end of combat")
end)

test("the Lead button and the team frame's Lead team button use the HaploBox button look", function()
	asToon("Nyra")
	advance(1)
	local b = HaploBoxLeadButton
	assert(b and b.Paint and b.label, "a kit button under its own name")
	eq(b:GetText(), "Lead", "text")
	b.scripts.OnEnter(b)
	eq(b.hover, true, "hover paint kept")
	for _, fn in ipairs(b.hooks and b.hooks.OnEnter or {}) do fn(b) end
	eq(GameTooltip.text, "Take over as leader", "tooltip kept")
	local send = HaploBoxPartyFrame.sendButton
	assert(send.Paint and send.label, "header button is a kit button")
	eq(send:GetText(), "Lead team", "a follower's label")
	W.sent = {}
	b.scripts.OnClick(b)
	eq(#sentMatching("^H|"), 1, "click still takes over")
end)

test("the Lead button can be turned off", function()
	asToon("Nyra", { leadButton = false })
	advance(1)
	eq(leadShown(), false, "off")
	HB.SetOption("leadButton", true)
	eq(leadShown(), true, "on")
end)

-- ---------------------------------------------------------------- crown
local function handover(from)
	local e = (HaploBoxTeam.leaderEpoch or 0) + 10
	addon(from, "H|" .. e .. "|" .. HB.Test.RosterHash({ "Haplo", "Elya", "Nyra" }), "PARTY")
end

test("the crown holder hands the party lead to the toon that took over", function()
	asToon("Haplo")
	W.partyLeader = "Haplo"
	handover("Nyra")
	eq(HaploBoxTeam.leader, "Nyra", "HaploBox leader")
	eq(#W.promotes, 1, "promoted once")
	eq(W.promotes[1].unit, "party2", "by its party token")
	eq(W.promotes[1].exact, true, "exact match")
	advance(3)
	eq(printedMatching("by hand"), 0, "no prompt when it worked")
end)

test("a crown the client keeps secret is left alone", function()
	asToon("Haplo")
	W.partyLeader = "Haplo"
	local hidden = {}
	W.secrets = { [hidden] = true }
	local real = UnitIsGroupLeader
	UnitIsGroupLeader = function() return hidden end
	handover("Nyra")
	UnitIsGroupLeader = real
	W.secrets = nil
	eq(HaploBoxTeam.leader, "Nyra", "HaploBox leader")
	eq(#W.promotes, 0, "no promotion on an unknown crown")
end)

test("only the crown holder acts, only for an accepted handover; an outsider in the party changes nothing", function()
	asToon("Elya")
	W.partyLeader = "Haplo"
	handover("Nyra")
	eq(#W.promotes, 0, "not the crown holder")
	asToon("Haplo")
	W.partyLeader = "Haplo"
	HaploBoxTeam.leaderEpoch = 1000
	addon("Nyra", "H|5|" .. HB.Test.RosterHash({ "Haplo", "Elya", "Nyra" }), "PARTY")  -- older than the current leader
	addon("Nyra", "H|" .. (HaploBoxTeam.leaderEpoch + 10) .. "|" .. HB.Test.RosterHash({ "Nyra", "Other" }), "PARTY")
	eq(#W.promotes, 0, "refused handovers")
	party("Elya", "Nyra", "Mallory")
	fire("GROUP_ROSTER_UPDATE") advance(1)
	handover("Nyra")
	eq(#W.promotes, 1, "someone outside the team: passed all the same")
	eq(W.promotes[1].unit, "party2", "to Nyra")
end)

test("a client that refuses or ignores it asks for a click; a newer handover cancels the ask", function()
	asToon("Haplo")
	W.partyLeader = "Haplo"
	W.promoteError = true
	handover("Nyra")
	advance(3)
	eq(printedMatching("give the party lead to .*Nyra.* by hand"), 1, "asked")
	asToon("Haplo")
	W.partyLeader = "Haplo"
	W.promoteIgnored = true
	handover("Nyra")
	advance(3)
	eq(printedMatching("by hand"), 1, "a silent no-op is caught too")
	asToon("Haplo")
	W.partyLeader = "Haplo"
	W.promoteIgnored = true
	handover("Nyra")
	advance(1)
	handover("Elya")
	advance(3)
	eq(printedMatching("by hand.*"), 1, "only the newest handover is asked about")
	eq(printedMatching("Nyra.* by hand"), 0, "the old one is not")
end)

test("a new party leader runs the loot check", function()
	asToon("Nyra")
	W.partyLeader = "Haplo"
	W.loot = 3  -- group loot
	HB.TakeLead()
	advance(3)
	eq(W.loot, 3, "not the party leader yet: no change")
	W.partyLeader = "Nyra"
	fire("PARTY_LEADER_CHANGED")
	advance(3)
	eq(W.loot, 0, "the crown arrived: free for all in a team-only party")
end)

test("in combat the crown waits for the end of combat, once, for the newest handover only", function()
	asToon("Haplo")
	W.partyLeader = "Haplo"
	W.combat = true
	handover("Nyra")
	eq(HaploBoxTeam.leader, "Nyra", "the HaploBox lead moves at once")
	eq(#W.promotes, 0, "no promotion in combat")
	eq(printedMatching("party lead goes to .*Nyra.* when combat ends"), 1, "said")
	handover("Elya")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	fire("PLAYER_REGEN_ENABLED")
	advance(3)
	eq(#W.promotes, 1, "one promotion")
	eq(W.promotes[1].unit, "party1", "to the newest leader, Elya")
	eq(printedMatching("by hand"), 0, "it worked")
end)

test("pending crown is dropped when the leader changed again or the crown moved", function()
	asToon("Haplo")
	W.partyLeader = "Haplo"
	W.combat = true
	handover("Nyra")
	W.partyLeader = "Elya"   -- the crown went elsewhere during combat
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(3)
	eq(#W.promotes, 0, "not the crown holder any more")
	asToon("Elya")
	W.partyLeader = "Haplo"
	W.combat = true
	handover("Nyra")
	eq(printedMatching("when combat ends"), 0, "a toon without the crown says nothing")
end)

test("a stored leader outside the team order gives no keys", function()
	asToon("Nyra")
	party("Haplo", "Elya", "Mallory")
	HaploBoxTeam.leader = "Mallory"
	fire("GROUP_ROSTER_UPDATE") advance(1)
	eq(attrs("HaploBoxFollowLeader").type, nil, "no follow")
	eq(attrs("HaploBoxAssistLeader").type, nil, "no assist")
end)

test("the same leader's team twice in one second keeps the epoch, so a handover from a peer still counts", function()
	asToon("Elya")
	addon("Haplo", "M|Haplo|Haplo=tank;Elya=healer;Nyra=dps", "PARTY")
	local e = HaploBoxTeam.leaderEpoch
	addon("Haplo", "M|Haplo|Haplo=tank;Elya=healer;Nyra=dps", "PARTY")
	addon("Haplo", "M|Haplo|Haplo=tank;Elya=healer;Nyra=dps", "PARTY")
	eq(HaploBoxTeam.leaderEpoch, e, "the same epoch")
end)

test("a name that reads Unknown: the party lead is tried again, then the leader is told to pass it by hand", function()
	asToon("Haplo")
	W.partyLeader = "Haplo"
	W.units.party1 = "Unknown"   -- Elya's name not read yet: the group is not certain
	handover("Nyra")
	eq(HaploBoxTeam.leader, "Nyra", "the handover itself is taken")
	eq(#W.promotes, 0, "not passed yet")
	W.units.party1 = "Elya"
	advance(1)
	eq(#W.promotes, 1, "the next try passes it")
	eq(W.promotes[1].unit, "party2", "to Nyra")
end)

test("a name that stays Unknown ends with one hint", function()
	asToon("Haplo")
	W.partyLeader = "Haplo"
	W.units.party1 = "Unknown"
	handover("Nyra")
	advance(1) advance(1) advance(1)
	eq(#W.promotes, 0, "never promoted a guess")
	eq(printedMatching("by hand"), 1, "one hint")
end)

test("a handover queued in combat: a name unknown when combat ends is retried, then passed once", function()
	asToon("Haplo")
	W.partyLeader = "Haplo"
	W.combat = true
	handover("Nyra")
	eq(#W.promotes, 0, "waits for the end of combat")
	W.units.party1 = "Unknown"
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(#W.promotes, 0, "not yet: a name is unknown")
	W.units.party1 = "Elya"
	advance(1)
	eq(#W.promotes, 1, "passed once")
	advance(3)
	eq(#W.promotes, 1, "only once")
end)
