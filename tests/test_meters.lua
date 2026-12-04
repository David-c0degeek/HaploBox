-- Meters: damage, healing, deaths and threat windows from the game's own meter, which
-- in combat hides its numbers and names (secret) from addons; and the leader's
-- warning when a team member pulls aggro from the tank.

local TEAM = { leader = "Haplo", order = { "Haplo", "Elya", "Nyra" }, roles = { Elya = "tank", Nyra = "healer", Haplo = "dps" } }

-- a value the game hides: any compare, sum or join on it in Lua fails the test
local function trap(label)
	local function boom() error("Lua touched a secret: " .. label, 2) end
	local t = setmetatable({}, { __tostring = function() return label end,
		__lt = boom, __le = boom, __add = boom, __sub = boom, __mul = boom, __div = boom, __mod = boom,
		__unm = boom, __concat = boom, __len = boom })
	W.secrets = W.secrets or {}
	W.secrets[t] = true
	return t
end

local function meter(byType)
	C_DamageMeter = {
		IsDamageMeterAvailable = function() return true end,
		GetCombatSessionFromType = function(seg, t)
			local list = byType[t]
			if list == nil then return nil end
			return { combatSources = list }
		end,
	}
end

local DAMAGE = {
	{ name = "Haplo", totalAmount = 12345, amountPerSecond = 456.4, classFilename = "MAGE" },
	{ name = "Elya-Realm", totalAmount = 800, amountPerSecond = 20, classFilename = "WARRIOR" },
}

local function setup(opts)
	opts = opts or {}
	W.screenW = opts.screenW or 2560
	W.me = opts.me or "Haplo"
	meter(opts.meter or { [0] = DAMAGE, [2] = {}, [9] = {} })
	party("Elya", "Nyra")
	local db = opts.db or {}
	if db.mainWindowWidth == nil then db.mainWindowWidth = 1600 end  -- these tests use a fixed width
	login(db, opts.team or TEAM)
	advance(1)
end

local function win(i) return _G["HaploBoxMeter" .. (i or 1)] end
local function row(i, w) return (w or win()).rows[i] end
local function shown(f) return f and f.shown ~= false end

test("one damage window in the main game window, sorted by the game, numbers shortened", function()
	setup()
	eq(shown(win(1)), true, "window")
	eq(win(2), nil, "only one by default")
	eq(row(1).left.text, "Haplo", "the game's first row first")
	eq(row(1).right.text, "12k (456)", "shortened")
	eq(row(2).left.text, "Elya", "realm cut")
	eq(row(1).bar.max, 12345, "bar scale: the top row")
	eq(row(1).bar.value, 12345, "bar")
	eq(shown(row(3)), false, "unused rows hidden")
	eq(win(1).title.text, "Damage - this fight", "title")
end)

local function threatWorld(statuses)
	W.units.party1target = "Boar"
	W.units.target = "Boar"
	UnitDetailedThreatSituation = function(u, mob)
		local s = statuses[u]
		if not s then return nil end
		return s[1], s[2], s[3]
	end
end

local function warnings()
	local n = 0
	for _, l in ipairs(W.printed) do if l:find("has aggro", 1, true) then n = n + 1 end end
	return n
end

-- what a font string's SetFormattedText was given
local function capture(fs)
	fs.SetFormattedText = function(self, fmt, ...) self.fmt, self.args = fmt, { ... } end
end

test("in combat the hidden values go to the bar and the text as they are", function()
	local list = {}
	setup({ meter = { [0] = list, [9] = {} } })
	local total, ps, name = trap("T"), trap("P"), trap("N")
	list[1] = { name = name, totalAmount = total, amountPerSecond = ps, classFilename = "MAGE" }
	W.combat = true
	capture(row(1).left)
	capture(row(1).right)
	HB.PaintMeters()
	eq(shown(row(1)), true, "row shown, nothing in Lua touched the secrets")
	eq(row(1).bar.value, total, "bar gets the secret")
	eq(row(1).bar.max, total, "scaled by the top row")
	eq(row(1).left.fmt, "%s", "name through the format")
	eq(row(1).left.args[1], name, "the secret name itself")
	eq(row(1).right.fmt, "%.0f (%.0f)", "numbers through the format")
	eq(row(1).right.args[1], total, "total")
	eq(row(1).right.args[2], ps, "per second")
end)

test("threat in combat with hidden values: shown in the client's order, through the format", function()
	setup({ db = { meterKind1 = "threat" } })
	local p1, p2 = trap("a"), trap("b")
	W.units.party1target = "Boar"
	UnitDetailedThreatSituation = function(u)
		if u == "player" then return trap("t1"), trap("s1"), p1 end
		if u == "party1" then return trap("t2"), trap("s2"), p2 end
	end
	W.combat = true
	capture(row(1).right)
	HB.PaintMeters()
	eq(shown(row(2)), true, "both rows")
	eq(row(1).left.text, "Haplo", "player first: no sort")
	eq(row(1).bar.value, p1, "bar gets the secret")
	eq(row(1).right.args[1], p1, "percent through the format")
end)

test("a title click into threat in combat keeps it updated (no warning needed)", function()
	setup({ db = { meterKind1 = "deaths", meterAggroAlert = false } })
	local pct = 40
	W.units.party1target = "Boar"
	UnitDetailedThreatSituation = function(u) if u == "player" then return false, 1, pct end end
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	advance(1)
	local tb = win(1).titleButton
	tb.scripts.OnClick(tb, "LeftButton")   -- the real title click
	eq(row(1).right.text, "40%", "threat now")
	pct = 77
	advance(2)
	eq(row(1).right.text, "77%", "kept up to date")
end)

test("a team tank set during a fight starts the leader's warning", function()
	setup({ team = { leader = "Haplo", order = TEAM.order, roles = {} } })
	threatWorld({ party1 = { false, 1, 90 }, party2 = { true, 3, 100 } })
	W.printed = {}
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	advance(2)
	eq(warnings(), 0, "no tank yet")
	HaploBoxTeam.roles.Elya = "tank"
	fire("GROUP_ROSTER_UPDATE")
	advance(2)
	eq(warnings(), 1, "tank known: warned")
end)

test("unlock mode shows no meter outside the main game window", function()
	setup({ screenW = 1280 })
	HB.Unlock.Open()
	eq(win(1), nil, "none in a small window")
	HB.Unlock.Close()
end)

test("unlock mode previews a meter in the main game window", function()
	setup({ db = { meterWindows = "0" } })
	eq(win(1), nil, "none set")
	HB.Unlock.Open()
	eq(shown(win(1)), true, "preview")
	HB.Unlock.Close()
	eq(shown(win(1)), false, "gone after")
end)

test("2 and 3 windows, each with its kind; the title click cycles; right-click all fights", function()
	setup({ db = { meterWindows = "3" } })
	eq(shown(win(3)), true, "three")
	eq(win(2).title.text, "Healing - this fight", "second: healing")
	eq(win(3).title.text, "Threat", "third: threat")
	HB.SetOption("meterWindows", "1")
	eq(shown(win(2)), false, "back to one")
	HB.SetOption("meterKind1", "deaths")
	eq(win(1).title.text, "Deaths - this fight", "deaths")
	HB.SetOption("meterSeg1", "overall")
	eq(win(1).title.text, "Deaths - all fights", "all fights")
end)

test("deaths: who and when; the damage window names who died", function()
	setup({ meter = { [0] = DAMAGE, [9] = { { name = "Nyra", deathTimeSeconds = 75, classFilename = "PRIEST" } } } })
	eq(win(1).foot.text, "Died: Nyra", "footer")
	HB.db.meterKind1 = "deaths"
	HB.PaintMeters()
	eq(row(1).left.text, "Nyra", "who")
	eq(row(1).right.text, "1:15", "when")
end)

test("a paint that fails half way leaves no old death line", function()
	setup({ meter = { [0] = DAMAGE, [9] = { { name = "Nyra", deathTimeSeconds = 75, classFilename = "PRIEST" } } } })
	eq(win(1).foot.text, "Died: Nyra", "footer first")
	row(1).left.SetText = function() error("paint failed") end
	HB.PaintMeters()
	eq(shown(win(1).foot), false, "death line hidden")
	eq(shown(row(1)), false, "rows hidden")
end)

test("no meter in the client: empty rows, no error", function()
	setup({ meter = {} })
	C_DamageMeter = nil
	HB.PaintMeters()
	eq(shown(row(1)), false, "nothing")
end)

test("main game window only: a leader in a small window gets none", function()
	setup({ screenW = 1280 })
	eq(win(1), nil, "small leader window")
end)

test("main game window only: a follower in a main-sized window gets one", function()
	setup({ screenW = 2560, me = "Elya" })
	eq(shown(win(1)), true, "follower in the main window")
end)


test("threat: the tank's target, highest first", function()
	setup({ db = { meterKind1 = "threat" } })
	threatWorld({ player = { false, 1, 40 }, party1 = { true, 3, 100 }, party2 = { false, 0, 10 } })
	HB.PaintMeters()
	eq(row(1).left.text, "Elya", "tank first")
	eq(row(1).right.text, "100% *", "tanking")
	eq(row(2).left.text, "Haplo", "then me")
	eq(row(3).right.text, "10%", "healer")
end)


local function fight(statuses, opts)
	setup(opts)
	threatWorld(statuses)
	W.printed = {}
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	advance(3)
end

test("aggro: a follower who pulls the tank's target warns the leader once", function()
	fight({ party1 = { false, 1, 90 }, party2 = { true, 3, 100 } })
	eq(warnings(), 1, "warned once")
	eq(printedMatching("Nyra has aggro"), 1, "who")
	advance(20)
	eq(warnings(), 1, "same mob: not again")
end)

test("aggro: also with no meter window at all (small leader window)", function()
	fight({ party1 = { false, 1, 90 }, party2 = { true, 3, 100 } }, { screenW = 1280 })
	eq(win(1), nil, "no window")
	eq(warnings(), 1, "still warned")
end)

test("aggro: none when the tank holds it", function()
	fight({ party1 = { true, 3, 100 }, party2 = { false, 2, 95 } })
	eq(warnings(), 0, "tank holds")
end)

test("aggro: none with no team tank", function()
	fight({ party1 = { false, 1, 90 }, party2 = { true, 3, 100 } }, { team = { leader = "Haplo", order = TEAM.order, roles = {} } })
	eq(warnings(), 0, "no tank")
end)

test("aggro: none when switched off", function()
	fight({ party1 = { false, 1, 90 }, party2 = { true, 3, 100 } }, { db = { meterAggroAlert = false } })
	eq(warnings(), 0, "off")
end)

test("aggro: none on a follower", function()
	fight({ party1 = { false, 1, 90 }, party2 = { true, 3, 100 } }, { me = "Nyra" })
	eq(warnings(), 0, "not the leader")
end)

test("aggro: a second mob warns again, but not within 5 seconds", function()
	fight({ party1 = { false, 1, 90 }, party2 = { true, 3, 100 } })
	eq(warnings(), 1, "first mob")
	W.units.party1target = "Wolf"
	advance(1)   -- about 3.5 s after the first warning
	eq(warnings(), 1, "within 5 seconds")
	advance(3)
	eq(warnings(), 2, "new mob, later")
end)

test("aggro: hidden threat values never warn and never fail", function()
	fight({ party1 = { false, trap("s1"), 90 }, party2 = { true, trap("s2"), trap("p") } })
	eq(warnings(), 0, "nothing")
end)

test("switched off: no windows, nothing registered", function()
	setup({ db = { modules = { meters = false } } })
	eq(win(1), nil, "no window")
	HB.SetOption("meterWindows", "2")
	eq(win(1), nil, "options do not make one")
	fire("PLAYER_ENTERING_WORLD")
	eq(win(1), nil, "nor events")
end)

test("threat follows my target out of combat (no team tank)", function()
	setup({ db = { meterKind1 = "threat" }, team = { leader = "Haplo", order = TEAM.order, roles = {} } })
	W.units.target = "Boar"
	UnitDetailedThreatSituation = function(u) if u == "player" then return false, 1, 40 end end
	HB.PaintMeters()
	eq(row(1).right.text, "40%", "shown")
	W.units.target = nil
	fire("PLAYER_TARGET_CHANGED")
	advance(1)
	eq(shown(row(1)), false, "cleared with the target")
end)

test("threat follows the tank's target", function()
	setup({ db = { meterKind1 = "threat" } })
	W.units.party1target = "Boar"
	UnitDetailedThreatSituation = function(u) if u == "party1" then return true, 3, 100 end end
	HB.PaintMeters()
	eq(row(1).left.text, "Elya", "tank's mob")
	W.units.party1target = nil
	fire("UNIT_TARGET", "party1")
	advance(1)
	eq(shown(row(1)), false, "cleared with the tank's target")
end)

test("a new fight's ticker survives the old one's last callback", function()
	setup({ db = { meterKind1 = "threat", meterAggroAlert = false } })
	local pct = 10
	W.units.party1target = "Boar"
	UnitDetailedThreatSituation = function(u) if u == "player" then return false, 1, pct end end
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	advance(0.2)
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	advance(1)   -- the old chain's pending callback runs here
	pct = 60
	advance(2)
	eq(row(1).right.text, "60%", "still updating")
end)

test("a title click goes through the settings: an open settings page shows the new choice, one redraw", function()
	setup({ db = { meterWindows = "2" } })
	HB.OpenOptions("meters")
	local kind = HB.SettingControls["meterKind1"][1]
	local seg = HB.SettingControls["meterSeg2"][1]
	eq(kind.value, "damage", "before")
	local redraws, update = 0, HB.UpdateMeters
	HB.UpdateMeters = function(...) redraws = redraws + 1 return update(...) end
	HB.MeterTitleClick(1, "LeftButton")
	HB.UpdateMeters = update
	eq(HB.db.meterKind1, "healing", "next kind saved")
	eq(kind.value, "healing", "the open page follows")
	eq(redraws, 1, "one redraw")
	HB.MeterTitleClick(2, "RightButton")
	eq(HB.db.meterSeg2, "overall", "all fights saved")
	eq(seg.value, "overall", "the open page follows")
	eq(win(2).title.text, "Healing - all fights", "the window follows")
end)

local function many(n)
	local t = {}
	for i = 1, n do t[i] = { name = "P" .. i, totalAmount = 1000 - i, amountPerSecond = 1, classFilename = "MAGE" } end
	return t
end
local function grip(i) return HB.Unlock.Mover("meter" .. (i or 1)).grip end
local function drag(g, dx, dy)
	W.cursorX, W.cursorY = 0, 0
	g.scripts.OnMouseDown(g)
	W.cursorX, W.cursorY = dx, dy
	g.scripts.OnUpdate(g)
end

test("unlock mode: the corner grip resizes a meter: width and rows, the top-left corner stays", function()
	UIParent.width, UIParent.height = 1600, 900
	setup({ meter = { [0] = many(12), [2] = {}, [9] = {} } })
	eq(win(1).width, 200, "default width")
	eq(win(1).n, 8, "default rows")
	HB.Unlock.Open()
	local g = grip()
	assert(g, "meter windows can be resized")
	drag(g, 20, -28)
	eq(HB.db.meterW1, 220, "wider, up to the screen edge (20 px)")
	eq(HB.db.meterRows1, 10, "two rows more (14 each)")
	eq(win(1).width, 220, "the window follows")
	eq(win(1).height, 16 + 10 * 14 + 16, "and its height")
	eq(shown(row(10)), true, "the 10th row shows")
	eq(shown(row(11)), false, "the 11th does not")
	local p = HB.db.meterPos1
	assert(p, "the corner it stood at is saved")
	eq(p[1], 1600 - 20 - 200, "its left edge before the resize")
	g.scripts.OnMouseUp(g)
	drag(g, -1000, 1000)
	eq(HB.db.meterW1, 120, "no narrower than 120")
	eq(HB.db.meterRows1, 3, "no fewer than 3 rows")
	eq(shown(row(4)), false, "rows past 3 hidden")
	g.scripts.OnMouseUp(g)
	drag(g, 1000, -1000)
	eq(HB.db.meterW1, 220, "no wider than the screen's right edge (1600 - 1380)")
	eq(win(1).point[4] + win(1).width, 1600, "the grip stays on the screen")
	eq(HB.db.meterRows1, 20, "no more than 20 rows")
	eq(shown(row(12)), true, "all 12 sources show")
	g.scripts.OnMouseUp(g)
	HB.db.meterPos1 = { 100, 800 }
	HB.UpdateMeters()
	drag(g, 1000, -1000)
	eq(HB.db.meterW1, 500, "moved inward: up to 500 wide")
	g.scripts.OnMouseUp(g)
	HB.db.meterPos1 = { 100, 100 }
	HB.UpdateMeters()
	eq(win(1).n, 4, "near the bottom: only the rows that fit (100 - 32) / 14")
	eq(win(1).point[5] - win(1).height >= 0, true, "the bottom edge stays on the screen")
	HB.Unlock.Close()
	UIParent.width, UIParent.height = nil, nil
end)

test("a click on the grip without a drag saves nothing", function()
	UIParent.width, UIParent.height = 1600, 900
	setup()
	HB.Unlock.Open()
	local g = grip()
	drag(g, 0, 0)
	g.scripts.OnMouseUp(g)
	eq(rawget(HB.db, "meterW1"), nil, "no width saved")
	eq(rawget(HB.db, "meterRows1"), nil, "no rows saved")
	eq(HB.db.meterPos1, nil, "the default place stays")
	eq(win(1).point[1], "BOTTOMRIGHT", "still at the default place")
	drag(g, 400, 0)   -- rightward at the default place: 20 px of room
	g.scripts.OnMouseUp(g)
	HB.db.meterPos1, HB.db.meterW1, HB.db.meterRows1 = nil, nil, nil
	HB.UpdateMeters()
	HB.db.meterPos1 = { 1400, 600 }
	HB.UpdateMeters()
	drag(g, 300, 0)   -- already 200 wide at 1400: no room to the right
	g.scripts.OnMouseUp(g)
	eq(rawget(HB.db, "meterW1"), nil, "a clamped no-op writes no width")
	eq(rawget(HB.db, "meterRows1"), nil, "nor rows")
	HB.Unlock.Close()
	UIParent.width, UIParent.height = nil, nil
end)

test("a saved corner past the screen edge still shows the whole window; moving inward restores its size", function()
	UIParent.width, UIParent.height = 1600, 900
	setup({ db = { meterPos1 = { 1599, 40 }, meterW1 = 300, meterRows1 = 12 } })
	local w = win(1)
	eq(w.width, 120, "only the minimum fits there")
	eq(w.n, 3, "and the minimum rows")
	eq(w.point[4] + w.width <= 1600, true, "the right edge on the screen")
	eq(w.point[5] - w.height >= 0, true, "the bottom edge on the screen")
	eq(HB.db.meterPos1[1], 1599, "the saved corner is not rewritten")
	HB.Unlock.Open()
	HB.Unlock.Mover("meter1").el.place(200, 700)
	eq(w.width, 300, "moved inward: its saved width again")
	eq(w.n, 12, "and its saved rows")
	HB.Unlock.Close()
	UIParent.width, UIParent.height = nil, nil
end)

test("a resize cut short by combat restores the exact saved values, the default corner too", function()
	UIParent.width, UIParent.height = 1600, 900
	setup()
	HB.Unlock.Open()
	local g = grip()
	drag(g, 10, -14)
	eq(HB.db.meterW1, 210, "resizing")
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	eq(rawget(HB.db, "meterW1"), nil, "no width saved, as before")
	eq(rawget(HB.db, "meterRows1"), nil, "no rows saved")
	eq(HB.db.meterPos1, nil, "back to the default corner")
	eq(win(1).width, 200, "the default size again")
	eq(win(1).point[1], "BOTTOMRIGHT", "at the default place")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	UIParent.width, UIParent.height = nil, nil
end)

test("each profile keeps its own meter sizes; a switch resizes an open window", function()
	setup({ meter = { [0] = many(12), [2] = {}, [9] = {} } })
	HB.db.meterW1, HB.db.meterRows1 = 300, 12
	HB.UpdateMeters()
	eq(win(1).width, 300, "sized")
	local first = HB.Profiles.Active()
	HB.Profiles.New("Small")
	HB.Profiles.Pick("Small")
	HB.db.meterW1, HB.db.meterRows1 = 150, 4
	HB.Profiles.Pick(first)
	advance(1)
	eq(win(1).width, 300, "the first profile's width")
	eq(win(1).n, 12, "and rows")
	HB.Profiles.Pick("Small")
	advance(1)
	eq(win(1).width, 150, "the other profile's width")
	eq(shown(row(5)), false, "rows from the bigger layout hidden")
end)

test("imported meter sizes are checked; out-of-range values are held to the bounds", function()
	local c = HB.Profiles.Clean({ meterW1 = 260, meterRows2 = 6, meterW3 = "x", meterRows1 = 0 / 0 })
	eq(c.meterW1, 260, "kept")
	eq(c.meterRows2, 6, "kept")
	eq(c.meterW3, nil, "not a number")
	eq(c.meterRows1, nil, "not a number (NaN)")
	c = HB.Profiles.Clean({ meterW1 = 5000, meterW2 = 100, meterRows1 = 21, meterRows2 = 2, meterRows3 = 4.5 })
	eq(c.meterW1, nil, "wider than a resize allows: dropped")
	eq(c.meterW2, nil, "narrower: dropped")
	eq(c.meterRows1, nil, "too many rows: dropped")
	eq(c.meterRows2, nil, "too few: dropped")
	eq(c.meterRows3, nil, "not whole: dropped")
	setup({ db = { meterW1 = 5000, meterRows1 = 99 } })
	eq(win(1).width, 500, "held to 500")
	eq(win(1).n, 20, "held to 20 rows")
	-- a real export and import keeps sizes inside the bounds and drops the rest
	local P = HB.Profiles
	HB.db.meterW1, HB.db.meterRows1, HB.db.meterW2 = 260, 6, 400
	eq(P.Import(P.Export(P.Active()), "Copy"), "Copy", "imported")
	local got = P.Content("Copy")
	eq(got.meterW1, 260, "width kept")
	eq(got.meterRows1, 6, "rows kept")
	eq(got.meterW2, 400, "the second window's width kept")
	P.Import(P.Encode({ meterW1 = 9000, meterRows1 = 2.5, meterKind1 = "healing" }), "Bad")
	local b = P.Content("Bad")
	eq(b and b.meterW1, nil, "too wide: dropped on import")
	eq(b and b.meterRows1, nil, "not whole: dropped on import")
	P.Import(P.Encode({ meterKind1 = "healing" }), "Old")
	eq(P.Content("Old").meterW1, nil, "an old profile without sizes stays on the defaults")
end)

test("a resize in one direction keeps the other direction's saved size", function()
	UIParent.width, UIParent.height = 1600, 900
	setup({ db = { meterPos1 = { 200, 100 }, meterRows1 = 12 } })
	eq(win(1).n, 4, "near the bottom: 4 of its 12 rows")
	HB.Unlock.Open()
	local g = grip()
	drag(g, 60, -60)   -- wider and down: no room below
	W.cursorX, W.cursorY = 60, 0   -- back up: only wider
	g.scripts.OnUpdate(g)
	g.scripts.OnMouseUp(g)
	eq(HB.db.meterW1, 260, "the new width")
	eq(HB.db.meterRows1, 12, "the rows wish kept")
	HB.Unlock.Mover("meter1").el.place(200, 700)
	eq(win(1).width, 260, "moved inward: the new width")
	eq(win(1).n, 12, "and its 12 rows")
	HB.Unlock.Close()
	UIParent.width, UIParent.height = nil, nil
end)
