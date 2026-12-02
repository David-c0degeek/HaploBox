-- Supplies: each team member's conjured water, food and healthstones, on the team
-- frame and as a low-stock warning for the leader. Counts only inform; they never
-- start an action.
--
-- The item tables (items per conjure rank, with the level needed to use them) come
-- from Water Dispenser by Gogo1951, MIT License, Copyright (c) 2026-present Gogo1951:
-- https://github.com/Gogo1951/Water-Dispenser (Data/Camelot/Collections-Camelot.lua).
-- The full license text is in Licenses/Water-Dispenser-LICENSE.txt.
local HB = HaploBox

local M = HB.NewModule("supplies", {
	title = "Water, food and healthstones",
	defaults = {
		teamShowSupplies = true,  -- team frame: conjured water, food and healthstones per member
		supplyAlert = true,       -- leader: a member who needs water or food is low (below 5) or out
	},
	options = {
		frame = {
			{ "teamShowSupplies", "toggle", "Conjured water, food and healthstones",
				help = "Counted in each character's bags. Amber below 5 and red at 0 for a member who needs it (water: mana users except mages; food: everyone but mages)." },
		},
		group = {
			{ "supplyAlert", "toggle", "Tell me when a member runs low on water or food", who = "leader",
				help = "Below 5 and at 0, once each; only while a mage is in the team." },
		},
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
HB.SupplyItems = KINDS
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
HB.SupplyNeeds = needs

-- My counts, bags only. A kind is unknown (nil) when any of its items cannot be read,
-- so a failed read never looks like running out.
local function counts()
	if not GetItemCount then return nil end
	local out = {}
	for kind, items in pairs(KINDS) do
		local n = 0
		for id in pairs(items) do
			local ok, c = pcall(GetItemCount, id)
			if not ok or type(c) ~= "number" or HB.secret(c) or c < 0 then n = nil break end
			n = n + c
		end
		out[kind] = n
	end
	return out.water, out.food, out.stones
end

local function classOf(name)
	local cache = HB.db.classCache
	return cache and cache[HB.Norm(name)]
end

-- ---------------------------------------------------------------- team frame text
local ICON = {
	water = "|TInterface\\Icons\\INV_Drink_18:11:11:0:0:64:64:5:59:5:59|t",
	food = "|TInterface\\Icons\\INV_Misc_Food_73CinnamonRoll:11:11:0:0:64:64:5:59:5:59|t",
	stones = "|TInterface\\Icons\\INV_Stone_04:11:11:0:0:64:64:5:59:5:59|t",
}
-- The text after bags and ammo. Known counts only; a kind the member does not need is
-- shown only when they carry some. short: only the kinds that are low or out, for a
-- narrow row (the full counts stay in the unit tooltip and /hb supplies).
function HB.SupplyText(name, s, short)
	if not (M.enabled and HB.db.teamShowSupplies and s) then return "" end
	local class = classOf(name)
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

function M:OnEnable()
	HB.SupplyCounts = counts
	self:RegisterCallback("StatsChanged", onStatsChanged)
	self:RegisterSlash("supplies", command, "- every team member's conjured water, food and healthstones")
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, onUnitTooltip)
	end
end
