-- TEMPORARY probe (removed once the owner's in-game run has shown which talent calls work
-- from HaploBox code): /hb talentprobe reports the talent state and drives the calls a talent
-- window of ours would make: stage a purchase and roll it back, learn (commit), and switch the
-- spec group. Nothing happens until the owner types a command (events are logged only from
-- then on, until clear); stage and undo change nothing that lasts.
local HB = HaploBox

local M = HB.NewModule("talentprobe", {
	title = "Talent probe",
	help = "Temporary: /hb talentprobe tests which talent calls a HaploBox talent window could make.",
})

local LOGGED = { "TRAIT_CONFIG_UPDATED", "TRAIT_CONFIG_LIST_UPDATED", "CONFIG_COMMIT_FAILED", "ACTIVE_COMBAT_CONFIG_CHANGED",
	"ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE" }
local CASTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }
local MAX_LOG = 500
local armed = false   -- a probe run is on: events are logged
local staged          -- { config, node }: the point stage bought, while it is the only staged change

-- an event's value as text; one the game keeps secret (casts in combat) is named, not read
local function show(v)
	if HB.secret(v) then return "<secret>" end
	return tostring(v)
end

-- every line is also kept in the saved data (talentProbeLog, newest 500), to read from the
-- SavedVariables file after a logout
local function say(text)
	HB.print("talent probe: " .. text)
	local log = HB.db.talentProbeLog or {}
	HB.db.talentProbeLog = log
	log[#log + 1] = ("%.1f [%s] "):format(GetTime(), InCombatLockdown() and "combat" or "free") .. text
	while #log > MAX_LOG do table.remove(log, 1) end
end

-- blizzard: talent-probe
local function config() return C_ClassTalents.GetActiveConfigID() end

-- blizzard: talent-probe
local function report(why)
	say(why .. " (in combat: " .. (InCombatLockdown() and "yes" or "no") .. ")")
	local group, groups = C_SpecializationInfo.GetActiveSpecGroup(), GetNumSpecGroups()
	say("talents usable: " .. tostring(PlayerUtil.CanUseClassTalents()) .. "; spec group " .. tostring(group)
		.. " of " .. tostring(groups))
	for g = 1, groups or 0 do
		say("group " .. g .. " combat config: " .. tostring(C_SpecializationInfo.GetCombatConfigIDForSpecGroup(g)))
	end
	local id = config()
	local info = id and C_Traits.GetConfigInfo(id)
	say("active config: " .. tostring(id) .. "; can change talents: " .. tostring(C_ClassTalents.CanChangeTalents()))
	if not info then return end
	for _, tree in ipairs(info.treeIDs or {}) do
		local nodes = C_Traits.GetTreeNodes(tree) or {}
		local points = {}
		for _, c in ipairs(C_Traits.GetTreeCurrencyInfo(id, tree, false) or {}) do
			points[#points + 1] = ("currency %s: %s unspent, %s spent"):format(tostring(c.traitCurrencyID), tostring(c.quantity),
				tostring(c.spent))
		end
		say(("tree %s: %d nodes; %s"):format(tostring(tree), #nodes, #points > 0 and table.concat(points, "; ") or "no currency"))
	end
	local buys = C_Traits.GetStagedChanges(id)
	say("staged changes: " .. tostring(C_Traits.ConfigHasStagedChanges(id)) .. " (" .. #(buys or {}) .. " purchases)")
end

-- the first node a point can go in that has one entry (a choice node needs SetSelection)
-- blizzard: talent-probe
local function purchasable(id)
	local info = C_Traits.GetConfigInfo(id)
	for _, tree in ipairs(info and info.treeIDs or {}) do
		for _, node in ipairs(C_Traits.GetTreeNodes(tree) or {}) do
			local n = C_Traits.GetNodeInfo(id, node)
			if n and n.canPurchaseRank and #(n.entryIDs or {}) == 1 then return node end
		end
	end
end

-- whether config id's staged changes are exactly the probe's own point: undo and learn act
-- on the whole config, so they run only then
-- blizzard: talent-probe
local function onlyOurs(id)
	if not (staged and id == staged.config) then return false end
	local buys, refunds, swaps = C_Traits.GetStagedChanges(id)
	return buys ~= nil and #buys == 1 and buys[1] == staged.node and #(refunds or {}) == 0 and #(swaps or {}) == 0
end

-- blizzard: talent-probe
local function command(arg)
	local words = {}
	for w in HB.Trim(arg or ""):lower():gmatch("%S+") do words[#words + 1] = w end
	local m = words[1] or "report"
	armed = m ~= "clear"
	local id = config()
	if m == "report" then report("report")
	elseif m == "stage" then
		-- undo and learn act on the whole config: start from nothing staged, so they act on this only
		if id and C_Traits.ConfigHasStagedChanges(id) then
			say("stage refused: config " .. id .. " already has staged changes; apply or undo them in the game's window first")
			return
		end
		local node = id and purchasable(id)
		if not node then say("stage: no node to buy (no point left, or no active config)") return end
		local bought = C_Traits.PurchaseRank(id, node)
		say("stage: PurchaseRank(" .. id .. ", " .. node .. ") returned " .. tostring(bought))
		if bought then staged = { config = id, node = node } end
		report("after stage")
	elseif m == "undo" or m == "learn" then
		if not onlyOurs(id) then
			say(m .. " refused: config " .. tostring(id) .. " does not hold just the point stage bought")
			return
		end
		-- a refused call leaves the point staged, so the record stays for another undo
		local done
		if m == "learn" then
			done = C_ClassTalents.CommitConfig(nil)
			say("learn: config " .. id .. "; C_ClassTalents.CommitConfig() returned " .. tostring(done))
		else
			done = C_Traits.RollbackConfig(id)
			say("undo: RollbackConfig(" .. id .. ") returned " .. tostring(done))
		end
		if done then staged = nil end
		if m == "learn" then return end
		report("after undo")
	elseif m == "spec" then
		local g = tonumber(words[2])
		local groups = GetNumSpecGroups() or 0
		if not (g and g == math.floor(g) and g >= 1 and g <= groups) then
			say("spec needs a spec group from 1 to " .. groups)
			return
		end
		C_SpecializationInfo.SetActiveSpecGroup(g)
		say("spec: SetActiveSpecGroup(" .. g .. ") called")
	elseif m == "clear" then
		HB.db.talentProbeLog = nil
		HB.print("talent probe: log cleared")
	else
		say("commands: report; stage; undo; learn; spec N; clear")
	end
end

-- blizzard: talent-probe
function M:OnEnable()
	self:RegisterSlash("talentprobe", command, "report | stage | undo | learn | spec N | clear - talent probe")
	for _, e in ipairs(LOGGED) do
		self:RegisterEvent(e, function(...)
			local args = {}
			if not armed then return end
			for i = 1, select("#", ...) do args[i] = show((select(i, ...))) end
			say(e .. " " .. table.concat(args, " "))
		end)
	end
	for _, e in ipairs(CASTS) do
		self:RegisterEvent(e, function(unit, _, spellID)
			if armed and HB.Readable(unit, "string") == "player" then say(e .. " spell " .. show(spellID)) end
		end)
	end
	for _, e in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
		self:RegisterEvent(e, function(addon, call)
			if armed and HB.Readable(addon, "string") == "HaploBox" then say(e .. " " .. show(call)) end
		end)
	end
end
