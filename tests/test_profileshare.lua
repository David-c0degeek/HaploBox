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
	db.profiles = db.profiles or { Healer = { teamW = 300, partyPos = { "TOPLEFT", "BOTTOMLEFT", 100, 600 } } }
	db.profileFor = db.profileFor or { healer = "Healer" }
	login(db, standardTeam("Haplo"))
	HB.SendProfilesToTeam()
	advance(60)
	return sends("Haplo")
end

local function asHaplo(db)
	W.me = "Haplo"
	party("Elya", "Nyra")
	login(db or {}, standardTeam("Haplo"))
	UIParent:SetSize(2000, 1000)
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
	local got = fromElya({ teamW = 999 })
	assert(#got > 0, "sent to Haplo")
	eq(#sends("Nyra"), #got, "and to Nyra")
	eq(HB.ProfileTransfer().members.Haplo, "sent", "reported")
	asHaplo()
	deliver(got)
	assert(W.popup and W.popup.text:find("Elya sends profiles"), "asks first")
	assert(W.popup.text:find("New: Healer"), "names what is new")
	assert(W.popup.text:find("healer uses Healer"), "and the role")
	eq(HaploBoxDB.profiles and HaploBoxDB.profiles.Healer, nil, "nothing before Accept")
	clickPopup(1)
	local t = HaploBoxDB.profiles.Healer
	eq(t.teamW, 300, "the profile came")
	eq(t.partyPos[3], 200, "x scaled to this window")
	eq(t.partyPos[4], 750, "y scaled to this window")
	eq(HB.Profiles.For("healer"), "Healer", "the role assignment came")
	eq(HB.db.teamW, nil, "Default is never sent")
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
	HaploBoxDB.profiles.Healer.teamW = 250
	clickPopup(1)
	assert(W.popup and W.popup.text:find("Replaces: Healer"), "asks again with the new picture")
	eq(HaploBoxDB.profiles.Healer.teamW, 250, "nothing taken yet")
	clickPopup(1)
	eq(HaploBoxDB.profiles.Healer.teamW, 300, "taken")
	SlashCmdList.HAPLOBOX("profile undo")
	eq(HaploBoxDB.profiles.Healer.teamW, 250, "undo puts the old one back")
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
	deliver(crafted(9999999990, "HBP1,1!P,Lead,HB1:teamW=n:310"), "Elya")
	clickPopup(1)
	HaploBoxDB.profiles.Lead.teamW = 280
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Lead.teamW, 280, "edited since: kept")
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
	eq(HB.ProfileTransfer().members.Nyra, "left", "Nyra: left")
	eq(HB.ProfileTransfer().members.Haplo, "sent", "Haplo got all of it")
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
	local good = crafted(9999999991, "HBP1,1!P,Lead,HB1:teamHotNames=s:" .. ("a"):rep(190) .. "%20" .. ("b"):rep(190) .. ";teamW=n:310")
	assert(#good > 1, "more than one piece")
	local last = table.remove(good)
	deliver(good)
	advance(61)
	deliver({ last })
	eq(W.popup, nil, "the start expired")
	W.printed = {}
	deliver(crafted(9999999992, "HBP1,2!P,Lead,HB1:teamW=n:310"))
	eq(W.popup, nil, "wrong count")
	deliver(crafted(9999999993, "HBP1,2!P,Lead,HB1:teamW=n:310!R,boss,Lead"))
	eq(W.popup, nil, "unknown role")
	deliver(crafted(9999999994, "HBP1,1!P,Default,HB1:teamW=n:310"))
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
	asHaplo({ profiles = { Healer = { teamW = 250 } } })
	deliver(crafted(9999999980, "HBP1,2!P,healer,HB1:teamW=n:310!R,healer,healer"), "Elya")
	assert(W.popup.text:find("Replaces: Healer %(as healer%)"), "says which one")
	clickPopup(1)
	eq(HaploBoxDB.profiles.Healer.teamW, 310, "the one here replaced")
	eq(HaploBoxDB.profiles.healer, nil, "no second one")
	eq(HB.Profiles.For("healer"), "Healer", "the role names the one here")
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Healer.teamW, 250, "undo")
	deliver(crafted(9999999981, "HBP1,2!P,Lead,HB1:teamW=n:310!P,LEAD,HB1:teamW=n:320"), "Elya")
	eq(W.popup, nil, "both cases in one batch: refused")
end)

test("old saved data: the removed layout share's leftovers go at load; current share records stay", function()
	asHaplo({ shareNewest = { Elya = 5 }, shareLastId = 7, uiBackup = { teamW = { value = 1 } },
		profileShareNewest = { Elya = 9 }, profileShareLastId = 11,
		profiles = { Healer = { teamW = 250, uiBackup = { teamW = { value = 222 } } } } })
	eq(HaploBoxDB.shareNewest, nil, "old counters gone")
	eq(HaploBoxDB.shareLastId, nil, "old id gone")
	eq(rawget(HaploBoxDB, "uiBackup"), nil, "Default's old undo gone")
	eq(rawget(HaploBoxDB.profiles.Healer, "uiBackup"), nil, "a profile's old undo gone")
	eq(HaploBoxDB.profileShareNewest.Elya, 9, "current counters kept")
	eq(HaploBoxDB.profileShareLastId, 11, "current id kept")
	eq(HaploBoxDB.profiles.Healer.teamW, 250, "settings kept")
	deliver(crafted(9999999970, "HBP1,1!P,Healer,HB1:teamW=n:310"), "Elya")
	clickPopup(1)
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Healer.teamW, 250, "undo works without them")
	HB.Profiles.Start()   -- a second load
	eq(HaploBoxDB.profileShareLastId, 11, "nothing current touched the second time")
end)

test("undo follows a renamed received profile; a stale record under the new name is dropped", function()
	asHaplo({ profiles = { Healer = { teamW = 250 }, Spare = { teamW = 200 } }, profileFor = { healer = "Healer" } })
	deliver(crafted(9999999972, "HBP1,2!P,Healer,HB1:teamW=n:310!R,healer,Healer"), "Elya")
	clickPopup(1)
	HaploBoxDB.profileBackup.profiles.Renamed = { before = { teamW = 1 }, wrote = "stale" }
	eq(HB.Profiles.Rename("Healer", "Renamed"), "Renamed", "renamed")
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Renamed.teamW, 250, "its content before the share is back under the new name")
	eq(HaploBoxDB.profiles.Healer, nil, "no profile under the old name")
	eq(HaploBoxDB.profiles.Spare.teamW, 200, "others untouched")
	eq(HB.Profiles.For("healer"), "Renamed", "the role follows the rename")
end)

test("a stale role record naming the new name never moves a role on undo; the same name renames nothing", function()
	asHaplo({ profiles = { Healer = { teamW = 250 }, Spare = {} }, profileFor = { tank = "Spare" } })
	deliver(crafted(9999999976, "HBP1,1!P,Healer,HB1:teamW=n:310"), "Elya")
	clickPopup(1)
	HaploBoxDB.profileBackup.roles = { tank = { before = "Spare", wrote = "Gone" }, dps = { before = "Gone", wrote = "Healer" } }
	HB.Profiles.SetFor("dps", "Healer")
	eq(HB.Profiles.Rename("Healer", "Healer"), "Healer", "the same name")
	eq(HaploBoxDB.profiles.Healer.teamW, 310, "the profile is still there")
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

test("accepting a replacement of the active profile during a resize backs up the size before the drag", function()
	asHaplo({ profiles = { Healer = { teamW = 250 } } })
	HB.Profiles.Pick("Healer")
	HB.Unlock.Open()
	local grip = HB.Unlock.Mover("teamframe").grip
	W.cursorX, W.cursorY = 0, 0
	grip.scripts.OnMouseDown(grip)
	W.cursorX = 40
	grip.scripts.OnUpdate(grip)
	eq(HB.db.teamW, 290, "resizing")
	deliver(crafted(9999999977, "HBP1,1!P,Healer,HB1:teamW=n:310"), "Elya")
	clickPopup(1)
	eq(HaploBoxDB.profiles.Healer.teamW, 310, "taken")
	eq(HaploBoxDB.profileBackup.profiles.Healer.before.teamW, 250, "the backup holds the size before the drag")
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Healer.teamW, 250, "undo restores it")
end)

test("undo during a resize of the active received profile ignores the unfinished size", function()
	asHaplo({ profiles = { Healer = { teamW = 250 } } })
	HB.Profiles.Pick("Healer")
	deliver(crafted(9999999978, "HBP1,1!P,Healer,HB1:teamW=n:310"), "Elya")
	clickPopup(1)
	HB.Unlock.Open()
	local grip = HB.Unlock.Mover("teamframe").grip
	W.cursorX, W.cursorY = 0, 0
	grip.scripts.OnMouseDown(grip)
	W.cursorX = 40
	grip.scripts.OnUpdate(grip)
	eq(HB.db.teamW, 350, "resizing")
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Healer.teamW, 250, "undone: the drag did not count as an edit")
	eq(HB.Unlock.IsActive(), false, "unlock mode closed")
	-- a finished edit still counts
	deliver(crafted(9999999979, "HBP1,1!P,Healer,HB1:teamW=n:310"), "Elya")
	clickPopup(1)
	HB.Unlock.Open()
	W.cursorX, W.cursorY = 0, 0
	grip.scripts.OnMouseDown(grip)
	W.cursorX = 40
	grip.scripts.OnUpdate(grip)
	grip.scripts.OnMouseUp(grip)
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Healer.teamW, 350, "a finished resize is an edit: kept")
	HB.Unlock.Close()
end)

test("a renamed received profile edited since is kept by undo", function()
	asHaplo({ profiles = { Healer = { teamW = 250 } } })
	deliver(crafted(9999999973, "HBP1,1!P,Healer,HB1:teamW=n:310"), "Elya")
	clickPopup(1)
	HaploBoxDB.profiles.Healer.teamW = 330
	HB.Profiles.Rename("Healer", "Mine")
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Mine.teamW, 330, "the edit stays")
	eq(printedMatching("kept as changed since: Mine"), 1, "named")
end)

test("undo forgets a deleted received profile and never brings it back", function()
	asHaplo({ profiles = { Other = { teamW = 200 } } })
	deliver(crafted(9999999974, "HBP1,2!P,Lead,HB1:teamW=n:310!R,healer,Lead"), "Elya")
	clickPopup(1)
	eq(HB.Profiles.Delete("Lead"), "Lead", "deleted")
	eq(HaploBoxDB.profileBackup, nil, "nothing left to undo")
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Lead, nil, "not back")
	eq(HaploBoxDB.profiles.Other.teamW, 200, "others untouched")
end)

test("accepting a replacement of the active profile while unlock mode waits on a switch keeps things whole", function()
	asHaplo({ profiles = { Healer = { teamW = 250 }, Next = { teamW = 280 } }, profilePin = {} })
	HB.Profiles.Pick("Healer")
	HB.Profiles.Pick(nil)
	HB.Profiles.Pick("Healer")
	HB.Unlock.Open()
	HB.Profiles.SetFor("leader", "Next")
	HaploBoxDB.profilePin = {}   -- the pick goes: an automatic switch to Next waits
	HB.Profiles.Check()
	eq(HB.Profiles.WaitingFor(), "unlock", "waits for unlock mode")
	deliver(crafted(9999999975, "HBP1,1!P,Healer,HB1:teamW=n:310"), "Elya")
	clickPopup(1)
	eq(HaploBoxDB.profiles.Healer.teamW, 310, "the batch written whole")
	eq(HaploBoxDB.profileBackup.profiles.Healer.before.teamW, 250, "the backup holds the old content")
	eq(HB.Profiles.Active(), "Next", "then the waiting switch, once")
	eq(HB.Unlock.IsActive(), false, "unlock mode closed")
end)

test("positions with other point pairs land in the same place on another window", function()
	local got = fromElya({ profiles = { Healer = { partyScale = 0.5, partyPos = { "TOP", "TOP", 50, -80 }, leadPos = { "CENTER", "CENTER", -100, 40 } } } })
	asHaplo()
	deliver(got)
	clickPopup(1)
	local t = HaploBoxDB.profiles.Healer
	eq(t.partyPos[1] .. t.partyPos[2], "TOPTOP", "points kept")
	eq(t.partyPos[3], 100, "x: twice as wide here")
	eq(t.partyPos[4], -100, "y: 1000 / 800 as tall")
	eq(t.leadPos[3], -200, "lead x")
	eq(t.leadPos[4], 50, "lead y")
end)

test("a big batch to two toons at the real sending pace arrives whole after more than a minute", function()
	W.me = "Elya"
	party("Haplo", "Nyra")
	UIParent:SetSize(1000, 800)
	local db = { profiles = {} }
	for i = 1, 40 do db.profiles["P" .. i] = { teamHotNames = ("Renew Rejuvenation Regrowth "):rep(6) .. i } end
	login(db, standardTeam("Haplo"))
	HB.SendProfilesToTeam()
	assert(HB.ProfileTransfer(), "sent")
	local n = #HB.ProfileTransfer().pieces
	assert(n * 2 > 70, "more than a minute of sending: " .. n)
	local seen, t = {}, 0
	while t < 400 and (#sends("Haplo") < n or #sends("Nyra") < n) do
		advance(1)
		t = t + 1
	end
	assert(t > 60, "took " .. t .. " s")
	eq(HB.ProfileTransfer().members.Haplo, "sent", "Haplo")
	eq(HB.ProfileTransfer().members.Nyra, "sent", "Nyra")
	local got = sends("Haplo")
	asHaplo()
	for _, m in ipairs(got) do
		addon("Elya", m, "WHISPER")
		advance(2)  -- slow, but never 60 s between pieces
	end
	assert(W.popup, "asks")
	eq(#HB.ProfileOffer().batch.order, 40, "complete")
end)


test("an older profile named like a command word is named and left out; the rest go", function()
	W.me = "Elya"
	party("Haplo")
	UIParent:SetSize(1000, 800)
	login({ profiles = { send = { teamW = 300 }, Healer = { teamW = 310 } } }, standardTeam("Haplo"))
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
	login({ profiles = { Healer = { teamW = 300 }, Lead = { teamW = 310 } }, profileFor = { healer = "Healer", leader = "Lead" } }, standardTeam("Haplo"))
	HB.SendProfilesToTeam("Default")
	eq(HB.ProfileTransfer(), nil, "Default not sent")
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
	HB.UI.Answer(true)
	eq(#said, 3, "nothing left to answer")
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
	eq(HB.ProfileOffer(), nil, "dropped")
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
	for i = 1, 9 do recs[i] = "P,N" .. i .. ",HB1:teamW=n:30" .. i end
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
	local o = HB.ProfileOffer()
	W.combat = true
	clickPopup(1)
	eq(HaploBoxDB.profiles and HaploBoxDB.profiles.Healer, nil, "nothing in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	assert(W.popup, "back after combat")
	eq(HB.ProfileOffer(), o, "the same offer")
	clickPopup(1)
	assert(HaploBoxDB.profiles.Healer, "taken")
end)

test("the decurse bar and meter windows travel with a profile, scaled like the other positions", function()
	local got = fromElya({ profiles = { Healer = { decursePos = { 100, 600 }, meterPos2 = { 50, 300 } } } })
	asHaplo()
	deliver(got)
	clickPopup(1)
	local t = HaploBoxDB.profiles.Healer
	eq(t.decursePos[1], 200, "x scaled")
	eq(t.decursePos[2], 750, "y scaled")
	eq(t.meterPos2[1], 100, "meter x scaled")
	eq(t.meterPos2[2], 375, "meter y scaled")
end)

test("a profile copy keeps the decurse bar and meter positions; bad ones are dropped", function()
	login({}, standardTeam("Haplo"))
	local c = HB.Profiles.Clean({ decursePos = { 10, 20 }, meterPos1 = { 1, 2 }, meterPos3 = { "x", 2 }, meterPos2 = 5 })
	eq(c.decursePos[1] .. "," .. c.decursePos[2], "10,20", "kept")
	eq(c.meterPos1[2], 2, "kept")
	eq(c.meterPos3, nil, "not numbers")
	eq(c.meterPos2, nil, "not a pair")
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
	HB.UI.Answer(true)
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
