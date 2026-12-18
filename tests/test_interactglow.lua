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
local function setup(db)
	party("Elya", "Nyra")
	login(db or {}, standardTeam("Haplo"))
end

local function plateFor(token, object)
	W.objects = W.objects or {}
	W.objects[token] = object
	W.plates = W.plates or {}
	W.plates[token] = CreateFrame("Frame")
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

-- one frame of the glow's animation after sec seconds
local function frame(sec)
	advance(sec)
	glow().frame.scripts.OnUpdate(glow().frame, sec)
end

-- n frames of a tenth of a second: the glow reads reach every 0.12 s, so every other frame
local function frames(n) for _ = 1, n do frame(0.1) end end

local function clear() W.objects, W.plates, W.softInteract, W.softSecret, W.secrets = nil, nil, nil, nil, nil end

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

test("the interact CVars are held as temporary values from login; the reach follows its setting; another's change is left alone", function()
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
	W.cvarTemp.SoftTargetInteractRange = "12"   -- someone else changes it meanwhile
	HB.SetOption("glowRange", 9)
	eq(cvar("SoftTargetInteractRange"), "12", "someone else's change left alone")
	fire("PLAYER_LOGOUT")
	eq(cvar("SoftTargetInteract") .. "," .. cvar("SoftTargetIconGameObject") .. "," .. cvar("nameplateGameObjectMaxDistance"), "2,0,40", "logout: the player's own back")
	eq(cvar("SoftTargetInteractRange"), "12", "someone else's change stays")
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
