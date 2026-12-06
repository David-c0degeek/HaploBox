-- HaploBox's player, target and focus cast bars, and hiding the game's.

local function blizzard()
	_G.PlayerCastingBarFrame = CreateFrame("StatusBar", "PlayerCastingBarFrame", UIParent)
	for _, n in ipairs({ "TargetFrame", "FocusFrame" }) do
		local f = CreateFrame("Frame", n, UIParent)
		f.spellbar = CreateFrame("StatusBar", n .. "SpellBar", f)
		_G[n] = f
	end
end

local function hidden(f) return f.hbHidden == true and f.allEventsOff == true end

local function start(db, opts)
	opts = opts or {}
	blizzard()
	party("Elya", "Nyra")
	W.units.target = opts.target
	W.units.focus = opts.focus
	W.combat = opts.combat
	db = db or {}
	if db.modules == nil then db.modules = { castbars = true } end
	login(db, standardTeam("Haplo"))
end

local function ms(s) return (W.now + s) * 1000 end

test("switched off (the default): no HaploBox cast bars, the game's left alone", function()
	start({ modules = {} })
	eq(HB.GetModule("castbars").enabled, false, "off by default")
	eq(HaploBoxPlayerCastBar, nil, "no player cast bar")
	eq(hidden(PlayerCastingBarFrame), false, "the game's cast bar stays")
	eq(hidden(TargetFrame.spellbar), false, "and the target frame's")
end)

test("on: the game's player, target and focus cast bars are hidden", function()
	start()
	eq(hidden(PlayerCastingBarFrame), true, "player")
	eq(hidden(TargetFrame.spellbar), true, "target")
	eq(hidden(FocusFrame.spellbar), true, "focus")
	eq(hidden(TargetFrame), false, "the target frame itself stays")
end)

test("a bar switched off leaves the game's bar alone", function()
	start({ modules = { castbars = true }, cbTarget = false })
	eq(hidden(TargetFrame.spellbar), false, "the game's target cast bar stays")
	eq(HaploBoxTargetCastBar, nil, "no HaploBox target cast bar")
	eq(hidden(PlayerCastingBarFrame), true, "the player's is still replaced")
end)

test("in combat the game's bars wait until combat ends", function()
	start(nil, { combat = true })
	eq(hidden(PlayerCastingBarFrame), false, "nothing changes in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(hidden(PlayerCastingBarFrame), true, "hidden after combat")
end)

test("a cast fills with name, icon and time; it goes when it stops", function()
	start()
	local b = HaploBoxPlayerCastBar
	W.casts = { player = { "Frostbolt", ms(0), ms(2), icon = 135846, id = "c1" } }
	fire("UNIT_SPELLCAST_START", "player", "c1")
	eq(b.shown, true, "shown")
	eq(b.nameText.text, "Frostbolt", "spell name")
	eq(b.icon.texture, 135846, "spell icon")
	advance(0.5)
	b.scripts.OnUpdate(b)
	assert(math.abs(b.value - 0.25) < 0.01, "a quarter: " .. tostring(b.value))
	eq(b.timeText.text, "1.5", "time left")
	W.casts = nil
	fire("UNIT_SPELLCAST_STOP", "player", "c1")
	eq(b.shown, false, "gone")
end)

test("pushback moves the end: the bar reads the cast again", function()
	start()
	local b = HaploBoxPlayerCastBar
	W.casts = { player = { "Healing Touch", ms(0), ms(3), id = "c1" } }
	fire("UNIT_SPELLCAST_START", "player", "c1")
	advance(1.5)
	b.scripts.OnUpdate(b)
	assert(math.abs(b.value - 0.5) < 0.01, "half way: " .. tostring(b.value))
	W.casts.player[3] = W.casts.player[3] + 1000   -- hit: one second later
	fire("UNIT_SPELLCAST_DELAYED", "player", "c1")
	assert(math.abs(b.value - 0.375) < 0.01, "pushed back: " .. tostring(b.value))
	eq(b.timeText.text, "2.5", "time left grows")
end)

test("a channel drains and a channel update moves its end", function()
	start(nil, { target = "Boar" })
	local b = HaploBoxTargetCastBar
	W.channels = { target = { "Arcane Missiles", ms(0), ms(4) } }
	fire("UNIT_SPELLCAST_CHANNEL_START", "target")
	advance(1)
	b.scripts.OnUpdate(b)
	assert(math.abs(b.value - 0.75) < 0.01, "drains: " .. tostring(b.value))
	W.channels.target[3] = W.channels.target[3] - 1000   -- pushback shortens a channel
	fire("UNIT_SPELLCAST_CHANNEL_UPDATE", "target")
	assert(math.abs(b.value - 2 / 3) < 0.01, "shorter: " .. tostring(b.value))
end)

test("an interrupted cast shows Interrupted in red for a moment, then goes", function()
	start(nil, { target = "Boar" })
	local b = HaploBoxTargetCastBar
	W.casts = { target = { "Shadow Bolt", ms(0), ms(3), id = "t1" } }
	fire("UNIT_SPELLCAST_START", "target", "t1")
	W.casts = nil
	fire("UNIT_SPELLCAST_STOP", "target", "t1")       -- the game may send the stop first
	fire("UNIT_SPELLCAST_INTERRUPTED", "target", "t1")
	eq(b.shown, true, "still shown")
	eq(b.nameText.text, "Interrupted", "the game's word")
	eq(b.barColor[1] > 0.8 and b.barColor[2] < 0.3, true, "red")
	fire("UNIT_SPELLCAST_STOP", "target", "t1")       -- or after the interrupt
	eq(b.nameText.text, "Interrupted", "a later stop keeps the word up")
	eq(b.shown, true, "and the bar")
	advance(0.5)
	b.scripts.OnUpdate(b)
	eq(b.shown, true, "for a moment")
	advance(0.6)
	b.scripts.OnUpdate(b)
	eq(b.shown, false, "then gone")
end)

test("a channel stopped by an interrupter shows Interrupted; one that ends goes", function()
	start(nil, { target = "Boar" })
	local b = HaploBoxTargetCastBar
	W.channels = { target = { "Mind Flay", ms(0), ms(3) } }
	fire("UNIT_SPELLCAST_CHANNEL_START", "target")
	W.channels = nil
	fire("UNIT_SPELLCAST_CHANNEL_STOP", "target", nil, 15407, "Player-Kicker")
	eq(b.shown, true, "still shown")
	eq(b.nameText.text, "Interrupted", "interrupted")
	advance(1.1)
	b.scripts.OnUpdate(b)
	W.channels = { target = { "Mind Flay", ms(0), ms(3) } }
	fire("UNIT_SPELLCAST_CHANNEL_START", "target")
	W.channels = nil
	fire("UNIT_SPELLCAST_CHANNEL_STOP", "target", nil, 15407)   -- no interrupter: stopped or done
	eq(b.shown, false, "gone")
end)

test("a new target or focus forgets the old one's cast", function()
	start(nil, { target = "Boar", focus = "Wolf" })
	local b = HaploBoxTargetCastBar
	W.casts = { target = { "Shadow Bolt", ms(0), ms(3), id = "t1" } }
	fire("UNIT_SPELLCAST_START", "target", "t1")
	W.casts = nil
	fire("UNIT_SPELLCAST_INTERRUPTED", "target", "t1")
	eq(b.nameText.text, "Interrupted", "the old target's flash")
	W.units.target = "Wolf"
	fire("PLAYER_TARGET_CHANGED")
	eq(b.shown, false, "an idle new target: no flash left over")
	W.channels = { target = { "Mind Flay", ms(0), ms(3) } }
	fire("UNIT_SPELLCAST_CHANNEL_START", "target")
	W.channels = nil
	W.units.target = "Boar"
	fire("PLAYER_TARGET_CHANGED")
	fire("UNIT_SPELLCAST_INTERRUPTED", "target", "x9")   -- the new target's own business
	eq(b.shown, false, "no flash from the old target's channel")
	local f = HaploBoxFocusCastBar
	W.channels = { focus = { "Drain Life", ms(0), ms(3) } }
	fire("UNIT_SPELLCAST_CHANNEL_START", "focus")
	W.channels = nil
	fire("PLAYER_FOCUS_CHANGED")
	fire("UNIT_SPELLCAST_INTERRUPTED", "focus", "x8")
	eq(f.shown, false, "the same for the focus")
end)

test("a target change while unlock mode shows the bars leaves no old cast behind", function()
	start(nil, { target = "Boar" })
	local b = HaploBoxTargetCastBar
	W.channels = { target = { "Mind Flay", ms(0), ms(5) } }
	fire("UNIT_SPELLCAST_CHANNEL_START", "target")
	HB.Unlock.Open()
	W.channels = nil
	W.units.target = "Wolf"
	fire("PLAYER_TARGET_CHANGED")
	eq(b:IsShown(), true, "the preview stays")
	HB.Unlock.Close()
	eq(b.shown, false, "an idle target after unlock mode")
	fire("UNIT_SPELLCAST_INTERRUPTED", "target", "w1")   -- the new target's own business
	eq(b.shown, false, "no flash from the old target's channel")
end)

test("a failed second cast leaves the running cast alone", function()
	start()
	local b = HaploBoxPlayerCastBar
	W.casts = { player = { "Frostbolt", ms(0), ms(2), id = "c1" } }
	fire("UNIT_SPELLCAST_START", "player", "c1")
	fire("UNIT_SPELLCAST_FAILED", "player", "c2")   -- another spell pressed while casting
	eq(b.nameText.text, "Frostbolt", "still the cast")
	W.casts = nil
	fire("UNIT_SPELLCAST_STOP", "player", "c1")
	fire("UNIT_SPELLCAST_FAILED", "player", "c3")   -- a later spell that never started
	eq(b.shown, false, "no Failed for a cast the bar did not show")
end)

test("a cast that cannot be interrupted is grey", function()
	start(nil, { target = "Boar" })
	local b = HaploBoxTargetCastBar
	W.casts = { target = { "Enrage", ms(0), ms(2), id = "t1", locked = true } }
	fire("UNIT_SPELLCAST_START", "target", "t1")
	eq(b.barColor[1], b.barColor[2], "grey")
	W.casts.target.locked = false
	fire("UNIT_SPELLCAST_INTERRUPTIBLE", "target", "t1")
	eq(b.barColor[1] > b.barColor[3], true, "the cast colour again")
end)

test("secret cast timing shows no bar", function()
	start(nil, { target = "Boar" })
	W.casts = { target = { "Shadow Bolt", 1234567, 1236567, id = "t1" } }
	W.secrets = { [1236567] = true }
	fire("UNIT_SPELLCAST_START", "target", "t1")
	eq(HaploBoxTargetCastBar.shown, false, "unknown timing stays unknown")
	W.secrets = nil
end)

test("a new target or focus shows its cast at once, or none", function()
	start(nil, { target = "Boar", focus = "Wolf" })
	W.casts = { target = { "Fireball", ms(0), ms(3), id = "t1" } }
	fire("PLAYER_TARGET_CHANGED")
	eq(HaploBoxTargetCastBar.shown, true, "the new target's cast")
	W.casts = nil
	fire("PLAYER_TARGET_CHANGED")
	eq(HaploBoxTargetCastBar.shown, false, "a target that casts nothing")
	W.channels = { focus = { "Mind Flay", ms(0), ms(3) } }
	fire("PLAYER_FOCUS_CHANGED")
	eq(HaploBoxFocusCastBar.shown, true, "the focus's channel")
	W.channels = nil
end)

test("other units' casts do not reach the bars", function()
	start(nil, { target = "Boar" })
	W.casts = { party1 = { "Heal", ms(0), ms(2), id = "p1" } }
	fire("UNIT_SPELLCAST_START", "party1", "p1")
	eq(HaploBoxPlayerCastBar.shown, false, "player bar")
	eq(HaploBoxTargetCastBar.shown, false, "target bar")
	W.casts = nil
end)

test("a bar switched off in settings stops at once", function()
	start()
	W.casts = { player = { "Frostbolt", ms(0), ms(2), id = "c1" } }
	fire("UNIT_SPELLCAST_START", "player", "c1")
	HB.SetOption("cbPlayer", false)
	eq(HaploBoxPlayerCastBar.shown, false, "stopped")
	fire("UNIT_SPELLCAST_DELAYED", "player", "c1")
	eq(HaploBoxPlayerCastBar.shown, false, "stays off")
	W.casts = nil
end)

test("unlock mode shows each bar to move; the place is kept per layout", function()
	start()
	HB.Unlock.Open()
	eq(HaploBoxFocusCastBar:IsShown(), true, "the focus bar shows to be moved")
	eq(HaploBoxFocusCastBar.nameText.text, "Focus's cast bar", "named")
	HB.Unlock.Close()
	eq(HaploBoxFocusCastBar:IsShown(), false, "hidden again with nothing cast")
	HB.Test.UnlockMover("castbar-player")   -- registered
	HB.layout.cbPlayerPos = { 100, 300 }
	HB.UpdateCastBars()
	local p = HaploBoxPlayerCastBar.point
	eq(p[1] == "TOPLEFT" and p[4] == 100 and p[5] == 300, true, "at its saved corner")
	eq(HB.Profiles.InLayout("cbPlayerPos"), true, "kept in the layout")
end)
