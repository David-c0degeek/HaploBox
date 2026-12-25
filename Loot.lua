-- Free-for-all loot for the team: the leader sets free for all when only the team is
-- in the group and switches to group loot when someone else joins, unless the leader
-- picked the method by hand (Blizzard's menu or /hb ffa). Setting autoFFA.
-- Faster auto loot: when auto loot applies, every slot is taken at once as soon as the
-- loot is ready, without waiting for the loot window. Setting fasterLoot.
-- Loot prompts: the game's bind-on-pickup question for an item and for a roll is
-- answered for you, only for the item or roll this character's own click (or its own
-- auto loot) just asked for; hold Shift to see the question. Setting lootConfirm.
local HB = HaploBox

local M = HB.NewModule("loot", {
	home = "bags",
	title = "Loot",
	help = "Free-for-all loot while only the team is grouped, faster auto loot and the bind-on-pickup questions for loot you took.",
	defaults = {
		autoFFA = true,  -- leader sets free-for-all loot when the group changes
		fasterLoot = true,  -- take every slot at once when auto loot applies
		lootConfirm = false,  -- answer the bind-on-pickup questions for my own loot and rolls
	},
	options = {
		group = {
			{ "autoFFA", "toggle", "Free-for-all loot for the team only, group loot when someone else joins", who = "leader" },
			{ "fasterLoot", "toggle", "Faster auto loot: take everything at once",
				help = "When auto loot applies (the game's auto loot setting, or holding its key with it off), every item is taken at once." },
			{ "lootConfirm", "toggle", "Confirm bind-on-pickup loot and rolls",
				help = "The game's \"will bind to you\" question is answered for the item or roll you just clicked (or auto looted) yourself; hold Shift to see it. The questions when selling or mailing an item stay." },
		},
	},
})

-- lootLastSet: the method HaploBox last asked for; lootApplied: the game has shown
-- it since. lootSeen: the method the last check saw. lootByHand: the leader picked
-- a method since (Blizzard's menu or /hb ffa); HaploBox then leaves the method
-- alone until the group ends or turns team-only with a new roster.
local lootLastSet, lootApplied, lootSeen, lootByHand = nil, false, nil, false

-- Asks the game for a loot method. The result is checked a moment later, because a
-- call that does not fail can still be turned down by the server.
local function setLootMethod(method, quiet)
	local label = HB.LOOT_NAMES[method]
	if not IsInGroup() then if not quiet then HB.print("not in a group") end return end
	if UnitIsGroupLeader and not UnitIsGroupLeader("player") then
		if not quiet then HB.print("only the group leader can change the loot method") end
		return
	end
	if HB.LootMethod() == method then
		if not quiet then HB.print("loot is already " .. label) end
		return true  -- nothing to ask for, but the request was allowed
	end
	local tries = {}
	local enum = Enum and Enum.LootMethod and Enum.LootMethod[HB.LOOT_ENUM[method]]
	if C_PartyInfo and C_PartyInfo.SetLootMethod then
		if enum ~= nil then tries[#tries + 1] = function() return C_PartyInfo.SetLootMethod(enum) end end
		tries[#tries + 1] = function() return C_PartyInfo.SetLootMethod(method) end
	end
	if SetLootMethod then tries[#tries + 1] = function() return SetLootMethod(method) end end
	for i, fn in ipairs(tries) do
		local ok, r = pcall(fn)
		HB.debug("SetLootMethod " .. method .. " try " .. i .. ": " .. tostring(ok) .. " " .. tostring(r))
		if ok and r ~= false then
			lootLastSet, lootApplied = method, false
			C_Timer.After(1.5, function()
				local now = HB.LootMethod()
				if now == method then
					if lootLastSet == method then lootApplied = true end
					HB.print("loot set to " .. label)
				elseif now == nil then
					HB.print("asked for " .. label .. "; this client cannot show whether it changed")
				else
					HB.print("|cffffaa00could not set loot to " .. label .. "|r (it is " .. (HB.LOOT_NAMES[now] or now) .. ")")
				end
			end)
			return true
		end
	end
	HB.print("|cffffaa00this client cannot change the loot method to " .. label .. "|r")
end

local function outsiderText(outsiders)
	local names = {}
	for i, n in ipairs(outsiders) do names[i] = HB.ShortName(n) end
	return table.concat(names, ", ")
end

-- /hb ffa: the leader's own choice, so it works with outsiders in the group too
-- (with a warning) and the automatic switch to group loot leaves it alone.
local function setFFA(quiet)
	local status, _, outsiders = HB.GroupStatus()
	if status == "mixed" and not quiet then
		HB.print("|cffffaa00note:|r " .. outsiderText(outsiders) .. " is not in the team and can loot freely too")
	end
	local ok = setLootMethod("freeforall", quiet)
	if ok then lootByHand = true end
	return ok
end

-- Runs after roster, team and loot method changes, on the leader with
-- "Free-for-all loot" on. Team only: free for all, once per new roster or team, so
-- a method chosen by hand stays until the group or team changes. Someone outside
-- the team: free for all becomes group loot, unless the leader picked the method
-- by hand. Unknown names: look again shortly.
local lootToken, lootDoneKey, lootRetries, lootKeptKey = nil, nil, 0, nil
local scheduleLootCheck
local function checkLoot()
	if not IsInGroup() then lootDoneKey, lootKeptKey = nil, nil return end
	if not (HB.db and HB.db.autoFFA and HB.IAmLeader()) then
		HB.debug("loot check skipped: " .. (HB.db and HB.db.autoFFA and "not the HaploBox leader" or "Free-for-all loot is off"))
		return
	end
	if UnitIsGroupLeader and not UnitIsGroupLeader("player") then
		HB.debug("loot check skipped: not the group leader in the game")
		return
	end
	local status, key, outsiders = HB.GroupStatus()
	if status == "uncertain" then
		lootRetries = lootRetries + 1
		if lootRetries <= 15 then scheduleLootCheck(2)
		else HB.debug("loot check gave up: group names still unknown (" .. GetNumGroupMembers() .. " members)") end
		return
	end
	lootRetries = 0
	local m = HB.LootMethod()
	-- A change HaploBox did not ask for is the leader's own. A request the server
	-- has not applied yet does not count as one.
	if lootLastSet then
		if m == lootLastSet then lootApplied = true
		elseif m and lootApplied then lootByHand = true end
	elseif m and lootSeen and m ~= lootSeen then
		lootByHand = true
	end
	lootSeen = m
	HB.debug("loot check: " .. status .. ", method " .. tostring(m) .. (lootByHand and ", set by hand" or ""))
	if status == "mixed" then
		lootDoneKey = nil
		if m == "freeforall" and not lootByHand then
			HB.print(outsiderText(outsiders) .. " is not in the team: switching free for all to group loot")
			setLootMethod("group", true)
		elseif m == "freeforall" and lootKeptKey ~= key then
			lootKeptKey = key
			HB.print(outsiderText(outsiders) .. " is not in the team; free for all stays because you set it yourself")
		end
		return
	end
	lootKeptKey = nil
	local teamKey = key .. "|" .. tostring(HB.Norm(HB.Leader()))
	for _, n in ipairs(HaploBoxTeam.order or {}) do teamKey = teamKey .. "," .. tostring(HB.Norm(n)) end
	if lootDoneKey == teamKey then return end
	lootDoneKey, lootByHand = teamKey, false
	if m ~= "freeforall" then setLootMethod("freeforall", true) end
end

-- A delayed check looks at the group again when it runs; only the newest one runs.
function scheduleLootCheck(delay)
	local token = {}
	lootToken = token
	C_Timer.After(delay or 1, function()
		if lootToken ~= token then return end
		lootToken = nil
		checkLoot()
	end)
end

local function onLootChange()
	if IsInGroup() then scheduleLootCheck(1) end
end

-- The loot check is safe to repeat (see checkLoot).
local function onRoster()
	lootRetries = 0
	if IsInGroup() then
		scheduleLootCheck(1)
	else
		lootDoneKey, lootToken = nil, nil  -- a new group gets free for all again
		lootLastSet, lootApplied, lootSeen, lootByHand = nil, false, nil, false
		lootKeptKey = nil
	end
end

-- ---------------------------------------------------------------- loot prompt state
-- The game asks inside the call that took the item or roll (the events are
-- synchronous). Each LootSlot or RollOnLoot call, whoever makes it, is delimited by a
-- post-hook that pairs it with the question it raised (or none); the game's own button
-- then reports its click right after its call, and only that call's question becomes
-- this character's own. HaploBox's faster loot pass marks its own calls itself. A
-- question lives one frame. prompts: slot -> { session, mine }; rollPrompts: id -> { kind, mine }.
-- A loot session ends when the loot window closes.
local prompts, rollPrompts, lootSession, fastSlot = {}, {}, 0, nil
local raised, raisedRoll       -- the question raised by the call still running
local lastCall, lastRoll       -- the last finished call and its question

-- ---------------------------------------------------------------- faster loot
-- Is a loot window open (or a fast pass about to open one): the loot prompts answer
-- only then. Closing the window ends the loot session (the prompts belong to one).
local lootOpen = false
-- ---------------------------------------------------------------- the loot window reading (temporary)
-- /hb lootprobe prints each loot event and what the game's loot window does around it:
-- shown, alpha, and whether its opening or closing animation plays. Reads only.
local probing, probeBase, probeUntil, probeTicker, probeLast
local PROBE_WATCH = 0.6   -- the window's animations last 0.1 s each; watched well past them

local function probeValue(obj, method, fmt)
	if type(obj) ~= "table" or type(obj[method]) ~= "function" then return "?" end
	local v = HB.Call(obj[method], obj)
	if v == nil then return "?" end
	return fmt and type(v) == "number" and fmt:format(v) or tostring(v)
end

-- blizzard: loot-clicks
local function probeWindow()
	local f = rawget(_G, "LootFrame")
	if not f then return "none" end
	return ("shown=%s alpha=%s opening=%s closing=%s"):format(probeValue(f, "IsShown"),
		probeValue(f, "GetAlpha", "%.2f"), probeValue(f.ShowAnim, "IsPlaying"), probeValue(f.HideAnim, "IsPlaying"))
end

-- what: the event part of the line, empty for a change between events
local function probeLine(what)
	HB.print(("lootprobe +%.0fms %swindow: %s"):format((GetTime() - probeBase) * 1000, what, probeLast))
end

local function probeStop()
	if probeTicker then probeTicker:Cancel() end
	probeTicker = nil
end

-- Times count from the last LOOT_READY. After each event the window is read every frame
-- for PROBE_WATCH and printed when it changed.
local function probeEvent(event, autoLoot)
	if not probing then return end
	local now = GetTime()
	if event == "LOOT_READY" or not probeBase then probeBase = now end
	probeLast = probeWindow()
	probeLine(("%s auto=%s items=%s "):format(event, HB.secret(autoLoot) and "secret" or tostring(autoLoot),
		tostring(HB.Read("number", GetNumLootItems))))
	probeUntil = now + PROBE_WATCH
	probeTicker = probeTicker or C_Timer.NewTicker(0, function()
		if GetTime() > probeUntil then return probeStop() end
		local state = probeWindow()
		if state ~= probeLast then
			probeLast = state
			probeLine("")
		end
	end)
end

local function probeToggle()
	probing = not probing
	probeBase = nil
	if not probing then probeStop() end
	HB.print("The loot window reading is " .. (probing and "on: loot three mobs with nothing on them, then type it again" or "off"))
end

local function onLootClosed()
	probeEvent("LOOT_CLOSED")
	lootOpen = false
	lootSession = lootSession + 1
	prompts = {}
end

-- Does auto loot apply now: the game's setting, turned around while its key is
-- held. nil when either cannot be read.
local function autoLootNow()
	if not IsModifiedClick then return nil end
	local on = HB.CVarBool("autoLootDefault")
	local ok2, held = pcall(IsModifiedClick, "AUTOLOOTTOGGLE")
	if on == nil or not ok2 or type(held) ~= "boolean" then return nil end
	return on ~= held
end

-- An auto-loot window with nothing in it would stay until closed by hand: the game shows its
-- loot window for an empty list too. Closed only when the game says this window was auto
-- looted, so one opened by hand to look stays. True when it closed.
-- blizzard: loot-clicks
local function closeEmpty(autoLoot)
	if autoLoot == true and HB.db.fasterLoot and autoLootNow() == true
		and HB.Read("number", GetNumLootItems) == 0 then
		CloseLoot()
		return true
	end
end

local function onLootOpened(autoLoot)
	probeEvent("LOOT_OPENED", autoLoot)
	lootOpen = true   -- before the close: its LOOT_CLOSED may come at once
	closeEmpty(autoLoot)
end

local lastPass = -math.huge
local FAST_GAP = 0.3   -- LOOT_READY can come twice for one window
local function onLootReady(autoLoot)
	probeEvent("LOOT_READY", autoLoot)
	if not HB.db.fasterLoot or autoLootNow() ~= true then return end
	-- LOOT_READY comes before LOOT_OPENED, on which the game's window shows itself: an
	-- empty list is closed here so that window does not show first. Before the gap below
	-- and before lootOpen: its LOOT_CLOSED may come inside the call.
	if closeEmpty(autoLoot) then return end
	local now = GetTime()
	if now - lastPass < FAST_GAP then return end
	lastPass = now
	lootOpen = true
	local ok, n = pcall(GetNumLootItems)
	if not ok or type(n) ~= "number" then return end
	for i = n, 1, -1 do
		local okInfo, _, _, _, _, _, locked = pcall(GetLootSlotInfo, i)
		if okInfo and not (HB.secret(locked) or locked) then
			fastSlot = i   -- a question during this call is for our own auto loot
			pcall(LootSlot, i)
			fastSlot = nil
		end
	end
end
-- ---------------------------------------------------------------- loot prompts
-- Each question is answered a frame later, once the game's button has had its say; a
-- window closed meanwhile, a newer question with Shift held or the switch turned off
-- ends it.
local function onLootBind(slot)
	if not HB.db.lootConfirm or IsShiftKeyDown() then
		prompts[slot] = nil
		return
	end
	local p = { session = lootSession, mine = fastSlot == slot }
	prompts[slot], raised = p, p
	C_Timer.After(0, function()
		if prompts[slot] ~= p then return end
		prompts[slot] = nil
		if not (p.mine and HB.db.lootConfirm and lootOpen and p.session == lootSession) then return end
		ConfirmLootSlot(slot)
		if StaticPopup_Hide then StaticPopup_Hide("LOOT_BIND", slot) end
	end)
end

local function onLootRoll(id, rollType)
	if not HB.db.lootConfirm or IsShiftKeyDown() then
		rollPrompts[id] = nil
		return
	end
	local p = { kind = rollType }
	rollPrompts[id], raisedRoll = p, p
	C_Timer.After(0, function()
		if rollPrompts[id] ~= p then return end
		rollPrompts[id] = nil
		if not (p.mine and HB.db.lootConfirm) then return end
		ConfirmLootRoll(id, rollType)
		if StaticPopup_Hide then StaticPopup_Hide("CONFIRM_LOOT_ROLL", id) end
	end)
end

-- the game's loot window reports its own click on a slot right after its LootSlot call
-- (LootFrame.ItemLooted with LootFrame.selectedSlot)
local function clicked(slot)
	local c = lastCall
	lastCall = nil
	if c and c.prompt and c.slot == slot then c.prompt.mine = true end
end

-- blizzard: loot-clicks
local function watchClicks()
	hooksecurefunc("LootSlot", function(slot)
		lastCall, raised = { slot = slot, prompt = raised }, nil
	end)
	hooksecurefunc("RollOnLoot", function(id, kind)
		lastRoll, raisedRoll = { id = id, kind = kind, prompt = raisedRoll }, nil
	end)
	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("LootFrame.ItemLooted", function()
			clicked(LootFrame and LootFrame.selectedSlot)
		end, M)
	end
	for i = 1, 4 do
		local frame = _G["GroupLootFrame" .. i]
		local box = frame and frame.LootButtonContainer
		for _, key in ipairs({ "NeedButton", "PassButton", "GreedButton", "TransmogButton" }) do
			local b = box and box[key]
			if b then
				b:HookScript("OnClick", function(self)
					local c = lastRoll
					lastRoll = nil
					if c and c.prompt and c.id == frame.rollID and c.kind == self:GetID() then c.prompt.mine = true end
				end)
			end
		end
	end
end

function M:OnEnable()
	self:RegisterCallback("SettingChanged", function(key, value)
		if key == "autoFFA" and value then scheduleLootCheck(0.5) end
	end)
	self:RegisterEvent("LOOT_READY", onLootReady)
	self:RegisterEvent("LOOT_BIND_CONFIRM", onLootBind)
	self:RegisterEvent("CONFIRM_LOOT_ROLL", onLootRoll)
	self:RegisterEvent("LOOT_OPENED", onLootOpened)
	self:RegisterEvent("LOOT_CLOSED", onLootClosed)
	watchClicks()
	self:RegisterSlash("lootprobe", probeToggle, "- print what the game's loot window does at each loot (temporary)")
	self:RegisterSlash("ffa", function() setFFA(false) end, "- set free-for-all loot (group leader only); HaploBox then leaves it alone")
	self:RegisterEvent("PARTY_LOOT_METHOD_CHANGED", onLootChange)
	-- the crown moved (for example handed over with the HaploBox lead): the new party
	-- leader runs its loot check
	self:RegisterEvent("PARTY_LEADER_CHANGED", onLootChange)
	self:RegisterEvent("GROUP_ROSTER_UPDATE", onRoster)
	self:RegisterCallback("TeamChanged", function() scheduleLootCheck(1) end)
end
