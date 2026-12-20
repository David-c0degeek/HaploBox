-- Sending profiles from one toon's account to the others.

local function sends(to)
	local out = {}
	for _, s in ipairs(sentMatching("^G|")) do
		if s.channel == "WHISPER" and (not to or s.target == to) then out[#out + 1] = s.msg end
	end
	return out
end

-- Elya (healer) has a Healer profile and sends it; returns what Haplo got
local function fromElya(db, members)
	W.me = "Elya"
	party(unpack(members or { "Haplo", "Nyra" }))
	UIParent:SetSize(1000, 800)
	db = db or {}
	db.profiles = db.profiles or { Healer = { teamHotNames = "30", partyPos = { "TOPLEFT", "BOTTOMLEFT", 100, 600 } } }
	db.profileFor = db.profileFor or { healer = "Healer" }
	login(db, standardTeam("Haplo"))
	HB.SendProfilesToTeam()
	advance(60)
	return sends("Haplo")
end

local function asHaplo(db)
	W.me = "Haplo"
	party("Elya", "Nyra")
	UIParent:SetSize(2000, 1000)
	login(db or {}, standardTeam("Haplo"))
end

local function deliver(msgs, from, channel)
	for _, m in ipairs(msgs) do addon(from or "Elya", m, channel or "WHISPER") end
end

local function crafted(id, text)
	local out = {}
	local pieces = HB.SplitText("G|" .. id, text, 64)
	for i, p in ipairs(pieces) do out[i] = "G|" .. id .. "|" .. i .. "|" .. #pieces .. "|" .. p end
	return out
end

test("a profile made on the healer reaches the leader, scaled to its window, after Accept", function()
	local got = fromElya({ teamHotNames = "100" })
	assert(#got > 0, "sent to Haplo")
	eq(#sends("Nyra"), #got, "and to Nyra")
	eq(HB.Test.ProfileTransfer().members.Haplo, "sent", "reported")
	asHaplo()
	deliver(got)
	assert(W.popup and W.popup.text:find("Elya sends profiles"), "asks first")
	assert(W.popup.text:find("New: Healer"), "names what is new")
	assert(W.popup.text:find("healer uses Healer"), "and the role")
	eq(HaploBoxDB.profiles and HaploBoxDB.profiles.Healer, nil, "nothing before Accept")
	clickPopup(1)
	local t = HaploBoxDB.profiles.Healer
	eq(t.teamHotNames, "30", "the profile came")
	eq(t.partyPos, nil, "a profile carries no positions: they belong to each toon's layouts")
	eq(HB.Profiles.For("healer"), "Healer", "the role assignment came")
	eq(HB.db.teamHotNames, "", "Default is never sent")
	eq(HB.Profiles.Active(), "Default", "Haplo leads: not the healer's")
end)

test("decline changes nothing; a strange sender or the group channel is ignored", function()
	local got = fromElya()
	asHaplo()
	deliver(got, "Elya", "PARTY")
	eq(W.popup, nil, "not on the group channel")
	deliver(got, "Stranger")
	eq(W.popup, nil, "not from outside the team")
	deliver(got)
	clickPopup(2)
	eq(HaploBoxDB.profiles and HaploBoxDB.profiles.Healer, nil, "declined")
	deliver(got)
	eq(W.popup, nil, "the same batch again: ignored")
end)

test("received in combat: asks after combat, and checks the sender again", function()
	local got = fromElya()
	asHaplo()
	W.combat = true
	deliver(got)
	eq(W.popup, nil, "not in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	assert(W.popup, "asks after combat")
	party("Nyra")  -- Elya left the group
	clickPopup(1)
	eq(HaploBoxDB.profiles and HaploBoxDB.profiles.Healer, nil, "not taken from someone who left")
end)

test("if what Accept would replace changed while the popup was open, it asks again", function()
	local got = fromElya()
	asHaplo()
	deliver(got)
	HB.Profiles.New("Healer")
	HaploBoxDB.profiles.Healer.teamHotNames = "25"
	clickPopup(1)
	assert(W.popup and W.popup.text:find("Replaces: Healer"), "asks again with the new picture")
	eq(HaploBoxDB.profiles.Healer.teamHotNames, "25", "nothing taken yet")
	clickPopup(1)
	eq(HaploBoxDB.profiles.Healer.teamHotNames, "30", "taken")
	SlashCmdList.HAPLOBOX("profile undo")
	eq(HaploBoxDB.profiles.Healer.teamHotNames, "25", "undo puts the old one back")
	eq(HB.Profiles.For("healer"), nil, "and the role")
end)

test("undo keeps what changed since and a new profile that is now in use", function()
	local got = fromElya()
	asHaplo()
	deliver(got)
	clickPopup(1)
	HB.Profiles.Assign("tank", "Healer")
	HB.UndoReceivedProfiles()
	assert(HaploBoxDB.profiles.Healer, "kept: the tank role uses it now")
	eq(HB.Profiles.For("healer"), nil, "the received role assignment is undone")
	asHaplo()
	deliver(crafted(9999999990, "HBP1,1!P,Lead,HB1:teamHotNames=s:31"), "Elya")
	clickPopup(1)
	HaploBoxDB.profiles.Lead.teamHotNames = "28"
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Lead.teamHotNames, "28", "edited since: kept")
end)

test("a toon that leaves while the profiles go out gets nothing more", function()
	W.me = "Elya"
	party("Haplo", "Nyra")
	UIParent:SetSize(1000, 800)
	local db = { profiles = {} }
	for i = 1, 6 do db.profiles["P" .. i] = { teamHotNames = ("Renew Rejuvenation "):rep(9) .. i } end
	login(db, standardTeam("Haplo"))
	HB.SendProfilesToTeam()
	advance(2)
	party("Haplo")  -- Nyra left
	advance(120)
	eq(HB.Test.ProfileTransfer().members.Nyra, "left", "Nyra: left")
	eq(HB.Test.ProfileTransfer().members.Haplo, "sent", "Haplo got all of it")
	assert(#sends("Nyra") < #sends("Haplo"), "Nyra's pieces stopped")
end)

test("too much to send, an incomplete batch and a damaged one change nothing", function()
	W.me = "Elya"
	party("Haplo")
	local db = { profiles = {} }
	for i = 1, 80 do db.profiles["P" .. i] = { teamHotNames = ("Renew Rejuvenation Regrowth "):rep(7) .. i } end
	login(db, standardTeam("Haplo"))
	HB.SendProfilesToTeam()
	eq(#sends(), 0, "nothing sent")
	asHaplo()
	local good = crafted(9999999991, "HBP1,1!P,Lead,HB1:teamHotNames=s:" .. ("a"):rep(190) .. "%20" .. ("b"):rep(190) .. ";teamHotNames=s:31")
	assert(#good > 1, "more than one piece")
	local last = table.remove(good)
	deliver(good)
	advance(61)
	deliver({ last })
	eq(W.popup, nil, "the start expired")
	W.printed = {}
	deliver(crafted(9999999992, "HBP1,2!P,Lead,HB1:teamHotNames=s:31"))
	eq(W.popup, nil, "wrong count")
	deliver(crafted(9999999993, "HBP1,2!P,Lead,HB1:teamHotNames=s:31!R,boss,Lead"))
	eq(W.popup, nil, "unknown role")
	deliver(crafted(9999999994, "HBP1,1!P,Default,HB1:teamHotNames=s:31"))
	eq(W.popup, nil, "Default never comes in")
	eq(HaploBoxDB.profiles and HaploBoxDB.profiles.Lead, nil, "nothing taken")
end)

test("a role given another profile while the popup is open asks again", function()
	local got = fromElya()
	asHaplo({ profiles = { Healer = {}, Other = {} }, profileFor = { healer = "Other" } })
	deliver(got)
	assert(W.popup.text:find("now Other"), "shows what the role uses now")
	HB.Profiles.Assign("healer", "Default")
	clickPopup(1)
	assert(W.popup and W.popup.text:find("now Default"), "asks again")
	clickPopup(1)
	eq(HB.Profiles.For("healer"), "Healer", "taken")
end)

test("a name in another case replaces the profile that is here; a batch with both cases is refused", function()
	asHaplo({ profiles = { Healer = { teamHotNames = "25" } } })
	deliver(crafted(9999999980, "HBP1,2!P,healer,HB1:teamHotNames=s:31!R,healer,healer"), "Elya")
	assert(W.popup.text:find("Replaces: Healer %(as healer%)"), "says which one")
	clickPopup(1)
	eq(HaploBoxDB.profiles.Healer.teamHotNames, "31", "the one here replaced")
	eq(HaploBoxDB.profiles.healer, nil, "no second one")
	eq(HB.Profiles.For("healer"), "Healer", "the role names the one here")
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Healer.teamHotNames, "25", "undo")
	deliver(crafted(9999999981, "HBP1,2!P,Lead,HB1:teamHotNames=s:31!P,LEAD,HB1:teamHotNames=s:32"), "Elya")
	eq(W.popup, nil, "both cases in one batch: refused")
end)

test("undo follows a renamed received profile; a stale record under the new name is dropped", function()
	asHaplo({ profiles = { Healer = { teamHotNames = "25" }, Spare = { teamHotNames = "20" } }, profileFor = { healer = "Healer" } })
	deliver(crafted(9999999972, "HBP1,2!P,Healer,HB1:teamHotNames=s:31!R,healer,Healer"), "Elya")
	clickPopup(1)
	HaploBoxDB.profileBackup.profiles.Renamed = { before = { teamHotNames = "0" }, wrote = "stale" }
	eq(HB.Profiles.Rename("Healer", "Renamed"), "Renamed", "renamed")
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Renamed.teamHotNames, "25", "its content before the share is back under the new name")
	eq(HaploBoxDB.profiles.Healer, nil, "no profile under the old name")
	eq(HaploBoxDB.profiles.Spare.teamHotNames, "20", "others untouched")
	eq(HB.Profiles.For("healer"), "Renamed", "the role follows the rename")
end)

test("a stale role record naming the new name never moves a role on undo; the same name renames nothing", function()
	asHaplo({ profiles = { Healer = { teamHotNames = "25" }, Spare = {} }, profileFor = { tank = "Spare" } })
	deliver(crafted(9999999976, "HBP1,1!P,Healer,HB1:teamHotNames=s:31"), "Elya")
	clickPopup(1)
	HaploBoxDB.profileBackup.roles = { tank = { before = "Spare", wrote = "Gone" }, dps = { before = "Gone", wrote = "Healer" } }
	HB.Profiles.SetFor("dps", "Healer")
	eq(HB.Profiles.Rename("Healer", "Healer"), "Healer", "the same name")
	eq(HaploBoxDB.profiles.Healer.teamHotNames, "31", "the profile is still there")
	eq(HB.Profiles.Rename("Healer", "healer"), "healer", "a case change is a rename")
	eq(HaploBoxDB.profileBackup.profiles.healer ~= nil, true, "the record follows the case change")
	HB.Profiles.SetFor("tank", "Gone")   -- a role naming a profile that is not there (yet)
	eq(HB.Profiles.Rename("healer", "Gone"), "Gone", "renamed onto the stale name")
	eq(HaploBoxDB.profileBackup.roles.tank, nil, "the stale write to Gone is dropped")
	eq(HaploBoxDB.profileBackup.roles.dps.before, false, "a stale before naming Gone is cleared")
	eq(HaploBoxDB.profileBackup.roles.dps.wrote, "Gone", "the real one follows")
	HB.UndoReceivedProfiles()
	eq(HB.Profiles.For("tank"), "Gone", "the tank role is not moved by the stale record")
end)

test("a renamed received profile edited since is kept by undo", function()
	asHaplo({ profiles = { Healer = { teamHotNames = "25" } } })
	deliver(crafted(9999999973, "HBP1,1!P,Healer,HB1:teamHotNames=s:31"), "Elya")
	clickPopup(1)
	HaploBoxDB.profiles.Healer.teamHotNames = "33"
	HB.Profiles.Rename("Healer", "Mine")
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Mine.teamHotNames, "33", "the edit stays")
	eq(printedMatching("kept as changed since: Mine"), 1, "named")
end)

test("undo forgets a deleted received profile and never brings it back", function()
	asHaplo({ profiles = { Other = { teamHotNames = "20" } } })
	deliver(crafted(9999999974, "HBP1,2!P,Lead,HB1:teamHotNames=s:31!R,healer,Lead"), "Elya")
	clickPopup(1)
	eq(HB.Profiles.Delete("Lead"), "Lead", "deleted")
	eq(HaploBoxDB.profileBackup, nil, "nothing left to undo")
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Lead, nil, "not back")
	eq(HaploBoxDB.profiles.Other.teamHotNames, "20", "others untouched")
end)

test("accepting a replacement of the active profile while unlock mode waits on a switch keeps things whole", function()
	asHaplo({ profiles = { Healer = { teamHotNames = "25" }, Next = { teamHotNames = "28" } }, profilePin = {} })
	HB.Profiles.Pick("Healer")
	HB.Profiles.Pick(nil)
	HB.Profiles.Pick("Healer")
	HB.Unlock.Open()
	HB.Profiles.SetFor("leader", "Next")
	HaploBoxDB.profilePin = {}   -- the pick goes: an automatic switch to Next waits
	HB.Profiles.Check()
	eq(HB.Test.ProfilesWaitingFor(), "unlock", "waits for unlock mode")
	deliver(crafted(9999999975, "HBP1,1!P,Healer,HB1:teamHotNames=s:31"), "Elya")
	clickPopup(1)
	eq(HaploBoxDB.profiles.Healer.teamHotNames, "31", "the batch written whole")
	eq(HaploBoxDB.profileBackup.profiles.Healer.before.teamHotNames, "25", "the backup holds the old content")
	eq(HB.Profiles.Active(), "Next", "then the waiting switch, once")
	eq(HB.Unlock.IsActive(), false, "unlock mode closed")
end)

-- Elya sends her layouts; returns what Haplo got
local function layoutsFromElya(layouts)
	W.me = "Elya"
	party("Haplo", "Nyra")
	UIParent:SetSize(1000, 800)
	local db = { layouts = layouts }
	for _, set in pairs(layouts) do set.screen = { 1000, 800 } end
	login(db, standardTeam("Haplo"))
	HB.SendLayoutsToTeam()
	advance(60)
	return sends("Haplo")
end

test("layouts reach a team member, fitted to its window, with other point pairs and the corners too", function()
	local got = layoutsFromElya({
		main = { partyPos = { "TOP", "TOP", 50, -80 }, leadPos = { "CENTER", "CENTER", -100, 40 } },
		healer = { decursePos = { 100, 650 }, meterPos2 = { 50, 300 }, teamMiniW = 400 },
	})
	assert(#got > 0, "sent")
	asHaplo()
	deliver(got)
	assert(W.popup and W.popup.text:find("Elya sends layouts"), "asks first")
	assert(W.popup.text:find("Main view, tank, healer, damage"), "names them")
	clickPopup(1)
	local main, healer = HaploBoxDB.layouts.main, HaploBoxDB.layouts.healer
	eq(main.partyPos[1] .. main.partyPos[2], "TOPTOP", "points kept")
	eq(main.partyPos[3] .. "," .. main.partyPos[4], "50,-80", "a point's offset kept: its point moves with the screen")
	eq(main.leadPos[3] .. "," .. main.leadPos[4], "-100,40", "lead too")
	eq(healer.decursePos[1], 100, "decurse x: nearest the left edge, its distance to it")
	eq(healer.decursePos[2], 850, "decurse y: nearest the top, 150 under it as sent")
	eq(healer.meterPos2[1], 50, "meter x: left edge")
	eq(healer.meterPos2[2], 400, "meter y: nearest the middle, 100 under it as sent")
	eq(healer.teamMiniW, 400, "sizes stay")
	eq(HaploBoxDB.profiles, nil, "no profile came with them")
end)

test("undo of received layouts puts them back; a layout moved since stays and is named", function()
	local got = layoutsFromElya({ main = { decursePos = { 100, 650 } }, healer = { decursePos = { 10, 60 } } })
	asHaplo({ layouts = { main = { decursePos = { 300, 300 }, screen = { 2000, 1000 } },
		healer = { decursePos = { 40, 40 }, screen = { 2000, 1000 } } } })
	deliver(got)
	clickPopup(1)
	eq(HaploBoxDB.layouts.main.decursePos[2], 850, "taken")
	HaploBoxDB.layouts.healer.decursePos = { 5, 5 }   -- moved after Accept
	SlashCmdList.HAPLOBOX("layout undo")
	eq(HaploBoxDB.layouts.main.decursePos[1], 300, "the main window's layout is back")
	eq(HaploBoxDB.layouts.healer.decursePos[1], 5, "the moved one stays")
	eq(printedMatching("kept as changed since: healer"), 1, "named")
	eq(HaploBoxDB.layoutBackup, nil, "nothing left to undo")
end)

test("a field the layout does not keep, in an undo record, is no change: the frames it moved are undone", function()
	local got = layoutsFromElya({ main = { decursePos = { 100, 600 } } })
	asHaplo({ layouts = { main = { decursePos = { 200, 300 }, screen = { 2000, 1000 } } } })
	deliver(got)
	clickPopup(1)
	local e = HaploBoxDB.layoutBackup.layouts.main
	e.wrote = e.wrote:gsub("^HBL2:", "HBL2:notKept.x=n:0%%2E25;")
	assert(e.wrote:find("notKept"), "the extra field is in the record")
	HB.UndoReceivedLayouts()
	eq(HaploBoxDB.layouts.main.decursePos[1], 200, "the decurse bar is back")
	eq(printedMatching("kept as changed since"), 0, "nothing named as changed")
end)

test("a received layout refitted to another screen size still counts as unchanged for undo", function()
	local got = layoutsFromElya({ dps = { decursePos = { 100, 600 } } })
	asHaplo({ layouts = { dps = { decursePos = { 300, 300 }, screen = { 2000, 1000 } } } })
	deliver(got)
	clickPopup(1)
	UIParent:SetSize(1000, 500)
	HB.Profiles.SetPreviewLayout("dps")   -- used on another screen: fitted
	HB.Profiles.SetPreviewLayout(nil)
	eq(HaploBoxDB.layouts.dps.decursePos[1], 100, "fitted to the smaller screen")
	HB.UndoReceivedLayouts()
	eq(HaploBoxDB.layouts.dps.decursePos[1], 300, "a refit is not an edit: undone, in this screen's units")
	eq(HaploBoxDB.layoutBackup, nil, "undone whole")
end)

test("accepting layouts during a resize undoes the unfinished drag first", function()
	local got = layoutsFromElya({ main = { teamW = 310 } })
	asHaplo({ teamW = 250 })
	HB.Unlock.Open()
	local grip = HB.Test.UnlockMover("teamframe").grip
	W.cursorX, W.cursorY = 0, 0
	grip.scripts.OnMouseDown(grip)
	W.cursorX = 40
	grip.scripts.OnUpdate(grip)
	deliver(got)
	clickPopup(1)
	eq(HB.Unlock.IsActive(), false, "unlock mode closed")
	eq(HaploBoxDB.layouts.main.teamW, 310, "taken")
	HB.UndoReceivedLayouts()
	eq(HaploBoxDB.layouts.main.teamW, 250, "undo: the size before the drag")
end)

test("a big batch to two toons at the real sending pace arrives whole after more than a minute", function()
	W.me = "Elya"
	party("Haplo", "Nyra")
	UIParent:SetSize(1000, 800)
	local db = { profiles = {} }
	for i = 1, 40 do db.profiles["P" .. i] = { teamHotNames = ("Renew Rejuvenation Regrowth "):rep(6) .. i } end
	login(db, standardTeam("Haplo"))
	HB.SendProfilesToTeam()
	assert(HB.Test.ProfileTransfer(), "sent")
	local n = #HB.Test.ProfileTransfer().pieces
	assert(n * 2 > 70, "more than a minute of sending: " .. n)
	local t = 0
	while t < 400 and (#sends("Haplo") < n or #sends("Nyra") < n) do
		advance(1)
		t = t + 1
	end
	assert(t > 60, "took " .. t .. " s")
	eq(HB.Test.ProfileTransfer().members.Haplo, "sent", "Haplo")
	eq(HB.Test.ProfileTransfer().members.Nyra, "sent", "Nyra")
	local got = sends("Haplo")
	asHaplo()
	for _, m in ipairs(got) do
		addon("Elya", m, "WHISPER")
		advance(2)  -- slow, but never 60 s between pieces
	end
	assert(W.popup, "asks")
	eq(#HB.Test.ProfileOffer().batch.order, 40, "complete")
end)


test("an older profile named like a command word is named and left out; the rest go", function()
	W.me = "Elya"
	party("Haplo")
	UIParent:SetSize(1000, 800)
	login({ profiles = { send = { teamHotNames = "30" }, Healer = { teamHotNames = "31" } } }, standardTeam("Haplo"))
	HB.SendProfilesToTeam()
	advance(30)
	local said = false
	for _, l in ipairs(W.printed) do if tostring(l):find("send.*not sent") then said = true end end
	assert(said, "named")
	local got = sends("Haplo")
	asHaplo()
	deliver(got)
	assert(W.popup and W.popup.text:find("New: Healer"), "the rest arrive")
end)

test("one profile can be sent alone; Default never", function()
	W.me = "Elya"
	party("Haplo")
	UIParent:SetSize(1000, 800)
	login({ profiles = { Healer = { teamHotNames = "30" }, Lead = { teamHotNames = "31" } }, profileFor = { healer = "Healer", leader = "Lead" } }, standardTeam("Haplo"))
	HB.SendProfilesToTeam("Default")
	eq(HB.Test.ProfileTransfer(), nil, "Default not sent")
	SlashCmdList.HAPLOBOX("profile send healer")
	advance(30)
	local got = sends("Haplo")
	asHaplo()
	deliver(got)
	assert(W.popup.text:find("New: Healer"), "Healer")
	assert(not W.popup.text:find("Lead"), "only Healer, and only its role")
end)

test("HaploBox questions wait in line; Esc hides without an answer; the same id takes its place", function()
	login({}, standardTeam("Haplo"))
	local said = {}
	HB.UI.Ask({ id = "a", text = "first?", decline = function() said[#said + 1] = "a no" end,
		dismiss = function() said[#said + 1] = "a gone" end })
	HB.UI.Ask({ id = "b", text = "second?", accept = function(d) said[#said + 1] = "b " .. d end, data = "yes",
		dismiss = function(d) said[#said + 1] = "b dismissed " .. d end })
	eq(W.popup.text, "first?", "the first stays up")
	HB.UI.Ask({ id = "b", text = "second, newer?", accept = function(d) said[#said + 1] = "b " .. d end, data = "newer" })
	eq(said[1], "b dismissed yes", "the waiting b was replaced, and told")
	HB.UI.Ask({ id = "c", text = "third?" })
	HB.UI.HideAsk("c")
	local q = _G.HaploBoxQuestion
	q:Hide()  -- Esc on the first
	if q.scripts.OnHide then q.scripts.OnHide(q) end
	eq(said[2], "a gone", "Esc: no answer, dismissed")
	advance(0.1)
	eq(W.popup.text, "second, newer?", "then the next in line")
	clickPopup(1)
	eq(said[3], "b newer", "accepted with its data")
	advance(0.1)
	eq(W.popup, nil, "the hidden third never shows")
	HB.Test.Answer(true)
	eq(#said, 3, "nothing left to answer")
end)

test("a question hidden with its parent (a movie hides the interface) stays and keeps its buttons", function()
	login({}, standardTeam("Haplo"))
	local said = {}
	HB.UI.Ask({ id = "p", text = "take the profile?", accept = function() said[#said + 1] = "taken" end,
		dismiss = function() said[#said + 1] = "dropped" end })
	local q = _G.HaploBoxQuestion
	q.scripts.OnHide(q)   -- the game runs OnHide on a parent hide; the frame itself stays shown
	advance(0.1)
	eq(#said, 0, "not dropped")
	eq(W.popup and W.popup.text, "take the profile?", "still asked")
	clickPopup(1)
	eq(said[1], "taken", "the button still answers")
end)

test("a question can hold its first button a while; an older question's wait does not free a newer one", function()
	login({}, standardTeam("Haplo"))
	local said = {}
	HB.UI.Ask({ id = "w", text = "wait?", delay = 5, accept = function() said[#said + 1] = "first" end })
	advance(0.1)
	eq(_G.HaploBoxQuestion.yes:IsEnabled(), false, "it waits")
	clickPopup(1)
	eq(#said, 0, "too early: nothing")
	advance(3)
	HB.UI.Ask({ id = "w", text = "wait again?", delay = 5, accept = function() said[#said + 1] = "second" end })
	advance(2.5)
	eq(_G.HaploBoxQuestion.yes:IsEnabled(), false, "the first one's wait is over, the newer one still waits")
	clickPopup(1)
	eq(#said, 0, "still nothing")
	advance(3)
	eq(_G.HaploBoxQuestion.yes:IsEnabled(), true, "its own wait over")
	clickPopup(1)
	eq(said[1], "second", "accepted")
	HB.UI.Ask({ id = "x", text = "plain?" })
	advance(0.1)
	eq(_G.HaploBoxQuestion.yes:IsEnabled(), true, "a question without a wait can be answered at once")
end)

test("a money question asks gold, silver and copper and answers in copper; Enter accepts", function()
	login({}, standardTeam("Haplo"))
	local got = {}
	HB.UI.Ask({ id = "m", text = "how much?", money = true, data = "d", accept = function(d, copper) got[#got + 1] = d .. " " .. copper end })
	advance(0.1)
	local q = _G.HaploBoxQuestion
	eq(q.money:IsShown(), true, "the coin boxes show")
	q.coins[1]:SetText("2")
	q.coins[3]:SetText("7")
	clickPopup(1)
	eq(got[1], "d 20007", "2 gold and 7 copper, in copper")
	HB.UI.Ask({ id = "m", text = "again?", money = true, accept = function(_, copper) got[#got + 1] = copper end })
	advance(0.1)
	eq(q.coins[1]:GetText(), "", "the boxes start empty")
	q.coins[2]:SetText("5")
	q.coins[2].scripts.OnEnterPressed(q.coins[2])
	eq(got[2], 500, "Enter accepts")
	HB.UI.Ask({ id = "p", text = "plain?", accept = function(_, copper) got[#got + 1] = tostring(copper) end })
	advance(0.1)
	eq(q.money:IsShown(), false, "a plain question has no coin boxes")
	clickPopup(1)
	eq(got[3], "nil", "and no amount")
end)

-- types s into an edit box: its text, then its text-changed hooks, as the client
local function typeIn(box, s)
	box:SetText(s)
	for _, fn in ipairs(box.hooks and box.hooks.OnTextChanged or {}) do fn(box, true) end
end

test("a text question takes a line of text; Accept and Enter wait for some", function()
	login({}, standardTeam("Haplo"))
	local got = {}
	HB.UI.Ask({ id = "t", text = "who?", input = 12, data = "d", accept = function(d, text) got[#got + 1] = d .. " " .. text end })
	advance(0.1)
	local q = _G.HaploBoxQuestion
	eq(q.input:IsShown(), true, "the text box shows")
	eq(q.money:IsShown(), false, "without coin boxes")
	eq(q.yes:IsEnabled(), false, "Accept waits for text")
	q.input.scripts.OnEnterPressed(q.input)
	eq(#got, 0, "Enter on an empty box answers nothing")
	typeIn(q.input, "Ann")
	eq(q.yes:IsEnabled(), true, "some text: Accept")
	clickPopup(1)
	eq(got[1], "d Ann", "the text passed")
	HB.UI.Ask({ id = "t", text = "again?", input = 12, accept = function(_, text) got[#got + 1] = text end })
	advance(0.1)
	eq(q.input:GetText(), "", "the box starts empty")
	typeIn(q.input, "Bob")
	q.input.scripts.OnEnterPressed(q.input)
	eq(got[2], "Bob", "Enter accepts")
	HB.UI.Ask({ id = "p", text = "plain?", accept = function(_, v) got[#got + 1] = tostring(v) end })
	advance(0.1)
	eq(q.input:IsShown(), false, "a plain question has no text box")
	eq(q.yes:IsEnabled(), true, "and Accept at once")
	clickPopup(1)
	eq(got[3], "nil", "and no text")
end)

test("an answer shows the next question after its own callback, which may ask first", function()
	login({}, standardTeam("Haplo"))
	local said = {}
	HB.UI.Ask({ id = "a", text = "a?", accept = function()
		said[#said + 1] = "a yes"
		HB.UI.Ask({ id = "a2", text = "follow-up?" })
	end })
	HB.UI.Ask({ id = "b", text = "b?" })
	clickPopup(1)
	eq(W.popup.text, "follow-up?", "the callback's own question shows first")
	clickPopup(1)
	eq(W.popup.text, "b?", "then the one that waited")
end)

test("an offer closed with Esc does not come back after a fight; one that waited for combat does", function()
	local got = fromElya()
	asHaplo()
	deliver(got)
	local q = _G.HaploBoxQuestion
	q:Hide()
	q.scripts.OnHide(q)
	eq(HB.Test.ProfileOffer(), nil, "dropped")
	fire("PLAYER_REGEN_ENABLED")
	eq(W.popup, nil, "not back after a fight")
	local got2 = fromElya()
	asHaplo()
	W.combat = true
	deliver(got2)
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	assert(W.popup, "the waiting one shows")
end)

test("a long list is shortened in the popup and given whole in chat", function()
	asHaplo()
	local recs = {}
	for i = 1, 9 do recs[i] = "P,N" .. i .. ",HB1:teamHotNames=s:3" .. i end
	W.printed = {}
	deliver(crafted(9999999950, "HBP1,9!" .. table.concat(recs, "!")), "Elya")
	assert(W.popup.text:find("New: N1, N2, N3, N4, N5, N6 and 3 more"), W.popup.text)
	local whole = false
	for _, l in ipairs(W.printed) do if tostring(l):find("N9") then whole = true end end
	assert(whole, "all of it in chat")
	clickPopup(1)
	assert(HaploBoxDB.profiles.N9, "all taken")
end)

test("Accept clicked in combat changes nothing and the same offer comes back after combat", function()
	local got = fromElya()
	asHaplo()
	deliver(got)
	local o = HB.Test.ProfileOffer()
	W.combat = true
	clickPopup(1)
	eq(HaploBoxDB.profiles and HaploBoxDB.profiles.Healer, nil, "nothing in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	assert(W.popup, "back after combat")
	eq(HB.Test.ProfileOffer(), o, "the same offer")
	clickPopup(1)
	assert(HaploBoxDB.profiles.Healer, "taken")
end)

test("a layout copy keeps the decurse bar and meter positions; bad ones are dropped", function()
	login({}, standardTeam("Haplo"))
	local c = HB.Test.CleanLayout({ decursePos = { 10, 20 }, meterPos1 = { 1, 2 }, meterPos3 = { "x", 2 }, meterPos2 = 5 })
	eq(c.decursePos[1] .. "," .. c.decursePos[2], "10,20", "kept")
	eq(c.meterPos1[2], 2, "kept")
	eq(c.meterPos3, nil, "not numbers")
	eq(c.meterPos2, nil, "not a pair")
	eq(HB.Profiles.Clean({ decursePos = { 10, 20 } }).decursePos, nil, "a profile holds none")
end)

test("a profile offer waits behind another question and shows once it is answered", function()
	local got = fromElya()
	asHaplo()
	HB.UI.Ask({ id = "other", text = "other?" })
	deliver(got)
	eq(W.popup.text, "other?", "the shown question stays")
	clickPopup(2)
	assert(W.popup and W.popup.text:find("sends profiles"), "then the profile offer")
end)

test("Esc keeps the line: a question asked before the next frame waits behind the one already waiting", function()
	login({}, standardTeam("Haplo"))
	HB.UI.Ask({ id = "a", text = "a?" })
	HB.UI.Ask({ id = "b", text = "b?" })
	local q = _G.HaploBoxQuestion
	q:Hide()  -- Esc
	q.scripts.OnHide(q)
	HB.UI.Ask({ id = "c", text = "c?" })
	advance(0.1)
	eq(W.popup.text, "b?", "b first")
	clickPopup(1)
	eq(W.popup.text, "c?", "then c")
end)

test("a callback that hides and asks: its follow-up first, then the line; a failing callback still lets the next show", function()
	login({}, standardTeam("Haplo"))
	HB.UI.Ask({ id = "a", text = "a?", accept = function()
		HB.UI.HideAsk("x")
		HB.UI.Ask({ id = "f", text = "follow-up?" })
	end })
	HB.UI.Ask({ id = "b", text = "b?" })
	clickPopup(1)
	eq(W.popup.text, "follow-up?", "the follow-up first")
	clickPopup(1)
	eq(W.popup.text, "b?", "then b")
	HB.Test.Answer(true)
	HB.UI.Ask({ id = "boom", text = "boom?", accept = function() error("broken") end })
	HB.UI.Ask({ id = "next", text = "next?" })
	local ok, err = pcall(clickPopup, 1)
	eq(ok, false, "the error is raised")
	assert(tostring(err):find("broken"), tostring(err))
	eq(W.popup and W.popup.text, "next?", "the next still shows")
end)

test("a replaced question without data is still told", function()
	login({}, standardTeam("Haplo"))
	local told = 0
	HB.UI.Ask({ id = "a", text = "a?", dismiss = function() told = told + 1 end })
	HB.UI.Ask({ id = "a", text = "a again?" })
	eq(told, 1, "dismissed")
	local d = {}
	HB.UI.Ask({ id = "s", text = "s?", data = d, dismiss = function() told = told + 1 end })
	HB.UI.Ask({ id = "s", text = "s again?", data = d })
	eq(told, 1, "the same data object: not dismissed")
end)

test("a callback that asks, hides that, and asks again: its last question still goes first", function()
	login({}, standardTeam("Haplo"))
	local function cb()
		HB.UI.Ask({ id = "x", text = "x?" })
		HB.UI.HideAsk("x")
		HB.UI.Ask({ id = "y", text = "y?" })
	end
	HB.UI.Ask({ id = "a", text = "a?", accept = cb })
	HB.UI.Ask({ id = "b", text = "b?" })
	clickPopup(1)
	eq(W.popup.text, "y?", "y before the waiting b")
	clickPopup(1)
	eq(W.popup.text, "b?", "then b")
	clickPopup(1)
	HB.UI.Ask({ id = "a", text = "a?", accept = cb })
	clickPopup(1)
	eq(W.popup and W.popup.text, "y?", "with nothing waiting, y shows")
	clickPopup(1)
	eq(W.popup, nil, "nothing after")
end)

test("a profile offer and then a team offer in combat: neither shows until combat ends, then in the order they came", function()
	local got = fromElya()
	asHaplo()
	party("Elya", "Mallory")
	W.combat = true
	deliver(got)
	addon("Mallory", "M|Mallory|Mallory=tank;Haplo=none;Elya=none")
	eq(W.popup, nil, "nothing in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	assert(W.popup and W.popup.text:find("sends profiles"), "the profile offer first: " .. tostring(W.popup and W.popup.text))
	clickPopup(2)
	assert(W.popup and W.popup.text:find("Mallory wants to lead"), "then the team offer")
	clickPopup(1)
	eq(HB.Leader(), "Mallory", "the team offer answered is Mallory's")
end)

test("profiles and then layouts sent back to back both arrive, each with its own popup", function()
	W.me = "Elya"
	party("Haplo", "Nyra")
	UIParent:SetSize(1000, 800)
	local db = { profiles = { Healer = { teamHotNames = "30" } }, layouts = { main = { decursePos = { 100, 650 }, screen = { 1000, 800 } } } }
	for i = 1, 6 do db.profiles["P" .. i] = { teamHotNames = ("Renew Rejuvenation "):rep(9) .. i } end
	login(db, standardTeam("Haplo"))
	HB.SendProfilesToTeam()
	HB.SendLayoutsToTeam()
	eq(printedMatching("layouts go out once the profiles are sent"), 1, "the layouts wait for the profiles")
	advance(120)
	eq(HB.Test.ProfileTransfer().what, "layouts", "then went out")
	local got = sends("Haplo")
	asHaplo()
	deliver(got)
	assert(W.popup and W.popup.text:find("Elya sends profiles"), "the profiles ask first")
	clickPopup(1)
	assert(HaploBoxDB.profiles.Healer, "profiles taken")
	assert(W.popup and W.popup.text:find("Elya sends layouts"), "then the layouts ask")
	clickPopup(1)
	eq(HaploBoxDB.layouts.main.decursePos[2], 850, "layouts taken: 150 under the top, as sent")
end)

test("layouts in a format this build does not read are refused; nothing changes", function()
	asHaplo({ layouts = { main = { decursePos = { 300, 300 }, screen = { 2000, 1000 } } } })
	W.printed = {}
	deliver(crafted(9999999960, "HBL1,1!L,main,HBL1:decursePos.1=n:0.1;decursePos.2=n:0.5"), "Elya")
	eq(W.popup, nil, "no offer")
	eq(printedMatching("could not be read"), 1, "said")
	eq(HaploBoxDB.layouts.main.decursePos[1], 300, "unchanged")
end)

test("an unreadable undo record is dropped, nothing put back", function()
	asHaplo({ layouts = { main = { decursePos = { 300, 300 }, screen = { 2000, 1000 } } } })
	HB.db.layoutBackup = { from = "Elya", layouts = { main = { before = "not a layout", wrote = "not a layout" } } }
	W.printed = {}
	SlashCmdList.HAPLOBOX("layout undo")
	eq(printedMatching("no received layouts to undo"), 1, "said")
	eq(HB.db.layoutBackup, nil, "dropped")
	eq(HaploBoxDB.layouts.main.decursePos[1], 300, "the layout as it is")
end)

-- ---------------------------------------------------------------- the buff watch
local ODD = "list:a,b!c;d%e"   -- a list entry's key with every delimiter in it

-- off: a function giving the switches, called after login (members by HB.Norm)
local function watchFromHaplo(list, off)
	W.me = "Haplo"
	party("Elya", "Nyra")
	login({ teamWatchList = list }, standardTeam("Haplo"))
	HB.db.teamWatchOff = off and off()
	HB.SendWatchToTeam()
	advance(60)
	return sends("Elya")
end

local function asElya(list, off)
	W.me = "Elya"
	party("Haplo", "Nyra")
	login({ teamWatchList = list }, standardTeam("Haplo"))
	HB.db.teamWatchOff = off and off()
	W.printed = {}
end

test("the leader's buff watch reaches a follower after Accept: the list and every switch, delimiters and all", function()
	local got = watchFromHaplo("Arcane Intellect, 1459<40", function()
		return { [HB.Norm("Nyra")] = { [ODD] = true, ["list:arcane intellect"] = true }, [HB.Norm("Elya")] = { mark = true } }
	end)
	assert(#got > 0, "sent")
	asElya("Old", function() return { [HB.Norm("Haplo")] = { fort = true } } end)
	deliver(got, "Haplo")
	assert(W.popup and W.popup.text:find("Haplo sends buff watch"), "asks first")
	assert(W.popup.text:find("switches for 2 members"), "names what it replaces")
	eq(HB.db.teamWatchList, "Old", "nothing before Accept")
	clickPopup(1)
	eq(HB.db.teamWatchList, "Arcane Intellect, 1459<40", "the list")
	local off = HB.db.teamWatchOff
	eq(off[HB.Norm("Nyra")][ODD] and off[HB.Norm("Nyra")]["list:arcane intellect"] and off[HB.Norm("Elya")].mark, true, "every switch")
	eq(off[HB.Norm("Haplo")], nil, "the old switches replaced whole")
	eq(printedMatching("buff watch from .*Haplo.* taken"), 1, "said")
end)

test("an empty list and no switches clear the follower's", function()
	local got = watchFromHaplo("", nil)
	asElya("Old", function() return { [HB.Norm("Haplo")] = { fort = true } } end)
	deliver(got, "Haplo")
	clickPopup(1)
	eq(HB.db.teamWatchList, "", "no list")
	eq(next(HB.db.teamWatchOff), nil, "no switches")
end)

test("only the leader sends the buff watch, and only the leader's is taken, also at Accept", function()
	asElya("Mine", nil)
	HB.SendWatchToTeam()
	eq(printedMatching("only the team's leader sends the buff watch"), 1, "a follower does not send")
	eq(#sends(), 0, "nothing went")
	deliver(crafted(9999999950, "HBW1,1!W,Nyras"), "Nyra")
	eq(W.popup, nil, "not from a follower")
	deliver(crafted(9999999951, "HBW1,1!W,Haplos"), "Haplo")
	assert(W.popup, "from the leader it asks")
	HB.SetLeaderRaw("Nyra")
	clickPopup(1)
	eq(HB.db.teamWatchList, "Mine", "not taken: Haplo no longer leads")
	eq(printedMatching("not taken"), 1, "said")
end)

test("a malformed, incomplete or replayed buff watch changes nothing", function()
	asElya("Mine", function() return { [HB.Norm("Haplo")] = { fort = true } } end)
	local nyra = HB.Profiles.Escape(HB.Norm("Nyra"))
	for i, text in ipairs({
		"HBW1,3!W,x!O," .. nyra .. ",a",                            -- the count is wrong
		"HBW1,3!W,x!O," .. nyra .. ",a!O," .. nyra .. ",b",         -- a member twice
		"HBW1,2!W,x!O," .. nyra .. ",",                             -- an empty key
		"HBW1,2!W,x!O," .. nyra .. ",a,a",                          -- a key twice
		"HBW1,2!W,x!O," .. nyra,                                    -- a member without keys
		"HBW1,2!W,x!X," .. nyra .. ",a",                            -- a record of no kind
		"HBW1,1!W,%41",                                             -- an escape the sender never writes
	}) do
		deliver(crafted(9999999900 + i, text), "Haplo")
		eq(W.popup, nil, "refused: " .. text)
	end
	eq(printedMatching("could not be read"), 7, "each said")
	local pieces = HB.SplitText("G|9999999910", "HBW1,1!W," .. ("x"):rep(400), 64)
	addon("Haplo", "G|9999999910|1|" .. #pieces .. "|" .. pieces[1], "WHISPER")
	eq(W.popup, nil, "incomplete: no offer")
	deliver(crafted(9999999911, "HBW1,1!W,Theirs"), "Haplo")
	clickPopup(2)
	deliver(crafted(9999999911, "HBW1,1!W,Theirs"), "Haplo")
	eq(W.popup, nil, "the same batch again is not offered again")
	eq(HB.db.teamWatchList, "Mine", "the list unchanged")
	eq(HB.db.teamWatchOff[HB.Norm("Haplo")].fort, true, "the switches unchanged")
end)

test("undo puts back the list and switches; what changed since stays and is named", function()
	local got = watchFromHaplo("Theirs", function() return { [HB.Norm("Nyra")] = { a = true } } end)
	asElya("Mine", function() return { [HB.Norm("Haplo")] = { fort = true } } end)
	deliver(got, "Haplo")
	clickPopup(1)
	eq(HB.db.teamWatchList, "Theirs", "taken")
	HB.UndoReceivedWatch()
	eq(HB.db.teamWatchList, "Mine", "the list back")
	eq(HB.db.teamWatchOff[HB.Norm("Haplo")].fort and HB.db.teamWatchOff[HB.Norm("Nyra")] == nil, true, "the switches back")
	eq(printedMatching("received buff watch undone$"), 1, "said")
	deliver(crafted(9999999920, "HBW1,2!W,Theirs!O," .. HB.Profiles.Escape(HB.Norm("Nyra")) .. ",a"), "Haplo")
	clickPopup(1)
	HB.SetOption("teamWatchList", "Changed")
	HB.UndoReceivedWatch()
	eq(HB.db.teamWatchList, "Changed", "a list changed since stays")
	eq(HB.db.teamWatchOff[HB.Norm("Haplo")].fort, true, "the switches back")
	eq(printedMatching("kept as changed since: the list"), 1, "named")
	HB.UndoReceivedWatch()
	eq(printedMatching("no received buff watch to undo"), 1, "once only")
end)

test("undo after a profile switch puts the list back in the profile it went to, not in the one in use", function()
	asElya("Mine", nil)
	HaploBoxDB.profiles = { Other = { teamWatchList = "Other list" } }
	deliver(crafted(9999999930, "HBW1,1!W,Theirs"), "Haplo")
	clickPopup(1)
	HB.Profiles.Pick("Other")
	eq(HB.db.teamWatchList, "Other list", "the other profile's list")
	HB.UndoReceivedWatch()
	eq(HB.db.teamWatchList, "Other list", "the profile in use untouched")
	eq(printedMatching("received buff watch undone$"), 1, "nothing kept")
	HB.Profiles.Pick(nil)
	eq(HB.db.teamWatchList, "Mine", "Default has its list back")
end)

test("the undo record follows a renamed profile; a deleted one's list is never put into a new one of its name", function()
	asElya("Mine", nil)
	HaploBoxDB.profiles = { Other = { teamWatchList = "Other list" } }
	HB.Profiles.Pick("Other")
	deliver(crafted(9999999940, "HBW1,1!W,Theirs"), "Haplo")
	clickPopup(1)
	eq(HB.db.teamWatchList, "Theirs", "taken into Other")
	HB.Profiles.Rename("Other", "Renamed")
	HB.Profiles.Pick(nil)
	HB.UndoReceivedWatch()
	eq(HB.Profiles.Setting("Renamed", "teamWatchList"), "Other list", "put back under its new name")
	HB.Profiles.Pick("Renamed")
	deliver(crafted(9999999941, "HBW1,1!W,Theirs"), "Haplo")
	clickPopup(1)
	HB.Profiles.Pick(nil)
	HB.Profiles.Delete("Renamed")
	HB.Profiles.New("Renamed")
	HB.Profiles.SetSetting("Renamed", "teamWatchList", "Theirs")
	W.printed = {}
	HB.UndoReceivedWatch()
	eq(HB.Profiles.Setting("Renamed", "teamWatchList"), "Theirs", "a new profile of that name untouched")
	eq(printedMatching("kept as changed since: the list"), 1, "named")
end)

test("undo waits for the end of combat; the longest list key and a whole team's switches go, more do not", function()
	asElya("Mine", nil)
	deliver(crafted(9999999945, "HBW1,1!W,Theirs"), "Haplo")
	clickPopup(1)
	W.combat = true
	HB.UndoReceivedWatch()
	eq(printedMatching("not in combat"), 1, "not in combat")
	eq(HB.db.teamWatchList, "Theirs", "nothing undone")
	W.combat = false
	local long = "list:" .. ("a"):rep(HB.TEXT_MAX)
	local got = watchFromHaplo("", function() return { [HB.Norm("Nyra")] = { [long] = true } } end)
	asElya("Mine", nil)
	deliver(got, "Haplo")
	clickPopup(1)
	eq(HB.db.teamWatchOff[HB.Norm("Nyra")][long], true, "the longest key a list entry can have")
	watchFromHaplo("", function()
		local off = {}
		for i = 1, 41 do off["member" .. i] = { a = true } end
		return off
	end)
	eq(printedMatching("more members or switches than can be sent"), 1, "too many: said, not sent")
	eq(#sends("Elya"), 0, "nothing went")
end)

test("a waiting send that can no longer go is skipped and the next one goes", function()
	W.me = "Haplo"
	party("Elya", "Nyra")
	UIParent:SetSize(1000, 800)
	local db = { teamWatchList = "Watch", profiles = { Healer = { teamHotNames = "30" } },
		layouts = { main = { decursePos = { 100, 650 }, screen = { 1000, 800 } } } }
	for i = 1, 6 do db.profiles["P" .. i] = { teamHotNames = ("Renew Rejuvenation "):rep(9) .. i } end
	login(db, standardTeam("Haplo"))
	HB.SendProfilesToTeam()
	HB.SendWatchToTeam()
	HB.SendLayoutsToTeam()
	HB.SetLeaderRaw("Nyra")
	advance(200)
	eq(printedMatching("only the team's leader sends the buff watch"), 1, "the watch no longer goes: Haplo does not lead")
	eq(HB.Test.ProfileTransfer().what, "layouts", "the layouts after it went")
	eq(HB.Test.ProfileTransfer().members.Elya, "sent", "")
end)

test("three kinds sent back to back go one after another; a newer one of a waiting kind replaces it", function()
	W.me = "Haplo"
	party("Elya", "Nyra")
	UIParent:SetSize(1000, 800)
	local db = { teamWatchList = "Watch", profiles = { Healer = { teamHotNames = "30" } },
		layouts = { main = { decursePos = { 100, 650 }, screen = { 1000, 800 } } } }
	for i = 1, 6 do db.profiles["P" .. i] = { teamHotNames = ("Renew Rejuvenation "):rep(9) .. i } end
	login(db, standardTeam("Haplo"))
	HB.SendProfilesToTeam()
	HB.SendLayoutsToTeam()
	HB.SendWatchToTeam()
	HB.SendLayoutsToTeam()
	advance(200)
	local kinds = {}
	for _, line in ipairs(W.printed) do
		for _, kind in ipairs({ "profiles", "layouts", "buff watch" }) do
			if line:find("sending " .. kind, 1, true) then kinds[#kinds + 1] = kind end
		end
	end
	eq(table.concat(kinds, ";"), "profiles;buff watch;layouts", "each kind once, the layouts' newer send after the watch")
	local got = sends("Elya")
	asElya("Mine", nil)
	deliver(got, "Haplo")
	for _, kind in ipairs({ "profiles", "buff watch", "layouts" }) do
		assert(W.popup and W.popup.text:find("Haplo sends " .. kind), "asks for the " .. kind)
		clickPopup(1)
	end
	eq(HB.db.teamWatchList, "Watch", "the watch taken")
end)

test("undo puts back a larger saved switch set than a batch may carry; edits after Accept stay", function()
	asElya("Mine", function()
		local off = {}
		for i = 1, 45 do
			local keys = {}
			for k = 1, 70 do keys["key" .. k] = true end
			off["member" .. i] = keys
		end
		return off
	end)
	deliver(crafted(9999999960, "HBW1,1!W,Theirs"), "Haplo")
	clickPopup(1)
	eq(next(HB.db.teamWatchOff), nil, "replaced")
	HB.UndoReceivedWatch()
	eq(HB.db.teamWatchOff.member45 and HB.db.teamWatchOff.member45.key70, true, "every saved switch back")
	deliver(crafted(9999999961, "HBW1,1!W,Theirs"), "Haplo")
	clickPopup(1)
	HB.db.teamWatchOff[HB.Norm("Nyra")] = { mark = true }
	HB.UndoReceivedWatch()
	eq(HB.db.teamWatchOff[HB.Norm("Nyra")].mark, true, "a switch set after Accept stays")
	eq(HB.db.teamWatchList, "Mine", "the list back")
	eq(printedMatching("kept as changed since: the switches"), 1, "named")
end)

test("a profile removed by a received-profiles undo is not written by the buff watch undo once recreated", function()
	asElya("Mine", nil)
	HaploBoxDB.profiles = { Other = { teamWatchList = "Other list" } }
	HB.Profiles.Pick("Other")
	deliver(crafted(9999999970, "HBW1,1!W,Theirs"), "Haplo")
	clickPopup(1)
	HB.Profiles.Pick(nil)
	HB.Profiles.Put("Other", nil)
	HB.Profiles.New("Other")
	HB.Profiles.SetSetting("Other", "teamWatchList", "Theirs")
	HB.UndoReceivedWatch()
	eq(HB.Profiles.Setting("Other", "teamWatchList"), "Theirs", "untouched")
	eq(printedMatching("kept as changed since: the list"), 1, "named")
end)

test("a profile's own setting is written only to a profile not in use, with a value its check keeps", function()
	asElya("Mine", nil)
	HaploBoxDB.profiles = { Other = {} }
	eq(HB.Profiles.SetSetting("Other", "teamWatchList", "Fine"), true, "written")
	eq(HB.Profiles.Setting("Other", "teamWatchList"), "Fine", "read back")
	eq(HB.Profiles.SetSetting(HB.Profiles.Active(), "teamWatchList", "x"), false, "not the profile in use")
	eq(HB.Profiles.SetSetting("Missing", "teamWatchList", "x"), false, "no such profile")
	eq(HB.Profiles.SetSetting("Other", "teamWatchList", 5), false, "not of the setting's type")
	eq(HB.Profiles.SetSetting("Other", "teamWatchList", "a|b"), false, "not as its check keeps it")
	eq(HB.Profiles.SetSetting("Other", "enemiesPos", { 1, 2 }), false, "not a layout key")
	eq(HB.Profiles.SetSetting("Other", "teamWatchOff", {}), false, "not an account key")
end)
