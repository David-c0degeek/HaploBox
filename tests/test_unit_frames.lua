-- HaploBox's player, target, target of target and focus frames, and hiding the game's.

local function blizzard()
	for _, n in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame" }) do _G[n] = CreateFrame("Frame", n, UIParent) end
end

local function hidden(f) return f.hbHidden == true and f.allEventsOff == true and f:GetParent() ~= UIParent end

local function blizzardAuras()
	for _, n in ipairs({ "BuffFrame", "DebuffFrame" }) do _G[n] = CreateFrame("Frame", n, UIParent) end
end

local function group(row) return row.container.groups.HB_AURAS end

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

test("aura rows: your buffs and debuffs replace the game's; target and focus rows under their frames", function()
	start(nil, { target = "Boar", focus = "Elya" })
	eq(group(HaploBoxBuffs).filter, "HELPFUL", "your buffs")
	eq(group(HaploBoxDebuffs).filter, "HARMFUL", "your debuffs")
	eq(HaploBoxBuffs.container.unit, "player", "on you")
	eq(hidden(BuffFrame), true, "the game's buff frame hidden")
	eq(hidden(DebuffFrame), true, "and its debuff frame")
	eq(HaploBoxTargetDebuffs.container.unit, "target", "the target's debuffs")
	eq(HaploBoxTargetDebuffs:GetParent(), HaploBoxTargetFrame, "go with the target frame")
	eq(group(HaploBoxTargetBuffs).filter, "HELPFUL", "and its buffs")
	eq(HaploBoxFocusDebuffs.container.unit, "focus", "the focus's debuffs")
	local ab = group(HaploBoxDebuffs).buttons[1]
	eq(ab.iconTexture ~= nil and ab.durationCooldown ~= nil and ab.countText ~= nil, true, "icon, time left and stacks drawn by the game")
	eq(#(ab.dispelTextures or {}), 1, "a debuff gets the dispel colour border")
	eq(group(HaploBoxBuffs).layout.elementWidth, 24, "24 pixel icons")
	eq(HaploBoxBuffs.width, 24 * 24 + 23 * 2, "the buff row spans all 24 icons and their gaps")
	eq(HaploBoxDebuffs.width, 12 * 24 + 11 * 2, "the debuff row its 12")
	eq(HaploBoxBuffs.point[1], "TOPRIGHT", "placed by its right edge, so the full row stays on screen")
end)

test("right click cancels your buffs only", function()
	start(nil, { target = "Boar" })
	eq(group(HaploBoxBuffs).buttons[1].cancelButtons, "RightButtonUp", "your buffs: right click cancels")
	eq(group(HaploBoxDebuffs).buttons[1].cancelButtons, nil, "your debuffs: no")
	eq(group(HaploBoxTargetBuffs).buttons[1].cancelButtons, nil, "the target's buffs: no")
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

test("target rows: only my debuffs, icon size, and a new target refreshes them", function()
	start(nil, { target = "Boar" })
	HB.SetOption("ufTargetMine", true)
	eq(group(HaploBoxTargetDebuffs).filter, "HARMFUL|PLAYER", "only mine")
	eq(group(HaploBoxTargetBuffs).filter, "HELPFUL", "buffs unchanged")
	HB.SetOption("ufAuraSize", "32")
	eq(group(HaploBoxTargetDebuffs).layout.elementWidth, 32, "bigger icons")
	eq(HaploBoxBuffs.width, 24 * 32 + 23 * 2, "the buff row grows with them")
	local before = HaploBoxTargetDebuffs.container.refreshed or 0
	W.units.target = "Wolf"
	fire("PLAYER_TARGET_CHANGED")
	eq((HaploBoxTargetDebuffs.container.refreshed or 0) > before, true, "read again for the new target")
end)

test("aura settings changed in combat wait for its end", function()
	start(nil, { target = "Boar" })
	W.combat = true
	HB.SetOption("ufTargetMine", true)
	eq(group(HaploBoxTargetDebuffs).filter, "HARMFUL", "nothing written in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(group(HaploBoxTargetDebuffs).filter, "HARMFUL|PLAYER", "written after combat")
end)

test("target auras switched off: no target rows; target frame off takes them too", function()
	start({ ufTargetAuras = false }, { target = "Boar" })
	eq(HaploBoxTargetDebuffs == nil or not HaploBoxTargetDebuffs:IsShown(), true, "no target debuffs")
	start({ ufTarget = false }, { target = "Boar" })
	eq(HaploBoxTargetDebuffs == nil or not HaploBoxTargetDebuffs:IsShown(), true, "none without the target frame")
end)

test("unlock mode shows your aura rows to place, also switched off", function()
	start({ ufBuffs = false }, { target = "Boar" })
	HB.Unlock.Open()
	eq(HaploBoxBuffs ~= nil and HaploBoxBuffs:IsShown(), true, "buff row to place")
	eq(hidden(BuffFrame), false, "switched off: the game's buff frame stays")
	HB.Unlock.Close()
	eq(HaploBoxBuffs:IsShown(), false, "hidden again")
end)

test("smaller icons the game refuses: the row keeps the size the game kept", function()
	start({ ufAuraSize = "32" }, { target = "Boar" })
	local real = HaploBoxBuffs.container.SetAuraGroupLayout
	HaploBoxBuffs.container.SetAuraGroupLayout = function() error("refused") end
	HB.SetOption("ufAuraSize", "20")
	eq(group(HaploBoxBuffs).layout.elementWidth, 32, "the game kept 32 pixel icons")
	eq(HaploBoxBuffs.width, 24 * 32 + 23 * 2, "the row (moved in unlock mode) keeps their size")
	HaploBoxBuffs.container.SetAuraGroupLayout = real
	HB.SetOption("ufAuraSize", "24")
	eq(HaploBoxBuffs.width, 24 * 24 + 23 * 2, "taken: the row shrinks")
end)
