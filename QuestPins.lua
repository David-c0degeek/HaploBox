-- Quest pins on the minimap: where the quests in the log need you (their mobs, objects,
-- item drops and places) and, once a quest is complete, where it is turned in. From the
-- quest targets (HB.QuestTargets): the places are read once per quest, a quest log
-- change only says which are still needed, and drawing reads neither. The minimap
-- maths are the gathering pins' (HB.MinimapMath), with the same square-corner rule.
-- On the leader a pin also lists the toons that still need its objective (from their
-- quest reports, HB.TeamQuests), and an objective the leader finished stays, dimmed,
-- while a toon still needs it.
local HB = HaploBox

local M = HB.NewModule("questpins", {
	title = "Quest pins on the minimap",
	help = "Your quests' mobs, objects and turn-ins show on the minimap.",
	defaults = {
		questPinObjectives = true,
		questPinTurnIns = true,
		questPinTeam = true,   -- leader: which toons still need an objective
	},
	options = {
		quests = {
			{ "questPinObjectives", "toggle", "Objectives (mobs, objects, item drops, places)" },
			{ "questPinTurnIns", "toggle", "Turn-ins of complete quests" },
			{ "questPinTeam", "toggle", "Which toons still need each objective", who = "leader",
				help = "An objective you finished stays, dimmed, while a toon still needs it or its progress is not known." },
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

-- A toon's need for an objective (the game's row index) from its report to the
-- leader: its progress "3/10", "?" when not known, nil when done or not on the quest
-- (also with no report). Reports carry counts only: 0/0 proves nothing.
local function need(name, questID, index)
	local r = HB.TeamQuests.Get(name)
	if not r then return nil end
	local q = r.quests[questID]
	if r.recentTurnIns[questID] or (q and q.complete) then return nil end
	if not q then return r.partial and "?" or nil end
	local o = index and q.objectives and q.objectives[index]
	if not o or o.need == 0 then return "?" end
	if o.have >= o.need then return nil end
	return o.have .. "/" .. o.need
end

-- the name in its class colour, when the class is known
local function coloured(name)
	local r, g, b = HB.Style.ClassColor(HB.ClassOf(name))
	local short = HB.ShortName(name)
	if not r then return short end
	return string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, short)
end

-- the toons that still need a record's objective: { "Elya 3/10", "Nyra ?" }
local function teamNeeds(team, rec, index)
	local out = {}
	for _, name in ipairs(team) do
		local n = need(name, rec.questID, index)
		if n then out[#out + 1] = coloured(name) .. " " .. n end
	end
	return out
end

-- the points to show, from the targets, the live quest log and, on the leader, the
-- team's reports
local function build()
	local new, found = {}, false
	local function add(p, kind, questID, label, team, dim)
		local list = new[p.map] or {}
		-- src: the place read for this objective or turn-in, kept while the quest stays
		list[#list + 1] = { x = p.x, y = p.y, kind = kind, questID = questID, label = label, team = team, dim = dim, src = p }
		new[p.map] = list
		found = true
	end
	local reports = HB.GetModule("teamquests")
	local withTeam = HB.db.questPinTeam and HB.IAmLeader() and reports and reports.enabled
	local team = withTeam and HB.TeamMembersInGroup("any") or {}
	for _, quest in ipairs(T.Quests()) do
		if quest.complete and HB.db.questPinTurnIns then
			for _, p in ipairs(quest.turnIns) do add(p, "turnin", quest.questID, "Turn in") end
		end
		if HB.db.questPinObjectives then
			for _, rec in ipairs(quest.records) do
				local row = T.ObjectiveRow(rec)
				local mine = not quest.complete and not (row and row.finished)
				local others = teamNeeds(team, rec, row and row.index)
				if mine or #others > 0 then
					local label = row and row.text or rec.name or "?"
					for _, p in ipairs(rec.places) do add(p, "objective", quest.questID, label, others, not mine) end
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
	pin.tipPoint = p
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	GameTooltip:SetText(T.Title(p.questID))
	GameTooltip:AddLine(p.label, 1, 1, 1)
	for _, t in ipairs(p.team or {}) do GameTooltip:AddLine(t, 0.8, 0.8, 0.8) end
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
			f:SetAlpha(p.dim and 0.5 or 1)
			f:ClearAllPoints()
			f:SetPoint("CENTER", Minimap, "CENTER", sx, sy)
			f:EnableMouse(not through)
			f:Show()
		end
	end
	for i = used + 1, #pins do pins[i]:Hide() pins[i].questPoint = nil end
	-- a tooltip open on a pin is redrawn when the same objective's place changes data, and
	-- closes when the pin now shows another one or none
	local owner = GameTooltip and GameTooltip:GetOwner()
	for _, f in ipairs(pins) do
		local was, now = f.tipPoint, f.questPoint
		if f == owner and was and was ~= now then
			f.tipPoint = nil
			if now and now.src == was.src then pinTooltip(f) else GameTooltip:Hide() end
		end
	end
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
	self:RegisterCallback("TeamQuestsChanged", build)
	T.Use(build)
end
