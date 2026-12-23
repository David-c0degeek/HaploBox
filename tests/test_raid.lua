-- The team frame in a raid: the whole raid on one secure group header, five to a column
-- in group order; Blizzard's raid frames step aside while it shows and come back.

local RENEW = { { button = 2, mods = "shift-", kind = "spell", value = "Renew" } }

-- n raid members raid1..n (raid1 is the leader), groups: unit -> group (else five a group)
local function raid(n, groups)
	W.raid = true
	W.units = {}
	W.raidGroup = groups
	for i = 1, n do W.units["raid" .. i] = i == 1 and "Haplo" or ("M" .. i) end
end

local function blizzard()
	CompactRaidFrameContainer = CreateFrame("Frame", "CompactRaidFrameContainer", UIParent)
	CompactRaidFrameContainer.protectedTree = true   -- the game's holds secure unit buttons
	CompactRaidFrameManager = CreateFrame("Frame", "CompactRaidFrameManager", UIParent)
	CompactRaidFrameContainer:RegisterEvent("GROUP_ROSTER_UPDATE")
end

local function setup(n, db, groups, binds)
	W.header = true
	HaploBoxCharDB = binds and { clickBindings = binds } or nil
	ClickCastFrames = nil
	blizzard()
	raid(n, groups)
	db = db or {}
	db.teamFrame = db.teamFrame or "show"
	login(db, standardTeam("Haplo"))
end

local function kids() return HaploBoxRaidHeader.kids end
local function shown()
	local out = {}
	for _, c in ipairs(kids()) do if c.shown ~= false and c.attrs.unit then out[#out + 1] = c end end
	return out
end

test("all 40 raid rows are made and set up before combat; a raid growing in combat makes none", function()
	setup(10)
	eq(#kids(), 40, "40 rows")
	for i, c in ipairs(kids()) do eq(c.attrs.type1, "target", "row " .. i .. " clickable") end
	eq(#shown(), 10, "ten members shown")
	W.combat = true
	W.headerMadeInCombat = nil
	raid(40)
	fire("GROUP_ROSTER_UPDATE")
	eq(W.headerMadeInCombat, nil, "no row made in combat")
	eq(#shown(), 40, "all forty bound by the game")
	W.combat = false
end)

test("the raid header packs five to a column in group order; the frame fits on a small screen", function()
	local width = UIParent.width
	UIParent.width = 1024
	setup(40)
	local h = HaploBoxRaidHeader
	eq(h.attrs.groupBy, "GROUP", "by group")
	eq(h.attrs.unitsPerColumn, 5, "five to a column")
	eq(h.attrs.maxColumns, 8, "eight columns")
	eq(h.attrs.showParty, false, "raid only")
	eq(HaploBoxPartyFrame.width, 8 * (90 + 3) - 3, "eight columns of raid tiles")
	eq(HaploBoxPartyFrame.height, 5 * (36 + 3) - 3, "five tiles down")
	eq(HaploBoxPartyFrame.width <= UIParent.width, true, "fits a 1024 wide screen")
	eq(HaploBoxRaidHeaderUnitButton1.nameText.shown ~= false, true, "names on raid tiles")
	UIParent.width = width
end)

test("a full raid larger than the screen at the frame's scale or a big tile size shrinks to fit", function()
	local width, height = UIParent.width, UIParent.height
	UIParent.width, UIParent.height = 1024, 768
	setup(40, { partyScale = 2 })
	local f = HaploBoxPartyFrame
	eq(f.width * f.scale <= 1024 + 0.001, true, "scale 2: fits 1024 wide")
	eq(f.height * f.scale <= 768 + 0.001, true, "and 768 high")
	eq(HB.Option("partyScale"), 2, "the saved scale stays")
	UIParent.width, UIParent.height = width, height
end)

test("a raid that fills up in combat already fits: room for all eight columns is kept", function()
	local width, height = UIParent.width, UIParent.height
	UIParent.width, UIParent.height = 1024, 768
	setup(10, { partyScale = 2, partyPos = { "TOPLEFT", "BOTTOMLEFT", 900, 700 } })
	local f = HaploBoxPartyFrame
	local s = f.scale
	eq((8 * 93 - 3) * s <= 1024 + 0.001, true, "eight columns fit at this scale")
	local left = f.point[4] * s   -- its own units to UIParent units
	eq(left + (8 * 93 - 3) * s <= 1024 + 0.5, true, "and from this place")
	W.combat = true
	raid(40)
	fire("GROUP_ROSTER_UPDATE")
	eq(f.scale, s, "nothing changes in combat")
	W.combat = false
	eq(HB.layout.partyPos[3], 900, "the saved place stays")
	UIParent.width, UIParent.height = width, height
end)

test("moved in unlock mode, then combat closes it and the raid fills: still on the screen", function()
	local width, height = UIParent.width, UIParent.height
	UIParent.width, UIParent.height = 1024, 768
	setup(10, { partyScale = 2 })
	local f = HaploBoxPartyFrame
	HB.Unlock.Open()
	HB.layout.partyPos = { "TOPLEFT", "BOTTOMLEFT", 600, 700 }
	HB.LayoutPartyFrame()
	W.combat = true
	HB.Unlock.Close()
	raid(40)
	fire("GROUP_ROSTER_UPDATE")
	eq((f.point[4] + 8 * 93 - 3) * f.scale <= 1024 + 0.5, true, "the full raid fits from the applied place")
	eq(HB.layout.partyPos[3], 600, "the saved corner stays")
	W.combat = false
	UIParent.width, UIParent.height = width, height
end)

test("a place saved in another anchor form keeps the raid on the screen too", function()
	local width, height = UIParent.width, UIParent.height
	UIParent.width, UIParent.height = 1024, 768
	setup(40, { partyScale = 2, partyPos = { "CENTER", "BOTTOMLEFT", 900, 400 } })
	local f = HaploBoxPartyFrame
	eq(f.point[1], "TOPLEFT", "moved in from the edge")
	eq((f.point[4] + 8 * 93 - 3) * f.scale <= 1024 + 0.5, true, "fits")
	UIParent.width, UIParent.height = width, height
end)

test("resizing raid tiles in unlock mode keeps the raid on the screen", function()
	local width, height = UIParent.width, UIParent.height
	UIParent.width, UIParent.height = 1024, 768
	setup(40, { partyScale = 2, partyPos = { "TOPLEFT", "BOTTOMLEFT", 20, 700 } })
	local f = HaploBoxPartyFrame
	HB.Unlock.Open()
	HB.Unlock.snap = false
	local g = HB.Test.UnlockMover("teamframe").grip
	W.cursorX, W.cursorY = 0, 0
	g.scripts.OnMouseDown(g)
	W.cursorX = 320
	g.scripts.OnUpdate(g)
	g.scripts.OnMouseUp(g)
	assert(HB.layout.teamRaidW > 90, "raid tiles resized")
	eq((8 * (HB.layout.teamRaidW + 3) - 3) * f.scale <= 1024 + 0.001, true, "the full raid still fits")
	eq(f.point[4] * f.scale + (8 * (HB.layout.teamRaidW + 3) - 3) * f.scale <= 1024 + 0.5, true, "from where it is")
	HB.Unlock.Close()
	UIParent.width, UIParent.height = width, height
end)

test("a big saved raid tile size at scale 1 shrinks to fit too", function()
	local width, height = UIParent.width, UIParent.height
	UIParent.width, UIParent.height = 1024, 768
	setup(40, { teamRaidW = 300, teamRaidH = 120 })
	local f = HaploBoxPartyFrame
	eq(f.width, 8 * (300 + 3) - 3, "the saved tile size")
	eq(f.width * f.scale <= 1024 + 0.001, true, "fits wide")
	eq(f.height * f.scale <= 768 + 0.001, true, "fits high")
	UIParent.width, UIParent.height = width, height
end)

test("a sparse raid: members in group order, columns by count across group borders", function()
	setup(8, nil, { raid1 = 1, raid2 = 1, raid3 = 3, raid4 = 3, raid5 = 3, raid6 = 3, raid7 = 3, raid8 = 8 })
	local units = {}
	for _, c in ipairs(shown()) do units[#units + 1] = c.attrs.unit end
	eq(table.concat(units, ","), "raid1,raid2,raid3,raid4,raid5,raid6,raid7,raid8", "group 1, then 3, then 8")
	eq(HaploBoxRaidHeaderUnitButton6.attrs.unit, "raid6", "the sixth starts the second column")
	eq(HaploBoxPartyFrame.width, 2 * (90 + 3) - 3, "two columns for eight")
	eq(HaploBoxPartyFrame.height, 5 * (36 + 3) - 3, "five down")
end)

test("a unit event reaches only the row bound to that unit", function()
	setup(20)
	W.health = { raid7 = 10 }
	fire("UNIT_HEALTH", "raid7")
	local hit = 0
	for _, c in ipairs(shown()) do
		if c.health.value == 10 then hit = hit + 1 eq(c.attrs.unit, "raid7", "raid7's row") end
	end
	eq(hit, 1, "one row")
end)

test("click-casting and the dispel colours reach all 40 raid rows", function()
	setup(40, nil, nil, RENEW)
	local listed = {}
	for _, r in ipairs(HB.AllPartyRows()) do listed[r] = true end
	for i, c in ipairs(kids()) do
		eq(c.attrs["shift-type2"] == "spell" and c.attrs["shift-spell2"] == "Renew", true, "row " .. i .. " bound")
		eq(listed[c], true, "row " .. i .. " listed for row decorations")
		eq(c.dispelCue ~= nil, true, "row " .. i .. " has its dispel colour")
	end
end)

test("raid rows are tiles: no info strip, no buff line", function()
	setup(5, { teamFrameView = "main" })
	local r = HaploBoxRaidHeaderUnitButton1
	eq(r.rested.shown, false, "no XP strip")
	eq(r.box.shown, false, "no status box")
	fire("UNIT_AURA", "raid1")
	eq(#r.buffs, 0, "no buff line")
end)

test("raid frames off: the team's rows as before", function()
	setup(10, { teamRaid = false })
	eq(HaploBoxRaidHeader, nil, "no raid header")
	eq(HaploBoxPartyRow1 and HaploBoxPartyRow1.shown, true, "direct team rows")
end)

test("leaving the raid gives the party layout back", function()
	setup(10)
	W.raid = false
	party("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(0)   -- the layout runs on the next frame
	eq(HaploBoxRaidHeader.shown, false, "raid header hidden")
	eq(HB.Test.TeamHeaderActive(), true, "party header back")
	eq(HaploBoxPartyFrame.width ~= 2 * (90 + 3) - 3, true, "party size, not raid columns")
end)

test("Blizzard's raid frames step aside in the raid layout and come back without a reload", function()
	setup(10)
	local box = CompactRaidFrameContainer
	eq(box:GetParent() ~= UIParent, true, "parked")
	eq(CompactRaidFrameManager:GetParent(), UIParent, "the raid manager stays")
	HB.SetOption("teamRaid", false)
	eq(box:GetParent(), UIParent, "raid frames off: back")
	eq(box.allEventsOff, nil, "its events kept")
	HB.SetOption("teamRaid", true)
	eq(box:GetParent() ~= UIParent, true, "parked again")
	HB.SetOption("teamHideBlizzard", false)
	eq(box:GetParent(), UIParent, "hide setting off: back")
end)

test("team frame hidden in a raid: Blizzard's raid frames come back, and unlock mode does not park them again", function()
	setup(10)
	HB.SetOption("teamFrame", "hide")
	eq(CompactRaidFrameContainer:GetParent(), UIParent, "hidden: back")
	HB.Unlock.Open()
	eq(HaploBoxPartyFrame.shown, true, "the frame shows for placing")
	eq(CompactRaidFrameContainer:GetParent(), UIParent, "the raid frames stay")
	HB.Unlock.Close()
end)

test("in combat a change waits; one that flips back before combat ends leaves it parked", function()
	setup(10)
	local box = CompactRaidFrameContainer
	W.combat = true
	HB.SetOption("teamRaid", false)
	eq(box:GetParent() ~= UIParent, true, "still parked in combat")
	HB.SetOption("teamRaid", true)
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(box:GetParent() ~= UIParent, true, "wanted again: stays parked")
	W.combat = true
	HB.SetOption("teamRaid", false)
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(box:GetParent(), UIParent, "after combat: back")
end)

test("while Edit Mode is open nothing moves; on leaving it the raid frames park", function()
	EditModeManagerFrame = { active = true, IsEditModeActive = function(self) return self.active end }
	EditModeManagerFrame.ExitEditMode = function(self) self.active = false end
	setup(10)
	eq(CompactRaidFrameContainer:GetParent(), UIParent, "not while Edit Mode is open")
	EditModeManagerFrame:ExitEditMode()
	eq(CompactRaidFrameContainer:GetParent() ~= UIParent, true, "parked once it closes")
	EditModeManagerFrame = nil
end)

test("a team member's raid tile carries no follow warning", function()
	setup(5, { teamFrameView = "mini" })
	W.units.raid2 = "Elya"
	fire("GROUP_ROSTER_UPDATE")
	HB.followState.elya = "X"
	HB.OnFollowStateChanged()
	local elya
	for _, c in ipairs(shown()) do if c.name == "Elya" then elya = c end end
	assert(elya, "Elya has a raid tile")
	eq(elya.followMark:IsShown() or elya.followMark.icon:IsShown(), false, "the raid's tiles are not the team's tile views")
	HB.followState.elya = nil
end)

-- ---------------------------------------------------------------- the sample raid
-- a team of three in a party, no raid
local function teamSetup(db)
	W.header = true
	W.raid = nil
	blizzard()
	party("Elya", "Nyra")
	db = db or {}
	db.teamFrame = db.teamFrame or "show"
	login(db, standardTeam("Haplo"))
end

-- what a sample must leave alone on the team frame
local function placeOf(f)
	return table.concat({ f.scale or 1, f.width, f.height, f.point[1], f.point[4], f.point[5] }, " ")
end

test("the sample raid: only in unlock mode with its switch on; ten plain tiles; nothing left after", function()
	teamSetup()
	local f = HaploBoxPartyFrame
	local before = placeOf(f)
	eq(HB.db.teamRaidSample, false, "off by default")
	HB.Unlock.Open()
	eq(HaploBoxRaidSample, nil, "switched off: nothing made")
	HB.Unlock.Close()
	HB.SetOption("teamRaidSample", true)
	eq(HaploBoxRaidSample, nil, "outside unlock mode: nothing made")
	HB.Unlock.Open()
	local s = HaploBoxRaidSample
	eq(s:IsShown(), true, "shown in unlock mode")
	eq(f.alpha, 0, "the team's rows are out of sight under it")
	eq(#s.tiles, 10, "ten tiles")
	local names, dead, offline, colours = {}, 0, 0, {}
	for i, t in ipairs(s.tiles) do
		eq(t.protected or t.protectedTree or false, false, "tile " .. i .. " is no secure frame")
		eq(t.attrs and t.attrs.unit, nil, "and has no unit")
		eq(t.unit == nil and t.name == nil, true, "nor a member's name")
		names[#names + 1] = t.nameText.text
		if t.pctText.text == HB.Kit.DEAD then dead = dead + 1 eq(t.health.value, 0, "a dead one's bar is empty") end
		if t.pctText.text == HB.Kit.OFFLINE then offline = offline + 1 end
		colours[table.concat(t.health.barColor or {}, ",")] = true
		eq(t.width, HB.layout.teamRaidW or 90, "the raid tile's width")
		eq(t.nameText:IsShown(), true, "named, as raid tiles are")
		eq(t.followMark:IsShown() or t.followMark.icon:IsShown(), false, "no follow warning on a sample tile")
	end
	eq(dead .. " " .. offline, "1 1", "one dead, one offline")
	-- health as real raid tiles write it: what is missing by default
	eq(s.tiles[1].pctText.text .. "|" .. s.tiles[2].pctText.text .. "|" .. s.tiles[7].pctText.text, "|-800|-1600", "full: nothing; hurt: what is missing")
	eq(s.tiles[2].health.value .. " of " .. s.tiles[2].health.max, "3200 of 4000", "the bar to match")
	local shield = s.shield
	eq(shield:IsShown() and shield.mouse, true, "a plain frame takes the mouse over the team frame's own place")
	eq(shield.allPoints == f, true, "wherever the sample is moved to")
	eq(shield.protected or shield.protectedTree or false, false, "and it is not protected")
	HB.SetOption("teamMiniDeficit", false)
	eq(s.tiles[1].pctText.text .. "|" .. s.tiles[2].pctText.text .. "|" .. s.tiles[7].pctText.text, "100%|80%|60%", "as a percent when that is the setting, at once")
	eq(s.tiles[9].pctText.text, HB.Kit.DEAD, "the dead one stays dead")
	HB.SetOption("teamMiniDeficit", true)
	HB.SetOption("teamRaidSample", false)
	eq(s:IsShown() or shield:IsShown(), false, "switched off in unlock mode: gone at once")
	eq(f.alpha, 1, "and the team's rows are in sight")
	HB.SetOption("teamRaidSample", true)
	eq(s:IsShown() and shield:IsShown() and f.alpha, 0, "switched on again: back")
	local kinds = 0
	for _ in pairs(colours) do kinds = kinds + 1 end
	eq(kinds, 3, "class colours: the two classes this test client colours, the health colour for the rest")
	local all = table.concat(names, " ")
	assert(all:find("Tank") and all:find("Healer") and all:find("Mage"), "roles in the names: " .. all)
	eq(s.width .. " " .. s.height, (2 * 93 - 3) .. " " .. (5 * 39 - 3), "two columns of five")
	eq(HaploBoxRaidHeader, nil, "no raid header made for it")
	eq(s.protectedTree or false, false, "the sample frame is not protected")
	eq(placeOf(f), before, "the team frame's scale, size and place untouched")
	HB.Unlock.Close()
	eq(s:IsShown() or shield:IsShown(), false, "closed: gone, the shield too")
	eq(f.alpha, 1, "the team's rows are back")
	eq(placeOf(f), before, "as they were")
	local shownKids = 0
	for _, c in ipairs(HaploBoxHeader.kids) do if c.shown ~= false and c.attrs.unit then shownKids = shownKids + 1 end end
	eq(shownKids, 3, "three team rows shown")
end)

test("the sample raid is never shown in a raid", function()
	setup(10, { teamRaidSample = true })
	HB.Unlock.Open()
	eq(HaploBoxRaidSample == nil or not HaploBoxRaidSample:IsShown(), true, "the real raid frames instead")
	eq(HaploBoxPartyFrame.alpha or 1, 1, "in sight")
	HB.Unlock.Close()
end)

test("resizing with the sample up changes the raid tile size only, on the sample only", function()
	teamSetup({ teamRaidSample = true })
	local f = HaploBoxPartyFrame
	local before = placeOf(f)
	HB.Unlock.Open()
	HB.Unlock.snap = false
	local s = HaploBoxRaidSample
	local g = HB.Test.UnlockMover("teamframe").grip
	W.cursorX, W.cursorY = 0, 0
	g.scripts.OnMouseDown(g)
	W.cursorX = 40
	g.scripts.OnUpdate(g)
	g.scripts.OnMouseUp(g)
	eq(HB.layout.teamRaidW, 110, "two columns: each tile takes half the drag")
	eq(HB.layout.teamW == nil and HB.layout.teamMiniW == nil and HB.layout.teamSimpleW == nil, true, "the team's own sizes untouched")
	eq(s.width, 2 * 113 - 3, "the sample grew")
	eq(s.tiles[1].width, 110, "its tiles too")
	eq(placeOf(f), before, "the team frame did not")
	HB.Unlock.Close()
	eq(placeOf(f), before, "nor after closing")
end)

test("combat with the sample up: it goes at once and the team frame is as it was, with nothing protected touched", function()
	local width, height = UIParent.width, UIParent.height
	UIParent.width, UIParent.height = 1024, 768
	teamSetup({ teamRaidSample = true, partyScale = 2, teamRaidW = 300, teamRaidH = 120,
		partyPos = { "TOPLEFT", "BOTTOMLEFT", 900, 700 } })
	local f = HaploBoxPartyFrame
	local before = placeOf(f)
	HB.Unlock.Open()
	local s = HaploBoxRaidSample
	eq(s:IsShown(), true, "the sample is up")
	assert(s.scale < 2, "the sample shrinks as the full raid would: " .. tostring(s.scale))
	eq((8 * 303 - 3) * s.scale <= 1024 + 0.001, true, "to fit the full raid's width")
	eq((s.point[4] + 8 * 303 - 3) * s.scale <= 1024 + 0.5, true, "and moved in from the edge")
	eq(placeOf(f), before, "the team frame keeps its scale and place")
	W.combat = true   -- the lockdown is already on when the event arrives
	fire("PLAYER_REGEN_DISABLED")
	eq(HB.Unlock.IsActive(), false, "unlock mode closed")
	eq(s:IsShown() or s.shield:IsShown(), false, "the sample and its shield are gone")
	eq(f.alpha, 1, "the team's rows are in sight")
	eq(placeOf(f), before, "at their own scale and place")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(placeOf(f), before, "after combat too")
	eq(s:IsShown(), false, "and no sample")
	UIParent.width, UIParent.height = width, height
end)

test("an error while the sample is sized is not swallowed and leaves the team rows painting as team rows", function()
	teamSetup({ teamRaidSample = true })
	HB.Unlock.Open()
	HB.Unlock.Close()
	local s = HaploBoxRaidSample
	local row = HaploBoxHeader.kids[1]
	local colour = table.concat(row.health.barColor, ",")
	s.tiles[3].ClearAllPoints = function() error("no") end
	eq(pcall(HB.LayoutPartyFrame), true, "outside unlock mode the sample is not sized")
	local ok = pcall(HB.Unlock.Open)
	eq(ok, false, "the error comes out")
	s.tiles[3].ClearAllPoints = nil
	fire("UNIT_CONNECTION", row.unit)
	eq(table.concat(row.health.barColor, ","), colour, "the raid layout's state was put back: a team row, not a tile")
	HB.Unlock.Close()
	eq(s:IsShown(), false, "closed: no sample")
	eq(HaploBoxPartyFrame.alpha or 1, 1, "the team frame in sight")
end)
