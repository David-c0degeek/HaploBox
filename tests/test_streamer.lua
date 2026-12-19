-- Streamer mode: the interface hidden except the frames that stay; a key per toon and the
-- leader's team key; a press in combat waits for its end.

local function setup(me)
	W.me = me or "Haplo"
	party("Elya", "Nyra")
	login({ modules = { streamer = true } }, standardTeam("Haplo"))
	local bar = CreateFrame("Frame", "HaploBoxActionBartest", UIParent)
	bar:SetFrameLevel(7)
	local other = CreateFrame("Frame", "SomeGameWindow", UIParent)
	local popup = CreateFrame("Frame", "StaticPopup2", UIParent)
	return bar, other, popup
end

test("this toon's key: the interface hidden, the frames that stay moved out and back", function()
	local bar, other, popup = setup()
	UIParent:SetScale(0.8)
	HB.Streamer.Toggle()
	local on, holder = HB.Test.Streamer()
	eq(on, true, "on")
	eq(UIParent:IsShown(), false, "the interface hidden")
	eq(bar:GetParent(), holder, "an action bar stays, in the holder")
	eq(bar:GetFrameLevel(), 7, "at its level")
	eq(other:GetParent(), UIParent, "a game window goes with the interface")
	eq(popup:GetParent(), holder, "a game dialog (resurrect, summon, trade) stays")
	if HaploBoxPartyFrame then eq(HaploBoxPartyFrame:GetParent(), holder, "the team frame stays") end
	eq(holder:GetScale(), 0.8, "at the interface's scale")
	UIParent:SetScale(0.7)
	fire("UI_SCALE_CHANGED")
	eq(holder:GetScale(), 0.7, "and follows it")
	HB.Streamer.Toggle()
	eq(HB.Test.Streamer(), false, "off")
	eq(UIParent:IsShown(), true, "the interface back")
	eq(bar:GetParent(), UIParent, "the bar back in it")
	eq(popup:GetParent(), UIParent, "the dialog too")
	eq(bar:GetFrameLevel(), 7, "at its level")
	eq(HaploBoxDB.streamer, nil, "nothing saved: every login starts normal")
end)

-- the game's StaticPopup_Show: the popup put on the interface and shown, then its post-hooks
-- (the stub's own body does nothing)
local function gameShows(popup)
	popup:SetParent(UIParent)
	popup:Show()
	StaticPopup_Show("RESURRECT")
end

test("a popup the game shows while on goes back to the holder at once, or when combat ends", function()
	local _, _, popup = setup()
	HB.Streamer.Toggle()
	local _, holder = HB.Test.Streamer()
	gameShows(popup)
	eq(popup:GetParent(), holder, "back in the holder at once")
	W.combat = true
	gameShows(popup)
	eq(popup:GetParent(), UIParent, "not moved in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(popup:GetParent(), holder, "moved when combat ends")
	HB.Streamer.Toggle()
	gameShows(popup)
	eq(popup:GetParent(), UIParent, "left alone once off")
end)

test("in combat: the press waits for the end of combat; a second press takes it back", function()
	local bar = setup()
	W.combat = true
	HB.Streamer.Toggle()
	eq(UIParent:IsShown(), true, "nothing moves in combat")
	eq(bar:GetParent(), UIParent, "nor the bar")
	eq(printedMatching("streamer mode on after combat"), 1, "said so")
	HB.Streamer.Toggle()
	eq(printedMatching("streamer mode stays off"), 1, "taken back")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(UIParent:IsShown(), true, "still normal after combat")
	W.combat = true
	HB.Streamer.Toggle()
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(UIParent:IsShown(), false, "on once combat ends")
	eq(select(2, HB.Test.Streamer()), bar:GetParent(), "the bar moved then")
end)

test("the leader's team key: sent to the followers, who follow only the leader", function()
	setup()
	HB.Streamer.ToggleTeam()
	eq(#sentMatching("^Sm|1$"), 1, "on sent")
	eq(UIParent:IsShown(), true, "the leader's own screen stays")
	HB.Streamer.ToggleTeam()
	eq(#sentMatching("^Sm|0$"), 1, "off sent")
end)

test("a follower: the leader's Sm|1 and Sm|0 switch it; another toon's are ignored", function()
	setup("Elya")
	addon("Nyra", "Sm|1")
	eq(UIParent:IsShown(), true, "not from a follower")
	addon("Haplo", "Sm|1")
	eq(UIParent:IsShown(), false, "on from the leader")
	addon("Haplo", "Sm|0")
	eq(UIParent:IsShown(), true, "off from the leader")
	HB.Streamer.ToggleTeam()
	eq(printedMatching("only the team leader"), 1, "a follower has no team key")
	eq(#sentMatching("^Sm|"), 0, "and sends nothing")
end)

test("the keys need the part", function()
	login({ modules = { streamer = false } }, standardTeam("Haplo"))
	HB.Streamer.Toggle()
	HB.Streamer.ToggleTeam()
	eq(printedMatching("needs the Streamer mode part"), 2, "told")
	eq(UIParent:IsShown(), true, "nothing hidden")
end)

test("a kept frame made while on joins the others within a second, never in combat; the pet battle handler is no bar", function()
	setup()
	local handler = CreateFrame("Frame", "HaploBoxActionBarsPetBattle", UIParent)
	HB.Streamer.Toggle()
	local _, holder = HB.Test.Streamer()
	eq(handler:GetParent(), UIParent, "the pet battle handler stays with the interface")
	local look
	for _, t in ipairs(W.tickers) do if t.every == 1 and not t.cancelled then look = t end end
	assert(look, "a look every second while on")
	local late = CreateFrame("Frame", "HaploBoxDecurseBar", UIParent)
	W.combat = true
	look.fn()
	eq(late:GetParent(), UIParent, "not moved in combat")
	W.combat = false
	look.fn()
	eq(late:GetParent(), holder, "moved after combat")
	HB.Streamer.Toggle()
	eq(late:GetParent(), UIParent, "and back when off")
	eq(look.cancelled, true, "off: no more looks")
end)
