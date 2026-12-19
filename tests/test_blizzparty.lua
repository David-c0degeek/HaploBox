-- Blizzard's party frames step aside while the team frame shows.

local function blizzard()
	PartyFrame = CreateFrame("Frame", "PartyFrame", UIParent)
	PartyFrame.protectedTree = true   -- the game's holds secure party member buttons
	PartyFrame.updates = 0
	PartyFrame.UpdatePartyFrames = function(self) self.updates = self.updates + 1 end
end

local function setup(db)
	blizzard()
	party("Elya", "Nyra")
	db = db or {}
	db.teamFrame = db.teamFrame or "show"
	login(db, standardTeam("Haplo"))
end

test("the team frame shows: Blizzard's party frames are hidden; it hides: they come back", function()
	setup()
	eq(HaploBoxPartyFrame.shown, true, "ours shows")
	eq(PartyFrame:GetParent() ~= UIParent, true, "Blizzard's moved under a hidden parent")
	eq(PartyFrame:GetParent().shown, false, "which is hidden")
	HB.SetOption("teamFrame", "hide")
	eq(PartyFrame:GetParent(), UIParent, "back where it was")
	eq(PartyFrame.updates, 1, "and redrawn by the game")
end)

test("the setting off keeps Blizzard's party frames", function()
	setup()
	HB.SetOption("teamHideBlizzard", false)
	eq(PartyFrame:GetParent(), UIParent, "restored")
	setup({ teamHideBlizzard = false })
	eq(PartyFrame:GetParent(), UIParent, "never moved")
end)

test("in combat nothing moves; the layout after combat does it", function()
	setup({ teamFrame = "hide" })
	eq(PartyFrame:GetParent(), UIParent, "ours hidden: theirs stays")
	W.combat = true
	HB.SetOption("teamFrame", "show")
	eq(PartyFrame:GetParent(), UIParent, "not in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(PartyFrame:GetParent() ~= UIParent, true, "after combat")
end)

test("another UI that moved it keeps its choice", function()
	setup()
	local other = CreateFrame("Frame")
	PartyFrame:SetParent(other)
	HB.SetOption("teamFrame", "hide")
	eq(PartyFrame:GetParent(), other, "not ours any more: left alone")
end)

test("the team frame module off: Blizzard's party frames are never touched", function()
	setup({ modules = { teamframe = false } })
	eq(PartyFrame:GetParent(), UIParent, "untouched")
end)
