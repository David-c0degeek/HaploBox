-- Loot in mixed groups: free for all only when every member is in the team,
-- group loot as soon as someone from outside is there. Name forms across realms.

local FFA, GROUP = 0, 3

local function leaderIn(...)
	party(...)
	login({}, standardTeam("Haplo"))
end

-- ---------------------------------------------------------------- automatic loot
test("a team-only group gets free for all", function()
	W.loot = GROUP
	leaderIn("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, FFA, "free for all")
	eq(printedMatching("loot set to free for all"), 1, "confirmed from the readable method")
end)

test("an outsider joining switches free for all to group loot", function()
	leaderIn("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	W.units.party3 = "Mallory"
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, GROUP, "group loot")
	eq(printedMatching("Mallory is not in the team"), 1, "says why")
end)

test("a same-size replacement by an outsider is caught", function()
	leaderIn("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	W.units.party2 = "Mallory"  -- Nyra left, Mallory joined: still three
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, GROUP, "group loot")
end)

test("free for all comes back when the outsider leaves", function()
	leaderIn("Elya", "Mallory")
	W.loot = GROUP
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, GROUP, "stays group loot while Mallory is there")
	W.units.party2 = nil
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, FFA, "free for all again")
end)

test("leaving and regrouping with the same team sets free for all again", function()
	leaderIn("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, FFA, "first group")
	party()
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	W.loot = GROUP  -- the new group starts with another method
	party("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, FFA, "free for all in the new group")
end)

test("the team taking in the outsider brings free for all, with no group change", function()
	leaderIn("Elya", "Mallory")
	W.loot = GROUP
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, GROUP, "Mallory is not in the team")
	SlashCmdList.HAPLOBOX("team")   -- this group becomes the team
	clickPopup(1)                   -- yes, add Mallory
	advance(3)
	eq(W.loot, FFA, "the team changed: checked again")
end)

test("a loot method chosen by hand stays until the group changes", function()
	leaderIn("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	W.loot = GROUP  -- the leader picks group loot in Blizzard's menu
	fire("GROUP_ROSTER_UPDATE")  -- the change itself fires a roster update
	advance(3)
	eq(W.loot, GROUP, "not switched back")
end)

test("an unknown name blocks free for all until it resolves", function()
	W.loot = GROUP
	leaderIn("Elya", "Unknown")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, GROUP, "nothing while a name is unknown")
	W.units.party2 = "Nyra"
	advance(3)  -- the retry looks again
	eq(W.loot, FFA, "free for all once the name is known")
end)

test("a delayed check sees the group as it is when it runs", function()
	W.loot = GROUP
	leaderIn("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	W.units.party2 = "Mallory"  -- before the check runs, without a new event
	advance(3)
	eq(W.loot, GROUP, "no free for all for a group with an outsider")
end)

test("no loot change without group-leader authority or with the option off", function()
	W.loot = GROUP
	W.notGroupLeader = true
	leaderIn("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(#W.lootSets, 0, "not group leader")
	W.notGroupLeader = nil
	HB.db.autoFFA = false
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(#W.lootSets, 0, "option off")
end)

test("a refused change is reported, not claimed", function()
	W.loot = GROUP
	W.lootRefused = true
	leaderIn("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(printedMatching("loot set to"), 0, "no success message")
	eq(printedMatching("could not set loot to free for all"), 1, "failure shown")
end)

test("a client without loot methods is left alone", function()
	W.noLootApi = true
	leaderIn("Elya", "Mallory")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(#W.lootSets, 0, "nothing tried")
end)

-- ---------------------------------------------------------------- /hb ffa
test("/hb ffa works with an outsider, warns, and is not switched back", function()
	W.loot = GROUP
	leaderIn("Elya", "Mallory")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	SlashCmdList.HAPLOBOX("ffa")
	eq(W.loot, FFA, "the leader's choice")
	eq(printedMatching("Mallory is not in the team and can loot freely"), 1, "warning")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, FFA, "not switched back")
end)

test("/hb ffa when free for all is already set still counts as the leader's choice", function()
	leaderIn("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	SlashCmdList.HAPLOBOX("ffa")
	eq(printedMatching("already free for all"), 1, "already set")
	W.units.party3 = "Mallory"
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, FFA, "kept")
end)

test("/hb ffa without authority or solo does not count as a choice", function()
	W.notGroupLeader = true
	leaderIn("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	SlashCmdList.HAPLOBOX("ffa")
	W.notGroupLeader = nil
	W.units.party3 = "Mallory"
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, GROUP, "outsider protection still on")
end)

test("free for all picked in Blizzard's menu with an outsider stays", function()
	leaderIn("Elya", "Mallory")
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, GROUP, "switched once when Mallory was found")
	W.loot = FFA  -- the leader picks free for all again
	fire("PARTY_LOOT_METHOD_CHANGED")
	advance(3)
	eq(W.loot, FFA, "left alone")
	W.units.party3 = "Zed"  -- another outsider joins
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, FFA, "still the leader's choice")
end)

test("a slow server answer is not taken for a choice by hand", function()
	leaderIn("Elya", "Mallory")
	W.lootRefused = true  -- the request is not applied yet
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	W.lootRefused = nil
	fire("GROUP_ROSTER_UPDATE")
	advance(3)
	eq(W.loot, GROUP, "still switched to group loot")
end)

-- ---------------------------------------------------------------- trusted roster
test("a stored role alone does not make someone part of the team", function()
	login({}, { leader = "Haplo", order = { "Haplo", "Elya" }, roles = { Mallory = "dps" } })
	eq(HB.IsTeamName("Mallory"), false, "role-only name")
	eq(HB.IsTeamName("Elya"), true, "team list name")
end)

test("Send team asks before adding group members who are not in the team", function()
	party("Elya", "Mallory")
	login({}, standardTeam("Haplo"))
	HB.MakeMeLeader()
	eq(#sentMatching("^M|"), 0, "not sent yet")
	assert(W.popup and W.popup.text:find("Add Mallory to your team"), "names the newcomer only")
	clickPopup(1)
	eq(#sentMatching("^M|Haplo|"), 1, "sent after confirming")
	eq(HB.IsTeamName("Mallory"), true, "now in the team")
end)

test("a confirmation for a group that has since changed adds nobody", function()
	party("Elya", "Mallory")
	login({}, standardTeam("Haplo"))
	HB.MakeMeLeader()
	W.units.party2 = "Zed"  -- Mallory left, Zed joined before the click
	clickPopup(1)
	eq(#sentMatching("^M|"), 0, "nothing sent")
	eq(HB.IsTeamName("Zed"), false, "Zed not added")
	eq(printedMatching("the group changed"), 1, "explains")
end)

test("Send team with only known members needs no confirmation", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	HB.MakeMeLeader()
	eq(W.popup, nil, "no popup")
	eq(#sentMatching("^M|Haplo|"), 1, "sent")
end)

-- ---------------------------------------------------------------- names
test("names match across realm suffix forms", function()
	-- W.realm is "Forever"; realms with spaces keep their identity without spaces
	eq(HB.Norm("Haplo-Forever"), HB.Norm("Haplo"), "own realm suffix")
	eq(HB.Norm("Haplo-forever"), HB.Norm("Haplo"), "own realm, other case")
	eq(HB.Norm("Elya-Argent Dawn"), HB.Norm("Elya-ArgentDawn"), "spaces in a realm")
	assert(HB.Norm("Elya-ArgentDawn") ~= HB.Norm("Elya"), "other realm stays distinct")
	assert(HB.Norm("Elya-ArgentDawn") ~= HB.Norm("Elya-Stormrage"), "two other realms differ")
	eq(HB.Norm("Ayla Moon"), "ayla moon", "Forever full names unchanged")
end)

test("a cross-realm leader is recognised in either name form", function()
	W.me = "Elya"
	party("Haplo-Argent Dawn", "Nyra")
	login({}, { leader = "Haplo-Argent Dawn", order = { "Haplo-Argent Dawn", "Elya", "Nyra" } })
	eq(HB.IsLeaderName("Haplo-ArgentDawn"), true, "addon sender form")
	HB.db.debug = true
	addon("Haplo-ArgentDawn", "P|Ironforge")
	addon("Mallory", "P|Ironforge")
	eq(printedMatching("ignored.*Mallory"), 1, "debug shows ignored messages")
	eq(printedMatching("ignored.*Haplo"), 0, "leader message not ignored")
end)

-- ---------------------------------------------------------------- faster loot
-- W.lootSlots = { { locked = bool }, ... }; W.looted lists the slots taken in order
local function fastStubs(cvar, held)
	W.cvarAutoLoot, W.autoLootKey = cvar, held
	C_CVar = C_CVar or {}
	C_CVar.GetCVarBool = function(k) if k == "autoLootDefault" then return W.cvarAutoLoot end end
	IsModifiedClick = function(k) return k == "AUTOLOOTTOGGLE" and W.autoLootKey or false end
	W.lootSlots = { {}, { locked = true }, {} }
	W.looted = {}
	GetNumLootItems = function() return #W.lootSlots end
	GetLootSlotInfo = function(i) return 1, "item", 1, nil, 1, W.lootSlots[i].locked end
	LootSlot = function(i) W.looted[#W.looted + 1] = i end
end

test("faster auto loot takes every slot at once, last first, and skips a locked one", function()
	fastStubs(true, false)
	leaderIn("Elya", "Nyra")
	fire("LOOT_READY", true)
	eq(table.concat(W.looted, ","), "3,1", "all at once, reverse, locked skipped")
end)

test("an empty auto-loot window is closed at once; one opened by hand, or with anything in it, stays", function()
	local closed = 0
	CloseLoot = function() closed = closed + 1 fire("LOOT_CLOSED") end
	-- { slots, the event's auto-loot flag, the setting, its key held, Fast loot, closes, what }
	local cases = {
		{ {}, true, true, false, true, 1, "empty, auto looted" },
		{ { {} }, true, true, false, true, 0, "one slot left" },
		{ {}, false, true, false, true, 0, "opened by hand with the setting on and the key let go" },
		{ {}, nil, true, false, true, 0, "no word from the game on auto loot" },
		{ {}, true, true, true, true, 0, "the key held: inspecting" },
		{ {}, true, true, false, false, 0, "Fast loot off" },
	}
	for _, c in ipairs(cases) do
		fastStubs(c[3], c[4])
		leaderIn("Elya", "Nyra")
		HB.SetOption("fasterLoot", c[5])
		W.lootSlots, closed = c[1], 0
		fire("LOOT_OPENED", c[2], false)
		eq(closed, c[6], c[7])
		fire("LOOT_CLOSED")
		-- the same at LOOT_READY, which comes before the game's window is asked to show
		W.now = (W.now or 0) + 1
		closed = 0
		fire("LOOT_READY", c[2])
		eq(closed, c[6], c[7] .. ", at LOOT_READY")
		fire("LOOT_CLOSED")
	end
	-- an empty one right after another window, inside the gap a repeated LOOT_READY is dropped in
	fastStubs(true, false)
	leaderIn("Elya", "Nyra")
	W.lootSlots, W.looted, closed = { {} }, {}, 0
	W.now = (W.now or 0) + 1
	fire("LOOT_READY", true)
	eq(closed, 0, "something in it: looted, not closed")
	eq(#W.looted, 1, "its slot taken")
	fire("LOOT_CLOSED")
	W.lootSlots = {}
	fire("LOOT_READY", true)
	eq(closed, 1, "the empty one closes within the gap too")
	fastStubs(true, false)
	leaderIn("Elya", "Nyra")
	GetNumLootItems = function() return nil end
	closed = 0
	fire("LOOT_OPENED", true, false)
	eq(closed, 0, "a count that cannot be read")
	CloseLoot = nil
end)

-- ---------------------------------------------------------------- the loot window reading (temporary)
local function reading(fn)
	W.printed = {}
	fn()
	local out = {}
	for _, m in ipairs(W.printed) do out[#out + 1] = (m:gsub("^|c%x+HaploBox|r ", "")) end
	return out
end

-- the game's loot frame as far as the reading looks at it
local function lootFrame(shown, alpha, showing, hiding)
	local f = { shown = shown, alpha = alpha }
	function f:IsShown() return self.shown end
	function f:GetAlpha() return self.alpha end
	f.ShowAnim = { playing = showing, IsPlaying = function(self) return self.playing end }
	f.HideAnim = { playing = hiding, IsPlaying = function(self) return self.playing end }
	return f
end

test("the loot window reading: off prints nothing; on prints each loot event with the game's window as it is", function()
	fastStubs(true, false)
	leaderIn("Elya", "Nyra")
	W.lootSlots = {}
	CloseLoot = function() end
	LootFrame = lootFrame(false, 1, false, false)
	eq(#reading(function() fire("LOOT_READY", true) fire("LOOT_OPENED", true, false) fire("LOOT_CLOSED") end), 0, "off: silent")
	local on = reading(function() SlashCmdList.HAPLOBOX("lootprobe") end)
	eq(on[1]:find("is on:", 1, true) ~= nil, true, "says it is on")
	W.now = W.now + 1
	local watches = #(W.tickers or {})
	local lines = reading(function()
		fire("LOOT_READY", true)
		W.now = W.now + 0.05
		LootFrame.shown, LootFrame.ShowAnim.playing = true, true
		fire("LOOT_OPENED", true, false)
		LootFrame.ShowAnim.playing, LootFrame.HideAnim.playing = false, true
		fire("LOOT_CLOSED")
	end)
	eq(lines[1], "lootprobe +0ms LOOT_READY auto=true items=0 window: shown=false alpha=1.00 opening=false closing=false", "ready")
	eq(lines[2], "lootprobe +50ms LOOT_OPENED auto=true items=0 window: shown=true alpha=1.00 opening=true closing=false", "opened")
	eq(lines[3], "lootprobe +50ms LOOT_CLOSED auto=nil items=0 window: shown=true alpha=1.00 opening=false closing=true", "closed")
	eq(#lines, 3, "one line an event")
	eq(#W.tickers, watches + 1, "one watch for the three events")
	-- between events: one line each time the window's state changes, for 0.6 s after the last event
	local tick = W.tickers[#W.tickers]
	eq(#reading(function() W.now = W.now + 0.02 tick.fn() end), 0, "nothing changed: silent")
	LootFrame.alpha = 0.5
	W.now = W.now + 0.03
	eq(reading(function() tick.fn() end)[1], "lootprobe +100ms window: shown=true alpha=0.50 opening=false closing=true", "a change between events")
	LootFrame.shown, LootFrame.HideAnim.playing = false, false
	W.now = W.now + 0.05
	eq(reading(function() tick.fn() end)[1], "lootprobe +150ms window: shown=false alpha=0.50 opening=false closing=false", "hidden")
	eq(tick.cancelled, nil, "still watching inside the time")
	W.now = W.now + 0.6
	LootFrame.alpha = 1
	eq(#reading(function() tick.fn() end), 0, "past the time: silent")
	eq(tick.cancelled, true, "and the watch ends by itself")
	-- no loot frame, a value that cannot be read, off again
	LootFrame = nil
	W.now = W.now + 1
	eq(reading(function() fire("LOOT_READY", true) end)[1], "lootprobe +0ms LOOT_READY auto=true items=0 window: none", "no frame")
	LootFrame = lootFrame(true, 1, false, false)
	LootFrame.GetAlpha = function() error("no") end
	LootFrame.ShowAnim = nil
	W.now = W.now + 1
	eq(reading(function() fire("LOOT_READY", true) end)[1], "lootprobe +0ms LOOT_READY auto=true items=0 window: shown=true alpha=? opening=? closing=false", "unreadable")
	local off = reading(function() SlashCmdList.HAPLOBOX("lootprobe") end)
	eq(off[1]:find("is off", 1, true) ~= nil, true, "says it is off")
	eq(W.tickers[#W.tickers].cancelled, true, "off ends the watch")
	eq(#reading(function() fire("LOOT_READY", true) fire("LOOT_CLOSED") end), 0, "off again: silent")
	LootFrame, CloseLoot = nil, nil
end)

test("faster loot follows the auto loot setting and its key, both ways", function()
	local cases = {
		{ true, false, "3,1", "setting on" },
		{ true, true, "", "setting on, key held: inspecting, nothing taken" },
		{ false, true, "3,1", "setting off, key held: auto loot" },
		{ false, false, "", "setting off" },
	}
	for _, c in ipairs(cases) do
		fastStubs(c[1], c[2])
		leaderIn("Elya", "Nyra")
		fire("LOOT_READY", c[1])
		eq(table.concat(W.looted, ","), c[3], c[4])
		advance(1)
	end
end)

test("faster loot off, an unreadable setting, or a second ready at once: nothing more taken", function()
	fastStubs(true, false)
	leaderIn("Elya", "Nyra")
	fire("LOOT_READY", true)
	fire("LOOT_READY", true)
	eq(table.concat(W.looted, ","), "3,1", "one pass for both")
	advance(0.5)
	fire("LOOT_READY", true)
	eq(#W.looted, 4, "a later ready gets its pass")
	advance(1)
	W.looted = {}
	C_CVar.GetCVarBool = function() return nil end
	fire("LOOT_READY", true)
	eq(#W.looted, 0, "setting unreadable")
	C_CVar.GetCVarBool = function() return true end
	advance(1)
	HB.SetOption("fasterLoot", false)
	fire("LOOT_READY", true)
	eq(#W.looted, 0, "off")
end)

-- ---------------------------------------------------------------- loot prompts
-- the game's loot window and roll frames: a click on an item or a roll button calls
-- LootSlot or RollOnLoot, which for a bind-on-pickup item asks at once (inside the call)
local function promptStubs()
	W.confirmed, W.rolled = {}, {}
	local registry = {}
	EventRegistry = {
		RegisterCallback = function(_, name, fn) registry[name] = fn end,
		TriggerEvent = function(_, name) if registry[name] then registry[name]() end end,
	}
	LootFrame = {}
	LootSlot = function(i)
		if W.quiet then return end   -- an item that asks nothing
		W.popup = { which = "LOOT_BIND", data = i }
		fire("LOOT_BIND_CONFIRM", i)
	end
	ConfirmLootSlot = function(i) table.insert(W.confirmed, i) end
	RollOnLoot = function(id, kind)
		if W.quiet then return end
		W.popup = { which = "CONFIRM_LOOT_ROLL", data = id }
		fire("CONFIRM_LOOT_ROLL", id, kind)
	end
	ConfirmLootRoll = function(id, kind) table.insert(W.rolled, id .. ":" .. kind) end
	IsShiftKeyDown = function() return W.shift == true end
	for i = 1, 4 do
		local frame = CreateFrame("Frame", "GroupLootFrame" .. i)
		frame.LootButtonContainer = {}
		for key, id in pairs({ NeedButton = 1, PassButton = 0, GreedButton = 2, TransmogButton = 4 }) do
			local b = CreateFrame("Button")
			b.GetID = function() return id end
			b:SetScript("OnClick", function(self) RollOnLoot(frame.rollID, self:GetID()) end)
			frame.LootButtonContainer[key] = b
		end
	end
end

-- the game's loot window: a click on the item in slot i
local function clickItem(i)
	LootFrame.selectedSlot = i
	LootSlot(i)
	EventRegistry:TriggerEvent("LootFrame.ItemLooted")
end

-- the game's roll frame n showing roll id, and a click on its button
local function clickRoll(n, id, key)
	local frame = _G["GroupLootFrame" .. n]
	frame.rollID = id
	local b = frame.LootButtonContainer[key]
	for _, fn in ipairs({ b.scripts.OnClick, unpack(b.hooks and b.hooks.OnClick or {}) }) do fn(b) end
end

local function startPrompts(db)
	promptStubs()
	party("Elya", "Nyra")
	login(db or { lootConfirm = true }, standardTeam("Haplo"))
end

test("loot prompts: off by default, the game asks", function()
	startPrompts({})
	fire("LOOT_OPENED", false)
	clickItem(2)
	clickRoll(1, 7, "NeedButton")
	advance(0)
	eq(#W.confirmed + #W.rolled, 0, "nothing answered")
end)

test("loot prompts: my own click on an item and on a roll button are confirmed and their question hidden", function()
	startPrompts()
	fire("LOOT_OPENED", false)
	clickItem(2)
	advance(0)
	eq(table.concat(W.confirmed, ","), "2", "the item I clicked")
	eq(W.popup, nil, "its question hidden")
	clickRoll(1, 7, "NeedButton")
	advance(0)
	eq(table.concat(W.rolled, ","), "7:1", "the roll I clicked, with its kind")
	eq(W.popup, nil, "its question hidden")
end)

test("loot prompts: an empty auto-loot window closed at once counts as closed, so no question is answered after it", function()
	startPrompts({ lootConfirm = true, fasterLoot = true })
	C_CVar = C_CVar or {}
	C_CVar.GetCVarBool = function(k) if k == "autoLootDefault" then return true end end
	IsModifiedClick = function() return false end
	GetNumLootItems = function() return 0 end
	CloseLoot = function() fire("LOOT_CLOSED") end
	fire("LOOT_OPENED", true, false)
	clickItem(2)
	advance(0)
	eq(#W.confirmed, 0, "the window is closed")
	W.now = W.now + 1
	fire("LOOT_READY", true)
	clickItem(2)
	advance(0)
	eq(#W.confirmed, 0, "closed at LOOT_READY: closed as well")
	CloseLoot = nil
end)

test("loot prompts: Shift held, the game asks, and that question stays", function()
	startPrompts()
	clickRoll(1, 7, "NeedButton")
	W.shift = true
	clickRoll(2, 8, "GreedButton")
	advance(0)
	eq(table.concat(W.rolled, ","), "7:1", "only the roll without Shift")
	eq(W.popup and W.popup.data, 8, "the Shift roll's question stays")
end)

test("loot prompts: a call that is not the game's buttons or my auto loot is left to the player", function()
	startPrompts()
	fire("LOOT_OPENED", false)
	LootSlot(3)          -- another addon
	RollOnLoot(9, 1)
	advance(0)
	eq(#W.confirmed + #W.rolled, 0, "nothing answered")
end)

test("loot prompts: my faster auto loot is mine, also before the loot window opens", function()
	startPrompts({ lootConfirm = true, fasterLoot = true })
	W.cvarAutoLoot, W.autoLootKey = true, false
	C_CVar = C_CVar or {}
	C_CVar.GetCVarBool = function(k) if k == "autoLootDefault" then return W.cvarAutoLoot end end
	IsModifiedClick = function(k) return k == "AUTOLOOTTOGGLE" and W.autoLootKey or false end
	GetNumLootItems = function() return 1 end
	GetLootSlotInfo = function() return 1, "item", 1, nil, 4, false end
	fire("LOOT_READY", true)
	advance(0)
	eq(table.concat(W.confirmed, ","), "1", "confirmed")
end)

test("loot prompts: a click that raised no question authorises nothing later", function()
	startPrompts()
	fire("LOOT_OPENED", false)
	W.quiet = true   -- the game's clicks ask nothing
	clickItem(2)
	clickRoll(1, 10, "NeedButton")
	W.quiet = false
	advance(1)
	LootSlot(2)          -- another addon, later, same window
	RollOnLoot(10, 1)
	advance(0)
	eq(#W.confirmed + #W.rolled, 0, "nothing answered")
end)

test("loot prompts: another roll kind than the click, or a window that closed before the answer, is left to the player", function()
	startPrompts()
	fire("LOOT_OPENED", false)
	-- the game's question is for greed while the click was need
	local frame = GroupLootFrame1
	frame.rollID = 11
	RollOnLoot(11, 2)
	for _, fn in ipairs(frame.LootButtonContainer.NeedButton.hooks.OnClick) do fn(frame.LootButtonContainer.NeedButton) end
	advance(0)
	eq(#W.rolled, 0, "another kind")
	clickItem(2)
	fire("LOOT_CLOSED")
	fire("LOOT_OPENED", false)
	advance(0)
	eq(#W.confirmed, 0, "the old window's question is not answered")
	fire("LOOT_CLOSED")
	clickItem(6)
	advance(0)
	eq(#W.confirmed, 0, "no loot window open")
end)

test("loot prompts: switched off before the answer, nothing is answered", function()
	startPrompts()
	fire("LOOT_OPENED", false)
	clickItem(2)
	clickRoll(1, 7, "NeedButton")
	HB.SetOption("lootConfirm", false)
	advance(0)
	eq(#W.confirmed + #W.rolled, 0, "nothing answered")
end)

test("loot prompts: in one frame, another addon's question is not answered by a later click that asked nothing", function()
	startPrompts()
	fire("LOOT_OPENED", false)
	LootSlot(2)          -- another addon: the game asks
	W.quiet = true
	clickItem(2)         -- the game's click on the same slot asks nothing
	RollOnLoot(7, 1)
	clickRoll(1, 7, "NeedButton")
	W.quiet = false
	RollOnLoot(8, 1)     -- an addon's roll asks, then a quiet click on it
	W.quiet = true
	clickRoll(2, 8, "NeedButton")
	W.quiet = false
	advance(0)
	eq(#W.confirmed + #W.rolled, 0, "nothing answered")
end)

test("loot prompts: a newer question with Shift held cancels the pending answer", function()
	startPrompts()
	fire("LOOT_OPENED", false)
	clickItem(2)
	W.shift = true
	fire("LOOT_BIND_CONFIRM", 2)
	advance(0)
	eq(#W.confirmed, 0, "the player answers")
end)
