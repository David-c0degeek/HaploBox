-- Free-for-all loot for the team: the leader sets free for all when only the team is
-- in the group and switches to group loot when someone else joins, unless the leader
-- picked the method by hand (Blizzard's menu or /hb ffa). Setting autoFFA.
-- Full bags: an auto loot that cannot take everything closes the loot window, so the
-- toon is not left looting while the team moves on. Setting closeLootWhenFull.
-- Faster auto loot: when auto loot applies, every slot is taken at once as soon as the
-- loot is ready, without waiting for the loot window. Setting fasterLoot. The game's
-- own prompts (bind on pickup, rolls) stay the game's.
local HB = HaploBox

local M = HB.NewModule("loot", {
	title = "Free-for-all loot",
	defaults = {
		autoFFA = true,  -- leader sets free-for-all loot when the group changes
		closeLootWhenFull = true,  -- close an auto loot window the bags have no room for
		fasterLoot = true,  -- take every slot at once when auto loot applies
	},
	options = {
		group = {
			{ "autoFFA", "toggle", "Free-for-all loot for the team only, group loot when someone else joins", who = "leader" },
			{ "closeLootWhenFull", "toggle", "Close the loot window when my bags are full",
				help = "Auto loot takes what fits; the rest stays where it was and the window closes, so this character is not left looting." },
			{ "fasterLoot", "toggle", "Faster auto loot: take everything at once",
				help = "When auto loot applies (the game's auto loot setting, or holding its key with it off), every item is taken at once. Bind-on-pickup and roll prompts stay the game's." },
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

-- ---------------------------------------------------------------- full bags and faster loot
-- A token for the open auto loot window, nil when none is open. A fast pass at
-- LOOT_READY makes it first (fromReady); the window's own auto LOOT_OPENED then keeps
-- that one, and any other open gets a new token (none when opened by hand), so an old
-- close never hits a new window or one the game opened for looting by hand.
local lootWindow
local function onLootOpened(autoLoot)
	local w = lootWindow
	if autoLoot and w and w.fromReady and not w.opened then
		w.opened = true
	else
		lootWindow = autoLoot and { opened = true } or nil
	end
end
local function onLootClosed() lootWindow = nil end

-- Does auto loot apply now: the game's setting, turned around while its key is
-- held. nil when either cannot be read.
local function autoLootNow()
	local get = (C_CVar and C_CVar.GetCVarBool) or GetCVarBool
	if not (get and IsModifiedClick) then return nil end
	local ok1, on = pcall(get, "autoLootDefault")
	local ok2, held = pcall(IsModifiedClick, "AUTOLOOTTOGGLE")
	if not (ok1 and ok2) or type(on) ~= "boolean" or type(held) ~= "boolean" then return nil end
	return on ~= held
end

local lastPass = -math.huge
local FAST_GAP = 0.3   -- LOOT_READY can come twice for one window
local function onLootReady()
	if not HB.db.fasterLoot or autoLootNow() ~= true then return end
	local now = GetTime()
	if now - lastPass < FAST_GAP then return end
	lastPass = now
	if not lootWindow then lootWindow = { fromReady = true } end
	local ok, n = pcall(GetNumLootItems)
	if not ok or type(n) ~= "number" then return end
	for i = n, 1, -1 do
		local okInfo, _, _, _, _, _, locked = pcall(GetLootSlotInfo, i)
		if okInfo and not (HB.secret(locked) or locked) then pcall(LootSlot, i) end
	end
end
local function onUIError(_, msg)
	local w = lootWindow
	if not (w and not w.closing and HB.db.closeLootWhenFull) then return end
	if HB.secret(msg) or type(msg) ~= "string" or type(ERR_INV_FULL) ~= "string" or msg ~= ERR_INV_FULL then return end
	w.closing = true
	-- a moment for the other slots of the same auto loot
	C_Timer.After(0.3, function()
		if lootWindow ~= w or not HB.db.closeLootWhenFull then return end
		HB.print("bags full: the rest of the loot stays where it was")
		CloseLoot()
	end)
end

function M:OnEnable()
	self:RegisterEvent("LOOT_READY", onLootReady)
	self:RegisterEvent("LOOT_OPENED", onLootOpened)
	self:RegisterEvent("LOOT_CLOSED", onLootClosed)
	self:RegisterEvent("UI_ERROR_MESSAGE", onUIError)
	self:RegisterSlash("ffa", function() setFFA(false) end, "- set free-for-all loot (group leader only); HaploBox then leaves it alone")
	self:RegisterEvent("PARTY_LOOT_METHOD_CHANGED", onLootChange)
	-- the crown moved (for example handed over with the HaploBox lead): the new party
	-- leader runs its loot check
	self:RegisterEvent("PARTY_LEADER_CHANGED", onLootChange)
	self:RegisterEvent("GROUP_ROSTER_UPDATE", onRoster)
	HB.ScheduleLootCheck = scheduleLootCheck
end
