-- The game's own interface settings, the same on every character: one Edit Mode layout
-- by name, the red error text hidden (a few errors that matter still shown), the
-- spoken errors silenced, tooltips at the mouse and the farthest camera. Each has its
-- own switch.
-- The layout is switched only with the game's C function, out of combat, once per
-- login and when its name changes, so a layout picked in Edit Mode afterwards stays.
local HB = HaploBox

local M = HB.NewModule("interface", {
	title = "Interface and camera",
	help = "The game's own settings the same on every toon: Edit Mode layout, error text and voice, tooltips, camera.",
	default = false,
	defaults = { uiLayout = "", hideErrors = true, errorSpeech = true, tipAnchor = "game", cameraFar = true },
	options = {
		system = {
			{ "uiLayout", "text", "Edit Mode layout to use (its name)",
				help = "Switched on at login and when you change this name. Empty: each character keeps its own. The layout must exist on the character (an account layout on its account)." },
			{ "hideErrors", "toggle", "Hide the game's red error text",
				help = "\"Not enough mana\", \"Out of range\" and the like. Inventory full and quest log full still show." },
			{ "errorSpeech", "toggle", "Silence spoken errors",
				help = "Your character no longer says \"Not enough mana\", \"I can't see my target\" and the like. Off: the game's default back." },
			{ "tipAnchor", "cycle", "Tooltips", choices = { "game", "mouse" },
				text = { game = "at the game's place", mouse = "at the mouse" },
				help = "Where the game puts a tooltip that has no place of its own (people, objects, most frames)." },
			{ "cameraFar", "toggle", "Farthest camera distance", help = "Off: the game's default distance." },
		},
	},
})

local CAMERA = "cameraDistanceMaxZoomFactor"
local CAMERA_FAR = "2.6"
local SPEECH = "Sound_EnableErrorSpeech"
-- errors still shown with the red text hidden
local KEEP = { "ERR_INV_FULL", "ERR_QUEST_LOG_FULL" }

-- ---------------------------------------------------------------- Edit Mode layout
local function presetCount()
	local n = 0
	for _ in pairs(Enum and Enum.EditModePresetLayouts or {}) do n = n + 1 end
	return n
end

-- The game's list is the presets followed by the saved layouts; its active index counts
-- the presets too.
local function applyLayout()
	local want = HB.Str(HB.Trim(tostring(HB.db.uiLayout or "")))
	if not want or not (C_EditMode and C_EditMode.GetLayouts) then return end
	if InCombatLockdown() then HB.AfterCombat("interfaceLayout", applyLayout) return end
	local ok, info = pcall(C_EditMode.GetLayouts)
	if not ok or type(info) ~= "table" or type(info.layouts) ~= "table" then return end
	for i, layout in ipairs(info.layouts) do
		if layout.layoutName == want then
			local index = presetCount() + i
			if info.activeLayout ~= index then C_EditMode.SetActiveLayout(index) end
			return
		end
	end
	HB.print("no Edit Mode layout named \"" .. want .. "\" on this character")
end

-- ---------------------------------------------------------------- error text
local errorsHidden = false
-- blizzard: ui-errors
local function applyErrors()
	local want = HB.db.hideErrors == true
	if want == errorsHidden or not UIErrorsFrame then return end
	errorsHidden = want
	if want then UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE") else UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE") end
end

-- blizzard: ui-errors
local function onError(_, msg)
	if not errorsHidden or HB.secret(msg) or type(msg) ~= "string" then return end
	for _, key in ipairs(KEEP) do
		if _G[key] == msg then
			UIErrorsFrame:AddMessage(msg, 1, 0.1, 0.1)
			return
		end
	end
end

-- ---------------------------------------------------------------- tooltip and camera
local function onDefaultAnchor(tip, parent)
	if HB.db.tipAnchor == "mouse" and tip == GameTooltip then tip:SetOwner(parent, "ANCHOR_CURSOR") end
end

-- the far distance while on; switched off, the game's default once
local function applyCamera(changed)
	HB.HoldCVar(CAMERA, HB.db.cameraFar and CAMERA_FAR or nil, changed)
end

-- the voice silenced while on; switched off, the game's default once
local function applySpeech(changed)
	HB.HoldCVar(SPEECH, HB.db.errorSpeech and "0" or nil, changed)
end

local function update(key)
	if key == "uiLayout" then applyLayout()
	elseif key == "hideErrors" then applyErrors()
	elseif key == "errorSpeech" then applySpeech(true)
	elseif key == "cameraFar" then applyCamera(true) end
end

function M:OnEnable()
	self:RegisterCallback("SettingChanged", function(key)
		if key == "uiLayout" or key == "hideErrors" or key == "errorSpeech" or key == "cameraFar" then update(key) end
	end)
	-- the layouts arrive with their first update at login; later updates (the
	-- player's own switch among them) are left alone
	local layoutsSeen = false
	self:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED", function()
		if layoutsSeen then return end
		layoutsSeen = true
		applyLayout()
	end)
	self:RegisterEvent("UI_ERROR_MESSAGE", onError)
	if GameTooltip_SetDefaultAnchor then hooksecurefunc("GameTooltip_SetDefaultAnchor", onDefaultAnchor) end  -- blizzard: tooltip-anchor
	-- a setting changed, also by a profile switch
	applyErrors()
	applySpeech(false)
	applyCamera(false)
end
