-- Interface and camera: Edit Mode layout by name, red error text, tooltip anchor, camera.

local function start(db, opts)
	opts = opts or {}
	W.combat = opts.combat
	W.switched, W.errorsOn, W.cvarSet, W.shown = {}, true, {}, {}
	Enum.EditModePresetLayouts = { Modern = 0, Classic = 1 }
	W.layouts = opts.layouts or { activeLayout = 1, layouts = { { layoutName = "Team" }, { layoutName = "Solo" } } }
	C_EditMode = {
		GetLayouts = function() return W.layouts end,
		SetActiveLayout = function(i)
			table.insert(W.switched, i)
			W.layouts.activeLayout = i
		end,
	}
	UIErrorsFrame = {
		AddMessage = function(_, msg) table.insert(W.shown, msg) end,
		RegisterEvent = function(_, e) if e == "UI_ERROR_MESSAGE" then W.errorsOn = true end end,
		UnregisterEvent = function(_, e) if e == "UI_ERROR_MESSAGE" then W.errorsOn = false end end,
	}
	ERR_INV_FULL, ERR_QUEST_LOG_FULL = "Inventory is full.", "Your quest log is full."
	C_CVar.SetCVar = function(k, v) W.cvarSet[k] = v end
	C_CVar.GetCVarDefault = function(k)
		if k == "cameraDistanceMaxZoomFactor" then return "1.9" end
		if k == "Sound_EnableErrorSpeech" then return "1" end
	end
	GameTooltip = CreateFrame("GameTooltip", "GameTooltip")
	GameTooltip.SetOwner = function(self, owner, anchor) self.owner, self.anchor = owner, anchor end
	GameTooltip_SetDefaultAnchor = function(tip, parent) tip:SetOwner(parent, "ANCHOR_NONE") end
	db = db or {}
	if db.modules == nil then db.modules = { interface = true } end
	login(db, standardTeam("Haplo"))
end

test("interface: off by default, nothing touched, also when its settings change", function()
	start({ modules = {}, uiLayout = "Team" })
	fire("EDIT_MODE_LAYOUTS_UPDATED", W.layouts, false)
	HB.SetOption("uiLayout", "Solo")
	HB.SetOption("hideErrors", false)
	HB.SetOption("hideErrors", true)
	HB.SetOption("cameraFar", false)
	HB.SetOption("errorSpeech", false)
	eq(#W.switched, 0, "no layout switched")
	eq(W.errorsOn, true, "error text left")
	eq(next(W.cvarSet), nil, "no camera or voice change")
end)

test("interface: a profile switch with the same settings leaves the player's pick and the camera", function()
	start({ uiLayout = "Team" })
	fire("EDIT_MODE_LAYOUTS_UPDATED", W.layouts, false)
	W.layouts.activeLayout = 1   -- the player picks a preset in Edit Mode
	W.cvarSet = {}
	assert(HB.Profiles.New("B"), "a copy of the active profile")
	HB.Profiles.Pick("B")
	eq(table.concat(W.switched, ","), "3", "only the login switch")
	eq(next(W.cvarSet), nil, "no camera write")
end)

test("interface: a profile with another layout name switches to it", function()
	start({ uiLayout = "Team" })
	fire("EDIT_MODE_LAYOUTS_UPDATED", W.layouts, false)
	assert(HB.Profiles.New("B"), "a copy")
	HB.Profiles.Pick("B")
	HB.SetOption("uiLayout", "Solo")
	HB.Profiles.Pick(nil)
	eq(table.concat(W.switched, ","), "3,4,3", "Solo, then Team again with the first profile")
end)

test("interface: the named layout is switched on at login, counted after the presets", function()
	start({ uiLayout = " Solo " })
	fire("EDIT_MODE_LAYOUTS_UPDATED", W.layouts, false)
	eq(table.concat(W.switched, ","), "4", "two presets, then Solo is the second saved layout")
end)

test("interface: the layout already on, or no name, switches nothing", function()
	start({ uiLayout = "Team" }, { layouts = { activeLayout = 3, layouts = { { layoutName = "Team" } } } })
	fire("EDIT_MODE_LAYOUTS_UPDATED", W.layouts, false)
	eq(#W.switched, 0, "already active")
	HB.SetOption("uiLayout", "")
	eq(#W.switched, 0, "no name")
end)

test("interface: the player's own pick later stays; a new name switches again", function()
	start({ uiLayout = "Team" })
	fire("EDIT_MODE_LAYOUTS_UPDATED", W.layouts, false)
	eq(table.concat(W.switched, ","), "3", "at login")
	W.layouts.activeLayout = 1   -- the player picks a preset in Edit Mode
	fire("EDIT_MODE_LAYOUTS_UPDATED", W.layouts, false)
	eq(#W.switched, 1, "left alone")
	HB.SetOption("uiLayout", "Solo")
	eq(table.concat(W.switched, ","), "3,4", "the new name")
end)

test("interface: in combat the layout waits for the end of combat", function()
	start({ uiLayout = "Team" }, { combat = true })
	fire("EDIT_MODE_LAYOUTS_UPDATED", W.layouts, false)
	eq(#W.switched, 0, "not in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(table.concat(W.switched, ","), "3", "after combat")
end)

test("interface: a name this character does not have is said once and switches nothing", function()
	start({ uiLayout = "Raid" })
	local said = {}
	local orig = HB.print
	HB.print = function(m) table.insert(said, m) end
	fire("EDIT_MODE_LAYOUTS_UPDATED", W.layouts, false)
	fire("EDIT_MODE_LAYOUTS_UPDATED", W.layouts, false)
	HB.print = orig
	eq(#W.switched, 0, "nothing switched")
	eq(#said, 1, "said once")
	assert(said[1]:find("Raid", 1, true), "names it")
end)

test("interface: red error text hidden, the errors that matter still shown, back when switched off", function()
	start({})
	eq(W.errorsOn, false, "hidden by default with the part on")
	fire("UI_ERROR_MESSAGE", 50, "Not enough mana")
	fire("UI_ERROR_MESSAGE", 51, "Inventory is full.")
	W.secrets = { ["Your quest log is full."] = true }
	fire("UI_ERROR_MESSAGE", 52, "Your quest log is full.")
	eq(table.concat(W.shown, "|"), "Inventory is full.", "only the kept error, never a secret one")
	HB.SetOption("hideErrors", false)
	eq(W.errorsOn, true, "the game's again")
	fire("UI_ERROR_MESSAGE", 51, "Inventory is full.")
	eq(#W.shown, 1, "the game shows it itself")
end)

test("interface: tooltips at the mouse only when chosen, only the game tooltip", function()
	start({})
	local parent = CreateFrame("Frame")
	GameTooltip_SetDefaultAnchor(GameTooltip, parent)
	eq(GameTooltip.anchor, "ANCHOR_NONE", "the game's place by default")
	HB.SetOption("tipAnchor", "mouse")
	GameTooltip_SetDefaultAnchor(GameTooltip, parent)
	eq(GameTooltip.anchor, "ANCHOR_CURSOR", "at the mouse")
	eq(GameTooltip.owner, parent, "same owner")
	local other = CreateFrame("GameTooltip")
	other.SetOwner = function(self, _, a) self.anchor = a end
	GameTooltip_SetDefaultAnchor(other, parent)
	eq(other.anchor, "ANCHOR_NONE", "another tooltip left")
end)

test("interface: farthest camera on, the game's default back when switched off", function()
	start({})
	eq(W.cvarSet.cameraDistanceMaxZoomFactor, "2.6", "farthest")
	HB.SetOption("cameraFar", false)
	eq(W.cvarSet.cameraDistanceMaxZoomFactor, "1.9", "the game's default")
end)

test("interface: spoken errors silenced, the red text on its own switch, the game's default back when off", function()
	start({ hideErrors = false })
	eq(W.cvarSet.Sound_EnableErrorSpeech, "0", "silenced")
	eq(W.errorsOn, true, "the red text still shows")
	HB.SetOption("errorSpeech", false)
	eq(W.cvarSet.Sound_EnableErrorSpeech, "1", "the game's default")
end)

test("interface: spoken errors off at login leave the player's own setting", function()
	start({ errorSpeech = false })
	eq(W.cvarSet.Sound_EnableErrorSpeech, nil, "not touched")
end)

test("interface: camera off at login leaves the player's own distance", function()
	start({ cameraFar = false })
	eq(W.cvarSet.cameraDistanceMaxZoomFactor, nil, "not touched")
end)
