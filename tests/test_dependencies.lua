-- Modules that depend on each other: each module switched off alone, and all of them
-- at once, must leave the rest working without errors, and the secure buttons a
-- module owns exist only while it is on.

-- secure frames (key bindings and the player's macros reach them by name)
local SECURE = {
	lead = { "HaploBoxFollowLeader", "HaploBoxAssistLeader", "HaploBoxFollowHealer" },
	cast = { "HaploBoxAssist", "HaploBoxHelp", "HaploBoxHealTank" },
}

-- a Lua error inside a handler shows under debug as "<event>: <file>.lua:<line>: ..."
local function errors()
	local out = {}
	for _, l in ipairs(W.printed) do if l:find("%.lua:%d+:") then out[#out + 1] = l end end
	return out
end

local function busyDay()
	fire("GROUP_ROSTER_UPDATE")
	fire("PARTY_LEADER_CHANGED")
	fire("PLAYER_ENTERING_WORLD")
	fire("UNIT_NAME_UPDATE", "party1")
	fire("UNIT_HEALTH", "party1")
	fire("UNIT_AURA", "party1")
	fire("UNIT_POWER_FREQUENT", "party1", "MANA")
	fire("PLAYER_FOCUS_CHANGED")
	fire("BAG_UPDATE")
	fire("PLAYER_REGEN_DISABLED")
	fire("PLAYER_REGEN_ENABLED")
	fire("UNIT_SPELLCAST_SENT", "player", "Haplo", "Cast-1", 2050)
	fire("UNIT_SPELLCAST_START", "player", "Cast-1", 2050)
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 2050)
	fire("CHAT_MSG_WHISPER", "hello", "Bob")
	fire("CHAT_MSG_SYSTEM", "No player named Gone is currently playing.")
	fire("UI_ERROR_MESSAGE", 0, "Out of range.")
	fire("QUEST_DETAIL")
	fire("QUEST_ACCEPTED", 1, 33)
	fire("TAXIMAP_OPENED")
	fire("PARTY_LOOT_METHOD_CHANGED")
	addon("Elya", "F|X")
	addon("Elya", "F|S|Haplo")
	addon("Elya", "T|Mallory")
	addon("Elya", "S|10|100|1000|0|500|0|16|")
	addon("Elya", "E|R")
	advance(10)
	for _, word in ipairs({ "help", "status", "who", "frame lock", "frame unlock", "r hi", "share", "ffa",
		"tracker", "tracker", "nodes", "lead", "controls", "cast", "macros" }) do
		SlashCmdList.HAPLOBOX(word)
	end
	HB.TakeLead()
	HB.ToggleView()
	HB.ShareUI()
	HB.ToggleSpellMacros()
	advance(10)
end

local function check(off)
	party("Elya", "Nyra")
	local modules = {}
	for _, m in ipairs(HB.modules) do modules[m.id] = not off[m.id] end
	login({ modules = modules, debug = true }, standardTeam("Haplo"))
	busyDay()
	local errs = errors()
	eq(#errs, 0, "errors: " .. table.concat(errs, " / "))
	for id, names in pairs(SECURE) do
		for _, n in ipairs(names) do
			eq(_G[n] ~= nil, not off[id], n .. " exists only while " .. id .. " is on")
		end
	end
end

local ids = {}
for _, m in ipairs(HB.modules) do ids[#ids + 1] = m.id end

test("every module on (the defaults plus the ones off by default)", function()
	check({})
end)

for _, id in ipairs(ids) do
	test("only " .. id .. " off: the others keep working without errors", function()
		check({ [id] = true })
	end)
end

test("every module off: the core alone runs without errors and no secure button is made", function()
	local off = {}
	for _, id in ipairs(ids) do off[id] = true end
	check(off)
end)

test("/hb help lists every sound event once and no line twice", function()
	login({}, standardTeam("Haplo"))
	W.printed = {}
	SlashCmdList.HAPLOBOX("help")
	local all, seen, twice = table.concat(W.printed, "\n"), {}, nil
	for _, l in ipairs(W.printed) do if seen[l] then twice = l end seen[l] = true end
	eq(twice, nil, "no repeated line")
	for event in pairs(HB.DEFAULTS.sounds) do assert(all:find(event, 1, true), "lists " .. event) end
end)
