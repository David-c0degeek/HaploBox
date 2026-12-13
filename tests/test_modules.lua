-- The module registry: a module that is on starts once at load, before the options
-- are built; a module that is off registers nothing; a module that fails to start
-- leaves nothing behind; each event handler, message kind and /hb word has one owner;
-- switching a module takes a /reload.

local function declare(id, def)
	def = def or {}
	local calls = { enable = 0, login = 0, slash = 0 }
	def.OnEnable = function(m)
		calls.enable = calls.enable + 1
		m:RegisterEvent("PLAYER_LOGIN", function() calls.login = calls.login + 1 end)
		m:RegisterSlash("probe", function() calls.slash = calls.slash + 1 end, "probe module")
		if def.fail then error("probe failure") end
	end
	return HB.NewModule(id, def), calls
end

local function printedMatch(text)
	for _, l in ipairs(W.printed) do if l:find(text, 1, true) then return true end end
	return false
end

test("a module that is on starts once at load, before the options, and gets its login event once", function()
	local order = {}
	local create = HB.CreateOptions
	HB.CreateOptions = function() order[#order + 1] = "options" create() end
	local m, calls = declare("probe")
	local enable = m.OnEnable
	m.OnEnable = function(self) order[#order + 1] = "module" enable(self) end
	login({}, standardTeam())
	eq(calls.enable, 1, "enabled once")
	eq(calls.login, 1, "login handler ran once")
	eq(order[1], "module", "module started first")
	eq(order[2], "options", "options built after")
	eq(m.enabled, true, "marked on")
	SlashCmdList.HAPLOBOX("probe")
	eq(calls.slash, 1, "slash word handled")
end)

test("a module that is off registers no events or slash words", function()
	local m, calls = declare("probe")
	login({ modules = { probe = false } }, standardTeam())
	eq(calls.enable, 0, "never started")
	eq(calls.login, 0, "no login handler")
	SlashCmdList.HAPLOBOX("probe")
	eq(calls.slash, 0, "slash word not taken")
	eq(m.enabled, false, "marked off")
end)

test("a module that fails to start leaves no handlers, and the next module can take its word", function()
	local m, calls = declare("probe", { fail = true })
	local next = { slash = 0 }
	HB.NewModule("probe2", { OnEnable = function(m2)
		m2:RegisterSlash("probe", function() next.slash = next.slash + 1 end)
	end })
	HaploBoxDB, HaploBoxTeam = {}, standardTeam()
	fire("ADDON_LOADED", "HaploBox")
	assert(printedMatch("probe did not start"), "the failure is reported")
	fire("PLAYER_LOGIN")
	eq(calls.enable, 1, "it tried to start")
	eq(m.enabled, false, "marked off")
	eq(calls.login, 0, "its login handler never ran")
	SlashCmdList.HAPLOBOX("probe")
	eq(calls.slash, 0, "the failed module does not own the word")
	eq(next.slash, 1, "the next module took it")
end)

test("a word or message kind has one owner: a second claim and a core claim are refused", function()
	local _, first = declare("probe")
	local tries = {}
	HB.NewModule("probe2", { OnEnable = function(m) m:RegisterSlash("probe", function() end) end })
	HB.NewModule("probe3", { OnEnable = function(m) m:RegisterSlash("leader", function() end) end })
	HB.NewModule("probe4", { OnEnable = function(m) m:RegisterComm("F", function() tries.f = true end) end })
	HB.NewModule("probe5", { OnEnable = function(m) m:RegisterComm("Z", function() end) end })
	login({}, standardTeam())
	eq(HB.GetModule("probe2").enabled, false, "second claim on a word refused")
	eq(HB.GetModule("probe3").enabled, false, "a word the core still handles refused")
	eq(HB.GetModule("probe4").enabled, false, "a kind the core still handles refused")
	eq(HB.GetModule("probe5").enabled, false, "a kind outside the protocol table refused")
	SlashCmdList.HAPLOBOX("probe")
	eq(first.slash, 1, "first module keeps its word")
	addon("Elya", "F|?")
	eq(tries.f, nil, "the core keeps F")
	local ok = pcall(HB.NewModule, "probe")
	eq(ok, false, "same module id twice is refused")
end)

test("a module that is off by default stays off until switched on, and switching asks for /reload", function()
	local _, calls = declare("probe", { default = false })
	login({}, standardTeam())
	eq(calls.enable, 0, "off by default")
	HB.SetModuleOn("probe", true)
	eq(HB.db.modules.probe, true, "choice saved")
	eq(HB.IsModuleOn("probe"), true, "on after the next load")
	eq(calls.enable, 0, "not started before /reload")
	assert(printedMatch("/reload"), "asks for /reload")
end)

test("module settings join the saved settings and an explicit false stays false", function()
	HB.NewModule("probe", { defaults = { probeShown = true, probeSize = 3 } })
	login({ probeShown = false }, standardTeam())
	eq(HB.db.probeShown, false, "explicit false kept")
	eq(HB.db.probeSize, 3, "missing value from the module default")
	local ok = pcall(HB.NewModule, "probe2", { defaults = { teamFrame = "show" } })
	eq(ok, false, "a setting name already used is refused")
end)

test("a moved feature (whisper forwarding) is reached through the registry and is silent when off", function()
	party("Elya", "Nyra")
	login({}, standardTeam())
	addon("Elya", "W||Bob|1|1|hello", "WHISPER")
	assert(printedMatch("hello"), "on: the leader shows the forwarded whisper")
	SlashCmdList.HAPLOBOX("r")
	assert(printedMatch("replies to Bob"), "on: /hb r belongs to the module")
end)

test("whisper forwarding switched off: no forwards, no handling of W, no /hb r", function()
	party("Elya", "Nyra")
	login({ modules = { whispers = false } }, standardTeam())
	addon("Elya", "W||Bob|1|1|hello", "WHISPER")
	eq(printedMatch("hello"), false, "off: W is ignored")
	W.me = "Elya"
	fire("CHAT_MSG_WHISPER", "selling cloth?", "Bob")
	advance(2)
	eq(#sentMatching("^W|"), 0, "off: nothing forwarded")
	SlashCmdList.HAPLOBOX("r")
	eq(printedMatch("replies to"), false, "off: /hb r is not taken")
end)

test("team death controls switched off: no buttons and followers ignore D", function()
	W.me = "Elya"
	party("Haplo", "Nyra")
	login({ modules = { death = false } }, standardTeam("Haplo"))
	eq(HaploBoxDeathControls, nil, "off: no death controls frame")
	W.dead = true
	addon("Haplo", "D|release")
	eq(W.released, nil, "off: D is ignored")
end)

test("flights switched off: followers ignore the leader's destination", function()
	W.me = "Elya"
	party("Haplo", "Nyra")
	login({ modules = { flights = false } }, standardTeam("Haplo"))
	HB.db.debug = true
	addon("Haplo", "P|Goldshire")
	eq(HB.GetModule("flights").enabled, false, "off")
	eq(printedMatch("leader flies to Goldshire"), false, "off: P is ignored (on, the same message is taken: test_protocol)")
end)

test("quests switched off: no auto-accept, followers ignore Q, /hb share is free", function()
	W.me = "Elya"
	party("Haplo", "Nyra")
	login({ modules = { quests = false } }, standardTeam("Haplo"))
	W.questnpc = "Haplo"
	fire("QUEST_DETAIL")
	eq(W.questAccepted, 0, "off: shared quest not accepted")
	addon("Haplo", "Q|33|Wolves Across the Border", "PARTY")
	eq(#sentMatching("^B|"), 0, "off: Q is ignored")
	SlashCmdList.HAPLOBOX("share")
	eq(printedMatch("quest log entries"), false, "off: /hb share is not taken")
end)

test("the quest tracker module hides Blizzard's tracker; switched off it leaves it alone", function()
	ObjectiveTrackerFrame = CreateFrame("Frame")
	ObjectiveTrackerFrame:Show()
	login({ teamTracker = false }, standardTeam())
	eq(ObjectiveTrackerFrame:IsShown(), false, "on: hidden at login")
	HB.SetOption("hideQuestTracker", false)
	eq(ObjectiveTrackerFrame:IsShown(), true, "the setting shows it again")
end)

test("quest tracker switched off: the tracker is never touched", function()
	ObjectiveTrackerFrame = CreateFrame("Frame")
	ObjectiveTrackerFrame:Show()
	login({ modules = { questtracker = false } }, standardTeam())
	eq(ObjectiveTrackerFrame:IsShown(), true, "off: still shown")
	HB.SetOption("hideQuestTracker", true)
	eq(ObjectiveTrackerFrame:IsShown(), true, "off: the setting does nothing")
	SlashCmdList.HAPLOBOX("tracker")
	eq(printedMatch("quest tracker"), false, "off: /hb tracker is not taken")
end)

test("free-for-all loot switched off: the loot method is never touched and /hb ffa is free", function()
	W.loot = 3
	party("Elya", "Nyra")
	login({ modules = { loot = false } }, standardTeam("Haplo"))
	fire("GROUP_ROSTER_UPDATE")
	fire("PARTY_LEADER_CHANGED")
	HB.SetOption("autoFFA", true)
	advance(3)
	eq(W.loot, 3, "off: still group loot")
	SlashCmdList.HAPLOBOX("ffa")
	eq(printedMatch("loot"), false, "off: /hb ffa is not taken")
end)

test("leader alerts switched off: no follow alert, no relayed errors either way, follow state still kept", function()
	party("Elya", "Nyra")
	login({ modules = { alerts = false } }, standardTeam("Haplo"))
	addon("Elya", "F|X")
	addon("Elya", "E|R")
	eq(printedMatch("stopped following"), false, "off: no follow alert")
	eq(printedMatch("out of range"), false, "off: E is ignored")
	eq(HB.followState[HB.Norm("Elya")], "X", "the team frame still learns the follow state")
	W.me = "Elya"
	ERR_OUT_OF_RANGE = ERR_OUT_OF_RANGE or "Out of range."
	fire("UI_ERROR_MESSAGE", 0, ERR_OUT_OF_RANGE)
	eq(#sentMatching("^E|"), 0, "off: a follower sends no errors")
end)

test("a module callback runs only for a module that started", function()
	local got = {}
	HB.NewModule("probe", { OnEnable = function(m)
		m:RegisterCallback("FollowChanged", function(_, code) got[#got + 1] = code end)
		error("probe failure")
	end })
	HB.NewModule("probe2", { OnEnable = function(m)
		m:RegisterCallback("FollowChanged", function(_, code) got[#got + 1] = "2" .. code end)
	end })
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	addon("Elya", "F|X")
	addon("Elya", "F|x")
	eq(#got, 1, "one change, one handler; the F|? answer is not a change")
	eq(got[1], "2X")
end)

test("gathering nodes are off by default: no reports, no markers, no word, no settings section", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	eq(HB.IsModuleOn("nodes"), false, "off by default")
	HB.db.debug = true
	addon("Elya", "N|bad", "WHISPER")  -- on, debug says "node report from Elya ignored: bad format"
	eq(printedMatch("node report"), false, "off: N is ignored")
	eq(HB.RefreshNodePins, nil, "no pins to refresh")
	HB.SetOption("nodeShow", false)
	SlashCmdList.HAPLOBOX("nodes")
	eq(printedMatch("gathering markers"), false, "off: /hb nodes is not taken")
	eq(HB.Test.FindSetting("nodeShare"), nil, "no Gathering settings")
end)

test("incoming heals switched off: no announcements and none taken", function()
	UnitGetIncomingHeals = nil
	W.me = "Elya"
	party("Haplo", "Nyra")
	login({ modules = { heals = false } }, standardTeam("Haplo"))
	W.spellDesc = { [6064] = "Heal your target for 790 to 810." }
	W.sent = {}
	fire("UNIT_SPELLCAST_SENT", "player", "Haplo", "Cast-1", 6064)
	W.casts = { player = { "Heal", W.now * 1000, W.now * 1000 + 2500 } }
	fire("UNIT_SPELLCAST_START", "player", "Cast-1", 6064)
	advance(0.1)
	eq(#sentMatching("^I|"), 0, "off: nothing announced")
	addon("Nyra", "I|7|Haplo|500|2000", "PARTY")
	eq(HB.TeamIncoming("Haplo"), 0, "off: I is ignored")
end)

test("leader handover switched off: no secure keys, no lead button, H ignored", function()
	party("Elya", "Nyra")
	login({ modules = { lead = false } }, standardTeam("Haplo"))
	eq(HaploBoxFollowLeader, nil, "off: no secure follow button")
	eq(HaploBoxAssistLeader, nil, "off: no secure assist button")
	eq(HaploBoxLeadButton, nil, "off: no lead button")
	addon("Elya", "H|" .. (GetServerTime() + 10) .. "|" .. HB.Test.RosterHash(HaploBoxTeam.order), "PARTY")
	eq(HB.Norm(HB.Leader()), HB.Norm("Haplo"), "off: H is ignored")
	HB.TakeLead()
	assert(printedMatch("switched off"), "the key binding says why")
end)

test("assisted casting switched off: no secure cast buttons and /hb cast is free", function()
	party("Elya", "Nyra")
	login({ modules = { cast = false } }, standardTeam("Haplo"))
	eq(HaploBoxAssist, nil, "off: no HaploBoxAssist")
	eq(HaploBoxHelp, nil, "off: no HaploBoxHelp")
	eq(HaploBoxHealTank, nil, "off: no HaploBoxHealTank")
	HB.SetOption("castAssist", true)
	SlashCmdList.HAPLOBOX("cast")
	eq(printedMatch("make your own macros"), false, "off: /hb cast is not taken")
end)

test("spell macros switched off: no page and /hb macros is free", function()
	login({ modules = { spellmacros = false } }, standardTeam("Haplo"))
	SlashCmdList.HAPLOBOX("macros")
	eq(HaploBoxSpellMacrosPage, nil, "off: no spell macro page")
	HB.ToggleSpellMacros()  -- the settings window's "Open Spell Macros" button
	eq(HaploBoxSpellMacrosPage, nil, "off: not from the settings button either")
	assert(printedMatch("switched off"), "says why")
end)

test("team frame switched off: no frame, no aura windows, the rest keeps working", function()
	party("Elya", "Nyra")
	login({ modules = { teamframe = false }, teamBuffOverview = true }, standardTeam("Haplo"))
	eq(HaploBoxPartyFrame, nil, "off: no team frame")
	fire("GROUP_ROSTER_UPDATE")
	fire("PARTY_LEADER_CHANGED")
	fire("UNIT_HEALTH", "party1")
	fire("UNIT_AURA", "party1")
	HB.LayoutPartyFrame()
	advance(3)
	eq(HB.Test.AuraOverview("buffs"), nil, "off: no buff overview window")
	eq(#HB.ShownRows(), 0, "no rows")
	addon("Elya", "F|X")
	assert(printedMatch("Elya stopped following"), "follow alerts still work")
	HB.Unlock.Open()
	eq(HB.Test.UnlockMover("teamframe"), nil, "no team frame mover")
	eq(HB.Test.UnlockMover("buffs"), nil, "no aura window movers")
	HB.Unlock.Close()
end)

test("every part says in one line what it does, under its switch", function()
	login({}, standardTeam("Haplo"))
	for _, m in ipairs(HB.modules) do
		assert(type(m.help) == "string" and m.help ~= "", m.id .. " has no help line")
	end
	HB.OpenOptions("modules")
	local row = HB.Test.SettingControls["module:loot"][1]:GetParent()
	eq(row.about.text, HB.GetModule("loot").help, "the parts list shows it under the switch")
	eq(row.help, HB.GetModule("loot").help, "and in the row's tooltip")
end)

test("each event delivery has a number; one delivered inside another's handlers a higher one, the outer's back after it", function()
	local seen = {}
	HB.NewModule("probe", { OnEnable = function(m)
		m:RegisterEvent("QUEST_DETAIL", function()
			seen.before = HB.EventNumber()
			fire("QUEST_FINISHED")
			seen.after = HB.EventNumber()
		end)
		m:RegisterEvent("QUEST_FINISHED", function() seen.inner = HB.EventNumber() end)
		m:RegisterClaim("QUEST_DETAIL", 1, function() seen.claim = HB.EventNumber() return true end)
	end })
	login({}, standardTeam())
	fire("QUEST_DETAIL")
	eq(seen.inner > seen.before, true, "the inner delivery is later")
	eq(seen.after, seen.before, "the outer's number back after it")
	eq(seen.claim, seen.before, "and for its claims")
	eq(HB.EventNumber(), 0, "none running between deliveries")
end)
