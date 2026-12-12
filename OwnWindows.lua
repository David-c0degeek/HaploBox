-- Own windows: HaploBox's own windows in place of the game's, each on its own switch (off in
-- code). A window file registers its window with HB.OwnWindows.Register(def):
--   def = { id, setting (its switch), frame (the game frame's name), addon (the game's
--           load-on-demand addon), loaded = fn() is it loaded, load = fn() loads it with the
--           game's loader and answers whether it is there, open = fn() the game's own opener, title, name (frame name
--           part), posKey, size = { w, h }, build = fn(win), refresh = fn(win) on each show }
-- The game's window is taken over by how it opens. A plain frame (no UI panel, so the game's
-- panel manager keeps no slot for it) is hidden from its OnShow and ours toggles instead, in
-- combat too; the game's Toggle then toggles ours. Shift held at the opening, or the
-- window's "Game window" button, lets the game's window stay; so does a window switched
-- off (its hook stays until a /reload, doing nothing).
local HB = HaploBox
local OW = {}
HB.OwnWindows = OW

local M = HB.NewModule("ownwindows", { title = "Own windows", default = false,
	help = "HaploBox's own windows in place of the game's, each on its own switch.",
	defaults = { owClock = false },
	options = {
		screen = {
			{ "owClock", "toggle", "Own window: clock",
				help = "The clock with its alarm and stopwatch opens as HaploBox's window, from the minimap clock too. Shift-click, or its Game window button, opens the game's clock, where the alarm's time and message are set." },
		},
	},
})

local defs = {}       -- id -> def
local wins = {}       -- id -> our window, made on its first open
local passOnce = {}   -- id -> true: the next show of the game's window stays (our Game window button)
local hooked = {}     -- id -> true once the game frame's OnShow is hooked
local openGame

function OW.Register(def) defs[def.id] = def end

local function on(def) return M.enabled and HB.db[def.setting] == true end

local function window(def)
	local w = wins[def.id]
	if w then return w end
	w = HB.Unlock.Window("HaploBoxOwn" .. def.name .. "Window", { id = "own" .. def.id, title = def.title,
		posKey = def.posKey, defaultPoint = { "CENTER", 0, 80 },
		onShow = function(self) if def.refresh then def.refresh(self) end end })
	w:SetSize(def.size[1], def.size[2])
	w.gameButton = HB.UI.Button(w, "Game window", 96, 20)
	w.gameButton:SetPoint("TOPRIGHT", w.close, "TOPLEFT", -4, 0)
	w.gameButton:SetScript("OnClick", function() openGame(def.id) end)
	def.build(w)
	wins[def.id] = w
	return w
end

local function toggleOurs(def)
	local w = window(def)
	w:SetShown(not w:IsShown())
end

-- blizzard: own-windows
local function hookGame(def)
	local f = _G[def.frame]
	if hooked[def.id] or not f then return end
	hooked[def.id] = true
	f:HookScript("OnShow", function(self)
		if passOnce[def.id] then passOnce[def.id] = nil return end
		if not on(def) then return end
		if IsShiftKeyDown() then   -- the game's stays; ours closes: one of the two at a time
			if wins[def.id] then wins[def.id]:Hide() end
			return
		end
		self:Hide()
		toggleOurs(def)
	end)
end

-- the game's own window: ours closes, the game's stays this once
openGame = function(id)
	local def = defs[id]
	if not def.load() then return end
	if wins[id] then wins[id]:Hide() end
	passOnce[id] = true
	def.open()
	passOnce[id] = nil
end

-- HaploBox's own entry points (the minimap clock): ours, or the game's while the window is
-- off or Shift is held (its hook sees Shift and lets the game's window stay)
function OW.Toggle(id)
	local def = defs[id]
	if not on(def) or IsShiftKeyDown() then
		if wins[id] then wins[id]:Hide() end   -- one of the two at a time
		def.open()
		return
	end
	if not def.load() then return end
	hookGame(def)
	local game = _G[def.frame]   -- blizzard: own-windows
	if game and game:IsShown() then game:Hide() end   -- the game's, let through before: ours replaces it
	toggleOurs(def)
end

function HB.Test.OwnWindow(id) return wins[id] end

function M:OnEnable()
	-- the part is marked enabled only after this returns: the switch alone decides here
	for _, def in pairs(defs) do
		if HB.db[def.setting] == true and def.loaded() then hookGame(def) end
	end
	self:RegisterEvent("ADDON_LOADED", function(addon)
		for _, def in pairs(defs) do
			if def.addon == addon and on(def) then hookGame(def) end
		end
	end)
	self:RegisterCallback("SettingChanged", function(key)
		for _, def in pairs(defs) do
			if key == def.setting then
				if on(def) and def.loaded() then hookGame(def) end
				if not on(def) and wins[def.id] then wins[def.id]:Hide() end
			end
		end
	end)
	self:RegisterCallback("ProfileChanged", function()   -- another layout: another place
		for _, w in pairs(wins) do HB.Unlock.PlaceWindow(w) end
	end)
end
