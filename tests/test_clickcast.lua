-- Click-casting on HaploBox frames: bindings per character, Clique hand-over, combat.

local function rowFor(unit)
	for i = 1, 10 do
		local r = _G["HaploBoxPartyRow" .. i]
		if r and r.unit == unit then return r end
	end
	error("no row for " .. unit)
end

-- A stand-in for Clique's ClickCastFrames: register and unregister like a real owner,
-- changing the click edge and writing its own attribute.
local function fakeClique()
	local reg, log = {}, {}
	ClickCastFrames = setmetatable({}, {
		__index = function(_, f) return reg[f] end,
		__newindex = function(_, f, v)
			if v then
				log[#log + 1] = "register:" .. tostring(f.clicks)
				reg[f] = true
				f:RegisterForClicks("AnyDown")
				f:SetAttribute("ctrl-type3", "clique")
			elseif reg[f] then
				log[#log + 1] = "unregister"
				reg[f] = nil
				f:SetAttribute("ctrl-type3", nil)   -- its attributes go; the edge stays
			end
		end,
	})
	return reg, log
end

local function setup(binds, db, opts)
	opts = opts or {}
	HaploBoxCharDB = binds and { clickBindings = binds } or nil
	if opts.clique ~= false then fakeClique() else ClickCastFrames = nil end
	party("Elya", "Nyra")
	W.combat = opts.combat
	login(db or {}, standardTeam("Haplo"))
	return rowFor("party1")
end

test("no bindings: rows target on left click and stay with Clique", function()
	local r = setup()
	eq(r.attrs.type1, "target", "left targets")
	eq(ClickCastFrames[r], true, "Clique has the row")
	eq(r.attrs["shift-type2"], nil, "nothing of ours")
end)

test("a spell binding takes the rows from Clique, then writes the spell", function()
	local r = setup()
	eq(r.attrs["ctrl-type3"], "clique", "Clique bound it")
	local e = HB.AddClickBinding(2, "shift", "spell", "Renew")
	eq(e.mods, "shift-", "modifier cleaned")
	eq(ClickCastFrames[r], nil, "Clique let go of the row")
	eq(r.attrs["ctrl-type3"], nil, "Clique's attribute gone")
	eq(r.attrs["shift-type2"], "spell", "our type")
	eq(r.attrs["shift-spell2"], "Renew", "our spell")
	eq(r.attrs.type1, "target", "plain left still targets")
	eq(r.clicks, "AnyUp", "HaploBox's own click edge back")
end)

test("removing the last binding hands the frames back to Clique as they were", function()
	local r = setup({ { button = 2, mods = "shift-", kind = "spell", value = "Renew" } })
	eq(r.attrs["shift-spell2"], "Renew", "bound on load")
	HB.RemoveClickBinding(1)
	eq(r.attrs["shift-type2"], nil, "our type cleared")
	eq(r.attrs["shift-spell2"], nil, "our spell cleared")
	eq(r.attrs.type1, "target", "left target restored")
	eq(ClickCastFrames[r], true, "Clique owns it again")
	eq(r.attrs["ctrl-type3"], "clique", "with its own bindings")
	eq(r.clicks, "AnyDown", "and the edge Clique chose")
end)

test("hand-back gives Clique the frame with the AnyUp baseline", function()
	HaploBoxCharDB = { clickBindings = { { button = 2, mods = "", kind = "spell", value = "Renew" } } }
	local _, log = fakeClique()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	local r = rowFor("party1")
	r:RegisterForClicks("AnyDown")   -- something changed the edge meanwhile
	HB.Test.ClearClickBindings()
	local saw = false
	for _, l in ipairs(log) do if l == "register:AnyUp" then saw = true end end
	eq(saw, true, "Clique got the frame at AnyUp")
end)

test("cold load with saved bindings never gives the rows to Clique", function()
	local _, log = fakeClique()
	HaploBoxCharDB = { clickBindings = { { button = 1, mods = "ctrl-", kind = "spell", value = "Heal" } } }
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	local r = rowFor("party1")
	eq(#log, 0, "no register or unregister")
	eq(r.attrs["ctrl-spell1"], "Heal", "bound")
	HaploBoxCharDB = nil
end)

test("plain table first, Clique later: the rows are not in the table it reads", function()
	ClickCastFrames = nil
	HaploBoxCharDB = { clickBindings = { { button = 2, mods = "", kind = "spell", value = "Renew" } } }
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	local r = rowFor("party1")
	eq(ClickCastFrames == nil or ClickCastFrames[r] == nil, true, "not listed for an addon loading later")
	eq(r.attrs.spell2, "Renew", "bound")
end)

test("an edit in combat is saved at once and applied when combat ends", function()
	local r = setup()
	W.combat = true
	HB.AddClickBinding(2, "", "spell", "Renew")
	eq(#HB.ClickBindings(), 1, "saved")
	eq(r.attrs.spell2, nil, "not written in combat")
	eq(ClickCastFrames[r], true, "ownership unchanged in combat")
	eq(printedMatching("applies after combat"), 1, "says so")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(r.attrs.spell2, "Renew", "written after combat")
	eq(ClickCastFrames[r], nil, "taken after combat")
end)

test("a reload in combat with saved bindings applies them when combat ends", function()
	HaploBoxCharDB = { clickBindings = { { button = 2, mods = "", kind = "spell", value = "Renew" } } }
	fakeClique()
	party("Elya", "Nyra")
	W.combat = true
	login({}, standardTeam("Haplo"))
	eq(HB.Test.ClickCastPending(), true, "waiting for the end of combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	local r = rowFor("party1")
	eq(r.attrs.spell2, "Renew", "written after combat")
	eq(ClickCastFrames[r], nil, "never left with Clique")
end)

test("module off: rows go to Clique as today and nothing of ours is written", function()
	local r = setup({ { button = 2, mods = "", kind = "spell", value = "Renew" } }, { modules = { clickcast = false } })
	eq(ClickCastFrames[r], true, "Clique has the row")
	eq(r.attrs.spell2, nil, "no binding")
	eq(r.attrs.type1, "target", "left targets")
end)

test("one binding per button and modifiers; bad saved entries are dropped", function()
	setup({
		{ button = 2, mods = "shift-", kind = "spell", value = "Renew" },
		{ button = 9, mods = "", kind = "spell", value = "Heal" },
		{ button = 1, mods = "meta-", kind = "spell", value = "Heal" },
		{ button = 1, mods = "", kind = "trade", value = "x" },
		{ button = 1, mods = "", kind = "spell", value = "   " },
		"junk",
	})
	eq(#HB.ClickBindings(), 1, "only the good one kept")
	HB.AddClickBinding(2, "Shift", "spell", "Flash Heal")
	local l = HB.ClickBindings()
	eq(#l, 1, "same button and modifiers replaced")
	eq(l[1].value, "Flash Heal", "the later one")
	eq(rowFor("party1").attrs["shift-spell2"], "Flash Heal", "applied")
end)

test("a left-click binding replaces targeting until it is removed", function()
	local r = setup()
	HB.AddClickBinding(1, "", "spell", "Flash Heal")
	eq(r.attrs.type1, "spell", "left casts")
	eq(r.attrs.spell1, "Flash Heal", "the spell")
	HB.RemoveClickBinding(1)
	eq(r.attrs.type1, "target", "left targets again")
end)

test("macro bindings go through the game's macro handler", function()
	local r = setup()
	HB.AddClickBinding(3, "alt-ctrl", "macro", "/cast [@mouseover] Renew")
	eq(r.attrs["alt-ctrl-type3"], "macro", "macro type")
	eq(r.attrs["alt-ctrl-macrotext3"], "/cast [@mouseover] Renew", "the text")
end)

test("the command adds, lists, removes and clears", function()
	local r = setup()
	SlashCmdList.HAPLOBOX("click add 2 ctrl-shift- spell Renew")
	eq(r.attrs["ctrl-shift-spell2"], "Renew", "added")
	SlashCmdList.HAPLOBOX("click add 4 macro /cast Heal")
	eq(r.attrs.macrotext4, "/cast Heal", "macro added")
	SlashCmdList.HAPLOBOX("click add 7 spell Heal")
	eq(printedMatching("use a button 1%-5"), 1, "bad button refused")
	SlashCmdList.HAPLOBOX("click list")
	eq(printedMatching("1%. Ctrl%+Shift%+Right: Renew"), 1, "listed")
	SlashCmdList.HAPLOBOX("click remove 1")
	eq(r.attrs["ctrl-shift-spell2"], nil, "removed")
	SlashCmdList.HAPLOBOX("click clear")
	eq(#HB.ClickBindings(), 0, "cleared")
	eq(ClickCastFrames[r], true, "back with Clique")
end)

test("Blizzard interaction bindings: a button kept as itself is no conflict, a real remap is named", function()
	C_ClickBindings = {
		GetProfileInfo = function() return {
			{ type = 3, actionID = 1, button = "LeftButton", modifiers = 0 },
			{ type = 3, actionID = 2, button = "RightButton", modifiers = 0 },
			{ type = 0, actionID = 0, button = "MiddleButton", modifiers = 0 },
		} end,
		GetEffectiveInteractionButton = function(b) return b == "RightButton" and "LeftButton" or b end,
	}
	GetStringFromModifiers = function() return "" end
	setup()
	HB.AddClickBinding(1, "", "spell", "Flash Heal")
	HB.AddClickBinding(3, "", "spell", "Renew")
	eq(printedMatching("Left"), 0, "the default left target maps to itself: nothing to say")
	eq(printedMatching("Middle"), 0, "None is ignored")
	HB.AddClickBinding(2, "", "spell", "Heal")
	eq(printedMatching("turn Right into LeftButton"), 1, "a real remap is named")
	C_ClickBindings, GetStringFromModifiers = nil, nil
end)

test("the click-binding window closing checks again; opening does not", function()
	local rows = {}
	C_ClickBindings = { GetProfileInfo = function() return rows end }
	GetStringFromModifiers = function(m) return m == 1 and "SHIFT-" or "" end
	setup()
	HB.AddClickBinding(2, "shift", "spell", "Renew")
	rows = { { type = 1, actionID = 2061, button = "RightButton", modifiers = 1 } }
	fire("CLICKBINDINGS_SET_HIGHLIGHTS_SHOWN", true)
	eq(printedMatching("wins over"), 0, "not while the window opens")
	fire("CLICKBINDINGS_SET_HIGHLIGHTS_SHOWN", false)
	eq(printedMatching("wins over"), 1, "when it closes")
	C_ClickBindings, GetStringFromModifiers = nil, nil
end)

test("clear in combat says it waits, and the frames go back after combat", function()
	local r = setup({ { button = 2, mods = "", kind = "spell", value = "Renew" } })
	W.combat = true
	SlashCmdList.HAPLOBOX("click clear")
	eq(printedMatching("are back with"), 0, "does not claim the hand-back yet")
	eq(printedMatching("applies after combat"), 1, "says it waits")
	SlashCmdList.HAPLOBOX("click list")
	eq(printedMatching("changes apply after combat"), 1, "the empty list still shows the wait")
	eq(ClickCastFrames[r], nil, "still HaploBox's in combat")
	eq(r.attrs.spell2, "Renew", "binding still in place in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(ClickCastFrames[r], true, "back with Clique")
	eq(r.attrs.spell2, nil, "ours cleared")
end)

test("Blizzard's click binding on the same button is named as the winner", function()
	C_ClickBindings = { GetProfileInfo = function()
		return { { type = 1, actionID = 2061, button = "RightButton", modifiers = 1 } }
	end }
	GetStringFromModifiers = function(m) return m == 1 and "SHIFT-" or "" end
	setup()
	HB.AddClickBinding(2, "shift", "spell", "Renew")
	eq(printedMatching("Blizzard's click binding on Shift%+Right wins"), 1, "told")
	SlashCmdList.HAPLOBOX("click list")
	eq(printedMatching("Blizzard wins"), 1, "marked in the list")
	C_ClickBindings, GetStringFromModifiers = nil, nil
end)

test("a new row made later gets the bindings", function()
	setup({ { button = 2, mods = "", kind = "spell", value = "Renew" } })
	party("Elya", "Nyra", "Brann")
	HaploBoxTeam.order = { "Haplo", "Elya", "Nyra", "Brann" }
	fire("GROUP_ROSTER_UPDATE")
	advance(0)   -- the layout runs on the next frame
	local b = rowFor("party3")
	eq(b.attrs.spell2, "Renew", "bound")
	eq(ClickCastFrames[b], nil, "not given to Clique")
end)

test("the settings editor adds, shows, and removes bindings, and says when they wait", function()
	local r = setup()
	HB.OpenOptions("clickcast")
	local ed = HB.Test.SettingControls.clickEditor[1]
	eq(ed.pick.choiceText[false], "no bindings: a left click targets", "empty list shown")
	local function choose(d, value)
		d.scripts.OnClick(d)                 -- opens the menu
		local menu = HB.UI.OpenMenu()
		for _, row in ipairs(menu.rows) do
			if row.shown ~= false and row.value == value then row.scripts.OnClick(row) return end
		end
		error("no choice " .. tostring(value))
	end
	choose(ed.button, 2)
	choose(ed.mods, "shift-")
	choose(ed.kind, "spell")
	eq(ed.mods.label.text, "Shift", "the closed box names the choice")
	ed.value:SetText("Renew")
	ed.add.scripts.OnClick(ed.add)
	eq(r.attrs["shift-spell2"], "Renew", "added from the editor")
	eq(ed.pick.label.text, "1. Shift+Right: Renew", "the closed box shows the binding")
	choose(ed.pick, 1)
	eq(ed.pick.value, 1, "picked through the menu")
	ed.value:SetText("")
	ed.add.scripts.OnClick(ed.add)
	eq(ed.status.text:find("use a button") ~= nil, true, "an empty name is refused with the reason")
	W.combat = true
	choose(ed.button, 3)
	ed.value:SetText("Heal")
	ed.add.scripts.OnClick(ed.add)
	eq(ed.status.text:find("Changes apply when combat ends") ~= nil, true, "says it waits")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(ed.status.text:find("Changes apply") == nil, true, "the open editor drops the wait at once")
	choose(ed.pick, 1)
	ed.remove.scripts.OnClick(ed.remove)
	eq(r.attrs["shift-spell2"], nil, "removed from the editor")
	eq(r.attrs["shift-spell3"], "Heal", "the other one stays")
end)

test("the editor shows Blizzard's mark before a long macro", function()
	C_ClickBindings = { GetProfileInfo = function()
		return { { type = 2, actionID = 1, button = "MiddleButton", modifiers = 0 } }
	end }
	GetStringFromModifiers = function() return "" end
	setup()
	HB.AddClickBinding(3, "", "macro", "/cast [@mouseover,help,nodead] Renew; [@target] Renew; Lesser Heal")
	HB.OpenOptions("clickcast")
	local ed = HB.Test.SettingControls.clickEditor[1]
	local t = ed.pick.label.text
	eq(t:find("^1%. %[Blizzard wins%] Middle: macro") ~= nil, true, "mark first: " .. t)
	eq(#t <= 70, true, "shortened")
	C_ClickBindings, GetStringFromModifiers = nil, nil
end)

test("Target on any button and keys: a macro on the hovered row; right click opens the menu", function()
	local r = setup({ { button = 1, mods = "shift-", kind = "target" } })
	eq(r.attrs["shift-type1"], "macro", "a macro, which the game runs on any click")
	eq(r.attrs["shift-macrotext1"], "/target [@mouseover,exists]", "only the hovered row")
	eq(r.attrs["*type2"], "togglemenu", "right click: the menu")
	SlashCmdList.HAPLOBOX("click add 3 ctrl- target")
	eq(r.attrs["ctrl-macrotext3"], "/target [@mouseover,exists]", "from /hb click")
	eq(HB.DescribeClickBinding(HB.ClickBindings()[2]), "Ctrl+Middle: Target", "described")
end)

test("Target on the plain left click keeps the game's own target action", function()
	local r = setup({ { button = 1, mods = "", kind = "target" } })
	eq(r.attrs.type1, "target", "native target (spell and item cursors still drop on the unit)")
	eq(r.attrs.macrotext1, nil, "no macro")
end)

test("Menu: Shift+Right opens the row's unit menu while plain right casts Renew", function()
	local r = setup()
	local opened = {}
	UnitPopup_OpenMenu = function(which, ctx) opened[#opened + 1] = { which = which, unit = ctx.unit, owner = ctx.ownerFrame } end
	HB.AddClickBinding(2, "", "spell", "Renew")
	local e = HB.AddClickBinding(2, "shift", "menu")
	eq(e.kind, "menu", "a menu binding")
	eq(HB.DescribeClickBinding(e), "Shift+Right: Menu", "described")
	eq(r.attrs.type2, "spell", "plain right: the spell")
	eq(r.attrs["shift-type2"], "hbmenu", "shift right: our menu type")
	eq(type(rawget(r, "hbmenu")), "function", "the game finds it by the type name")
	r.hbmenu(r, "party1", "RightButton")
	eq(opened[1].which, "PARTY", "the party member's menu")
	eq(opened[1].unit, "party1", "for that unit")
	eq(opened[1].owner, r, "on the row")
	r.hbmenu(r, "player", "RightButton")
	eq(opened[2].which, "SELF", "own menu on the player's row")
	UnitPopup_OpenMenu = nil
end)

test("Menu on a unit whose comparison the game hides: never the player's own menu", function()
	local r = setup()
	local opened = {}
	UnitPopup_OpenMenu = function(which, ctx) opened[#opened + 1] = { which = which, unit = ctx.unit } end
	HB.AddClickBinding(2, "shift", "menu")
	W.units.targettarget, W.restrictedMap = "Elya", true
	r.hbmenu(r, "targettarget", "RightButton")
	eq(#opened, 1, "a player still gets a menu")
	eq(opened[1].which, "PARTY", "by what can be read of it, not SELF")
	local isPlayer = UnitIsPlayer
	UnitIsPlayer = function() return false end
	r.hbmenu(r, "targettarget", "RightButton")
	eq(#opened, 1, "no kind for a unit that matches nothing readable, and no error")
	eq(#W.reported, 0, "nothing reported")
	UnitIsPlayer, UnitPopup_OpenMenu, W.restrictedMap, W.secrets, W.units.targettarget = isPlayer, nil, nil, nil, nil
end)

test("Menu by slash and from the spellbook panel", function()
	setup()
	SlashCmdList.HAPLOBOX("click add 2 shift- menu")
	eq(HB.ClickBindings()[1].kind, "menu", "slash")
	eq(HB.ClickBindings()[1].mods, "shift-", "with shift")
end)

test("a real reload keeps this character's saved table and fields; a broken one is replaced", function()
	local saved = { clickBindings = { { button = 2, mods = "", kind = "spell", value = "Renew" } }, clickBindHint = true }
	HaploBoxCharDB = saved
	fakeClique()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	eq(HaploBoxCharDB, saved, "the same table")
	eq(HaploBoxCharDB.clickBindHint, true, "other fields kept")
	eq(HaploBoxCharDB.clickBindings[1].value, "Renew", "bindings kept")
	HaploBoxCharDB = "broken"
	login({}, standardTeam("Haplo"))
	eq(type(HaploBoxCharDB), "table", "a table again")
end)

-- ---------------------------------------------------------------- Blizzard's unit frames
-- A Blizzard unit frame as SecureUnitButton_OnLoad leaves it: wildcard target and menu.
local function blizz(name, extra)
	local f = CreateFrame("Button", name)
	f.attrs = { ["*type1"] = "target", ["*type2"] = "menu", unit = "player" }
	for k, v in pairs(extra or {}) do f.attrs[k] = v end
	return f
end
local function cliqueAddon(on)
	W.cliqueLoaded = on
	C_AddOns = C_AddOns or {}
	C_AddOns.IsAddOnLoaded = function(n) return n == "Clique" and W.cliqueLoaded == true end
end

test("Blizzard's frames get the bindings over their own defaults, and get them back as they were", function()
	cliqueAddon(false)
	local player = blizz("PlayerFrame", { ["shift-type2"] = "focus" })
	local member = blizz("CompactPartyFrameMember1")
	setup(nil, nil, { clique = false })
	HB.AddClickBinding(2, "shift", "spell", "Renew")
	HB.AddClickBinding(3, "", "menu")
	eq(player.attrs["shift-type2"], "spell", "player frame: our spell")
	eq(player.attrs["shift-spell2"], "Renew", "Renew")
	eq(member.attrs["shift-type2"], "spell", "party frame too")
	eq(player.attrs["*type1"], "target", "Blizzard's target untouched")
	eq(player.attrs["*type2"], "menu", "Blizzard's menu untouched")
	eq(player.attrs.type3, "hbmenu", "Menu on the middle button")
	eq(type(player.hbmenu), "function", "with our helper")
	HB.Test.ClearClickBindings()
	eq(player.attrs["shift-type2"], "focus", "the frame's own value back")
	eq(player.attrs["shift-spell2"], nil, "our spell gone")
	eq(member.attrs["shift-type2"], nil, "party frame clean")
	eq(player.attrs.type3, nil, "Menu gone")
	eq(player.hbmenu, nil, "helper gone")
	eq(player.attrs["*type2"], "menu", "Blizzard's menu still there")
end)

test("Clique loaded: Blizzard's frames stay Clique's; Clique loading later gets them back, keeping what it wrote", function()
	cliqueAddon(true)
	local player = blizz("PlayerFrame")
	local r = setup({ { button = 2, mods = "shift-", kind = "spell", value = "Renew" } }, nil, { clique = false })
	eq(player.attrs["shift-type2"], nil, "untouched while Clique is loaded")
	eq(r.attrs["shift-type2"], "spell", "our rows still bound")
	-- next session without Clique, then Clique loads late and writes the same key
	cliqueAddon(false)
	HB.Test.ApplyClickCast()
	eq(player.attrs["shift-type2"], "spell", "bound without Clique")
	player.attrs["shift-spell2"] = "Clique's spell"
	cliqueAddon(true)
	fire("ADDON_LOADED", "Clique")
	eq(player.attrs["shift-type2"], nil, "our key back to what it was")
	eq(player.attrs["shift-spell2"], "Clique's spell", "Clique's write kept")
end)

test("party and raid frames the game sets up later are bound, also in combat after it ends; never nameplates", function()
	cliqueAddon(false)
	CompactUnitFrame_SetUnit = function(f, unit) f.attrs.unit = unit end
	setup({ { button = 1, mods = "ctrl-", kind = "spell", value = "Renew" } }, nil, { clique = false })
	local raid = blizz("CompactRaidFrame45")
	raid.attrs.unit = nil
	CompactUnitFrame_SetUnit(raid, nil)
	eq(raid.attrs["ctrl-type1"], "spell", "bound before it has a unit")
	CompactUnitFrame_SetUnit(raid, "raid12")
	eq(raid.attrs["ctrl-spell1"], "Renew", "still bound with its unit")
	local plate = blizz("NamePlate1UnitFrame")
	CompactUnitFrame_SetUnit(plate, "nameplate1")
	eq(plate.attrs["ctrl-type1"], nil, "a nameplate is never touched")
	W.combat = true
	local late = blizz("CompactRaidGroup2Member3")
	CompactUnitFrame_SetUnit(late, "raid8")
	eq(late.attrs["ctrl-type1"], nil, "nothing in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(late.attrs["ctrl-type1"], "spell", "bound when combat ends")
end)

test("party rows shown later and their pet frames are bound", function()
	cliqueAddon(false)
	local active = {}
	PartyFrame = CreateFrame("Frame", "PartyFrame")
	PartyFrame.protectedTree = true   -- the game's holds secure party member buttons
	PartyFrame.PartyMemberFramePool = { EnumerateActive = function() local i = 0 return function() i = i + 1 return active[i] end end }
	PartyFrame.InitializePartyMemberFrames = function() end
	setup({ { button = 2, mods = "alt-", kind = "spell", value = "Renew" } }, nil, { clique = false })
	local row = blizz(nil)
	row.PetFrame = blizz(nil)
	active[1] = row
	PartyFrame:InitializePartyMemberFrames()
	eq(row.attrs["alt-type2"], "spell", "the shown party row")
	eq(row.PetFrame.attrs["alt-type2"], "spell", "its pet frame")
end)

test("the setting turns Blizzard's frames off and on, waiting for the end of combat", function()
	cliqueAddon(false)
	local target = blizz("TargetFrame")
	setup({ { button = 2, mods = "shift-", kind = "spell", value = "Renew" } }, nil, { clique = false })
	eq(target.attrs["shift-type2"], "spell", "on by default")
	W.combat = true
	HB.SetOption("clickBlizzard", false)
	eq(target.attrs["shift-type2"], "spell", "not in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(target.attrs["shift-type2"], nil, "off after combat")
	local r = rowFor("party1")
	eq(r.attrs["shift-type2"], "spell", "our rows keep theirs")
	HB.SetOption("clickBlizzard", true)
	eq(target.attrs["shift-type2"], "spell", "on again")
end)

test("another addon's helper of the same name on a Blizzard frame: no Menu there, spells still bound, helper kept", function()
	cliqueAddon(false)
	local player = blizz("PlayerFrame")
	local theirs = function() end
	player.hbmenu = theirs
	setup(nil, nil, { clique = false })
	HB.AddClickBinding(2, "shift", "spell", "Renew")
	HB.AddClickBinding(3, "", "menu")
	eq(player.attrs.type3, nil, "no Menu type on this frame")
	eq(player.attrs["shift-type2"], "spell", "the spell is bound")
	eq(player.hbmenu, theirs, "their helper stays")
	-- the helper appears after ours was bound: Menu is released at the next pass
	local target = blizz("TargetFrame")
	HB.Test.ApplyClickCast()
	eq(target.attrs.type3, "hbmenu", "Menu on a frame without one")
	target.hbmenu = theirs
	HB.Test.ApplyClickCast()
	eq(target.attrs.type3, nil, "released once theirs is there")
	HB.Test.ClearClickBindings()
	eq(player.hbmenu, theirs, "theirs survives the release")
	eq(target.hbmenu, theirs, "on both frames")
end)
