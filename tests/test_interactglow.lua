-- Interact glow: the soft-interact object glows on its plate by kind and state; the
-- interact CVars are held as temporary values.
local baseLogin = login
local function login(db, team)
	db = db or {}
	db.modules = db.modules or {}
	if db.modules.interactglow == nil then db.modules.interactglow = true end
	baseLogin(db, team)
end

local CURSOR = "Interface\\Cursor\\"
-- the game hides a plate's frame and sets its alpha back when it updates its centre icon
function CompactUnitFrame_UpdateCenterStatusIcon(f) f:SetAlpha(1) end
function GetCameraZoom() return W.cameraZoom end
function IsMounted() return false end
local function setup(db)
	W.skills = W.skills or { [182] = { rank = 1 }, [186] = { rank = 1 } }
	party("Elya", "Nyra")
	login(db or {}, standardTeam("Haplo"))
end

local function plateFor(token, object)
	W.objects = W.objects or {}
	W.objects[token] = object
	W.plates = W.plates or {}
	W.plates[token] = CreateFrame("Frame")
	W.plates[token].UnitFrame = CreateFrame("Frame")
	W.plates[token].UnitFrame.HasAnySecretAspect = function() return false end
	W.plates[token].HasAnySecretAspect = function() return false end
	fire("NAME_PLATE_UNIT_ADDED", token)
	return W.plates[token]
end

local function target(token)
	W.softInteract = token
	fire("PLAYER_SOFT_INTERACT_CHANGED")
end

local function glow() return HB.Test.InteractGlow() end
local function shown() local g = glow() return g.frame ~= nil and g.frame:IsShown() and g.anchor ~= nil end

-- one frame after sec seconds: the OnUpdate of every shown frame of the part
local function frame(sec)
	advance(sec)
	local g = glow()
	if g.frame:IsShown() then g.frame.scripts.OnUpdate(g.frame, sec) end
	if g.waiter:IsShown() then g.waiter.scripts.OnUpdate(g.waiter, sec) end
end

-- n frames of a tenth of a second: the glow reads reach every 0.12 s, so every other frame
local function frames(n) for _ = 1, n do frame(0.1) end end

local function clear()
	W.objects, W.plates, W.softInteract, W.softSecret, W.secrets, W.skills, W.channels = nil, nil, nil, nil, nil, nil, nil
end

-- a game object's GUID carries its object ID; W.objects[token].quest: the game ties it to a quest
local baseGUID = UnitGUID
function UnitGUID(u)
	local o = W.objects and W.objects[u]
	if o then return o.id and ("GameObject-0-1-2-3-" .. o.id .. "-0000ABCD") or nil end
	return baseGUID(u)
end
C_QuestLog.UnitIsRelatedToActiveQuest = function(u) local o = W.objects and W.objects[u] return o and o.quest end
-- the open loot: W.lootSlots = { { source = object ID, quest = a quest item } }; W.fishLoot
function GetNumLootItems() return #(W.lootSlots or {}) end
function GetLootSlotInfo(i) return 1, "item", 1, nil, 1, false, W.lootSlots[i].quest == true end
function GetLootSourceInfo(i) return "GameObject-0-1-2-3-" .. W.lootSlots[i].source .. "-" .. (W.lootSlots[i].spawn or "0000ABCD"), 1 end
function IsFishingLoot() return W.fishLoot == true end
-- W.lootSlots[i].quest = "secret": a quest flag that does not read
local baseLootSlot = GetLootSlotInfo
function GetLootSlotInfo(i)
	local q = W.lootSlots[i].quest
	if q == "secret" then
		local s = {}
		W.secrets = W.secrets or {}
		W.secrets[s] = true
		return 1, "item", 1, nil, 1, false, s
	end
	return baseLootSlot(i)
end

test("the object in front of the toon glows on its plate by its kind; kinds switch off; a creature, a lost plate or a secret answer gets none", function()
	setup()
	local ore = plateFor("nameplate1", { name = "Copper Vein", cursor = CURSOR .. "Mine" })
	plateFor("nameplate2", { name = "Peacebloom", cursor = CURSOR .. "GatherHerbs" })
	plateFor("nameplate3", { name = "Mailbox", cursor = CURSOR .. "Mail" })
	eq(shown(), false, "no soft target: none")
	target("nameplate1")
	eq(shown(), true, "the ore")
	eq(glow().kind, "ore", "as ore")
	eq(glow().frame.point[2], ore, "on its plate")
	target("nameplate2")
	eq(glow().kind .. "," .. tostring(glow().anchor == W.plates.nameplate2), "herb,true", "moved to the herb")
	target("nameplate3")
	eq(shown(), false, "a mailbox: other objects are off by default")
	HB.SetOption("glowOther", true)
	eq(glow().kind, "other", "switched on: a mailbox is another object")
	target("nameplate2")
	HB.SetOption("glowHerb", false)
	eq(shown(), false, "herbs switched off")
	HB.SetOption("glowHerb", true)
	eq(shown(), true, "back on")
	fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
	eq(shown(), false, "its plate went")
	W.units = W.units or {}
	W.units.nameplate4 = "Young Wolf"
	W.plates.nameplate4 = CreateFrame("Frame")
	fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
	target("nameplate4")
	eq(shown(), false, "a creature")
	target("nameplate1")
	eq(shown(), true, "the ore again")
	W.softSecret = {}
	W.secrets = { [W.softSecret] = true }
	fire("PLAYER_SOFT_INTERACT_CHANGED")
	eq(shown(), false, "a secret answer: none")
	W.softSecret, W.secrets = nil, nil
	ore.HasAnySecretAspect = function() return true end
	fire("PLAYER_SOFT_INTERACT_CHANGED")
	eq(shown(), false, "an unsafe plate: none")
	clear()
end)

test("the cursor read by its file ID, its Unable variant refused; a missing or zero ID is no cursor; the mining word is ore", function()
	W.fileIDs = { [CURSOR .. "Mine"] = 101, [CURSOR .. "UnableMine"] = 102, [CURSOR .. "GatherHerbs"] = 0, [CURSOR .. "Pickup"] = 0, [CURSOR .. "Pickup.blp"] = 104 }
	setup()
	local vein = { name = "Copper Vein", fileID = 101, inRange = true }
	plateFor("nameplate1", vein)
	target("nameplate1")
	eq(glow().kind, "ore", "by its file ID")
	frames(4)
	eq(glow().state, "ready", "usable")
	vein.fileID = 102
	frames(10)
	eq(glow().kind .. "," .. glow().state, "ore,locked", "Unable: refused")
	vein.fileID = 104
	frames(2)
	eq(glow().kind, "chest", "a file ID found with its extension, also when the plain path gave 0")
	HB.SetOption("glowOther", true)
	vein.fileID = 0
	frames(2)
	eq(glow().kind, "other", "a zero ID is no known cursor: another object")
	vein.fileID, vein.cursor = nil, "Interface\\Cursor\\UI-Cursor-Mining"
	frames(2)
	eq(glow().kind, "ore", "the mining word")
	vein.cursor = {}
	W.secrets = { [vein.cursor] = true }
	frames(2)
	eq(shown(), false, "a cursor it cannot read: none, other objects on or not")
	W.fileIDs = nil
	clear()
end)

test("the soft token's own plate is used when the game gives it", function()
	setup()
	W.objects = { softinteract = { name = "Tin Vein", cursor = CURSOR .. "Mine" } }
	W.plates = { softinteract = CreateFrame("Frame") }
	W.plates.softinteract.HasAnySecretAspect = function() return false end
	fire("PLAYER_SOFT_INTERACT_CHANGED")
	eq(glow().anchor, W.plates.softinteract, "on the soft token's plate")
	clear()
end)

test("dim out of reach, ready with a flash once in reach, grey while refused; a state shows once it held", function()
	setup()
	local herb = { name = "Peacebloom", cursor = CURSOR .. "GatherHerbs", inRange = false }
	plateFor("nameplate1", herb)
	target("nameplate1")
	eq(glow().state, "far", "out of reach")
	herb.inRange = true
	frames(2)
	eq(glow().state, "far", "not yet: it has to hold")
	frames(2)
	eq(glow().state, "ready", "in reach")
	eq(glow().flash > 0, true, "with a flash")
	herb.cursor = CURSOR .. "UnableGatherHerbs"
	frames(4)
	eq(glow().state, "ready", "refused: not before it held longer")
	frames(6)
	eq(glow().state, "locked", "refused")
	herb.inRange = false
	frames(4)
	eq(glow().state, "far", "a refused object out of reach is far")
	herb.cursor, herb.inRange = CURSOR .. "GatherHerbs", true
	frames(4)
	eq(glow().state, "ready", "ready again")
	herb.inRange = nil
	frames(4)
	eq(glow().state, "far", "the game does not say: far, never ready")
	clear()
end)

test("every effect draws, and a changed effect, size or height redraws the glow", function()
	setup()
	plateFor("nameplate1", { name = "Copper Vein", cursor = CURSOR .. "Mine", inRange = true })
	target("nameplate1")
	for _, effect in ipairs(HB.GlowEffects.EFFECT_ORDER) do
		HB.SetOption("glowEffect", effect)
		eq(shown(), true, effect .. ": shown")
		frames(30)
		eq(glow().effect, HB.GlowEffects.EFFECTS[effect], effect .. ": drawn")
	end
	eq(#HB.GlowEffects.EFFECT_ORDER, 15, "fifteen effects")
	HB.SetOption("glowHeight", -80)
	eq(glow().frame.point[5], -80, "the height")
	clear()
end)

test("the interact CVars are held as temporary values from login; the reach follows its setting; another's change is taken back", function()
	W.cvarSaved = { SoftTargetInteract = "2", SoftTargetIconGameObject = "0", nameplateGameObjectMaxDistance = "40", SoftTargetInteractRange = "10" }
	party("Elya", "Nyra")
	HaploBoxDB = nil
	HaploBoxDB, HaploBoxTeam = { modules = { interactglow = true }, profilesSeeded = true, layouts = { main = {} } }, standardTeam("Haplo")
	fire("ADDON_LOADED", "HaploBox")
	eq(W.cvarTemp == nil or W.cvarTemp.SoftTargetInteract == nil, true, "nothing before PLAYER_LOGIN")
	fire("PLAYER_LOGIN")
	local cvar = C_CVar.GetCVar
	eq(cvar("SoftTargetInteract") .. "," .. cvar("SoftTargetIconGameObject") .. "," .. cvar("SoftTargetInteractRange"), "3,1,15", "held at login")
	eq(cvar("nameplateGameObjectMaxDistance"), "60", "object plates out to 60 yards")
	eq(W.cvarSaved.SoftTargetInteract .. "," .. W.cvarSaved.SoftTargetInteractRange, "2,10", "the saved values untouched")
	HB.SetOption("glowRange", 8)
	eq(cvar("SoftTargetInteractRange"), "8", "the reach follows the setting")
	W.combat = true
	HB.SetOption("glowRange", 7)
	eq(cvar("SoftTargetInteractRange"), "8", "not written in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(cvar("SoftTargetInteractRange"), "7", "written once combat ends")
	W.cvarTemp.SoftTargetIconGameObject = "0"   -- someone else changes it meanwhile
	fire("CVAR_UPDATE", "SOFTTARGETICONGAMEOBJECT", "0")
	eq(cvar("SoftTargetIconGameObject"), "0", "not in the change's own handler")
	advance(1)
	eq(cvar("SoftTargetIconGameObject"), "1", "taken back on the next frame, the name in any case: the object's plate needs it")
	W.cvarTemp.SoftTargetInteractRange = "12"
	HB.SetOption("glowRange", 9)
	eq(cvar("SoftTargetInteractRange"), "9", "a reach someone else changed follows the setting again")
	fire("PLAYER_LOGOUT")
	eq(cvar("SoftTargetInteract") .. "," .. cvar("SoftTargetIconGameObject") .. "," .. cvar("nameplateGameObjectMaxDistance"), "2,0,40", "logout: the player's own back")
	W.cvarSaved, W.cvarTemp = nil, nil
end)

test("at logout a temporary value that lay under ours comes back", function()
	W.cvarSaved = { SoftTargetInteractOnlyInRange = "1" }
	W.cvarTemp = { SoftTargetInteractOnlyInRange = "1", SoftTargetInteractRangeIsHard = "1" }
	setup()
	fire("PLAYER_LOGIN")
	eq(C_CVar.GetCVar("SoftTargetInteractRangeIsHard"), "0", "ours over it")
	fire("PLAYER_LOGOUT")
	eq(C_CVar.GetCVar("SoftTargetInteractRangeIsHard"), "1", "the other temporary value back")
	eq(C_CVar.GetCVar("SoftTargetInteractOnlyInRange"), "1", "the same value as the saved one: back too")
	W.cvarSaved, W.cvarTemp = nil, nil
end)

test("a farther plate distance of the player's stays; the gamepad mode keeps its own CVars, the others are held", function()
	W.cvarSaved = { SoftTargetInteract = "0", nameplateGameObjectMaxDistance = "80", SoftTargetInteractOnlyInRange = "1" }
	W.gamepad = true
	W.cvarTemp = { SoftTargetInteract = "1" }
	setup()
	fire("PLAYER_LOGIN")
	local cvar = C_CVar.GetCVar
	eq(cvar("nameplateGameObjectMaxDistance"), "80", "the player's farther distance")
	eq(cvar("SoftTargetInteract"), "1", "the gamepad mode's own")
	eq(cvar("SoftTargetInteractOnlyInRange"), "0", "one it does not keep: ours")
	-- back to the keyboard: the game removes its temporary values, ours come on the next frame
	W.gamepad = nil
	W.cvarTemp.SoftTargetInteract = nil
	fire("INPUT_DEVICE_INTERFACE_TRANSITION", 0, 1)
	advance(1)
	eq(cvar("SoftTargetInteract"), "3", "held again")
	eq(cvar("SoftTargetInteractOnlyInRange"), "0", "still ours")
	W.cvarSaved, W.cvarTemp = nil, nil
end)

test("a quest object: the game ties it to a quest, or an unfinished objective needs its object ID or name", function()
	local CAMP, CRATE = 34, 500
	W.quests = { { title = "The Camp", id = CAMP } }
	questieDB({ [CAMP] = 8 }, nil, { [CAMP] = { objectives = { nil, { { CRATE } } }, finishedBy = { {} } } },
		{ Object = { [CRATE] = { name = "Supply Crate", spawns = {} } } })
	local crate = { text = "Supply Crate: 0/1", type = "object", finished = false }
	local restore = C_QuestLog.GetQuestObjectives
	C_QuestLog.GetQuestObjectives = function(id) if id == CAMP then return { crate } end return {} end
	setup()
	advance(1)
	plateFor("nameplate1", { name = "Scroll", cursor = CURSOR .. "Interact", quest = true })
	target("nameplate1")
	eq(glow().kind, "quest", "the game says so")
	plateFor("nameplate2", { name = "Supply Crate", id = CRATE, cursor = CURSOR .. "Interact" })
	target("nameplate2")
	eq(glow().kind, "quest", "an unfinished objective's object")
	plateFor("nameplate3", { name = "Supply Crate", id = 777, cursor = CURSOR .. "Interact" })
	target("nameplate3")
	eq(glow().kind, "quest", "by its name")
	crate.finished = true
	fire("QUEST_LOG_UPDATE")
	advance(1)
	target("nameplate2")
	eq(shown(), false, "the objective done: another object, off by default")
	HB.SetOption("glowQuest", false)
	target("nameplate1")
	eq(shown(), false, "quest objects switched off")
	C_QuestLog.GetQuestObjectives = restore
	LibQuestieDB, W.quests = nil, nil
	clear()
end)

test("a chest by its name, or by having been looted; not from quest-only loot, fishing loot or long after", function()
	setup()
	plateFor("nameplate1", { name = "Battered Chest", id = 801, cursor = CURSOR .. "Interact" })
	target("nameplate1")
	eq(glow().kind, "chest", "by its name")
	local barrel = plateFor("nameplate2", { name = "Barrel of Milk", id = 900, cursor = CURSOR .. "Interact" })
	target("nameplate2")
	eq(shown(), false, "a barrel: nothing says it is a container yet")
	W.lootSlots = { { source = 900, quest = true } }
	fire("LOOT_READY")
	eq(shown(), false, "quest-only loot teaches nothing")
	W.lootSlots = { { source = 900, quest = "secret" }, { source = 900 } }
	fire("LOOT_READY")
	target("nameplate2")
	eq(shown(), false, "a quest flag that does not read decides nothing")
	W.lootSlots = { { source = 901 } }
	fire("LOOT_READY")
	target("nameplate2")
	eq(shown(), false, "loot from another object teaches nothing")
	W.lootSlots = { { source = 900, spawn = "0000FFFF" } }
	fire("LOOT_READY")
	target("nameplate2")
	eq(shown(), false, "loot from another object of the same kind teaches nothing")
	W.lootSlots = { { source = 900, quest = true } }
	W.fishLoot = true
	W.lootSlots = { { source = 900 } }
	fire("LOOT_READY")
	W.fishLoot = nil
	target("nameplate2")
	eq(shown(), false, "fishing loot teaches nothing")
	fire("LOOT_READY")
	target("nameplate2")
	eq(glow().kind, "chest", "looted: a container from now on")
	eq(HaploBoxDB.glowContainers[900], true, "kept for every character")
	plateFor("nameplate3", { name = "Keg", id = 901, cursor = CURSOR .. "Interact" })
	target("nameplate3")
	advance(11)
	W.lootSlots = { { source = 901 } }
	fire("LOOT_READY")
	target("nameplate3")
	eq(shown(), false, "loot opened long after picking it teaches nothing")
	W.lootSlots = nil
	eq(barrel ~= nil, true, "the barrel's plate")
	clear()
end)

test("the bobber: its object ID while this character fishes; switched off with its kind", function()
	setup()
	plateFor("nameplate1", { name = "Fishing Bobber", id = 35591, cursor = CURSOR .. "Interact" })
	target("nameplate1")
	eq(shown(), false, "not fishing: someone else's, another object, off")
	W.channels = { player = { "Fishing", 0, 0, icon = 136245 } }
	target("nameplate1")
	eq(glow().kind, "bobber", "fishing: mine")
	plateFor("nameplate2", { name = "Bobber", cursor = CURSOR .. "Interact" })
	target("nameplate2")
	eq(shown(), false, "no object ID while fishing: not taken for the bobber")
	plateFor("nameplate3", { name = "Bobber", cursor = CURSOR .. "Fishing" })
	target("nameplate3")
	eq(glow().kind, "bobber", "the Fishing cursor while fishing")
	W.channels = nil
	target("nameplate3")
	eq(shown(), false, "the Fishing cursor, not fishing: not mine")
	W.channels = { player = { "Fishing", 0, 0, icon = 136245 } }
	target("nameplate1")
	HB.SetOption("glowBobber", false)
	eq(shown(), false, "switched off")
	clear()
end)

test("herbs and ore this character cannot gather are skipped, unless that is switched off; not before the skills are known", function()
	W.skills = { [186] = { rank = 75 } }
	setup()
	plateFor("nameplate1", { name = "Peacebloom", cursor = CURSOR .. "GatherHerbs" })
	plateFor("nameplate2", { name = "Copper Vein", cursor = CURSOR .. "Mine" })
	target("nameplate1")
	eq(shown(), false, "no Herbalism: skipped")
	target("nameplate2")
	eq(glow().kind, "ore", "Mining: shown")
	target("nameplate1")
	HB.SetOption("glowSkipUntrained", false)
	eq(glow().kind, "herb", "switched off: shown")
	HB.SetOption("glowSkipUntrained", true)
	eq(shown(), false, "skipped again")
	C_SkillInfo.GetNumSkillLines = function() return 0 end
	fire("PLAYER_SOFT_INTERACT_CHANGED")
	eq(glow().kind, "herb", "skills not listed yet: not skipped")
	C_SkillInfo.GetNumSkillLines = nil
	clear()
end)

test("each kind may have its own effect; the rest follow the main one", function()
	setup()
	plateFor("nameplate1", { name = "Copper Vein", cursor = CURSOR .. "Mine", inRange = true })
	plateFor("nameplate2", { name = "Peacebloom", cursor = CURSOR .. "GatherHerbs", inRange = true })
	HB.SetOption("glowEffectOre", "beam")
	target("nameplate1")
	frames(2)
	eq(glow().effect, HB.GlowEffects.EFFECTS.beam, "ore: its own")
	target("nameplate2")
	frames(2)
	eq(glow().effect, HB.GlowEffects.EFFECTS.aura, "herbs: the main one")
	HB.SetOption("glowEffect", "storm")
	frames(2)
	eq(glow().effect, HB.GlowEffects.EFFECTS.storm, "the main one changed")
	clear()
end)

test("our name and icon replace the game's on the glowing plate; the game's come back when it leaves or the setting is off", function()
	setup()
	local plate = plateFor("nameplate1", { name = "Copper Vein", cursor = CURSOR .. "Mine", inRange = true })
	target("nameplate1")
	local _, label = HB.Test.InteractGlow()
	eq(label:IsShown() and label.name.text, "Copper Vein", "our name")
	eq(label.icon.texture, CURSOR .. "Mine", "its interact icon")
	eq(plate.UnitFrame.alpha, 0, "the game's hidden")
	CompactUnitFrame_UpdateCenterStatusIcon(plate.UnitFrame)
	eq(plate.UnitFrame.alpha, 0, "hidden again after the game's icon update")
	frames(4)
	eq(label.name.textColor ~= nil, true, "tinted by kind")
	HB.SetOption("glowLabel", false)
	eq(label:IsShown(), false, "setting off: ours hidden")
	eq(plate.UnitFrame.alpha, 1, "the game's back")
	HB.SetOption("glowLabel", true)
	eq(plate.UnitFrame.alpha, 0, "on again")
	fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
	eq(plate.UnitFrame.alpha, 1, "the glow left: the game's back")
	clear()
end)

test("the plate's own alpha comes back as it was; one someone else changed meanwhile is left alone", function()
	setup()
	local plate = plateFor("nameplate1", { name = "Copper Vein", cursor = CURSOR .. "Mine", inRange = true })
	plate.UnitFrame:SetAlpha(0.4)
	target("nameplate1")
	eq(plate.UnitFrame.alpha, 0, "hidden")
	target(nil)
	eq(plate.UnitFrame.alpha, 0.4, "its own alpha back")
	target("nameplate1")
	plate.UnitFrame:SetAlpha(0.7)
	target(nil)
	eq(plate.UnitFrame.alpha, 0.7, "changed by someone else: left")
	local hidden = plateFor("nameplate2", { name = "Tin Vein", cursor = CURSOR .. "Mine", inRange = true })
	hidden.UnitFrame:SetAlpha(0)
	target("nameplate2")
	target(nil)
	eq(hidden.UnitFrame.alpha, 0, "already hidden by someone else: not shown by us")
	local guarded = plateFor("nameplate3", { name = "Iron Deposit", cursor = CURSOR .. "Mine", inRange = true })
	guarded.UnitFrame.IsForbidden = function() return true end
	target("nameplate3")
	eq(guarded.UnitFrame.alpha, nil, "forbidden: untouched")
	local unreadable = plateFor("nameplate4", { name = "Gold Vein", cursor = CURSOR .. "Mine", inRange = true })
	unreadable.UnitFrame.GetAlpha = function() return nil end
	target("nameplate4")
	eq(unreadable.UnitFrame.alpha, nil, "its alpha unreadable: untouched")
	clear()
end)

test("a shown glow whose object becomes refused goes, with the game's name back, and comes again when usable", function()
	setup()
	local vein = { name = "Copper Vein", cursor = CURSOR .. "Mine", inRange = true }
	local plate = plateFor("nameplate1", vein)
	HB.SetOption("glowHideLocked", true)
	target("nameplate1")
	frames(10)
	eq(shown(), true, "shown")
	eq(plate.UnitFrame.alpha, 0, "the game's hidden")
	vein.cursor = CURSOR .. "UnableMine"
	frames(12)
	eq(shown(), false, "refused: gone")
	eq(plate.UnitFrame.alpha, 1, "the game's back")
	vein.cursor = CURSOR .. "Mine"
	frames(3)
	eq(shown(), true, "usable again: back without an event")
	clear()
end)

test("a fade still playing stops when combat hides the glow", function()
	setup()
	plateFor("nameplate1", { name = "Copper Vein", cursor = CURSOR .. "Mine", inRange = true })
	target("nameplate1")
	glow().frame.cx, glow().frame.cy = 400, 300
	frames(10)
	target(nil)
	local _, _, ghost = HB.Test.InteractGlow()
	eq(ghost:IsShown(), true, "fading")
	HB.SetOption("glowHideCombat", true)
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	eq(ghost:IsShown(), false, "combat: stopped")
	W.combat = false
	clear()
end)

test("with neither a name nor an icon to show, the game's own stays", function()
	setup()
	local plate = plateFor("nameplate1", { cursor = CURSOR .. "Mine", inRange = true })
	local baseSet = SetUnitCursorTexture
	SetUnitCursorTexture = function(t, ...)
		local _, label = HB.Test.InteractGlow()
		if label and t == label.icon then return false end
		return baseSet(t, ...)
	end
	target("nameplate1")
	SetUnitCursorTexture = baseSet
	eq(shown(), true, "it glows")
	eq(plate.UnitFrame.alpha, nil, "the game's own name and icon stay")
	clear()
end)

test("the glow fades out where it was when its object goes; not one that had barely appeared", function()
	setup()
	plateFor("nameplate1", { name = "Copper Vein", cursor = CURSOR .. "Mine", inRange = true })
	target("nameplate1")
	glow().frame.cx, glow().frame.cy = 400, 300
	frames(1)
	target(nil)
	local _, _, ghost = HB.Test.InteractGlow()
	eq(ghost == nil or not ghost:IsShown(), true, "barely appeared: no fade")
	target("nameplate1")
	frames(10)
	target(nil)
	_, _, ghost = HB.Test.InteractGlow()
	eq(ghost:IsShown(), true, "fading")
	eq(ghost.point[4] .. "," .. ghost.point[5], "400,300", "where it was")
	ghost.scripts.OnUpdate(ghost, 0.5)
	eq(ghost:IsShown(), false, "gone")
	clear()
end)

test("behind the character: a mask on every layer while a glow shows and the switch is on; none in first person or without masks", function()
	setup()
	plateFor("nameplate1", { name = "Copper Vein", cursor = CURSOR .. "Mine", inRange = true })
	W.cameraZoom = 10
	local uiHeight = UIParent.height
	UIParent.height = 768
	target("nameplate1")
	local g, _, _, sil = HB.Test.InteractGlow()
	local function masked()
		local n, all = 0, true
		for _, t in ipairs(g.layers) do
			if t.masks and t.masks[sil.mask] then n = n + 1 else all = false end
		end
		return n > 0 and all
	end
	eq(masked(), true, "every layer masked")
	eq(sil.owner:IsShown(), true, "measured")
	sil.owner.scripts.OnUpdate(sil.owner, 0.1)
	eq(sil.mask.width > 1, true, "a body-sized cut")
	HB.SetOption("glowEffectOre", "beam")
	frames(2)
	eq(masked(), true, "a newly built effect: masked too")
	W.cameraZoom = 1
	sil.owner.scripts.OnUpdate(sil.owner, 0.1)
	eq(sil.mask.width < 1, true, "first person: no cut")
	HB.SetOption("glowSilhouette", false)
	eq(masked() or sil.owner:IsShown(), false, "switch off: removed")
	HB.SetOption("glowSilhouette", true)
	target(nil)
	eq(sil.owner:IsShown(), false, "no glow: not measured")
	W.cameraZoom, UIParent.height = nil, uiHeight
	clear()
end)

test("a client without masks still glows, uncut", function()
	setup()
	W.noMasks = true
	plateFor("nameplate1", { name = "Copper Vein", cursor = CURSOR .. "Mine", inRange = true })
	target("nameplate1")
	local _, _, _, sil = HB.Test.InteractGlow()
	eq(shown(), true, "shown")
	eq(sil.failed, true, "no mask")
	eq(sil.applied ~= true, true, "none applied")
	W.noMasks = nil
	clear()
end)

test("each kind's own colour, size, brightness and height on top of the main ones", function()
	setup()
	plateFor("nameplate1", { name = "Copper Vein", cursor = CURSOR .. "Mine", inRange = true })
	HB.SetOption("glowColorOre", "#ff0000")
	HB.SetOption("glowSizeOre", 50)
	HB.SetOption("glowBrightnessOre", 200)
	HB.SetOption("glowHeightOre", 20)
	target("nameplate1")
	frames(10)
	local g = glow()
	eq(g.frame.point[5], -25, "height: -45 + 20")
	local red = false
	for _, t in ipairs(g.effect.layers) do
		if t.vertex and t.vertex[1] > 0.9 and t.vertex[3] < 0.1 then red = true end
	end
	eq(red, true, "red")
	HB.SetOption("glowColorOre", "not a colour")
	frames(4)
	red = false
	for _, t in ipairs(glow().effect.layers) do
		if t.vertex and t.vertex[1] > 0.9 and t.vertex[3] < 0.1 then red = true end
	end
	eq(red, false, "a bad colour: the standard one")
	clear()
end)

test("a newly lit object chimes once, not again soon; the sound is off by default", function()
	setup()
	plateFor("nameplate1", { name = "Copper Vein", id = 1731, cursor = CURSOR .. "Mine" })
	plateFor("nameplate2", { name = "Tin Vein", id = 1732, cursor = CURSOR .. "Mine" })
	plateFor("nameplate3", { name = "Silver Vein", id = 1733, cursor = CURSOR .. "Mine" })
	W.sounds = {}
	target("nameplate1")
	eq(#W.sounds, 0, "off by default")
	HB.db.sounds.interactGlow = "file:1"
	target("nameplate2")
	eq(#W.sounds, 1, "chimes")
	advance(1)
	target("nameplate3")
	eq(#W.sounds, 2, "another object chimes")
	advance(1)
	target("nameplate2")
	eq(#W.sounds, 2, "the same again soon: not")
	advance(31)
	target("nameplate1")
	eq(#W.sounds, 3, "after a while: again")
	HB.db.sounds.interactGlow = false
	clear()
end)

test("no glow in combat, in instances, on a refused object or a named one, each when switched on", function()
	setup()
	local vein = { name = "Copper Vein", cursor = CURSOR .. "UnableMine", inRange = true }
	plateFor("nameplate1", vein)
	target("nameplate1")
	eq(glow().state, "locked", "refused: grey")
	HB.SetOption("glowHideLocked", true)
	eq(shown(), false, "refused: hidden")
	local _, _, ghost = HB.Test.InteractGlow()
	eq(ghost == nil or not ghost:IsShown(), true, "hidden by a setting: no fade")
	vein.cursor = CURSOR .. "Mine"
	frames(3)
	eq(shown(), true, "usable again, no event: shown on its own")
	HB.SetOption("glowHideCombat", true)
	frames(10)
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	eq(shown(), false, "combat")
	_, _, ghost = HB.Test.InteractGlow()
	eq(ghost == nil or not ghost:IsShown(), true, "hidden in combat: no fade")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(shown(), true, "after combat")
	HB.SetOption("glowHideInstance", true)
	W.instance = true
	fire("PLAYER_ENTERING_WORLD")
	eq(shown(), false, "instance")
	W.instance = nil
	fire("PLAYER_ENTERING_WORLD")
	HB.SetOption("glowIgnore", "Tin Vein, copper vein ")
	eq(shown(), false, "a name never to glow, any case")
	HB.SetOption("glowIgnore", "Tin Vein")
	eq(shown(), true, "not named")
	clear()
end)
