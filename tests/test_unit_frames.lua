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
	eq(HaploBoxTargetFrame.healthText.text, "30 30%", "value and percent")
	eq(HaploBoxTargetFrame.portrait.model.unit, "target", "its portrait")
	eq(HaploBoxTargetFrame.powerText.text, "10", "its power")
	local model = HaploBoxTargetFrame.portrait.model
	model.unit = nil
	fire("UNIT_HEALTH", "target")
	fire("UNIT_POWER_UPDATE", "target")
	eq(model.unit, nil, "health and power changes leave the portrait alone")
	fire("PLAYER_TARGET_CHANGED")
	eq(model.unit, "target", "a new target refreshes it")
	model.unit = nil
	fire("UNIT_PORTRAIT_UPDATE", "target")
	eq(model.unit, "target", "and so does the game's portrait event")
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
	eq(HaploBoxTargetFrame.levelText.text, "12+ 50%", "level with the elite mark, then power percent")
	eq(HaploBoxTargetFrame.raidIcon.raidIcon, 8, "skull")
	W.levels, W.classification, W.raidIcons = nil, nil, nil
end)

test("in combat the target's health is secret: the bar and the game's number formatting take it", function()
	start(nil, { target = "Boar" })
	W.health = { target = 37 }
	W.secrets = { [37] = true }
	fire("UNIT_HEALTH", "target")
	eq(HaploBoxTargetFrame.health.value, 37, "the bar")
	eq(HaploBoxTargetFrame.healthText.text, "37", "the game's own formatting of the hidden value, no Lua arithmetic")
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

test("your buff and debuff windows replace the game's; aura blocks also under each frame", function()
	start(nil, { target = "Boar", focus = "Elya" })
	eq(group(HaploBoxBuffs).filter, "HELPFUL", "your buffs window")
	eq(group(HaploBoxDebuffs).filter, "HARMFUL", "your debuffs window")
	eq(HaploBoxBuffs.point[1], "TOPRIGHT", "top right, placed by its right edge")
	eq(hidden(BuffFrame), true, "the game's buff frame hidden")
	eq(hidden(DebuffFrame), true, "and its debuff frame")
	eq(group(HaploBoxPlayerAuras, "buffs").filter, "HELPFUL", "also your buffs under the player frame")
	eq(group(HaploBoxPlayerAuras, "debuffs").layout.forceNewLine, true, "then your debuffs on a new line")
	eq(HaploBoxPlayerAuras:GetParent(), HaploBoxPlayerFrame, "under the player frame")
	eq(HaploBoxTargetAuras:GetParent(), HaploBoxTargetFrame, "the target's under the target frame")
	eq(group(HaploBoxTargetAuras, "debuffs").filter, "HARMFUL", "its debuffs")
	eq(group(HaploBoxTargetAuras, "buffs").filter, "HELPFUL", "then its buffs")
	eq(HaploBoxFocusAuras.container.unit, "focus", "the focus's debuffs")
	local ab = group(HaploBoxDebuffs).buttons[1]
	eq(ab.width, 24, "each icon sized (the game only lays them out)")
	eq(ab.height, 24 + 12, "a square icon with a line under it for the time, as the game's buff frame")
	eq(ab.hbTime.point[1], "TOP", "the time under the icon")
	eq(ab.hbTime.point[3], "BOTTOM", "below its bottom edge")
	eq(ab.iconTexture ~= nil and ab.durationText ~= nil and ab.countText ~= nil, true, "icon, time left as text and stacks drawn by the game")
	eq(#(ab.dispelTextures or {}), 1, "a debuff gets the dispel colour border")
end)

test("buff windows on the right grow left from their right edge; moved to the left they grow right", function()
	local width = UIParent.width
	UIParent.width = 1920
	start(nil, { target = "Boar" })
	eq(HaploBoxBuffs.container.flowAnchor, "TOPRIGHT", "top right: icons start at the right edge")
	eq(HaploBoxBuffs.container.flowGrow[1], AnchorUtil.FlowDirection.Left, "and grow to the left")
	eq(HaploBoxTargetAuras.container.flowAnchor, nil, "blocks under the frames keep the game's left start")
	HB.layout.ufBuffsPos = { 20, 700 }
	HB.UpdateUnitFrames()
	eq(HaploBoxBuffs.container.flowAnchor, "TOPLEFT", "moved to the left: icons start at the left edge")
	eq(HaploBoxBuffs.container.flowGrow[1], AnchorUtil.FlowDirection.Right, "and grow to the right")
	UIParent.width = width
end)

test("unsaved, the debuff window starts below the buff window's full height", function()
	start({ ufAuraSize = "28" }, { target = "Boar" })
	local buffBottom = HaploBoxBuffs.defaultPoint[3] - HaploBoxBuffs.height
	eq(HaploBoxDebuffs.defaultPoint[3] < buffBottom, true, "28 px: below both buff lines")
end)

test("at 32 px too", function()
	start({ ufAuraSize = "32" }, { target = "Boar" })
	local buffBottom = HaploBoxBuffs.defaultPoint[3] - HaploBoxBuffs.height
	eq(HaploBoxDebuffs.defaultPoint[3] < buffBottom, true, "32 px: below both buff lines")
	eq(HaploBoxDebuffs.point[4], -220, "same right edge")
end)

test("no buff window: the debuff window keeps its own default place", function()
	W.failAuraFilter = "HELPFUL"
	start(nil, { target = "Boar" })
	W.failAuraFilter = nil
	eq(HaploBoxDebuffs.defaultPoint[3], -80, "its own place")
end)

test("the game takes only half of a growth change: the old one comes back", function()
	local width = UIParent.width
	UIParent.width = 1920
	start(nil, { target = "Boar" })
	local c = HaploBoxBuffs.container
	local real = c.SetFlowLayoutGrowthDirection
	c.SetFlowLayoutGrowthDirection = function(self, h, v)
		if h == AnchorUtil.FlowDirection.Right then error("refused") end
		return real(self, h, v)
	end
	HB.layout.ufBuffsPos = { 20, 700 }
	HB.UpdateUnitFrames()
	c.SetFlowLayoutGrowthDirection = real
	eq(c.flowAnchor, "TOPRIGHT", "back to the right edge")
	eq(c.flowGrow[1], AnchorUtil.FlowDirection.Left, "growing left, as before")
	UIParent.width = width
end)

test("a new target that appears after its event is painted when it shows", function()
	start(nil, {})
	W.units.target = "Wolf"
	fire("PLAYER_TARGET_CHANGED")   -- the game has not shown the frame yet
	HaploBoxTargetFrame.shown = true
	for _, fn in ipairs(HaploBoxTargetFrame.hooks.OnShow) do fn(HaploBoxTargetFrame) end
	eq(HaploBoxTargetFrame.nameText.text, "Wolf", "named")
	eq(HaploBoxTargetFrame.portrait.model.unit, "target", "its face")
end)

test("health is green and a player's power bar has the class colour", function()
	W.class = "PALADIN"
	start(nil, { target = "Boar" })
	local hc = HaploBoxPlayerFrame.health.barColor
	eq(hc ~= nil and hc[2] > hc[1] and hc[2] > hc[3], true, "green health")
	local r, g = HB.Style.ClassColor("PALADIN")
	local pc = HaploBoxPlayerFrame.power.barColor
	eq(pc ~= nil and math.abs(pc[1] - r * 0.6) < 0.001 and math.abs(pc[2] - g * 0.6) < 0.001, true, "paladin pink power bar")
	W.class = nil
end)

test("bars are dark by default, brighter on Bright", function()
	start(nil, { target = "Boar" })
	local dark = HaploBoxPlayerFrame.health.barColor
	eq(dark[2] < 0.4, true, "dark green health")
	HB.db.ufBarTone = "Bright"
	HB.UpdateUnitFrames()
	eq(HaploBoxPlayerFrame.health.barColor[2] > dark[2], true, "brighter green")
end)

test("the frames' border is two pixels thick, the parts inside it", function()
	start(nil, { target = "Boar" })
	local b = HaploBoxPlayerFrame.hbBorder
	local px = HB.Style.Pixel(HaploBoxPlayerFrame)
	eq(b.top.height, 2 * px, "two pixels")
	eq(HaploBoxPlayerFrame.portrait.frame.width, 46 - 4 * px, "the portrait fits inside")
end)

test("shadows round frames and icons, and under texts, switch off and on at once", function()
	start(nil, { target = "Boar" })
	local ring = HaploBoxPlayerFrame.hbShadow[1].top
	eq(ring:IsShown(), true, "a shadow round the frame")
	eq(HaploBoxPlayerFrame.nameText.shadowColor[4], 1, "a shadow under the name")
	local ab = HaploBoxBuffs.look.buttons[1]
	eq(ab.hbFace.hbShadow[1].left:IsShown(), true, "round each icon")
	eq(ab.hbTime.shadowColor[4], 1, "under its time")
	HB.db.ufShadow, HB.db.ufTextShadow = false, false
	HB.UpdateUnitFrames()
	eq(ring:IsShown(), false, "frame shadow off")
	eq(ab.hbFace.hbShadow[1].left:IsShown(), false, "icon shadow off")
	eq(HaploBoxPlayerFrame.nameText.shadowColor[4], 0, "name shadow off")
	eq(ab.hbTime.shadowColor[4], 0, "time shadow off")
	HB.db.ufShadow = true
	HB.UpdateUnitFrames()
	eq(ring:IsShown(), true, "back on")
end)

test("your auras under the player frame switched off: the windows stay", function()
	start({ ufPlayerAuras = false }, { target = "Boar" })
	eq(HaploBoxPlayerAuras == nil or not HaploBoxPlayerAuras:IsShown(), true, "no block under the frame")
	eq(HaploBoxBuffs:IsShown(), true, "the buff window")
	eq(hidden(BuffFrame), true, "still replacing the game's")
end)

test("aura blocks wrap at the frame's width, so every aura shows", function()
	start(nil, { target = "Boar" })
	eq(group(HaploBoxPlayerAuras, "buffs").opts.maxFrameCount, 32, "up to 32 buffs (the game's limit)")
	local per = math.floor((250 + 4) / (24 + 4))
	eq(per, 9, "nine 24 pixel icons, 4 apart, under a 250 wide frame")
	eq(HaploBoxPlayerAuras.container.lineSize, per * 24 + (per - 1) * 4 + 0.5, "lines break after them")
	eq(HaploBoxPlayerAuras.width, per * 24 + (per - 1) * 4, "the block as wide")
	eq(HaploBoxPlayerAuras.height, 6 * 36 + 5 * 4, "four lines of buffs, two of debuffs, each icon with its time under it")
	eq(HaploBoxFocusAuras.container.lineSize, 6 * 24 + 5 * 4 + 0.5, "the focus's: six to a line")
	eq(HaploBoxBuffs.width, 16 * 24 + 15 * 4, "your buff window: 16 to a line")
	eq(HaploBoxBuffs.height, 2 * 36 + 4, "two lines for 32")
end)

test("the game will not wrap: each group on one long line, nothing capped", function()
	W.noLineWrap = true
	start(nil, { target = "Boar" })
	W.noLineWrap = nil
	eq(group(HaploBoxPlayerAuras, "buffs").opts.maxFrameCount, 32, "still 32 buffs")
	eq(HaploBoxPlayerAuras.width, 32 * 24 + 31 * 4, "on one line")
	eq(HaploBoxPlayerAuras.height, 2 * 36 + 4, "buffs and debuffs, a line each")
end)

test("right click cancels your buffs only", function()
	start(nil, { target = "Boar" })
	eq(group(HaploBoxPlayerAuras, "buffs").buttons[1].cancelButtons, "RightButtonUp", "your buffs: right click cancels")
	eq(group(HaploBoxPlayerAuras, "debuffs").buttons[1].cancelButtons, nil, "your debuffs: no")
	eq(group(HaploBoxTargetAuras, "buffs").buttons[1].cancelButtons, nil, "the target's buffs: no")
end)

test("the game refuses your buff window: its buff frame stays, the debuff window still replaces its own", function()
	W.failAuraFilter = "HELPFUL"
	start(nil, { target = "Boar" })
	W.failAuraFilter = nil
	eq(HaploBoxBuffs == nil or not HaploBoxBuffs:IsShown(), true, "no buff window")
	eq(hidden(BuffFrame), false, "the game's buff frame stays")
	eq(hidden(DebuffFrame), true, "the debuff frame replaced")
end)

test("the game refuses your debuff window: its debuff frame stays", function()
	W.failAuraFilter = "HARMFUL"
	start(nil, { target = "Boar" })
	W.failAuraFilter = nil
	eq(hidden(DebuffFrame), false, "the game's debuff frame stays")
	eq(hidden(BuffFrame), true, "the buff frame replaced")
end)

test("the game will not give the icons an icon: no block, the game's frames stay", function()
	W.failSetIcon = true
	start(nil, { target = "Boar" })
	W.failSetIcon = nil
	eq(hidden(BuffFrame), false, "the game's buff frame stays")
	eq(hidden(DebuffFrame), false, "and its debuff frame")
end)

test("no aura containers in this client: no blocks, the game's buff frames stay", function()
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
	eq(HaploBoxBuffs == nil or not HaploBoxBuffs:IsShown(), true, "no window of ours")
end)

test("unlock mode shows your buff windows to place, also switched off", function()
	start({ ufBuffs = false }, { target = "Boar" })
	HB.Unlock.Open()
	eq(HaploBoxBuffs ~= nil and HaploBoxBuffs:IsShown(), true, "buff window to place")
	eq(hidden(BuffFrame), false, "switched off: the game's buff frame stays")
	HB.Unlock.Close()
	eq(HaploBoxBuffs:IsShown(), false, "hidden again")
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

test("a new icon size waits for /reload, so a block is never half resized", function()
	start(nil, { target = "Boar" })
	HB.SetOption("ufAuraSize", "32")
	eq(group(HaploBoxPlayerAuras).layout.elementWidth, 24, "the icons keep their size")
	eq(group(HaploBoxPlayerAuras).buttons[1].width, 24, "the buttons too")
end)

test("a block first built after a size change still has the size of this session", function()
	start({ ufBuffs = false }, { target = "Boar" })
	HB.SetOption("ufAuraSize", "32")
	HB.SetOption("ufBuffs", true)
	eq(group(HaploBoxPlayerAuras).layout.elementWidth, 24, "your new block: 24 like the target's")
	eq(group(HaploBoxTargetAuras).layout.elementWidth, 24, "the target's")
end)

test("after /reload the blocks have the new icon size, the widest one too", function()
	start({ ufAuraSize = "32" }, { target = "Boar" })
	eq(group(HaploBoxPlayerAuras).layout.elementWidth, 32, "32 pixel icons")
	eq(group(HaploBoxPlayerAuras).layout.elementHeight, 32 + 12, "laid out with the time line under each")
	eq(group(HaploBoxPlayerAuras).buttons[1].width, 32, "32 pixel buttons")
	local per = math.floor((250 + 4) / (32 + 4))
	eq(HaploBoxPlayerAuras.width, per * 32 + (per - 1) * 4, "as many as fit under the frame")
	eq(HaploBoxPlayerAuras.height, (math.ceil(32 / per) + math.ceil(16 / per)) * (32 + 12 + 4) - 4, "lines for all 32 buffs and 16 debuffs")
end)

test("the class resources start above the player frame, clear of its aura block", function()
	startAs("ROGUE", 3)
	local res, player = HaploBoxClassResources, HaploBoxPlayerFrame
	eq(res.defaultPoint[1], "CENTER", "centre based")
	local resBottom = res.defaultPoint[3] - res.height / 2
	local playerTop = player.defaultPoint[3] + player.height / 2
	eq(resBottom > playerTop, true, "its bottom above the player frame's top (the auras hang below)")
	resetClass()
end)

test("a saved place for the class resources wins", function()
	startAs("ROGUE", 3, { ufResourcesPos = { 100, 500 } })
	eq(HaploBoxClassResources.point[1], "TOPLEFT", "a saved place")
	eq(HaploBoxClassResources.point[4], 100, "where it was put")
	resetClass()
end)

test("the leader's crown follows group changes", function()
	W.notGroupLeader = true
	start(nil, { target = "Boar" })
	eq(HaploBoxPlayerFrame.leader:IsShown(), false, "not the leader")
	W.notGroupLeader = nil
	fire("PARTY_LEADER_CHANGED")
	eq(HaploBoxPlayerFrame.leader:IsShown(), true, "the crown")
	W.notGroupLeader = true
	fire("GROUP_ROSTER_UPDATE")
	eq(HaploBoxPlayerFrame.leader:IsShown(), false, "gone again")
	W.notGroupLeader = nil
end)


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

for _, refusal in ipairs({ true, "error" }) do
	test("in combat a target whose identity the game hides: its name and a flat face, never the last target's ("
		.. (refusal == true and "SetUnit answers false" or "SetUnit throws") .. ")", function()
		start(nil, { target = "Elya" })
		local f = HaploBoxTargetFrame
		eq(f.portrait.model.unit, "target", "Elya's 3D face")
		eq(f.portrait.model:IsShown(), true, "shown")
		eq(f.portrait.texture:IsShown(), false, "no flat face while the model works")
		W.combat = true
		W.units.target = "Apparition"
		W.hiddenIdentity = { target = refusal }
		W.secrets = { Apparition = true }
		fire("PLAYER_TARGET_CHANGED")
		eq(f.nameText.text, "Apparition", "the hidden name reaches the text")
		eq(f.portrait.model:IsShown(), false, "no stale 3D face")
		eq(f.portrait.texture:IsShown(), true, "the flat face instead")
		eq(f.portrait.texture.portraitOf, "target", "of the target")
		W.combat = false
		W.hiddenIdentity, W.secrets = nil, nil
		fire("PLAYER_REGEN_ENABLED")
		eq(f.portrait.model:IsShown(), true, "the 3D face after combat")
		eq(f.portrait.texture:IsShown(), false, "the flat one goes")
	end)
end
