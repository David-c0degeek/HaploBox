-- Heal-over-time icons, the buff watch and the debuff window.

local function rowFor(unit)
	for i = 1, 10 do
		local r = _G["HaploBoxPartyRow" .. i]
		if r and r.unit == unit then return r end
	end
	error("no row for " .. unit)
end

local function aura(name, left, source, dispel)
	return {
		name = name, icon = name, duration = left and 15 or 0,
		expirationTime = left and (W.now + left) or 0, sourceUnit = source, dispelName = dispel,
	}
end

local function setup(db)
	party("Elya", "Nyra")
	login(db or {}, standardTeam("Haplo"))
	return rowFor("party1")
end

-- ---------------------------------------------------------------- reading
test("the aura reader drops expired auras and sorts by time left", function()
	setup()
	W.auras = { party1 = { HELPFUL = {
		aura("Lasting", nil), aura("Late", 30), aura("Gone", -1), aura("Soon", 5),
	} } }
	local list = HB.ReadAuras("party1", "HELPFUL")
	eq(#list, 3, "expired dropped")
	eq(list[1].name, "Soon", "first")
	eq(list[2].name, "Late", "second")
	eq(list[3].name, "Lasting", "lasting last")
end)

test("the aura reader gives a stack count above one, and none it cannot read", function()
	setup()
	local function stacked(name, n) local a = aura(name, 60) a.applications = n return a end
	W.auras = { party1 = { HELPFUL = { stacked("A three", 3), stacked("B one", 1), stacked("C none", 0), stacked("D secret", W.secret()), aura("E plain", 60) } } }
	local list = HB.ReadAuras("party1", "HELPFUL")
	eq(#list, 5, "an unreadable count never drops the aura")
	local by = {}
	for _, a in ipairs(list) do by[a.name] = a.count end
	eq(by["A three"], 3, "three stacks")
	eq(by["B one"], nil, "one application is no stack")
	eq(by["C none"], nil, "nor none")
	eq(by["D secret"], nil, "a secret count is not known")
	eq(by["E plain"], nil, "no count given")
end)

test("the team buff and debuff windows show a stack count in the icon's top corner, beside its time", function()
	setup({ teamBuffOverview = true })
	W.levels = { player = 30, party1 = 30, party2 = 30 }
	local rested = aura("Well-Rested", 600)
	rested.applications = 3
	W.auras = { player = { HELPFUL = { rested } }, party1 = { HELPFUL = {} }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	local function icon(i, family)
		for _, b in ipairs(HB.Test.AuraOverview("buffs").lines[i].icons) do if b.shown and b.family == family then return b end end
	end
	local b = assert(icon(1, "list:well-rested"), "the icon")
	eq(b.count.text, "3", "three stacks")
	eq(b.time.text, "10m", "its time still shows")
	eq(b.count.point[1], "TOPRIGHT", "the count in the top corner")
	eq(b.time.point[1], "BOTTOM", "the time at the bottom")
	rested.applications = nil
	HB.Test.RefreshAuraOverviews()
	eq(icon(1, "list:well-rested").count.text, "", "the same icon without stacks: no number left")
	eq(icon(2, "list:well-rested").count.text, "", "a missing buff has none")
	-- debuffs: a count on a stacked one, none on the overflow icon
	local many = {}
	for i = 1, 12 do many[i] = aura("Debuff" .. i, 30 + i, "player") many[i].applications = 2 end
	W.auras.party1.HARMFUL = many
	HB.SetOption("teamDebuffOverview", true)
	advance(1)
	local line = HB.Test.AuraOverview("debuffs").lines[2]
	eq(line.icons[1].count.text, "2", "a stacked debuff")
	eq(line.icons[8].time.text, "+5", "the overflow icon")
	eq(line.icons[8].count.text, "", "has no count")
	W.auras.party1.HARMFUL = { aura("Single", 20, "player") }
	HB.Test.RefreshAuraOverviews()
	eq(line.icons[1].count.text, "", "reused for a debuff without stacks")
	W.levels = nil
end)

test("the team frame's buff line: long group buffs from the checked reader; unknown data keeps the last line", function()
	local r = setup()
	local fort = aura("Fort", 1700, "player")
	fort.duration = 1800
	W.auras = { party1 = { HELPFUL = { fort, aura("Proc", 10, "player"), aura("Stranger", 1700, "target") } } }
	fire("UNIT_AURA", "party1")
	eq(r.buffs[1] and r.buffs[1].tex.texture, "Fort", "a group buff of a minute or longer")
	eq(r.buffs[1].border.color[1] + r.buffs[1].border.color[2] + r.buffs[1].border.color[3], 0, "its icon's edge black, as every icon's")
	eq(r.buffs[2] and r.buffs[2]:IsShown() or false, false, "short and outside buffs left out")
	W.auras.party1.HELPFUL[1] = aura("Hidden", 1700, "player")
	W.auras.party1.HELPFUL[1].duration = 1800
	W.secrets = { Hidden = true }
	fire("UNIT_AURA", "party1")
	eq(r.buffs[1].tex.texture, "Fort", "a secret aura keeps the last line")
	W.secrets = nil
end)

test("a team row's buff icon: red edge while it runs out, the neutral edge again for a buff without an end", function()
	local r = setup()
	local ending = aura("Ending", 3, "player")
	ending.duration = 1800
	W.auras = { party1 = { HELPFUL = { ending } } }
	fire("UNIT_AURA", "party1")
	eq(r.buffs[1].border.color[1], 1, "running out: red")
	local lasting = aura("Lasting", nil, "player")
	lasting.duration, lasting.expirationTime = 1800, 0
	W.auras.party1.HELPFUL[1] = lasting
	fire("UNIT_AURA", "party1")
	eq(r.buffs[1].tex.texture, "Lasting", "the same icon, the next buff")
	eq(r.buffs[1].time.text or "", "", "no time to show")
	eq(r.buffs[1].border.color[1], 0, "and the neutral edge again")
end)

test("restricted, failing or missing aura data is unknown", function()
	setup()
	W.auras = { party1 = { HELPFUL = { aura("Renew", 10, "player") } } }
	W.secrets = { Renew = true }
	eq(HB.ReadAuras("party1", "HELPFUL"), nil, "secret name")
	W.secrets = nil
	W.auraError = true
	eq(HB.ReadAuras("party1", "HELPFUL"), nil, "error")
	W.auraError = nil
	W.auraEndless = true
	local list, complete = HB.ReadAuras("party1", "HELPFUL")
	eq(#list, 40, "a broken API is read at most 40 times")
	eq(complete, false, "and the list says it may be partial")
	W.auraEndless = nil
	local api = C_UnitAuras
	C_UnitAuras = nil
	eq(HB.ReadAuras("party1", "HELPFUL"), nil, "no API on this client")
	C_UnitAuras = api
end)

-- ---------------------------------------------------------------- HoTs
test("HoT icons show group HoTs from the built-in list, at most four", function()
	local r = setup()
	W.auras = { party1 = { HELPFUL = {
		aura("Renew", 12, "player"), aura("Rejuvenation", 9, "party2"), aura("Regrowth", 20, nil),
		aura("Arcane Intellect", nil, "player"),
	} } }
	fire("UNIT_AURA", "party1")
	local shown = 0
	for _, b in ipairs(r.hots) do if b.shown then shown = shown + 1 end end
	eq(shown, 2, "Renew and Rejuvenation; Regrowth has no group caster, Arcane Intellect is no HoT")
	eq(r.hots[1].time.text, "9", "soonest first, seconds left")
	HB.SetOption("teamShowHots", false)
	fire("UNIT_AURA", "party1")
	eq(r.hots[1].shown, false, "off")
end)

test("HoT icons sit inside the health bar, with the time on the icon", function()
	local r = setup()
	local barH = r.health.height
	eq(r.hots[1].height <= barH - 2, true, "fits the main bar (" .. tostring(r.hots[1].height) .. " in " .. tostring(barH) .. ")")
	eq(r.hots[1].point[1], "LEFT", "centred on the bar")
	eq(r.hots[1].time.point[1], "CENTER", "time inside the icon")
	HB.SetOption("teamFrameView", "mini")
	eq(r.hots[1].point[1], "BOTTOMLEFT", "Mini Heal: along the bottom of the tile")
end)

test("the simple view drops HoT icons, also ones already showing; main brings them back", function()
	local r = setup({ teamFrame = "show" })
	W.auras = { party1 = { HELPFUL = { aura("Renew", 12, "player") } } }
	fire("UNIT_AURA", "party1")
	eq(r.hots[1].shown, true, "main: shown")
	HB.SetOption("teamFrameView", "simple")
	eq(r.hots[1].shown, false, "switched into simple: hidden")
	fire("UNIT_AURA", "party1")
	eq(r.hots[1].shown, false, "and stays hidden")
	HB.SetOption("teamFrameView", "main")
	fire("UNIT_AURA", "party1")
	eq(r.hots[1].shown, true, "main again")
end)

test("a HoT that runs out disappears on the next tick", function()
	local r = setup()
	W.auras = { party1 = { HELPFUL = { aura("Renew", 2, "player") } } }
	fire("UNIT_AURA", "party1")
	eq(r.hots[1].shown, true, "shown")
	advance(3)
	HB.Test.UpdateRowAuras(r)  -- what the one-second ticker does
	eq(r.hots[1].shown, false, "gone, not shown at zero")
end)

test("custom HoT names replace the built-in list", function()
	local r = setup()
	HB.SetOption("teamHotNames", " Earth Shield ,  Renew|")
	eq(HB.db.teamHotNames, "Earth Shield ,  Renew", "trimmed, no escape codes")
	W.auras = { party1 = { HELPFUL = { aura("Earth Shield", 30, "player"), aura("Rejuvenation", 5, "player") } } }
	fire("UNIT_AURA", "party1")
	eq(r.hots[1].shown, true, "Earth Shield")
	eq(r.hots[2].shown, false, "Rejuvenation not in the custom list")
end)

test("an offline member's auras are unknown, also when the client returns old data", function()
	local r = setup()
	W.auras = { party1 = { HELPFUL = { aura("Renew", 12, "player") } } }
	fire("UNIT_AURA", "party1")
	eq(r.hots[1].shown, true, "online: shown")
	local online = UnitIsConnected
	UnitIsConnected = function(u) return u ~= "party1" end
	HB.Test.UpdateRowAuras(r)
	eq(r.hots[1].shown, false, "offline: cached HoT hidden")
	HB.SetOption("teamBuffOverview", true)
	advance(1)
	eq(HB.Test.AuraOverview("buffs").lines[2].note.text, "offline", "overview")
	UnitIsConnected = online
	W.auras.party1.HELPFUL = { aura("Renew", 12, "player") }
	HB.Test.UpdateRowAuras(r)
	eq(r.hots[1].shown, true, "back online: HoT")
end)

test("a stale row drops its HoTs", function()
	local r = setup()
	W.auras = { party1 = { HELPFUL = { aura("Renew", 12, "player") } } }
	fire("UNIT_AURA", "party1")
	W.combat = true
	W.units.party1 = "Mallory"
	fire("GROUP_ROSTER_UPDATE")
	eq(r.hots[1].shown, false, "HoT gone")
	W.combat = false
end)

-- ---------------------------------------------------------------- overviews
test("the team aura windows show where their choice says: every character, the Main view or the leader only", function()
	setup({ teamBuffOverview = true })
	advance(1)
	local o = HB.Test.AuraOverview("buffs")
	eq(o.shown, true, "the leader in the Main view")
	local function same(c, r, g, b) return c[1] == r and c[2] == g and c[3] == b end
	assert(same(o.hbBorder.bg.color, HB.Style.Color("bg")), "the windows' near-black background")
	assert(same(o.hbBorder.top.color, HB.Style.Color("border")), "with the windows' edge")
	setMainView(false)
	advance(1)
	eq(o.shown, true, "every character by default: the Follower view too")
	HB.SetOption("teamAuraShowOn", "main")
	advance(1)
	eq(o.shown, false, "the Main view only")
	HB.SetOption("teamAuraShowOn", "leader")
	advance(1)
	eq(o.shown, true, "the leader only: the leader in the Follower view")
	HB.SetLeaderName("Elya")
	advance(1)
	eq(o.shown, false, "the lead moved: gone")
	eq(HB.Profiles.IsMainView(), false, "the view stays")
	setMainView(true)
	advance(1)
	eq(o.shown, false, "a follower in the Main view: none")
end)

test("overviews list every row in team order, off by default", function()
	setup()
	eq(HB.Test.AuraOverview("debuffs"), nil, "not created while off")
	W.auras = { party1 = { HARMFUL = { aura("Curse of Agony", 10, nil, "Curse") } } }
	HB.SetOption("teamDebuffOverview", true)
	advance(1)
	local o = HB.Test.AuraOverview("debuffs")
	eq(o.shown, true, "shown")
	eq(o.lines[1].name.text, "Haplo", "leader first")
	eq(o.lines[2].name.text, "Elya", "then the team order")
	eq(o.lines[2].icons[1].shown, true, "Elya's curse")
	eq(o.lines[3].note.text, "-", "Nyra: no debuffs")
	eq(o.title.mouse, true, "only the title takes the mouse, to drag the window")
	eq(o.lines[2].icons[1].mouse, false, "icons never take the mouse")
	eq(o.lines[2].mouse, false, "lines never take the mouse")
	eq(o.mouse, false, "the window body never takes the mouse")
	HB.SetOption("teamDebuffOverview", false)
	advance(1)
	eq(o.shown, false, "hidden when turned off")
end)

test("debuff lines overflow with a count and say unknown when data is restricted", function()
	setup()
	local many = {}
	for i = 1, 12 do many[i] = aura("Debuff" .. i, nil, "player") end
	W.auras = { party1 = { HARMFUL = many } }
	HB.SetOption("teamDebuffOverview", true)
	advance(1)
	local line = HB.Test.AuraOverview("debuffs").lines[2]
	eq(line.icons[8].time.text, "+5", "seven icons and +5")
	W.auraError = true
	HB.Test.RefreshAuraOverviews()
	eq(line.note.text, "unknown", "restricted")
	W.auraError = nil
end)

test("saved overview positions are corners, checked as every corner", function()
	eq(HB.Profiles.InLayout("teamBuffsPos"), true, "buffs window in the layout")
	eq(HB.Profiles.InLayout("teamDebuffsPos"), true, "debuffs window in the layout")
	eq(HB.Profiles.InLayout("auraPos"), false, "the old screen-fraction key is gone")
	eq(HB.Profiles.CheckLayout("teamBuffsPos", { 120, 640 })[1], 120, "kept")
	eq(HB.Profiles.CheckLayout("teamBuffsPos", { 0 / 0, 640 }), nil, "NaN refused")
	eq(HB.Profiles.CheckLayout("teamDebuffsPos", "left"), nil, "not a position")
end)

test("a team aura window drags by its title outside unlock mode and keeps its place; not while unlocked", function()
	UIParent:SetSize(1600, 896)
	setup({ teamBuffOverview = true })
	HB.Test.RefreshAuraOverviews()
	local f = HB.Test.AuraOverview("buffs")
	f.GetLeft = function() return 100 end
	f.GetBottom = function() return 200 end
	f.GetWidth = function() return 300 end
	f.GetHeight = function() return 150 end
	f.title.scripts.OnDragStart(f.title)
	f.title.scripts.OnDragStop(f.title)
	eq(HB.layout.teamBuffsPos[1] .. "," .. HB.layout.teamBuffsPos[2], "100,350", "top-left corner saved")
	eq(f.point[4] .. "," .. f.point[5], "100,350", "placed there")
	HB.layout.teamBuffsPos = nil
	HB.Unlock.Open()
	f.title.scripts.OnDragStart(f.title)
	f.title.scripts.OnDragStop(f.title)
	eq(HB.layout.teamBuffsPos, nil, "unlock mode moves it with its box only")
	HB.Unlock.Close()
	UIParent.width, UIParent.height = nil, nil
end)

test("buff overview uses the same distinct names as the team frame", function()
	W.me = "Hapla Wildheart"
	party("Hapla Dawn", "Hapla Night")
	login({ teamBuffOverview = true }, {
		leader = W.me, order = { W.me, "Hapla Dawn", "Hapla Night" },
		roles = { [W.me] = "tank", ["Hapla Dawn"] = "healer", ["Hapla Night"] = "dps" },
	})
	advance(1)
	eq(HB.Test.AuraOverview("buffs").lines[2].name.text, "Dawn", "shared prefix removed")
end)

-- ---------------------------------------------------------------- the buff watch
local function fam(key)
	for _, f in ipairs(HB.BuffFamilies) do if f.key == key then return f end end
end

local function buff(id, left)
	local a = aura("spell" .. id, left)
	a.spellId = id
	return a
end

-- the watch's icons on a member's line: { [family key] = state }, and their order
local function watch(i)
	local line = HB.Test.AuraOverview("buffs").lines[i]
	local states, order = {}, {}
	for _, b in ipairs(line.icons) do
		if b.shown and b.family then
			states[b.family] = b.state
			order[#order + 1] = b.state
		end
	end
	return states, order, line
end

-- the built-in Well Fed and Well-Rested switched off on the three members, for the tests of
-- the other buffs
local function noBuiltIns()
	local off = { ["list:well fed"] = true, ["list:well-rested"] = true }
	HB.db.teamWatchOff = { haplo = off, elya = off, nyra = off }
end

-- me a Mage with Arcane Intellect and Mage Armor; Elya a Priest with Fortitude
local function watchSetup()
	setup({ teamBuffOverview = true })
	noBuiltIns()
	W.known = { [1459] = true, [6117] = true }
	addon("Elya", "S|" .. ("|"):rep(16) .. tostring(fam("fortitude").bit))
end

test("the buff watch: buffs for others on everyone, self buffs on their caster; missing in red on the left", function()
	watchSetup()
	W.auras = {
		player = { HELPFUL = { buff(10157), buff(22783) } },
		party1 = { HELPFUL = { buff(21564) } },
		party2 = { HELPFUL = {} },
	}
	HB.Test.RefreshAuraOverviews()
	local me = watch(1)
	eq(me.intellect, "present", "me: Arcane Intellect rank 5")
	eq(me.fortitude, "missing", "me: no Fortitude")
	eq(me.mageArmor, "present", "my Mage Armor")
	local elya = watch(2)
	eq(elya.fortitude, "present", "Elya: Prayer of Fortitude counts")
	eq(elya.intellect, "missing", "Elya: no Intellect")
	eq(elya.mageArmor, nil, "a self buff only on its caster")
	local nyra, order, line = watch(3)
	eq(nyra.intellect .. nyra.fortitude, "missingmissing", "Nyra: both missing")
	eq(line.icons[1].border.color[1], 1, "missing: red")
	local _, myOrder, myLine = watch(1)
	eq(table.concat(myOrder, ","), "missing,present,present", "missing first, present after")
	eq(myLine.icons[3].border.color[1] + myLine.icons[3].border.color[2] + myLine.icons[3].border.color[3], 0, "present: the black neutral edge")
	eq(#order, 2, "Nyra: two")
	W.known = nil
end)

test("an exclusive member and any blessing count as present", function()
	watchSetup()
	addon("Nyra", "S|" .. ("|"):rep(16) .. tostring(fam("blessing").bit))
	W.auras = { player = { HELPFUL = { buff(10220), buff(25898) } }, party1 = { HELPFUL = { buff(19838) } }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	eq(watch(1).mageArmor, "present", "Ice Armor for the mage armours")
	eq(watch(1).blessing, "present", "Greater Blessing of Kings")
	eq(watch(2).blessing, "present", "Blessing of Might")
	eq(watch(3).blessing, "missing", "none")
	W.known = nil
end)

test("the watch never paints red what it cannot see: out of sight, offline, a failed read, an incomplete list, an aura without an ID", function()
	watchSetup()
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = {} }, party2 = { HELPFUL = {} } }
	W.unseen = { party1 = true }
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "unknown", "connected but out of sight")
	eq(watch(3).intellect, "missing", "in sight, empty: missing")
	W.unseen = nil
	local many = {}
	for i = 1, 41 do many[i] = buff(9000 + i, 600) end
	W.auras.party1.HELPFUL = many
	W.auras.party2.HELPFUL = { aura("No ID", 600) }
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "unknown", "40 read, the list may go on")
	eq(watch(3).intellect, "unknown", "an aura without an ID")
	many[3] = buff(1459, 600)
	W.auras.party2.HELPFUL = { aura("No ID", 600), buff(1460, 600) }
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "present", "found in an incomplete list: present")
	eq(watch(3).intellect, "present", "found beside an aura without an ID: present")
	W.auraError = true
	HB.Test.RefreshAuraOverviews()
	eq(watch(3).intellect, "unknown", "a failed read")
	W.auraError = nil
	local online = UnitIsConnected
	UnitIsConnected = function(u) return u ~= "party2" end
	HB.Test.RefreshAuraOverviews()
	local _, _, line = watch(3)
	eq(line.note.text, "offline", "offline")
	UnitIsConnected = online
	W.known = nil
end)

test("only present, online casters make a buff watched; nothing watched shows a dash", function()
	setup({ teamBuffOverview = true })
	noBuiltIns()
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = {} }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	local _, _, line = watch(2)
	eq(line.note.text, "-", "no one reports a cast")
	addon("Elya", "S|" .. ("|"):rep(16) .. tostring(fam("fortitude").bit))
	HB.Test.RefreshAuraOverviews()
	eq(watch(3).fortitude, "missing", "Elya casts it")
	local online = UnitIsConnected
	UnitIsConnected = function(u) return u ~= "party1" end
	HB.Test.RefreshAuraOverviews()
	eq(watch(3).fortitude, nil, "Elya offline: her old report does not count")
	UnitIsConnected = online
end)

test("in combat the watch uses the buffs read before, dimmed", function()
	watchSetup()
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = { buff(1459, 600) } }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	W.combat, W.auraError = true, true
	HB.Test.RefreshAuraOverviews()
	local s, _, line = watch(2)
	eq(s.intellect, "present", "remembered")
	eq(line.icons[2].alpha, 0.6, "dimmed")
	W.combat, W.auraError, W.known = false, nil, nil
end)

test("a read while a member is out of sight is not remembered for the fight", function()
	watchSetup()
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = { buff(1459, 600) } }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "present", "seen with it")
	W.unseen = { party1 = true }
	W.auras.party1.HELPFUL = {}
	fire("UNIT_AURA", "party1")
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "unknown", "out of sight: unknown")
	W.unseen = nil
	W.combat, W.auraError = true, true
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "unknown", "in sight again, in combat, no read: not the empty list from out of sight")
	W.combat, W.auraError, W.known = false, nil, nil
end)

test("a member whose online state cannot be read is never missing", function()
	watchSetup()
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = {} }, party2 = { HELPFUL = {} } }
	local online = UnitIsConnected
	UnitIsConnected = function(u) if u == "party2" then return nil end return true end
	HB.Test.RefreshAuraOverviews()
	eq(watch(3).intellect, "unknown", "online unknown: unknown")
	eq(watch(2).intellect, "missing", "online: missing")
	UnitIsConnected = online
	W.known = nil
end)

test("in combat with the buffs kept secret, the watch uses those read before, less those that ran out", function()
	watchSetup()
	local r = rowFor("party1")
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = { buff(1459, 30), buff(139, 12) } }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	W.combat = true
	W.secrets = { ["spell1459"] = true, spell139 = true }
	fire("UNIT_AURA", "party1")
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "present", "remembered")
	eq(r.hots[1].shown, false, "no remembered HoT")
	W.now = W.now + 31   -- Arcane Intellect ran out
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "missing", "a remembered buff that ran out is missing")
	-- a readable read in combat is live and not kept
	W.secrets = nil
	W.auras.party1.HELPFUL = { buff(10157) }
	HB.Test.RefreshAuraOverviews()
	local _, _, line = watch(2)
	eq(watch(2).intellect .. line.icons[2].alpha, "present1", "live in combat, not faded")
	W.secrets = { spell10157 = true }
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "missing", "still the list from before combat")
	W.combat, W.secrets, W.known = false, nil, nil
end)

test("a fight's end forgets its buffs; the next fight shows only what was read between", function()
	watchSetup()
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = { buff(1459) } }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	W.combat, W.auraError = true, true
	fire("PLAYER_REGEN_DISABLED")
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "present", "remembered in the first fight")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")   -- still unreadable: nothing read between the fights
	HB.Test.RefreshAuraOverviews()
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "unknown", "the second fight starts unknown")
	W.combat, W.auraError, W.known = false, nil, nil
	fire("PLAYER_REGEN_ENABLED")
end)

test("an offline member or a roster change forgets the buffs", function()
	watchSetup()
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = { buff(1459) } }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	local online = UnitIsConnected
	UnitIsConnected = function(u) return u ~= "party1" end
	HB.Test.RefreshAuraOverviews()
	UnitIsConnected = online
	W.combat, W.auraError = true, true
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "unknown", "offline forgot it")
	W.combat, W.auraError = false, nil
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "present", "read again")
	fire("GROUP_ROSTER_UPDATE")
	W.combat, W.auraError = true, true
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "unknown", "a roster change forgot it")
	W.combat, W.auraError, W.known = false, nil, nil
end)

-- ---------------------------------------------------------------- the owner's list and the switches
test("the list in the settings: by name, by spell ID, below a level", function()
	watchSetup()
	HB.db.teamWatchOff = nil
	HB.SetOption("teamWatchList", " Well Fed, 24755 , Rested <60")
	W.levels = { player = 60, party1 = 30 }
	W.auras = {
		player = { HELPFUL = { aura("WELL FED", 600) } },
		party1 = { HELPFUL = { buff(24755, 600) } },
		party2 = { HELPFUL = { aura("No ID", 600) } },
	}
	HB.Test.RefreshAuraOverviews()
	local me, elya, nyra = watch(1), watch(2), watch(3)
	eq(me["list:well fed"], "present", "by name, any case")
	eq(me["list:rested"], nil, "level 60: not below 60")
	eq(elya["list:24755"], "present", "by ID")
	eq(elya["list:well fed"], "missing", "a complete read without it")
	eq(elya["list:rested"], "missing", "level 30: watched")
	eq(nyra["list:24755"], "unknown", "an aura without an ID: not missing")
	eq(nyra["list:well fed"], "missing", "names are always read")
	local level = UnitLevel
	UnitLevel = function(u) if u == "party2" then return nil end return level(u) end
	HB.Test.RefreshAuraOverviews()
	eq(watch(3)["list:rested"], "unknown", "a level that cannot be read: unknown")
	UnitLevel = level
	W.levels, W.known = nil, nil
end)

-- the switches' grid: { [member name] = { [key] = icon } }
local function gridOf(g)
	local out = {}
	for _, b in ipairs(g.icons) do
		if b.shown then
			out[b.member] = out[b.member] or {}
			out[b.member][b.key] = b
		end
	end
	return out
end

test("a buff switched off for one member is not watched on it, only on it", function()
	watchSetup()
	HB.db.teamWatchOff = nil
	W.classes = { party1 = "PRIEST" }
	local class = UnitClass
	UnitClass = function(u) if u == "party2" then return nil end return class(u) end
	if HB.db.classCache then HB.db.classCache.nyra = nil end
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = {} }, party2 = { HELPFUL = {} } }
	local parent = CreateFrame("Frame", nil, CreateFrame("Frame"))
	local y, refresh, g = HB.WatchSwitches(parent, 0, 500)
	eq(y, -(4 * 24 + 3 * 4) - 8, "a line per member; Nyra's, with every self buff, wraps once")
	local grid = gridOf(g)
	eq(grid.Elya.intellect.shown, true, "a buff for others on every member")
	eq(grid.Elya.innerFire ~= nil, true, "Inner Fire on the priest")
	eq(grid.Elya.mageArmor, nil, "a mage armour not on the priest")
	eq(grid.Haplo.mageArmor ~= nil and grid.Haplo.innerFire == nil, true, "and the reverse on the mage")
	eq(grid.Nyra.mageArmor ~= nil and grid.Nyra.innerFire ~= nil, true, "a class not known yet: every self buff")
	UnitClass = class
	eq(grid.Elya["list:well fed"] ~= nil and grid.Elya["list:well-rested"] ~= nil, true, "the built-in buffs")
	grid.Elya.intellect.scripts.OnClick(grid.Elya.intellect)
	eq(HB.db.teamWatchOff.elya.intellect, true, "a click: off, saved")
	grid = gridOf(g)
	eq(grid.Elya.intellect.tex.desaturated, true, "shown off")
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, nil, "off on Elya")
	eq(watch(3).intellect, "missing", "still on Nyra")
	grid.Elya.intellect.scripts.OnClick(grid.Elya.intellect)
	eq(HB.db.teamWatchOff.elya, nil, "on again: nothing kept")
	HB.SetOption("teamWatchList", "a, b, c, d, e, f, g, h, i, j, k")
	refresh()
	eq(g.height > 4 * 24 + 3 * 4, true, "a longer list: the lines wrap and the block grows")
	eq(parent:GetParent().height, -0 + g.height + 70, "and the page with it")
	W.known, W.classes = nil, nil
end)

test("Well Fed and Well-Rested below 60 are watched on everyone; a list entry of the same name replaces one", function()
	setup({ teamBuffOverview = true })
	W.levels = { player = 60, party1 = 30, party2 = 30 }
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = { aura("Well Fed", 600) } }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	local me, elya, nyra = watch(1), watch(2), watch(3)
	eq(me["list:well fed"], "missing", "Well Fed, never set")
	eq(me["list:well-rested"], nil, "level 60: no Well-Rested")
	eq(elya["list:well fed"], "present", "fed")
	eq(nyra["list:well-rested"], "missing", "level 30: Well-Rested")
	HB.SetOption("teamWatchList", "Well-Rested <20, Well Fed")
	HB.Test.RefreshAuraOverviews()
	eq(watch(3)["list:well-rested"], nil, "the list's level wins")
	local n = 0
	for _, s in ipairs(select(2, watch(1))) do if s then n = n + 1 end end
	eq(n, 1, "Well Fed once")
	W.levels = nil
end)

test("a buff watched by name: the food icon for Well Fed until one is seen, then the icon seen", function()
	setup({ teamBuffOverview = true })
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = {} }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	local function icon()
		for _, b in ipairs(watch(1) and select(3, watch(1)).icons) do
			if b.shown and b.family == "list:well fed" then return b.tex.texture end
		end
	end
	eq(icon(), "Interface\\Icons\\Spell_Misc_Food", "never seen: the food icon")
	local fed = aura("Well Fed", 600)
	fed.icon = 134062
	W.auras.player.HELPFUL = { fed }
	HB.Test.RefreshAuraOverviews()
	W.auras.player.HELPFUL = {}
	HB.Test.RefreshAuraOverviews()
	eq(icon(), 134062, "gone again: the icon seen")
	eq(HB.db.teamWatchIcons["list:well fed"], 134062, "kept for the account")
end)

test("the old setting for buffs everyone should have is gone", function()
	setup()
	eq(HB.db.teamRequiredBuffs, nil, "no such setting")
end)

-- ---------------------------------------------------------------- click to cast
-- the armed click buttons: { "spell@unit" = button }
-- the window at a saved corner: the stub has screen positions only from UIParent's corner
local function clickSetup()
	watchSetup()
	HB.layout.teamBuffsPos = { 300, 600 }
	HB.Test.RefreshAuraOverviews()
	HB.Unlock.PlaceWindow(HB.Test.AuraOverview("buffs"))
end

local function armed()
	local out = {}
	for i = 1, 60 do
		local c = _G["HaploBoxWatchCast" .. i]
		if c and c.shown and c.attrs.type == "spell" then out[c.attrs.spell .. "@" .. c.attrs.unit] = c end
	end
	return out
end

test("click to cast: a button over each icon this toon can cast, on that member", function()
	clickSetup()
	addon("Nyra", "S|" .. ("|"):rep(16) .. tostring(fam("mageArmor").bit))   -- a mage too
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = {} }, party2 = { HELPFUL = { buff(1459) } } }
	HB.Test.RefreshAuraOverviews()
	local a = armed()
	eq(a["1459@player"] ~= nil and a["1459@party1"] ~= nil, true, "Arcane Intellect on me and Elya (missing)")
	eq(a["1459@party2"], nil, "not on Nyra, who has it")
	eq(a["6117@player"] ~= nil, true, "my Mage Armor on me")
	eq(watch(3).mageArmor, "missing", "Nyra's own armour shows on her")
	eq(a["6117@party2"], nil, "a self buff is never cast on another")
	local n = 0
	for k in pairs(a) do n = n + 1 if k:find("^1243") then error("Fortitude is Elya's, not mine") end end
	eq(n, 3, "nothing else")
	eq(clickButton(a["1459@party1"]:GetName()), "1459@party1", "a click casts it")
	local _, _, line = watch(2)
	local icon = line.icons[1]
	eq(icon.family, "intellect", "over the icon")
	eq(a["1459@party1"].point[4] .. "," .. a["1459@party1"].point[5], icon:GetLeft() .. "," .. icon:GetBottom(), "placed on it")
	eq(a["1459@party1"].parentFrame ~= HB.Test.AuraOverview("buffs"), true, "not a child of the window")
	W.known = nil
end)

test("click to cast: a spell ID of the list that this toon knows is clickable; a name is not", function()
	clickSetup()
	W.known[24755], W.known[133] = true, true
	W.helpful = { [24755] = true }
	HB.SetOption("teamWatchList", "24755, Well Fed, 99999, 133")
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = {} }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	local a = armed()
	eq(a["24755@party1"] ~= nil, true, "a known ID")
	local names = 0
	for k in pairs(a) do if not (k:find("^1459@") or k:find("^6117@") or k:find("^24755@")) then names = names + 1 end end
	eq(names, 0, "no name entry, no unknown ID, no known spell that does not help")
	W.known, W.helpful = nil, nil
end)

test("click to cast: combat clears every button, and nothing secure changes until it ends", function()
	clickSetup()
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = {} }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	local c = armed()["1459@party1"]
	W.combat = true
	evalStates()
	eq(c.shown, false, "hidden as combat starts")
	eq(c.attrs.type == nil and c.attrs.spell == nil and c.attrs.unit == nil, true, "cleared")
	eq(clickButton(c:GetName()), nil, "a click casts nothing")
	-- buffs land, the roster changes, the window moves on: the protected-frame stub
	-- raises on any secure change in combat
	W.auras.party1.HELPFUL = { buff(10157) }
	HB.Test.RefreshAuraOverviews()
	W.units.party2 = nil
	fire("GROUP_ROSTER_UPDATE")
	HB.Test.RefreshAuraOverviews()
	HB.SetOption("teamBuffOverview", false)
	HB.Test.RefreshAuraOverviews()
	HB.SetOption("teamBuffOverview", true)
	HB.Test.RefreshAuraOverviews()
	eq(next(armed()), nil, "still nothing armed in combat")
	W.combat = false
	evalStates()
	fire("PLAYER_REGEN_ENABLED")
	eq(armed()["1459@player"] ~= nil, true, "armed again after combat")
	eq(armed()["1459@party1"], nil, "not on Elya, buffed in the fight")
	W.known = nil
end)

test("click to cast: a roster change or a hidden window clears the buttons at once", function()
	clickSetup()
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = {} }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	eq(armed()["1459@party2"] ~= nil, true, "armed")
	W.units.party2 = "Mallory"
	fire("GROUP_ROSTER_UPDATE")
	eq(next(armed()), nil, "cleared before the next refresh")
	HB.Test.RefreshAuraOverviews()
	eq(armed()["1459@party1"] ~= nil, true, "set again")
	HB.SetOption("teamBuffOverview", false)
	HB.Test.RefreshAuraOverviews()
	eq(next(armed()), nil, "window off: none")
	W.known = nil
end)

test("click to cast: only a missing icon is armed, never one it cannot tell", function()
	clickSetup()
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = {} }, party2 = { HELPFUL = {} } }
	W.unseen = { party1 = true }
	HB.Test.RefreshAuraOverviews()
	eq(watch(2).intellect, "unknown", "Elya out of sight")
	eq(armed()["1459@party1"], nil, "not armed")
	eq(armed()["1459@party2"] ~= nil, true, "Nyra's missing one is")
	W.unseen, W.known = nil, nil
end)

test("click to cast: unlock mode and a drag of the window disarm until it is placed", function()
	clickSetup()
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = {} }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	eq(armed()["1459@party1"] ~= nil, true, "armed")
	HB.Unlock.Toggle()
	eq(next(armed()), nil, "none in unlock mode")
	HB.Unlock.Toggle()
	local c = armed()["1459@party1"]
	eq(c ~= nil, true, "armed after unlock mode")
	local o = HB.Test.AuraOverview("buffs")
	local function run(k)   -- the script, then its hooks, as the game runs them
		o.title:GetScript(k)(o.title)
		for _, fn in ipairs(o.title.hooks[k]) do fn(o.title) end
	end
	run("OnDragStart")
	eq(next(armed()), nil, "none while dragged")
	o:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 500, 400)
	run("OnDragStop")
	local _, _, line = watch(2)
	c = armed()["1459@party1"]
	eq(c ~= nil and c.point[4] .. "," .. c.point[5], line.icons[1]:GetLeft() .. "," .. line.icons[1]:GetBottom(), "set again on the dropped icon")
	W.known = nil
end)

test("buff watch: a level of 0 counts as unknown; a repeated entry shows once; a broken switch entry is replaced", function()
	watchSetup()
	HB.db.teamWatchOff = nil
	W.levels = { party1 = 0 }
	HB.SetOption("teamWatchList", "Well Fed <60, Well Fed")
	HB.Test.RefreshAuraOverviews()
	eq(watch(2)["list:well fed"], "unknown", "level 0: greyed, not missing")
	local _, _, line = watch(1)
	local n = 0
	for _, b in ipairs(line.icons) do if b:IsShown() and b.family == "list:well fed" then n = n + 1 end end
	eq(n, 1, "one icon for the repeated entry")
	HB.db.teamWatchOff = { [HB.Norm("Elya")] = "junk" }
	HB.Test.SetWatched("Elya", "intellect", false)
	eq(HB.db.teamWatchOff[HB.Norm("Elya")].intellect, true, "the junk entry is replaced")
	W.levels = nil
end)

test("a list entry named Well Fed keeps the food icon; a member with every default buff shows them all", function()
	setup({ teamBuffOverview = true })
	HB.SetOption("teamWatchList", "Well Fed")
	W.levels = { player = 30 }
	W.auras = { player = { HELPFUL = {} }, party1 = { HELPFUL = {} }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	local _, _, line = watch(1)
	local found
	for _, b in ipairs(line.icons) do
		if b.shown and b.family == "list:well fed" then found = b.tex.texture end
	end
	eq(found, "Interface\\Icons\\Spell_Misc_Food", "the food icon")
	-- a hunter with both its self families, every family for others cast in the group
	local all = 0
	for _, f in ipairs(HB.BuffFamilies) do if not f.self then all = all + f.bit end end
	W.class, W.known = "HUNTER", { [19506] = true, [13165] = true }
	addon("Elya", "S|" .. ("|"):rep(16) .. tostring(all))
	HB.Test.RefreshAuraOverviews()
	local states, order = watch(1)
	eq(#order, 7 + 2 + 2, "every default buff has its icon")
	eq(states["list:well-rested"] ~= nil and states["list:well fed"] ~= nil, true, "the built-in buffs among them")
	W.class, W.known, W.levels = nil, nil, nil
end)
