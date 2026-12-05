-- HaploBox's player, target, target of target and focus frames, and hiding the game's.

local function blizzard()
	for _, n in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame" }) do _G[n] = CreateFrame("Frame", n, UIParent) end
end

local function hidden(f) return f.hbHidden == true and f.allEventsOff == true and f:GetParent() ~= UIParent end

local function blizzardAuras()
	for _, n in ipairs({ "BuffFrame", "DebuffFrame", "ComboFrame" }) do _G[n] = CreateFrame("Frame", n, UIParent) end
end

-- a group of an aura block; the first one when not named
local function group(row, key) return row.container.groups[key or next(row.container.groups)] end

local function start(db, opts)
	opts = opts or {}
	blizzard()
	blizzardAuras()
	party("Elya", "Nyra")
	W.units.target = opts.target
	W.units.targettarget = opts.targettarget
	W.units.focus = opts.focus
	W.combat = opts.combat
	db = db or {}
	if db.modules == nil then db.modules = { unitframes = true } end
	login(db, standardTeam("Haplo"))
end

test("switched off (the default): no HaploBox unit frames, the game's left alone", function()
	start({ modules = {} })
	eq(HB.GetModule("unitframes").enabled, false, "off by default")
	eq(HaploBoxPlayerFrame, nil, "no player frame")
	eq(hidden(PlayerFrame), false, "the game's player frame stays")
	eq(hidden(TargetFrame), false, "and its target frame")
end)

test("on: player and target frames show their unit; the game's frames are hidden", function()
	W.health = { target = 30 }
	start(nil, { target = "Boar" })
	eq(HaploBoxPlayerFrame:IsShown(), true, "player frame")
	eq(HaploBoxPlayerFrame.nameText.text, W.me, "my name")
	eq(HaploBoxTargetFrame.nameText.text, "Boar", "the target")
	eq(HaploBoxTargetFrame.health.value, 30, "its health")
	eq(HaploBoxTargetFrame.healthText.text, "30%", "and percent")
	eq(HaploBoxTargetFrame.attrs.unit, "target", "a secure unit button for the target")
	eq(HaploBoxTargetFrame.unitWatch, true, "shown while the target exists")
	eq(hidden(PlayerFrame), true, "the game's player frame muted and hidden")
	eq(hidden(TargetFrame), true, "the game's target frame (its target of target with it)")
	eq(hidden(FocusFrame), true, "the game's focus frame")
end)

test("a new target repaints; level, elite mark and raid icon", function()
	start(nil, { target = "Boar" })
	W.units.target = "Wolf"
	W.levels = { target = 12 }
	W.classification = { target = "elite" }
	W.raidIcons = { target = 8 }
	fire("PLAYER_TARGET_CHANGED")
	eq(HaploBoxTargetFrame.nameText.text, "Wolf", "the new target")
	eq(HaploBoxTargetFrame.levelText.text, "12+", "level with the elite mark")
	eq(HaploBoxTargetFrame.raidIcon.raidIcon, 8, "skull")
	W.levels, W.classification, W.raidIcons = nil, nil, nil
end)

test("in combat the target's health is secret: the bar takes it, no guessed text", function()
	start(nil, { target = "Boar" })
	W.health = { target = 37 }
	W.secrets = { [37] = true }
	fire("UNIT_HEALTH", "target")
	eq(HaploBoxTargetFrame.health.value, 37, "the bar")
	eq(HaploBoxTargetFrame.healthText.text, "", "no number it cannot read")
	W.secrets = nil
end)

test("target and target of target both on: ours, the game's target frame hidden", function()
	start(nil, { target = "Boar", targettarget = "Elya" })
	eq(HaploBoxTargetTargetFrame:IsShown(), true, "our target of target")
	eq(HaploBoxTargetTargetFrame.nameText.text, "Elya", "the target's target")
	eq(hidden(TargetFrame), true, "the game's target frame hidden")
end)

test("target on, target of target off: no target of target frame at all", function()
	start({ ufTargetTarget = false }, { target = "Boar", targettarget = "Elya" })
	eq(HaploBoxTargetTargetFrame == nil or not HaploBoxTargetTargetFrame:IsShown(), true, "none of ours")
	eq(hidden(TargetFrame), true, "the game's target frame (and its target of target) hidden")
end)

test("target off, target of target on: it needs the target frame, the game's stay", function()
	start({ ufTarget = false }, { target = "Boar", targettarget = "Elya" })
	eq(HaploBoxTargetTargetFrame == nil or not HaploBoxTargetTargetFrame:IsShown(), true, "no target of target frame")
	eq(HaploBoxTargetFrame == nil or not HaploBoxTargetFrame:IsShown(), true, "no target frame")
	eq(hidden(TargetFrame), false, "the game's target frame and its own target of target stay")
end)

test("target and target of target both off: the game's target frame stays", function()
	start({ ufTarget = false, ufTargetTarget = false }, { target = "Boar" })
	eq(hidden(TargetFrame), false, "untouched")
end)

test("each frame on its own: the player frame off keeps the game's", function()
	start({ ufPlayer = false }, { target = "Boar" })
	eq(HaploBoxPlayerFrame == nil or not HaploBoxPlayerFrame:IsShown(), true, "no player frame")
	eq(hidden(PlayerFrame), false, "the game's player frame stays")
	eq(hidden(TargetFrame), true, "the target frame still replaced")
end)

test("logged in during combat: the game's frames are hidden when combat ends", function()
	start(nil, { target = "Boar", combat = true })
	eq(hidden(PlayerFrame), false, "nothing changes in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(hidden(PlayerFrame), true, "hidden after combat")
	eq(HaploBoxPlayerFrame:IsShown(), true, "ours shown")
end)

test("Edit Mode open: the game's frames wait until it closes, and until combat ends too", function()
	W.editMode = true
	EditModeManagerFrame = { IsEditModeActive = function() return W.editMode end, ExitEditMode = function() end }
	start(nil, { target = "Boar" })
	eq(hidden(PlayerFrame), false, "left alone while Edit Mode is open")
	W.combat = true
	W.editMode = false
	EditModeManagerFrame:ExitEditMode()
	eq(hidden(PlayerFrame), false, "Edit Mode closed in combat: still waiting")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(hidden(PlayerFrame), true, "hidden once both are over")
	EditModeManagerFrame = nil
end)

test("combat ending while Edit Mode is still open hides nothing", function()
	W.editMode = true
	EditModeManagerFrame = { IsEditModeActive = function() return W.editMode end, ExitEditMode = function() end }
	start(nil, { target = "Boar", combat = true })
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(hidden(PlayerFrame), false, "Edit Mode still open")
	W.editMode = false
	EditModeManagerFrame:ExitEditMode()
	eq(hidden(PlayerFrame), true, "hidden when Edit Mode closes")
	EditModeManagerFrame = nil
end)

test("switched off: changing its settings makes no frame and leaves the game's alone", function()
	start({ modules = {} }, { target = "Boar" })
	HB.SetOption("ufTarget", false)
	HB.SetOption("ufPlayer", true)
	eq(HaploBoxPlayerFrame, nil, "no player frame")
	eq(hidden(PlayerFrame), false, "the game's player frame stays")
end)

test("a frame switched off while its hide waits for Edit Mode keeps the game's frame", function()
	W.editMode = true
	EditModeManagerFrame = { IsEditModeActive = function() return W.editMode end, ExitEditMode = function() end }
	start(nil, { target = "Boar" })
	HB.SetOption("ufPlayer", false)
	W.editMode = false
	EditModeManagerFrame:ExitEditMode()
	eq(hidden(PlayerFrame), false, "no longer wanted: the game's player frame stays")
	eq(hidden(TargetFrame), true, "the target frame still replaced")
	EditModeManagerFrame = nil
end)

test("hiding a game frame asked for in combat with Edit Mode open waits for both to end", function()
	start({ modules = {} })
	W.editMode = true
	EditModeManagerFrame = { IsEditModeActive = function() return W.editMode end, ExitEditMode = function() end }
	W.combat = true
	local f = CreateFrame("Frame", "SomeGameFrame", UIParent)
	HB.Kit.HideBlizzard(f)
	eq(hidden(f), false, "not in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(hidden(f), false, "combat over, Edit Mode still open: still waiting")
	W.editMode = false
	EditModeManagerFrame:ExitEditMode()
	eq(hidden(f), true, "hidden when Edit Mode closes")
	EditModeManagerFrame = nil
end)

test("unlock mode shows every frame, also with no unit and switched off, and saves its place", function()
	start({ ufFocus = false }, { target = "Boar" })
	HB.Unlock.Open()
	eq(HaploBoxFocusFrame ~= nil and HaploBoxFocusFrame:IsShown(), true, "the focus frame to place")
	eq(HaploBoxFocusFrame.nameText.text, "Focus frame", "named while it has no unit")
	eq(hidden(FocusFrame), false, "switched off: the game's focus frame stays")
	HB.Unlock.Close()
	eq(HaploBoxFocusFrame:IsShown(), false, "hidden again")
end)

test("the unit frames get click-casting like the team rows", function()
	HaploBoxCharDB = { clickBindings = { { button = 2, mods = "shift-", kind = "spell", value = "Renew" } } }
	start(nil, { target = "Boar" })
	eq(HaploBoxTargetFrame.attrs["shift-spell2"], "Renew", "bound")
	eq(HaploBoxPlayerFrame.attrs["*type2"], "togglemenu", "right click: the unit's menu")
	HaploBoxCharDB = nil
end)

test("aura rows: your buffs and debuffs replace the game's; target and focus auras under their frames", function()
	start(nil, { target = "Boar", focus = "Elya" })
	eq(group(HaploBoxBuffs).filter, "HELPFUL", "your buffs")
	eq(group(HaploBoxDebuffs).filter, "HARMFUL", "your debuffs")
	eq(HaploBoxBuffs.container.unit, "player", "on you")
	eq(hidden(BuffFrame), true, "the game's buff frame hidden")
	eq(hidden(DebuffFrame), true, "and its debuff frame")
	eq(HaploBoxTargetAuras.container.unit, "target", "the target's auras")
	eq(HaploBoxTargetAuras:GetParent(), HaploBoxTargetFrame, "go with the target frame")
	eq(group(HaploBoxTargetAuras, "debuffs").filter, "HARMFUL", "its debuffs")
	eq(group(HaploBoxTargetAuras, "buffs").filter, "HELPFUL", "then its buffs")
	eq(group(HaploBoxTargetAuras, "buffs").layout.forceNewLine, true, "the buffs start on a new line")
	eq(HaploBoxFocusAuras.container.unit, "focus", "the focus's debuffs")
	local ab = group(HaploBoxDebuffs).buttons[1]
	eq(ab.iconTexture ~= nil and ab.durationCooldown ~= nil and ab.countText ~= nil, true, "icon, time left and stacks drawn by the game")
	eq(#(ab.dispelTextures or {}), 1, "a debuff gets the dispel colour border")
	eq(group(HaploBoxBuffs).layout.elementWidth, 24, "24 pixel icons")
end)

test("aura rows wrap: every buff shows, 16 to a line", function()
	start(nil, { target = "Boar" })
	eq(group(HaploBoxBuffs).opts.maxFrameCount, 32, "up to 32 buffs (the game's limit)")
	eq(HaploBoxBuffs.container.lineSize, 16 * 24 + 15 * 2 + 0.5, "lines break after 16 icons")
	eq(HaploBoxBuffs.width, 16 * 24 + 15 * 2, "the row is 16 icons wide")
	eq(HaploBoxBuffs.height, 2 * 24 + 2, "and two lines high")
	eq(HaploBoxBuffs.point[1], "TOPRIGHT", "placed by its right edge, so it stays on screen")
	eq(HaploBoxTargetAuras.width, 8 * 24 + 7 * 2, "the target's auras: as wide as its frame")
	eq(HaploBoxTargetAuras.height, 4 * 24 + 3 * 2, "two lines of debuffs, two of buffs")
end)

test("the game will not wrap: each group on one long line, nothing capped", function()
	W.noLineWrap = true
	start(nil, { target = "Boar" })
	W.noLineWrap = nil
	eq(group(HaploBoxBuffs).opts.maxFrameCount, 32, "still 32 buffs")
	eq(HaploBoxBuffs.width, 32 * 24 + 31 * 2, "on one line")
	eq(HaploBoxBuffs.height, 24, "one line high")
end)

test("right click cancels your buffs only", function()
	start(nil, { target = "Boar" })
	eq(group(HaploBoxBuffs).buttons[1].cancelButtons, "RightButtonUp", "your buffs: right click cancels")
	eq(group(HaploBoxDebuffs).buttons[1].cancelButtons, nil, "your debuffs: no")
	eq(group(HaploBoxTargetAuras, "buffs").buttons[1].cancelButtons, nil, "the target's buffs: no")
end)

test("the game refuses your buff row: its buff frame stays, the debuff row still replaces its own", function()
	W.failAuraFilter = "HELPFUL"
	start(nil, { target = "Boar" })
	W.failAuraFilter = nil
	eq(HaploBoxBuffs == nil or not HaploBoxBuffs:IsShown(), true, "no buff row")
	eq(hidden(BuffFrame), false, "the game's buff frame stays")
	eq(hidden(DebuffFrame), true, "the debuff frame replaced")
end)

test("the game refuses your debuff row: its debuff frame stays", function()
	W.failAuraFilter = "HARMFUL"
	start(nil, { target = "Boar" })
	W.failAuraFilter = nil
	eq(hidden(DebuffFrame), false, "the game's debuff frame stays")
	eq(hidden(BuffFrame), true, "the buff frame replaced")
end)

test("no aura containers in this client: no rows, the game's buff frames stay", function()
	W.noAuraContainer = true
	start(nil, { target = "Boar" })
	W.noAuraContainer = nil
	eq(hidden(BuffFrame), false, "buff frame stays")
	eq(hidden(DebuffFrame), false, "debuff frame stays")
	eq(HaploBoxPlayerFrame:IsShown(), true, "the unit frames still work")
end)

test("your buffs switched off: the game's buff and debuff frames stay", function()
	start({ ufBuffs = false }, { target = "Boar" })
	eq(hidden(BuffFrame), false, "buff frame stays")
	eq(hidden(DebuffFrame), false, "debuff frame stays")
	eq(HaploBoxBuffs == nil or not HaploBoxBuffs:IsShown(), true, "no row of ours")
end)

test("switched off while the hide waits for Edit Mode: the game's buff frame stays", function()
	W.editMode = true
	EditModeManagerFrame = { IsEditModeActive = function() return W.editMode end, ExitEditMode = function() end }
	start(nil, { target = "Boar" })
	HB.SetOption("ufBuffs", false)
	W.editMode = false
	EditModeManagerFrame:ExitEditMode()
	eq(hidden(BuffFrame), false, "buff frame stays")
	eq(hidden(DebuffFrame), false, "debuff frame stays")
	EditModeManagerFrame = nil
end)

test("target auras: only my debuffs, and a new target refreshes them", function()
	start(nil, { target = "Boar" })
	HB.SetOption("ufTargetMine", true)
	eq(group(HaploBoxTargetAuras, "debuffs").filter, "HARMFUL|PLAYER", "only mine")
	eq(group(HaploBoxTargetAuras, "buffs").filter, "HELPFUL", "buffs unchanged")
	local before = HaploBoxTargetAuras.container.refreshed or 0
	W.units.target = "Wolf"
	fire("PLAYER_TARGET_CHANGED")
	eq((HaploBoxTargetAuras.container.refreshed or 0) > before, true, "read again for the new target")
end)

test("aura settings changed in combat wait for its end", function()
	start(nil, { target = "Boar" })
	W.combat = true
	HB.SetOption("ufTargetMine", true)
	eq(group(HaploBoxTargetAuras, "debuffs").filter, "HARMFUL", "nothing written in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(group(HaploBoxTargetAuras, "debuffs").filter, "HARMFUL|PLAYER", "written after combat")
end)

test("target auras switched off: none; target frame off takes them too", function()
	start({ ufTargetAuras = false }, { target = "Boar" })
	eq(HaploBoxTargetAuras == nil or not HaploBoxTargetAuras:IsShown(), true, "no target auras")
	start({ ufTarget = false }, { target = "Boar" })
	eq(HaploBoxTargetAuras == nil or not HaploBoxTargetAuras:IsShown(), true, "none without the target frame")
end)

test("unlock mode shows your aura rows to place, also switched off", function()
	start({ ufBuffs = false }, { target = "Boar" })
	HB.Unlock.Open()
	eq(HaploBoxBuffs ~= nil and HaploBoxBuffs:IsShown(), true, "buff row to place")
	eq(hidden(BuffFrame), false, "switched off: the game's buff frame stays")
	HB.Unlock.Close()
	eq(HaploBoxBuffs:IsShown(), false, "hidden again")
end)

test("a new icon size waits for /reload, so a row is never half resized", function()
	start(nil, { target = "Boar" })
	HB.SetOption("ufAuraSize", "32")
	eq(group(HaploBoxBuffs).layout.elementWidth, 24, "the icons keep their size")
	eq(HaploBoxBuffs.width, 16 * 24 + 15 * 2, "the row too")
	eq(HaploBoxBuffs.container.lineSize, 16 * 24 + 15 * 2 + 0.5, "and its line break")
end)

test("a row first built after a size change still has the size of this session", function()
	start({ ufBuffs = false }, { target = "Boar" })
	HB.SetOption("ufAuraSize", "32")
	HB.SetOption("ufBuffs", true)
	eq(group(HaploBoxBuffs).layout.elementWidth, 24, "your new buff row: 24 like the target's")
	eq(group(HaploBoxTargetAuras).layout.elementWidth, 24, "the target's")
end)

test("after /reload the rows have the new icon size", function()
	start({ ufAuraSize = "32" }, { target = "Boar" })
	eq(group(HaploBoxBuffs).layout.elementWidth, 32, "after /reload: 32 pixel icons")
	eq(HaploBoxBuffs.width, 16 * 32 + 15 * 2, "the row 16 of them wide")
	eq(HaploBoxBuffs.container.lineSize, 16 * 32 + 15 * 2 + 0.5, "breaking after 16")
end)

local function startAs(class, powerType, db, opts)
	W.class, W.powerType = class, powerType
	start(db, opts or { target = "Boar" })
end

local function shownDividers()
	local n = 0
	for _, d in ipairs(HaploBoxClassResources.dividers) do if d:IsShown() then n = n + 1 end end
	return n
end

local function resetClass() W.class, W.powerType, W.combo, W.powerOf, W.maxOf = nil, nil, nil, nil, nil end

test("a rogue: combo points on the target in a bar, the game's combo points hidden", function()
	W.combo, W.maxOf = 3, { [4] = 5 }
	startAs("ROGUE", 3)
	eq(HaploBoxClassResources:IsShown(), true, "the class resource window")
	eq(HaploBoxClassResources.combo:IsShown(), true, "combo points")
	eq(HaploBoxClassResources.combo.value, 3, "3 points")
	eq(HaploBoxClassResources.combo.max, 5, "of 5")
	eq(shownDividers(), 4, "four dividers for five points")
	local firstPoint = HaploBoxClassResources.dividers[1].point
	W.combo = 4
	fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
	eq(HaploBoxClassResources.dividers[1].point, firstPoint, "a new point count moves no divider")
	eq(HaploBoxClassResources.mana:IsShown(), false, "no druid mana")
	eq(hidden(ComboFrame), true, "the game's combo points hidden")
	W.combo = 5
	fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
	eq(HaploBoxClassResources.combo.value, 5, "follows the points")
	W.maxOf = { [4] = 6 }
	fire("UNIT_MAXPOWER", "player")
	eq(shownDividers(), 5, "a new maximum: five dividers for six points")
	resetClass()
end)

test("combo points the game hides in combat still reach the bar", function()
	startAs("ROGUE", 3)
	W.combo, W.maxOf = 44, { [4] = 45 }
	W.secrets = { [44] = true, [45] = true }
	fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
	eq(HaploBoxClassResources.combo.value, 44, "the bar takes the hidden value")
	eq(shownDividers(), 4, "a hidden maximum keeps fifths")
	W.secrets = nil
	resetClass()
end)

test("a druid: cat form shows combo points and mana; caster form neither", function()
	W.powerOf, W.maxOf = { [0] = 700 }, { [0] = 1000, [4] = 5 }
	W.combo = 2
	startAs("DRUID", 3)
	eq(HaploBoxClassResources.combo:IsShown(), true, "cat: combo points")
	eq(HaploBoxClassResources.mana:IsShown(), true, "cat: mana")
	eq(HaploBoxClassResources.mana.value, 700, "700 mana")
	eq(HaploBoxClassResources.mana.max, 1000, "of 1000")
	W.powerType = 1
	fire("UPDATE_SHAPESHIFT_FORM")
	eq(HaploBoxClassResources.combo:IsShown(), false, "bear: no combo points")
	eq(HaploBoxClassResources.mana:IsShown(), true, "bear: mana")
	W.powerType = 0
	fire("UNIT_DISPLAYPOWER", "player")
	eq(HaploBoxClassResources:IsShown(), false, "caster: nothing (mana is the power bar)")
	resetClass()
end)

test("a druid whose form the game hides keeps the last known state", function()
	W.powerOf, W.maxOf = { [0] = 700 }, { [0] = 1000 }
	startAs("DRUID", 1)
	eq(HaploBoxClassResources.mana:IsShown(), true, "bear: mana")
	W.powerType = 77
	W.secrets = { [77] = true }
	fire("UNIT_DISPLAYPOWER", "player")
	eq(HaploBoxClassResources.mana:IsShown(), true, "still shown")
	W.secrets = nil
	resetClass()
end)

test("a warrior has no class resources and the game's combo points are left alone", function()
	startAs("WARRIOR", 1)
	eq(HaploBoxClassResources == nil or not HaploBoxClassResources:IsShown(), true, "nothing")
	eq(hidden(ComboFrame), false, "untouched")
	resetClass()
end)

test("combo points switched off: the game's stay (on its target frame, when that is kept)", function()
	startAs("ROGUE", 3, { ufCombo = false, ufTarget = false })
	eq(HaploBoxClassResources == nil or not HaploBoxClassResources:IsShown(), true, "no bar of ours")
	eq(hidden(ComboFrame), false, "the game's combo points stay")
	eq(hidden(TargetFrame), false, "with the game's target frame they sit on")
	resetClass()
end)

test("druid mana switched off: a bear shows no class resources", function()
	startAs("DRUID", 1, { ufDruidMana = false })
	eq(HaploBoxClassResources == nil or not HaploBoxClassResources:IsShown(), true, "nothing")
	resetClass()
end)

test("unlock mode shows the class resources to place, and hides nothing of the game's for it", function()
	startAs("WARRIOR", 1)
	HB.Unlock.Open()
	eq(HaploBoxClassResources:IsShown(), true, "shown to place")
	eq(hidden(ComboFrame), false, "the game's combo points untouched")
	HB.Unlock.Close()
	eq(HaploBoxClassResources:IsShown(), false, "hidden again")
	resetClass()
end)
