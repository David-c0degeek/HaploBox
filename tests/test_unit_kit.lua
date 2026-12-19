-- The unit frame kit: painters, secure unit buttons, and click-casting reaching every
-- unit button (team rows from the header or made directly, pet tiles, other frames).

local RENEW = { { button = 2, mods = "shift-", kind = "spell", value = "Renew" } }

local function start(db, binds)
	HaploBoxCharDB = binds and { clickBindings = binds } or nil
	ClickCastFrames = nil
	party("Elya", "Nyra")
	login(db or {}, standardTeam("Haplo"))
end

local function bound(f) return f.attrs["shift-type2"] == "spell" and f.attrs["shift-spell2"] == "Renew" end

test("click-casting binds every header row and every pet tile", function()
	W.header = true
	W.units.partypet1 = "Wolfie"
	start({ teamFrameView = "mini" }, RENEW)
	local rows, pets = 0, 0
	for i = 1, 5 do
		local r = _G["HaploBoxHeaderUnitButton" .. i]
		if r then rows = rows + 1 eq(bound(r), true, "header row " .. i) end
		local p = _G["HaploBoxPetHeaderUnitButton" .. i]
		if p then pets = pets + 1 eq(bound(p), true, "pet tile " .. i) end
	end
	eq(rows, 5, "all five header rows")
	eq(pets, 5, "all five pet tiles")
	W.header = false
end)

test("click-casting binds every row made without a group header", function()
	W.header = false
	start({}, RENEW)
	for i = 1, 3 do
		local r = _G["HaploBoxPartyRow" .. i]
		eq(r ~= nil, true, "direct row " .. i)
		eq(bound(r), true, "direct row " .. i .. " bound")
	end
end)

test("a team member outside the group gets a row with nothing to click and no binding", function()
	W.header = false
	HaploBoxCharDB = { clickBindings = RENEW }
	ClickCastFrames = nil
	party("Elya")   -- Nyra is not in the group
	login({}, standardTeam("Haplo"))
	local away = _G.HaploBoxAwayRow1
	eq(away and away.name, "Nyra", "Nyra on an away row")
	eq((away.attrs or {})["shift-type2"], nil, "no binding")
	eq((away.attrs or {}).type1, nil, "no click action")
	for _, f in ipairs(HB.Kit.Buttons()) do eq(f == away, false, "not a unit button") end
end)

test("a unit button made later, outside the team frame, gets the bindings too", function()
	start({}, RENEW)
	local f = HB.Kit.UnitButton(CreateFrame("Button", "HaploBoxTestUnitButton", UIParent, "SecureUnitButtonTemplate"))
	eq(f.attrs.type1, "target", "left targets")
	eq(f.attrs["*type2"], "togglemenu", "right: the unit's menu")
	eq(bound(f), true, "bound like the rows")
	HB.Test.ClearClickBindings()
	eq(f.attrs["shift-type2"], nil, "and cleared with them")
	eq(ClickCastFrames[f], true, "then handed to click-casting addons")
end)

test("with no bindings a new unit button goes to click-casting addons", function()
	start({})
	local f = HB.Kit.UnitButton(CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate"))
	eq(ClickCastFrames[f], true, "listed for Clique")
	eq(HB.ClickCastGiven[f], true, "and remembered as given")
end)

test("a failing unit button hook does not stop the button or the other hooks", function()
	start({})
	local ran = false
	table.insert(HB.Kit.Created, 1, function() error("boom") end)
	table.insert(HB.Kit.Created, function() ran = true end)
	local f = HB.Kit.UnitButton(CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate"))
	eq(ran, true, "the next hook ran")
	local listed = false
	for _, b in ipairs(HB.Kit.Buttons()) do if b == f then listed = true end end
	eq(listed, true, "the button is listed")
	eq(#W.reported, 1, "the error reported")
	W.reported = {}
end)

local function painted()
	local b = HB.Kit.Bar(UIParent, { 1, 0, 0 }, { 0, 0, 0 })
	local t = b:CreateFontString(nil, "OVERLAY")
	return b, t
end

test("health: percent, missing health, offline, dead and no unit", function()
	start({})
	local b, t = painted()
	W.health = { party1 = 40 }
	HB.Kit.PaintHealth(b, t, "party1")
	eq(b.value, 40, "the bar") eq(b.max, 100, "its maximum") eq(t.text, "40%", "the percent")
	HB.Kit.PaintHealth(b, t, "party1", true)
	eq(t.text, "-60", "missing health")
	local connected = UnitIsConnected
	UnitIsConnected = function() return false end
	HB.Kit.PaintHealth(b, t, "party1")
	eq(t.text, "|cff999999offline|r", "offline") eq(b.value, 0, "empty bar")
	UnitIsConnected = connected
	W.dead = true
	HB.Kit.PaintHealth(b, t, "player")
	eq(t.text, "|cffff5555dead|r", "dead")
	W.dead = nil
	HB.Kit.PaintHealth(b, t, nil)
	eq(t.text, "", "no unit: no text") eq(b.max, 1, "an empty bar")
end)

test("health in combat: secret values go to the bar, the text only through the game's own numbers", function()
	start({})
	local b, t = painted()
	W.health = { party1 = 37 }
	W.secrets = { [37] = true }
	HB.Kit.PaintHealth(b, t, "party1", true)
	eq(b.value, 37, "the bar takes the secret")
	eq(t.text, "-63", "missing health through the game's string helpers")
	HB.Kit.PaintHealth(b, t, "party1")
	eq(t.text, "", "no percent helper: nothing rather than a guess")
	W.secrets = nil
end)

test("power and range", function()
	start({})
	local b = HB.Kit.Bar(UIParent, { 0, 0, 1 }, { 0, 0, 0 })
	HB.Kit.PaintPower(b, "party1")
	eq(b.value ~= nil, true, "a value")
	HB.Kit.PaintPower(b, nil)
	eq(b.max, 1, "no unit: empty")
	local f = CreateFrame("Frame")
	HB.Kit.PaintRange(f, "party1") eq(f.alpha, 1, "in range")
	local inRange = UnitInRange
	UnitInRange = function() return false, true end
	HB.Kit.PaintRange(f, "party1") eq(f.alpha, 0.5, "out of range")
	UnitInRange = function() return false, false end
	HB.Kit.PaintRange(f, "party1") eq(f.alpha, 1, "not checked: full")
	UnitInRange = inRange
	HB.Kit.PaintRange(f, nil) eq(f.alpha, 0.45, "no unit: dim")
	HB.Kit.PaintRange(f, "player") eq(f.alpha, 1, "myself")
end)
