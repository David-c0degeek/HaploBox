-- Quest pins on the minimap: where the quests in the log need you (their mobs, objects,
-- item drops and places) and, once a quest is complete, where it is turned in. From the
-- quest targets (HB.QuestTargets): the places are read once per quest, a quest log
-- change only says which are still needed, and drawing reads neither. The minimap
-- maths are the gathering pins' (HB.MinimapMath), with the same square-corner rule.
local HB = HaploBox

local M = HB.NewModule("questpins", {
	title = "Quest pins on the minimap",
	help = "Your quests' mobs, objects and turn-ins show on the minimap.",
	defaults = {
		questPinObjectives = true,
		questPinTurnIns = true,
	},
	options = {
		quests = {
			{ "questPinObjectives", "toggle", "Objectives (mobs, objects, item drops, places)" },
			{ "questPinTurnIns", "toggle", "Turn-ins of complete quests" },
		},
	},
})

local T = HB.QuestTargets
local MM = HB.MinimapMath
local MAX_PINS = 40
local EVERY = 0.2   -- seconds between redraws while there are points
local ATLAS = { objective = "QuestObjective", turnin = "QuestTurnin" }

local points = {}   -- map -> { { x, y, kind, questID, label } }
local any = false
local pins = {}
local updater
local refresh

-- the points to show, from the targets and the live quest log
local function build()
	local new, found = {}, false
	local function add(p, kind, questID, label)
		local list = new[p.map] or {}
		list[#list + 1] = { x = p.x, y = p.y, kind = kind, questID = questID, label = label }
		new[p.map] = list
		found = true
	end
	for _, quest in ipairs(T.Quests()) do
		if quest.complete then
			if HB.db.questPinTurnIns then
				for _, p in ipairs(quest.turnIns) do add(p, "turnin", quest.questID, "Turn in") end
			end
		elseif HB.db.questPinObjectives then
			for _, rec in ipairs(quest.records) do
				local row = T.ObjectiveRow(rec)
				if not (row and row.finished) then
					local label = row and row.text or rec.name or "?"
					for _, p in ipairs(rec.places) do add(p, "objective", quest.questID, label) end
				end
			end
		end
	end
	points, any = new, found
	if refresh then refresh() end
end

local function pinTooltip(pin)
	local p = pin.questPoint
	if not (p and GameTooltip) then return end
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	GameTooltip:SetText(T.Title(p.questID))
	GameTooltip:AddLine(p.label, 1, 1, 1)
	GameTooltip:Show()
end

local function pin(i)
	if pins[i] then return pins[i] end
	local p = CreateFrame("Frame", nil, Minimap)
	p:SetSize(12, 12)
	p.icon = p:CreateTexture(nil, "OVERLAY")
	p.icon:SetAllPoints()
	p:SetScript("OnEnter", pinTooltip)
	p:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	pins[i] = p
	return p
end

-- the nearest points of the player's map that are on the visible minimap
function refresh()
	local used = 0
	local snap = M.enabled and any and Minimap and MM.Snapshot()
	local list = snap and points[snap.map]
	if list then
		local near = {}
		for _, p in ipairs(list) do
			local sx, sy = MM.ToOffset(snap.map, p.x, p.y, snap)
			if sx and MM.Inside(sx, sy, snap.radius) then near[#near + 1] = { p, sx, sy, sx * sx + sy * sy } end
		end
		table.sort(near, function(a, b) return a[4] < b[4] end)
		local through = HB.MinimapClickThrough and HB.MinimapClickThrough()
		for i = 1, math.min(#near, MAX_PINS) do
			local p, sx, sy = near[i][1], near[i][2], near[i][3]
			used = used + 1
			local f = pin(used)
			f.questPoint = p
			f.icon:SetAtlas(ATLAS[p.kind])
			f:ClearAllPoints()
			f:SetPoint("CENTER", Minimap, "CENTER", sx, sy)
			f:EnableMouse(not through)
			f:Show()
		end
	end
	for i = used + 1, #pins do pins[i]:Hide() pins[i].questPoint = nil end
	if updater then updater:SetShown(M.enabled and any) end
end

function HB.Test.QuestPinsUpdater() return updater end
function HB.Test.QuestPinsShown()
	local out = {}
	for _, p in ipairs(pins) do if p:IsShown() then out[#out + 1] = p end end
	return out
end

function M:OnEnable()
	if not updater then
		updater = CreateFrame("Frame")
		updater:Hide()
		local elapsed = 0
		updater:SetScript("OnUpdate", function(_, dt)
			elapsed = elapsed + (dt or 0)
			if elapsed < EVERY then return end
			elapsed = 0
			refresh()
		end)
	end
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if key:match("^questPin") and not switching then build() end
	end)
	self:RegisterCallback("ProfileChanged", build)
	T.Use(build)
end
