-- Core fixes from the 2026-12-04 code review: send queue, stats checks, leader and team checks.

test("a leader change drops only the whispers queued for the old leader, and tells their senders", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	W.sent = {}
	W.sendResults = { 3 }   -- throttled: both stay queued until the next drain
	local failed = {}
	HB.Whisper("Haplo", "W|x|y|1|1|hi", function() failed[#failed + 1] = "to old leader" end)
	HB.Whisper("Nyra", "B|done|x", function() failed[#failed + 1] = "to Nyra" end)
	HB.SetLeaderRaw("Elya")
	eq(table.concat(failed, ","), "to old leader", "only the old leader's whisper, with its callback")
	advance(10)
	eq(#sentMatching("^B|done", "WHISPER"), 1, "the other whisper still goes")
	eq(#sentMatching("^W|x", "WHISPER"), 0, "the old leader's does not")
end)

test("stats with negative, fractional or huge numbers are dropped field by field", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	addon("Elya", "S|-3|1.5|99999999999|5|100|10|20|-1|||||")
	local s = HB.stats[HB.Norm("Elya")]
	eq(s.lvl, nil, "negative level")
	eq(s.xp, nil, "fraction")
	eq(s.xpMax, nil, "too big")
	eq(s.rest, 5, "fine")
	eq(s.copper, 100, "fine")
	eq(s.ammo, nil, "negative ammo")
	addon("Elya", "S|60|0|0|0|99999990000|10|20|0|||||")
	eq(HB.stats[HB.Norm("Elya")].copper, 99999990000, "a balance near the gold cap")
end)

test("short names are one value; /hb leader refuses a target that is not a player", function()
	login({}, standardTeam("Haplo"))
	eq(select("#", HB.ShortName("Elya-Realm")), 1, "one return value")
	eq(HB.ShortName("Elya-Realm"), "Elya", "the name")
	W.units.target = "Hogger"
	UnitIsPlayer = function(u) return u ~= "target" end
	SlashCmdList.HAPLOBOX("leader")
	eq(HaploBoxTeam.leader, "Haplo", "/hb leader on an NPC target: unchanged")
	assert(W.printed[#W.printed]:find("player character"), "says why")
	HB.SetLeaderName(HB.UnitIdent("target"), true)
	eq(HaploBoxTeam.leader, "Haplo", "the key binding: unchanged")
	SlashCmdList.HAPLOBOX("leader Hogger")
	eq(HaploBoxTeam.leader, "Hogger", "a typed name does not look at the target")
end)

test("leaving with the leader waits while a name cannot be read", function()
	party("Elya", "Nyra")
	W.me = "Elya"
	W.units = { party1 = "Haplo", party2 = "Nyra" }
	login({ autoLeaveWithLeader = true }, standardTeam("Haplo"))
	fire("GROUP_ROSTER_UPDATE")
	W.units.party1 = "Unknown"
	fire("GROUP_ROSTER_UPDATE")
	eq(W.left, 0, "an unreadable leader name is not the leader leaving")
	W.units.party1 = "Zed"   -- the unreadable name was a stranger: the leader left
	fire("UNIT_NAME_UPDATE", "party1")
	eq(W.left, 1, "checked again when the name resolves")
end)

test("/hb team refuses a team whose names do not fit one message", function()
	local names = {}
	for i = 1, 4 do names[i] = "Averyveryverylongcharactername" .. i .. "-Averyveryverylongrealmname" end
	party(unpack(names))
	login({}, { leader = "Haplo", order = { "Haplo" }, roles = {} })
	W.sent = {}
	HB.SetTeamFromGroup()
	-- four new names ask first; confirm with the same group
	local _, key = HB.GroupStatus()
	HB.SetTeamFromGroup(key)
	advance(5)
	eq(#sentMatching("^M|"), 0, "nothing sent")
end)

test("/hb team: a send still queued when someone else joins does not go out", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	W.sent = {}
	W.sendResults = { 3, 3 }
	HB.SetTeamFromGroup()
	W.units.party3 = "Mallory"
	fire("GROUP_ROSTER_UPDATE")
	advance(10)
	eq(#sentMatching("^M|", "PARTY"), 0, "the queued team never reaches the new party")
	assert(HB.TeamUnsent(), "and it is not marked as sent")
end)

test("leaving with the leader: a new leader outside the group is not someone leaving", function()
	W.me = "Elya"
	W.units = { party1 = "Haplo", party2 = "Nyra" }
	login({ autoLeaveWithLeader = true }, standardTeam("Haplo"))
	fire("GROUP_ROSTER_UPDATE")
	HB.SetLeaderName("Zed")
	fire("UNIT_NAME_UPDATE", "party2")
	fire("UNIT_CONNECTION", "party1")
	eq(W.left, 0, "stays")
end)

test("an unknown error code from a team member is not printed", function()
	party("Elya", "Nyra")
	login({ showRelayedErrors = true }, standardTeam("Haplo"))
	W.printed = {}
	addon("Elya", "E|\124cffff0000you are hacked")
	eq(#W.printed, 0, "nothing printed")
end)

test("two leader changes in the same second still order: the second one is newer", function()
	login({}, standardTeam("Haplo"))
	HB.SetLeaderName("Elya")
	local first = HaploBoxTeam.leaderEpoch
	HB.SetLeaderName("Nyra")
	assert(HaploBoxTeam.leaderEpoch > first, "epoch went up")
end)

test("the role keys update once for a burst of name events, and not for other units", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	local calls, upd = 0, HB.UpdateRoleControls
	HB.UpdateRoleControls = function(...) calls = calls + 1 return upd(...) end
	for _ = 1, 5 do fire("UNIT_NAME_UPDATE", "party1") end
	fire("UNIT_NAME_UPDATE", "nameplate3")
	advance(1)
	eq(calls, 1, "one update")
	fire("UNIT_NAME_UPDATE", "target")
	advance(1)
	eq(calls, 1, "a target's name changes nothing")
	HB.UpdateRoleControls = upd
end)

test("a team member outside the group gets a plain row, never a secure row without a unit", function()
	party("Elya")
	login({ teamHeader = false }, standardTeam("Haplo"))
	for i = 1, 3 do
		local r = _G["HaploBoxPartyRow" .. i]
		if r and r:IsShown() then assert(r.attrs.unit, "shown secure row " .. i .. " has a unit") end
	end
	eq(HaploBoxAwayRow1.name, "Nyra", "Nyra on a plain row")
	assert(HaploBoxAwayRow1:IsShown(), "shown")
end)

test("an absent early team member: every secure row is listed, and all go when the header takes over", function()
	W.header = true   -- the client has group headers (switched on below)
	W.units = { party1 = "Nyra" }   -- Elya (before Nyra in the order) is not in the group
	login({ teamHeader = false }, standardTeam("Haplo"))
	local seen = {}
	for _, r in ipairs(HB.AllPartyRows()) do if r.unit then seen[r.unit] = true end end
	assert(seen.player and seen.party1, "both secure rows listed")
	HB.SetOption("teamHeader", true)
	advance(1)
	HB.LayoutPartyFrame()
	for i = 1, 3 do
		local r = _G["HaploBoxPartyRow" .. i]
		if r then
			eq(r:IsShown(), false, "secure row " .. i .. " hidden")
			eq(r.attrs.unit, nil, "secure row " .. i .. " unbound")
		end
	end
end)

test("hazards: a list that would pass the setting's limit changes neither list", function()
	login({}, standardTeam("Haplo"))
	local ids = {}
	for i = 1, 40 do ids[#ids + 1] = tostring(100000 + i) end
	HB.SetOption("hazardAdd", table.concat(ids, ","):sub(1, 196))
	HB.SetOption("hazardIgnore", "555")
	local add, ign = HB.db.hazardAdd, HB.db.hazardIgnore
	SlashCmdList.HAPLOBOX("hazards add 999999")
	eq(HB.db.hazardAdd, add, "add list unchanged")
	eq(HB.db.hazardIgnore, ign, "ignore list unchanged")
end)

test("hazards: only whole spell IDs are taken", function()
	login({}, standardTeam("Haplo"))
	HB.SetOption("hazardAdd", "")
	for _, bad in ipairs({ "1.5", "1e3", "-4", "0", "99999999999" }) do
		SlashCmdList.HAPLOBOX("hazards add " .. bad)
		eq(HB.db.hazardAdd, "", bad .. " refused")
	end
	SlashCmdList.HAPLOBOX("hazards add 1234")
	eq(HB.db.hazardAdd, "1234", "a whole ID taken")
end)

test("one class colour for every view: the game's, then a class-colour addon's, then the built-in one", function()
	login({}, standardTeam("Haplo"))
	local savedC, savedCustom = C_ClassColor, CUSTOM_CLASS_COLORS
	C_ClassColor = nil
	CUSTOM_CLASS_COLORS = { MAGE = { r = 0.1, g = 0.2, b = 0.3 } }
	local r = HB.Style.ClassColor("MAGE")
	eq(r, 0.1, "the addon's table")
	C_ClassColor = { GetClassColor = function() return { r = 0.5, g = 0.5, b = 0.5 } end }
	eq((HB.Style.ClassColor("MAGE")), 0.5, "the game's own colour first")
	C_ClassColor = { GetClassColor = function() error("no") end }
	eq((HB.Style.ClassColor("MAGE")), 0.1, "a failing game API falls back")
	C_ClassColor = nil
	eq((HB.Style.ClassColor("PALADIN")), RAID_CLASS_COLORS.PALADIN.r, "a class the addon's table lacks: the built-in colour")
	C_ClassColor, CUSTOM_CLASS_COLORS = savedC, savedCustom
end)

test("a message field loses its separators; anything but text is nil", function()
	login({}, standardTeam("Haplo"))
	eq(HB.CleanField("a|b||c"), "abc", "pipes gone")
	eq(HB.CleanField(nil), nil, "nil")
	eq(HB.CleanField(5), nil, "a number")
end)

test("the group units: party1-4 that exist, raid1-N in a raid, none solo", function()
	login({}, standardTeam("Haplo"))
	eq(#HB.GroupUnits(), 0, "solo")
	party("Elya", "Nyra")
	eq(table.concat(HB.GroupUnits(), ","), "party1,party2", "party")
	W.raid = true
	W.units = { player = "Haplo", raid1 = "Haplo", raid2 = "Elya", raid3 = "Nyra", raid5 = "Vex" }   -- raid4 missing
	eq(table.concat(HB.GroupUnits(), ","), "raid1,raid2,raid3", "raid: the player's own raid unit too, a missing one skipped")
	W.raid = nil
end)

test("the settings window redraws once for a burst of roster events, and not for a nameplate's name", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	advance(1)
	local n, refresh = 0, HB.RefreshSettingsViews
	HB.RefreshSettingsViews = function(...) n = n + 1 return refresh(...) end
	for _ = 1, 5 do fire("GROUP_ROSTER_UPDATE") fire("UNIT_CONNECTION", "party1") end
	fire("UNIT_NAME_UPDATE", "nameplate4")
	advance(1)
	HB.RefreshSettingsViews = refresh
	eq(n, 1, "one redraw")
end)

test("a profile check that keeps the same profile still redraws the settings (what waits)", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	advance(1)
	local n, refresh = 0, HB.RefreshSettingsViews
	HB.RefreshSettingsViews = function(...) n = n + 1 return refresh(...) end
	HB.Profiles.Check()
	advance(1)
	eq(n, 1, "a check with the same profile and reason redraws")
	fire("UNIT_NAME_UPDATE", "nameplate7")   -- alone, after the burst settled
	advance(1)
	eq(n, 1, "a nameplate's name redraws nothing")
	HB.Profiles.New("B")
	advance(1)
	n = 0
	W.combat = true
	HB.Profiles.Pick("B")
	advance(1)
	assert(HB.Profiles.Waiting(), "the switch waits for combat")
	assert(n >= 1, "the settings show it waiting")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	HB.RefreshSettingsViews = refresh
end)

test("every choice setting accepts its default and refuses values its list lacks, module settings too", function()
	login({}, standardTeam("Haplo"))
	local checked = 0
	for _, key in ipairs({ "teamFrame", "teamFrameView", "autoShareQuests", "ammoLow", "nodeExpiry", "styleFont",
		"styleAccent", "decurseSize", "meterWindows", "meterKind1", "meterSeg1", "meterKind2", "meterSeg2",
		"meterKind3", "meterSeg3", "tradeReserve" }) do
		eq(HB.CheckOption(key, HB.DEFAULTS[key]), HB.DEFAULTS[key], key .. " default allowed")
		eq(HB.CheckOption(key, "bogus"), nil, key .. " refuses an unknown value")
		checked = checked + 1
	end
	eq(checked, 16, "all checked")
end)

test("preset lists with a range keep another valid number, through a profile export and import too", function()
	login({}, standardTeam("Haplo"))
	HB.SetOption("tradeReserve", "30")
	HB.SetOption("decurseSize", "24")
	eq(HB.db.tradeReserve, "30", "a whole number in range is kept")
	eq(HB.Option("decurseSize"), "24", "another size the bar can draw")
	eq(HB.layout.decurseSize, "24", "kept in the layout")
	local text = HB.Profiles.Export(HB.Profiles.Active())
	assert(type(text) == "string", "exported")
	assert(HB.Profiles.Import(text, "Copy"), "imported")
	eq(HaploBoxDB.profiles.Copy.decurseSize, nil, "the size belongs to the layout: not in the string")
	eq(HaploBoxDB.profiles.Copy.tradeReserve, nil, "the reserve is this toon's own: not in the string")
	eq(HB.SetOption("tradeReserve", "5000"), "5000", "a big reserve (keep everything) is kept")
	for _, bad in ipairs({ "abc", "2.5", "-1", "1e3", string.rep("9", 400) }) do
		eq(HB.CheckOption("tradeReserve", bad), nil, bad:sub(1, 12) .. " refused")
	end
	eq(HB.CheckOption("decurseSize", "8"), nil, "below the range")
	eq(HB.CheckOption("teamFrameView", "7"), nil, "a list without a range stays strict")
end)

test("before login only the plain realm name is known: a name with my realm still matches", function()
	local savedN, savedRealm = GetNormalizedRealmName, W.realm
	GetNormalizedRealmName = function() return nil end
	W.realm = "Azjol-Nerub"
	login({}, standardTeam("Haplo"))
	eq(HB.Norm("Bob-AzjolNerub"), "bob", "my realm, written without the hyphen")
	eq(HB.Norm("Bob-Other"), "bob-other", "another realm stays")
	GetNormalizedRealmName = function() return "AzjolNerub" end
	eq(HB.Norm("Bob-AzjolNerub"), "bob", "after login, the game's own spelling")
	GetNormalizedRealmName = savedN
	W.realm = savedRealm
end)

test("after combat: one call per key in the order first asked; cancel, replace, re-ask and errors", function()
	login({}, standardTeam("Haplo"))
	local ran = {}
	W.combat = true
	HB.AfterCombat("a", function() ran[#ran + 1] = "a" HB.CancelAfterCombat("c") HB.AfterCombat("a", function() ran[#ran + 1] = "a again" end) end)
	HB.AfterCombat("b", function() error("broken b") end)
	HB.AfterCombat("c", function() ran[#ran + 1] = "c" end)
	HB.AfterCombat("d", function() ran[#ran + 1] = "d old" end)
	HB.AfterCombat("d", function() ran[#ran + 1] = "d" end)
	local errs = {}
	local savedHandler = geterrorhandler
	geterrorhandler = function() return function(e) errs[#errs + 1] = tostring(e) end end
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(table.concat(ran, ","), "a,d", "in order; c cancelled by a; d replaced in its place")
	eq(#errs, 1, "the error reported")
	assert(errs[1]:find("broken b"), errs[1])
	fire("PLAYER_REGEN_ENABLED")
	eq(table.concat(ran, ","), "a,d,a again", "a's re-ask waited for the next end of combat")
	fire("PLAYER_REGEN_ENABLED")
	eq(#ran, 3, "nothing runs twice")
	geterrorhandler = savedHandler
end)

test("after combat: cancel and re-ask before or during the drain never runs a key twice or early", function()
	login({}, standardTeam("Haplo"))
	local ran = {}
	W.combat = true
	HB.AfterCombat("x", function() ran[#ran + 1] = "x1" end)
	HB.CancelAfterCombat("x")
	HB.AfterCombat("x", function() ran[#ran + 1] = "x2" HB.AfterCombat("x", function() ran[#ran + 1] = "x3" end) end)
	HB.AfterCombat("a", function()
		ran[#ran + 1] = "a"
		HB.CancelAfterCombat("b")
		HB.AfterCombat("b", function() ran[#ran + 1] = "b new" end)
	end)
	HB.AfterCombat("b", function() ran[#ran + 1] = "b old" end)
	local savedHandler = geterrorhandler
	geterrorhandler = function() return function() error("the handler itself fails") end end
	HB.AfterCombat("c", function() error("c fails") end)
	HB.AfterCombat("d", function() ran[#ran + 1] = "d" end)
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(table.concat(ran, ","), "x2,a,d", "x once, b neither old nor new now; a failing handler stops nothing")
	fire("PLAYER_REGEN_ENABLED")
	eq(table.concat(ran, ","), "x2,a,d,x3,b new", "the re-asks at the next end of combat, in order")
	geterrorhandler = savedHandler
end)

test("HB.Call: the first result of a call that works and is readable, else nil", function()
	login({}, standardTeam("Haplo"))
	eq(HB.Call(function(a, b) return a + b, "second" end, 1, 2), 3, "the first result only")
	eq(select("#", HB.Call(function() return 1, 2 end)), 1, "one value")
	eq(HB.Call(function() return false end), false, "false stays false")
	eq(HB.Call(nil), nil, "no function")
	eq(HB.Call("UnitName"), nil, "not a function")
	eq(HB.Call(function() error("refused") end), nil, "an error")
	W.secrets = { [7] = true }
	eq(HB.Call(function() return 7 end), nil, "a secret answer")
	W.secrets = nil
end)

test("HB.PCall: pcall's status and results, false when there is no function", function()
	login({}, standardTeam("Haplo"))
	local ok, a, b = HB.PCall(function(x) return x, nil end, "v")
	eq(ok, true) eq(a, "v") eq(b, nil)
	ok, a = HB.PCall(function() return nil end)
	eq(ok, true, "a nil result is a call that worked") eq(a, nil)
	eq(HB.PCall(nil), false, "no function")
	eq((HB.PCall(function() error("refused") end)), false, "an error")
end)

test("the Esc > Options > AddOns entry is registered with the game's settings", function()
	login({}, standardTeam("Haplo"))
	eq(W.settingsCategory and W.settingsCategory.name, "HaploBox")
	eq(W.settingsCategory.frame, HaploBoxOptions)
end)

test("an error in an event handler, a team callback or a send callback reaches the game's error handler, and the rest still run", function()
	local ran = {}
	local m = HB.NewModule("probe")
	function m:OnEnable()
		self:RegisterEvent("PLAYER_TARGET_CHANGED", function() error("event boom") end)
		self:RegisterEvent("PLAYER_TARGET_CHANGED", function() ran[#ran + 1] = "event" end)
		self:RegisterCallback("TeamChanged", function() error("callback boom") end)
		self:RegisterCallback("TeamChanged", function() ran[#ran + 1] = "callback" end)
	end
	party("Elya")
	login({}, standardTeam("Haplo"))
	W.reported = {}
	fire("PLAYER_TARGET_CHANGED")
	HB.Notify("TeamChanged")
	eq(table.concat(ran, ","), "event,callback", "the other handlers ran")
	eq(#W.reported, 2, "both errors reported")
	assert(W.reported[1]:find("event boom") and W.reported[2]:find("callback boom"), table.concat(W.reported, " | "))
	W.reported = {}
	HB.SendGroupChecked("PING", function() error("ok boom") end)
	HB.SendGroupChecked("PING2", function() ran[#ran + 1] = "next sent" end)
	HB.SendGroupChecked("PING3", nil, function() error("check boom") end)
	advance(3)
	eq(ran[#ran], "next sent", "the queue went on")
	eq(#W.reported, 2, "the send callback's and the check's errors")
	assert(W.reported[1]:find("ok boom") and W.reported[2]:find("check boom"), table.concat(W.reported, " | "))
	W.reported = {}
end)

test("saved values of another type are dropped at load and named once in chat", function()
	party("Elya", "Nyra")
	HaploBoxCharDB = { guideSkips = 3, guidePoint = { map = "Elwynn", x = 0.5, y = 0.5 }, guideQuest = 7,
		loadoutBackup = { set = 1, slots = { [1] = 7 }, keys = {}, created = { { name = "HB x", body = 5 } } } }
	local atLoad = {}
	W.printed = atLoad   -- login clears the chat once it is done
	login({ spellMacros = { ["Player-1"] = { ["c:Fireball"] = 5 }, ["Player-2"] = { ["c:Frostbolt"] = "HB c Frostbolt" } },
		guideCrossings = { [1415] = { ["12:40"] = { 5 } } } },
		{ leader = "Haplo", order = "Haplo, Elya", roles = { Haplo = "tank" }, leaderEpoch = "soon" })
	eq(HaploBoxTeam.order, nil, "team order")
	eq(HaploBoxTeam.leaderEpoch, nil, "epoch")
	eq(HaploBoxTeam.leader, "Haplo", "a good value stays")
	eq(HaploBoxCharDB.guideSkips, nil, "skips")
	eq(HaploBoxCharDB.guidePoint, nil, "a pin without its numbers")
	eq(HaploBoxCharDB.guideQuest, 7, "kept")
	eq(HaploBoxCharDB.loadoutBackup, nil, "an undo with a damaged slot and macro")
	eq(HaploBoxDB.guideCrossings, nil, "a crossing that is no point pair")
	eq(HaploBoxDB.spellMacros["Player-1"], nil, "a macro name that is no text")
	eq(HaploBoxDB.spellMacros["Player-2"]["c:Frostbolt"], "HB c Frostbolt", "kept")
	W.printed = atLoad
	eq(printedMatching("damaged"), 1, "said once")
	fire("GROUP_ROSTER_UPDATE")
	advance(5)
	eq(#W.reported, 0, "no errors after: " .. tostring(W.reported[1]))
	HaploBoxCharDB = nil
end)

test("a saved root of another type starts empty and is named in chat", function()
	HaploBoxCharDB = 7
	local atLoad = {}
	W.printed = atLoad
	login("junk", 5)
	eq(type(HaploBoxDB), "table", "settings")
	eq(type(HaploBoxTeam), "table", "team")
	eq(type(HaploBoxCharDB), "table", "character")
	W.printed = atLoad
	eq(printedMatching("dropped:|r HaploBoxDB, HaploBoxTeam, HaploBoxCharDB"), 1, "named")
	HaploBoxCharDB = nil
end)

test("saved values of the right shape stay as they are", function()
	local backup = { set = 1, slots = { [1] = false, [2] = { kind = "macro", name = "HB x", body = "/y", char = false },
		[3] = { kind = "spell", id = 133, name = "Fireball" } },
		keys = { a = { key = "F", before = false, ctx = 1 }, b = { key = "G", before = "JUMP" } },
		created = { { name = "HB x", body = "/y" } } }
	local walked = { [1415] = { ["12:40"] = { { ax = 1, ay = 2, bx = 3, by = 4, n = 2 } } } }
	HaploBoxCharDB = { loadoutBackup = backup, guidePoint = { map = 1429, x = 0.5, y = 0.5 } }
	local atLoad = {}
	W.printed = atLoad
	login({ guideCrossings = walked }, standardTeam("Haplo"))
	eq(HaploBoxCharDB.loadoutBackup, backup, "undo kept")
	eq(HaploBoxDB.guideCrossings, walked, "crossings kept")
	eq(HaploBoxCharDB.guidePoint.map, 1429, "pin kept")
	W.printed = atLoad
	eq(printedMatching("damaged"), 0, "nothing said")
	HaploBoxCharDB = nil
end)

test("a sound set by hand is saved as an export keeps it", function()
	login({}, standardTeam("Haplo"))
	eq(HB.SetSound("followOn", "a|b"), "ab", "no pipes")
	eq(HB.db.sounds.followOn, "ab", "saved so")
	eq(#HB.SetSound("followOn", string.rep("x", 150)), 100, "at most 100 letters")
	eq(HB.SetSound("followOn", "0"), nil, "no sound kit 0")
	eq(#HB.db.sounds.followOn, 100, "kept the last good one")
	eq(HB.SetSound("followOn", "off"), false, "off")
	eq(HB.SetSound("followOn", "8959"), 8959, "a sound kit id")
end)

test("a group unit is the player or a party or raid member token; nothing else, and no other type", function()
	for _, u in ipairs({ "player", "party1", "party4", "raid1", "raid40" }) do eq(HB.IsGroupUnit(u), true, u) end
	for _, u in ipairs({ "target", "partypet1", "party12", "raidpet3", "nameplate1", "", 1, false }) do
		eq(HB.IsGroupUnit(u), false, tostring(u))
	end
	eq(HB.IsGroupUnit(nil), false, "nil")
end)
