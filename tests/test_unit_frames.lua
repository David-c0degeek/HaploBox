-- HaploBox's player, target, target of target and focus frames, and hiding the game's.

local function blizzard()
	for _, n in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame" }) do _G[n] = CreateFrame("Frame", n, UIParent) end
end

local function hidden(f) return f.hbHidden == true and f.allEventsOff == true and f:GetParent() ~= UIParent end

local function start(db, opts)
	opts = opts or {}
	blizzard()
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
