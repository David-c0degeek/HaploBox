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
		GetCombatSessionFromType = function(_, t)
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
	W.me = opts.me or "Haplo"
	meter(opts.meter or { [0] = DAMAGE, [2] = {}, [9] = {} })
	party("Elya", "Nyra")
	login(opts.db or {}, opts.team or CopyTable(TEAM))   -- a slash may change the team
	setMainView(opts.main ~= false)
	advance(1)
end

local function win(i) return _G["HaploBoxMeter" .. (i or 1)] end
local function row(i, w) return (w or win()).rows[i] end
local function shown(f) return f and f.shown ~= false end

test("one damage window in the Main view, sorted by the game, numbers in the client's short form", function()
	setup()
	eq(shown(win(1)), true, "window")
	eq(win(2), nil, "only one by default")
	eq(row(1).left.text, "Haplo", "the game's first row first")
	eq(row(1).right.text, "12.3k (456.4)", "total and per second, each as the client writes it")
	eq(row(2).left.text, "Elya", "realm cut")
	eq(row(1).bar.max, 12345, "bar scale: the top row")
	eq(row(1).bar.value, 12345, "bar")
	eq(shown(row(3)), false, "unused rows hidden")
	eq(win(1).title.text, "Damage - this fight", "title")
end)

local function threatWorld(statuses)
	W.units.party1target = "Boar"
	W.units.target = "Boar"
	UnitDetailedThreatSituation = function(u)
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

test("a per-second amount is cut to two decimals, rounded down", function()
	local list = { { name = "Haplo", totalAmount = 1840, amountPerSecond = 83.636363636364, classFilename = "MAGE" },
		{ name = "Elya", totalAmount = 1500, amountPerSecond = 1836.5, classFilename = "MAGE" },
		{ name = "Nyra", totalAmount = 900, amountPerSecond = 0.4, classFilename = "MAGE" },
		{ name = "Ori", totalAmount = 800, amountPerSecond = 999.999, classFilename = "MAGE" } }
	setup({ meter = { [0] = list, [9] = {} } })
	eq(row(1).right.text, "1.8k (83.63)", "two decimals, down")
	eq(row(2).right.text, "1.5k (1.8k)", "a large one still in the client's short form")
	eq(row(3).right.text, "900 (0.4)", "fewer decimals stay as they are")
	eq(row(4).right.text, "800 (999.99)", "just under a thousand is not rounded up over it")
	list[1].amountPerSecond, list[2].amountPerSecond = 0.29, 0.2899
	HB.Test.PaintMeters()
	eq(row(1).right.text, "1.8k (0.29)", "an exact hundredth stays")
	eq(row(2).right.text, "1.5k (0.28)", "just under it goes down")
end)

test("in combat the hidden values go to the bar and the text as they are", function()
	local list = {}
	setup({ meter = { [0] = list, [9] = {} } })
	local total, ps, name = trap("T"), trap("P"), trap("N")
	list[1] = { name = name, totalAmount = total, amountPerSecond = ps, classFilename = "MAGE" }
	W.combat = true
	capture(row(1).left)
	capture(row(1).right)
	HB.Test.PaintMeters()
	eq(shown(row(1)), true, "row shown, nothing in Lua touched the secrets")
	eq(row(1).bar.value, total, "bar gets the secret")
	eq(row(1).bar.max, total, "scaled by the top row")
	eq(row(1).left.fmt, "%s", "name through the format")
	eq(row(1).left.args[1], name, "the secret name itself")
	eq(row(1).right.fmt, "%s (%s)", "the client's two short forms through the format")
	local a, b = row(1).right.args[1], row(1).right.args[2]
	eq(W.abbreviated[a], total, "first the total's")
	eq(W.abbreviated[b], ps, "then the per-second's")
	assert(a ~= b, "two different hidden texts")
	W.abbreviated = nil
end)

test("a row with an amount missing shows no numbers, not the ones it had; zero is a number", function()
	local list = { { name = "Haplo", totalAmount = 12345, amountPerSecond = 456.4, classFilename = "MAGE" } }
	setup({ meter = { [0] = list, [9] = {} } })
	eq(row(1).right.text, "12.3k (456.4)", "filled")
	list[1].amountPerSecond = nil
	HB.Test.PaintMeters()
	eq(row(1).right.text, "", "no per-second amount: empty")
	eq(#W.reported, 0, "and no error")
	list[1].totalAmount, list[1].amountPerSecond = 0, 0
	HB.Test.PaintMeters()
	eq(row(1).right.text, "0 (0)", "zero is shown")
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
	HB.Test.PaintMeters()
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

test("the tank's name read late in a fight starts the leader's warning", function()
	setup({ main = false })
	threatWorld({ party1 = { false, 1, 90 }, party2 = { true, 3, 100 } })
	W.printed = {}
	W.units.party1 = nil
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	advance(3)
	eq(warnings(), 0, "the tank's token has no name yet")
	W.units.party1 = "Elya"
	fire("UNIT_NAME_UPDATE", "party1")
	advance(3)
	eq(warnings(), 1, "the tank known: warned")
end)

test("unlock mode shows no meter outside the Main view", function()
	setup({ main = false })
	HB.Unlock.Open()
	eq(shown(win(1)), false, "none in the Follower view")
	HB.Unlock.Close()
end)

test("unlock mode previews a meter in the Main view", function()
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
	HB.Test.PaintMeters()
	eq(row(1).left.text, "Nyra", "who")
	eq(row(1).right.text, "1:15", "when")
end)

test("a paint that fails half way leaves no old death line", function()
	setup({ meter = { [0] = DAMAGE, [9] = { { name = "Nyra", deathTimeSeconds = 75, classFilename = "PRIEST" } } } })
	eq(win(1).foot.text, "Died: Nyra", "footer first")
	row(1).left.SetText = function() error("paint failed") end
	HB.Test.PaintMeters()
	eq(shown(win(1).foot), false, "death line hidden")
	eq(shown(row(1)), false, "rows hidden")
end)

test("no meter in the client: empty rows, no error", function()
	setup({ meter = {} })
	C_DamageMeter = nil
	HB.Test.PaintMeters()
	eq(shown(row(1)), false, "nothing")
end)

test("Main view only: a leader in the Follower view gets none", function()
	setup({ main = false })
	eq(shown(win(1)), false, "leader in the Follower view")
end)

test("Main view only: a follower in the Main view gets one", function()
	setup({ me = "Elya" })
	eq(shown(win(1)), true, "follower in the Main view")
end)


test("meters show where their choice says: the Main view, the leader only or every character", function()
	setup({ main = false, db = { meterShowOn = "leader" } })
	eq(shown(win(1)), true, "the leader only: the leader in the Follower view")
	SlashCmdList.HAPLOBOX("leader Elya")
	advance(1)
	eq(shown(win(1)), false, "the lead moved: gone")
	eq(HB.Profiles.IsMainView(), false, "the view stays")
	setup({ me = "Elya", db = { meterShowOn = "leader" } })
	eq(shown(win(1)), false, "a follower in the Main view: none")
	HB.SetOption("meterShowOn", "main")
	eq(shown(win(1)), true, "the Main view")
	setup({ me = "Elya", main = false, db = { meterShowOn = "all" } })
	eq(shown(win(1)), true, "every character: a follower in the Follower view")
end)

-- counts the game's clears
local function clears()
	local n = 0
	C_DamageMeter.ResetAllCombatSessions = function() n = n + 1 end
	return function() return n end
end

test("Clear: a button on each meter window's title clears every fight, out of combat only", function()
	setup()
	local count = clears()
	local b = win(1).clear
	eq(b:IsShown(), true, "shown out of combat")
	eq(b.height, 16, "the kit's height for a slim title bar")
	local t = win(1).title
	eq(t.point[1] .. t.point[3], "RIGHTLEFT", "the title ends at the button")
	eq(t.point[2], b, "at the Clear button")
	b.scripts.OnClick(b)
	eq(count(), 1, "cleared")
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	eq(b:IsShown(), false, "hidden in combat")
	b.scripts.OnClick(b)
	eq(count(), 1, "never in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(b:IsShown(), true, "back after combat")
end)

test("the meters clear themselves 5 minutes after a fight or a login, unless a fight starts first", function()
	setup()
	local count = clears()
	fire("PLAYER_ENTERING_WORLD", true, false)
	advance(299)
	eq(count(), 0, "not yet")
	advance(2)
	eq(count(), 1, "5 minutes after the login")
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	advance(400)
	eq(count(), 1, "never in a fight")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(150)
	fire("PLAYER_ENTERING_WORLD", false, false)   -- a zone change halfway
	advance(151)
	eq(count(), 2, "5 minutes after the fight; a zone change does not push it back")
	fire("PLAYER_REGEN_ENABLED")
	advance(100)
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(299)
	eq(count(), 2, "a new fight started the wait again")
	advance(2)
	eq(count(), 3, "then cleared")
	fire("PLAYER_REGEN_ENABLED")
	HB.SetOption("meterAutoClear", false)
	advance(301)
	eq(count(), 3, "switched off: a waiting clear is dropped")
	HB.SetOption("meterAutoClear", true)
	fire("PLAYER_REGEN_ENABLED")
	HB.SetOption("meterWindows", "0")
	advance(301)
	eq(count(), 3, "no meter on this character: its data stays")
	HB.SetOption("meterWindows", "1")
	fire("PLAYER_REGEN_ENABLED")
	HB.SetOption("meterShowOn", "leader")
	SlashCmdList.HAPLOBOX("leader Elya")
	advance(301)
	eq(count(), 3, "meters moved to the leader only: this follower's data stays")
end)

test("threat: the tank's target, highest first", function()
	setup({ db = { meterKind1 = "threat" } })
	threatWorld({ player = { false, 1, 40 }, party1 = { true, 3, 100 }, party2 = { false, 0, 10 } })
	HB.Test.PaintMeters()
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

test("aggro: also with no meter window at all (leader in the Follower view)", function()
	fight({ party1 = { false, 1, 90 }, party2 = { true, 3, 100 } }, { main = false })
	eq(shown(win(1)), false, "no window")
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
	HB.Test.PaintMeters()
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
	HB.Test.PaintMeters()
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

test("a title click goes through the settings: an open settings page shows the new choice, the window follows", function()
	setup({ db = { meterWindows = "2" } })
	HB.OpenOptions("meters")
	local kind = HB.Test.SettingControls["meterKind1"][1]
	local seg = HB.Test.SettingControls["meterSeg2"][1]
	eq(kind.value, "damage", "before")
	HB.Test.MeterTitleClick(1, "LeftButton")
	eq(HB.db.meterKind1, "healing", "next kind saved")
	eq(kind.value, "healing", "the open page follows")
	assert(win(1).title.text:find("^Healing"), "the window follows: " .. tostring(win(1).title.text))
	HB.Test.MeterTitleClick(2, "RightButton")
	eq(HB.db.meterSeg2, "overall", "all fights saved")
	eq(seg.value, "overall", "the open page follows")
	eq(win(2).title.text, "Healing - all fights", "the window follows")
end)

local function many(n)
	local t = {}
	for i = 1, n do t[i] = { name = "P" .. i, totalAmount = 1000 - i, amountPerSecond = 1, classFilename = "MAGE" } end
	return t
end
local function grip(i) return HB.Test.UnlockMover("meter" .. (i or 1)).grip end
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
	eq(HB.layout.meterW1, 220, "wider, up to the screen edge (20 px)")
	eq(HB.layout.meterRows1, 10, "two rows more (14 each)")
	eq(win(1).width, 220, "the window follows")
	eq(win(1).height, 16 + 10 * 14 + 16, "and its height")
	eq(shown(row(10)), true, "the 10th row shows")
	eq(shown(row(11)), false, "the 11th does not")
	local p = HB.layout.meterPos1
	assert(p, "the corner it stood at is saved")
	eq(p[1], 1600 - 20 - 200, "its left edge before the resize")
	g.scripts.OnMouseUp(g)
	drag(g, -1000, 1000)
	eq(HB.layout.meterW1, 120, "no narrower than 120")
	eq(HB.layout.meterRows1, 3, "no fewer than 3 rows")
	eq(shown(row(4)), false, "rows past 3 hidden")
	g.scripts.OnMouseUp(g)
	drag(g, 1000, -1000)
	eq(HB.layout.meterW1, 220, "no wider than the screen's right edge (1600 - 1380)")
	eq(win(1).point[4] + win(1).width, 1600, "the grip stays on the screen")
	eq(HB.layout.meterRows1, 20, "no more than 20 rows")
	eq(shown(row(12)), true, "all 12 sources show")
	g.scripts.OnMouseUp(g)
	HB.layout.meterPos1 = { 100, 800 }
	HB.Test.UpdateMeters()
	drag(g, 1000, -1000)
	eq(HB.layout.meterW1, 500, "moved inward: up to 500 wide")
	g.scripts.OnMouseUp(g)
	HB.layout.meterPos1 = { 100, 100 }
	HB.Test.UpdateMeters()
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
	eq(HB.layout.meterPos1, nil, "the default place stays")
	eq(win(1).point[1], "BOTTOMRIGHT", "still at the default place")
	drag(g, 400, 0)   -- rightward at the default place: 20 px of room
	g.scripts.OnMouseUp(g)
	HB.layout.meterPos1, HB.layout.meterW1, HB.layout.meterRows1 = nil, nil, nil
	HB.Test.UpdateMeters()
	HB.layout.meterPos1 = { 1400, 600 }
	HB.Test.UpdateMeters()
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
	eq(HB.layout.meterPos1[1], 1599, "the saved corner is not rewritten")
	HB.Unlock.Open()
	HB.Test.UnlockMover("meter1").el.place(200, 700)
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
	eq(HB.layout.meterW1, 210, "resizing")
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	eq(HB.layout.meterW1, nil, "no width saved, as before")
	eq(HB.layout.meterRows1, nil, "no rows saved")
	eq(HB.layout.meterPos1, nil, "back to the default corner")
	eq(win(1).width, 200, "the default size again")
	eq(win(1).point[1], "BOTTOMRIGHT", "at the default place")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	UIParent.width, UIParent.height = nil, nil
end)

test("each layout keeps its own meter sizes, and a profile switch keeps them; a layout change resizes an open window", function()
	setup({ meter = { [0] = many(12), [2] = {}, [9] = {} } })
	HB.layout.meterW1, HB.layout.meterRows1 = 300, 12
	HB.Test.UpdateMeters()
	eq(win(1).width, 300, "sized")
	HB.Profiles.New("Other")
	HB.Profiles.Pick("Other")
	advance(1)
	eq(win(1).width, 300, "another profile: the same layout")
	HB.Profiles.SetPreviewLayout("tank")
	HB.layout.meterW1, HB.layout.meterRows1 = 150, 4
	HB.Test.UpdateMeters()
	HB.Profiles.SetPreviewLayout(nil)
	advance(1)
	eq(win(1).width, 300, "this window's layout again")
	eq(win(1).n, 12, "and rows")
	HB.Profiles.SetPreviewLayout("tank")
	advance(1)
	eq(win(1).width, 150, "the other layout's width")
	eq(shown(row(5)), false, "rows from the bigger layout hidden")
	HB.Profiles.SetPreviewLayout(nil)
end)

test("received meter sizes are checked; out-of-range values are held to the bounds", function()
	local c = HB.Test.CleanLayout({ meterW1 = 260, meterRows2 = 6, meterW3 = "x", meterRows1 = 0 / 0 })
	eq(c.meterW1, 260, "kept")
	eq(c.meterRows2, 6, "kept")
	eq(c.meterW3, nil, "not a number")
	eq(c.meterRows1, nil, "not a number (NaN)")
	c = HB.Test.CleanLayout({ meterW1 = 5000, meterW2 = 100, meterRows1 = 21, meterRows2 = 2, meterRows3 = 4.5 })
	eq(c.meterW1, nil, "wider than a resize allows: dropped")
	eq(c.meterW2, nil, "narrower: dropped")
	eq(c.meterRows1, nil, "too many rows: dropped")
	eq(c.meterRows2, nil, "too few: dropped")
	eq(c.meterRows3, nil, "not whole: dropped")
	setup({ db = { meterW1 = 5000, meterRows1 = 99 } })
	eq(win(1).width, 500, "held to 500")
	eq(win(1).n, 20, "held to 20 rows")
	-- a real layout string keeps sizes inside the bounds and drops the rest
	local P = HB.Profiles
	HB.layout.meterW1, HB.layout.meterRows1, HB.layout.meterW2 = 260, 6, 400
	local got = P.DecodeLayout(P.EncodeLayout(P.LayoutContent(P.LayoutKind())))
	eq(got.meterW1, 260, "width kept")
	eq(got.meterRows1, 6, "rows kept")
	eq(got.meterW2, 400, "the second window's width kept")
	local b = P.DecodeLayout(P.EncodeLayout({ meterW1 = 260 }):gsub("260", "9000"))
	eq(b.meterW1, nil, "out of bounds in a string: dropped")
	eq(P.Clean(HB.db).meterW1, nil, "a profile holds no meter sizes")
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
	eq(HB.layout.meterW1, 260, "the new width")
	eq(HB.layout.meterRows1, 12, "the rows wish kept")
	HB.Test.UnlockMover("meter1").el.place(200, 700)
	eq(win(1).width, 260, "moved inward: the new width")
	eq(win(1).n, 12, "and its 12 rows")
	HB.Unlock.Close()
	UIParent.width, UIParent.height = nil, nil
end)


-- drops a mover with its top-left corner at (left, top)
local function dropAt(m, left, top)
	m.scripts.OnDragStart(m)
	m:ClearAllPoints()
	m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	m.scripts.OnDragStop(m)
end

test("unlock mode shows every meter window, also one switched off, and keeps where it is put", function()
	UIParent.width, UIParent.height = 1600, 900
	setup({ db = { meterWindows = "2" } })
	eq(win(3), nil, "two windows")
	HB.Unlock.Open()
	eq(shown(win(3)), true, "the third shows in unlock mode")
	eq(win(3).title.text:find("(off)", 1, true) ~= nil, true, "marked as switched off")
	eq(win(2).title.text:find("(off)", 1, true), nil, "the second is on")
	HB.Unlock.snap = false   -- exact drops
	local m = HB.Test.UnlockMover("meter3")
	dropAt(m, 400, 600)
	eq(HB.layout.meterPos3[1], 400, "saved")
	eq(m:GetLeft(), 400, "the mover stays where it was put")
	eq(m:GetTop(), 600, "both ways")
	HB.Unlock.Close()
	eq(shown(win(3)), false, "hidden after")
	eq(HB.db.meterWindows, "2", "the count is unchanged")
	HB.Unlock.Open()
	eq(HB.Test.UnlockMover("meter3"):GetLeft(), 400, "still there next time")
	HB.Unlock.Close()
	HB.Unlock.snap = true
	UIParent.width, UIParent.height = nil, nil
end)

test("meter windows click together: a drop on an edge docks, the unit moves as one, Unlink frees it", function()
	UIParent.width, UIParent.height = 1600, 900
	setup({ db = { meterWindows = "2", meterPos1 = { 400, 600 } } })
	HB.Unlock.Open()
	local m1, m2 = HB.Test.UnlockMover("meter1"), HB.Test.UnlockMover("meter2")
	eq(m2.extra:IsShown(), false, "no Unlink while on its own")
	HB.Unlock.snap = false
	dropAt(m2, 600, 600)
	eq(HB.layout.meterDock2, nil, "Snap off: placed freely, not docked")
	HB.Unlock.snap = true
	dropAt(m2, 603, 598)
	eq(m2:GetLeft(), 600, "snapped to meter 1's right edge")
	HB.Unlock.snap = false   -- exact drops from here
	local d = HB.layout.meterDock2
	assert(d, "docked")
	eq(d.to, 1, "to meter 1")
	eq(d.side, "right", "on its right")
	eq(d.off, 0, "tops lined up")
	eq(m2.extra:IsShown(), true, "Unlink shows")
	dropAt(m1, 200, 504)
	eq(HB.layout.meterPos1[1], 200, "meter 1 moved")
	eq(m2:GetLeft(), 400, "meter 2 came along")
	eq(m2:GetTop(), 504, "both ways")
	dropAt(m2, 600, 400)   -- dragging the docked one moves the unit
	eq(HB.layout.meterPos1[1], 400, "its root moved by the same amount")
	eq(HB.layout.meterPos1[2], 400, "both ways")
	eq(HB.layout.meterDock2.to, 1, "still docked")
	eq(HB.layout.meterPos2, nil, "the docked window saves no corner of its own")
	local g = m1.grip
	drag(g, 40, 0)
	g.scripts.OnMouseUp(g)
	eq(win(1).width, 240, "meter 1 wider")
	eq(m2:GetLeft(), 640, "meter 2 stays on its edge")
	m2.extra.scripts.OnClick(m2.extra)
	eq(HB.layout.meterDock2, nil, "unlinked")
	eq(HB.layout.meterPos2[1], 640, "where it stood")
	eq(HB.layout.meterPos2[2], 400, "both ways")
	eq(m2.extra:IsShown(), false, "no Unlink any more")
	dropAt(m1, 200, 600)
	eq(m2:GetLeft(), 640, "meter 2 no longer follows")
	HB.Test.UnlockUndo()
	HB.Test.UnlockUndo()
	eq(HB.layout.meterDock2.to, 1, "Undo links it again")
	eq(m2:GetLeft(), 640, "on meter 1's edge")
	HB.Unlock.Close()
	HB.Unlock.snap = true
	UIParent.width, UIParent.height = nil, nil
end)

test("docked meters: a chain through a switched-off window, the unit kept on the screen, loops ignored", function()
	UIParent.width, UIParent.height = 1600, 900
	setup({ db = { meterWindows = "2", meterPos3 = { 400, 800 },
		meterDock1 = { to = 3, side = "below", off = 0 }, meterDock2 = { to = 1, side = "right", off = 0 } } })
	eq(shown(win(3)), false, "meter 3 is off")
	eq(win(1):GetLeft(), 400, "meter 1 hangs below it")
	eq(win(1):GetTop(), 800 - win(3).height, "right below")
	eq(win(2):GetLeft(), 600, "meter 2 to the right of meter 1")
	eq(win(2):GetTop(), win(1):GetTop(), "tops lined up")
	HB.layout.meterPos3 = { 1500, 800 }
	HB.Test.UpdateMeters()
	eq(win(2):GetLeft() + win(2).width, 1600, "the unit is held on the screen as a whole")
	eq(win(1):GetLeft(), 1200, "its members keep their shared edges")
	eq(HB.layout.meterPos3[1], 1500, "the saved corner is not rewritten")
	HB.layout.meterDock1 = { to = 2, side = "left", off = 0 }   -- 1 -> 2 -> 1: a loop
	HB.layout.meterPos1, HB.layout.meterPos2 = { 100, 600 }, { 900, 600 }
	HB.Test.UpdateMeters()
	eq(win(1).point[2], UIParent, "a loop: meter 1 on its own")
	eq(win(1):GetLeft(), 100, "at its own corner")
	eq(win(2):GetLeft(), 900, "meter 2 too")
	HB.layout.meterDock1 = { to = 1, side = "left", off = 0 }   -- to itself
	HB.Test.UpdateMeters()
	eq(win(1):GetLeft(), 100, "a dock to itself is ignored")
	UIParent.width, UIParent.height = nil, nil
end)

test("received meter docks are checked: another window 1-3, a known side, a number offset", function()
	local c = HB.Test.CleanLayout({
		meterDock1 = { to = 2, side = "right", off = 12 },
		meterDock2 = { to = 2, side = "left", off = 0 },
		meterDock3 = { to = 4, side = "below", off = 0 },
	})
	eq(c.meterDock1 and c.meterDock1.to, 2, "kept")
	eq(c.meterDock1.off, 12, "with its offset")
	eq(c.meterDock2, nil, "to itself: dropped")
	eq(c.meterDock3, nil, "no window 4: dropped")
	c = HB.Test.CleanLayout({ meterDock1 = { to = 2, side = "middle", off = 0 }, meterDock2 = { to = 1, side = "above", off = 0 / 0 },
		meterDock3 = "x" })
	eq(c.meterDock1, nil, "unknown side")
	eq(c.meterDock2, nil, "NaN offset")
	eq(c.meterDock3, nil, "not a table")
	setup()
	local P = HB.Profiles
	HB.layout.meterDock2 = { to = 1, side = "below", off = 0, extra = "x" }
	local got = P.DecodeLayout(P.EncodeLayout(P.LayoutContent(P.LayoutKind()))).meterDock2
	eq(got.to, 1, "the dock travels with the layout")
	eq(got.extra, nil, "only its own fields")
end)

test("docked meters: a unit wider than the screen pans over its overflow; bad saved offsets are ignored", function()
	UIParent.width, UIParent.height = 500, 900
	setup({ db = { meterWindows = "3", meterPos1 = { 0, 600 },
		meterDock2 = { to = 1, side = "right", off = 0 }, meterDock3 = { to = 2, side = "right", off = 0 } } })
	eq(win(1):GetLeft(), 0, "600 wide on a 500 screen: the left end shows")
	HB.layout.meterPos1 = { -100, 600 }
	HB.Test.UpdateMeters()
	eq(win(3):GetLeft() + win(3).width, 500, "moved left as far as the overflow: the right end shows")
	HB.layout.meterPos1 = { -400, 600 }
	HB.Test.UpdateMeters()
	eq(win(1):GetLeft(), -100, "no further than the overflow")
	HB.layout.meterDock2 = { to = 1, side = "right", off = math.huge }
	HB.layout.meterPos2 = { 50, 300 }
	HB.Test.UpdateMeters()
	eq(win(2).point[2], UIParent, "an endless offset: meter 2 on its own")
	HB.layout.meterDock2 = { to = 1.5, side = "right", off = 0 }
	HB.Test.UpdateMeters()
	eq(win(2).point[2], UIParent, "no window 1.5")
	UIParent.width, UIParent.height = nil, nil
end)

test("a drop that would make two units cover each other does not dock", function()
	UIParent.width, UIParent.height = 1600, 900
	setup({ db = { meterWindows = "3", meterPos1 = { 100, 800 }, meterPos3 = { 600, 600 }, meterRows3 = 20,
		meterDock2 = { to = 1, side = "below", off = 100 } } })
	HB.Unlock.Open()
	local m1 = HB.Test.UnlockMover("meter1")
	dropAt(m1, 400, 600)   -- meter 1's right edge on meter 3's left edge; meter 2 below reaches into meter 3
	eq(win(1):GetLeft() + win(1).width, 600, "meter 1 touches meter 3")
	eq(HB.layout.meterDock1, nil, "no dock: meter 2 would cover meter 3")
	eq(HB.layout.meterDock3, nil, "either way")
	HB.layout.meterDock2.off = 0   -- meter 2 straight below meter 1: clear of meter 3
	HB.Test.UpdateMeters()
	dropAt(m1, 400, 600)
	eq(HB.layout.meterDock1 and HB.layout.meterDock1.to, 3, "now it docks")
	eq(HB.layout.meterDock1.side, "left", "on meter 3's left")
	HB.Unlock.Close()
	UIParent.width, UIParent.height = nil, nil
end)

test("Undo during an unfinished meter resize puts the window and its box back", function()
	UIParent.width, UIParent.height = 1600, 900
	setup({ db = { meterPos1 = { 400, 600 } } })
	HB.Unlock.Open()
	local m = HB.Test.UnlockMover("meter1")
	eq(m:GetWidth(), 200, "box at the window's size")
	drag(m.grip, 40, 0)
	eq(m:GetWidth(), 240, "the box grows with the window")
	HB.Test.UnlockUndo()
	eq(win(1).width, 200, "window back")
	eq(m:GetWidth(), 200, "box back")
	eq(rawget(HB.db, "meterW1"), nil, "nothing saved")
	eq(HB.Test.UnlockCanUndo(), false, "no step")
	HB.Unlock.Close()
	UIParent.width, UIParent.height = nil, nil
end)

test("a saved meter corner that is not a finite number is ignored: the window stands at its default place", function()
	UIParent.width, UIParent.height = 1600, 900
	setup({ db = { meterPos1 = { 0 / 0, 100 } } })
	eq(win(1).point[1], "BOTTOMRIGHT", "default place")
	HB.layout.meterPos1 = { math.huge, 100 }
	HB.Test.UpdateMeters()
	eq(win(1).point[1], "BOTTOMRIGHT", "an endless corner too")
	HB.layout.meterPos1 = { 300, 500 }
	HB.Test.UpdateMeters()
	eq(win(1).point[4], 300, "a good corner is used")
	UIParent.width, UIParent.height = nil, nil
end)

test("saved meter corners load as saved: a good one is used, one past the screen edge is shown on the screen and kept", function()
	UIParent.width, UIParent.height = 1600, 900
	setup({ db = { meterWindows = "2", meterPos1 = { 300, 500 }, meterPos2 = { 1550, 500 } } })
	eq(win(1).point[4], 300, "used as saved")
	eq(win(1).point[5], 500, "both ways")
	eq(win(2).point[4] + win(2).width, 1600, "past the right edge: shown on the screen")
	eq(HB.layout.meterPos2[1], 1550, "the saved corner is kept for a bigger screen")
	UIParent.width, UIParent.height = nil, nil
end)

test("a meter dropped far right on a very wide screen keeps its place", function()
	UIParent.width, UIParent.height = 12000, 900
	setup()
	HB.Unlock.Open()
	HB.Unlock.snap = false
	dropAt(HB.Test.UnlockMover("meter1"), 11000, 500)
	eq(HB.layout.meterPos1[1], 11000, "saved")
	eq(win(1).point[1], "TOPLEFT", "placed at its corner")
	eq(win(1).point[4], 11000, "where it was dropped")
	HB.Unlock.Close()
	HB.Unlock.snap = true
	eq(HB.Test.CleanLayout({ meterPos1 = { 11000, 500 } }).meterPos1, nil, "an import still keeps the 10000 limit")
	UIParent.width, UIParent.height = nil, nil
end)

test("linked meters resize together: a window above or below takes the width, one beside takes the rows", function()
	UIParent.width, UIParent.height = 1600, 900
	setup({ db = { meterWindows = "3", meterPos1 = { 100, 800 }, meterRows3 = 5,
		meterDock2 = { to = 1, side = "below", off = 0 }, meterDock3 = { to = 1, side = "right", off = 0 } } })
	HB.Unlock.Open()
	local g = grip(1)
	drag(g, 40, -28)
	eq(HB.layout.meterW1, 240, "wider")
	eq(HB.layout.meterW2, 240, "the window below too")
	eq(HB.layout.meterW3, nil, "the window beside keeps its width")
	eq(HB.layout.meterRows1, 10, "two rows more")
	eq(HB.layout.meterRows3, 10, "the window beside too")
	eq(HB.layout.meterRows2, nil, "the window below keeps its rows")
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	eq(HB.layout.meterW2, nil, "cut short: the window below back to its own width")
	eq(HB.layout.meterRows3, 5, "the window beside back to its own rows")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	UIParent.width, UIParent.height = nil, nil
end)

test("a width-only resize keeps the saved rows", function()
	UIParent.width, UIParent.height = 1600, 900
	setup({ db = { meterPos1 = { 100, 800 }, meterRows1 = 12 } })
	HB.Unlock.Open()
	drag(grip(1), 30, 0)
	eq(HB.layout.meterW1, 230, "wider")
	eq(HB.layout.meterRows1, 12, "the rows saved before stay")
	HB.Unlock.Close()
	UIParent.width, UIParent.height = nil, nil
end)

test("a width or row count that is not a usable number falls back to the default", function()
	UIParent.width, UIParent.height = 1600, 900
	setup({ meter = { [0] = many(12), [2] = {}, [9] = {} } })
	HB.layout.meterW1, HB.layout.meterRows1 = math.huge, 0 / 0
	HB.Unlock.Open()
	HB.Unlock.Close()
	eq(win(1).width, 200, "infinite width: the default")
	eq(win(1).n, 8, "NaN rows: the default")
end)

test("a meter window drags by its title outside unlock mode and keeps its place", function()
	setup()
	local f = win(1)
	f.GetLeft = function() return 100 end
	f.GetBottom = function() return 200 end
	f.GetWidth = function() return 300 end
	f.GetHeight = function() return 150 end
	local t = f.titleButton
	t.scripts.OnDragStart(t)
	t.scripts.OnDragStop(t)
	eq(HB.layout.meterPos1[1] .. "," .. HB.layout.meterPos1[2], "100,350", "top-left corner saved")
	local before = HB.layout
	t.scripts.OnDragStart(t)
	HB.layout = {}   -- another layout while held
	t.scripts.OnDragStop(t)
	eq(HB.layout.meterPos1, nil, "nothing saved into the other layout")
	HB.layout = before
end)

test("dragging a docked meter window by its title moves its whole unit and keeps the dock", function()
	UIParent.width, UIParent.height = 1600, 900
	setup({ db = { meterWindows = "2", meterPos1 = { 400, 600 }, meterDock2 = { to = 1, side = "right", off = 0 } } })
	local child = win(2)
	local l0 = child:GetLeft()
	local t = child.titleButton
	t.scripts.OnDragStart(t)
	-- the game moves the held frame: anchored to the screen where the cursor took it
	child:ClearAllPoints()
	child:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l0 + 110, 600)
	t.scripts.OnDragStop(t)
	eq(HB.layout.meterPos1[1], 510, "the root moved by the same amount")
	eq(HB.layout.meterPos1[2], 600, "and not up or down")
	eq(HB.layout.meterDock2 and HB.layout.meterDock2.to, 1, "still docked")
	eq(child:GetLeft(), l0 + 110, "the dragged window where it was dropped")
	UIParent.width, UIParent.height = nil, nil
end)

test("on a screen where a unit is not a pixel, a title drag saves whole pixels and a docked unit keeps its links", function()
	W.screenH = 1080
	UIParent.width, UIParent.height = 1600, 900
	setup({ db = { meterWindows = "2", meterPos1 = { 400, 600 }, meterDock2 = { to = 1, side = "right", off = 0 } } })
	local px = HB.Style.Pixel()
	local function offPixel(v) return math.abs(v / px - math.floor(v / px + 0.5)) end
	local root, child = win(1), win(2)
	local l0, gap = child:GetLeft(), child:GetLeft() - root:GetLeft()
	local t = child.titleButton
	t.scripts.OnDragStart(t)
	child:ClearAllPoints()
	child:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l0 + 110.3, 590.2)
	t.scripts.OnDragStop(t)
	assert(offPixel(child:GetLeft()) < 1e-6 and offPixel(child:GetTop()) < 1e-6,
		"the dragged window's corner is on a pixel: " .. child:GetLeft() .. ", " .. child:GetTop())
	assert(math.abs(child:GetLeft() - (l0 + 110.3)) <= px / 2 + 1e-9, "the nearest one")
	near(child:GetLeft() - root:GetLeft(), gap, "the root moved with it")
	near(HB.layout.meterPos1[1] - 400, child:GetLeft() - l0, "by the same amount")
	eq(HB.layout.meterDock2 and HB.layout.meterDock2.to, 1, "still docked")
	W.screenH = nil
	UIParent.width, UIParent.height = nil, nil
end)

test("Clear fits its label after a font change and the empty meter is quieter", function()
	W.textWidth = function() return 41 end
	setup({ meter = {} })
	local w = win(1)
	assert(w.clear:GetWidth() >= 53, "room for the label and both insets")
	assert(w.hbBorder.bg.alpha < 0.5, "idle surface")
	W.textWidth = function() return 47 end
	HB.SetOption("styleFont", "atkinson")
	assert(w.clear:GetWidth() >= 59, "fits the new font")
end)
