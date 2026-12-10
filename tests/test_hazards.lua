-- Hazard warnings: aura sounds registered only while the client allows it, again when
-- it allows it once more; follower sounds follow the roster.

local regs, nextId = {}, 0
local function resetRegs() regs, nextId = {}, 0 end
C_UnitAuras.AddAuraSound = function(trigger, info)
	if W.auraSoundRefuse then return nil end
	nextId = nextId + 1
	regs[nextId] = { trigger = trigger, unit = info.unitToken, spell = info.spellID, file = info.soundFileName or info.soundFileID }
	return nextId
end
C_UnitAuras.RemoveAuraSound = function(id) regs[id] = nil end
Enum.AddOnRestrictionType = { Combat = 0, Encounter = 1, ChallengeMode = 2, PvPMatch = 3, Map = 4, Chat = 5 }
Enum.AddOnRestrictionState = { Inactive = 0, Activating = 1, Active = 2 }
Enum.UnitAuraSoundTrigger = { Added = 0, ApplicationsIncreased = 1, Removed = 2 }
C_RestrictedActions = { GetAddOnRestrictionState = function(t) return (W.restrict or {})[t] or 0 end }
function GetInstanceInfo() return "x", "party", 1, "", 5, 0, false, W.instanceId or 0 end

-- the shipped list is well formed: numeric scopes and spell IDs, entries are tables
local shipped = {}
for k, v in pairs(HaploBox.HazardData) do shipped[k] = v end
test("the shipped hazard list is well formed", function()
	local n = 0
	for scope, spells in pairs(shipped) do
		eq(type(scope), "number", "scope")
		for id, e in pairs(spells) do
			eq(type(id) == "number" and id > 0 and id == math.floor(id), true, "spell id " .. tostring(id))
			eq(type(e), "table", "entry " .. id)
			n = n + 1
		end
	end
	eq(n >= 8, true, "the seed is there")
end)

-- the tests below use their own list
for k in pairs(HaploBox.HazardData) do HaploBox.HazardData[k] = nil end
HaploBox.HazardData[0] = { [1001] = {} }
HaploBox.HazardData[90] = { [2002] = { stack = true } }

local function count(pred)
	local n = 0
	for _, r in pairs(regs) do if not pred or pred(r) then n = n + 1 end end
	return n
end
local function on(unit) return function(r) return r.unit == unit end end

local function start(db, me, instance)
	resetRegs()
	W.restrict, W.instanceId, W.auraSoundRefuse = {}, instance or 0, nil
	W.me = me or "Haplo"
	party(W.me == "Haplo" and "Elya" or "Haplo", "Nyra", "Mallory")
	login(db or {}, { leader = "Haplo", order = { "Haplo", "Elya", "Nyra" }, roles = {} })
	fire("PLAYER_ENTERING_WORLD")
end

test("my own hazard sound is registered for the spells here", function()
	start(nil, "Elya", 90)
	eq(count(on("player")), 3, "1001 added, 2002 added and more stacks")
	eq(count(function(r) return r.unit ~= "player" end), 0, "a follower registers nothing for others")
end)

test("the leader also registers on team followers' party tokens, not on others", function()
	start()
	eq(count(on("player")), 1, "mine")
	eq(count(on("party1")), 1, "Elya")
	eq(count(on("party2")), 1, "Nyra")
	eq(count(on("party3")), 0, "Mallory is not in the team")
end)

test("the team taking in someone already in the group registers their sounds, with no group change", function()
	start()
	eq(count(on("party3")), 0, "Mallory is not in the team")
	table.insert(HaploBoxTeam.order, "Mallory")
	HB.RefreshTeam()
	eq(count(on("party3")), 1, "Mallory, now in the team")
end)

test("a follower's name read late registers their sounds", function()
	start()
	W.units.party1 = nil
	fire("GROUP_ROSTER_UPDATE")
	eq(count(on("party1")), 0, "no name yet")
	W.units.party1 = "Elya"
	fire("UNIT_NAME_UPDATE", "party1")
	eq(count(on("party1")), 1, "Elya, once the name reads")
end)

test("nothing is registered while restricted; it comes when the restriction ends", function()
	resetRegs()
	W.restrict = { [0] = 2 }
	W.me = "Haplo"
	party("Elya")
	login({}, { leader = "Haplo", order = { "Haplo", "Elya" }, roles = {} })
	fire("PLAYER_ENTERING_WORLD")
	eq(count(), 0, "in combat: none")
	W.restrict = {}
	fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 0)
	eq(count(on("player")), 1, "registered once allowed")
end)

test("the Map restriction alone does not stop registration; a refusal then is retried when it ends", function()
	start(nil, "Elya")
	W.restrict = { [4] = 2 }
	W.auraSoundRefuse = true
	W.instanceId = 90
	fire("ZONE_CHANGED_NEW_AREA")
	eq(count(function(r) return r.spell == 2002 end), 0, "tried while Map is on, refused")
	W.auraSoundRefuse = nil
	W.restrict = {}
	fire("ADDON_RESTRICTION_STATE_CHANGED", 4, 0)
	eq(count(function(r) return r.spell == 2002 end), 2, "registered after the Map restriction ended")
end)

test("a roster change in combat removes the follower sounds at once and brings them back later", function()
	start()
	eq(count(on("party1")), 1, "Elya on party1")
	W.restrict = { [0] = 2 }
	W.units.party1 = "Mallory"
	fire("GROUP_ROSTER_UPDATE")
	eq(count(on("party1")), 0, "party1 no longer holds a team follower: gone at once")
	eq(count(on("party2")), 1, "Nyra's stays")
	eq(count(on("player")), 1, "mine stays")
	W.restrict = {}
	fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 0)
	eq(count(on("party1")), 0, "Mallory gets none")
	eq(count(on("party2")), 1, "Nyra again")
end)

test("a refresh never piles up registrations", function()
	start()
	local n = count()
	fire("ZONE_CHANGED_NEW_AREA")
	fire("PLAYER_REGEN_ENABLED")
	eq(count(), n, "same count")
end)

test("add, ignore and remove tune the list; switching my sound off removes it", function()
	start(nil, "Elya")
	SlashCmdList.HAPLOBOX("hazards add 3003")
	eq(count(function(r) return r.spell == 3003 end), 1, "added")
	SlashCmdList.HAPLOBOX("hazards ignore 1001")
	eq(count(function(r) return r.spell == 1001 end), 0, "ignored")
	SlashCmdList.HAPLOBOX("hazards remove 1001")
	eq(count(function(r) return r.spell == 1001 end), 1, "back")
	HB.SetOption("hazardSelf", false)
	eq(count(), 0, "off")
end)

test("a sound kit name cannot be registered: nothing, and the report says why", function()
	start(nil, "Elya")
	HB.SetSound("hazardSelf", "RAID_WARNING")
	eq(count(), 0, "none")
	SlashCmdList.HAPLOBOX("hazards")
	local said = false
	for _, l in ipairs(W.printed) do if l:find("file:<id> or a file path", 1, true) then said = true end end
	eq(said, true, "explained")
end)

test("module off: nothing registered, no events", function()
	resetRegs()
	W.restrict, W.me = {}, "Haplo"
	party("Elya")
	login({ modules = { hazards = false } }, { leader = "Haplo", order = { "Haplo", "Elya" }, roles = {} })
	fire("PLAYER_ENTERING_WORLD")
	fire("GROUP_ROSTER_UPDATE")
	eq(count(), 0, "nothing")
end)

test("unwanted sounds go at once even while restricted; new ones wait", function()
	start(nil, "Elya", 90)
	eq(count(), 3, "three")
	W.restrict = { [1] = 2 }   -- an encounter
	W.instanceId = 91
	fire("ZONE_CHANGED_NEW_AREA")
	eq(count(function(r) return r.spell == 2002 end), 0, "the old instance's sounds are gone")
	eq(count(function(r) return r.spell == 1001 end), 1, "the everywhere one stays")
	HB.SetOption("hazardSelf", false)
	eq(count(), 0, "switched off while restricted: gone")
	HB.SetOption("hazardSelf", true)
	eq(count(), 0, "switched on again: waits")
	W.restrict = {}
	fire("ADDON_RESTRICTION_STATE_CHANGED", 1, 0)
	eq(count(), 1, "added once allowed")
end)

test("a roster change keeps my own sounds registered as they are", function()
	start()
	local mine = {}
	for id, r in pairs(regs) do if r.unit == "player" then mine[id] = true end end
	W.units.party1 = "Mallory"
	fire("GROUP_ROSTER_UPDATE")
	for id in pairs(mine) do eq(regs[id] ~= nil, true, "same registration kept") end
end)

test("two team followers swapping party slots in a fight lose their sounds until registered again", function()
	start()
	local mine = {}
	for id, r in pairs(regs) do if r.unit == "player" then mine[id] = true end end
	W.restrict = { [0] = 2 }
	W.units.party1, W.units.party2 = "Nyra", "Elya"
	fire("GROUP_ROSTER_UPDATE")
	eq(count(on("party1")) + count(on("party2")), 0, "both swapped tokens cleared")
	for id in pairs(mine) do eq(regs[id] ~= nil, true, "mine kept") end
	W.restrict = {}
	fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 0)
	eq(count(on("party1")), 1, "registered again for Nyra")
	eq(count(on("party2")), 1, "and for Elya")
end)
