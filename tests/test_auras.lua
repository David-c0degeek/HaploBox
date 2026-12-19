-- Heal-over-time icons, required buffs and the aura overviews (#12).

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
	local list = HB.Test.ReadAuras("party1", "HELPFUL")
	eq(#list, 3, "expired dropped")
	eq(list[1].name, "Soon", "first")
	eq(list[2].name, "Late", "second")
	eq(list[3].name, "Lasting", "lasting last")
end)

test("restricted, failing or missing aura data is unknown", function()
	setup()
	W.auras = { party1 = { HELPFUL = { aura("Renew", 10, "player") } } }
	W.secrets = { Renew = true }
	eq(HB.Test.ReadAuras("party1", "HELPFUL"), nil, "secret name")
	W.secrets = nil
	W.auraError = true
	eq(HB.Test.ReadAuras("party1", "HELPFUL"), nil, "error")
	W.auraError = nil
	W.auraEndless = true
	local list, complete = HB.Test.ReadAuras("party1", "HELPFUL")
	eq(#list, 40, "a broken API is read at most 40 times")
	eq(complete, false, "and the list says it may be partial")
	W.auraEndless = nil
	local api = C_UnitAuras
	C_UnitAuras = nil
	eq(HB.Test.ReadAuras("party1", "HELPFUL"), nil, "no API on this client")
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

-- ---------------------------------------------------------------- required buffs
test("required buffs: missing, present and unknown are told apart", function()
	local r = setup()
	HB.SetOption("teamRequiredBuffs", "Power Word: Fortitude, Arcane Intellect")
	W.auras = { party1 = { HELPFUL = { aura("Arcane Intellect", nil, "player") } } }
	fire("UNIT_AURA", "party1")
	assert(r.required.text:find("no power word: fortitude"), "missing named: " .. tostring(r.required.text))
	W.auras.party1.HELPFUL[2] = aura("Power Word: Fortitude", nil, "target")
	fire("UNIT_AURA", "party1")
	eq(r.required.text, "", "all there (any source counts)")
	W.auraError = true
	fire("UNIT_AURA", "party1")
	assert(r.required.text:find("buffs %?"), "unknown")
	W.auraError = nil
	fire("UNIT_AURA", "party1")
	eq(r.required.text, "", "known again")
	HB.SetOption("teamRequiredBuffs", "")
	eq(r.required.text, "", "off")
end)

test("in combat with the buffs kept secret, the buffs read before combat stand in, less those that ran out", function()
	local r = setup()
	HB.SetOption("teamRequiredBuffs", "Power Word: Fortitude, Arcane Intellect")
	HB.SetOption("teamBuffOverview", true)
	W.auras = { party1 = { HELPFUL = { aura("Arcane Intellect", 30, "player"), aura("Renew", 12, "player"), aura("Mark", nil, "player") } } }
	fire("UNIT_AURA", "party1")
	assert(r.required.text:find("|cffff5544no power word: fortitude", 1, true), "live, before the pull")
	W.combat = true
	W.secrets = { ["Arcane Intellect"] = true, Renew = true, Mark = true }
	fire("UNIT_AURA", "party1")
	assert(r.required.text:find("|cffaa6655no power word: fortitude", 1, true), "remembered, dimmed: " .. tostring(r.required.text))
	eq(r.hots[1].shown, false, "no remembered HoT")
	HB.Test.RefreshAuraOverviews()
	eq(HB.Test.AuraOverview("debuffs"), nil, "no debuff window asked for")
	W.now = W.now + 31   -- Arcane Intellect and Renew ran out
	fire("UNIT_AURA", "party1")
	assert(r.required.text:find("no arcane intellect", 1, true), "a remembered buff that ran out is missing: " .. tostring(r.required.text))
	-- a readable read in combat is live and not kept
	W.secrets = nil
	W.auras.party1.HELPFUL = { aura("Power Word: Fortitude", nil, "player"), aura("Arcane Intellect", nil, "player") }
	fire("UNIT_AURA", "party1")
	eq(r.required.text, "", "live in combat")
	W.secrets = { ["Power Word: Fortitude"] = true, ["Arcane Intellect"] = true }
	fire("UNIT_AURA", "party1")
	assert(r.required.text:find("no arcane intellect", 1, true), "still the list from before combat")
	W.combat, W.secrets = false, nil
end)

test("a fight's end forgets its buffs; the next fight shows only what was read between", function()
	local r = setup()
	HB.SetOption("teamRequiredBuffs", "Arcane Intellect")
	W.auras = { party1 = { HELPFUL = { aura("Renew", 12, "player") } } }
	fire("UNIT_AURA", "party1")
	W.combat, W.auraError = true, true
	fire("PLAYER_REGEN_DISABLED")
	fire("UNIT_AURA", "party1")
	assert(r.required.text:find("no arcane intellect", 1, true), "remembered in the first fight")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")   -- still unreadable: nothing read between the fights
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	fire("UNIT_AURA", "party1")
	assert(r.required.text:find("buffs %?"), "the second fight starts unknown: " .. tostring(r.required.text))
	W.combat, W.auraError = false, nil
	fire("PLAYER_REGEN_ENABLED")
	eq(r.required.text:find("no arcane intellect", 1, true) ~= nil, true, "read live as the fight ends")
end)

test("a failed read out of combat, an offline member or a roster change forgets the buffs", function()
	local r = setup()
	HB.SetOption("teamRequiredBuffs", "Arcane Intellect")
	W.auras = { party1 = { HELPFUL = { aura("Renew", 12, "player") } } }
	fire("UNIT_AURA", "party1")
	W.auraError = true
	fire("UNIT_AURA", "party1")   -- out of combat: unknown, and nothing kept
	W.combat = true
	fire("UNIT_AURA", "party1")
	assert(r.required.text:find("buffs %?"), "the next fight starts unknown")
	W.combat, W.auraError = false, nil
	fire("UNIT_AURA", "party1")
	local online = UnitIsConnected
	UnitIsConnected = function(u) return u ~= "party1" end
	HB.Test.UpdateRowAuras(r)
	UnitIsConnected = online
	W.combat, W.auraError = true, true
	fire("UNIT_AURA", "party1")
	assert(r.required.text:find("buffs %?"), "offline forgot it")
	W.combat, W.auraError = false, nil
	fire("UNIT_AURA", "party1")
	assert(r.required.text:find("no arcane intellect", 1, true), "read again")
	fire("GROUP_ROSTER_UPDATE")
	W.combat, W.auraError = true, true
	fire("UNIT_AURA", "party1")
	assert(r.required.text:find("buffs %?"), "a roster change forgot it")
	W.combat, W.auraError = false, nil
end)

test("a required buff beyond the 40 read is unknown, not missing", function()
	local r = setup()
	HB.SetOption("teamRequiredBuffs", "Arcane Intellect")
	W.auraEndless = true
	fire("UNIT_AURA", "party1")
	assert(r.required.text:find("buffs %?"), "partial list: " .. tostring(r.required.text))
	W.auraEndless = nil
end)

test("an offline member's auras are unknown, also when the client returns old data", function()
	local r = setup()
	HB.SetOption("teamRequiredBuffs", "Renew")
	W.auras = { party1 = { HELPFUL = { aura("Renew", 12, "player") } } }
	fire("UNIT_AURA", "party1")
	eq(r.hots[1].shown, true, "online: shown")
	local online = UnitIsConnected
	UnitIsConnected = function(u) return u ~= "party1" end
	HB.Test.UpdateRowAuras(r)
	eq(r.hots[1].shown, false, "offline: cached HoT hidden")
	assert(r.required.text:find("buffs %?"), "offline: unknown, not present")
	W.auras.party1.HELPFUL = {}
	HB.Test.UpdateRowAuras(r)
	assert(r.required.text:find("buffs %?"), "offline with an empty list: unknown, not missing")
	HB.SetOption("teamBuffOverview", true)
	advance(1)
	eq(HB.Test.AuraOverview("buffs").lines[2].note.text, "offline", "overview")
	UnitIsConnected = online
	W.auras.party1.HELPFUL = { aura("Renew", 12, "player") }
	HB.Test.UpdateRowAuras(r)
	eq(r.required.text, "", "back online: present")
	eq(r.hots[1].shown, true, "back online: HoT")
end)

test("a stale row drops HoTs and required-buff text", function()
	local r = setup()
	HB.SetOption("teamRequiredBuffs", "Arcane Intellect")
	W.auras = { party1 = { HELPFUL = { aura("Renew", 12, "player") } } }
	fire("UNIT_AURA", "party1")
	W.combat = true
	W.units.party1 = "Mallory"
	fire("GROUP_ROSTER_UPDATE")
	eq(r.hots[1].shown, false, "HoT gone")
	eq(r.required.text, "", "text gone")
	W.combat = false
end)

-- ---------------------------------------------------------------- overviews
test("the team aura windows show where their choice says: every character, the Main view or the leader only", function()
	setup({ teamBuffOverview = true })
	advance(1)
	local o = HB.Test.AuraOverview("buffs")
	eq(o.shown, true, "the leader in the Main view")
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

test("the buff probe draws a slot limited to spell IDs and says what it and our read see", function()
	setup()
	local a = aura("Arcane Intellect", 600)
	a.spellId = 1459
	W.auras = { party1 = { HELPFUL = { a } } }
	W.printed = {}
	SlashCmdList.HAPLOBOX("buffprobe party1 1459, 1460")
	eq(printedMatching("buff probe %(set%): party1, combat no, the game's slot .-, our read: 1459"), 1, "set out of combat")
	W.failAuraSlotFilters = true
	SlashCmdList.HAPLOBOX("buffprobe party2 1459")
	W.failAuraSlotFilters = nil
	fire("PLAYER_REGEN_DISABLED")
	eq(printedMatching("combat starts"), 0, "a refused change hides the box: no line for a half-set probe")
	SlashCmdList.HAPLOBOX("buffprobe party1 1459")
	W.combat = true
	SlashCmdList.HAPLOBOX("buffprobe party1 1459")
	eq(printedMatching("out of combat only"), 1, "refused in combat")
	fire("PLAYER_REGEN_DISABLED")
	eq(printedMatching("buff probe %(combat starts%)"), 1, "a line when combat starts")
	W.combat = false
	SlashCmdList.HAPLOBOX("buffprobe party4 1459")
	eq(printedMatching("party4.-our read: not known %(unit not seen%)"), 1, "no such member: not known, not none")
	W.combat = true
	W.combat = false
	SlashCmdList.HAPLOBOX("buffprobe off")
	fire("PLAYER_REGEN_DISABLED")
	eq(printedMatching("combat starts"), 1, "hidden: no more lines")
	local many = {}
	for i = 1, 40 do many[i] = aura("Other " .. i, 600) many[i].spellId = 9000 + i end
	W.auras = { party1 = { HELPFUL = many } }
	SlashCmdList.HAPLOBOX("buffprobe party1 1459")
	eq(printedMatching("our read: not known %(too many"), 1, "a full list without the buff is not known, not none")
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

-- me a Mage with Arcane Intellect and Mage Armor; Elya a Priest with Fortitude
local function watchSetup()
	setup({ teamBuffOverview = true })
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
	eq(myLine.icons[3].border.color[1] < 0.5, true, "present: not red")
	eq(#order, 2, "Nyra: two")
	W.known = nil
end)

test("an exclusive member and any blessing count as present", function()
	watchSetup()
	addon("Nyra", "S|" .. ("|"):rep(16) .. tostring(fam("blessing").bit))
	W.auras = { player = { HELPFUL = { buff(10220), buff(25898) } }, party1 = { HELPFUL = { buff(19979) } }, party2 = { HELPFUL = {} } }
	HB.Test.RefreshAuraOverviews()
	eq(watch(1).mageArmor, "present", "Ice Armor for the mage armours")
	eq(watch(1).blessing, "present", "Greater Blessing of Kings")
	eq(watch(2).blessing, "present", "Blessing of Light")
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
