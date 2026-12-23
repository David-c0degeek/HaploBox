-- Dispels: team rows coloured by the effects this character can remove, and the
-- decurse bar where each mouse button is set to one cure before combat.

local function setup(class, known, db, order)
	W.header = true
	W.class = class or "MAGE"
	W.known = {}
	for _, id in ipairs(known or { 475 }) do W.known[id] = true end
	party("Elya", "Nyra")
	login(db or {}, { leader = "Haplo", order = order or { "Haplo", "Elya", "Nyra" }, roles = {} })
	advance(4)
end

local function bar() return HaploBoxDecurseHeader end
-- the cure a slot casts ("1": left, "2": right): kept for the click's macro, or a plain spell
local function cure(c, slot) return c.attrs["hb-cure-" .. slot] or c.attrs["spell" .. slot] end
-- runs the bar button's click wrap, as the game does when the click starts
local function clickWrap(c, button)
	runSnippet(c, "local self, button, down = ... " .. c.wraps.OnClick, button or "LeftButton", false)
end
local function kid(i) return bar().attrs["child" .. i] end
local function kidFor(unit)
	for i = 1, 5 do
		local c = kid(i)
		if c and c.attrs and c.attrs.unit == unit then return c end
	end
end

local function shownTypes(cue)
	local out = {}
	for _, t in ipairs({ "Magic", "Curse", "Poison", "Disease" }) do
		local f = cue.container.slots["HB_DISPEL_" .. t].filters
		if f.includeDispelTypes[t] then out[#out + 1] = t end
	end
	return table.concat(out, ",")
end

test("cures per class: the best known spell per type, left then right", function()
	setup("PRIEST", { 527, 528, 552 })
	local plan = HB.Test.DispelPlan()
	eq(#plan, 2, "two cures")
	eq(plan[1].name, "Dispel Magic", "left: magic")
	eq(plan[2].name, "Abolish Disease", "right: Abolish when known, not Cure Disease")
	eq(plan[1].button[3], "Left click", "left")
	eq(plan[2].button[3], "Right click", "right")
end)

test("a paladin with Cleanse removes magic, poison and disease with one spell", function()
	setup("PALADIN", { 1152, 4987 })
	local plan, curable = HB.Test.DispelPlan()
	eq(#plan, 1, "one cure")
	eq(plan[1].name, "Cleanse", "Cleanse over Purify")
	eq(curable.Magic and curable.Poison and curable.Disease and not curable.Curse, true, "types")
end)

test("a druid: curses on left, poison on right; the bar casts them on its member", function()
	setup("DRUID", { 2782, 8946 })
	local c = kidFor("party1")
	eq(c ~= nil, true, "a button for the leader")
	eq(c.attrs.type1, "macro", "left casts (a macro that stops a cast first)")
	eq(cure(c, "1"), "Remove Curse", "left: Remove Curse")
	eq(c.attrs.type2, "macro", "right casts")
	eq(cure(c, "2"), "Cure Poison", "right: Cure Poison")
	eq(c.attrs["shift-type1"], nil, "no third cure")
	eq(cure(kidFor("player"), "1"), "Remove Curse", "the same cures on every button, also for yourself")
	eq(ClickCastFrames == nil or ClickCastFrames[c] == nil, true, "never handed to Clique")
	eq(c.attrs.useOnKeyDown, nil, "the game's own down/up setting picks the edge")
	eq(c.clicks, "AnyUp,AnyDown", "both edges registered, so either setting casts once")
	eq(shownTypes(c.cue), "Curse,Poison", "the button lights for curses and poison")
	eq(c.cue.container.unit, "party1", "its colour is for the member it casts on")
end)

test("no cure known: no bar, and the rows show no colours", function()
	setup("WARRIOR", {})
	eq(HaploBoxDecurseBar == nil or HaploBoxDecurseBar.shown == false, true, "no bar")
	local plan = HB.Test.DispelPlan()
	eq(#plan, 0, "nothing to cast")
end)

test("team rows are coloured for what this character removes (a mage: curses)", function()
	setup("MAGE", { 475 })
	local found = 0
	for _, r in ipairs(HB.AllPartyRows()) do
		if r.dispelCue and r.unit then
			found = found + 1
			eq(shownTypes(r.dispelCue), "Curse", "curses only on " .. r.unit)
			eq(r.dispelCue.container.unit, r.unit, "bound to the row's unit")
			eq(r.dispelCue.holder.alpha, 1, "shown")
		end
	end
	eq(found >= 3, true, "every member's row")
end)

test("a new team order reorders the bar, with no group change", function()
	setup("MAGE", { 475 })
	eq(bar().attrs.nameList, "Haplo,Elya,Nyra", "the team's order")
	HaploBoxTeam.order = { "Haplo", "Nyra", "Elya" }
	HB.RefreshTeam()
	advance(1)
	eq(bar().attrs.nameList, "Haplo,Nyra,Elya", "the new order")
end)

test("in combat nothing on the bar changes; it is applied after combat", function()
	setup("DRUID", { 2782 })
	local c = kidFor("party1")
	eq(cure(c, "2"), nil, "one cure: nothing on right")
	W.combat = true
	W.known[8946] = true
	fire("SPELLS_CHANGED")
	HB.SetOption("decurseVertical", true)
	eq(cure(c, "2"), nil, "unchanged in combat")
	eq(bar().attrs.point, "LEFT", "layout unchanged in combat")
	eq(HB.Test.DispelPending(), true, "waiting")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(cure(c, "2"), "Cure Poison", "after combat")
	eq(bar().attrs.point, "TOP", "column after combat")
end)

test("someone else behind the same party token in combat hides that colour until combat ends", function()
	setup("MAGE", { 475 }, nil, { "Haplo", "Elya", "Nyra", "Brann" })
	local c = kidFor("party2")
	eq(c.cue.holder.alpha, 1, "shown for Nyra")
	W.combat = true
	W.units.party2 = "Brann"  -- Nyra left, Brann (also in the team) took party2: no attribute change
	eq(c.label, nil, "no names on the bar")
	fire("GROUP_ROSTER_UPDATE")
	eq(c.cue.holder.alpha, 0, "colour hidden: it would belong to the old member")
	eq(c.cue.container.boundTo, "Nyra", "no container change in combat")
	eq(c.attrs.unit, "party2", "same token, so the game fired no attribute change")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(c.cue.container.boundTo, "Brann", "colour rebound to the member it casts on")
	eq(c.cue.holder.alpha, 1, "shown again")
end)

test("a member moving to another token in combat: the cue follows only after combat", function()
	setup("MAGE", { 475 })
	W.combat = true
	W.units = { party1 = "Nyra", party2 = "Elya" }  -- swapped places
	fire("GROUP_ROSTER_UPDATE")
	for i = 1, 5 do
		local b = kid(i)
		if b and b.cue and b.attrs.unit and b.attrs.unit ~= "player" then
			local same = b.cue.container.boundTo == UnitName(b.attrs.unit)
			eq(same or b.cue.holder.alpha == 0, true, "a shown colour always belongs to the clicked member")
		end
	end
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	for i = 1, 5 do
		local b = kid(i)
		if b and b.cue and b.attrs.unit then
			eq(b.cue.container.boundTo, UnitName(b.attrs.unit), "rebound after combat")
			eq(b.cue.holder.alpha, 1, "shown again")
		end
	end
end)

test("settings: rows and bar switch off on their own", function()
	setup("MAGE", { 475 })
	HB.SetOption("dispelRows", false)
	for _, r in ipairs(HB.AllPartyRows()) do
		if r.dispelCue then eq(r.dispelCue.holder.alpha, 0, "row colours off") end
	end
	eq(kidFor("party1").cue.holder.alpha, 1, "bar still lit")
	HB.SetOption("decurseBar", false)
	eq(HaploBoxDecurseBar.shown, false, "bar hidden")
end)

test("bar off with row colours on, and the other way round", function()
	setup("MAGE", { 475 })
	local b = kidFor("party1")
	HB.SetOption("decurseBar", false)
	eq(b.cue.holder.alpha, 0, "hidden bar's colours stay off")
	local lit = 0
	for _, r in ipairs(HB.AllPartyRows()) do if r.dispelCue and r.unit and r.dispelCue.holder.alpha == 1 then lit = lit + 1 end end
	eq(lit >= 3, true, "rows still coloured")
	HB.SetOption("decurseBar", true)
	HB.SetOption("dispelRows", false)
	eq(kidFor("party1").cue.holder.alpha, 1, "bar lit")
	for _, r in ipairs(HB.AllPartyRows()) do if r.dispelCue then eq(r.dispelCue.holder.alpha, 0, "rows off") end end
end)

test("a client without aura containers still gets a working bar, without colours", function()
	W.noAuraContainer = true
	setup("MAGE", { 475 })
	W.noAuraContainer = nil
	local c = kidFor("party1")
	eq(cure(c, "1"), "Remove Lesser Curse", "the cure still works")
	eq(c.cue, nil, "no colour")
end)

test("switched off, the part makes no bar and touches no rows", function()
	setup("MAGE", { 475 }, { modules = { dispels = false } })
	eq(HaploBoxDecurseBar, nil, "no bar")
	for _, r in ipairs(HB.AllPartyRows()) do eq(r.dispelCue, nil, "no row cue") end
end)

test("bar squares: a class-coloured edge for whoever each one casts on", function()
	setup("MAGE", { 475 }, nil, { "Haplo", "Elya", "Nyra", "Brann" })
	local c = kidFor("party2")
	local mage = RAID_CLASS_COLORS.MAGE
	eq(c.border.color[1], mage.r, "class colour")
	eq(c.label, nil, "no name")
	local real = UnitClass
	UnitClass = function(u) if u == "party2" then return "Paladin", "PALADIN" end return real(u) end
	W.combat = true
	W.units.party2 = "Brann"   -- Nyra left, Brann (in the team) took party2: same token, in combat
	fire("GROUP_ROSTER_UPDATE")
	eq(c.border.color[1], RAID_CLASS_COLORS.PALADIN.r, "follows the swap in combat")
	W.combat = false
	UnitClass = function(u) if u == "party2" then return nil, nil end return real(u) end
	fire("GROUP_ROSTER_UPDATE")
	eq(c.border.color[1] + c.border.color[2] + c.border.color[3], 0, "the black neutral edge when unknown")
	UnitClass = real
end)

test("bar square size is a setting, applied out of combat", function()
	setup("MAGE", { 475 })
	local c = kidFor("party1")
	eq(c.width, 20, "default")
	W.combat = true
	HB.SetOption("decurseSize", "48")
	eq(c.width, 20, "waits in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(c.width, 48, "big squares")
	eq(HaploBoxDecurseBar.width, 10 * (48 + 2), "the bar fits them, members and pets")
	HB.SetOption("decurseSize", "128")
	eq(c.width, 128, "much bigger squares")
	eq(HaploBoxDecurseBar.width, 10 * (128 + 2), "the bar fits them too")
	HB.SetOption("decurseSize", "20")
end)

test("the decurse bar switching to a column and back keeps one anchor per square", function()
	setup("MAGE", { 475 })
	HB.SetOption("decurseVertical", true)
	HB.SetOption("decurseVertical", false)
	for i = 1, 3 do
		local c = kid(i)
		local n = 0
		for _ in pairs(c.anchors or {}) do n = n + 1 end
		eq(n, 1, "square " .. i)
	end
end)

-- ---------------------------------------------------------------- the Felhunter
-- W.petBook[id]: the pet's spellbook; W.petDead: the pet is dead
local function petApis()
	UnitIsDead = function(u) return u == "pet" and W.petDead == true end
	local known = C_SpellBook.IsSpellKnown
	C_SpellBook.IsSpellKnown = function(id, bank)
		if W.petBookError then error("not ready") end
		return known(id, bank)
	end
end
local function cureNames()
	local out = {}
	for _, c in ipairs(HB.Test.DispelPlan()) do out[#out + 1] = c.name end
	return table.concat(out, ",")
end

test("warlock: Devour Magic is a cure while the Felhunter is out", function()
	petApis()
	W.petBook = { [19505] = true, [19731] = true }
	setup("WARLOCK", {})
	W.units.pet = "Felhunter"
	fire("UNIT_PET", "player")
	eq(cureNames(), "Devour Magic", "the best known rank, by name")
	eq(HaploBoxDecurseBar ~= nil and HaploBoxDecurseBar.shown ~= false, true, "the bar shows")
	local c = kidFor("party1")
	eq(c.attrs.type1, "macro", "left click casts")
	eq(cure(c, "1"), "Devour Magic", "Devour Magic")
	clickWrap(c)
	eq(c.attrs.macrotext1:find("/stopcasting", 1, true), nil, "a pet's cure leaves the warlock's own cast alone")
	-- dismissed: the cure and the bar go, out of combat at once
	W.units.pet = nil
	fire("UNIT_PET", "player")
	eq(cureNames(), "", "no pet: no cure")
	eq(HaploBoxDecurseBar.shown, false, "no bar")
	-- summoned in combat: nothing changes until combat ends
	W.units.pet = "Felhunter"
	W.combat = true
	fire("UNIT_PET", "player")
	eq(HaploBoxDecurseBar.shown, false, "not in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HaploBoxDecurseBar.shown ~= false, true, "after combat")
	eq(cure(c, "1"), "Devour Magic", "casting Devour Magic")
end)

test("warlock: another pet, a dead one, an unreadable book or the player's book give no cure", function()
	petApis()
	W.petBook = { [19505] = true }
	setup("WARLOCK", {})
	W.units.pet = "Felhunter"
	fire("UNIT_PET", "player")
	eq(cureNames(), "Devour Magic", "the Felhunter")
	W.petBookError = true
	fire("PET_BAR_UPDATE")
	eq(cureNames(), "", "an unreadable pet book")
	W.petBookError = nil
	W.petBook = {}   -- the Imp: no Devour Magic in its book
	fire("UNIT_PET", "player")
	eq(cureNames(), "", "another pet")
	W.petBook = { [19505] = true }
	W.petDead = true
	fire("PET_BAR_UPDATE")
	eq(cureNames(), "", "a dead Felhunter")
	W.petDead, W.petBook = false, {}
	W.known[19505] = true   -- the player's spellbook alone does not count
	fire("PET_BAR_UPDATE")
	eq(cureNames(), "", "never from the player's book")
end)

test("unlock mode keeps a switched-off decurse bar shown through a redraw, and hides it after", function()
	setup("MAGE", { 475 })
	HB.SetOption("decurseBar", false)
	eq(HaploBoxDecurseBar.shown, false, "off: hidden")
	HB.Unlock.Open()
	eq(HaploBoxDecurseBar.shown, true, "shown to be placed")
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	eq(HaploBoxDecurseBar.shown, true, "a roster redraw keeps it shown")
	HB.Test.UpdateDispels()
	eq(HaploBoxDecurseBar.shown, true, "and so does any other redraw")
	HB.Unlock.Close()
	eq(HaploBoxDecurseBar.shown, false, "hidden again after unlock mode")
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	eq(HaploBoxDecurseBar.shown, false, "and stays hidden")
end)


test("a click on the bar stops the cast in progress first, like Decursive; the unit is read at the click", function()
	setup("DRUID", { 2782, 8946 })
	local c = kidFor("party1")
	eq(c.attrs.type1, "macro", "left: a macro")
	eq(c.attrs.spell1, nil, "no plain spell")
	eq(c.attrs["shift-type1"], nil, "no third cure: nothing")
	clickWrap(c)
	eq(c.attrs.macrotext1, "/stopcasting\n/cast [@party1,help][@party1,harm] Remove Curse", "left")
	eq(c.attrs.macrotext2, "/stopcasting\n/cast [@party1,help][@party1,harm] Cure Poison", "right")
	eq(c.attrs["shift-macrotext1"], nil, "an unused slot has no macro")
	W.combat = true
	c.attrs.unit = "party2"   -- the header moved the button in combat
	clickWrap(c)
	eq(c.attrs.macrotext1, "/stopcasting\n/cast [@party2,help][@party2,harm] Remove Curse", "follows the unit")
	c.attrs.unit = nil
	clickWrap(c)
	eq(c.attrs.macrotext1, nil, "no unit: no macro left over")
	W.combat = false
end)

test("stopping the cast is a setting; off casts the plain spell", function()
	setup("DRUID", { 2782, 8946 })
	local c = kidFor("party1")
	clickWrap(c)
	HB.SetOption("decurseStopCast", false)
	eq(c.attrs.type1, "spell", "off: the spell")
	eq(c.attrs.spell1, "Remove Curse", "by name")
	eq(c.attrs.macrotext1, nil, "the armed macro is gone")
	eq(c.attrs["hb-cure-1"], nil, "and its cure")
end)

test("a client that rejects the click wrap casts the plain spell", function()
	local was = SecureHandlerWrapScript
	SecureHandlerWrapScript = function() error("not on this client") end
	setup("DRUID", { 2782, 8946 })
	SecureHandlerWrapScript = was
	local c = kidFor("party1")
	eq(c.attrs.type1, "spell", "the spell")
	eq(c.attrs.spell1, "Remove Curse", "by name")
	eq(c.attrs["hb-cure-1"], nil, "no macro cure")
end)

-- the bar button's dispel texture options and its colour curve
local function barTexture(c)
	local ab = c.cue.container.slots.HB_DISPEL_Curse.button
	return ab.dispelTextures[1].options, ab
end
local function rgb(color) return color and color.a > 0 and (color.r .. "," .. color.g .. "," .. color.b) or nil end

test("the bar fills in the colour of the button that removes the effect, like Decursive, and shows the time", function()
	setup("DRUID", { 2782, 8946 })
	local opts, ab = barTexture(kidFor("party1"))
	eq(opts.style, Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset, "a filled square")
	local cv = opts.customDispelColorCurve
	assert(cv, "coloured by the curve, not the game's type colours")
	eq(cv.type, Enum.LuaCurveType.Step, "one colour per type")
	eq(rgb(cv.points[2]), "0.8,0,0", "curse: left click, red")
	eq(rgb(cv.points[4]), "0.3,0.3,0.8", "poison: right click, blue")
	eq(rgb(cv.points[1]), nil, "magic: no cure, nothing shown")
	eq(rgb(cv.points[0]), nil, "no type: nothing")
	assert(ab.durationCooldown, "the time left shows")
	eq(ab.durationCooldown.hideNumbers, false, "as numbers")
end)

test("a team row shows a removable effect as a thin edge in the game's colour of its type", function()
	setup("DRUID", { 2782, 8946 })
	local row = HB.AllPartyRows()[1]
	local rowAb = row.dispelCue.container.slots.HB_DISPEL_Curse.button
	eq(#rowAb.dispelTextures, 4, "four edges")
	for _, d in ipairs(rowAb.dispelTextures) do
		eq(d.options.style, Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset, "a flat strip the game tints")
		eq(d.options.customDispelColorCurve, nil, "in the type's colour")
		local w, h = d.texture:GetWidth(), d.texture:GetHeight()
		assert(w == 2 or h == 2, "thin: " .. tostring(w) .. "x" .. tostring(h))
	end
end)

test("without flat strips from the game, a team row falls back to the game's aura border", function()
	local was = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset
	Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset = nil
	setup("DRUID", { 2782, 8946 })
	Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset = was
	local rowAb = HB.AllPartyRows()[1].dispelCue.container.slots.HB_DISPEL_Curse.button
	eq(#rowAb.dispelTextures, 1, "one texture")
	eq(rowAb.dispelTextures[1].options.style, Enum.CustomAuraButtonDispelTypeTextureStyle.Border, "the game's border")
end)

test("a changed set of cures recolours the same curve the bar buttons were given", function()
	setup("DRUID", { 2782, 8946 })
	local opts = barTexture(kidFor("party1"))
	local cv = opts.customDispelColorCurve
	W.known = { [8946] = true }   -- Remove Curse forgotten: Cure Poison moves to the left button
	HB.Test.UpdateDispels()
	eq(barTexture(kidFor("party1")).customDispelColorCurve, cv, "the same curve object")
	eq(rgb(cv.points[4]), "0.8,0,0", "poison: now left click, red")
	eq(rgb(cv.points[2]), nil, "curse: no cure any more")
end)

test("tooltip lines take the button colours only when the bar uses them", function()
	setup("DRUID", { 2782, 8946 })
	local c = kidFor("party1")
	GameTooltip = GameTooltip or CreateFrame("GameTooltip", "GameTooltip")
	local lines = {}
	GameTooltip.AddLine = function(_, text, r, g, b) lines[#lines + 1] = { text = text, rgb = (r or 1) .. "," .. (g or 1) .. "," .. (b or 1) } end
	c.scripts.OnEnter(c)
	eq(lines[2].rgb, "0.8,0,0", "left click line in red")
end)

test("a client without colour curves keeps the game's colours and a plain tooltip", function()
	local was = C_CurveUtil
	C_CurveUtil = nil
	setup("DRUID", { 2782, 8946 })
	local c = kidFor("party1")
	GameTooltip = GameTooltip or CreateFrame("GameTooltip", "GameTooltip")
	local lines = {}
	GameTooltip.AddLine = function(_, text, r, g, b) lines[#lines + 1] = { text = text, rgb = (r or 1) .. "," .. (g or 1) .. "," .. (b or 1) } end
	c.scripts.OnEnter(c)
	C_CurveUtil = was
	eq(lines[2].rgb, "1,1,1", "no curves: plain white")
	eq(barTexture(c).customDispelColorCurve, nil, "and the game's own colours")
end)

test("a cure that is only in the spellbook counts", function()
	setup("MAGE", {})
	W.inBook = { [475] = true }
	local names = {}
	for _, c in ipairs(HB.Test.DispelPlan()) do names[#names + 1] = c.name end
	eq(table.concat(names, ","), "Remove Lesser Curse", "in the book")
	W.inBook = nil
end)

local function petKid(unit)
	local h = HaploBoxDecursePetHeader
	for i = 1, 5 do
		local c = h and h.attrs["child" .. i]
		if c and c.shown ~= false and c.attrs and c.attrs.unit == unit then return c end
	end
end

test("team pets get their own buttons after the members, with the same cures", function()
	setup("MAGE", { 475 })
	eq(petKid("partypet1"), nil, "no pet yet")
	W.units.partypet1 = "Wolfie"
	fire("UNIT_PET", "party1")
	local p = petKid("partypet1")
	eq(p ~= nil, true, "a button for the hunter's pet")
	eq(HaploBoxDecursePetHeader.attrs.nameList, bar().attrs.nameList, "the team members' pets only")
	eq(HaploBoxDecursePetHeader.point[2], bar(), "anchored to the members")
	eq(HaploBoxDecursePetHeader.point[3], "TOPRIGHT", "after the last member in a row")
	eq(cure(p, "1"), cure(kidFor("player"), "1"), "the same cure as the members'")
	clickWrap(p)
	eq(p.attrs.macrotext1, "/stopcasting\n/cast [@partypet1,help][@partypet1,harm] " .. cure(p, "1"), "cast on the pet")
	eq(p.cue.container.unit, "partypet1", "its colour is for the pet")
	eq(p.cue.holder.alpha, 1, "shown")
	HB.SetOption("decurseVertical", true)
	eq(HaploBoxDecursePetHeader.point[3], "BOTTOMLEFT", "under the members in a column")
end)

test("pets off: their buttons go, the members stay", function()
	setup("MAGE", { 475 })
	W.units.partypet1 = "Wolfie"
	fire("UNIT_PET", "party1")
	local p = petKid("partypet1")
	local wide = HaploBoxDecurseBar.width
	HB.SetOption("decursePets", false)
	eq(HaploBoxDecursePetHeader.shown, false, "the pets' header hidden")
	eq(p.cue.holder.alpha, 0, "no pet colour")
	eq(HaploBoxDecurseBar.width, wide / 2, "the bar is five squares long")
	eq(kidFor("party1").cue.holder.alpha, 1, "the members keep theirs")
	HB.SetOption("decursePets", true)
	eq(HaploBoxDecursePetHeader.shown, true, "back")
	eq(p.cue.holder.alpha, 1, "coloured again")
end)

test("another pet behind the same token in combat hides that colour until combat ends", function()
	setup("MAGE", { 475 })
	W.units.partypet1 = "Wolfie"
	fire("UNIT_PET", "party1")
	local p = petKid("partypet1")
	eq(p.cue.container.boundTo, "Wolfie", "bound to the pet")
	W.combat = true
	W.units.partypet1 = "Cat"
	fire("UNIT_PET", "party1")
	eq(p.cue.holder.alpha, 0, "hidden: it would belong to the old pet")
	eq(p.cue.container.boundTo, "Wolfie", "no container change in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(p.cue.container.boundTo, "Cat", "rebound after combat")
	eq(p.cue.holder.alpha, 1, "shown again")
end)

test("decurse edges survive shrinking the client in combat", function()
	W.screenH = 1440
	setup("MAGE", { 475 }, { decurseSize = "80" })
	local c = kidFor("party1")
	W.combat = true
	W.screenH = 348
	c.scale = 0.75
	fire("DISPLAY_SIZE_CHANGED")
	local px = 768 / 348 / c.scale
	near(c.inner.points.BOTTOMRIGHT[5], px, "bottom inset is one physical pixel")
	near(c.inner.points.TOPLEFT[4], px, "left inset matches")
	eq(c.border.snap, false, "outer edge is unsnapped")
	eq(c.inner.snap, false, "inner edge is unsnapped")
	eq(c.cue.holder.points.BOTTOMRIGHT[2], c.inner, "cue follows the inset")
	eq(c.width, 80, "secure click target unchanged")
	W.screenH = 1440
	fire("DISPLAY_SIZE_CHANGED")
	near(c.inner.points.BOTTOMRIGHT[5], 3 * 768 / 1440, "large client restores a thicker class edge")
end)

test("a name update outside the group does not redo the cures; a group member's does", function()
	setup("PRIEST", { 527 })
	eq(#HB.Test.DispelPlan(), 1, "one cure")
	W.known[528] = true   -- learned, no spell event yet
	fire("UNIT_NAME_UPDATE", "nameplate1")
	eq(cure(kid(1), "2"), nil, "a nameplate's name: the bar is not redone")
	fire("UNIT_NAME_UPDATE", "party1")
	assert(cure(kid(1), "2") ~= nil, "a group member's name: the bar is redone with the second cure")
end)
