-- Team frame: stale rows after a roster change in combat, the name-update filter and the
-- unit-event error channel.

local function row(i) return _G["HaploBoxPartyRow" .. i] end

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
	local function rowOf(name) for _, r in ipairs(HB.ShownRows()) do if r.name == name then return r end end end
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
