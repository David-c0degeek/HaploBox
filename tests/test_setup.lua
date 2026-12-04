-- Setting up the team without slash commands: the accept popup, the key binding
-- actions and the Send team button.

local function offer()
	addon("Mallory", "M|Mallory|Mallory=tank;Elya=none")
end

test("a team offer shows a popup; Accept takes the team", function()
	W.me = "Elya"
	party("Haplo", "Mallory")
	login({}, standardTeam("Haplo"))
	offer()
	assert(W.popup, "popup shown")
	assert(W.popup.text:find("Mallory wants to lead your team %(Mallory, Elya%)"), W.popup.text)
	clickPopup(1)
	eq(HB.Leader(), "Mallory", "leader after Accept")
end)

test("Decline drops the offer", function()
	W.me = "Elya"
	party("Haplo", "Mallory")
	login({}, standardTeam("Haplo"))
	offer()
	clickPopup(2)
	eq(HB.Leader(), "Haplo", "leader unchanged")
	SlashCmdList.HAPLOBOX("accept")
	eq(HB.Leader(), "Haplo", "nothing left to accept")
end)

test("an offer in combat waits for the end of combat", function()
	W.me = "Elya"
	party("Haplo", "Mallory")
	login({}, standardTeam("Haplo"))
	W.combat = true
	offer()
	eq(W.popup, nil, "no popup in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	assert(W.popup, "popup after combat")
end)

test("/hb accept closes the popup; a team from the stored leader closes it too", function()
	W.me = "Elya"
	party("Haplo", "Mallory")
	login({}, standardTeam("Haplo"))
	offer()
	SlashCmdList.HAPLOBOX("accept")
	eq(W.popup, nil, "closed by /hb accept")
	eq(HB.Leader(), "Mallory", "accepted")
	addon("Haplo", "M|Haplo|Haplo=tank;Elya=none")  -- Haplo is no longer the leader: offer
	assert(W.popup, "new offer shown")
	addon("Mallory", "M|Mallory|Mallory=tank;Elya=none")  -- the stored leader resends
	eq(W.popup, nil, "closed when the stored leader's team arrives")
end)

test("key binding actions: target leader and roles", function()
	W.me = "Elya"
	party("Haplo")
	login({}, {})
	W.units.target = "Haplo"
	HaploBox.SetLeaderName(HaploBox.UnitIdent("target"))
	eq(HB.Leader(), "Haplo", "leader from target")
	HaploBox.SetMyRole("healer")
	eq(HB.MyRole(), "healer", "role")
	W.units.target = nil
	HaploBox.SetLeaderName(HaploBox.UnitIdent("target"))
	eq(printedMatching("no target"), 1, "no target message")
end)

test("Send team button sends the team from the leader", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	local button = HaploBoxPartyFrame.sendButton
	eq(button.text, "Send team", "label on the leader")
	button.scripts.OnClick()
	eq(#sentMatching("^M|Haplo|"), 1, "team sent")
end)

test("the first team offer stays; another leader's is ignored with a line; the same leader's newer one replaces it", function()
	W.me = "Elya"
	party("Haplo", "Mallory", "Nyra")
	login({}, standardTeam("Haplo"))
	offer()
	addon("Nyra", "M|Nyra|Nyra=tank;Elya=none")
	eq(printedMatching("team offer from Nyra ignored"), 1, "said so")
	assert(W.popup.text:find("Mallory wants to lead"), "still Mallory's offer")
	addon("Mallory", "M|Mallory|Mallory=tank;Elya=none;Haplo=dps")
	assert(W.popup.text:find("Mallory, Elya, Haplo"), "the newer list shows: " .. W.popup.text)
	clickPopup(1)
	eq(HB.Leader(), "Mallory", "Mallory's team")
	eq(HB.IsTeamName("Haplo"), true, "the newer list was taken")
end)

test("a newer offer in combat takes the old popup down; after combat the popup answers the newer one", function()
	W.me = "Elya"
	party("Haplo", "Mallory")
	login({}, standardTeam("Haplo"))
	offer()
	assert(W.popup, "shown")
	W.combat = true
	addon("Mallory", "M|Mallory|Mallory=tank;Elya=none;Haplo=dps")
	eq(W.popup, nil, "the old text is not left up")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	assert(W.popup and W.popup.text:find("Haplo"), "the newer offer after combat")
	clickPopup(1)
	eq(HB.IsTeamName("Haplo"), true, "the shown one was taken")
end)

test("an offer from a leader who left the group no longer holds the line", function()
	W.me = "Elya"
	party("Haplo", "Mallory", "Nyra")
	login({}, standardTeam("Haplo"))
	offer()
	party("Haplo", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	addon("Nyra", "M|Nyra|Nyra=tank;Elya=none")
	assert(W.popup.text:find("Nyra wants to lead"), "Nyra's offer shows: " .. W.popup.text)
	clickPopup(1)
	eq(HB.Leader(), "Nyra", "Nyra's team")
end)

test("a popup bound to an older offer never answers a newer one", function()
	W.me = "Elya"
	party("Haplo", "Mallory")
	login({}, standardTeam("Haplo"))
	local seen
	local realAsk = HB.UI.Ask
	HB.UI.Ask = function(q) seen = seen or q return realAsk(q) end
	offer()
	HB.UI.Ask = realAsk
	addon("Mallory", "M|Mallory|Mallory=tank;Elya=none;Haplo=dps")
	seen.accept(seen.data)   -- the first popup's button, late
	eq(HB.Leader(), "Haplo", "the old popup accepted nothing")
	clickPopup(1)
	eq(HB.Leader(), "Mallory", "the shown one does")
end)
