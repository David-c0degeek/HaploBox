-- TEMPORARY probe (removed once the owner's map check decides world map pins): one
-- HaploBox pin on the world map through the map canvas's own data provider API, to see
-- on Forever whether an addon pin taints the map in and out of combat. Nothing happens
-- until /hb mapprobe; typed again, the pin and the provider go.
local HB = HaploBox

local M = HB.NewModule("mapprobe", {
	title = "Map pin probe",
	help = "Temporary: /hb mapprobe puts one HaploBox pin on the world map, for a taint check.",
})

local TEMPLATE = "HaploBoxMapProbePinTemplate"
local provider, on

local function say(text) HB.print("map probe: " .. text) end

local function makeProvider()
	local p = CreateFromMixins(MapCanvasDataProviderMixin)
	function p:RemoveAllData()
		local map = self:GetMap()
		if map then map:RemoveAllPinsByTemplate(TEMPLATE) end
	end
	function p:RefreshAllData()
		self:RemoveAllData()
		local map = self:GetMap()
		if not (on and map) then return end
		local mapID = map:GetMapID()
		local _, x, y = HB.Kit.PlayerMapPosition(mapID)
		if not x then
			say("no position on map " .. tostring(mapID))
			return
		end
		local pin = map:AcquirePin(TEMPLATE)
		pin.icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
		pin:SetPosition(x, y)
		say("pin on map " .. tostring(mapID) .. " (in combat: " .. (InCombatLockdown() and "yes" or "no") .. ")")
	end
	return p
end

local function toggle()
	local map = rawget(_G, "WorldMapFrame")
	if not (type(map) == "table" and type(map.AddDataProvider) == "function" and rawget(_G, "MapCanvasDataProviderMixin")) then
		say("the world map is not loaded yet: open it once, then type /hb mapprobe again (nothing tested)")
		return
	end
	if on then
		on = false
		map:RemoveDataProvider(provider)
		say("off; the pin is gone")
		return
	end
	on = true
	provider = provider or makeProvider()
	map:AddDataProvider(provider)
	provider:RefreshAllData()   -- adding a provider does not draw it
	say("on: open the map in and out of combat, and report any blocked line")
end

local function onBlocked(addon, call)
	if on and addon == "HaploBox" then say("blocked " .. tostring(call)) end
end

function M:OnEnable()
	self:RegisterSlash("mapprobe", toggle, "- map pin probe: one HaploBox pin on the world map (again: off)")
	self:RegisterEvent("ADDON_ACTION_BLOCKED", onBlocked)
	self:RegisterEvent("ADDON_ACTION_FORBIDDEN", onBlocked)
end
