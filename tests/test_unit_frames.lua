-- HaploBox's player, pet, target, target of target and focus frames, and hiding the game's.

local function blizzard()
	for _, n in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame" }) do _G[n] = CreateFrame("Frame", n, UIParent) end
end

local function hidden(f) return HB.Test.BlizzardHidden(f) and f.allEventsOff == true and f:GetParent() ~= UIParent end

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
	W.units.pet = opts.pet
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

test("a raid mark the game hides from addons still shows: the index goes to the game's setter as it is", function()
	start(nil, { target = "Boar" })
	local icon = HaploBoxTargetFrame.raidIcon
	local index = W.secret()
	W.raidIcons = { target = index }
	fire("RAID_TARGET_UPDATE")
	eq(icon:IsShown(), true, "shown")
	eq(rawequal(icon.raidIcon, index), true, "the hidden index itself, untouched")
	W.raidIcons = nil
	fire("RAID_TARGET_UPDATE")
	eq(icon:IsShown(), false, "no mark: hidden")
	-- a setter that refuses the value leaves no mark standing
	W.raidIcons = { target = W.secret() }
	local real = SetRaidTargetIconTexture
	SetRaidTargetIconTexture = function() error("refused") end
	fire("RAID_TARGET_UPDATE")
	SetRaidTargetIconTexture = real
	eq(icon:IsShown(), false, "refused: hidden")
	eq(#W.reported, 0, "and no error")
	W.raidIcons, W.secrets = nil, nil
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

test("player and pet frames on: a pet shows above the player frame; it follows the pet", function()
	start(nil, { pet = "Tarnar" })
	eq(HaploBoxPetFrame:IsShown(), true, "our pet frame")
	local pet, player = HaploBoxPetFrame.point, HaploBoxPlayerFrame.point
	eq(pet[1] == "CENTER" and player[1] == "CENTER", true, "both placed by their centres")
	eq(pet[5] - 12 > player[5] + 23, true, "its bottom edge above the player frame's top")
	eq(math.abs(pet[4] - player[4]) < 125 - 75, true, "inside the player frame's width")
	eq(HaploBoxPetFrame.nameText.text, "Tarnar", "the pet's name")
	eq(HaploBoxPetFrame.attrs.unit, "pet", "a secure unit button for the pet")
	eq(HaploBoxPetFrame.unitWatch, true, "shown while the pet exists")
	W.units.pet = "Grell"
	fire("UNIT_PET", "player")
	eq(HaploBoxPetFrame.nameText.text, "Grell", "a new pet repaints")
	eq(hidden(PlayerFrame), true, "the game's player frame (its pet frame with it) hidden")
	W.units.pet = nil
end)

test("a hunter's pet frame shows the pet's happiness, and only that", function()
	W.happy = 3
	startAs("HUNTER", nil, nil, { pet = "Wolf" })
	local face = HaploBoxPetFrame.happy
	eq(face:IsShown() and face.atlas, "UI-PetHappiness", "happy")
	W.happy = 2
	fire("UNIT_HAPPINESS", "pet")
	eq(face:IsShown() and face.atlas, "UI-PetNeutral", "content, on the game's event")
	W.happy = 1
	fire("UNIT_HAPPINESS", "pet")
	eq(face:IsShown() and face.atlas, "UI-PetMad", "unhappy")
	for _, bad in ipairs({ 0, 4, 2.5, "3", W.secret() }) do
		W.happy = bad
		fire("UNIT_HAPPINESS", "pet")
		eq(face:IsShown(), false, "a value that is not 1 to 3, or hidden: no face")
	end
	W.happy = nil
	fire("UNIT_HAPPINESS", "pet")
	eq(face:IsShown(), false, "the game gives none: no face")
	-- the pet dismissed after a face showed
	W.happy = 3
	fire("UNIT_HAPPINESS", "pet")
	eq(face:IsShown(), true, "showing again")
	W.units.pet = nil
	fire("UNIT_PET", "player")
	eq(face:IsShown(), false, "the pet gone: no face left")
	W.happy, W.class, W.secrets = nil, nil, nil
end)

test("no happiness on a demon's frame, nor with the setting off; the Pets part is not needed", function()
	W.happy = 3
	startAs("WARLOCK", nil, { modules = { unitframes = true, pets = false } }, { pet = "Imp" })
	eq(HaploBoxPetFrame.happy:IsShown(), false, "a warlock's demon: none")
	W.class = "HUNTER"
	fire("UNIT_HAPPINESS", "pet")
	eq(HB.IsModuleOn("pets"), false, "the Pets part is off in this test")
	eq(HaploBoxPetFrame.happy:IsShown(), true, "a hunter's pet: shown without it")
	HB.SetOption("ufPetHappiness", false)
	eq(HaploBoxPetFrame.happy:IsShown(), false, "switched off: gone at once")
	fire("UNIT_HAPPINESS", "pet")
	eq(HaploBoxPetFrame.happy:IsShown(), false, "and it stays off")
	HB.SetOption("ufPetHappiness", true)
	eq(HaploBoxPetFrame.happy:IsShown(), true, "switched on: back")
	W.happy, W.class = nil, nil
end)

test("no pet: the pet frame stays hidden", function()
	start(nil, {})
	eq(HaploBoxPetFrame == nil or not HaploBoxPetFrame:IsShown(), true, "nothing without a pet")
end)

test("player on, pet off: no pet frame at all", function()
	start({ ufPet = false }, { pet = "Tarnar" })
	eq(HaploBoxPetFrame == nil or not HaploBoxPetFrame:IsShown(), true, "none of ours")
	W.units.pet = nil
end)

test("player off, pet on: it needs the player frame, the game's stay", function()
	start({ ufPlayer = false }, { pet = "Tarnar" })
	eq(HaploBoxPetFrame == nil or not HaploBoxPetFrame:IsShown(), true, "no pet frame")
	eq(hidden(PlayerFrame), false, "the game's player frame and its pet frame stay")
	W.units.pet = nil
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

test("a hidden game frame the game moves out again is hidden and muted again a frame later", function()
	start({ modules = {} })
	EditModeManagerFrame = { IsEditModeActive = function() return W.editMode end, ExitEditMode = function() end }
	local f = CreateFrame("StatusBar", "SomeGameBar", UIParent)
	HB.Kit.HideBlizzard(f)
	eq(hidden(f), true, "hidden")
	f.allEventsOff = nil
	f:SetParent(UIParent)
	eq(f:GetParent(), UIParent, "not inside the game's call")
	advance(0)
	eq(hidden(f), true, "a frame later: under the hidden frame, events off")
	f.allEventsOff = nil
	f:SetParent(UIParent)
	W.editMode = true
	advance(0)
	eq(f:GetParent(), UIParent, "Edit Mode opened before the tick: waits")
	W.editMode = false
	EditModeManagerFrame:ExitEditMode()
	eq(hidden(f), true, "hidden and muted when Edit Mode closes")
	f.allEventsOff = nil
	f:SetParent(UIParent)
	W.combat = true
	advance(0)
	eq(f:GetParent(), UIParent, "in combat: waits")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(hidden(f), true, "hidden after combat")
	EditModeManagerFrame = nil
end)

test("a hidden game frame no longer wanted stays where the game moves it", function()
	start({ modules = {} })
	local want = true
	local f = CreateFrame("Frame", "SomeGameFrame", UIParent)
	HB.Kit.HideBlizzard(f, function() return want end)
	eq(hidden(f), true, "hidden")
	want = false
	f:SetParent(UIParent)
	advance(0)
	eq(f:GetParent(), UIParent, "the game's place kept")
end)

test("a parked frame whose redraw parks other frames does not break the parking after combat", function()
	start()
	W.combat = true
	local later, made = {}, 0
	for _ = 1, 30 do
		HB.Kit.ParkBlizzard(CreateFrame("Frame", nil, UIParent), function() return true end, function()
			made = made + 1
			local g = CreateFrame("Frame", nil, UIParent)
			later[#later + 1] = g
			HB.Kit.ParkBlizzard(g, function() return true end)
		end)
	end
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(made, 30, "every waiting frame parked")
	for _, g in ipairs(later) do eq(HB.Kit.IsParked(g), true, "and the frames its redraw parked") end
end)

test("a newer wait for the same key, made while parking after combat, runs instead of the older one", function()
	start()
	W.combat = true
	local ran = {}
	HB.Kit.WhenSafe("probe", function() ran[#ran + 1] = "old" end)
	HB.Kit.ParkBlizzard(CreateFrame("Frame", nil, UIParent), function() return true end, function()
		HB.Kit.WhenSafe("probe", function() ran[#ran + 1] = "new" end)
	end)
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(table.concat(ran, ","), "new", "only the newest")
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

test("aura blocks under each frame; the game's buff frames are the Buffs part's", function()
	start(nil, { target = "Boar", focus = "Elya" })
	eq(HaploBoxBuffs, nil, "no buff window of the unit frames")
	eq(hidden(BuffFrame), false, "the game's buff frame stays")
	eq(hidden(DebuffFrame), false, "and its debuff frame")
	eq(group(HaploBoxPlayerAuras, "buffs").filter, "HELPFUL", "also your buffs under the player frame")
	eq(group(HaploBoxPlayerAuras, "debuffs").layout.forceNewLine, true, "then your debuffs on a new line")
	eq(HaploBoxPlayerAuras:GetParent(), HaploBoxPlayerFrame, "under the player frame")
	eq(HaploBoxTargetAuras:GetParent(), HaploBoxTargetFrame, "the target's under the target frame")
	eq(group(HaploBoxTargetAuras, "debuffs").filter, "HARMFUL", "its debuffs")
	eq(group(HaploBoxTargetAuras, "buffs").filter, "HELPFUL", "then its buffs")
	eq(HaploBoxFocusAuras.container.unit, "focus", "the focus's debuffs")
	local ab = group(HaploBoxPlayerAuras, "debuffs").buttons[1]
	eq(ab.width, 24, "each icon sized (the game only lays them out)")
	eq(ab.height, 24 + 12, "a square icon with a line under it for the time, as the game's buff frame")
	eq(ab.hbTime.point[1], "TOP", "the time under the icon")
	eq(ab.hbTime.point[3], "BOTTOM", "below its bottom edge")
	eq(ab.iconTexture ~= nil and ab.durationText ~= nil and ab.countText ~= nil, true, "icon, time left as text and stacks drawn by the game")
	eq(#(ab.dispelTextures or {}), 1, "a debuff gets the dispel colour border")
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
	HB.Test.UpdateUnitFrames()
	eq(HaploBoxPlayerFrame.health.barColor[2] > dark[2], true, "brighter green")
end)

for _, case in ipairs({ { 1440, 4 }, { 348, 1 }, { 2160, 6 } }) do
	test("unit frames use single-pixel edges and scaled shadows at " .. case[1] .. " lines", function()
		W.screenH = case[1]
		start(nil, { target = "Boar" })
		local px = 768 / case[1]
		for _, f in ipairs({ HaploBoxPlayerFrame, HaploBoxTargetFrame }) do
			near(f.hbBorder.top.height, px, "outer edge")
			near(f.portrait.frame.width, 46 - 2 * px, "portrait")
			near(f.power.points.TOPLEFT[5], -px, "health and power divider")
			local gap = f.def.portrait == "LEFT" and f.health.points.TOPLEFT[4] or -f.health.points.RIGHT[4]
			near(gap - px - f.portrait.frame.width, px, "portrait divider")
			eq(#f.hbShadow, case[2], "shadow rings")
		end
		W.screenH = nil
	end)
end

test("a UI scale or window size change after login sizes the border, shadow and parts again", function()
	-- as the owner's follower: made at login before the UI scale applies, in a small window
	W.screenH = 348
	start(nil, { target = "Boar" })
	local f = HaploBoxPlayerFrame
	-- border: the width in frame units; spread: the shadow's whole width
	local function check(border, rings, spread, what, strength)
		strength = strength or 1
		near(f.hbBorder.top.height, border, what .. ": border")
		near(f.hbBorder.top.alpha or 1, 1, what .. ": border strength")
		near(f.hbShadow[1].top.color[4], 0.55 * strength, what .. ": first shadow ring strength")
		near(f.portrait.frame.width, 46 - 2 * border, what .. ": the portrait inside it")
		near(f.power.points.TOPLEFT[5], -border, what .. ": health divider")
		near(f.power.point[5], border, what .. ": the power bar inside the border")
		local shown = 0
		for _, ring in ipairs(f.hbShadow) do if ring.top:IsShown() then shown = shown + 1 end end
		eq(shown, rings, what .. ": shadow rings")
		near(f.hbShadow[1].top.height * rings, spread, what .. ": shadow spread")
	end
	local small = 768 / 348 / 0.65   -- one screen pixel of the small window at 0.65
	check(768 / 348, 1, 768 / 348, "made at scale 1")
	f.scale = 0.65
	fire("UI_SCALE_CHANGED")
	-- one pixel is wider than the line should be: drawn fainter instead
	local faint = 4 * 348 * 0.65 / 1440
	check(small, 1, small, "the UI scale applied: never under one screen pixel", faint)
	W.screenH = 1392
	W.combat = true
	fire("DISPLAY_SIZE_CHANGED")
	near(f.hbBorder.top.height, 768 / 1392 / 0.65, "in combat: the border follows at once")
	near(f.hbShadow[1].top.height * 4, 768 / 1392 * 4, "in combat: the shadow follows at once")
	near(f.power.points.TOPLEFT[5], -small, "divider waits for combat to end")
	near(f.portrait.frame.width, 46 - 2 * small, "in combat: the parts inside wait")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	check(768 / 1392 / 0.65, 4, 768 / 1392 * 4, "the big window, after combat")
	W.screenH = 348
	fire("DISPLAY_SIZE_CHANGED")
	check(small, 1, small, "back in the small window: the other rings hidden", faint)
	W.screenH = nil
end)

test("shadows round frames and under texts switch off and on at once", function()
	start(nil, { target = "Boar" })
	local ring = HaploBoxPlayerFrame.hbShadow[1].top
	eq(ring:IsShown(), true, "a shadow round the frame")
	eq(HaploBoxPlayerFrame.nameText.shadowColor[4], 1, "a shadow under the name")
	local ab = HaploBoxPlayerAuras.look.buttons[1]
	eq(ab.hbFace.hbShadow, nil, "none round the aura icons")
	eq(ab.hbTime.shadowColor[4], 1, "under its time")
	HB.db.ufShadow, HB.db.ufTextShadow = false, false
	HB.Test.UpdateUnitFrames()
	eq(ring:IsShown(), false, "frame shadow off")
	eq(HaploBoxPlayerFrame.nameText.shadowColor[4], 0, "name shadow off")
	eq(ab.hbTime.shadowColor[4], 0, "time shadow off")
	HB.db.ufShadow = true
	HB.Test.UpdateUnitFrames()
	eq(ring:IsShown(), true, "back on")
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
	start({ ufPlayerAuras = false }, { target = "Boar" })
	HB.SetOption("ufAuraSize", "32")
	HB.SetOption("ufPlayerAuras", true)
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
	local p = HaploBoxPlayerFrame.leader.point
	eq(p[2] == HaploBoxPlayerFrame and p[3], "TOPLEFT", "on the frame's outer corner above the portrait")
	local f, level = HaploBoxPlayerFrame, HaploBoxPlayerFrame.leader:GetParent():GetFrameLevel()
	eq(level > f.health:GetFrameLevel() and level > f.portrait.frame:GetFrameLevel(), true, "drawn above the bars and the portrait")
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

test("unit frames show first and last name; the first name when the game refuses, the whole name after combat", function()
	local function forever(u)   -- WoW Forever's NameUtil: first and last name
		local n, s = UnitName(u)
		if s then return n .. " " .. s end
		return n
	end
	NameUtil = { FormatUnitNameForDisplay = forever }
	start(nil, { target = "Haplina Darkheart" })
	local f = HaploBoxTargetFrame
	eq(f.nameText.text, "Haplina Darkheart", "first and last name")
	W.units.target = "Boar"
	fire("PLAYER_TARGET_CHANGED")
	eq(f.nameText.text, "Boar", "no last name: as before")
	W.combat = true
	W.units.target = "Haplina Darkheart"
	W.secrets = { ["Hidden Name"] = true }
	NameUtil.FormatUnitNameForDisplay = function() return "Hidden Name" end
	fire("PLAYER_TARGET_CHANGED")
	eq(f.nameText.text, "Hidden Name", "a hidden whole name reaches the text")
	W.secrets = { Haplina = true }
	NameUtil.FormatUnitNameForDisplay = function() error("attempt to concatenate a secret value") end
	fire("PLAYER_TARGET_CHANGED")
	eq(f.nameText.text, "Haplina", "refused: the first name as the game gives it")
	NameUtil.FormatUnitNameForDisplay = forever
	W.combat, W.secrets = false, nil
	fire("PLAYER_REGEN_ENABLED")
	eq(f.nameText.text, "Haplina Darkheart", "after combat, without targeting again")
	NameUtil = nil
	eq(HaploBoxPlayerFrame.nameText.text, W.me, "a client without NameUtil: UnitName")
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

-- the player's threat on the target: W.threat(unit, mob) answers as the game's call does
-- (nothing while the player is not on the mob's threat list); W.threatReads counts the calls
local function threatCalls()
	UnitDetailedThreatSituation = function(unit, mob)
		W.threatReads = (W.threatReads or 0) + 1
		if W.threat then return W.threat(unit, mob) end
	end
end

local function watches(event)
	for _, e in ipairs(registeredEvents()) do if e == event then return true end end
	return false
end

test("threat on the target frame: the scaled percent, empty off the threat list and with no target", function()
	threatCalls()
	W.threat = function(unit, mob) if unit == "player" and mob == "target" then return false, 1, 73.4, 80, 1200 end end
	start({ modules = { unitframes = true }, ufThreat = true }, { target = "Boar" })
	local t = HaploBoxTargetFrame.threatText
	eq(t.text, "T 73%", "the scaled percent, marked as threat")
	eq(t.point[2] == HaploBoxTargetFrame.power and t.point[1], "CENTER", "in the middle of the power bar")
	W.threat = function() return true, 3, 100, 100, 5000 end
	fire("UNIT_THREAT_LIST_UPDATE", "target")
	eq(t.text, "T 100%", "follows the threat list")
	W.threat = function() return false, 0, 0, 0, 0 end
	fire("UNIT_THREAT_SITUATION_UPDATE", "player")
	eq(t.text, "T 0%", "none yet, on the list: shown")
	W.threat = function() end
	fire("UNIT_THREAT_LIST_UPDATE", "target")
	eq(t.text, "", "off the threat list: empty")
	W.threat = function() return false, 1, 40 end
	fire("UNIT_THREAT_LIST_UPDATE", "target")
	eq(t.text, "T 40%", "back")
	W.units.target = nil
	W.threat = function() end
	fire("PLAYER_TARGET_CHANGED")
	eq(t.text, "", "no target: empty")
	UnitDetailedThreatSituation = nil
end)

test("a hidden threat value goes to the game's formatter as it is; a refusal empties the text", function()
	threatCalls()
	W.threat = function() return false, 1, 40 end
	start({ modules = { unitframes = true }, ufThreat = true }, { target = "Boar" })
	local t = HaploBoxTargetFrame.threatText
	eq(t.text, "T 40%", "readable first")
	local masked = W.secret()   -- raises on any compare, arithmetic or join
	local got
	t.SetFormattedText = function(self, _, v) got = v self.text = "T ??%" end
	W.threat = function() return masked, masked, masked, masked, masked end
	fire("UNIT_THREAT_LIST_UPDATE", "target")
	eq(rawequal(got, masked), true, "handed over untouched")
	eq(t.text, "T ??%", "what the game made of it")
	t.SetFormattedText = function() error("refused") end
	fire("UNIT_THREAT_LIST_UPDATE", "target")
	eq(t.text, "", "the formatter refused: no stale text")
	t.SetFormattedText = nil
	W.threat = function() return false, 1, 55 end
	fire("UNIT_THREAT_LIST_UPDATE", "target")
	eq(t.text, "T 55%", "readable again")
	UnitDetailedThreatSituation = function() error("no such call") end
	fire("UNIT_THREAT_LIST_UPDATE", "target")
	eq(t.text, "", "the read failed: no stale text")
	W.threat = function() return false, 1, "a lot" end
	threatCalls()
	fire("UNIT_THREAT_LIST_UPDATE", "target")
	eq(t.text, "", "an answer that is no number: empty")
	UnitDetailedThreatSituation = nil
end)

test("the threat text's switch: off registers and reads nothing; on later registers once; off again stops the reads", function()
	threatCalls()
	W.threat = function() return false, 1, 40 end
	start(nil, { target = "Boar" })
	eq(HB.db.ufThreat, false, "off by default")
	eq(watches("UNIT_THREAT_LIST_UPDATE"), false, "no threat event")
	eq(W.threatReads, nil, "no read")
	eq(HaploBoxTargetFrame.threatText.text or "", "", "no text")
	HB.SetOption("ufThreat", true)
	eq(watches("UNIT_THREAT_LIST_UPDATE"), true, "switched on: registered")
	eq(HaploBoxTargetFrame.threatText.text, "T 40%", "and shown at once")
	local calls = 0
	local set = HaploBoxTargetFrame.threatText.SetFormattedText
	HaploBoxTargetFrame.threatText.SetFormattedText = function(...) calls = calls + 1 return set(...) end
	HB.SetOption("ufTextShadow", false)
	HB.SetOption("ufThreat", true)
	calls = 0
	fire("UNIT_THREAT_LIST_UPDATE", "target")
	eq(calls, 1, "one handler, however often the frames are applied")
	HB.SetOption("ufThreat", false)
	eq(HaploBoxTargetFrame.threatText.text, "", "switched off: gone")
	local reads = W.threatReads
	fire("UNIT_THREAT_LIST_UPDATE", "target")
	fire("UNIT_HEALTH", "target")
	eq(W.threatReads, reads, "and no more reads")
	UnitDetailedThreatSituation = nil
end)
