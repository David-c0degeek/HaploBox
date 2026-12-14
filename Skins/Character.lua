-- The character window: its panes, mode tabs, gear slots and stats. The model and its
-- controls, the pane toggle and the reputation, skills, currency, PvP and statistics pages
-- keep the game's look.
local K = HaploBox.Skins

local SLOTS = { "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist", "Legs",
	"Feet", "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged", "Ammo" }

-- a stats row: its line art faded; a category heading on our footer
-- blizzard: skins-character
local function stat(row)
	K.Fade(K.Find(row, "Background"))
	if K.Find(row, "Title") then K.Backdrop(row, "footer") end
end

-- blizzard: skins-character
K.Add("login", function()
	K.Panel(CharacterFrame)
	K.Strip(K.Find(CharacterFrame, "LeftPaneHost"))
	K.Strip(K.Find(CharacterFrame, "RightPaneHost"))
	for _, tab in ipairs(K.Find(CharacterFrame, "ModeTabs.Tabs") or {}) do K.SideTab(tab) end
	for i = 1, 4 do K.SideTab(_G["PaperDollSidebarTab" .. i]) end
	for _, slot in ipairs(SLOTS) do
		local b = _G["Character" .. slot .. "Slot"]
		K.Fade(K.Find(b, "BorderFrame"))
		K.Item(b)
	end
	for _, name in ipairs({ "CharacterStatsPaneScrollBox", "CharacterStatsPanePetScrollBox" }) do
		local box = _G[name]
		K.Strip(box, K.Keep(K.Find(box, "ClassBackground")))
		K.ScrollBar(K.Find(box, "ScrollBar"))
		K.Rows(K.Find(box, "ScrollBox"), stat)
	end
end)
