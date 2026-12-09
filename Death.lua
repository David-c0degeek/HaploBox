-- Team death controls: the leader's Release team and Rezz team buttons below
-- Blizzard's death/resurrection dialog, and the followers' answer to them
-- (D|release, D|resurrect). Keep our own frame: do not resize, reparent or replace
-- scripts on Blizzard's shared popup frames.
local HB = HaploBox

local M = HB.NewModule("death", { title = "Team death controls",
	help = "Release team and Rezz team buttons for the leader when the team dies." })

-- One-shot requests: a toon that is not ready waits for another click.
-- Never queue a resurrection for later or accept spirit-healer penalties.
local function deathAction(action)
	if not UnitIsDeadOrGhost("player") then return end
	local ghost = UnitIsGhost and UnitIsGhost("player")
	if action == "release" then
		if not UnitIsGhost or ghost or not RepopMe then return end
		if IsEncounterSuppressingRelease and IsEncounterSuppressingRelease() then return end
		if HasNoReleaseAura and HasNoReleaseAura() then return end
		if IsFalling and IsFalling() and not (IsOutOfBounds and IsOutOfBounds()) then return end
		RepopMe()
	elseif action == "resurrect" then
		if not StaticPopup_Visible or not GetCorpseRecoveryDelay then return end
		local noTimer = StaticPopup_Visible("RESURRECT_NO_TIMER")
		if AcceptResurrect and (noTimer or StaticPopup_Visible("RESURRECT")
			or StaticPopup_Visible("RESURRECT_NO_SICKNESS")) then
			if noTimer or GetCorpseRecoveryDelay() == 0 then
				AcceptResurrect()
				StaticPopup_Hide("RESURRECT")
				StaticPopup_Hide("RESURRECT_NO_SICKNESS")
				StaticPopup_Hide("RESURRECT_NO_TIMER")
			end
		elseif ghost and RetrieveCorpse and StaticPopup_Visible("RECOVER_CORPSE")
			and GetCorpseRecoveryDelay() == 0 then
			RetrieveCorpse()
		end
	end
end

function HB.TeamDeathAction(action)
	if action ~= "release" and action ~= "resurrect" then return end
	if not HB.IAmLeader() then HB.print("only the team leader can do that") return end
	HB.SendGroup("D|" .. action)
	deathAction(action)
end
local controls, anchor
local DEATH_POPUPS = {
	DEATH = true, SKINNED_REPOP = true,
	RESURRECT = true, RESURRECT_NO_SICKNESS = true, RESURRECT_NO_TIMER = true,
	RECOVER_CORPSE = true, RECOVER_CORPSE_INSTANCE = true,
}

local function refreshDeathControls()
	if not controls then return end
	local popup
	if HB.db and UnitIsDeadOrGhost("player") and HB.IAmLeader() then   -- the cheap check first
		for i = 1, STATICPOPUP_NUMDIALOGS or 4 do
			local candidate = _G["StaticPopup" .. i]
			if candidate and candidate:IsShown() and not HB.secret(candidate.which)
				and DEATH_POPUPS[candidate.which] then
				popup = candidate
				break
			end
		end
	end
	if not popup then
		controls:Hide()
		anchor = nil
		return
	end
	if anchor ~= popup then
		controls:ClearAllPoints()
		controls:SetPoint("TOP", popup, "BOTTOM", 0, -8)
		anchor = popup
	end
	controls:SetFrameStrata(popup:GetFrameStrata())
	controls:SetFrameLevel(popup:GetFrameLevel() + 1)
	controls:Show()
end

local function createControls()
	controls = CreateFrame("Frame", "HaploBoxDeathControls", UIParent)
	controls:SetSize(204, 21)
	controls:Hide()
	for i, entry in ipairs({
		{ "release", "Release team", "Release dead team members to the graveyard" },
		{ "resurrect", "Rezz team", "Accept available resurrections or reclaim corpses in range once the timer expires" },
	}) do
		local action, label, tooltip = unpack(entry)
		local button = HB.UI.Button(controls, label, 100, 21)
		button:SetPoint("LEFT", (i - 1) * 104, 0)
		button:SetScript("OnClick", function() HB.TeamDeathAction(action) end)
		-- hooked, so the kit's hover paint stays
		button:HookScript("OnEnter", function(self)
			if not GameTooltip then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(tooltip)
			GameTooltip:Show()
		end)
		button:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
		controls[action] = button
	end
	-- Poll visible dialogs so reused popup slots and delayed corpse dialogs work
	-- without hooking or changing Blizzard's popup lifecycle.
	local elapsed = 0
	local driver = CreateFrame("Frame")
	driver:SetScript("OnUpdate", function(_, dt)
		elapsed = elapsed + dt
		if elapsed < 0.1 then return end
		elapsed = 0
		refreshDeathControls()
	end)
	refreshDeathControls()
end

function M:OnEnable()
	self:RegisterComm("D", function(_, msg)
		if msg == "D|release" or msg == "D|resurrect" then deathAction(msg:sub(3)) end
	end)
	self:RegisterEvent("PLAYER_LOGIN", createControls)
end
HB.Test.RefreshDeathControls = refreshDeathControls
