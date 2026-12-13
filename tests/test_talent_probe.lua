-- The temporary talent probe: it reports the talent state and drives the talent calls from
-- HaploBox code, only when a command asks.

local function start(inCombat)
	W.tp = { calls = {}, group = 1, groups = 2, config = 77, staged = {} }
	local nodes = { [10] = { canPurchaseRank = false, entryIDs = { 1 } }, [11] = { canPurchaseRank = true, entryIDs = { 2, 3 } },
		[12] = { canPurchaseRank = true, entryIDs = { 4 } } }
	local function call(s) W.tp.calls[#W.tp.calls + 1] = s end
	C_ClassTalents = {
		GetActiveConfigID = function() return W.tp.config end,
		CanChangeTalents = function() return not W.combat end,
		CommitConfig = function(saved) call("commit " .. tostring(saved)) return not W.tp.refuse end,
	}
	C_Traits = {
		GetConfigInfo = function() return { treeIDs = { 5 } } end,
		GetTreeNodes = function() return { 10, 11, 12 } end,
		GetNodeInfo = function(_, node) return nodes[node] end,
		GetTreeCurrencyInfo = function() return { { traitCurrencyID = 9, quantity = 3, spent = 20 } } end,
		GetStagedChanges = function() if #W.tp.staged > 0 then return W.tp.staged, {}, {} end end,
		ConfigHasStagedChanges = function() return #W.tp.staged > 0 end,
		PurchaseRank = function(id, node) call("purchase " .. id .. " " .. node) W.tp.staged[#W.tp.staged + 1] = node return true end,
		RollbackConfig = function(id)
			call("rollback " .. id)
			if W.tp.refuse then return false end
			W.tp.staged = {}
			return true
		end,
	}
	C_SpecializationInfo = C_SpecializationInfo or {}
	C_SpecializationInfo.GetActiveSpecGroup = function() return W.tp.group end
	C_SpecializationInfo.GetCombatConfigIDForSpecGroup = function(g) return 100 + g end
	C_SpecializationInfo.SetActiveSpecGroup = function(g) call("spec " .. g) end
	function GetNumSpecGroups() return W.tp.groups end
	PlayerUtil = PlayerUtil or {}
	PlayerUtil.CanUseClassTalents = function() return true end
	login({}, standardTeam("Haplo"))
	W.combat = inCombat == true
end
local function probe(arg) SlashCmdList.HAPLOBOX("talentprobe " .. arg) end
local function called(s) for _, c in ipairs(W.tp.calls) do if c == s then return true end end return false end

test("talent probe: nothing is called or logged until a command asks", function()
	start()
	fire("TRAIT_CONFIG_UPDATED", 77)
	fire("UNIT_SPELLCAST_START", "player", "cast", 133)
	fire("ADDON_ACTION_BLOCKED", "HaploBox", "x")
	eq(#W.tp.calls, 0, "no talent call")
	eq(printedMatching("talent probe"), 0, "nothing printed")
	eq(HB.db.talentProbeLog, nil, "nothing saved")
end)

test("talent probe: a secret cast payload is named, not read; clear ends the run", function()
	start(true)
	probe("report")
	W.secrets = { [7001] = true, ["secret-unit"] = true }
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 7001)
	eq(printedMatching("talent probe: UNIT_SPELLCAST_SUCCEEDED spell <secret>"), 1, "the secret spell named")
	fire("UNIT_SPELLCAST_SUCCEEDED", "secret-unit", "cast", 1)
	eq(printedMatching("talent probe: UNIT_SPELLCAST_SUCCEEDED spell 1"), 0, "a secret unit is not the player")
	fire("TRAIT_CONFIG_UPDATED", 7001)
	eq(printedMatching("talent probe: TRAIT_CONFIG_UPDATED <secret>"), 1, "a secret argument named")
	probe("clear")
	fire("TRAIT_CONFIG_UPDATED", 77)
	eq(HB.db.talentProbeLog, nil, "not logged after clear")
	W.secrets = nil
end)

test("talent probe: report names the spec groups, configs, trees, points and staged changes", function()
	start()
	probe("report")
	eq(printedMatching("talent probe: talents usable: true; spec group 1 of 2"), 1, "the groups")
	eq(printedMatching("talent probe: group 2 combat config: 102"), 1, "each group's config")
	eq(printedMatching("talent probe: tree 5: 3 nodes; currency 9: 3 unspent, 20 spent"), 1, "the tree")
	eq(printedMatching("talent probe: staged changes: false %(0 purchases%)"), 1, "nothing staged")
	eq(#W.tp.calls, 0, "report changes nothing")
end)

test("talent probe: stage buys the first single-entry node a point can go in; undo rolls it back", function()
	start()
	probe("stage")
	eq(called("purchase 77 12"), true, "node 12 (11 is a choice node)")
	eq(printedMatching("talent probe: staged changes: true %(1 purchases%)"), 1, "staged")
	eq(printedMatching("talent probe: stage: PurchaseRank%(77, 12%)"), 1, "the config named")
	probe("stage")
	eq(printedMatching("talent probe: stage refused: config 77 already has staged changes"), 1, "never over staged changes")
	eq(#W.tp.calls, 1, "no second purchase")
	probe("undo")
	eq(called("rollback 77"), true, "rolled back")
	eq(printedMatching("talent probe: undo: RollbackConfig%(77%)"), 1, "the config named")
end)

test("talent probe: undo and learn act only on the probe's own staged point", function()
	start()
	probe("undo")
	probe("learn")
	eq(#W.tp.calls, 0, "nothing staged by the probe: both refused")
	eq(printedMatching("talent probe: learn refused: config 77 does not hold just the point stage bought"), 1, "refused, named")
	probe("stage")
	W.tp.staged[#W.tp.staged + 1] = 10
	probe("learn")
	eq(called("commit nil"), false, "another staged change: refused")
	W.tp.staged = { 12 }
	W.tp.config = 78
	probe("undo")
	eq(called("rollback 78"), false, "another config (spec switched): refused")
	W.tp.config = 77
	probe("learn")
	eq(called("commit nil"), true, "committed")
	eq(printedMatching("talent probe: learn: config 77"), 1, "the config named")
	probe("undo")
	eq(called("rollback 77"), false, "the probe's point is spent: nothing left to undo")
end)

test("talent probe: a refused learn or undo keeps the probe's point to undo later", function()
	start(true)
	probe("stage")
	W.tp.refuse = true
	probe("learn")
	eq(printedMatching("talent probe: learn: config 77; C_ClassTalents.CommitConfig%(%) returned false"), 1, "refused learn")
	probe("undo")
	eq(called("rollback 77"), true, "undo still allowed after the refused learn")
	eq(#W.tp.staged, 1, "still staged after the refused undo")
	W.tp.refuse = false
	probe("undo")
	eq(#W.tp.staged, 0, "undone")
end)

test("talent probe: spec switches only to a group the character has", function()
	start()
	probe("spec 3")
	eq(printedMatching("talent probe: spec needs a spec group from 1 to 2"), 1, "refused")
	probe("spec 2")
	eq(called("spec 2"), true, "switched")
end)

test("talent probe: casts, config events and blocked actions are logged and kept", function()
	start(true)
	probe("stage")
	fire("UNIT_SPELLCAST_START", "player", "cast", 384255)
	fire("UNIT_SPELLCAST_START", "party1", "cast", 1)
	fire("CONFIG_COMMIT_FAILED", 77)
	fire("ADDON_ACTION_BLOCKED", "HaploBox", "C_Traits.PurchaseRank()")
	fire("ADDON_ACTION_BLOCKED", "Other", "x")
	eq(printedMatching("talent probe: UNIT_SPELLCAST_START spell 384255"), 1, "the player's cast")
	eq(printedMatching("talent probe: UNIT_SPELLCAST_START spell 1"), 0, "not another unit's")
	eq(printedMatching("talent probe: CONFIG_COMMIT_FAILED 77"), 1, "the config event")
	eq(printedMatching("talent probe: ADDON_ACTION_BLOCKED"), 1, "ours only")
	eq(HB.db.talentProbeLog[1]:find("%[combat%]") ~= nil, true, "kept, marked in combat")
	probe("clear")
	eq(HB.db.talentProbeLog, nil, "cleared")
end)
