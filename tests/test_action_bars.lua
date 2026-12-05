-- HaploBox action bars: the game's action slots, paged like the game's main bar, keys
-- taken from the game's bindings (as Bartender4 does).

local function start(db, class)
	W.class = class
	party("Elya", "Nyra")
	db = db or {}
	if db.modules == nil then db.modules = { actionbars = true } end
	login(db, standardTeam("Haplo"))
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
	eq(btn("bottomleft", 1).id or 0, 0, "fixed bars keep ID 0, the game reads their slot")
	eq(btn("main", 1).width, nil, "the template's own size is kept")
	eq(math.abs(btn("main", 1).scale * 45 - 36) < 0.001, true, "scaled to a 36 tile")
	eq(HaploBoxActionBarright, nil, "bars switched off are not made")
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
end)

test("unlock mode shows switched-off bars without their keys; combat closing it hides them after combat", function()
	W.bindings = { MULTIACTIONBAR3BUTTON1 = { "F1" } }
	start()
	HB.Unlock.Open()
	eq(HaploBoxActionBarright.shown, true, "previewed")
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
