-- HaploBox action bars: the game's action slots, paged like the game's main bar, keys
-- taken from the game's bindings.

-- the game's bars, each with a button, under UIParent
local GAME = { "MainActionBar", "OverrideActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
	"MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "PetActionBar", "PossessActionBar" }
local function gameBars()
	for _, n in ipairs(GAME) do
		local f = CreateFrame("Frame", n, UIParent)
		_G[n] = f
		f.button = CreateFrame("CheckButton", n .. "Button1", f)
	end
	-- the game's micro menu: in a skinned vehicle it moves onto the vehicle bar
	MicroMenu = CreateFrame("Frame", "MicroMenu", UIParent)
	function MicroMenu:OverrideMicroMenuPosition(parent, anchor, anchorTo, relAnchor, x, y)
		self:SetParent(parent)
		self:ClearAllPoints()
		self:SetPoint(anchor, anchorTo, relAnchor, x, y)
	end
end
local function away(name) return _G[name]:GetParent() ~= UIParent end

local function start(db, class)
	gameBars()
	W.class = class
	party("Elya", "Nyra")
	db = db or {}
	if db.modules == nil then db.modules = { actionbars = true } end
	login(db, standardTeam("Haplo"))
	if db.modules.actionbars then assert(HB.GetModule("actionbars").enabled, "action bars did not start") end
end

local function btn(bar, i) return _G["HaploBoxAction" .. bar .. i] end
local function page() evalStates() return HaploBoxActionBarmain.attrs.actionpage end

test("switched off (the default): no bars, no key taken", function()
	W.bindings = { ACTIONBUTTON1 = { "1" } }
	start({ modules = {} })
	eq(HaploBoxActionBarmain, nil, "no main bar")
	eq(W.overrides, nil, "no override binding")
end)

test("each bar casts the game's slots: the main bar pages, the others sit on the game's pages", function()
	start()
	eq(actionSlotOf(btn("main", 1)), 1, "main 1: slot 1")
	eq(actionSlotOf(btn("main", 12)), 12, "main 12: slot 12")
	eq(actionSlotOf(btn("bottomleft", 1)), 61, "bottom left: page 6")
	eq(actionSlotOf(btn("bottomright", 12)), 60, "bottom right: page 5")
	eq(btn("main", 1).attrs.type, "action", "secure action buttons")
	eq(btn("main", 1).onClickFrom, "SecureActionButton_OnClick", "a click casts: the secure click, not the flyout's")
	eq(btn("bottomleft", 1).onClickFrom, "SecureActionButton_OnClick", "a fixed bar's click casts too")
	for _, b in ipairs({ btn("main", 1), btn("bottomleft", 1) }) do
		eq(b.attrs.checkselfcast and b.attrs.checkfocuscast and b.attrs.checkmouseovercast, true,
			"self-cast, focus-cast and mouseover-cast as the game's buttons")
		eq(b.attrs.typerelease, "actionrelease", "a held key's release reaches the game")
	end
	eq(btn("bottomleft", 1).id or 0, 0, "fixed bars keep ID 0, the game reads their slot")
	eq(btn("main", 1).width, 45, "the template's own size is kept")
	eq(math.abs(btn("main", 1).scale * 45 - 36) < 0.001, true, "scaled to a 36 tile")
	eq(HaploBoxActionBarright, nil, "bars switched off are not made")
end)

-- what a click on the button casts at: "player", or nil (the game's own pick)
local function castAt(b)
	runClickWrap(b)
	return b.attrs.unit
end

test("Auto Self Cast: a helpful spell or item with no friendly target is cast on yourself", function()
	W.cvars = { autoSelfCast = true }
	W.helpful, W.harmful = { [774] = true, [5512] = true, [20473] = true, [7] = true }, { [20473] = true, [7] = true }
	W.actions = { [1] = { spell = 774 }, [2] = { spell = 5176 }, [3] = { item = 5512 }, [4] = { kind = "macro" },
		[6] = { spell = 20473 }, [7] = { item = 7 }, [61] = { spell = 774 } }
	start()
	eq(castAt(btn("main", 6)), nil, "a spell that helps and harms (Holy Shock): the game's pick")
	eq(castAt(btn("main", 7)), nil, "an item that helps and harms: the game's pick")
	W.units, W.hostile = { target = "Boar", mouseover = "Wolf" }, { target = true, mouseover = true }
	eq(castAt(btn("main", 6)), nil, "Holy Shock at an enemy target or mouseover stays the game's")
	eq(castAt(btn("main", 1)), "player", "Rejuvenation with an enemy targeted: on yourself")
	W.units, W.hostile = {}, nil
	eq(castAt(btn("main", 1)), "player", "no target: on yourself")
	eq(castAt(btn("main", 2)), nil, "a harmful spell: the game's pick")
	eq(castAt(btn("main", 3)), "player", "a helpful item too")
	eq(castAt(btn("main", 4)), nil, "a macro picks its own unit")
	eq(castAt(btn("main", 5)), nil, "an empty slot")
	eq(castAt(btn("bottomleft", 1)), "player", "a fixed bar too")
	W.units = { target = "Elya" }
	eq(castAt(btn("main", 1)), nil, "a friendly target: on it")
	W.hostile = { target = true }
	eq(castAt(btn("main", 1)), "player", "an enemy targeted: on yourself, as the game")
	W.units, W.hostile = {}, nil
	W.modified = { FOCUSCAST = true }
	eq(castAt(btn("main", 1)), nil, "the focus-cast modifier picks the focus")
	W.modified = nil
	W.units = { mouseover = "Nyra" }
	eq(castAt(btn("main", 1)), "player", "a mouseover without mouseover casting: on yourself")
	W.cvars.enableMouseoverCast = true
	fire("CVAR_UPDATE", "enableMouseoverCast")
	eq(castAt(btn("main", 1)), nil, "mouseover casting with no key set: the mouseover")
	W.modifiedKeys = { MOUSEOVERCAST = "SHIFT" }
	fire("UPDATE_BINDINGS")
	eq(castAt(btn("main", 1)), "player", "its key set but not held: on yourself")
	W.modified = { MOUSEOVERCAST = true }
	eq(castAt(btn("main", 1)), nil, "its key held: the mouseover")
	W.modified, W.units = nil, {}
	W.cvars.autoSelfCast = false
	fire("CVAR_UPDATE", "autoSelfCast")
	eq(castAt(btn("main", 1)), nil, "Auto Self Cast off: the game's pick")
end)

test("Auto Self Cast reads the action at the click: pages and changes in combat count at once", function()
	W.cvars = { autoSelfCast = true }
	W.helpful = { [774] = true }
	W.actions = { [1] = { spell = 5176 }, [73] = { spell = 774 } }
	start(nil, "DRUID")
	eq(castAt(btn("main", 1)), nil, "page 1: not helpful")
	W.bonusbar = 1
	evalStates()
	eq(castAt(btn("main", 1)), "player", "page 7: the spell there helps")
	W.bonusbar = nil
	evalStates()
	W.combat = true
	W.actions[1] = { spell = 774 }
	eq(castAt(btn("main", 1)), "player", "a helpful spell placed in combat")
	W.actions[1] = { spell = 5176 }
	eq(castAt(btn("main", 1)), nil, "a harmful one placed in combat: never forced on yourself")
	W.cvars.autoSelfCast = false
	fire("CVAR_UPDATE", "autoSelfCast")
	W.actions[1] = { spell = 774 }
	eq(castAt(btn("main", 1)), "player", "the setting changed in combat counts after combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(castAt(btn("main", 1)), nil, "after combat")
end)

test("the main bar pages with stances, forms, Shift-scroll paging and vehicles", function()
	start(nil, "WARRIOR")
	eq(page(), 1, "no stance: page 1")
	W.bonusbar = 2
	eq(page(), 8, "defensive stance: page 8")
	eq(actionSlotOf(btn("main", 1)), 85, "its click casts slot 85")
	W.bonusbar = nil
	W.bar = 3
	eq(page(), 3, "Shift-scroll to page 3")
	W.bar = nil
	W.override, W.vehicle = true, true
	eq(page(), 12, "a vehicle wins over an override bar")
	W.vehicle = nil
	eq(page(), 14, "override bar alone")
	W.override, W.possess, W.tempShapeshift = nil, true, true
	eq(page(), 13, "a temporary form")
	W.tempShapeshift, W.bar = nil, 3
	eq(page(), 3, "possessing has no page of its own: the chosen page")
	W.bar = 4
	eq(page(), 4, "and paging goes on while possessing")
	eq(actionSlotOf(btn("main", 1)), 37, "its click casts slot 37")
end)

test("stealth: a druid's prowl on page 8, a rogue's stealth on page 7", function()
	start(nil, "DRUID")
	W.bonusbar, W.stealth = 1, true
	eq(page(), 8, "druid cat + prowl")
	W.stealth = false
	eq(page(), 7, "cat without prowl")
	W.bonusbar = 3
	eq(page(), 9, "bear")
end)

test("a druid pages by its form, also when the client's bonus bar reads 0 after a double shift", function()
	start(nil, "DRUID")
	W.forms = { { spell = 9634 }, { spell = 1066 }, { spell = 768 }, { spell = 783 } }
	fire("UPDATE_SHAPESHIFT_FORMS")
	W.form, W.bonusbar = 1, 0
	eq(page(), 9, "Dire Bear Form, bonus bar 0: the bear page")
	W.form, W.stealth = 3, true
	eq(page(), 8, "cat form with prowl")
	W.stealth = nil
	eq(page(), 7, "cat form")
	W.form = 0
	eq(page(), 1, "caster")
	W.forms = { { spell = 5487 }, { spell = 768 } }
	W.combat = true
	fire("UPDATE_SHAPESHIFT_FORMS")
	W.form = 2
	eq(page(), 1, "in combat the driver waits: the form numbers changed")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(page(), 7, "after combat: the new numbers, cat form is 2 now")
	W.form, W.forms = nil, nil
end)

test("a rogue in stealth: page 7", function()
	start(nil, "ROGUE")
	W.bonusbar, W.stealth = 1, true
	eq(page(), 7, "stealth")
end)

test("keys bound to the game's buttons press the HaploBox buttons; a rebind follows", function()
	W.bindings = { ACTIONBUTTON1 = { "1", "SHIFT-1" }, MULTIACTIONBAR1BUTTON3 = { "F3" } }
	start()
	eq(W.overrides["1"].button, "HaploBoxActionmain1", "1 presses main 1")
	eq(W.overrides["SHIFT-1"].button, "HaploBoxActionmain1", "also Shift-1")
	eq(W.overrides["F3"].button, "HaploBoxActionbottomleft3", "F3 presses bottom left 3")
	eq(btn("main", 1).hotkey.text, "1", "key text")
	HB.SetOption("styleFont", "atkinson")
	eq(btn("main", 1).hotkey.font, HB.Style.Font("normal"), "key follows the chosen font")
	W.bindings = { ACTIONBUTTON2 = { "Q" } }
	fire("UPDATE_BINDINGS")
	eq(W.overrides["1"], nil, "the old key is let go")
	eq(W.overrides["Q"].button, "HaploBoxActionmain2", "the new key")
end)

test("a binding change in combat waits for the end of combat", function()
	W.bindings = { ACTIONBUTTON1 = { "1" } }
	start()
	W.combat = true
	W.bindings = { ACTIONBUTTON1 = { "2" } }
	fire("UPDATE_BINDINGS")
	eq(W.overrides["1"] ~= nil, true, "unchanged in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(W.overrides["2"].button, "HaploBoxActionmain1", "after combat")
end)

test("a bar switched off lets its keys go", function()
	W.bindings = { MULTIACTIONBAR1BUTTON1 = { "F1" } }
	start()
	eq(W.overrides["F1"] ~= nil, true, "bound")
	HB.SetOption("abBottomLeft", false)
	eq(W.overrides["F1"], nil, "let go")
	eq(HaploBoxActionBarbottomleft.shown, false, "hidden")
	W.petBattle = true
	evalStates()
	W.petBattle = nil
	evalStates()
	eq(HaploBoxActionBarbottomleft.shown, false, "its visibility rule is gone too")
end)

test("unlock mode shows switched-off bars without their keys; combat closing it hides them after combat", function()
	W.bindings = { MULTIACTIONBAR3BUTTON1 = { "F1" } }
	start({ modules = { actionbars = true }, abButtonsright = "5", abPerRowright = "2", abSizeright = "48" })
	HB.Unlock.Open()
	eq(HaploBoxActionBarright.shown, true, "previewed")
	eq(HaploBoxActionBarright.width, 2 * 48 + 2, "made in unlock mode with its set width")
	eq(HaploBoxActionBarright.height, 3 * 48 + 2 * 2, "and height")
	eq(btn("right", 1).point[1], "TOPLEFT", "its buttons laid out")
	eq(btn("right", 6).shown, false, "buttons past its count hidden")
	fire("UPDATE_BINDINGS")
	eq((W.overrides or {})["F1"], nil, "no key for a previewed bar")
	HB.Unlock.Close()
	eq(HaploBoxActionBarright.shown, false, "hidden again")
	HB.Unlock.Open()
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	eq(HaploBoxActionBarright.shown, true, "left alone in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HaploBoxActionBarright.shown, false, "hidden after combat")
	eq((W.overrides or {})["F1"], nil, "still no key")
end)

test("a button shows its slot's icon, count, cooldown and tint; one slot change repaints only its buttons", function()
	W.actions = { [1] = { texture = "fireball", count = "3" }, [61] = { texture = "frost" } }
	W.cooldowns = { [1] = { seconds = 8 } }
	start()
	local b = btn("main", 1)
	eq(b.icon.texture, "fireball", "icon")
	eq(b.count.text, "3", "count")
	eq(b.cooldown.duration.seconds, 8, "the game's cooldown object")
	eq(btn("main", 2).icon.shown, false, "empty slot: no icon")
	W.actions[61].texture = "blizzard"
	W.actions[1].texture = "changed but not announced"
	fire("ACTIONBAR_SLOT_CHANGED", 61)
	eq(btn("bottomleft", 1).icon.texture, "blizzard", "slot 61 repainted")
	eq(b.icon.texture, "fireball", "slot 1 untouched")
	W.actions[61].inRange = false
	fire("ACTION_RANGE_CHECK_UPDATE", 61, false, true)
	eq(btn("bottomleft", 1).icon.vertex[2] < 0.5, true, "out of range: red")
	eq(W.rangeChecked[61], true, "range checks asked for")
end)

test("a page change repaints the main bar with the new page's actions", function()
	W.actions = { [1] = { texture = "caster" }, [73] = { texture = "cat" } }
	start(nil, "DRUID")
	eq(btn("main", 1).icon.texture, "caster", "page 1")
	W.bonusbar = 1
	evalStates()
	eq(btn("main", 1).icon.texture, "cat", "page 7")
end)

-- the game's tooltip, as far as the action bars use it
local function tooltipStub()
	GameTooltip.SetOwner = function(self, owner, anchor) self.owner, self.anchor = owner, anchor end
	GameTooltip.SetAction = function(self, slot)
		self.action = slot
		return W.actions[slot] ~= nil
	end
	GameTooltip_SetDefaultAnchor = function(tip, parent) tip:SetOwner(parent, "DEFAULT") end
end
local function hover(b, on)
	local k = on and "OnEnter" or "OnLeave"
	for _, fn in ipairs(b.hooks and b.hooks[k] or {}) do fn(b) end
end

test("hovering a button shows its action's tooltip, of the page shown now, and leaving hides it", function()
	W.actions = { [1] = { texture = "caster" }, [73] = { texture = "cat" } }
	W.cvars = { UberTooltips = true }
	start(nil, "DRUID")
	tooltipStub()
	local b = btn("main", 1)
	hover(b, true)
	eq(GameTooltip.action, 1, "slot 1")
	eq(GameTooltip.anchor, "DEFAULT", "the game's place, as its own bars with full tooltips")
	W.bonusbar = 1
	evalStates()
	b:UpdateTooltip()
	eq(GameTooltip.action, 73, "still hovered after cat form: page 7's slot")
	hover(b, false)
	eq(GameTooltip:IsShown(), false, "hidden")
	eq(rawget(b, "UpdateTooltip"), nil, "no more updates")   -- the stub frames answer any method
	W.cvars = {}
	hover(btn("main", 2), true)
	eq(GameTooltip.anchor, "ANCHOR_RIGHT", "short tooltips: beside the button")
	eq(rawget(btn("main", 2), "UpdateTooltip"), nil, "an empty slot: nothing to update")
end)

test("values the game hides in combat are passed on, never tested", function()
	local usable, range, current = {}, {}, {}   -- stand-ins the game hides
	W.secrets = { [usable] = true, [range] = true, [current] = true }
	local count = {}
	W.secrets[count] = true
	W.actions = { [1] = { texture = "x", count = count, usable = usable, inRange = range, current = current } }
	start()
	local b = btn("main", 1)
	eq(b.icon.texture, "x", "painted")
	eq(b.count.text, count, "the count passed on as it is")
	eq(b.icon.vertex, nil, "no tint from hidden values")
	eq(b.checked, nil, "no check from a hidden value")
	W.secrets = nil
end)

-- usable, in range and current of a slot hidden, as the game hides them in combat
local function hideValues(slot)
	local a = W.actions[slot]
	a.usable, a.inRange, a.current = {}, {}, {}
	W.secrets = { [a.usable] = true, [a.inRange] = true, [a.current] = true }
end

test("another slot on a button while the game hides its values: nothing of the action before stays", function()
	W.actions = { [1] = { texture = "caster", inRange = false, current = true }, [73] = { texture = "cat" } }
	start(nil, "DRUID")
	local b = btn("main", 1)
	eq(b.icon.vertex[2] < 0.5 and b.checked, true, "page 1: out of range (red) and active")
	hideValues(73)
	W.bonusbar = 1
	evalStates()
	eq(b.icon.texture, "cat", "page 7's action")
	eq(table.concat(b.icon.vertex, " "), "1 1 1", "the old action's red is gone")
	eq(b.checked, false, "and its check")
	W.secrets = nil
end)

test("the same slot painted again while its values are hidden keeps what it shows", function()
	W.actions = { [61] = { texture = "frost", inRange = false, current = true } }
	start()
	local b = btn("bottomleft", 1)
	eq(b.icon.vertex[2] < 0.5 and b.checked, true, "out of range and active")
	hideValues(61)
	fire("ACTIONBAR_SLOT_CHANGED", 61)
	eq(b.icon.vertex[2] < 0.5 and b.checked, true, "still shown: the last the game told")
	W.secrets = nil
end)

test("a slot emptied and filled again starts plain", function()
	W.actions = { [61] = { texture = "frost", usable = false, current = true } }
	start()
	local b = btn("bottomleft", 1)
	eq(b.icon.vertex[1] < 0.5 and b.checked, true, "unusable (grey) and active")
	W.actions[61] = nil
	fire("ACTIONBAR_SLOT_CHANGED", 61)
	eq(b.icon.shown, false, "empty")
	fire("ACTIONBAR_UPDATE_USABLE")   -- every slot's tint is painted again, the empty one's too
	W.actions[61] = { texture = "fire" }
	hideValues(61)
	fire("ACTIONBAR_SLOT_CHANGED", 61)
	eq(b.icon.texture, "fire", "the new action")
	eq(table.concat(b.icon.vertex, " "), "1 1 1", "no grey of the old one")
	eq(b.checked, false, "no check of the old one")
	W.secrets = nil
end)

-- ---------------------------------------------------------------- the look
local STATE_FILLS = { HighlightTexture = "wash", PushedTexture = "press" }
-- a region inset by the button's edge on both corners
local function inset(b, region, what)
	local px = HB.Style.Pixel(b)
	local tl, br = region.points.TOPLEFT, region.points.BOTTOMRIGHT
	assert(tl and br, what .. ": held by two corners")
	eq(tl[2] == b and br[2] == b, true, what .. ": on the button")
	near(tl[4], px, what .. ": left") near(tl[5], -px, what .. ": top")
	near(br[4], -px, what .. ": right") near(br[5], px, what .. ": bottom")
end
local function looks(b, what)
	local S = HB.Style
	assert(sameColor(b.hbBorder.bg.color, S.Color("bg")), what .. ": the near-black fill")
	assert(sameColor(b.hbBorder.top.color, S.Color("border")), what .. ": the black edge")
	near(b.hbBorder.top.height, S.Pixel(b), what .. ": one screen pixel at the button's scale")
	for _, key in ipairs({ "NormalTexture", "SlotBackground", "SlotArt" }) do eq(b[key].alpha, 0, what .. ": " .. key .. " out of sight") end
	for key, token in pairs(STATE_FILLS) do
		local r, g, bl, a = S.Color(token)
		assert(sameColor(b[key].color, r, g, bl), what .. ": " .. key .. " flat")
		eq(b[key].color[4], a, what .. ": " .. key .. " a wash, not a cover")
		eq(b[key].atlas, nil, what .. ": " .. key .. " none of the game's art")
		inset(b, b[key], what .. " " .. key)
	end
	local c = b.CheckedTexture.color
	assert(sameColor(c, S.Color("accent")), what .. ": active in the accent")
	eq(c[4] > 0 and c[4] < 1, true, what .. ": as a wash")
	inset(b, b.CheckedTexture, what .. " CheckedTexture")
end

local LOOK_ON = { abOwnLook = true }
-- one button of each kind of bar: the paged main bar, a fixed bar, stance, pet, the exit
local function oneOfEach()
	return { main = btn("main", 1), fixed = btn("bottomleft", 1), stance = btn("stance", 1), pet = btn("pet", 1),
		exit = btn("vehicle", 1) }
end

test("the game's button art is the default on every bar; the look is a choice made at login", function()
	start()
	eq(HB.db.abOwnLook, false, "off by default")
	for kind, b in pairs(oneOfEach()) do
		eq(b.hbBorder, nil, kind .. ": no edge of ours")
		eq(b.NormalTexture.alpha, nil, kind .. ": the game's art")
		eq(b.icon.masks[b.IconMask], true, kind .. ": and its mask")
	end
	-- chosen while playing: nothing changes until /reload, also on a bar made later
	local said = printedMatching("/reload")
	HB.SetOption("abOwnLook", true)
	eq(printedMatching("/reload") > said, true, "says that it waits for /reload")
	eq(btn("main", 1).hbBorder, nil, "the bars stay as they are")
	eq(btn("right", 1), nil, "a bar that is off has no buttons yet")
	HB.SetOption("abRight", true)
	eq(btn("right", 1) ~= nil and btn("right", 1).hbBorder, nil, "a bar switched on afterwards wears what the others wear")
	said = printedMatching("/reload")
	HB.SetOption("abOwnLook", false)
	eq(printedMatching("/reload"), said, "back to what runs: nothing waits, nothing said")
end)

test("the look chosen at login is on every kind of button, also on a bar made after the choice changed", function()
	start(LOOK_ON)
	for kind, b in pairs(oneOfEach()) do looks(b, kind) end
	HB.SetOption("abOwnLook", false)
	HB.SetOption("abRight", true)
	looks(btn("right", 1), "a bar switched on afterwards")
	looks(btn("main", 1), "the main bar, until /reload")
end)

test("the exit keeps its own icon crop under the look; the other kinds get the square crop", function()
	start(LOOK_ON)
	local b = oneOfEach()
	eq(table.concat(b.exit.icon.texCoord, " "), "0.2 0.8 0.2 0.8", "the arrow without its wooden rim")
	for _, kind in ipairs({ "main", "fixed", "stance", "pet" }) do
		eq(table.concat(b[kind].icon.texCoord, " "), "0.08 0.92 0.08 0.92", kind .. ": the art's rim cut")
		eq(next(b[kind].icon.masks), nil, kind .. ": the rounded mask off")
	end
end)

test("a small button's art update, with its own sizes, does not bring the game's art back, in combat either", function()
	start(LOOK_ON)
	for kind, b in pairs({ stance = btn("stance", 1), pet = btn("pet", 1), exit = btn("vehicle", 1) }) do
		for _, combat in ipairs({ false, true }) do
			W.combat = combat
			b:UpdateButtonArt()
			eq(b.PushedTexture.width, 35, kind .. ": the game sized its pressed art")
			looks(b, kind .. (combat and " after it in combat" or " after it"))
		end
		W.combat = false
	end
end)

test("the pet's own state update keeps the look: active, attacking, autocast and back", function()
	start(LOOK_ON, "HUNTER")
	W.petActions = { [1] = { name = "PET_ACTION_ATTACK", texture = "PET_ATTACK_TEXTURE", token = true, active = true, attack = true },
		[4] = { texture = "growl", autoAllowed = true, autoOn = true, active = true } }
	evalStates()
	fire("UNIT_PET", "player")
	local attack, growl = btn("pet", 1), btn("pet", 4)
	looks(attack, "the attack, active")
	-- the game's update halves the checked art for an active attack; the fill keeps one strength
	local function fullFill(what)
		eq(attack.checked, true, what .. ": checked")
		eq(attack.CheckedTexture.alpha, 1, what .. ": the fill's region at full strength")
		eq(attack.CheckedTexture.color[4], 0.35, what .. ": the fill's own strength, as on every active button")
	end
	fullFill("the attack is on")
	-- the game's own attack flash, a texture of its own, blinks on under the look
	eq(attack.flashing, true, "the game flashes the attack")
	attack:petOnUpdate(0.1)
	eq(attack.Flash:IsShown(), true, "its flash texture shows")
	attack:petOnUpdate(0.4)
	eq(attack.Flash:IsShown(), false, "and blinks")
	attack:petOnUpdate(0.4)
	eq(attack.Flash:IsShown(), true, "on again")
	looks(growl, "an active ability")
	eq(growl.CheckedTexture.alpha, 1, "at full strength")
	eq(growl.flashing, false, "no flash on it")
	eq(growl.AutoCastOverlay.shown and growl.AutoCastOverlay.autoCastOn, true, "the autocast overlay as the game set it")
	W.combat = true
	-- the same button active without being the attack: full strength back, the flash gone
	W.petActions[1].attack = false
	fire("PET_BAR_UPDATE")
	fullFill("active, not attacking, in combat")
	eq(attack.flashing, false, "the flash stopped")
	eq(attack.Flash:IsShown(), false, "and its texture hidden")
	looks(attack, "active without the attack")
	-- attacking again, the texture on: then inactive
	W.petActions[1].attack = true
	fire("PET_BAR_UPDATE")
	attack:petOnUpdate(0.1)
	eq(attack.flashing, true, "attacking again: flashing")
	eq(attack.Flash:IsShown(), true, "with its texture on")
	fullFill("attacking again, in combat")
	W.petActions[1].active, W.petActions[4].autoOn = false, false
	fire("PET_BAR_UPDATE")
	eq(attack.checked, false, "inactive in combat")
	eq(attack.flashing, false, "inactive: the flash stopped")
	eq(attack.Flash:IsShown(), false, "and its texture hidden")
	eq(growl.AutoCastOverlay.autoCastOn, false, "autocast off")
	looks(attack, "after the change in combat")
	W.combat, W.petActions = false, nil
end)

test("without the look the pet's active attack keeps the game's half strength", function()
	start(nil, "HUNTER")
	W.petActions = { [1] = { name = "PET_ACTION_ATTACK", texture = "PET_ATTACK_TEXTURE", token = true, active = true, attack = true } }
	evalStates()
	fire("UNIT_PET", "player")
	local attack = btn("pet", 1)
	eq(attack.checked, true, "active")
	eq(attack.CheckedTexture.alpha, 0.5, "the game's art at the game's strength")
	eq(attack.flashing, true, "and its flash")
	W.petActions = nil
end)

test("the look changes no small button's size, place, cooldown, clicks or keys", function()
	local function facts(db)
		W.bindings = { SHAPESHIFTBUTTON1 = { "F1" }, BONUSACTIONBUTTON1 = { "CTRL-1" } }
		W.forms = { { texture = "bear" } }
		start(db, "DRUID")
		W.petActions = { [1] = { texture = "growl" } }
		evalStates()
		fire("UNIT_PET", "player")
		local out = {}
		for kind, b in pairs({ stance = btn("stance", 1), pet = btn("pet", 1), exit = btn("vehicle", 1) }) do
			local tl, br = b.cooldown.points.TOPLEFT, b.cooldown.points.BOTTOMRIGHT
			eq(tl[2] == b.icon and br[2] == b.icon, true, kind .. ": the cooldown hangs on the icon")
			out[kind] = table.concat({ b.width, b.height, b.scale, tostring(b.point and b.point[4]), tostring(b.point and b.point[5]),
				tl[4], tl[5], br[4], br[5], tostring(b.clicks), tostring(b.icon.allPoints), tostring(b.hitInsets),
				tostring(b.templateClick ~= nil), tostring(b:GetID()) }, " ")
		end
		out.keys = W.overrides.F1.button .. " " .. W.overrides["CTRL-1"].button
		W.bindings, W.forms, W.petActions = nil, nil, nil
		return out
	end
	local plain, look = facts(nil), facts(LOOK_ON)
	for _, kind in ipairs({ "stance", "pet", "exit", "keys" }) do eq(look[kind], plain[kind], kind .. ": the same with the look") end
	eq(plain.stance:find("^30 30 ") ~= nil and plain.stance:find(" 1.7 %-1.7 %-1 1 ") ~= nil, true, "the small template's size and cooldown place")
end)

test("the exit's early landing shows checked and disabled under the look too", function()
	start(LOOK_ON)
	local b = btn("vehicle", 1)
	W.onTaxi = true
	fire("VEHICLE_UPDATE")
	b.scripts.OnClick(b)
	eq(b.checked, true, "checked: landing asked")
	eq(b.enabled, false, "and disabled until the flight ends")
	looks(b, "the exit, landing")
	W.onTaxi = nil
	fire("VEHICLE_UPDATE")
	eq(b.shown, false, "landed: gone")
end)

test("the main bar's buttons wear HaploBox's look: edge and fill, a square icon, three flat state fills", function()
	W.actions = { [1] = { texture = "fireball" } }
	start(LOOK_ON)
	local b = btn("main", 1)
	looks(b, "a button with an action")
	looks(btn("main", 2), "an empty one")
	eq(next(b.icon.masks), nil, "the icon's rounded mask is off")
	eq(table.concat(b.icon.texCoord, " "), "0.08 0.92 0.08 0.92", "and the art's rim cut")
	eq(b.CheckedTexture.blendMode, "BLEND", "the active fill is a tint, not added light")
	local fills = {}
	for _, key in ipairs({ "HighlightTexture", "PushedTexture", "CheckedTexture" }) do fills[table.concat(b[key].color, " ")] = true end
	local n = 0
	for _ in pairs(fills) do n = n + 1 end
	eq(n, 3, "hover, pressed and active each their own")
end)

test("the game's own art update does not bring its art back, in combat either", function()
	start(LOOK_ON)
	local b = btn("main", 1)
	for _, combat in ipairs({ false, true }) do
		W.combat = combat
		b:UpdateButtonArt()
		eq(b.SlotBackground.shown, true, "the game showed its slot background")
		eq(b.PushedTexture.width, 51, "and sized its pressed art")
		looks(b, combat and "after it in combat" or "after it")
	end
	W.combat = false
end)

test("another button size fits the edge and the fills again", function()
	start(LOOK_ON)
	local b = btn("main", 1)
	for _, size in ipairs({ "24", "48" }) do
		HB.SetOption("abSizemain", size)
		near(b.scale, tonumber(size) / 45, "scaled to " .. size)
		looks(b, "at " .. size)
	end
end)

test("another accent colours the active fill at once, with nothing laid out again", function()
	start(LOOK_ON, "MAGE")
	local b = btn("main", 1)
	local before, point = table.concat(b.CheckedTexture.color, " "), b.point
	HB.SetOption("styleAccent", "class")
	eq(table.concat(b.CheckedTexture.color, " ") ~= before, true, "another colour")
	looks(b, "in the class accent")
	eq(b.point == point, true, "the button was not placed again")
end)

test("the look leaves a button's size, place, clicks, cooldown and casting as they were", function()
	W.actions = { [1] = { texture = "fireball" }, [61] = { texture = "frost" } }
	start(LOOK_ON)
	local main, fixed = btn("main", 3), btn("bottomleft", 3)
	-- the template's own geometry, on the button with the look
	local function geometry(what)
		eq(main.width .. " " .. main.height, "45 45", what .. ": the template's size")
		near(main.scale, 36 / 45, what .. ": scaled to the bar's button size")
		local tl, br = main.cooldown.points.TOPLEFT, main.cooldown.points.BOTTOMRIGHT
		eq(tl[2] == main.icon and br[2] == main.icon, true, what .. ": the cooldown hangs on the icon")
		eq(tl[4] .. " " .. tl[5] .. " " .. br[4] .. " " .. br[5], "3 -3 -3 3", what .. ": 3 inside it")
		eq(main.icon.allPoints, true, what .. ": the icon fills the button")
		eq(main.icon.point, nil, what .. ": and has no anchor of ours")
		eq(main.hitInsets, nil, what .. ": no hit rectangle of ours")
	end
	geometry("laid out")
	main:UpdateButtonArt()
	geometry("after the game's art update")
	eq(main.point[4] .. " " .. main.point[5], fixed.point[4] .. " " .. fixed.point[5], "the same place in its bar as a fixed bar's")
	eq(main.clicks, "AnyUp,AnyDown", "the clicks registered")
	-- each kind casts as before: the paged bar by its ID and the bar's page, a fixed bar by its slot
	eq(main.attrs.type .. " " .. tostring(main.attrs["useparent-actionpage"]) .. " " .. main:GetID() .. " " .. tostring(main.attrs.action), "action true 3 nil", "the main bar's button")
	eq(fixed.attrs.type .. " " .. tostring(fixed.attrs["useparent-actionpage"]) .. " " .. tostring(fixed.attrs.action), "action nil 63", "a fixed bar's button")
	eq(main.onClickFrom, "SecureActionButton_OnClick", "the secure click")
end)

-- ---------------------------------------------------------------- proc glow and attack flash
-- "glow" or "flash" of a button: true while its texture shows and its fade plays
local function signalOn(b, kind)
	local t = b.hbSignals and b.hbSignals[kind]
	if not t then return false end
	eq(t.fade.playing, t:IsShown(), kind .. ": the fade plays exactly while it shows")
	return t:IsShown()
end
local SIGNAL_EVENTS = { "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", "PLAYER_ENTER_COMBAT",
	"PLAYER_LEAVE_COMBAT", "START_AUTOREPEAT_SPELL", "STOP_AUTOREPEAT_SPELL" }

test("proc glow and attack flash are off by default: nothing made, every event does nothing", function()
	W.actions = { [1] = { texture = "fireball", spell = 133, attack = true, current = true, repeating = true } }
	W.overlayed = { [133] = true }
	start()
	eq(HB.db.abSignals, false, "off by default")
	for _, e in ipairs(SIGNAL_EVENTS) do fire(e, 133) end
	eq(btn("main", 1).hbSignals, nil, "no texture made")
	W.overlayed = nil
end)

test("a proc glows on its spell's button and on its spell macro, until the game ends it", function()
	W.actions = { [1] = { texture = "fireball", spell = 133 }, [2] = { texture = "frost", spell = 116 },
		[61] = { texture = "macro", macroSpell = 133 } }
	start({ abSignals = true })
	local fire1, frost, macro = btn("main", 1), btn("main", 2), btn("bottomleft", 1)
	eq(signalOn(fire1, "glow") or signalOn(macro, "glow"), false, "no proc: no glow")
	W.overlayed = { [133] = true }
	fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 133)
	eq(signalOn(fire1, "glow"), true, "the spell's button glows")
	eq(signalOn(macro, "glow"), true, "and a macro that casts it")
	eq(signalOn(frost, "glow"), false, "another spell does not")
	local g = fire1.hbSignals.glow
	eq(g.allPoints == fire1.icon, true, "it fills the icon")
	eq(g.fade.looping, "BOUNCE", "and fades in and out")
	assert(sameColor(g.color, HB.Style.Color("gold")), "in gold")
	W.overlayed = nil
	fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 133)
	eq(signalOn(fire1, "glow") or signalOn(macro, "glow"), false, "ended")
end)

test("a proc that is up when the bars are painted glows at once", function()
	W.actions = { [1] = { texture = "fireball", spell = 133 } }
	W.overlayed = { [133] = true }
	start({ abSignals = true })
	eq(signalOn(btn("main", 1), "glow"), true, "glowing after the first paint")
	W.overlayed = nil
end)

test("the attack button flashes while attacking, from what reads at each event", function()
	W.actions = { [1] = { texture = "attack", attack = true }, [2] = { texture = "frost" } }
	start({ abSignals = true })
	local b = btn("main", 1)
	eq(signalOn(b, "flash"), false, "not attacking")
	fire("PLAYER_ENTER_COMBAT")
	eq(signalOn(b, "flash"), true, "attacking: it flashes")
	eq(signalOn(btn("main", 2), "flash"), false, "another button does not")
	eq(b.hbSignals.flash.fade.animations[1].duration, 0.4, "at the pace of the game's bars")
	assert(sameColor(b.hbSignals.flash.color, HB.Style.Color("bad")), "in red")
	-- current hidden when the attack ends: the leave event alone stops it
	W.actions[1].current = {}
	W.secrets = { [W.actions[1].current] = true }
	fire("ACTIONBAR_UPDATE_STATE")
	eq(signalOn(b, "flash"), true, "a repaint with current hidden leaves it")
	fire("PLAYER_LEAVE_COMBAT")
	eq(signalOn(b, "flash"), false, "the attack ended")
	W.secrets = nil
end)

test("auto-repeat flashes, also while current is hidden, and stops with it", function()
	W.actions = { [1] = { texture = "shoot" } }
	start({ abSignals = true })
	local b = btn("main", 1)
	W.actions[1].repeating = true
	W.actions[1].current = {}
	W.secrets = { [W.actions[1].current] = true }
	fire("START_AUTOREPEAT_SPELL")
	eq(signalOn(b, "flash"), true, "shooting: it flashes")
	fire("ACTIONBAR_UPDATE_STATE")
	eq(signalOn(b, "flash"), true, "a repaint: auto-repeat reads true, current is not needed")
	W.actions[1].repeating = false
	fire("STOP_AUTOREPEAT_SPELL")
	eq(signalOn(b, "flash"), false, "stopped")
	-- an attack going on is not stopped by the end of a shot
	W.actions[1].attack = true
	fire("PLAYER_ENTER_COMBAT")
	fire("STOP_AUTOREPEAT_SPELL")
	eq(signalOn(b, "flash"), true, "the attack button keeps flashing")
	W.secrets = nil
end)

test("a repaint settles the flash only when what it reads decides it", function()
	W.actions = { [1] = { texture = "attack", attack = true, current = true } }
	start({ abSignals = true })
	local b = btn("main", 1)
	eq(signalOn(b, "flash"), true, "attack and current: flashing after the paint")
	W.actions[1].current = false
	fire("ACTIONBAR_UPDATE_STATE")
	eq(signalOn(b, "flash"), false, "no longer current, nothing repeating: off")
	W.actions[1].current = true
	W.actions[1].repeating = {}
	W.secrets = { [W.actions[1].repeating] = true }
	fire("ACTIONBAR_UPDATE_STATE")
	eq(signalOn(b, "flash"), true, "attack and current decide it, whatever auto-repeat is")
	W.actions[1].current = false
	fire("ACTIONBAR_UPDATE_STATE")
	eq(signalOn(b, "flash"), true, "auto-repeat hidden and nothing else decides: left as it is")
	W.secrets = nil
end)

test("another slot on the button drops glow and flash, also with hidden values; in combat nothing is refused", function()
	W.actions = { [1] = { texture = "caster", spell = 133, attack = true, current = true }, [73] = { texture = "cat" } }
	W.overlayed = { [133] = true }
	start({ abSignals = true }, "DRUID")
	local b = btn("main", 1)
	eq(signalOn(b, "glow") and signalOn(b, "flash"), true, "page 1: glowing and flashing")
	hideValues(73)
	local cat = W.actions[73]
	cat.attack, cat.repeating = {}, {}
	W.secrets[cat.attack], W.secrets[cat.repeating] = true, true
	W.combat = true
	W.bonusbar = 1
	evalStates()
	eq(signalOn(b, "glow") or signalOn(b, "flash"), false, "page 7, nothing of it readable: neither stays")
	W.bonusbar = nil
	evalStates()
	eq(signalOn(b, "glow") and signalOn(b, "flash"), true, "back on page 1 in combat: both again")
	W.actions[1] = nil
	fire("ACTIONBAR_SLOT_CHANGED", 1)
	eq(signalOn(b, "glow") or signalOn(b, "flash"), false, "the slot emptied: neither stays")
	W.combat, W.secrets, W.overlayed = false, nil, nil
end)

test("switching the signals off stops both at once, in combat too, and on again brings them back", function()
	W.actions = { [1] = { texture = "caster", spell = 133, attack = true, current = true } }
	W.overlayed = { [133] = true }
	start({ abSignals = true })
	local b = btn("main", 1)
	eq(signalOn(b, "glow") and signalOn(b, "flash"), true, "both on")
	W.combat = true
	HB.SetOption("abSignals", false)
	eq(signalOn(b, "glow") or signalOn(b, "flash"), false, "off at once")
	for _, e in ipairs(SIGNAL_EVENTS) do fire(e, 133) end
	eq(signalOn(b, "glow") or signalOn(b, "flash"), false, "and the events do nothing")
	HB.SetOption("abSignals", true)
	eq(signalOn(b, "glow") and signalOn(b, "flash"), true, "on again")
	W.combat, W.overlayed = false, nil
end)

test("a proc's end stops its glow also when the button's spell or the event's no longer reads", function()
	W.actions = { [1] = { texture = "fireball", spell = 133 }, [2] = { texture = "frost", spell = 116 } }
	start({ abSignals = true })
	local b, frost = btn("main", 1), btn("main", 2)
	W.overlayed = { [133] = true, [116] = true }
	fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 133)
	fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 116)
	-- the button's spell hidden when the proc ends: the glow goes by the spell that started it
	local real = GetActionInfo
	local hidden = {}
	W.secrets = { [hidden] = true }
	GetActionInfo = function(slot) if slot == 1 then return "spell", hidden end return real(slot) end
	W.overlayed[133] = nil
	fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 133)
	eq(signalOn(b, "glow"), false, "ended, though the button's spell is hidden")
	eq(signalOn(frost, "glow"), true, "the other proc goes on")
	GetActionInfo = real
	-- the event's spell hidden: every button is asked again
	fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 133)
	W.overlayed = { [133] = true }
	fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", hidden)
	eq(signalOn(b, "glow"), true, "a hidden ID: the proc that is still up stays")
	eq(signalOn(frost, "glow"), false, "the one that ended goes")
	W.overlayed = { [133] = true, [116] = true }
	fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", hidden)
	eq(signalOn(frost, "glow"), true, "a hidden ID on a start: found by asking")
	W.secrets, W.overlayed = nil, nil
end)

test("a bar switched off stops its buttons' glow and flash; on again it shows only what reads", function()
	W.actions = { [61] = { texture = "attack", spell = 133, attack = true, current = true } }
	W.overlayed = { [133] = true }
	start({ abSignals = true })
	local b = btn("bottomleft", 1)
	eq(signalOn(b, "glow") and signalOn(b, "flash"), true, "both on")
	HB.SetOption("abBottomLeft", false)
	eq(signalOn(b, "glow") or signalOn(b, "flash"), false, "the bar off: both stopped")
	HB.SetOption("abSignals", false)
	eq(signalOn(b, "glow") or signalOn(b, "flash"), false, "and they stay stopped with the signals off")
	HB.SetOption("abSignals", true)
	local a = W.actions[61]
	a.attack, a.current, a.repeating = {}, {}, {}
	W.secrets = { [a.attack] = true, [a.current] = true, [a.repeating] = true }
	HB.SetOption("abBottomLeft", true)
	eq(signalOn(b, "glow"), true, "on again: the proc reads, it glows")
	eq(signalOn(b, "flash"), false, "the attack does not read: no flash from before")
	W.secrets, W.overlayed = nil, nil
end)

test("dragging: locked needs Shift, never in combat", function()
	W.actions = { [1] = { texture = "x" } }
	start()
	local b = btn("main", 1)
	local drag = b.scripts.OnDragStart
	drag(b)
	eq(W.picked, nil, "locked, no Shift: nothing")
	W.shift = true
	drag(b)
	eq(W.picked, 1, "Shift: picked up")
	W.picked = nil
	W.combat = true
	drag(b)
	eq(W.picked, nil, "in combat: nothing")
	W.combat, W.shift = false, nil
	HB.SetOption("abLock", false)
	drag(b)
	eq(W.picked, 1, "unlocked: no Shift needed")
end)

test("the stance bar shows one game stance button per form, painted as the game's", function()
	W.bindings = { SHAPESHIFTBUTTON2 = { "F6" } }
	W.forms = { { texture = "battle" }, { texture = "defensive", active = true, castable = false, start = 5, duration = 10 } }
	start(nil, "WARRIOR")
	local b1, b2, b3 = btn("stance", 1), btn("stance", 2), btn("stance", 3)
	eq(b1.shown, true, "form 1")
	eq(b3.shown, false, "no third form")
	eq(b2.id, 2, "the game's stance button by its ID")
	eq(b2.templateClick ~= nil and (b2.scripts or {}).OnClick == nil, true, "its click is the game's")
	eq(b2.icon.texture, "defensive", "icon")
	eq(b2.checked, true, "the active form")
	eq(b2.icon.vertex[1] < 0.5, true, "not castable: grey")
	eq(b2.cooldown.cd[2], 10, "cooldown")
	eq(W.overrides["F6"].button, "HaploBoxActionstance2", "the game's stance key")
	W.forms[3] = { texture = "berserker" }
	W.combat = true
	fire("UPDATE_SHAPESHIFT_FORMS")
	eq(b3.shown, false, "a new form waits for the end of combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(b3.shown, true, "then shows")
end)

test("the stance bar hides in pet battles and while the game replaces the bars", function()
	W.forms = { { texture = "cat" } }
	start(nil, "DRUID")
	eq(HaploBoxActionBarstance.shown, true, "shown")
	W.override = true
	evalStates()
	eq(HaploBoxActionBarstance.shown, false, "override bar")
	W.override, W.petBattle = nil, true
	evalStates()
	eq(HaploBoxActionBarstance.shown, false, "pet battle")
	eq(HaploBoxActionBarmain.shown, false, "the action bars too")
	W.actions = { [1] = { texture = "claw" } }
	fire("ACTIONBAR_SLOT_CHANGED", 0)
	W.petBattle = nil
	evalStates()
	eq(HaploBoxActionBarmain.shown, true, "back after it")
	eq(btn("main", 1).icon.texture, "claw", "with what changed meanwhile")
end)

test("in a pet battle the main bar keys go back to the game's buttons, which drive the battle", function()
	W.bindings = { ACTIONBUTTON1 = { "1" }, ACTIONBUTTON3 = { "3", "SHIFT-3" } }
	start()
	eq((W.priority or {})["1"], nil, "no battle")
	W.combat, W.petBattle = true, true
	evalStates()
	eq(W.priority["1"].command, "ACTIONBUTTON1", "1 drives the battle again")
	eq(W.priority["SHIFT-3"].command, "ACTIONBUTTON3", "and Shift-3")
	eq(W.overrides["1"].button, "HaploBoxActionmain1", "our key waits underneath")
	W.combat = false
	W.bindings = { ACTIONBUTTON1 = { "Q" } }
	fire("UPDATE_BINDINGS")
	eq(W.priority["1"], nil, "a rebind during the battle lets the old key go")
	eq(W.priority["Q"].command, "ACTIONBUTTON1", "and takes the new one")
	W.petBattle = nil
	evalStates()
	eq(next(W.priority), nil, "battle over: our keys again")
	eq(W.overrides["Q"].button, "HaploBoxActionmain1", "Q presses our button")
end)

test("with the main bar off HaploBox takes no main bar key, in a pet battle too", function()
	W.bindings = { ACTIONBUTTON1 = { "1" } }
	W.petBattle = true
	start({ abMain = false })
	eq((W.priority or {})["1"], nil, "off from the start")
	HB.SetOption("abMain", true)
	eq(W.priority["1"].command, "ACTIONBUTTON1", "on during the battle")
	HB.SetOption("abMain", false)
	eq(next(W.priority), nil, "switched off during the battle: let go")
	W.petBattle = nil
	evalStates()
	W.petBattle = true
	evalStates()
	eq(next(W.priority), nil, "and the next battle takes none")
end)

test("the pet bar shows the game's pet buttons while there is a pet, painted by the game's own update", function()
	W.bindings = { BONUSACTIONBUTTON1 = { "CTRL-1" } }
	start(nil, "HUNTER")
	eq(HaploBoxActionBarpet.shown, false, "no pet: hidden")
	W.petActions = { [1] = { name = "PET_ACTION_ATTACK", texture = "PET_ATTACK_TEXTURE", token = true, active = true },
		[4] = { texture = "growl", autoAllowed = true, autoOn = true, usable = false, start = 2, duration = 6 } }
	_G.PET_ATTACK_TEXTURE = "attack.blp"
	evalStates()
	fire("UNIT_PET", "player")
	eq(HaploBoxActionBarpet.shown, true, "a pet: shown")
	local a, g = btn("pet", 1), btn("pet", 4)
	eq(a.icon.texture, "attack.blp", "a token's texture")
	eq(a.checked, true, "active")
	eq(g.AutoCastOverlay.shown, true, "autocast allowed")
	eq(g.AutoCastOverlay.autoCastOn, true, "autocast on")
	eq(g.icon.vertex[1] < 0.5, true, "not usable: grey")
	eq(g.cooldown.cd[2], 6, "cooldown")
	eq(btn("pet", 2).icon.shown, false, "empty slot")
	eq(W.overrides["CTRL-1"].button, "HaploBoxActionpet1", "the game's pet key")
	eq(a.templateClick ~= nil and a.scripts.OnClick == nil, true, "its click is the game's")
	W.vehicle = true
	evalStates()
	eq(HaploBoxActionBarpet.shown, false, "in a vehicle: hidden")
	_G.PET_ATTACK_TEXTURE = nil
end)

test("cooldowns the game hides are left as they were", function()
	local hidden = {}
	W.secrets = { [hidden] = true }
	W.forms = { { texture = "cat", start = hidden, duration = 10 } }
	start(nil, "DRUID")
	eq(HB.GetModule("actionbars").enabled, true, "started")
	eq(btn("stance", 1).icon.texture, "cat", "painted")
	eq(btn("stance", 1).cooldown.cd, nil, "no cooldown set from a hidden start")
	W.secrets = nil
end)

test("pet actions drag out of combat with Shift (or unlocked); only a pet action is taken", function()
	W.petActions = { [1] = { texture = "bite" } }
	start(nil, "HUNTER")
	local b = btn("pet", 1)
	b.scripts.OnDragStart(b)
	eq(W.pickedPet, nil, "locked")
	W.shift = true
	b.scripts.OnDragStart(b)
	eq(W.pickedPet, 1, "Shift")
	W.pickedPet, W.combat = nil, true
	b.scripts.OnDragStart(b)
	eq(W.pickedPet, nil, "never in combat")
	W.combat, W.shift = false, nil
	W.cursor = "spell"
	b.scripts.OnReceiveDrag(b)
	eq(W.pickedPet, nil, "a spell is not taken")
	W.cursor = "petaction"
	b.scripts.OnReceiveDrag(b)
	eq(W.pickedPet, 1, "a pet action is")
end)

test("stance and pet bars switched off or only previewed take no keys", function()
	W.bindings = { SHAPESHIFTBUTTON1 = { "F5" }, BONUSACTIONBUTTON1 = { "CTRL-1" } }
	W.forms = { { texture = "cat" } }
	start({ abStance = false, abPet = false }, "DRUID")
	eq((W.overrides or {})["F5"], nil, "stance off")
	HB.Unlock.Open()
	fire("UPDATE_BINDINGS")
	eq(HaploBoxActionBarpet.shown, true, "previewed without a pet")
	eq((W.overrides or {})["F5"], nil, "no stance key while previewed")
	eq((W.overrides or {})["CTRL-1"], nil, "no pet key while previewed")
	HB.Unlock.Close()
	eq(HaploBoxActionBarpet.shown, false, "hidden again")
end)

test("every game bar is put away, also one whose HaploBox bar is off", function()
	start()
	for _, n in ipairs({ "MainActionBar", "OverrideActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "StanceBar", "PetActionBar",
		"MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7" }) do
		eq(away(n), true, n .. " put away")
	end
	eq(away("PossessActionBar"), false, "the possess bar left alone")
	eq(MultiBarBottomLeft.button:GetParent(), MultiBarBottomLeft, "the game's buttons stay on their bar")
	HB.SetOption("abBottomLeft", false)
	eq(away("MultiBarBottomLeft"), true, "its HaploBox bar off: still away")
	HB.SetOption("abHideBlizzard", false)
	for _, n in ipairs(GAME) do eq(away(n), false, n .. " back with the setting off") end
end)

test("the main bar off keeps the game's main and vehicle bars, and needs no exit button", function()
	start({ abMain = false })
	eq(away("MainActionBar"), false, "main bar")
	eq(away("OverrideActionBar"), false, "vehicle bar")
	eq(HaploBoxActionBarvehicle, nil, "no exit of ours")
end)

test("in combat or Edit Mode the game's bars wait", function()
	start({ abHideBlizzard = false })
	W.combat = true
	HB.SetOption("abHideBlizzard", true)
	eq(away("MultiBarRight"), false, "not in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(away("MultiBarRight"), true, "after combat")
	HB.SetOption("abHideBlizzard", false)
	EditModeManagerFrame = { active = true, IsEditModeActive = function(self) return self.active end }
	EditModeManagerFrame.ExitEditMode = function(self) self.active = false end
	HB.SetOption("abHideBlizzard", true)
	eq(away("MultiBarLeft"), false, "not while Edit Mode is open")
	EditModeManagerFrame:ExitEditMode()
	eq(away("MultiBarLeft"), true, "when it closes")
	EditModeManagerFrame = nil
end)

test("the extra bars hide in vehicles and override bars; the main bar takes the vehicle's page", function()
	start()
	W.vehicle = true
	evalStates()
	eq(HaploBoxActionBarbottomleft.shown, false, "bottom left in a vehicle")
	eq(HaploBoxActionBarmain.shown, true, "main bar stays")
	eq(page(), 12, "on the vehicle page")
	W.vehicle, W.override = nil, true
	evalStates()
	eq(HaploBoxActionBarbottomleft.shown, false, "override bar")
end)

test("the vehicle exit shows in a vehicle or on a flight, also in combat, and leaves", function()
	start()
	local b = btn("vehicle", 1)
	eq(b.shown, false, "nothing to leave")
	W.canExit, W.combat = true, true
	fire("UNIT_ENTERED_VEHICLE", "player")
	eq(b.shown, true, "in a vehicle, in combat")
	b.scripts.OnClick(b)
	eq(W.left, 1, "leaves the vehicle")
	W.canExit = nil
	fire("UNIT_EXITED_VEHICLE", "player")
	eq(b.shown, false, "gone after")
	W.combat, W.onTaxi = false, true
	fire("VEHICLE_UPDATE")
	eq(b.shown, true, "on a flight")
	b.scripts.OnClick(b)
	eq(W.landing, 1, "asks to land early")
	eq(b.enabled, false, "and shows the request is in")
	eq(b.checked, true, "checked, as the game's exit")
	fire("VEHICLE_UPDATE")
	eq(b.enabled == false and b.checked, true, "a repaint on the same flight keeps it")
	W.onTaxi = nil
	fire("VEHICLE_UPDATE")
	eq(b.shown, false, "landed: gone")
	W.onTaxi = true
	fire("VEHICLE_UPDATE")
	eq(b.enabled == true and b.checked == false, true, "the next flight starts fresh")
	W.onTaxi, W.canExit = nil, true
	fire("UNIT_ENTERED_VEHICLE", "player")
	b.checked = true   -- the click's own toggle
	b.scripts.OnClick(b)
	eq(b.checked == false and b.enabled == true, true, "a vehicle exit is never left checked")
end)

test("the vehicle exit is the game's small action button with the exit art as its icon", function()
	start()
	local b = btn("vehicle", 1)
	eq(b.icon.texture, "Interface\\Vehicles\\UI-Vehicles-Button-Exit-Up", "exit art in the icon")
	eq(b.normalTex, nil, "not the old wooden button art")
	eq(HaploBoxActionBarvehicle.width, 30, "the small button size")
end)

test("the exit stays while the game's exits are put away, and goes with them", function()
	start()
	eq(HaploBoxActionBarvehicle.shown, true, "main bar on, game's bars away: exit bar there")
	HB.SetOption("abHideBlizzard", false)
	eq(HaploBoxActionBarvehicle.shown, false, "the game's exits back: ours goes")
	eq(away("MainActionBar"), false, "with the main bar back")
	HB.SetOption("abHideBlizzard", true)
	HB.SetOption("abMain", false)
	eq(HaploBoxActionBarvehicle.shown, false, "main bar off: the game's exits, not ours")
	eq(away("OverrideActionBar"), false, "the game's vehicle bar is back")
end)

test("the micro menu stays on screen in a skinned vehicle while the game's vehicle bar is away", function()
	start()
	MicroMenu:OverrideMicroMenuPosition(OverrideActionBar, "BOTTOMLEFT", OverrideActionBar, "BOTTOMLEFT", 10, 20)
	eq(MicroMenu:GetParent(), UIParent, "lifted off the put-away vehicle bar")
	HB.SetOption("abHideBlizzard", false)
	MicroMenu:OverrideMicroMenuPosition(OverrideActionBar, "BOTTOMLEFT", OverrideActionBar, "BOTTOMLEFT", 10, 20)
	eq(MicroMenu:GetParent(), OverrideActionBar, "the game's vehicle bar shown: the game's place")
	HB.SetOption("abHideBlizzard", true)
	eq(away("OverrideActionBar"), true, "put away again")
	eq(MicroMenu:GetParent(), UIParent, "a menu already on it is lifted too")
end)

test("a park Edit Mode held back still lifts the micro menu when it lands", function()
	start({ abHideBlizzard = false })
	MicroMenu:OverrideMicroMenuPosition(OverrideActionBar, "BOTTOMLEFT", OverrideActionBar, "BOTTOMLEFT", 10, 20)
	EditModeManagerFrame = { active = true, IsEditModeActive = function(self) return self.active end }
	EditModeManagerFrame.ExitEditMode = function(self) self.active = false end
	HB.SetOption("abHideBlizzard", true)
	eq(away("OverrideActionBar"), false, "waits for Edit Mode")
	EditModeManagerFrame:ExitEditMode()
	eq(away("OverrideActionBar"), true, "put away when Edit Mode closes")
	eq(MicroMenu:GetParent(), UIParent, "and the micro menu lifted off it")
	EditModeManagerFrame = nil
end)

test("with Edit Mode open the exit stays until the game's exits are really back", function()
	start()
	EditModeManagerFrame = { active = true, IsEditModeActive = function(self) return self.active end }
	EditModeManagerFrame.ExitEditMode = function(self) self.active = false end
	HB.SetOption("abHideBlizzard", false)
	eq(away("MainActionBar"), true, "the game's bar waits for Edit Mode")
	eq(HaploBoxActionBarvehicle.shown, true, "so the exit stays")
	HB.SetOption("abHideBlizzard", true)
	HB.SetOption("abMain", false)
	eq(HaploBoxActionBarvehicle.shown, true, "main bar off: still waiting, the exit stays")
	EditModeManagerFrame:ExitEditMode()
	eq(away("MainActionBar"), false, "back when Edit Mode closes")
	eq(away("OverrideActionBar"), false, "with the vehicle bar")
	eq(HaploBoxActionBarvehicle.shown, false, "then the exit goes")
	EditModeManagerFrame = nil
end)

test("each layout keeps its own bar places; another layout or a closed preview places them again", function()
	start()
	HB.layout.abPosmain = { 111, 222 }
	HB.Test.UpdateActionBars()
	local other = HB.Profiles.OwnLayout() == "healer" and "dps" or "healer"
	HB.Profiles.SetPreviewLayout(other)
	HB.layout.abPosmain = { 333, 444 }
	HB.Test.UpdateActionBars()
	eq(HaploBoxActionBarmain:GetLeft(), 333, "the previewed layout's place")
	HB.Profiles.SetPreviewLayout(nil)
	eq(HaploBoxActionBarmain:GetLeft(), 111, "this window's place again")
end)

test("a bar placed beside the centred bars stays beside them on a smaller window, and comes back exactly", function()
	-- the owner's case: the full window 2542 wide, the multibox window 1886
	local c = { abPosright = { 1580, 150 }, minimapPos = { 2400, 1380 }, ufPlayerPos = { 400, 300 } }
	HB.Profiles.ToReference(c, 2542, 1388)
	HB.Profiles.FromReference(c, 1886, 1388)
	eq(c.abPosright[1], 1580 - 1271 + 943, "309 right of the centre, as the centred bars")
	eq(c.abPosright[2], 150, "the same height over the bottom")
	eq(c.minimapPos[1], 2400 - 2542 + 1886, "the minimap keeps its distance to the right edge")
	eq(c.ufPlayerPos[1], 400, "a frame on the left keeps its distance to the left edge")
	HB.Profiles.ToReference(c, 1886, 1388)
	HB.Profiles.FromReference(c, 2542, 1388)
	eq(c.abPosright[1], 1580, "back on the big window: where it was")
	eq(c.minimapPos[1], 2400, "the minimap too")
end)

-- ---------------------------------------------------------------- layout
test("each bar's buttons, buttons per row and size: rows from the top-left, an uneven last row, a column", function()
	start()
	local bar = HaploBoxActionBarbottomleft
	HB.SetOption("abButtonsbottomleft", "5")
	HB.SetOption("abPerRowbottomleft", "2")
	HB.SetOption("abSizebottomleft", "48")
	eq(btn("bottomleft", 5).shown, true, "the fifth shows")
	eq(btn("bottomleft", 6).shown, false, "the sixth hides")
	eq(bar.width, 2 * 48 + 2, "two columns wide")
	eq(bar.height, 3 * 48 + 2 * 2, "three rows: 2, 2 and 1")
	local s = btn("bottomleft", 1).scale
	eq(math.abs(s * 45 - 48) < 0.001, true, "the art scaled to 48")
	local p = btn("bottomleft", 4).point
	eq(p[1] == "TOPLEFT" and math.abs(p[4] * s - 50) < 0.01 and math.abs(p[5] * s + 50) < 0.01, true, "the 4th: second column, second row")
	local p5 = btn("bottomleft", 5).point
	eq(math.abs(p5[4]) < 0.01 and math.abs(p5[5] * s + 100) < 0.01, true, "the 5th starts the third row")
	HB.SetOption("abPerRowbottomleft", "1")
	eq(bar.width, 48, "a column")
	eq(bar.height, 5 * 48 + 4 * 2, "five high")
	HB.SetOption("abPerRowbottomleft", "12")
	eq(bar.width, 5 * 48 + 4 * 2, "more per row than buttons: one row")
	eq(bar.height, 48, "one row high")
end)

test("buttons past the count leave their keys to the game's own buttons, and take them back", function()
	W.bindings = { MULTIACTIONBAR1BUTTON3 = { "F3" }, MULTIACTIONBAR1BUTTON8 = { "F8" } }
	start()
	eq(W.overrides["F8"].button, "HaploBoxActionbottomleft8", "bound while shown")
	HB.SetOption("abButtonsbottomleft", "6")
	eq(W.overrides["F8"], nil, "the 8th's key goes back to the game")
	eq(W.overrides["F3"].button, "HaploBoxActionbottomleft3", "a shown button keeps its key")
	HB.SetOption("abButtonsbottomleft", "12")
	eq(W.overrides["F8"].button, "HaploBoxActionbottomleft8", "taken again when it shows")
end)

test("the stance bar shows the forms the character has, up to its count; a change in combat waits", function()
	W.forms = { { 1 }, { 2 }, { 3 }, { 4 } }
	start(nil, "DRUID")
	HB.SetOption("abButtonsstance", "2")
	eq(btn("stance", 2).shown, true, "two shown")
	eq(btn("stance", 3).shown, false, "the third form's button hides")
	W.combat = true
	HB.SetOption("abButtonsstance", "4")
	eq(btn("stance", 3).shown, false, "nothing changes in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(btn("stance", 4).shown, true, "after combat")
end)

test("the layout settings are per profile and listed under each bar's switch", function()
	start()
	local items = HB.GetModule("actionbars").options.actionbars
	local at
	for i, it in ipairs(items) do if it[1] == "abPet" then at = i end end
	eq(items[at + 1][1], "abButtonspet", "buttons right under the switch")
	eq(items[at + 2][1], "abPerRowpet", "then per row")
	eq(items[at + 3][1], "abSizepet", "then size")
	eq(HB.db.abSizepet, "30", "small bars default to the game's small size")
	eq(HB.SetOption("abButtonspet", "11"), nil, "a pet bar has 10 at most")
	eq(HB.Profiles.InLayout("abButtonsmain"), false, "kept in the profile, not the window layout")
end)

test("a macro shows its name on the button, as the game's buttons do", function()
	W.actions = { [1] = { texture = "macro-icon", text = "Group" }, [2] = { texture = "spell" } }
	start()
	local b = btn("main", 1)
	eq(b.name.text, "Group", "the macro's name")
	eq(btn("main", 2).name.text, "", "a spell: none")
	W.actions[1] = nil
	fire("ACTIONBAR_SLOT_CHANGED", 1)
	eq(b.name.text, "", "emptied: gone")
end)

-- the game's quick keybind mode: each button names the game's command for its keys
local function keybindMode(on)
	W.quickKeybind = on
	fireRegistry(on and "QuickKeybindFrame.QuickKeybindModeEnabled" or "QuickKeybindFrame.QuickKeybindModeDisabled")
end

test("quick keybind mode binds the game's command of the hovered button", function()
	start()
	eq(btn("main", 1).commandName, "ACTIONBUTTON1", "main bar: the game's action button keys")
	eq(btn("bottomleft", 3).commandName, "MULTIACTIONBAR1BUTTON3", "a fixed bar: its game bar's keys")
	eq(btn("stance", 2).commandName, "SHAPESHIFTBUTTON2", "stance bar")
	eq(btn("pet", 4).commandName, "BONUSACTIONBUTTON4", "pet bar")
	hover(btn("main", 1), true)
	eq(W.keybindCommand, nil, "outside the mode a hover selects nothing")
	keybindMode(true)
	hover(btn("bottomleft", 3), true)
	eq(W.keybindCommand, "MULTIACTIONBAR1BUTTON3", "a hover in the mode selects the command")
	btn("main", 1).scripts.PreClick(btn("main", 1), "Button4", true)
	eq(W.keybindButton, "Button4", "a mouse button is passed on to bind")
	eq(btn("main", 1).keybindLook and btn("stance", 1).keybindLook and btn("pet", 1).keybindLook, true,
		"every bar shows the mode")
	eq(runClickWrap(btn("main", 1)), false, "a click in the mode casts nothing")
	eq(runClickWrap(btn("bottomleft", 1)), false, "on every action bar")
	keybindMode(false)
	eq(btn("main", 1).keybindLook, false, "the mode's look goes")
	assert(runClickWrap(btn("main", 1)) ~= false, "after the mode a click casts again")
end)

test("quick keybind mode closed in combat: the click block goes when combat ends", function()
	start()
	keybindMode(true)
	W.combat = true
	keybindMode(false)
	eq(runClickWrap(btn("main", 1)), false, "the block is protected: it stays in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	assert(runClickWrap(btn("main", 1)) ~= false, "after combat a click casts again")
	eq(btn("main", 1).keybindLook, false, "and the look is gone")
end)

test("bars made while quick keybind mode is open take the mode", function()
	W.quickKeybind = true
	start()
	eq(runClickWrap(btn("main", 1)), false, "a new bar blocks clicks in the mode")
	eq(btn("main", 1).keybindLook, true, "and shows it")
end)

test("/kb opens the game's quick keybind mode, not in combat", function()
	start()
	SlashCmdList.HAPLOBOXKB()
	eq(QuickKeybindFrame:IsShown(), true, "/kb opens it")
	QuickKeybindFrame:Hide()
	W.combat = true
	SlashCmdList.HAPLOBOXKB()
	eq(QuickKeybindFrame:IsShown(), false, "not in combat")
	assert(printedMatching("not in combat") > 0, "says why")
	W.combat = false
	SlashCmdList.HAPLOBOX("kb")
	eq(QuickKeybindFrame:IsShown(), true, "/hb kb opens it too")
	SlashCmdList.HAPLOBOX("help")
	assert(printedMatching("/hb kb") > 0, "/hb help lists it")
end)

test("/kb belongs to the action bars part", function()
	start({ modules = {} })
	eq(SlashCmdList.HAPLOBOXKB, nil, "action bars off: no /kb")
end)

-- calls to the game's action reads, counted by name; restore() puts the stubs back
local function countReads()
	local names = { "GetActionTexture", "GetActionDisplayCount", "GetActionCooldownDuration", "IsUsableAction",
		"IsActionInRange", "IsCurrentAction", "EnableActionRangeCheck", "UsesActionText" }
	local n, real = {}, {}
	for _, k in ipairs(names) do
		real[k], n[k] = C_ActionBar[k], 0
		C_ActionBar[k] = function(...) n[k] = n[k] + 1 return real[k](...) end
	end
	local forms, pets = GetShapeshiftFormInfo, GetPetActionInfo
	n.stance, n.pet = 0, 0
	GetShapeshiftFormInfo = function(...) n.stance = n.stance + 1 return forms(...) end
	GetPetActionInfo = function(...) n.pet = n.pet + 1 return pets(...) end
	local function restore()
		for k, f in pairs(real) do C_ActionBar[k] = f end
		GetShapeshiftFormInfo, GetPetActionInfo = forms, pets
	end
	return n, restore
end

test("cooldown events rebuild no slot list and paint only cooldowns", function()
	W.actions = { [1] = { texture = "fireball", count = "3" }, [61] = { texture = "frost" } }
	W.forms = { { texture = "bear" } }
	start(nil, "DRUID")
	local n, restore = countReads()
	W.cooldowns = { [1] = { seconds = 8 } }
	for _ = 1, 5 do fire("ACTIONBAR_UPDATE_COOLDOWN") end
	restore()
	eq(n.EnableActionRangeCheck, 0, "no slot list rebuilt")
	eq(n.GetActionCooldownDuration > 0, true, "cooldowns read")
	eq(btn("main", 1).cooldown.duration.seconds, 8, "and painted")
	eq(n.GetActionTexture + n.GetActionDisplayCount + n.IsUsableAction + n.IsActionInRange + n.IsCurrentAction + n.UsesActionText, 0,
		"nothing else read")
	eq(n.stance + n.pet, 0, "the stance and pet bars untouched")
end)

test("a usable event paints the tint only, a state event the check only, charges the count only", function()
	W.actions = { [1] = { texture = "fireball", count = "3" }, [61] = { texture = "frost" } }
	start()
	local n, restore = countReads()
	W.actions[1].usable = false
	fire("ACTIONBAR_UPDATE_USABLE")
	eq(btn("main", 1).icon.vertex[1] < 0.5, true, "greyed")
	eq(n.IsUsableAction > 0 and n.GetActionCooldownDuration + n.IsCurrentAction + n.GetActionDisplayCount + n.GetActionTexture == 0, true,
		"usable: the tint's reads only")
	n.IsUsableAction, n.IsActionInRange = 0, 0
	W.actions[1].current = true
	fire("ACTIONBAR_UPDATE_STATE")
	eq(btn("main", 1).checked, true, "checked")
	eq(n.IsCurrentAction > 0 and n.IsUsableAction + n.GetActionCooldownDuration + n.GetActionDisplayCount + n.GetActionTexture == 0, true,
		"state: the check's reads only")
	n.IsCurrentAction = 0
	W.actions[1].count = "2"
	fire("SPELL_UPDATE_CHARGES")
	eq(btn("main", 1).count.text, "2", "charges: the count")
	eq(n.GetActionDisplayCount > 0 and n.IsCurrentAction + n.IsUsableAction + n.GetActionCooldownDuration + n.GetActionTexture == 0, true,
		"charges: the count's reads only")
	n.GetActionDisplayCount = 0
	W.actions[61].usable = false
	local slots = {}
	local usable = C_ActionBar.IsUsableAction
	C_ActionBar.IsUsableAction = function(s) slots[#slots + 1] = s return usable(s) end
	fire("ACTION_USABLE_CHANGED", { { slot = 61, usable = false, noMana = false } })
	C_ActionBar.IsUsableAction = usable
	restore()
	eq(table.concat(slots, ","), "61", "the changed slot only")
	eq(btn("bottomleft", 1).icon.vertex[1] < 0.5, true, "and greyed")
end)

test("the slot list is built again on a page change, a bar switched on, a profile and a preview", function()
	W.actions = { [1] = { texture = "caster" }, [73] = { texture = "cat" }, [25] = { texture = "right" } }
	start(nil, "DRUID")
	W.rangeChecked = {}
	W.bonusbar = 1
	evalStates()
	eq(W.rangeChecked[73], true, "page 7: its slots' range checks asked for")
	W.actions[73].usable = false
	fire("ACTIONBAR_UPDATE_USABLE")
	eq(btn("main", 1).icon.vertex[1] < 0.5, true, "and its buttons painted on their new slots")
	W.rangeChecked = {}
	HB.SetOption("abRight", true)
	eq(W.rangeChecked[25], true, "a bar switched on: its slots")
	W.actions[25].current = true
	fire("ACTIONBAR_UPDATE_STATE")
	eq(btn("right", 1).checked, true, "and painted by slot events")
	W.rangeChecked = {}
	HB.Notify("ProfileChanged", "other")
	eq(W.rangeChecked[25] and W.rangeChecked[73], true, "a profile: built again")
	HB.SetOption("abRight", false)
	W.rangeChecked = {}
	HB.Unlock.Open()
	eq(W.rangeChecked[25], true, "a previewed bar: its slots")
	HB.Unlock.Close()
end)
