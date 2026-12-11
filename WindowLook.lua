-- Game windows in the HaploBox look (WindowSkin.lua), in groups, each with its own
-- switch (applied at /reload). A window of a load-on-demand addon is skinned when its addon
-- has loaded, never loaded by us; one that loads in combat is skinned when combat ends. A
-- group stays in the game's look while another addon that skins the same windows is
-- loaded, and says so once. The quest group keeps the parchment the game prints quest
-- text on; the quest log beside the world map is part of the map window, not skinned here.
local HB = HaploBox

-- the game's art per window template (WindowSkin specs)
local PANEL = { art = { "NineSlice", "Bg", "TopTileStreaks" }, extra = { "Inset.NineSlice", "Inset.Bg" },
	title = "TitleContainer.TitleText" }
-- a quest opened from the log: its Bg is the quest parchment (QuestFramePanelTemplate), kept
local QUEST_POPUP = { art = { "NineSlice", "TopTileStreaks" }, extra = { "Inset.NineSlice", "Inset.Bg" },
	title = "TitleContainer.TitleText" }
local LEGACY = { art = { "NineSlice", "Bg", "TopTileStreaks" }, title = "TitleContainer.TitleText" }

-- group -> its switch, its windows (frame name -> spec, and addon when load-on-demand),
-- and the other addons that skin the same windows
-- blizzard: window-look
local GROUPS = {
	quest = { setting = "windowLookQuest", windows = {
		QuestFrame = { spec = PANEL }, GossipFrame = { spec = PANEL }, QuestLogPopupDetailFrame = { spec = QUEST_POPUP },
		LegacySystemFrame = { spec = LEGACY, addon = "Blizzard_LegacySystem" },
	}, others = { "EllesmereUIBlizzardSkin" } },
}

local M = HB.NewModule("windowlook", { title = "Window look", default = false,
	help = "Game windows in the HaploBox look, each group on its own switch. A switch takes effect at /reload.",
	defaults = { windowLookQuest = false },
	options = {
		screen = {
			{ "windowLookQuest", "toggle", "Window look: quest windows",
				help = "The quest and gossip dialogs, a quest opened from the quest log and the Legacy window. The quest log beside the world map keeps the game's look. Takes effect at /reload." },
		},
	},
})

local on = {}     -- group -> its switch as it was at load (a change waits for /reload)
local told = {}   -- group -> the other skin addon already named in chat

local function loaded(addon) return HB.Readable(HB.Call(C_AddOns.IsAddOnLoaded, addon), "boolean") == true end  -- blizzard: window-look

-- the other skin addon loaded for a group, or nil
local function rival(group)
	for _, addon in ipairs(group.others or {}) do
		if loaded(addon) then return addon end
	end
end

-- may a group paint now: its switch on and no other skin addon loaded (named once)
local function allowed(name)
	local group = GROUPS[name]
	if not on[name] then return false end
	local other = rival(group)
	if other then
		if not told[name] then
			told[name] = true
			HB.print("window look: " .. name .. " windows left to " .. other .. " (switch one of them off)")
		end
		return false
	end
	return true
end

local specs = {}   -- frame name -> its spec with allowed, made once
local waiting = {} -- frame name -> true while its addon's load in combat waits for the end of combat

-- blizzard: window-look
local function skin(groupName, frameName, def)
	local frame = _G[frameName]
	if type(frame) ~= "table" then return end
	local spec = specs[frameName]
	if not spec then
		spec = { art = def.spec.art, extra = def.spec.extra, title = def.spec.title,
			allowed = function() return allowed(groupName) end }
		specs[frameName] = spec
	end
	HB.WindowSkin.Apply(frame, spec)
end

local function skinAll()
	for groupName, group in pairs(GROUPS) do
		if allowed(groupName) then
			for frameName, def in pairs(group.windows) do
				if not waiting[frameName] and (not def.addon or loaded(def.addon)) then skin(groupName, frameName, def) end
			end
		end
	end
end

-- a load-on-demand addon loaded: its windows, after combat when it loads in combat
local function addonLoaded(addon)
	for groupName, group in pairs(GROUPS) do
		for frameName, def in pairs(group.windows) do
			if def.addon == addon then
				local function now()
					waiting[frameName] = nil
					if allowed(groupName) then skin(groupName, frameName, def) end
				end
				if InCombatLockdown() then
					waiting[frameName] = true
					HB.AfterCombat("windowlook:" .. frameName, now)
				else
					now()
				end
			end
		end
	end
end

function M:OnEnable()
	for name, group in pairs(GROUPS) do on[name] = HB.db[group.setting] == true end
	skinAll()
	self:RegisterEvent("ADDON_LOADED", addonLoaded)
	self:RegisterCallback("StyleChanged", skinAll)
end
