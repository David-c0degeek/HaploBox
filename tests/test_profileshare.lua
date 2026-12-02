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
	eq(W.popup, nil, "the game hides the popup first")
	advance(0.1)
	assert(W.popup and W.popup.text:find("Replaces: Healer"), "then asks again with the new picture")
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
	advance(0.1)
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

test("undo brings back the layout share undo of a replaced profile", function()
	local backup = { teamW = { value = 222 } }
	asHaplo({ profiles = { Healer = { teamW = 250, uiBackup = backup } } })
	deliver(crafted(9999999970, "HBP1,1!P,Healer,HB1:teamW=n:310"), "Elya")
	clickPopup(1)
	eq(rawget(HaploBoxDB.profiles.Healer, "uiBackup"), nil, "the received one has none")
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Healer.uiBackup.teamW.value, 222, "back")
	asHaplo({ profiles = { Healer = { teamW = 250, uiBackup = backup } } })
	deliver(crafted(9999999971, "HBP1,1!P,Healer,HB1:teamW=n:310"), "Elya")
	clickPopup(1)
	HaploBoxDB.profiles.Healer.teamW = 330  -- a newer layout share, say
	HaploBoxDB.profiles.Healer.uiBackup = { teamW = { value = 310 } }
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Healer.uiBackup.teamW.value, 310, "a newer change is not overwritten")
	eq(HaploBoxDB.profiles.Healer.teamW, 330, "nor its values")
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
	assert(W.popup and W.popup.text:find("P40"), "complete")
end)

test("undo leaves a profile alone when a layout share came since, even with the same values", function()
	asHaplo({ profiles = { Healer = { teamW = 250 } } })
	deliver(crafted(9999999960, "HBP1,1!P,Healer,HB1:teamW=n:310"), "Elya")
	clickPopup(1)
	HaploBoxDB.profiles.Healer.uiBackup = { teamW = { value = 310 } }  -- a share that changed nothing visible
	HB.UndoReceivedProfiles()
	eq(HaploBoxDB.profiles.Healer.teamW, 310, "kept")
	eq(HaploBoxDB.profiles.Healer.uiBackup.teamW.value, 310, "its undo kept")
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
