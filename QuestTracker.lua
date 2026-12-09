-- Hides Blizzard's quest tracker (setting hideQuestTracker, /hb tracker).
local HB = HaploBox

local M = HB.NewModule("questtracker", {
	title = "Quest tracker",
	help = "Hides the game's quest tracker.",
	defaults = {
		hideQuestTracker = true,  -- hide Blizzard's quest tracker (objective tracker)
	},
	options = {
		quests = {
			{ "hideQuestTracker", "toggle", "Hide Blizzard's quest tracker" },
		},
	},
})

-- Hides Blizzard's quest tracker. On WoW Forever the objective tracker shows itself
-- again on updates, so an OnShow hook hides it each time. A protected tracker can only
-- be hidden or shown out of combat; that waits for PLAYER_REGEN_ENABLED. Never calls
-- the tracker's Update(): on Forever that runs Blizzard's layout and taints it.
local trackerHooked, trackerHidden = false, false
local function questTracker()
	return ObjectiveTrackerFrame or WatchFrame or QuestWatchFrame
end

function HB.ApplyQuestTracker()
	if not M.enabled then return end
	local t = questTracker()
	if not t then return end
	local hide = HB.db.hideQuestTracker and true or false
	if not hide and not trackerHidden then return end  -- never touch a tracker we did not hide
	if InCombatLockdown() and t.IsProtected and t:IsProtected() then return end  -- PLAYER_REGEN_ENABLED
	if hide and not trackerHooked then
		t:HookScript("OnShow", function()
			if HB.db.hideQuestTracker then HB.ApplyQuestTracker() end
		end)
		trackerHooked = true
	end
	if hide then
		if t:IsShown() then t:Hide() end
		trackerHidden = true
	else
		t:Show()
		trackerHidden = false
	end
end

local function toggle()
	HB.SetOption("hideQuestTracker", not HB.db.hideQuestTracker)
	HB.print("quest tracker " .. (HB.db.hideQuestTracker and "hidden" or "shown")
		.. (InCombatLockdown() and " (after combat)" or ""))
end

function M:OnEnable()
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if key == "hideQuestTracker" and not switching then HB.ApplyQuestTracker() end
	end)
	self:RegisterSlash("tracker", toggle, "- hide or show Blizzard's quest tracker")
	self:RegisterEvent("PLAYER_LOGIN", function()
		HB.ApplyQuestTracker()
		C_Timer.After(3, HB.ApplyQuestTracker)  -- some clients build the tracker late
	end)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function() HB.ApplyQuestTracker() end)
	self:RegisterCallback("ProfileChanged", function() HB.ApplyQuestTracker() end)
end
