-- Send queue, quests, leaving with the leader, roles and the status line.

-- ---------------------------------------------------------------- send queue
test("a burst stays within the allowance and the rest goes out later", function()
	party("Elya")
	login({}, standardTeam("Haplo"))
	for _ = 1, 12 do addon("Elya", "R|dps|Elya") SlashCmdList.HAPLOBOX("role tank") end
	assert(#W.sent <= 8, "burst sent " .. #W.sent)
	advance(10)
	eq(#sentMatching("^R|"), 12, "all role messages sent in the end")
end)

test("a throttled send is retried, not lost", function()
	party("Elya")
	login({}, standardTeam("Haplo"))
	W.sendResults = { 3, 8 }  -- AddonMessageThrottle, then ChannelThrottle
	SlashCmdList.HAPLOBOX("role healer")
	eq(#W.sent, 0, "throttled at first")
	advance(3)
	eq(#sentMatching("^R|healer|Haplo"), 1, "sent after the retry")
end)

test("queued stats are replaced by newer stats, and dropped when leaving the group", function()
	party("Elya")
	login({}, standardTeam("Haplo"))
	W.sendResults = { 3 }
	fire("PLAYER_FOCUS_CHANGED")
	W.units.focus = "Defias"
	fire("PLAYER_FOCUS_CHANGED")
	advance(2)
	local t = sentMatching("^T|")
	eq(#t, 1, "one focus message")
	eq(t[1].msg, "T|Defias", "the newest")
	W.sendResults = { 3 }
	fire("PLAYER_FOCUS_CHANGED")
	W.units = {}
	fire("GROUP_ROSTER_UPDATE")
	advance(5)
	eq(#sentMatching("^T|"), 1, "nothing sent after leaving")
end)

test("a whole team reloading stays within the allowance", function()
	W.me = "Elya"
	party("Haplo", "Nyra", "Ayla", "Zed")
	login({}, { leader = "Haplo", order = { "Haplo", "Elya", "Nyra", "Ayla", "Zed" } })
	fire("PLAYER_ENTERING_WORLD")
	advance(3.1)
	for _, n in ipairs({ "Haplo", "Nyra", "Ayla", "Zed" }) do addon(n, "F|?") end
	advance(1.1)
	assert(#W.sent <= 8, "sent " .. #W.sent .. " in the first seconds")
end)

-- ---------------------------------------------------------------- quests
test("shared quests are accepted from the leader only", function()
	W.me = "Elya"
	party("Haplo", "Mallory", "Nyra")
	login({}, standardTeam("Haplo"))
	questieDB({ [42] = 8 })
	W.questnpc = "Mallory"
	fire("QUEST_DETAIL")
	eq(W.questAccepted, 0, "not from an outsider")
	W.questnpc = "Nyra"
	fire("QUEST_DETAIL")
	eq(W.questAccepted, 0, "not from another team member")
	questieDB({})
	W.questnpc = "Haplo"
	questieDB({ [42] = 8 })   -- shareable, not for the whole group
	fire("QUEST_DETAIL")
	eq(W.questAccepted, 1, "from the leader")
end)

local function sharedByLeader()
	W.me = "Elya"
	party("Haplo")
	login({}, standardTeam("Haplo"))
	W.questnpc = "Haplo"
	W.printed, W.questAccepted = {}, 0
	fire("QUEST_DETAIL")
	local said = table.concat(W.printed, "\n")
	return W.questAccepted, said
end

test("an accepted shared quest closes the quest window, and in combat leaves it to the game", function()
	QuestFrame = CreateFrame("Frame")
	QuestFrame:Show()
	W.panelRefused = 0
	eq(select(1, sharedByLeader()), 1, "accepted")
	eq(QuestFrame:IsShown(), false, "closed out of combat")
	QuestFrame:Show()
	W.combat = true
	eq(select(1, sharedByLeader()), 1, "accepted in combat too")
	eq(W.panelRefused, 0, "no hide the game would refuse")
	eq(QuestFrame:IsShown(), true, "the window is the game's to close")
	W.combat, QuestFrame, W.panelRefused = false, nil, nil
end)

test("a shared quest that starts for the whole group (an escort) is left to the player", function()
	questieDB({ [42] = 2 + 8 })   -- party-accept
	local n, said = sharedByLeader()
	eq(n, 0, "party-accept: not accepted")
	assert(said:find("starts for the whole group"), said)
	questieDB({ [42] = 1 })       -- stay alive (an escort)
	n = select(1, sharedByLeader())
	eq(n, 0, "stay-alive: not accepted")
end)

test("a shared quest QuestieDB cannot classify is accepted from the leader", function()
	eq(select(1, sharedByLeader()), 1, "no QuestieDB: accepted")
	questieDB({ [7] = 8 })
	eq(select(1, sharedByLeader()), 1, "no record for the quest: accepted")
	questieDB({ [42] = 8 }, false)
	eq(select(1, sharedByLeader()), 1, "another contract: accepted")
	questieDB({ [42] = 0 })
	eq(select(1, sharedByLeader()), 1, "a record without a flag mask: accepted")
	questieDB({ [42] = math.huge })
	eq(select(1, sharedByLeader()), 1, "a mask out of range: accepted")
	questieDB({ [42] = 8 })
	eq(select(1, sharedByLeader()), 1, "a mask without group flags: accepted")
end)

test("a leader's share whose quest ID cannot be read is left to the player", function()
	local getID = GetQuestID
	for _, case in ipairs({ { "missing", nil }, { "zero", 0 }, { "secret", 43 }, { "fractional", 1.5 }, { "infinite", math.huge } }) do
		GetQuestID = function() return case[2] end
		W.secrets = case[1] == "secret" and { [43] = true } or nil
		eq(select(1, sharedByLeader()), 0, case[1] .. " quest ID: not accepted")
	end
	GetQuestID, W.secrets = getID, nil
	eq(select(1, sharedByLeader()), 1, "a readable ID with unknown flags: accepted")
end)

-- ---------------------------------------------------------------- pickup
local function npcOffer(settings, startItemID)
	W.me = "Haplo"
	login(settings or {}, standardTeam("Haplo"))
	W.questnpc, W.questFromNpc = "Marshal Dughan", true
	W.printed, W.questAccepted = {}, 0
	fire("QUEST_DETAIL", startItemID)
	return W.questAccepted, table.concat(W.printed, "\n")
end

test("pickup accepts an NPC's quest that QuestieDB knows does not start for the group", function()
	questieDB({ [42] = 8 })
	eq(select(1, npcOffer()), 1, "accepted")
end)

test("pickup leaves item-started, PvP, automatic and map offers to the game", function()
	questieDB({ [42] = 8 })
	eq(select(1, npcOffer(nil, 1307)), 0, "started by an item")
	W.questPvP = true
	eq(select(1, npcOffer()), 0, "PvP quest: the game asks first")
	W.questPvP, W.questAuto = false, true
	eq(select(1, npcOffer()), 0, "automatic quest")
	W.questAuto, W.questFromMap = false, true
	eq(select(1, npcOffer()), 0, "from the adventure map")
	W.questFromMap = false
	QuestFlagsPVP = nil
	eq(select(1, npcOffer()), 0, "the PvP check is missing: not known")
end)

-- an offer with no unit behind it: an object clicked or a bag item opened
local function objectOffer(settings)
	npcOffer(settings)
	W.questnpc, W.questFromNpc, W.questAccepted, W.printed = nil, nil, 0, {}
	fire("QUEST_DETAIL")
	return W.questAccepted
end

test("pickup accepts an object's or bag item's quest with the same checks as an NPC's", function()
	questieDB({ [42] = 8 })
	eq(objectOffer(), 1, "an object's quest: accepted")
	eq(objectOffer({ pickupQuests = false }), 0, "pickup off")
	questieDB({ [42] = 2 })
	eq(objectOffer(), 0, "one that starts for the whole group: left")
	questieDB({ [42] = 8 })
	local exists = UnitExists
	UnitExists = function(u) if u == "questnpc" then error("denied") end return exists(u) end
	eq(objectOffer(), 0, "whether a unit is behind it cannot be read: left")
	UnitExists = exists
end)

test("pickup leaves escorts and unknown quests to the player, and says so once", function()
	questieDB({ [42] = 2 })
	local n, said = npcOffer()
	eq(n, 0, "escort: not accepted")
	assert(said:find("starts for the whole group"), said)
	W.printed = {}
	fire("QUEST_DETAIL")
	eq(#W.printed, 0, "said once")
	questieDB({})
	eq(select(1, npcOffer()), 0, "no record: not accepted")
end)

test("pickup: Shift skips, the switch turns it off, Zygor loaded changes nothing", function()
	questieDB({ [42] = 8 })
	W.shift = true
	eq(select(1, npcOffer()), 0, "Shift held")
	W.shift = false
	eq(select(1, npcOffer({ pickupQuests = false })), 0, "switched off")
	W.addonsLoaded = { ZygorGuidesViewerForever = true }
	W.shift = true
	eq(select(1, npcOffer()), 0, "Zygor loaded, Shift held")
	W.shift = false
	eq(select(1, npcOffer({ pickupQuests = false })), 0, "Zygor loaded, switched off")
	eq(select(1, npcOffer()), 1, "Zygor loaded: accepted")
end)

test("pickup opens a safe quest from a greeting or gossip panel, each once", function()
	questieDB({ [5] = 2, [6] = 8, [7] = 8 })
	W.me = "Haplo"
	login({}, standardTeam("Haplo"))
	W.greeting = { 5, 6 }
	fire("QUEST_GREETING")
	eq(table.concat(W.greetPicks, ","), "2", "the escort is skipped, the safe quest opened")
	fire("QUEST_GREETING")
	eq(#W.greetPicks, 1, "not opened twice")
	local picked = {}
	C_GossipInfo = {
		GetAvailableQuests = function() return { { questID = 5 }, { questID = 9 }, { questID = 7 } } end,
		SelectAvailableQuest = function(id) picked[#picked + 1] = id end,
	}
	fire("GOSSIP_SHOW")
	eq(table.concat(picked, ","), "7", "gossip: escort and unknown skipped")
	W.shift = true
	W.greeting = { 8 }
	questieDB({ [8] = 8 })
	fire("QUEST_GREETING")
	eq(#W.greetPicks, 1, "Shift: an untried safe quest is not opened")
end)

test("pickup does not reopen a refused quest in the same visit, and tries again on the next", function()
	questieDB({ [6] = 8 })
	W.me = "Haplo"
	login({}, standardTeam("Haplo"))
	W.greeting = { 6 }
	fire("QUEST_GREETING")
	eq(#W.greetPicks, 1, "opened")
	W.shift = true                  -- the offer is shown but not taken
	fire("QUEST_DETAIL")
	W.shift = false
	fire("QUEST_GREETING")          -- the player steps back to the greeting
	eq(#W.greetPicks, 1, "same visit: not reopened")
	advance(30)
	fire("QUEST_GREETING")          -- slowly
	eq(#W.greetPicks, 1, "same visit, much later: not reopened")
	fire("GOSSIP_CLOSED", true)     -- gossip going on to a quest: the visit goes on
	fire("QUEST_GREETING")
	eq(#W.greetPicks, 1, "gossip went on to a quest: not reopened")
	fire("QUEST_FINISHED")          -- the quest window closes: the visit ends
	fire("QUEST_GREETING")          -- a new visit, at once
	eq(#W.greetPicks, 2, "next visit: tried again")
	fire("GOSSIP_CLOSED", false)    -- a visit that ends at the gossip
	fire("QUEST_GREETING")
	eq(#W.greetPicks, 3, "after the gossip closed: tried again")
end)

test("pickup takes an NPC's quest that hands an item over when its flags are not known, and does not share it", function()
	-- as quest 1243: no flags in QuestieDB, the starter hands item 5960 over
	questieDB({ [42] = 0, [7] = 0, [8] = 2 }, nil, { [42] = { sourceItemId = 5960 }, [7] = { sourceItemId = 0 }, [8] = { sourceItemId = 5960 } })
	eq(select(1, npcOffer()), 1, "accepted at the NPC")
	W.me = "Haplo"
	login({}, standardTeam("Haplo"))
	W.greeting = { 7, 8, 42 }
	fire("QUEST_GREETING")
	eq(table.concat(W.greetPicks, ","), "3", "greeting: no item and a group start skipped, the item quest opened")
	local picked = {}
	C_GossipInfo = {
		GetAvailableQuests = function() return { { questID = 7 }, { questID = 8 }, { questID = 42 } } end,
		SelectAvailableQuest = function(id) picked[#picked + 1] = id end,
	}
	fire("GOSSIP_CLOSED", false)
	fire("GOSSIP_SHOW")
	eq(table.concat(picked, ","), "42", "gossip: the item quest opened")
	W.printed, W.pushes = {}, nil
	party("Elya", "Nyra")
	fire("QUEST_ACCEPTED", 42)
	advance(2)
	eq(W.pushes, nil, "not shared")
	assert(table.concat(W.printed, "\n"):find("followers may need to accept it from the NPC", 1, true), table.concat(W.printed, "\n"))
end)

test("a leader's share of an item quest is accepted; an unreadable item field leaves an NPC's offer", function()
	questieDB({ [42] = 0 }, nil, { [42] = { sourceItemId = 5960 } })
	local n = select(1, sharedByLeader())
	eq(n, 1, "a share from the leader: accepted")
	for _, bad in ipairs({ "x", math.huge, -1, 1.5 }) do
		questieDB({ [42] = 0 }, nil, { [42] = { sourceItemId = bad } })
		eq(select(1, npcOffer()), 0, "an unreadable item field: left to the player (" .. tostring(bad) .. ")")
	end
end)

-- ---------------------------------------------------------------- hand-in
local function atNpc(settings)
	W.me = "Haplo"
	login(settings or {}, standardTeam("Haplo"))
	W.questnpc, W.questFromNpc, W.shift, W.addonsLoaded = "Marshal Dughan", true, false, nil
	W.units.npc, W.gossipFromNpc = "Marshal Dughan", true
	W.active, W.activePicks, W.completes, W.rewards = {}, {}, 0, {}
	W.completable, W.choices, W.money, W.questID = true, 0, 0, 42
	fire("QUEST_FINISHED")   -- the last visit's quest window closed
end

test("hand-in: a finished quest from a greeting or gossip panel first, each once; unfinished ones stay", function()
	questieDB({ [6] = 8 })
	atNpc()
	W.active, W.greeting = { { 3, false }, { 4, true } }, { 6 }
	fire("QUEST_GREETING")
	eq(table.concat(W.activePicks, ","), "2", "the finished quest picked")
	eq(#W.greetPicks, 0, "before any new quest")
	fire("QUEST_GREETING")
	eq(#W.activePicks, 1, "not picked twice in a visit")
	eq(#W.greetPicks, 1, "then the new quest")
	local picked = {}
	C_GossipInfo = {
		GetActiveQuests = function() return { { questID = 7, isComplete = false }, { questID = 8, isComplete = true } } end,
		SelectActiveQuest = function(id) picked[#picked + 1] = id end,
		GetAvailableQuests = function() return {} end,
	}
	fire("GOSSIP_SHOW")
	fire("GOSSIP_SHOW")
	eq(table.concat(picked, ","), "8", "gossip: the finished one, once")
	fire("QUEST_FINISHED")
	fire("GOSSIP_SHOW")
	eq(table.concat(picked, ","), "8,8", "a new visit tries again")
end)

test("hand-in: the item check goes on only when the game says the quest can be completed, once", function()
	atNpc()
	W.completable = false
	fire("QUEST_PROGRESS")
	eq(W.completes, 0, "not completable")
	W.completable = true
	fire("QUEST_PROGRESS")
	fire("QUEST_PROGRESS")
	eq(W.completes, 1, "completed once")
end)

test("hand-in: one reward or none is taken; a choice, money or an unreadable panel is left to the player", function()
	atNpc()
	fire("QUEST_COMPLETE")
	fire("QUEST_COMPLETE")
	eq(table.concat(W.rewards, ","), "0", "no choice: taken once")
	atNpc()
	W.choices = 1
	fire("QUEST_COMPLETE")
	eq(table.concat(W.rewards, ","), "1", "the only reward")
	atNpc()
	W.choices = 2
	fire("QUEST_COMPLETE")
	eq(#W.rewards, 0, "a choice of rewards: the player picks")
	atNpc()
	W.money = 500
	fire("QUEST_COMPLETE")
	eq(#W.rewards, 0, "costs money: the game asks the player")
	atNpc()
	W.choices = nil
	fire("QUEST_COMPLETE")
	eq(#W.rewards, 0, "the choices cannot be read")
	atNpc()
	W.money = nil
	fire("QUEST_COMPLETE")
	eq(#W.rewards, 0, "the cost cannot be read")
	atNpc()
	W.questID = 0
	fire("QUEST_COMPLETE")
	eq(#W.rewards, 0, "no quest ID")
end)

test("hand-in picks no quest without an NPC or a quest ID it can read", function()
	local picked = {}
	local gossip = { { questID = 8, isComplete = true } }
	local function gossipUp()
		C_GossipInfo = {
			GetActiveQuests = function() return gossip end,
			SelectActiveQuest = function(id) picked[#picked + 1] = id end,
			GetAvailableQuests = function() return {} end,
		}
	end
	atNpc()
	gossipUp()
	W.questnpc, W.units.npc = nil, nil
	W.active = { { 4, true } }
	fire("QUEST_GREETING")
	fire("GOSSIP_SHOW")
	eq(#W.activePicks + #picked, 0, "nobody to talk to")
	atNpc()
	gossipUp()
	W.questFromNpc, W.gossipFromNpc = false, false
	W.active = { { 4, true } }
	fire("QUEST_GREETING")
	fire("GOSSIP_SHOW")
	eq(#W.activePicks + #picked, 0, "a player")
	atNpc()
	W.active = { { 0, true }, { "x", true } }
	gossip = { { questID = 0, isComplete = true }, { isComplete = true } }
	gossipUp()
	fire("QUEST_GREETING")
	fire("GOSSIP_SHOW")
	eq(#W.activePicks + #picked, 0, "quest ID 0 or unreadable")
end)

test("hand-in: never from a player or without a quest giver; Shift and the switch stop it", function()
	atNpc()
	W.questFromNpc = false
	fire("QUEST_PROGRESS")
	fire("QUEST_COMPLETE")
	eq(W.completes + #W.rewards, 0, "a player's window")
	atNpc()
	W.questnpc = nil
	fire("QUEST_COMPLETE")
	eq(#W.rewards, 0, "no quest giver")
	atNpc()
	W.shift = true
	fire("QUEST_COMPLETE")
	W.active = { { 4, true } }
	fire("QUEST_GREETING")
	eq(#W.rewards + #W.activePicks, 0, "Shift held")
	atNpc({ turnInQuests = false })
	W.active = { { 4, true } }
	fire("QUEST_GREETING")
	fire("QUEST_PROGRESS")
	fire("QUEST_COMPLETE")
	eq(#W.activePicks + W.completes + #W.rewards, 0, "switched off")
end)

test("hand-in and pickup both work with Zygor loaded", function()
	questieDB({ [42] = 8 })
	atNpc()
	W.addonsLoaded = { ZygorGuidesViewerForever = true }
	W.printed = {}
	fire("QUEST_PROGRESS")
	fire("QUEST_COMPLETE")
	eq(W.completes, 1, "completed")
	eq(table.concat(W.rewards, ","), "0", "rewarded")
	fire("QUEST_DETAIL")
	eq(W.questAccepted, 1, "picked up")
end)

-- ---------------------------------------------------------------- escort: Yes for the team
local function follower(db)
	W.me = "Elya"
	party("Haplo", "Nyra")
	db = db or {}
	if db.escortYes == nil then db.escortYes = true end
	login(db, standardTeam("Haplo"))
end

local function prompt(from)
	fire("QUEST_ACCEPT_CONFIRM", from or "Haplo", "Rescue OOX-09/HL!", 836)
	W.popup = "QUEST_ACCEPT"
end

local function ask(id, at, from)
	addon(from or "Haplo", "C|" .. (id or 836) .. "|" .. (at or GetServerTime()))
end

test("escort: the leader accepting an escort asks the followers once; another quest or the switch off sends nothing", function()
	W.me = "Haplo"
	party("Elya", "Nyra")
	login({ escortYes = true, autoShareQuests = "off" }, standardTeam("Haplo"))
	local starts = HB.QuestDB.StartsForGroup
	HB.QuestDB.StartsForGroup = function(id) return id == 836 end
	fire("QUEST_ACCEPTED", 835)
	eq(#sentMatching("^C|"), 0, "not an escort")
	fire("QUEST_ACCEPTED", 836)
	eq(#sentMatching("^C|836|%d+$"), 1, "the escort's ID to the group")
	HB.SetOption("escortYes", false)
	fire("QUEST_ACCEPTED", 836)
	eq(#sentMatching("^C|"), 1, "switched off: nothing more")
	HB.QuestDB.StartsForGroup = starts
end)

test("escort: a follower says Yes to the leader's prompt for that quest, ask before or after the prompt, once", function()
	follower()
	prompt()
	ask()
	eq(W.confirms, 1, "prompt, then the ask: Yes")
	ask()
	eq(W.confirms, 1, "once per prompt")
	W.popup = nil   -- answered: the prompt is gone
	advance(1)      -- the leader takes it again: a new ask
	ask()
	prompt()   -- the game shows the prompt after its event has run
	eq(W.confirms, 1, "not before the prompt shows")
	advance(0.1)
	eq(W.confirms, 2, "the ask first, then the prompt: Yes once it shows")
end)

test("escort: an ask counts once: its copy gives no second Yes, also after another ask", function()
	follower()
	local first = GetServerTime()
	prompt()
	ask(nil, first)
	eq(W.confirms, 1, "the ask: Yes")
	W.popup = nil
	prompt()
	ask(nil, first)
	advance(0.1)
	eq(W.confirms, 1, "the same ask again, the prompt open again")
	advance(1)
	W.popup = nil
	prompt()
	ask()
	eq(W.confirms, 2, "a new ask a second later: Yes")
	advance(1)
	W.popup = nil
	prompt()
	ask(nil, first)
	advance(0.1)
	eq(W.confirms, 2, "the first ask again after another")
end)

test("escort: a copy of an ask not yet used does not keep it fresh", function()
	follower()
	local sent = GetServerTime()
	ask(nil, sent)
	advance(5)
	ask(nil, sent)   -- its copy, still within the ask's own 5 seconds
	advance(4)
	prompt()
	advance(0.1)
	eq(W.confirms, 0, "a prompt 9 seconds after the ask was sent")
end)

test("escort: no Yes for another quest, another member, a prompt someone else started, a stale or future ask, a closed prompt, the switch off", function()
	follower()
	prompt()
	ask(837)
	eq(W.confirms, 0, "another quest")
	ask(nil, nil, "Nyra")
	eq(W.confirms, 0, "not the leader")
	ask(nil, GetServerTime() - 10)
	eq(W.confirms, 0, "a stale ask")
	ask(nil, GetServerTime() + 3)
	eq(W.confirms, 0, "an ask from the future")
	advance(6)
	ask()
	eq(W.confirms, 0, "the prompt more than 5 seconds older than the ask")
	prompt("Nyra")
	ask()
	eq(W.confirms, 0, "a prompt Nyra started")
	advance(6)   -- the asks above gone stale
	prompt()
	W.popup = nil
	ask()
	eq(W.confirms, 0, "the prompt closed")
	follower({ escortYes = false })
	prompt()
	ask()
	eq(W.confirms, 0, "switched off on the follower")
end)

test("escort: a Yes the game refuses is said once, and the follower clicks itself", function()
	follower()
	ConfirmAcceptQuest = function() fire("ADDON_ACTION_BLOCKED", "HaploBox", "ConfirmAcceptQuest()") end
	prompt()
	ask()
	eq(printedMatching("did not let HaploBox say Yes to"), 1, "said")
	fire("ADDON_ACTION_BLOCKED", "HaploBox", "ConfirmAcceptQuest()")
	eq(printedMatching("did not let HaploBox say Yes to"), 1, "once")
	ConfirmAcceptQuest = function() W.confirms = W.confirms + 1 end
end)

-- ---------------------------------------------------------------- leave with the leader
test("leaving a group resets the leader-present flag", function()
	W.me = "Elya"
	party("Haplo")
	login({ autoLeaveWithLeader = true }, standardTeam("Haplo"))
	fire("GROUP_ROSTER_UPDATE")
	W.units = {}               -- this toon leaves while the leader is still there
	fire("GROUP_ROSTER_UPDATE")
	party("Friend")            -- joins someone else's group
	fire("GROUP_ROSTER_UPDATE")
	eq(W.left, 0, "does not leave the new group")
	party("Friend", "Haplo")
	fire("GROUP_ROSTER_UPDATE")
	W.units.party2 = nil       -- now the leader leaves
	fire("GROUP_ROSTER_UPDATE")
	eq(W.left, 1, "leaves when the leader leaves")
end)

-- ---------------------------------------------------------------- roles
test("role check: a stored role outside the set is not answered", function()
	W.me = "Elya"
	login({}, { leader = "Haplo", roles = { Elya = "damager" } })
	fire("LFG_ROLE_CHECK_SHOW")
	eq(W.lfgRoles, nil, "not answered")
	HaploBoxTeam.roles.Elya = "dps"
	fire("LFG_ROLE_CHECK_SHOW")
	eq(W.lfgRoles[4], true, "dps answered")
end)

test("/hb role refuses unknown roles", function()
	login({}, standardTeam("Haplo"))
	SlashCmdList.HAPLOBOX("role damager")
	eq(HB.MyRole(), "tank", "unchanged")
	eq(printedMatching("role must be tank, healer, dps"), 1, "message")
end)

-- ---------------------------------------------------------------- status
test("/hb status reads loot through the modern API", function()
	party("Elya")
	login({}, standardTeam("Haplo"))
	SlashCmdList.HAPLOBOX("status")
	eq(printedMatching("loot: free for all"), 1, "loot shown")
end)
