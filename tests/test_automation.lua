-- Send queue (F-3), quests (F-4), leaving with the leader (F-5), roles (M-1) and
-- the status line (M-3).

-- ---------------------------------------------------------------- send queue
test("a burst stays within the allowance and the rest goes out later", function()
	party("Elya")
	login({}, standardTeam("Haplo"))
	for i = 1, 12 do addon("Elya", "R|dps|Elya") SlashCmdList.HAPLOBOX("role tank") end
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
	W.printed = {}
	fire("QUEST_DETAIL")
	local said = table.concat(W.printed, "\n")
	return W.questAccepted, said
end

test("a shared quest that starts for the whole group (an escort) is left to the player", function()
	questieDB({ [42] = 2 + 8 })   -- party-accept
	local n, said = sharedByLeader()
	eq(n, 0, "party-accept: not accepted")
	assert(said:find("starts for the whole group"), said)
	questieDB({ [42] = 1 })       -- stay alive (an escort)
	n = select(1, sharedByLeader())
	eq(n, 0, "stay-alive: not accepted")
end)

test("a shared quest HaploBox cannot classify is left to the player", function()
	local n, said = sharedByLeader()
	eq(n, 0, "no QuestieDB: not accepted")
	assert(said:find("left to you"), said)
	questieDB({ [7] = 8 })
	eq(select(1, sharedByLeader()), 0, "no record for the quest: not accepted")
	questieDB({ [42] = 8 }, false)
	eq(select(1, sharedByLeader()), 0, "another contract: not accepted")
	questieDB({ [42] = 0 })
	eq(select(1, sharedByLeader()), 0, "a record without a flag mask: not accepted")
	questieDB({ [42] = math.huge })
	eq(select(1, sharedByLeader()), 0, "a mask out of range: not accepted")
	questieDB({ [42] = 8 })
	eq(select(1, sharedByLeader()), 1, "a mask without group flags: accepted")
end)

-- ---------------------------------------------------------------- pickup
local function npcOffer(settings, startItemID)
	W.me = "Haplo"
	login(settings or {}, standardTeam("Haplo"))
	W.questnpc, W.questFromNpc = "Marshal Dughan", true
	W.printed = {}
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
	W.questnpc = nil
	W.printed = {}
	fire("QUEST_DETAIL")
	eq(W.questAccepted, 0, "no quest giver")
	QuestFlagsPVP = nil
	eq(select(1, npcOffer()), 0, "the PvP check is missing: not known")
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

test("pickup: Shift skips, the switch turns it off, Zygor loaded keeps it passive", function()
	questieDB({ [42] = 8 })
	W.shift = true
	eq(select(1, npcOffer()), 0, "Shift held")
	W.shift = false
	eq(select(1, npcOffer({ pickupQuests = false })), 0, "switched off")
	W.addonsLoaded = { ZygorGuidesViewerForever = true }
	local n, said = npcOffer()
	eq(n, 0, "Zygor loaded")
	assert(said:find("Zygor"), said)
	eq(npcOffer() and #W.printed, 0, "Zygor said once")
	W.addonsLoaded = nil
	C_AddOns.IsAddOnLoaded = function() error("not now") end
	eq(select(1, npcOffer()), 0, "the load state cannot be read: not known")
	C_AddOns.IsAddOnLoaded = function() end
	eq(select(1, npcOffer()), 0, "no answer: not known")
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
