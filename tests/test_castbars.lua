-- HaploBox's player, target and focus cast bars, and hiding the game's.

local function blizzard()
	_G.PlayerCastingBarFrame = CreateFrame("StatusBar", "PlayerCastingBarFrame", UIParent)
	for _, n in ipairs({ "TargetFrame", "FocusFrame" }) do
		local f = CreateFrame("Frame", n, UIParent)
		f.spellbar = CreateFrame("StatusBar", n .. "SpellBar", f)
		_G[n] = f
	end
end

local function hidden(f) return HB.Test.BlizzardHidden(f) and f.allEventsOff == true end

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

test("the game's cast bar moved out by an Edit Mode layout is hidden again", function()
	start()
	PlayerCastingBarFrame:SetParent(UIParent)
	advance(0)
	eq(hidden(PlayerCastingBarFrame), true, "muted")
	eq(PlayerCastingBarFrame:GetParent() ~= UIParent, true, "back under the hidden frame")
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

test("secret cast timing with no duration from the game shows no bar", function()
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
	HB.Test.UpdateCastBars()
	local p = HaploBoxPlayerCastBar.point
	eq(p[1] == "TOPLEFT" and p[4] == 100 and p[5] == 300, true, "at its saved corner")
	eq(HB.Profiles.InLayout("cbPlayerPos"), true, "kept in the layout")
end)

-- ---------------------------------------------------------------- casts the game hides
local function hiddenCast(unit, name)
	W.casts = { [unit] = { name, 1234567, 1236567, id = "h1" } }
	W.secrets = { [1236567] = true, [name] = true }
	W.durations = { [unit] = { opaque = true } }
end

local function clearHidden() W.casts, W.secrets, W.durations, W.timerRefused = nil, nil, nil, nil end

test("a cast whose timing the game hides runs on the game's timer, under its name, with no time", function()
	start(nil, { target = "Boar" })
	local b = HaploBoxTargetCastBar
	hiddenCast("target", "Shadow Bolt")
	fire("UNIT_SPELLCAST_START", "target", "h1")
	eq(b.shown, true, "shown")
	eq(b.timer.shown, true, "the timer bar shows")
	eq(b.timer.timer.duration, W.durations.target, "fed the game's duration object as it is")
	eq(b.timer.timer.direction, Enum.StatusBarTimerDirection.ElapsedTime, "it fills, as a readable cast does")
	eq(b.nameText.text, "Shadow Bolt", "the hidden name shown as it is")
	eq(b.timeText.text, "", "no time the game hides")
	eq(b.scripts.OnUpdate, nil, "no Lua timing")
	clearHidden()
	fire("UNIT_SPELLCAST_STOP", "target", "h1")
	eq(b.shown, false, "gone at its stop")
	eq(b.timer.shown, false, "the timer bar too")
end)

test("a refused timer shows nothing", function()
	start(nil, { target = "Boar" })
	local b = HaploBoxTargetCastBar
	hiddenCast("target", "Shadow Bolt")
	W.timerRefused = true
	fire("UNIT_SPELLCAST_START", "target", "h1")
	eq(b.shown, false, "refused: no bar")
	clearHidden()
end)

local function hiddenChannel(unit, name)
	W.channels = { [unit] = { name, 1234567, 1236567 } }
	W.secrets = { [1236567] = true }
	W.channelDurations = { [unit] = { opaque = true } }
end
local function clearChannel() W.channels, W.secrets, W.channelDurations = nil, nil, nil end

test("a channel whose timing the game hides drains on the game's timer, in the channel colour", function()
	start(nil, { target = "Boar" })
	local b = HaploBoxTargetCastBar
	hiddenChannel("target", "Drain Soul")
	fire("UNIT_SPELLCAST_CHANNEL_START", "target")
	eq(b.shown, true, "shown")
	eq(b.timer.timer.duration, W.channelDurations.target, "fed the game's channel duration as it is")
	eq(b.timer.timer.direction, Enum.StatusBarTimerDirection.RemainingTime, "it drains, as a readable channel does")
	eq(b.timer.barColor[2], 0.85, "channel colour")
	eq(b.nameText.text, "Drain Soul", "named")
	eq(b.timeText.text, "", "no time")
	clearChannel()
	fire("UNIT_SPELLCAST_CHANNEL_STOP", "target")
	eq(b.shown, false, "gone at its stop")
end)

test("a hidden channel flashes when interrupted, also by a stop naming who interrupted it", function()
	start(nil, { target = "Boar" })
	local b = HaploBoxTargetCastBar
	hiddenChannel("target", "Drain Soul")
	fire("UNIT_SPELLCAST_CHANNEL_START", "target")
	clearChannel()
	fire("UNIT_SPELLCAST_CHANNEL_STOP", "target", nil, nil, "Player-1-0001")
	eq(b.nameText.text, "Interrupted", "flashed")
	advance(1.1)
	b.scripts.OnUpdate(b)
	hiddenChannel("target", "Drain Soul")
	fire("UNIT_SPELLCAST_CHANNEL_START", "target")
	clearChannel()
	fire("UNIT_SPELLCAST_CHANNEL_STOP", "target")
	eq(b.shown, false, "an ordinary end just goes")
end)

test("from a hidden cast back to a readable one: the timer bar goes", function()
	start(nil, { target = "Boar" })
	local b = HaploBoxTargetCastBar
	hiddenCast("target", "Shadow Bolt")
	fire("UNIT_SPELLCAST_START", "target", "h1")
	clearHidden()
	W.casts = { target = { "Fireball", ms(0), ms(2), id = "r1" } }
	fire("UNIT_SPELLCAST_START", "target", "r1")
	eq(b.timer.shown, false, "timer bar hidden")
	eq(b.nameText.text, "Fireball", "the readable cast")
	eq(b.scripts.OnUpdate ~= nil, true, "Lua timing again")
	W.casts = nil
end)

test("an interrupt of a hidden cast flashes; a new cast already on wins", function()
	start(nil, { target = "Boar" })
	local b = HaploBoxTargetCastBar
	hiddenCast("target", "Shadow Bolt")
	fire("UNIT_SPELLCAST_START", "target", "h1")
	clearHidden()
	fire("UNIT_SPELLCAST_INTERRUPTED", "target", "h1")
	eq(b.nameText.text, "Interrupted", "flashed")
	eq(b.timer.shown, false, "the timer bar goes under the flash")
	advance(1.1)
	b.scripts.OnUpdate(b)
	hiddenCast("target", "Shadow Bolt")
	fire("UNIT_SPELLCAST_START", "target", "h1")
	hiddenCast("target", "Fear")   -- the game moved on to the next cast before telling us
	fire("UNIT_SPELLCAST_INTERRUPTED", "target", "h1")
	eq(b.nameText.text, "Fear", "the new cast, not a flash")
	clearHidden()
	fire("UNIT_SPELLCAST_STOP", "target", "h1")
	eq(b.shown, false, "stopped")
	advance(60)
	fire("UNIT_SPELLCAST_INTERRUPTED", "target", "h9")   -- long after, someone else's business
	eq(b.shown, false, "no flash for a cast that already stopped")
end)

test("a hidden cast that cannot be interrupted is coloured by the game", function()
	start(nil, { target = "Boar" })
	local b = HaploBoxTargetCastBar
	hiddenCast("target", "Enrage")
	local locked = {}
	W.secrets[locked] = true
	W.casts.target.locked = locked
	fire("UNIT_SPELLCAST_START", "target", "h1")
	local c = b.timer:GetStatusBarTexture().colorFromBoolean
	eq(c and c[1], locked, "the hidden flag goes to the game as it is")
	eq(c[2].r, c[2].g, "grey when true")
	clearHidden()
end)

test("team rows run hidden casts on the game's timer too", function()
	start()
	local r
	for i = 1, 10 do
		local row = _G["HaploBoxPartyRow" .. i]
		if row and row.unit == "party1" then r = row end
	end
	hiddenCast("party1", "Heal")
	fire("UNIT_SPELLCAST_START", "party1", "h1")
	eq(r.cast.shown, true, "row bar shown")
	eq(r.cast.timer.timer.duration, W.durations.party1, "on the game's timer")
	clearHidden()
end)

-- ---------------------------------------------------------------- with the unit frames
local function startWithFrames()
	for _, n in ipairs({ "PlayerFrame", "BuffFrame", "DebuffFrame", "ComboFrame" }) do _G[n] = CreateFrame("Frame", n, UIParent) end
	start({ modules = { castbars = true, unitframes = true } }, { target = "Boar" })
end

test("with the unit frames, the target's cast bar sits right under the target frame and its auras below the bar", function()
	startWithFrames()
	local b, p = HaploBoxTargetCastBar, HaploBoxTargetCastBar.point
	eq(p[1], "TOPRIGHT", "by its right edge")
	eq(p[2], HaploBoxTargetFrame, "on the target frame")
	eq(p[3], "BOTTOMRIGHT", "under it")
	local a = HaploBoxTargetAuras.point
	eq(a[2], HaploBoxTargetFrame, "the auras still hang on the frame")
	eq(a[5], p[5] - b:GetHeight() - 3, "below the bar")
	eq(HaploBoxFocusCastBar.point[2], UIParent, "the focus bar keeps its own place")
end)

test("a target cast bar placed in unlock mode, or switched off, gives the auras their place under the frame back", function()
	startWithFrames()
	HB.layout.cbTargetPos = { 500, 300 }
	HB.Test.UpdateCastBars()
	eq(HaploBoxTargetCastBar.point[2], UIParent, "where it was put")
	eq(HaploBoxTargetAuras.point[5], -3, "the auras right under the frame")
	HB.layout.cbTargetPos = nil
	HB.Test.UpdateCastBars()
	eq(HaploBoxTargetCastBar.point[2], HaploBoxTargetFrame, "back under the frame")
	HB.SetOption("cbTarget", false)
	eq(HaploBoxTargetAuras.point[5], -3, "no bar: the auras right under the frame")
	HB.SetOption("cbTarget", true)
	HB.SetOption("ufTarget", false)
	eq(HaploBoxTargetCastBar.point[2], UIParent, "no target frame: its own default place")
	eq(HaploBoxTargetCastBar.point[5], -230, "as before")
end)
