-- The model viewer kit: the player as the character sheet's scene, another unit as the
-- inspect window's model; turning, zoom and reset; nothing is equipped from it.

local function kit()
	login({}, standardTeam("Haplo"))
	W.scenes = {}
	ModelSceneUtil = { SetUpCharacterSheetScene = function(s) W.scenes[#W.scenes + 1] = s s.sceneSet = (s.sceneSet or 0) + 1 end }
	W.equipped = 0
	AutoEquipCursorItem = function() W.equipped = W.equipped + 1 end
	EquipCursorItem = AutoEquipCursorItem
	local parent = CreateFrame("Frame", nil, UIParent)
	parent:SetSize(300, 400)
	local m = HB.Kit.Model(parent)
	m:SetSize(300, 400)
	return m
end

test("model kit: the player is drawn through the character sheet's scene", function()
	local m = kit()
	eq(m:SetUnit("player"), true, "took the player")
	eq(m:IsShown(), true, "shown")
	eq(#W.scenes, 1, "the game's character sheet setup ran once")
	eq(m.active, m.scene, "the scene is the one shown")
	eq(m.model == nil or m.model == false or not m.model:IsShown(), true, "no unit model for the player")
end)

test("model kit: another unit is drawn as the game's inspect window draws it", function()
	party("Elya", "Nyra")
	local m = kit()
	eq(m:SetUnit("party1"), true, "took party1")
	eq(m.active, m.model, "the unit model is shown")
	eq(m.model.unit, "party1", "with that unit")
	eq(#W.scenes, 0, "no character sheet scene for another unit")
	eq(m.scene == nil or m.scene == false or not m.scene:IsShown(), true, "the scene stays hidden")
end)

test("model kit: a missing or refused unit shows nothing and answers false", function()
	party("Elya", "Nyra")
	local m = kit()
	eq(m:SetUnit("party4"), false, "no such unit")
	eq(m:IsShown(), false, "hidden")
	W.hiddenIdentity = { party1 = true }
	eq(m:SetUnit("party1"), false, "the game refused the unit")
	eq(m:IsShown(), false, "still hidden")
	W.hiddenIdentity = { party1 = "error" }
	eq(m:SetUnit("party1"), false, "an error from the game is a refusal too")
	W.hiddenIdentity = nil
end)

test("model kit: arrows and dragging turn a unit model, the wheel zooms, Reset puts both back", function()
	party("Elya", "Nyra")
	local m = kit()
	m:SetUnit("party1")
	m.right.scripts.OnMouseDown(m.right)
	m.scripts.OnUpdate(m, 0.5)
	m.right.scripts.OnMouseUp(m.right)
	eq(m.facing > 0, true, "the right arrow turned it")
	local after = m.facing
	m.scripts.OnUpdate(m, 0.5)
	eq(m.facing, after, "released: no more turning")
	m.model.scripts.OnMouseWheel(m.model, 1)
	eq(m.model.zoom, 0.1, "the wheel zooms in")
	W.cursorX = 100
	m.model.scripts.OnMouseDown(m.model, "LeftButton")
	W.cursorX = 300
	m.scripts.OnUpdate(m, 0.1)
	eq(m.facing ~= after, true, "dragging turns it")
	m.reset.scripts.OnClick(m.reset)
	eq(m.facing, 0, "reset: facing back")
	eq(m.model.zoom, 0, "reset: zoom back")
	W.cursorX = nil
end)

test("model kit: the player's arrows turn the scene's camera; Reset sets the scene up again", function()
	local m = kit()
	m:SetUnit("player")
	m.left.scripts.OnMouseDown(m.left)
	eq(m.scene.yaw, "left", "the left arrow turns the camera")
	m.left.scripts.OnMouseUp(m.left)
	eq(m.scene.yaw, nil, "released: it stops")
	m.reset.scripts.OnClick(m.reset)
	eq(#W.scenes, 2, "the scene set up again")
end)

test("model kit: hiding or resetting while turning leaves the model still until new input", function()
	party("Elya", "Nyra")
	local m = kit()
	m:SetUnit("player")
	m.right.scripts.OnMouseDown(m.right)
	m:Hide()
	m.scripts.OnHide(m)
	eq(m.scene.yaw, nil, "hidden mid-turn: the camera stops")
	m:SetUnit("player")
	eq(m.scene.yaw, nil, "shown again: still")
	m:SetUnit("party1")
	m.right.scripts.OnMouseDown(m.right)
	W.cursorX = 100
	m.model.scripts.OnMouseDown(m.model, "LeftButton")
	m.reset.scripts.OnClick(m.reset)
	W.cursorX = 300
	m.scripts.OnUpdate(m, 0.5)
	eq(m.facing, 0, "reset mid-turn and mid-drag: no turn after it")
	m.right.scripts.OnMouseDown(m.right)
	m.model.scripts.OnMouseDown(m.model, "LeftButton")
	m:SetUnit("player")
	m:SetUnit("party1")
	m.scripts.OnUpdate(m, 0.5)
	eq(m.facing, 0, "switching models mid-turn: no turn after it")
	W.cursorX = nil
end)

test("model kit: a failed character sheet setup is a refusal, and a retry can succeed", function()
	party("Elya", "Nyra")
	local m = kit()
	eq(m:SetUnit("party1"), true, "another unit shown first")
	local setup = ModelSceneUtil.SetUpCharacterSheetScene
	ModelSceneUtil.SetUpCharacterSheetScene = function() error("refused") end
	eq(m:SetUnit("player"), false, "the setup failed: refused")
	eq(m:IsShown(), false, "hidden")
	eq(m.active, nil, "nothing active")
	ModelSceneUtil.SetUpCharacterSheetScene = setup
	eq(m:SetUnit("player"), true, "the retry draws it")
	eq(m.active, m.scene, "the scene is shown")
	eq(m.model:IsShown(), false, "the other unit's model is hidden")
end)

test("model kit: a model change of its unit redraws it; another unit's does not", function()
	party("Elya", "Nyra")
	local m = kit()
	m:SetUnit("player")
	fire("UNIT_MODEL_CHANGED", "player")
	eq(#W.scenes, 2, "its unit: redrawn")
	fire("UNIT_MODEL_CHANGED", "party1")
	eq(#W.scenes, 2, "another unit: left as it is")
end)

test("model kit: clicks and drops never equip the item on the cursor", function()
	party("Elya", "Nyra")
	W.cursorItem = true
	for _, u in ipairs({ "player", "party1" }) do
		local m = kit()
		m:SetUnit(u)
		local f = m.active
		for _, s in ipairs({ "OnMouseUp", "OnReceiveDrag", "OnMouseDown" }) do
			local fn = f.scripts and f.scripts[s]
			if fn then fn(f, "LeftButton") end
		end
		eq(W.equipped, 0, u .. ": nothing equipped")
	end
	W.cursorItem = nil
end)

test("model kit: a caller's onDrop gets drops and left clicks on either model; none without it", function()
	party("Elya", "Nyra")
	local m = kit()
	local parent = CreateFrame("Frame", nil, UIParent)
	local drops = 0
	local d = HB.Kit.Model(parent, { onDrop = function() drops = drops + 1 end })
	d:SetUnit("player")
	d.scene.scripts.OnReceiveDrag(d.scene)
	for _, fn in ipairs(d.scene.hooks.OnMouseUp) do fn(d.scene, "LeftButton") fn(d.scene, "RightButton") end
	eq(drops, 2, "the scene: a drop and a left click")
	d:SetUnit("party1")
	d.model.scripts.OnReceiveDrag(d.model)
	d.model.scripts.OnMouseUp(d.model, "LeftButton")
	eq(drops, 4, "the unit model too")
	m:SetUnit("player")
	eq((m.scene.scripts or {}).OnReceiveDrag, nil, "without onDrop: no drop handler")
	eq(m.scene.hooks and m.scene.hooks.OnMouseUp, nil, "and no click hook")
end)
