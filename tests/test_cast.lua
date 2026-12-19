-- Assist-or-cast buttons: /click HaploBoxAssist <spell>, /click HaploBoxHelp <spell>.
-- clickButton returns what the button would cast: "spell@unit", "spell@" for the
-- normal target, or nil for nothing.

local function assist(spell) return clickButton("HaploBoxAssist", spell) end
local function help(spell) return clickButton("HaploBoxHelp", spell) end
local function healTank(spell) return clickButton("HaploBoxHealTank", spell) end

local function setup(me, units, db)
	W.header = true
	W.me = me or "Nyra"
	party(unpack(units or { "Haplo", "Elya" }))
	login(db or {}, { leader = "Haplo", order = { "Haplo", "Elya", "Nyra" }, roles = {} })
	advance(4)
	W.targets = { party1 = "Hogger" }   -- the leader (party1) targets an enemy
	W.hostile = { party1target = true }
end

local function on()
	HB.CastCommand("on")
	advance(1)
end

test("off by default: spells cast normally, heals on yourself with Shift", function()
	setup()
	eq(assist("Frostbolt"), "Frostbolt@", "damage at your own target")
	eq(help("Flash_Heal"), "Flash Heal@", "help on your own target, _ is a space")
	W.shift = true
	eq(help("Flash_Heal"), "Flash Heal@player", "Shift: yourself")
	eq(HB.AssistCastOn(), false, "off by default")
	eq(HaploBoxAssist.attrs.useOnKeyDown, false, "assist acts on the up click /click gives")
	eq(HaploBoxHelp.attrs.useOnKeyDown, false, "help too")
	eq(HaploBoxAssist.attrs.type, "spell", "a direct spell cast, never a macro")
end)

test("on, as a follower in the team: damage at the leader's target, help on the leader by name", function()
	setup()
	on()
	eq(assist("Frostbolt"), "Frostbolt@party1target", "the leader's target")
	eq(help("Power_Word:_Fortitude"), "Power Word: Fortitude@Haplo", "by name")
	eq(assist("Frostbolt(Rank_1)"), "Frostbolt(Rank 1)@party1target", "a rank when given; without one the game casts the highest")
	eq(HaploBoxLeaderHeader.attrs.nameList, "Haplo", "header lists only the leader")
end)

test("help: leader, then Shift for yourself, then the normal target; nothing stale leaks", function()
	setup()
	on()
	eq(help("Renew"), "Renew@Haplo", "leader")
	W.shift = true
	eq(help("Renew"), "Renew@player", "Shift")
	W.shift = false
	W.dead = { Haplo = true }
	eq(help("Renew"), "Renew@", "leader dead: the normal target, not the last unit")
	eq(HaploBoxHelp.attrs.unit, nil, "unit cleared")
end)

test("no living enemy on the leader: damage casts nothing, also right after a cast", function()
	setup()
	on()
	eq(assist("Frostbolt"), "Frostbolt@party1target", "cast")
	W.hostile = {}
	eq(assist("Frostbolt"), nil, "friendly target: nothing")
	W.hostile = { party1target = true }
	W.dead = { party1target = true }
	eq(assist("Frostbolt"), nil, "dead enemy: nothing")
	W.dead, W.targets = {}, {}
	eq(assist("Frostbolt"), nil, "no target: nothing")
	eq(HaploBoxAssist.attrs.spell, nil, "spell cleared")
end)

test("a click without a spell, or with unsafe text, casts nothing and clears the last cast", function()
	setup()
	on()
	eq(assist("Frostbolt"), "Frostbolt@party1target", "built")
	for _, bad in ipairs({ "LeftButton", "RightButton", "Button4", "a;b", "[x]", "a/run", "a|cff", "x\ny", string.rep("x", 61), "" }) do
		eq(assist(bad), nil, "refused: " .. bad)
	end
	eq(help("LeftButton"), nil, "help too")
	eq(assist("Éclair_de_givre"), "Éclair de givre@party1target", "localized names are read as typed")
end)

test("any group change in combat disarms damage at once, also a cast already built; help stays", function()
	setup()
	on()
	assist("Frostbolt")
	W.combat = true
	W.units = { party1 = "Elya", party2 = "Haplo" }  -- the leader's token moves
	fire("GROUP_ROSTER_UPDATE")
	eq(HaploBoxAssist.attrs.type, nil, "built cast emptied")
	eq(assist("Frostbolt"), nil, "disarmed by the secure header")
	eq(help("Flash_Heal"), "Flash Heal@Haplo", "help by name unaffected")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(1)
	W.targets, W.hostile = { party2 = "Hogger" }, { party2target = true }
	eq(assist("Frostbolt"), "Frostbolt@party2target", "re-armed after combat on the new token")
end)

test("someone outside the team changes nothing; in combat the usual disarm until combat ends", function()
	setup()
	on()
	W.units.party3 = "Mallory"
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	eq(assist("Frostbolt"), "Frostbolt@party1target", "still the leader's target")
	eq(help("Renew"), "Renew@Haplo", "still the leader")
	eq(HB.AssistCastOn(), true, "kept")
	eq(printedMatching("paused"), 0, "nothing said")
	W.combat = true
	W.units.party3 = nil
	fire("GROUP_ROSTER_UPDATE")
	eq(assist("Frostbolt"), nil, "a group change in combat disarms damage")
	eq(assist("Frostbolt"), nil, "on every click")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(1)
	eq(assist("Frostbolt"), "Frostbolt@party1target", "back after combat")
end)

test("a toon that is not in the team never assists, also with someone else in the party", function()
	setup("Mallory", { "Haplo", "Elya", "Nyra" })
	on()
	eq(assist("Frostbolt"), "Frostbolt@", "plain")
	eq(help("Renew"), "Renew@", "plain")
end)

test("turned off while paused stays off; nothing said when it is already off", function()
	setup()
	on()
	W.units.party3 = "Mallory"
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	HB.CastCommand("off")
	W.units.party3 = nil
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	eq(HB.AssistCastOn(), false, "stays off")
	eq(assist("Frostbolt"), "Frostbolt@", "plain")
	setup()
	W.units.party3 = "Mallory"
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	eq(printedMatching("paused"), 0, "off: no pause message")
end)

test("the leader leaving, or a raid, in combat disarms", function()
	setup()
	on()
	W.combat = true
	W.units = { party1 = "Elya" }
	fire("GROUP_ROSTER_UPDATE")
	eq(assist("Frostbolt"), nil, "leader gone")
	setup()
	on()
	W.combat = true
	W.raid = true
	fire("GROUP_ROSTER_UPDATE")
	eq(assist("Frostbolt"), nil, "raid: disarmed although the hidden header keeps its unit")
end)

test("solo it casts normally and comes back in the team", function()
	setup()
	on()
	W.units = {}
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	eq(HB.AssistCastOn(), true, "still on")
	eq(assist("Frostbolt"), "Frostbolt@", "solo: normal")
	eq(help("Renew"), "Renew@", "solo help: normal")
	W.units = { party1 = "Haplo", party2 = "Elya" }
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	eq(assist("Frostbolt"), "Frostbolt@party1target", "back in the team")
end)

test("not on the leader; the choice is kept after logging in again", function()
	setup("Haplo", { "Elya", "Nyra" })
	on()
	eq(assist("Frostbolt"), "Frostbolt@", "the leader casts normally")
	setup()
	on()
	local db = HB.db
	setup(nil, nil, db)   -- a reload into the same team
	eq(HB.AssistCastOn(), true, "kept")
	eq(assist("Frostbolt"), "Frostbolt@party1target", "active after the reload")
end)

test("without the secure header, assisted damage does nothing instead of casting at your target", function()
	W.header = false
	W.me = "Nyra"
	party("Haplo", "Elya")
	login({}, { leader = "Haplo", order = { "Haplo", "Elya", "Nyra" }, roles = {} })
	advance(4)
	W.targets, W.hostile = { party1 = "Hogger" }, { party1target = true }
	eq(assist("Frostbolt"), "Frostbolt@", "off: normal")
	on()
	eq(HB.AssistCastOn(), true, "on")
	eq(assist("Frostbolt"), nil, "inert")
	eq(help("Flash_Heal"), "Flash Heal@Haplo", "heals still work")
	assert(HB.Test.CastStateText():find("heals only"), "frame says so")
end)

test("without wrapped clicks both buttons do nothing, and that is said once", function()
	SecureHandlerWrapScript = nil
	setup()
	on()
	eq(assist("Frostbolt"), nil, "assist inert")
	eq(help("Renew"), nil, "help inert")
	HB.Test.UpdateCastButtons()
	HB.Test.UpdateCastButtons()
	eq(printedMatching("not available on this client"), 0, "said once, at login, not again")
end)

test("the team frame shows the state; changes wait for the end of combat", function()
	setup()
	eq(HB.Test.CastStateText(), nil, "nothing while off")
	on()
	assert(HB.Test.CastStateText():find("on"), "on shown")
	W.combat = true
	fire("GROUP_ROSTER_UPDATE")
	assert(HB.Test.CastStateText():find("after combat"), "pending shown")
	HB.CastCommand("")
	eq(printedMatching("/click HaploBoxAssist Frostbolt"), 1, "examples shown")
end)

test("a stored leader outside the team order arms nothing, also with someone else in the party", function()
	setup(nil, { "Haplo", "Elya", "Mallory" })
	on()
	HaploBoxTeam.leader = "Mallory"
	W.targets, W.hostile = { party3 = "Hogger" }, { party3target = true }
	HB.Test.UpdateCastButtons()
	eq(assist("Frostbolt"), "Frostbolt@", "never Mallory's target")
	eq(help("Renew"), "Renew@", "never Mallory")
end)

local function autoSelf(enabled) C_CVar.GetCVarBool = function(n) if n == "autoSelfCast" then return enabled end end end

test("Auto Self Cast on: help falls back to a friendly target, else yourself", function()
	autoSelf(true)
	setup()
	on()
	W.dead = { Haplo = true }   -- the leader cannot be helped
	eq(help("Renew"), "Renew@player", "nothing targeted: yourself")
	W.units.target = "Villager"
	eq(help("Renew"), "Renew@target", "a friendly target")
	W.hostile = { target = true }
	eq(help("Renew"), "Renew@player", "an enemy targeted: yourself, as the game does")
	W.dead.Haplo = nil
	eq(help("Renew"), "Renew@Haplo", "the leader still comes first")
	W.shift = true
	eq(help("Renew"), "Renew@player", "Shift still yourself")
	C_CVar.GetCVarBool = nil
end)

test("Auto Self Cast off: unchanged; solo follows the setting too", function()
	autoSelf(false)
	setup()
	on()
	W.dead = { Haplo = true }
	eq(help("Renew"), "Renew@", "the normal target")
	autoSelf(true)
	W.units = {}
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	eq(help("Renew"), "Renew@player", "solo with auto self-cast: yourself")
	eq(assist("Frostbolt"), "Frostbolt@", "damage untouched")
	C_CVar.GetCVarBool = nil
end)

test("changing the setting updates the button; in combat after combat; other settings do nothing", function()
	autoSelf(false)
	setup()
	on()
	W.dead = { Haplo = true }
	autoSelf(true)
	fire("CVAR_UPDATE", "AUTOSELFCAST")
	eq(help("Renew"), "Renew@player", "at once out of combat")
	W.combat = true
	autoSelf(false)
	fire("CVAR_UPDATE", "cameraDistanceMaxZoomFactor")
	eq(HB.Test.CastPending(), false, "an unrelated setting sets nothing pending")
	fire("CVAR_UPDATE", "autoSelfCast")
	eq(HB.Test.CastPending(), true, "pending in combat")
	eq(help("Renew"), "Renew@player", "the old prefix until combat ends")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(1)
	eq(help("Renew"), "Renew@", "the new one after")
	C_CVar.GetCVarBool = function() error("not ready") end
	HB.Test.UpdateCastButtons()
	eq(help("Renew"), "Renew@", "an unreadable setting counts as off")
	C_CVar.GetCVarBool = nil
end)

test("heal tank aims at the unique team tank by name, even when the caster leads or is the tank", function()
	autoSelf(false)
	setup("Haplo", { "Elya", "Nyra", "Mallory" })
	HaploBoxTeam.roles = { Elya = "tank", Mallory = "tank" }
	HB.Test.UpdateCastButtons()
	eq(HB.AssistCastOn(), false, "independent of /hb cast")
	eq(healTank("Flash_Heal"), "Flash Heal@Elya", "Mallory is outside the team")
	W.shift = true
	eq(healTank("Flash_Heal"), "Flash Heal@player", "Shift: yourself")
	W.shift = false
	HaploBoxTeam.roles = { Haplo = "tank" }
	HB.Test.UpdateCastButtons()
	eq(healTank("Renew"), "Renew@player", "the caster is the tank: the player token, not its own name")
	eq(HaploBoxTankHeader, nil, "no group header for Heal tank")
	C_CVar.GetCVarBool = nil
end)

test("a role change in the team moves heal tank without a group change", function()
	autoSelf(false)
	setup("Haplo", { "Elya", "Nyra" })
	HaploBoxTeam.roles = { Elya = "tank" }
	HB.Test.UpdateCastButtons()
	eq(healTank("Renew"), "Renew@Elya", "Elya tanks")
	HaploBoxTeam.roles = { Nyra = "tank" }
	HB.RefreshTeam()
	advance(1)
	eq(healTank("Renew"), "Renew@Nyra", "the team's news moves it to Nyra")
	C_CVar.GetCVarBool = nil
end)

test("heal tank falls back like Heal leader: a dead, missing or ambiguous tank casts normally", function()
	autoSelf(false)
	setup()
	HaploBoxTeam.roles = { Elya = "tank" }
	HB.Test.UpdateCastButtons()
	W.dead = { Elya = true }
	eq(healTank("Renew"), "Renew@", "dead tank, Auto Self Cast off: the normal target")
	autoSelf(true)
	HB.Test.UpdateCastButtons()
	eq(healTank("Renew"), "Renew@player", "Auto Self Cast on, nothing targeted: yourself")
	W.units.target = "Villager"
	eq(healTank("Renew"), "Renew@target", "a friendly target")
	W.dead, W.units.target = nil, nil
	HaploBoxTeam.roles = { Elya = "tank", Nyra = "tank" }
	HB.Test.UpdateCastButtons()
	eq(healTank("Renew"), "Renew@player", "two team tanks: nobody picked")
	HaploBoxTeam.roles = {}
	HB.Test.UpdateCastButtons()
	eq(healTank("Renew"), "Renew@player", "no tank")
	W.units = {}
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	eq(healTank("Renew"), "Renew@player", "solo")
	C_CVar.GetCVarBool = nil
end)

test("heal tank keeps its name through roster changes in combat", function()
	setup()
	HaploBoxTeam.roles = { Elya = "tank" }
	HB.Test.UpdateCastButtons()
	eq(healTank("Renew"), "Renew@Elya")
	W.combat = true
	fire("GROUP_ROSTER_UPDATE")    -- a level-up or name update
	fire("UNIT_NAME_UPDATE", "party2")
	eq(healTank("Renew"), "Renew@Elya", "same group")
	party("Elya", "Haplo")
	fire("GROUP_ROSTER_UPDATE")
	eq(healTank("Renew"), "Renew@Elya", "Elya moved to party1: the name still finds her")
	HaploBoxTeam.order[#HaploBoxTeam.order + 1] = "Vex"
	HaploBoxTeam.roles.Vex = "tank"
	party("Elya", "Haplo", "Vex")
	fire("GROUP_ROSTER_UPDATE")
	eq(healTank("Renew"), "Renew@Elya", "a second tank joins: the name picked out of combat stays")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(1)
	eq(healTank("Renew"), "Renew@", "after combat: two tanks, a plain cast")
end)

test("heal tank takes a Forever name with a space (live parsing still to be tried)", function()
	setup("Haplina Pureheart", { "Haplina Wildheart", "Haplina Darkheart" })
	HaploBoxTeam.leader = "Haplina Wildheart"
	HaploBoxTeam.order = { "Haplina Wildheart", "Haplina Darkheart", "Haplina Pureheart" }
	HaploBoxTeam.roles = { ["Haplina Wildheart"] = "tank" }
	HB.Test.UpdateCastButtons()
	eq(HaploBoxHealTank.attrs["hb-prefix"]:match("%[@([^,%]]+),help"), "Haplina Wildheart")
	eq(healTank("Flash_Heal"), "Flash Heal@Haplina Wildheart")
end)

test("switched on in combat: saved through the settings, said to wait, armed when combat ends", function()
	setup()
	W.combat = true
	fire("PLAYER_REGEN_DISABLED")
	HB.CastCommand("on")
	eq(HB.db.castAssist, true, "saved")
	eq(printedMatching("takes effect when combat ends"), 1, "said once")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	advance(1)
	eq(assist("Frostbolt"), "Frostbolt@party1target", "armed after combat")
end)

test("any unit's name update re-arms Assist: the leader's group header disarms it on every name update", function()
	setup()
	on()
	eq(assist("Frostbolt"), "Frostbolt@party1target", "armed")
	fire("UNIT_NAME_UPDATE", "nameplate1")   -- the header disarms first, then the update arms it again
	eq(assist("Frostbolt"), "Frostbolt@party1target", "armed again")
end)
