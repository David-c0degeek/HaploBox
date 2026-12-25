-- Team frame: stale rows after a roster change in combat, the name-update filter and the
-- unit-event error channel.

local function row(i) return _G["HaploBoxPartyRow" .. i] end
local function rowOf(name) for _, r in ipairs(HB.ShownRows()) do if r.name == name then return r end end end

test("a roster change in combat marks moved rows stale until combat ends", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	eq(row(2).name, "Elya", "row 2")
	eq(row(2).attrs.unit, "party1", "row 2 unit")
	W.combat = true
	W.units = { party1 = "Nyra" }  -- Elya left: party1 is now Nyra
	fire("GROUP_ROSTER_UPDATE")
	eq(row(2).stale, true, "Elya's row is stale")
	eq(row(1).stale, nil, "the player's row is fine")
	-- periodic refreshes and unit events must not repaint it
	fire("UNIT_HEALTH", "party1")
	HB.Test.RefreshPartyFrame()
	HB.Test.PartyStatsChanged("elya")
	HB.OnFollowStateChanged()
	eq(row(2).alpha, 0.35, "still dim")
	eq(row(2).nameText.text, HB.Style.DimText("?"), "still ?")
	eq(row(2).attrs.unit, "party1", "secure binding untouched in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(row(2).stale, nil, "cleared after combat")
	eq(HaploBoxAwayRow1.name, "Elya", "Elya shows on a plain AWAY row")
	eq(HaploBoxAwayRow1.unit, nil, "with nothing to click")
	eq(row(2).name, "Nyra", "the secure rows close up: Nyra's row")
	eq(row(2).attrs.unit, "party1", "rebound to party1 after combat")
	eq(row(3):IsShown(), false, "the spare secure row is hidden")
	eq(row(3).attrs.unit, nil, "and unbound")
end)

test("each part of a row has its own switch; without the follow box rows and frame are narrower", function()
	W.partyLeader = "Elya"
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	local r = row(2)
	local wide, frameW = r.width, HaploBoxPartyFrame.width
	eq(r.box.shown, true, "follow box")
	HB.SetOption("teamShowFollow", false)
	eq(r.box.shown, false, "follow box off")
	eq(wide - r.width, 59, "row narrower by the box and its gap")
	eq(frameW - HaploBoxPartyFrame.width, 59, "and the frame")
	for key, part in pairs({ teamShowFocus = "focusText", teamShowPower = "power" }) do
		HB.SetOption(key, false)
		eq(r[part].shown, false, key)
		HB.SetOption(key, true)
		eq(r[part].shown, true, key .. " back")
	end
	eq(r.pctText.text ~= "", true, "health percent")
	HB.SetOption("teamShowHealthText", false)
	eq(r.pctText.text, "", "no health percent")
	HB.SetOption("teamShowHealthText", true)
	eq(r.pctText.text ~= "", true, "health percent back")
	eq(r.partyLead.shown, true, "the game's party leader crown")
	HB.SetOption("teamShowPartyLead", false)
	eq(r.partyLead.shown, false, "crown off")
	W.combat = true
	HB.SetOption("teamShowFollow", true)
	eq(r.width, wide - 59, "the secure row keeps its size in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(r.width, wide, "full width after combat")
	eq(r.box.shown, true, "follow box back")
end)

test("a tile view marks a member who is paused or not following, only with the follow box on", function()
	W.groupRoles = { Nyra = "HEALER" }
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	local function mark(name)
		local m = rowOf(name).followMark
		eq(m.icon:IsShown(), m:IsShown(), name .. ": the glyph shows with its square")
		return m:IsShown() and (m.icon.texture or ""):match("([%w-]+)$") or nil
	end
	local function follow(elya, nyra)
		HB.followState.elya, HB.followTarget.elya = elya, elya and "Nyra" or nil
		HB.followState.nyra, HB.followTarget.nyra = nyra, nyra and "Haplo" or nil
		HB.OnFollowStateChanged()
	end
	for view, away in pairs({ mini = -3, simple = -18 }) do
		HB.SetOption("teamFrameView", view)
		follow("S", "S")
		eq(mark("Elya"), nil, view .. ": following, no mark")
		eq(mark("Haplo"), nil, view .. ": the leader, no mark")
		follow("S", "X")
		local elya = rowOf("Elya")
		eq(mark("Elya"), "pause", view .. ": the healer it follows stopped")
		eq(mark("Nyra"), "link-broken", view .. ": not following")
		local box, m = elya.box.bg.color, elya.followMark
		eq(table.concat({ m.color[1], m.color[2], m.color[3] }, " "), table.concat({ box[1], box[2], box[3] }, " "), view .. ": the follow box's colour")
		eq(m.color[4], nil, view .. ": solid, so the glyph reads on any bar colour")
		eq(m.point[1] .. " " .. m.point[3] .. " " .. m.point[4], "RIGHT LEFT " .. away, view .. ": left of the health text")
		eq(m.point[2] == elya.pctText, true, view .. ": anchored to the health text")
		HB.SetOption("teamShowFollow", false)
		eq(mark("Elya") or mark("Nyra"), nil, view .. ": follow box off, no mark")
		HB.SetOption("teamShowFollow", true)
		eq(mark("Elya"), "pause", view .. ": back with the setting")
		follow(nil, nil)
		eq(mark("Elya") or mark("Nyra"), nil, view .. ": unknown is no warning")
	end
	follow("S", "X")
	HB.SetOption("teamFrameView", "main")
	eq(mark("Elya") or mark("Nyra"), nil, "the main view has the follow box itself")
	follow(nil, nil)
end)

test("no follow warning on an away row or a stale row", function()
	party("Nyra")
	login({ teamFrameView = "mini" }, standardTeam("Haplo"))
	HB.followState.elya, HB.followState.nyra = "X", "X"
	HB.OnFollowStateChanged()
	eq(HaploBoxAwayRow1.name, "Elya", "Elya is away")
	eq(HaploBoxAwayRow1.followMark:IsShown(), false, "away: nothing known, no mark")
	eq(row(2).followMark:IsShown(), true, "Nyra, here and not following: marked")
	W.combat = true
	W.units = { party1 = "Elya" }
	fire("GROUP_ROSTER_UPDATE")
	eq(row(2).stale, true, "the row's unit is someone else now")
	eq(row(2).followMark:IsShown(), false, "stale: no mark")
	HB.followState.elya, HB.followState.nyra = nil, nil
end)

test("the counts keep their line under the bars when bags, gold and buffs are off", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	local r = row(2)
	HB.SetOption("teamShowGold", false)
	HB.SetOption("teamShowBuffs", false)
	local withLine = r.height   -- the line with the bag slots alone
	HB.SetOption("teamShowBags", false)
	eq(r.bagText.shown, true, "ammo still on: the count text shows")
	eq(r.height, withLine, "and keeps its line")
	HB.SetOption("teamShowAmmo", false)
	HB.SetOption("teamShowSupplies", false)
	eq(r.bagText.shown, true, "soul shards alone keep it")
	eq(r.height, withLine, "and its line")
	HB.SetOption("teamShowShards", false)
	HB.SetOption("teamShowSupplies", true)
	eq(r.bagText.shown and r.height == withLine, HB.GetModule("supplies").enabled and true or false,
		"supplies alone keep the line while that part runs")
	HB.SetOption("teamShowSupplies", false)
	eq(r.bagText.shown, false, "all off: no count text")
	eq(r.height < withLine, true, "and no line")
end)

test("UNIT_NAME_UPDATE relays out only for group units", function()
	party("Elya")
	login({}, standardTeam("Haplo"))
	local n = 0
	HB.LayoutPartyFrame = function() n = n + 1 end
	fire("UNIT_NAME_UPDATE", "nameplate3")
	fire("UNIT_NAME_UPDATE", "target")
	advance(0)
	eq(n, 0, "ignored")
	fire("UNIT_NAME_UPDATE", "party1")
	advance(0)
	eq(n, 1, "a group unit lays the frame out")
	fire("UNIT_NAME_UPDATE", "raid12")
	advance(0)
	fire("UNIT_NAME_UPDATE", "player")
	advance(0)
	eq(n, 3, "each group unit, one frame apart")
end)

test("a burst of roster events in one frame lays the frame out once, on the next frame", function()
	party("Elya")
	login({}, standardTeam("Haplo"))
	local n = 0
	HB.LayoutPartyFrame = function() n = n + 1 end
	party("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	fire("GROUP_ROSTER_UPDATE")
	fire("PLAYER_ENTERING_WORLD")
	fire("UNIT_NAME_UPDATE", "party2")
	eq(n, 0, "nothing yet in this frame")
	advance(0)
	eq(n, 1, "once on the next frame")
	advance(1)
	eq(n, 1, "and not again")
end)

test("plain rows: a member who moved to another unit shows stale until the next frame's layout", function()
	W.header = false
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	eq(rowOf("Elya").unit, "party1", "Elya on party1")
	party("Nyra", "Elya")
	fire("GROUP_ROSTER_UPDATE")
	eq(rowOf("Elya").stale, true, "party1 is Nyra now: Elya's row stale at once, no unit update paints it")
	advance(0)
	eq(rowOf("Elya").unit, "party2", "laid out: Elya on party2")
	eq(rowOf("Elya").stale, nil, "and no longer stale")
end)

test("a roster burst in combat lays the frame out once after combat", function()
	party("Elya")
	login({}, standardTeam("Haplo"))
	W.combat = true
	party("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	fire("GROUP_ROSTER_UPDATE")
	advance(0)
	local n, real = 0, HB.LayoutPartyFrame
	HB.LayoutPartyFrame = function(...) n = n + 1 return real(...) end
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(0)
	eq(n, 1, "one layout after combat")
	HB.LayoutPartyFrame = real
end)

test("unit-event errors reach the game's error handler", function()
	party("Elya")
	login({}, standardTeam("Haplo"))
	UnitPowerType = function() error("boom") end
	fire("UNIT_POWER_UPDATE", "party1")
	eq(#W.reported, 1, "reported once")
	assert(W.reported[1]:find("boom"), W.reported[1])
	W.reported = {}
end)

test("a row whose unit name cannot be read shows no name, also when the team names share a first word", function()
	W.me = "Sir Haplo"
	party("Sir Elya", "Sir Nyra")
	login({}, { leader = "Sir Haplo", order = { "Sir Haplo", "Sir Elya", "Sir Nyra" },
		roles = { ["Sir Haplo"] = "tank", ["Sir Elya"] = "healer", ["Sir Nyra"] = "dps" } })
	eq(HB.TeamDisplayName("Sir Elya"), "Elya", "the shared word is hidden")
	W.secrets = { [777] = true }
	W.units.party1 = 777   -- a name the game keeps secret
	fire("GROUP_ROSTER_UPDATE")
	eq(#W.reported, 0, "no error: " .. tostring(W.reported[1]))
	eq(HB.TeamDisplayName(nil), "", "no name")
	W.secrets, W.me = nil, "Haplo"
end)

test("a member someone is resurrecting has the game's resurrection icon large on the middle of the health bar", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	local elya, nyra = rowOf("Elya"), rowOf("Nyra")
	local usual = elya.pctText.text
	local function on(r) return r.rez:IsShown() end
	eq(on(elya), false, "hidden with no resurrection")
	W.rez = { party1 = true }
	fire("INCOMING_RESURRECT_CHANGED", "party1")
	eq(on(elya), true, "on the member the game names")
	eq(on(nyra), false, "and on no other")
	eq(elya.rez.atlas, "RaidFrame-Icon-Rez", "the game's icon")
	eq(elya.rez.point[1] .. " " .. tostring(elya.rez.point[2] == elya.health), "CENTER true", "on the middle of the health bar")
	eq(elya.pctText.text, usual, "the health text stays")
	fire("UNIT_HEALTH", "party1")
	eq(on(elya), true, "a health event keeps it")
	HB.SetOption("teamShowRez", false)
	eq(on(elya), false, "off with its switch")
	HB.SetOption("teamShowRez", true)
	eq(on(elya), true, "and back")
	for _, view in ipairs({ "mini", "simple", "main" }) do
		HB.SetOption("teamFrameView", view)
		eq(on(rowOf("Elya")), true, "in the " .. view .. " view")
	end
	W.rez.party1 = false
	fire("INCOMING_RESURRECT_CHANGED", "party1")
	eq(on(elya), false, "hidden when it ended")
	for what, answer in pairs({ ["an answer the game hides"] = W.secret(), ["a call that fails"] = "error", ["an answer that is not true"] = 1 }) do
		W.rez.party1 = answer
		fire("INCOMING_RESURRECT_CHANGED", "party1")
		eq(on(elya), false, "nothing for " .. what)
	end
	W.rez, W.secrets = nil, nil
end)

test("the resurrection icon is as large as the row allows and never leaves it", function()
	party("Elya")
	login({}, standardTeam("Haplo"))
	HB.SetOption("teamFrameView", "main")
	local r = rowOf("Elya")
	-- main view, the row 38 high: the bar's middle is 25.5 from the top, 12.5 from the row's lower edge
	eq(r.rez.width .. " " .. r.rez.height, "25 25", "twice the nearer edge's distance")
	HB.layout.teamRowH = 28
	HB.LayoutPartyFrame()
	eq(r.rez.width, 12, "the lowest row: the bar 6 high, its middle 22 from the top")
	HB.layout.teamRowH = nil
	HB.SetOption("teamFrameView", "mini")
	r = rowOf("Elya")
	eq(r.rez.width .. " " .. r.rez.height, "46 46", "a tile: the whole height")
	HB.layout.teamMiniW, HB.layout.teamMiniH = 90, 150
	HB.LayoutPartyFrame()
	eq(r.rez.width .. " " .. r.rez.height, "88 88", "a tall narrow tile: no wider than the bar")
	HB.layout.teamMiniW, HB.layout.teamMiniH = nil, nil
	HB.SetOption("teamFrameView", "main")
end)

test("the resurrection icon leaves the dead text in place", function()
	party("Elya")
	W.dead = true
	login({}, standardTeam("Haplo"))
	local me = rowOf("Haplo")
	W.rez = { player = true }
	fire("INCOMING_RESURRECT_CHANGED", "player")
	eq(me.rez:IsShown(), true, "the icon while someone resurrects")
	eq(me.pctText.text, HB.Kit.DEAD, "beside the dead text")
	W.rez = nil
	fire("INCOMING_RESURRECT_CHANGED", "player")
	eq(me.rez:IsShown(), false, "gone when it ended")
	W.dead = nil
end)

test("/hb frame rez flips the resurrection icon", function()
	party("Elya")
	login({}, standardTeam("Haplo"))
	eq(HB.db.teamShowRez, true, "on by default")
	SlashCmdList.HAPLOBOX("frame rez")
	eq(HB.db.teamShowRez, false, "off")
	SlashCmdList.HAPLOBOX("frame rez")
	eq(HB.db.teamShowRez, true, "on again")
	SlashCmdList.HAPLOBOX("help")
	assert(printedMatching("crown | rez | ") > 0, "/hb help lists it")
end)
