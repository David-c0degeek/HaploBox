-- Supplies: each team member's conjured water, food and healthstones, on the team
-- frame and as a low-stock warning for the leader. Counts only inform; they never
-- start an action.
--
-- The item tables (items per conjure rank, with the level needed to use them) come
-- from Water Dispenser by Gogo1951, MIT License, Copyright (c) 2026-present Gogo1951:
-- https://github.com/Gogo1951/Water-Dispenser (Data/Camelot/Collections-Camelot.lua).
-- The full license text is in Licenses/Water-Dispenser-LICENSE.txt.
local HB = HaploBox

-- What a conjurer gives each class by default: one stack of each (Water Dispenser's
-- defaults); the owner sets other amounts per class.
local AMOUNTS = { "0", "20", "40", "60" }
local AMOUNT_TEXT = { ["0"] = "none", ["20"] = "20", ["40"] = "40", ["60"] = "60" }
local DEFAULTS = {
	teamShowSupplies = true,  -- team frame: conjured water, food and healthstones per member
	supplyAlert = true,       -- leader: a member who needs water or food is low (below 5) or out
	tradeFill = true,         -- conjurer: Give and Conjure buttons by a trade with a team member
	tradeAutoFill = true,     -- conjurer: fill that trade as soon as it opens
	tradeReserve = "20",      -- mage: water and food of its own kept back (a second Give click goes past it)
}
-- give<Kind><CLASS>: water or food a conjurer gives that class; only classes that need it
local GIVE_CLASSES = {
	Water = { "PALADIN", "HUNTER", "PRIEST", "SHAMAN", "WARLOCK", "DRUID" },
	Food = { "WARRIOR", "ROGUE", "PALADIN", "HUNTER", "PRIEST", "SHAMAN", "WARLOCK", "DRUID" },
}
local giveItems = {}
for _, kind in ipairs({ "Water", "Food" }) do
	for _, class in ipairs(GIVE_CLASSES[kind]) do
		local key = "give" .. kind .. class
		DEFAULTS[key] = "20"
		giveItems[#giveItems + 1] = { key, "cycle", kind .. " for a " .. class:lower(), choices = AMOUNTS,
			range = { 0, 120 }, text = AMOUNT_TEXT,
			help = "What the trade fills in for this class. 20 (one stack) unless you change it; none gives no " .. kind:lower() .. ", also by hand. This character's own, the same in every profile." }
	end
end

-- this toon's own: a window swap that changes the profile keeps them
for key in pairs(DEFAULTS) do
	if key:match("^give") or key == "tradeReserve" then HB.Profiles.AccountKey(key) end
end

local M = HB.NewModule("supplies", {
	shortTitle = "Food & supplies",
	home = "bags",
	title = "Water, food and healthstones",
	help = "Each toon's water, food and healthstones, with a low-stock warning for the leader.",
	defaults = DEFAULTS,
	options = {
		frame = {
			{ "teamShowSupplies", "toggle", "Conjured water, food and healthstones",
				help = "Counted in each character's bags. Amber below 5 and red at 0 for a member who needs it (water: mana users except mages; food: everyone but mages)." },
		},
		group = {
			{ "supplyAlert", "toggle", "Tell me when a member runs low on water or food", who = "leader",
				help = "Below 5 and at 0, once each; only while a mage is in the team." },
			{ "tradeFill", "toggle", "Mage and warlock: Give and Conjure buttons by a trade with a team member",
				help = "Give puts one stack per click (water and food as set per class under Amounts to give, 20 each unless you change it; one healthstone), and one more stack of water or food once they have that; Conjure makes more. When only your reserve is left, a second Give click gives from it anyway, in that trade only. You still accept the trade yourself." },
			{ "tradeAutoFill", "toggle", "Fill the trade as soon as it opens",
				help = "What the member needs goes in by itself, in a rank they can use; Give adds more by hand. Never in combat; you still accept." },
			{ "tradeReserve", "cycle", "Mage: keep this much water and food of my own", choices = { "0", "10", "20", "40" },
				range = { 0 },   -- presets; a profile may hold any other whole number (a big one keeps everything)
				text = { ["0"] = "none", ["10"] = "10", ["20"] = "20", ["40"] = "40" } },
		},
		give = giveItems,
	},
})

-- [itemId] = use level (Water Dispenser's collections, MIT)
local KINDS = {
	water = { [5350] = 1, [2288] = 5, [2136] = 15, [3772] = 25, [8077] = 35, [8078] = 45, [8079] = 55, [231778] = 55 },
	food = { [5349] = 1, [1113] = 5, [1114] = 15, [1487] = 25, [8075] = 35, [8076] = 45, [22895] = 55 },
	stones = {
		[5512] = 1, [19004] = 1, [19005] = 1, [5511] = 12, [19006] = 12, [19007] = 12,
		[5509] = 24, [19008] = 24, [19009] = 24, [5510] = 36, [19010] = 36, [19011] = 36,
		[9421] = 48, [19012] = 48, [19013] = 48,
	},
}
local ORDER = { "water", "food", "stones" }
local LOW = 5

-- classes without mana: they get no water (Water Dispenser's defaults)
local NO_MANA = { WARRIOR = true, ROGUE = true }

-- Does this class need the kind? nil when the class is unknown.
local function needs(class, kind)
	if type(class) ~= "string" then return nil end
	if kind == "water" then return not NO_MANA[class] and class ~= "MAGE" end
	if kind == "food" then return class ~= "MAGE" end
	return false  -- healthstones: one each, no "low"
end

-- My counts, bags only. A kind is unknown (nil) when any of its items cannot be read,
-- so a failed read never looks like running out.
-- An id the client says does not exist (C_Item.DoesItemExistByID false: items of
-- another game version in the list) is skipped; any other failed read stays unknown.
local function counts()
	local getCount = C_Item and C_Item.GetItemCount
	if not getCount then return nil end
	local exists = C_Item and C_Item.DoesItemExistByID
	local out = {}
	for kind, items in pairs(KINDS) do
		local n = 0
		for id in pairs(items) do
			local ok, c = pcall(getCount, id)
			if not ok or type(c) ~= "number" or HB.secret(c) or c < 0 then
				local okE, e = false, nil
				if exists then okE, e = pcall(exists, id) end
				if not (okE and e == false) then n = nil break end
				c = 0   -- not in this client
			end
			n = n + c
		end
		out[kind] = n
	end
	return out.water, out.food, out.stones
end

local function classOf(name) return HB.ClassOf(name) end

-- ---------------------------------------------------------------- team frame text
local ICON = {
	water = "|TInterface\\Icons\\INV_Drink_18:11:11:0:0:64:64:5:59:5:59|t",
	food = "|TInterface\\Icons\\INV_Misc_Food_73CinnamonRoll:11:11:0:0:64:64:5:59:5:59|t",
	stones = "|TInterface\\Icons\\INV_Stone_04:11:11:0:0:64:64:5:59:5:59|t",
}
-- The text after bags and ammo. Known counts only; a kind the member does not need is
-- shown only when they carry some. short: only the kinds that are low or out, for a
-- narrow row (the full counts stay in the unit tooltip and /hb supplies). unit: the
-- row's unit when known, so the class is read from it without a group search.
function HB.SupplyText(name, s, short, unit)
	if not (M.enabled and HB.db.teamShowSupplies and s) then return "" end
	local class = HB.ClassOf(name, unit)
	local parts = {}
	for _, kind in ipairs(ORDER) do
		local n = s[kind]
		if n then
			local need = needs(class, kind)
			local warn = need and n < LOW
			if (n > 0 or need) and (warn or not short) then
				local col = "|cffdddddd"
				if need and n == 0 then col = "|cffff5544" elseif warn then col = "|cffffaa33" end
				parts[#parts + 1] = ICON[kind] .. col .. n .. "|r"
			end
		end
	end
	return table.concat(parts, " ")
end

local NAMES = { water = "Water", food = "Food", stones = "Healthstones" }
local function plainLine(s)
	local parts = {}
	for _, kind in ipairs(ORDER) do
		if s and s[kind] then parts[#parts + 1] = NAMES[kind] .. " " .. s[kind] end
	end
	return #parts > 0 and table.concat(parts, "  ") or nil
end

-- the unit tooltip of a team member: the full counts
local function onUnitTooltip(tip)
	if not (M.enabled and HB.db.teamShowSupplies and tip and tip.GetUnit) then return end
	local ok, _, unit = pcall(tip.GetUnit, tip)
	if not ok or not unit then return end
	local name = HB.UnitIdent(unit)
	if type(name) ~= "string" or HB.secret(name) or not HB.IsTeamName(name) then return end
	local line = plainLine(HB.stats and HB.stats[HB.Norm(name)])
	if line then tip:AddLine(line, 0.8, 0.8, 0.8) end
end

-- /hb supplies: every member's counts
local function command()
	local any = false
	for _, n in ipairs(HB.TeamOrder()) do
		local line = plainLine(HB.stats and HB.stats[HB.Norm(n)])
		HB.print(HB.ShortName(n) .. ": " .. (line or "unknown"))
		any = true
	end
	if not any then HB.print("no team") end
end

-- ---------------------------------------------------------------- leader warning
local function mageInTeam()
	for _, n in ipairs(HB.TeamOrder()) do if classOf(n) == "MAGE" then return true end end
	return false
end

-- Only on a change between two known counts of the same member: 5+ to 1-4 (low),
-- 1+ to 0 (out). The first count we hear never warns; 5+ again re-arms.
local function onStatsChanged(name, s, old)
	if not (HB.db.supplyAlert and HB.IAmLeader() and old) then return end
	local class = classOf(name)
	if not class or not mageInTeam() then return end
	for _, kind in ipairs({ "water", "food" }) do
		local now, was = s[kind], old[kind]
		if needs(class, kind) and now and was then
			if now == 0 and was > 0 then
				HB.print("|cffff4444" .. HB.ShortName(name) .. ": out of " .. kind .. "|r")
				HB.PlaySound("suppliesLow")
			elseif now > 0 and now < LOW and was >= LOW then
				HB.print("|cffffaa33" .. HB.ShortName(name) .. ": " .. kind .. " low (" .. now .. ")|r")
				HB.PlaySound("suppliesLow")
			end
		end
	end
end


-- ---------------------------------------------------------------- trade fill
-- On the conjurer, a trade with a team member out of combat shows a small panel by the
-- trade window. Give: one click puts one stack (split to the amount still needed)
-- into one empty trade slot. Conjure: secure buttons that only conjure. Accepting the
-- trade stays the player's own click. Every click re-checks the trade, the partner,
-- the bag slot and the cursor; nothing happens on its own.
-- How much of a kind this class gets: the class's setting for water and food (20 for a
-- class with no setting of its own), one healthstone.
local STACK = 20
local function giveAmount(class, kind)
	if kind == "stones" then return 1 end
	local v = HB.db["give" .. (kind == "water" and "Water" or "Food") .. class]
	if v == nil then return STACK end
	return math.max(0, math.floor(tonumber(v) or STACK))
end
local function reserve() return math.max(0, math.floor(tonumber(HB.db.tradeReserve) or 20)) end
local CONJURE = {  -- [spellId] = item rank's use level, highest first per kind
	water = { { 468766, 55 }, { 10140, 55 }, { 10139, 45 }, { 10138, 35 }, { 6127, 25 }, { 5506, 15 }, { 5505, 5 }, { 5504, 1 } },
	food = { { 28612, 55 }, { 10145, 45 }, { 10144, 35 }, { 6129, 25 }, { 990, 15 }, { 597, 5 }, { 587, 1 } },
	stones = { { 11730, 48 }, { 11729, 36 }, { 5699, 24 }, { 6202, 12 }, { 6201, 1 } },
}
local MAKES = { MAGE = { "water", "food" }, WARLOCK = { "stones" } }
local TRADE_SLOTS = 6   -- slot 7 is "will not be traded": never used

local trade = { session = 0 }   -- open: session number, partner; pending: a placed stack not yet confirmed
local panel, conjureHandler
local conjureButtons = {}

local myClass = HB.MyClass

local function readable(v) return v ~= nil and not HB.secret(v) end

-- the partner's class and level now; nil when unreadable
local function partner()
	local n = HB.UnitIdent("NPC")
	if type(n) ~= "string" or HB.secret(n) then return nil end
	local okL, lvl = pcall(UnitLevel, "NPC")
	local okC, _, class = pcall(UnitClass, "NPC")
	return n, okL and readable(lvl) and tonumber(lvl) or nil, okC and readable(class) and class or nil
end

local function itemIdOf(link)
	return type(link) == "string" and not HB.secret(link) and tonumber(link:match("item:(%d+)")) or nil
end

-- What is in trade slots 1-6 now: per kind the amount, nil when a slot cannot be read;
-- and the first empty slot.
local function offered()
	local out, empty = { water = 0, food = 0, stones = 0 }, nil
	for slot = 1, TRADE_SLOTS do
		local ok, name, _, qty = pcall(GetTradePlayerItemInfo, slot)
		local okL, link = pcall(GetTradePlayerItemLink, slot)
		if not ok or not okL then return nil end
		if name == nil and link == nil then
			empty = empty or slot
		else
			local id = itemIdOf(link)
			if not id or not readable(qty) or type(qty) ~= "number" then return nil end
			for kind, items in pairs(KINDS) do
				if items[id] then out[kind] = out[kind] + qty end
			end
		end
	end
	return out, empty
end

local function CC() return C_Container or {} end
local function bagSlots(fn)
	for bag = 0, NUM_BAG_SLOTS or 4 do
		local ok, n = pcall(CC().GetContainerNumSlots, bag)
		if ok and type(n) == "number" then
			for slot = 1, n do fn(bag, slot) end
		end
	end
end
local function slotInfo(bag, slot)
	local ok, info = pcall(CC().GetContainerItemInfo, bag, slot)
	if not ok or type(info) ~= "table" then return nil end
	return info.itemID, info.stackCount, info.isLocked
end

-- What I can still give of a kind: unlocked stacks in my bags (a stack in the trade
-- window is locked; a split part is no longer in the bags). nil when a slot cannot be read.
local function spare(kind)
	local n, bad = 0, false
	bagSlots(function(bag, slot)
		local ok, info = pcall(CC().GetContainerItemInfo, bag, slot)
		if not ok then bad = true return end
		if type(info) == "table" and info.itemID and KINDS[kind][info.itemID] then
			if type(info.stackCount) ~= "number" or HB.secret(info.stackCount) then bad = true return end
			if not info.isLocked then n = n + info.stackCount end
		end
	end)
	if bad then return nil end
	return n
end

-- The best stack I carry of this kind for a partner of this level: bag, slot, item, count.
local function bestStack(kind, level)
	local best
	bagSlots(function(bag, slot)
		local id, count, locked = slotInfo(bag, slot)
		local use = id and KINDS[kind][id]
		if use and not locked and type(count) == "number" and count > 0 and use <= level then
			if not best or use > best.use or (use == best.use and count > best.count) then
				best = { bag = bag, slot = slot, id = id, count = count, use = use }
			end
		end
	end)
	return best
end

local function setStatus(text) if panel then panel.status:SetText(text or "") end end

-- Still the trade this click belongs to? Returns the partner's name, level and class.
local function tradeStillValid(session)
	if InCombatLockdown() or not trade.open or trade.session ~= session then return nil end
	local n, lvl, class = partner()
	if not n or HB.Norm(n) ~= HB.Norm(trade.partner) or not HB.IsTeamName(n) then return nil end
	return n, lvl, class
end

local function cursorEmpty() return not (GetCursorInfo and GetCursorInfo()) and not (CursorHasItem and CursorHasItem()) end

-- A placed stack counts once the trade slot shows that item and amount; it counts as
-- not placed once the slot is empty, the cursor empty and the bag slot unlocked.
-- Anything else keeps waiting (a fresh click or event looks again).
local function resolvePending()
	local p = trade.pending
	if not p then return end
	if p.session ~= trade.session then trade.pending = nil return end
	local ok, name, _, qty = pcall(GetTradePlayerItemInfo, p.slot)
	local okL, link = pcall(GetTradePlayerItemLink, p.slot)
	if not ok or not okL then return end
	if itemIdOf(link) == p.id and qty == p.count then
		trade.pending = nil
		trade.advance = p.session   -- auto-fill may take the next step, once
		setStatus("Gave " .. p.count .. (p.extra and " more." or "."))
		return "counted"
	elseif name == nil and link == nil and cursorEmpty() then
		-- only an observed return counts: the same item and its whole count back in its
		-- bag slot, unlocked (a split's remainder alone is not a return)
		local id, n, locked = slotInfo(p.bag, p.bslot)
		if id == p.id and n == p.srcCount and locked == false then
			trade.pending = nil
			setStatus("That stack did not go in: click again.")
			return "returned"
		end
	end
end

-- a split is settled when its bag slot is back (same item, unlocked) and the cursor is empty
local function resolveSplit()
	local w = trade.splitWait
	if not w then return end
	if w.session ~= trade.session then trade.splitWait = nil return end
	local id, count, locked = slotInfo(w.bag, w.slot)
	if id == w.id and count == w.count and not locked and cursorEmpty() then trade.splitWait = nil end
end

-- blizzard: trade-frame
local function tradeWindowShown() return not TradeFrame or (TradeFrame.IsShown and TradeFrame:IsShown()) end

-- One stack (or part of one) of this kind into the empty trade slot. Returns "placed",
-- "none" when no stack in the bags suits the partner's level, or nil with the reason
-- in the status. extra: a stack beyond what the member needs (a hand Give).
local function place(kind, need, lvl, session, empty, extra)
	local st = bestStack(kind, lvl)
	if not st then return "none" end
	-- the bag slot is read again right before the pick-up
	local id, count, locked = slotInfo(st.bag, st.slot)
	if id ~= st.id or count ~= st.count or locked then setStatus("Bags changed: click again.") return end
	local take = math.min(need, count)
	if take < count then
		CC().SplitContainerItem(st.bag, st.slot, take)
	else
		CC().PickupContainerItem(st.bag, st.slot)
	end
	local kindC, curId = nil, nil
	if GetCursorInfo then kindC, curId = GetCursorInfo() end
	if not (CursorHasItem and CursorHasItem()) or kindC ~= "item" or curId ~= st.id then
		-- the split may land later: no more gives until the bags settle
		if take < count then trade.splitWait = { bag = st.bag, slot = st.slot, id = st.id, count = count, session = session } end
		setStatus("Not ready: wait a moment.")
		return
	end
	-- still the same trade, same partner, same empty slot?
	local _, empty2 = offered()
	if not tradeStillValid(session) or empty2 ~= empty then
		ClearCursor()   -- our own pick-up goes back to its bag slot
		setStatus("The trade changed: nothing given.")
		return
	end
	trade.pending = { slot = empty, id = st.id, count = take, session = session, bag = st.bag, bslot = st.slot, srcCount = count, extra = extra }
	ClickTradeButton(empty)
	setStatus("Placing " .. take .. " " .. kind .. "...")
	return "placed"
end

-- One step: one stack, or nothing with the reason. Returns "placed", "done", "missing"
-- (a need with no suitable stack in the bags: one may be conjured) or nil.
-- byHand: a Give click, which may add one stack beyond the need.
local function give(byHand)
	if not (M.enabled and HB.db.tradeFill) then return end
	local session = trade.session
	-- a second hand Give after "Keeping your reserve" goes past it, in this trade only
	local keep = (byHand and trade.overReserve == session) and 0 or reserve()
	local held   -- a kind the reserve alone holds back, with a stack I could still give
	local n, lvl, class = tradeStillValid(session)
	if not n or not tradeWindowShown() then setStatus("Not a team trade any more.") return end
	resolvePending()
	resolveSplit()
	trade.advance = nil   -- this step is the next one
	if trade.pending or trade.splitWait then setStatus("Waiting for the last stack to land.") return end
	if (CursorHasItem and CursorHasItem()) or (GetCursorInfo and GetCursorInfo()) then
		setStatus("Empty the cursor first.") return
	end
	if not lvl or not class then setStatus("Cannot read the partner's level or class.") return end
	local have, empty = offered()
	if not have then setStatus("Cannot read the trade window.") return end
	if not empty then setStatus("No free trade slot.") return end
	local kept, missing, unread   -- needs left open: by the reserve, by no stack, by unreadable bags
	-- a mage's water and food: at most what is left over the reserve. Returns the amount,
	-- or 0 and why: "unread" (the reserve cannot be checked), "reserve" (only the reserve
	-- is left and a stack of it would suit: noted for the second-click offer) or "none".
	local function overReserve(kind, amount)
		if myClass() ~= "MAGE" then return amount end
		local left = spare(kind)
		if not left then return 0, "unread" end
		local take = math.min(amount, left - keep)
		if take > 0 then return take end
		if left > 0 and bestStack(kind, lvl) then held = held or kind return 0, "reserve" end
		return 0, "none"
	end
	-- what the member needs, kind by kind; a kind that cannot be given never stops the next
	for _, kind in ipairs(MAKES[myClass() or ""] or {}) do
		local want = needs(class, kind) and giveAmount(class, kind) or 0
		if kind == "stones" then want = (class ~= "WARLOCK") and giveAmount(class, kind) or 0 end
		local need = want - have[kind]
		if need > 0 and (kind == "water" or kind == "food") then
			local take, why = overReserve(kind, need)
			if why == "unread" then unread = true
			elseif why == "reserve" then kept = true
			elseif why == "none" then missing = missing or kind end
			need = take
		end
		if need > 0 then
			local r = place(kind, need, lvl, session, empty)
			if r ~= "none" then return r end
			missing = missing or kind
		end
	end
	if byHand then
		-- one more stack of what I can give, the kind with fewer in the trade first
		local kinds = {}
		for _, kind in ipairs(MAKES[myClass() or ""] or {}) do
			if (kind == "water" or kind == "food") and needs(class, kind) and giveAmount(class, kind) > 0 then kinds[#kinds + 1] = kind end
		end
		table.sort(kinds, function(a, b)
			if have[a] ~= have[b] then return have[a] < have[b] end
			return a == "water" and b ~= "water"
		end)
		for _, kind in ipairs(kinds) do
			local more, why = overReserve(kind, STACK)   -- 0 when unread, held or none
			if why == "unread" then unread = true end
			if more > 0 then
				local r = place(kind, more, lvl, session, empty, true)
				if r ~= "none" then return r end
			end
		end
		-- nothing else to give: the next hand click may go past the reserve
		if held then
			trade.overReserve = session
			setStatus("Keeping your reserve of " .. reserve() .. ". Click Give again to give it anyway.")
			return "done"
		end
	end
	if unread then setStatus("Cannot read your bags.") return end
	if missing then setStatus("No " .. missing .. " for level " .. lvl .. ": conjure some.") return "missing" end
	if kept then setStatus("Keeping your reserve: nothing more to give.") return "done" end
	if byHand then setStatus(HB.ShortName(n) .. " has all they need, and you have none to spare.") return "done" end
	setStatus(HB.ShortName(n) .. " has all they need from you.")
	return "done"
end
-- a Give click: the player takes over, auto-fill stops for this trade
local function TradeGive()
	trade.autoSession, trade.advance, trade.restock = nil, nil, nil
	give(true)
end

-- Auto-fill: one driver per trade. It takes a step, and another only after the last
-- stack was seen in the trade slot (a confirmation counted once); never re-entered,
-- never for an older trade, no timers. A need with nothing to give waits for the bags
-- (a conjure landing); anything else stops it; Give goes on by hand.
local function autoStep(session)
	if trade.autoBusy or not (M.enabled and HB.db.tradeFill and HB.db.tradeAutoFill) then return end
	if not trade.open or trade.autoSession ~= session or trade.session ~= session then return end
	trade.autoBusy = true
	local ok, err = pcall(function()
		for _ = 1, TRADE_SLOTS do
			-- anything but a placed stack ends auto-fill for this trade (Give goes on by hand)
			local r = give()
			if r == "missing" then trade.restock = session break end
			if r ~= "placed" then trade.autoSession = nil break end
			resolvePending()   -- a confirmation that came at once
			if trade.advance ~= session then break end   -- waits for its own stack only
		end
	end)
	trade.autoBusy = false
	if not ok then   -- an error stops auto-fill for this trade only, never for later ones
		trade.autoSession = nil   -- nothing is tried again; the cursor is left as it is
		HB.debug("trade auto-fill stopped: " .. tostring(err))
	end
end
-- a confirmation that came later: the driver goes on, once
local function advanceLater()
	if trade.advance and trade.advance == trade.session and not trade.autoBusy then autoStep(trade.session) end
end

-- the trade window and the bags tell what landed; each is read, never assumed
local function onTradeItemChanged(slot)
	local p = trade.pending
	if p and slot == p.slot then resolvePending() end
	advanceLater()
end
local function onBagsChanged()
	resolveSplit()
	resolvePending()
	advanceLater()
end
-- the bags settled (BAG_UPDATE_DELAYED): something conjured (or bought) for a need
-- auto-fill had nothing for gets one more try, while the partner is still in the group
local function onBagsSettled()
	onBagsChanged()
	if not (trade.restock and trade.restock == trade.session) then return end
	if not HB.TeamMemberHere(trade.partner) then trade.restock = nil return end
	if trade.pending or trade.splitWait or trade.autoBusy then return end
	trade.restock = nil
	autoStep(trade.session)
end
-- a partner seen leaving the group ends the wait, also if it comes back before the bags settle
local function onRosterChanged()
	if trade.restock and not HB.TeamMemberHere(trade.partner) then trade.restock = nil end
end
-- my own acceptance ends auto-fill for this trade; the partner's alone does not
local function onTradeAccept(mine)
	if mine == 1 then trade.autoSession, trade.advance, trade.restock = nil, nil, nil end
end

-- ---------------------------------------------------------------- conjure buttons
local function bestRank(kind, level)
	for _, r in ipairs(CONJURE[kind]) do
		if r[2] <= level and HB.SpellKnown(r[1]) then return r[1] end
	end
end

local function disarm()
	for _, b in ipairs(conjureButtons) do
		b:SetAttribute("type", nil)
		b:SetAttribute("spell", nil)
		b:Hide()
	end
end

-- out of combat only: bound for this partner, or cleared
local function arm()
	if InCombatLockdown() then return end
	disarm()
	if not (trade.open and HB.db.tradeFill) then return end
	local n, lvl = partner()
	if not n or not lvl or HB.Norm(n) ~= HB.Norm(trade.partner) or not HB.IsTeamName(n) then return end
	for _, b in ipairs(conjureButtons) do
		local spell = bestRank(b.kind, lvl)
		if spell then
			b:SetAttribute("type", "spell")
			b:SetAttribute("spell", spell)
			b:Show()
		end
	end
end

local function createPanel()
	if panel then return end
	local UI = HB.UI
	panel = CreateFrame("Frame", "HaploBoxTradePanel", TradeFrame or UIParent)
	panel:SetSize(170, 96)
	if TradeFrame then panel:SetPoint("TOPLEFT", TradeFrame, "TOPRIGHT", 4, -20) end
	HB.Style.Border(panel, "bg", "border")
	panel.give = UI.Button(panel, "Give", 70, 22)
	panel.give:SetPoint("TOPLEFT", 8, -8)
	panel.give:SetScript("OnClick", function() TradeGive() end)
	panel.status = panel:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlightSmall")
	panel.status:SetPoint("TOPLEFT", 8, -62)
	panel.status:SetWidth(154)
	panel.status:SetJustifyH("LEFT")
	-- secure conjure buttons, disarmed by the game itself on entering combat
	conjureHandler = CreateFrame("Frame", nil, panel, "SecureHandlerStateTemplate")  -- blizzard: secure-templates
	local kinds = MAKES[myClass() or ""] or {}
	for i, kind in ipairs(kinds) do
		local b = CreateFrame("Button", "HaploBoxConjure" .. i, conjureHandler, "SecureActionButtonTemplate")  -- blizzard: secure-templates
		b:SetSize(70, 22)
		b:SetPoint("TOPLEFT", panel, "TOPLEFT", 8 + (i - 1) * 76, -34)
		b:RegisterForClicks("AnyUp", "AnyDown")
		b.kind = kind
		b.label = b:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
		b.label:SetPoint("CENTER")
		b.label:SetText(kind == "stones" and "Healthstone" or ("Conjure " .. kind))
		b:Hide()
		conjureButtons[i] = b
		SecureHandlerSetFrameRef(conjureHandler, "conjure" .. i, b)
	end
	-- the state driver hands a number value over as a number
	conjureHandler:SetAttribute("_onstate-combat", [[
		if newstate == 1 then
			for i = 1, 2 do
				local b = self:GetFrameRef("conjure" .. i)
				if b then b:SetAttribute("type", nil) b:SetAttribute("spell", nil) b:Hide() end
			end
		end
	]])
	RegisterStateDriver(conjureHandler, "combat", "[combat] 1; 0")
end

-- panel shown or hidden and buttons armed or cleared to match the trade; out of combat
-- (in combat the trade window hides the panel and the secure state disarms the buttons)
local function revalidate()
	-- auto-fill switched off ends it for this trade; switching it on again waits for a new one
	if not (HB.db.tradeFill and HB.db.tradeAutoFill) then trade.autoSession, trade.advance, trade.restock = nil, nil, nil end
	if InCombatLockdown() then return end
	local ok = trade.open and HB.db.tradeFill and M.enabled
	if ok then
		local n = partner()
		ok = n and HB.Norm(n) == HB.Norm(trade.partner) and HB.IsTeamName(n)
	end
	if not ok then
		disarm()
		if panel then panel:Hide() end
		return
	end
	createPanel()
	panel:Show()
	arm()
end

-- blizzard: trade-frame
local function onTradeShow()
	trade.session = trade.session + 1
	trade.open, trade.partner, trade.pending, trade.splitWait = false, nil, nil, nil
	trade.autoSession, trade.advance, trade.restock = nil, nil, nil
	local n = partner()
	-- the trade is recorded whatever the option says; revalidate applies the option
	if MAKES[myClass() or ""] and n and HB.IsTeamName(n) and not InCombatLockdown() then
		trade.open, trade.partner = true, n
	end
	revalidate()
	if trade.open and panel then setStatus("Give: one stack per click. Trade stays your click.") end
	if trade.open and HB.db.tradeFill and HB.db.tradeAutoFill then
		local session = trade.session
		trade.autoSession = session
		if tradeWindowShown() then
			autoStep(session)
		elseif TradeFrame and TradeFrame.HookScript and not trade.hooked then
			-- the trade window shows after TRADE_SHOW: the first step waits for it
			trade.hooked = true
			TradeFrame:HookScript("OnShow", function()
				if trade.open and trade.autoSession == trade.session then autoStep(trade.session) end
			end)
		end
	end
end

local function onTradeClosed()
	trade.session = trade.session + 1
	trade.open, trade.partner, trade.pending, trade.splitWait = false, nil, nil, nil
	trade.autoSession, trade.advance, trade.restock = nil, nil, nil
	revalidate()   -- in combat: the closed trade window hides the panel; cleared at regen
end
HB.Test.TradeState = function() return trade end

function M:OnEnable()
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if (key == "tradeFill" or key == "tradeAutoFill") and not switching then revalidate() end
	end)
	HB.SupplyCounts = counts
	self:RegisterEvent("TRADE_SHOW", onTradeShow)
	self:RegisterEvent("TRADE_CLOSED", onTradeClosed)
	self:RegisterEvent("TRADE_PLAYER_ITEM_CHANGED", onTradeItemChanged)
	self:RegisterEvent("BAG_UPDATE_DELAYED", onBagsSettled)
	self:RegisterEvent("TRADE_ACCEPT_UPDATE", onTradeAccept)
	self:RegisterEvent("ITEM_LOCK_CHANGED", onBagsChanged)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", revalidate)   -- conjure buttons only after a fresh check
	self:RegisterEvent("GROUP_ROSTER_UPDATE", function() onRosterChanged() revalidate() end)
	self:RegisterCallback("ProfileChanged", revalidate)
	self:RegisterCallback("TeamChanged", revalidate)
	self:RegisterCallback("StatsChanged", onStatsChanged)
	self:RegisterSlash("supplies", command, "- every team member's conjured water, food and healthstones")
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, onUnitTooltip)
	end
end
