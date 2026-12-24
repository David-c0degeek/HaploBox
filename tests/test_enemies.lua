-- Enemy players: sightings from nameplates, target, focus, mouseover and casts, a nearby
-- and a last-hour list in memory, a saved ignore list, and a follower's sightings sent to
-- the leader. The part is off by default; these tests switch it on.

local function start(db)
	db = db or {}
	db.modules = db.modules or { enemies = true }
	login(db, standardTeam("Haplo"))
end

local function seen() return select(2, HB.Test.Enemies()) end
local function entry(name) return seen()[HB.Norm(name)] end
-- a saved list entry's name while it is on the list, "off" for a kept removal
local function listed(list, key)
	local e = list and list[key]
	return e and (e.off and "off" or e.name) or nil
end
-- a saved list entry, as the lists keep them
-- which list a player is on as the part sees it ("i" or "k"), its name or nil
local function onList(id, key) return select(6, HB.Test.Enemies())(id, key) end
local function E(name, at, off) return { name = name, at = at or 1, off = off } end
local function count()
	local n = 0
	for _ in pairs(seen()) do n = n + 1 end
	return n
end

-- an enemy player on a unit token
local function enemy(u, name, extra)
	W.units[u] = name
	W.enemies = W.enemies or {}
	W.enemies[u] = true
	for k, v in pairs(extra or {}) do
		W[k] = W[k] or {}
		W[k][u] = v
	end
end

local function plate(u, name, extra)
	enemy(u, name, extra)
	fire("NAME_PLATE_UNIT_ADDED", u)
end

local function openWin()
	local win = HB.Test.Enemies()
	if not win:IsShown() then SlashCmdList.HAPLOBOX("enemies") end
	win.scripts.OnShow(win)
	return win
end

local function shownRows(win)
	local out = {}
	for _, r in ipairs(win.rows) do if r.entry and r.shown ~= false then out[#out + 1] = r end end
	return out
end

local function tab(win, id)
	for _, b in ipairs(win.tabs) do if b.id == id then b.scripts.OnClick(b) end end
end

test("an enemy player on a nameplate is listed with its level, class, guild and zone", function()
	start()
	W.zone = "Stranglethorn Vale"
	plate("nameplate1", "Gank", { levels = 58, classes = "ROGUE", guilds = "Reds" })
	local e = entry("Gank")
	eq(e.name, "Gank", "the name")
	eq(e.level, 58, "the level")
	eq(e.class, "ROGUE", "the class file")
	eq(e.guild, "Reds", "the guild")
	eq(e.zone, "Stranglethorn Vale", "the zone")
	eq(e.by, nil, "seen by this toon")
	W.units.nameplate2 = "Friendly Paladin"
	fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
	eq(entry("Friendly Paladin"), nil, "not an enemy: not listed")
	W.questFromNpc, W.questnpc = true, "Raider"
	W.enemies.questnpc = true
	fire("NAME_PLATE_UNIT_ADDED", "questnpc")
	eq(entry("Raider"), nil, "an enemy NPC: not listed")
end)

test("target, focus, mouseover and a cast on a plate or those tokens are read", function()
	start()
	enemy("target", "Ata")
	fire("PLAYER_TARGET_CHANGED")
	enemy("focus", "Bea")
	fire("PLAYER_FOCUS_CHANGED")
	enemy("mouseover", "Cid")
	fire("UPDATE_MOUSEOVER_UNIT")
	eq(count(), 3, "the three tokens")
	enemy("nameplate4", "Dee")
	fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate4", "Cast-1", 133)
	eq(entry("Dee"), nil, "a plate not shown is not read")
	fire("NAME_PLATE_UNIT_REMOVED", "nameplate4")
	enemy("party1", "Eve")
	fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast-1", 133)
	eq(entry("Eve"), nil, "a group token is not read")
	plate("nameplate5", "Fay")
	W.now = W.now + 10
	fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate5", "Cast-1", 133)
	eq(entry("Fay").at, W.now, "a cast on a shown plate counts as a sighting")
end)

test("a skull and an unreadable level, and a field not read keep what was read before", function()
	start()
	plate("nameplate1", "Gank", { levels = -1, guilds = "Reds" })
	eq(entry("Gank").level, -1, "a skull")
	W.levels.nameplate1 = 0
	W.guilds.nameplate1 = nil
	fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	eq(entry("Gank").level, -1, "unknown this time: the earlier level stays")
	eq(entry("Gank").guild, "Reds", "no guild read this time: the earlier one stays")
end)

test("a secret name is skipped and taken after combat; a secret guild is unknown", function()
	start()
	W.secrets = { Gank = true, Reds = true }
	plate("nameplate1", "Gank")
	eq(entry("Gank"), nil, "a secret name: skipped")
	plate("nameplate2", "Hex", { guilds = "Reds" })
	eq(entry("Hex").guild, nil, "a secret guild: unknown, never the secret")
	W.secrets = {}
	fire("PLAYER_REGEN_ENABLED")
	eq(entry("Gank").name, "Gank", "read again after combat")
end)

test("the plates, target and focus are read again every 15 seconds", function()
	start()
	local ticker
	for _, t in ipairs(W.tickers or {}) do if t.every == 15 then ticker = t end end
	assert(ticker, "a 15 second ticker")
	enemy("target", "Ata")
	fire("PLAYER_TARGET_CHANGED")
	W.now = W.now + 50
	ticker.fn()
	eq(entry("Ata").at, W.now, "a target standing there stays fresh")
end)

test("a team member is never listed, even as an enemy", function()
	start()
	plate("nameplate1", "Elya")
	eq(entry("Elya"), nil, "a mind-controlled team member")
end)

test("nearby is the last minute, the last hour list the last hour; older and past 200 are dropped", function()
	start()
	local win = openWin()
	plate("nameplate1", "Old")
	W.now = W.now + 61
	plate("nameplate2", "New")
	advance(0)
	eq(#shownRows(win), 1, "nearby: the last minute only")
	eq(shownRows(win)[1].entry.name, "New", "the new one")
	tab(win, "hour")
	eq(#shownRows(win), 2, "the last hour: both")
	eq(shownRows(win)[1].entry.name, "New", "newest first")
	assert(shownRows(win)[2].info:GetText():find("Duskwood"), "the zone on the row")
	W.now = W.now + 3600
	plate("nameplate3", "Later")
	eq(entry("Old"), nil, "past an hour: dropped")
	for i = 1, 205 do
		W.now = W.now + 1
		plate("nameplate" .. (10 + i), "Foe" .. i)
	end
	eq(count(), 200, "at most 200")
	eq(entry("Foe5"), nil, "the oldest dropped")
	eq(entry("Foe205").name, "Foe205", "the newest kept")
end)

test("the window redraws every 5 seconds while shown, in one loop however often it opens", function()
	start()
	local win = openWin()
	SlashCmdList.HAPLOBOX("enemies")
	eq(win:IsShown(), false, "closed")
	openWin()
	local loops = 0
	for _, t in ipairs(W.timers) do if t.at == W.now + 5 then loops = loops + 1 end end
	eq(loops, 1, "one redraw loop")
	plate("nameplate1", "Gank")
	W.now = W.now + 1
	advance(5)
	assert(shownRows(win)[1].info:GetText():find("0:0[56] ago"), "the age redrawn")
end)

test("ignore from a row: gone from the lists at once, saved, not listed again; stop ignoring", function()
	local db = { modules = { enemies = true } }
	start(db)
	local win = openWin()
	plate("nameplate1", "Gank Smith")
	advance(0)
	local r = shownRows(win)[1]
	r.scripts.OnClick(r)
	local menu = HB.UI.OpenMenu()
	eq(menu.rows[1].label:GetText(), "Ignore", "the row's menu")
	menu.rows[1].scripts.OnClick(menu.rows[1])
	advance(0)
	eq(entry("Gank Smith"), nil, "gone from the lists")
	eq(#shownRows(win), 0, "and from the window")
	eq(listed(db.enemyIgnore, "gank smith"), "Gank Smith", "saved")
	fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	eq(entry("Gank Smith"), nil, "not listed again")
	tab(win, "ignored")
	r = shownRows(win)[1]
	eq(r.entry.name, "Gank Smith", "on the ignored tab")
	r.scripts.OnClick(r)
	menu = HB.UI.OpenMenu()
	eq(menu.rows[1].label:GetText(), "Stop ignoring", "its menu")
	menu.rows[1].scripts.OnClick(menu.rows[1])
	eq(listed(db.enemyIgnore, "gank smith"), "off", "off the list, the removal kept")
	fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	eq(entry("Gank Smith").name, "Gank Smith", "listed again")
end)

test("the saved ignore list is checked at load and holds at most 500", function()
	local saved = { ann = E("Ann"), bad = E("Other"), num = 5, old = "Old", noat = { name = "Noat" },
		frac = E("Frac", 1.5), odd = E("Odd", 1, 1), comma = { name = "Com,ma", at = 1 } }
	for i = 1, 600 do saved["foe" .. i] = E("Foe" .. i) end
	local db = { modules = { enemies = true }, enemyIgnore = saved }
	start(db)
	eq(db.enemyIgnore.bad, nil, "a name that does not match its key")
	eq(db.enemyIgnore.num, nil, "not an entry")
	eq(db.enemyIgnore.old, nil, "a bare name")
	eq(db.enemyIgnore.noat, nil, "no change time")
	eq(db.enemyIgnore.frac, nil, "a change time not whole")
	eq(db.enemyIgnore.odd, nil, "off not true")
	eq(db.enemyIgnore.comma, nil, "a name the team message cannot carry")
	local n = 0
	for _ in pairs(db.enemyIgnore) do n = n + 1 end
	eq(n, 500, "at most 500 kept")
end)

-- team: Elya follows Haplo
local function asFollower()
	W.me = "Elya"
	party("Haplo", "Nyra")
	start()
end
local function reports() return sentMatching("^Ep|") end

test("a follower sends a new sighting to the leader by whisper, again only after 30 seconds", function()
	asFollower()
	plate("nameplate1", "Gank", { levels = -1, classes = "ROGUE", guilds = "Reds" })
	advance(0.1)
	local r = reports()
	eq(#r, 1, "one report")
	eq(r[1].channel, "WHISPER", "a whisper")
	eq(r[1].target, "Haplo", "to the leader")
	eq(r[1].msg, "Ep|Gank|-1|ROGUE|Reds|Duskwood", "name, level, class, guild, zone")
	advance(10)
	fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	advance(3)
	eq(#reports(), 1, "seen again within 30 seconds: not sent")
	advance(25)
	fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	advance(3)
	eq(#reports(), 2, "after 30 seconds: sent again")
	eq(entry("Gank").name, "Gank", "the follower lists it too")
end)

test("an unknown level and guild go as empty fields; an ignored player is not sent", function()
	asFollower()
	W.levels = { nameplate1 = 0 }
	plate("nameplate1", "Ata")
	advance(0.1)
	eq(reports()[1].msg, "Ep|Ata||MAGE||Duskwood", "empty level and guild")
	HaploBoxDB.enemyIgnore["bea"] = E("Bea")
	plate("nameplate2", "Bea")
	advance(3)
	eq(#reports(), 1, "ignored: not sent")
end)

test("the leader sends nothing; a follower sends nothing with the leader away", function()
	start()
	plate("nameplate1", "Gank")
	advance(3)
	eq(#reports(), 0, "the leader")
	W.me = "Elya"
	party("Nyra")
	start()
	plate("nameplate1", "Gank")
	advance(3)
	eq(#reports(), 0, "the leader not in the group")
end)

test("the leader lists a follower's sighting under the follower's name", function()
	party("Elya", "Nyra")
	start()
	addon("Elya", "Ep|Gank Smith|-1|ROGUE|Reds|Duskwood", "WHISPER")
	local e = entry("Gank Smith")
	eq(e.level, -1, "a skull")
	eq(e.class, "ROGUE", "the class")
	eq(e.guild, "Reds", "the guild")
	eq(e.by, "Elya", "seen by the follower")
	addon("Nyra", "Ep|Ata|||||", "WHISPER")
	eq(entry("Ata"), nil, "a message with a field too many")
	addon("Nyra", "Ep|Ata||||", "WHISPER")
	eq(entry("Ata").level, nil, "empty fields: unknown")
end)

test("the leader drops a sighting from outside the team, on the group channel, or malformed", function()
	party("Elya", "Nyra")
	start()
	addon("Stranger", "Ep|A1|10|MAGE|G|Z", "WHISPER")
	addon("Elya", "Ep|A2|10|MAGE|G|Z", "PARTY")
	addon("Elya", "Ep|A3|81|MAGE|G|Z", "WHISPER")
	addon("Elya", "Ep|A4|0|MAGE|G|Z", "WHISPER")
	addon("Elya", "Ep|A5|x|MAGE|G|Z", "WHISPER")
	addon("Elya", "Ep|A6|10|mage|G|Z", "WHISPER")
	addon("Elya", "Ep|" .. string.rep("a", 65) .. "|10|MAGE|G|Z", "WHISPER")
	addon("Elya", "Ep|A7|10|MAGE|" .. string.rep("g", 65) .. "|Z", "WHISPER")
	addon("Elya", "Ep|A8|10|MAGE|G\nx|Z", "WHISPER")
	addon("Elya", "Ep|Nyra|10|MAGE|G|Z", "WHISPER")
	eq(count(), 0, "none listed")
	W.me = "Elya"
	party("Haplo", "Nyra")
	start()
	addon("Haplo", "Ep|A1|10|MAGE|G|Z", "WHISPER")
	eq(count(), 0, "a follower takes no sightings")
end)

test("with Spy loaded the part stays off", function()
	W.addonsLoaded = { Spy = true }
	start()
	eq(HB.Test.Enemies(), nil, "no window")
	plate("nameplate1", "Gank")
	eq(entry("Gank"), nil, "no sightings")
end)

-- ---------------------------------------------------------------- kill on sight
local function pick(label)
	local menu = HB.UI.OpenMenu()
	for _, r in ipairs(menu.rows) do
		if r.label:GetText() == label then r.scripts.OnClick(r) return true end
	end
	return false
end

local function alerts() return printedMatching("Kill on sight: ") end

test("kill on sight from a row: the player or its guild, saved; an alert and sound on sight, again after a minute", function()
	local db = { modules = { enemies = true } }
	start(db)
	local win = openWin()
	plate("nameplate1", "Gank Smith", { guilds = "Reds" })
	advance(0)
	local r = shownRows(win)[1]
	r.scripts.OnClick(r)
	assert(pick("Kill on sight"), "the row's menu offers it")
	eq(listed(db.enemyKos, "gank smith"), "Gank Smith", "saved")
	W.sounds = {}
	W.now = W.now + 1
	fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	eq(alerts(), 1, "an alert on sight")
	eq(#W.sounds, 1, "and its sound")
	W.now = W.now + 30
	fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	eq(alerts(), 1, "not again within a minute")
	W.now = W.now + 31
	fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	eq(alerts(), 2, "again after a minute")
	plate("nameplate2", "Bea", { guilds = "Reds" })
	advance(0)
	tab(win, "nearby")
	for _, row in ipairs(shownRows(win)) do
		if row.entry.name == "Bea" then row.scripts.OnClick(row) end
	end
	assert(pick("Kill on sight: guild Reds"), "the guild offered")
	eq(listed(db.enemyKos, "guild:reds"), "Reds", "the guild saved")
	plate("nameplate3", "Cid", { guilds = "Reds" })
	eq(printedMatching("Kill on sight: Cid <Reds>"), 1, "any member of the guild")
	tab(win, "kos")
	eq(#shownRows(win), 2, "the kill-on-sight tab: the player and the guild")
	r = shownRows(win)[1]
	r.scripts.OnClick(r)
	assert(pick("Off the kill-on-sight list"), "taken off")
	eq(listed(db.enemyKos, "gank smith"), "off", "off the saved list")
end)

test("a kill-on-sight player: a mark over its nameplate while shown, a tooltip line", function()
	local db = { modules = { enemies = true }, enemyKos = { gank = E("Gank"), ["guild:reds"] = E("Reds") } }
	start(db)
	W.plates = { nameplate1 = CreateFrame("Frame"), nameplate2 = CreateFrame("Frame") }
	for _, p in pairs(W.plates) do p.HasAnySecretAspect = function() return false end end
	plate("nameplate1", "Gank")
	plate("nameplate2", "Ata")
	local marks = select(3, HB.Test.Enemies())
	eq(marks.nameplate1:IsShown(), true, "a mark over the kill-on-sight player")
	eq(marks.nameplate2, nil, "none over another")
	fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
	eq(marks.nameplate1:IsShown(), false, "hidden with its plate")
	local tip = GameTooltip
	tip.lines = {}
	tip.GetUnit = function() return "Gank", "nameplate1" end
	for _, fn in ipairs(W.tipPostCalls[Enum.TooltipDataType.Unit]) do fn(tip) end
	local found = false
	for _, l in ipairs(tip.lines) do if l == "Kill on sight" then found = true end end
	eq(found, true, "the tooltip line")
	enemy("nameplate3", "Bo", { guilds = "Reds" })
	tip.lines = {}
	tip.GetUnit = function() return "Bo", "nameplate3" end
	for _, fn in ipairs(W.tipPostCalls[Enum.TooltipDataType.Unit]) do fn(tip) end
	found = false
	for _, l in ipairs(tip.lines) do if l == "Kill on sight: guild Reds" then found = true end end
	eq(found, true, "a guild member's line")
end)

test("the target button: shown for an enemy player; a click, a shift-click for the guild", function()
	local db = { modules = { enemies = true } }
	start(db)
	TargetFrame = CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate")   -- as the game's
	TargetFrame.HasAnySecretAspect = function() return false end
	enemy("target", "Gank", { guilds = "Reds" })
	fire("PLAYER_TARGET_CHANGED")
	local b = select(4, HB.Test.Enemies())
	eq(b:IsShown() and b:GetText(), "KOS +", "shown by the game's target frame")
	b.scripts.OnClick(b)
	eq(listed(db.enemyKos, "gank"), "Gank", "the target is kill on sight")
	eq(b:GetText(), "KOS -", "and the button takes it off")
	W.shift = true
	b.scripts.OnClick(b)
	W.shift = nil
	eq(listed(db.enemyKos, "guild:reds"), "Reds", "shift: the guild")
	W.enemies.target = nil
	fire("PLAYER_TARGET_CHANGED")
	eq(b:IsShown(), false, "hidden for a target that is no enemy player")
	TargetFrame = nil
end)

test("the saved kill-on-sight list is checked at load; a follower's sighting alerts the leader", function()
	local saved = { ann = E("Ann"), bad = E("Other"), ["guild:reds"] = E("Reds"), ["guild:x"] = E("Reds"), num = 5 }
	local db = { modules = { enemies = true }, enemyKos = saved }
	party("Elya", "Nyra")
	start(db)
	eq(db.enemyKos.bad, nil, "a name that does not match its key")
	eq(db.enemyKos["guild:x"], nil, "a guild that does not match its key")
	eq(db.enemyKos.num, nil, "not a name")
	eq(listed(db.enemyKos, "guild:reds"), "Reds", "a guild kept")
	addon("Elya", "Ep|Ann|20|MAGE||Duskwood", "WHISPER")
	eq(printedMatching("Kill on sight: Ann %- Duskwood %(seen by Elya%)"), 1, "the leader is alerted, with who saw it")
end)

-- ---------------------------------------------------------------- wins and losses
local function stats() return select(5, HB.Test.Enemies()) end

test("a win: an enemy this toon killed, by its GUID; a kill by another is not counted; saved per toon", function()
	HaploBoxCharDB = {}
	start()
	plate("nameplate1", "Gank")
	fire("PARTY_KILL", "Player-Elya", "Player-Gank")
	eq(stats().gank, nil, "another's kill: theirs to count")
	fire("PARTY_KILL", UnitGUID("player"), "Player-Gank")
	eq(stats().gank.w, 1, "my kill")
	eq(HaploBoxCharDB.enemyStats.gank.w, 1, "saved for this toon")
	fire("PARTY_KILL", UnitGUID("player"), "Player-Nobody")
	eq(stats().nobody, nil, "an enemy not seen: not counted")
	W.secrets = { ["Player-Gank"] = true }
	fire("PARTY_KILL", UnitGUID("player"), "Player-Gank")
	eq(stats().gank.w, 1, "a secret GUID: not counted")
end)

test("a loss: the killing blow's source in the death recap, when it is an enemy seen; the row shows the counts", function()
	HaploBoxCharDB = {}
	start()
	local win = openWin()
	plate("nameplate1", "Gank")
	C_DeathRecap = { GetRecapEvents = function() return { { sourceName = "Gank" }, { sourceName = "Other" } } end }
	fire("PLAYER_DEAD")
	advance(1.5)
	eq(stats().gank.l, 1, "a loss")
	C_DeathRecap = { GetRecapEvents = function() return { { sourceName = "Wolf" } } end }
	fire("PLAYER_DEAD")
	advance(1.5)
	eq(stats().wolf, nil, "an NPC or an enemy not seen: no loss")
	C_DeathRecap = nil
	fire("PLAYER_DEAD")
	advance(1.5)
	advance(0)
	assert(shownRows(win)[1].info:GetText():find("won 0, lost 1"), "the row: " .. shownRows(win)[1].info:GetText())
end)

test("a follower sends its counts to the leader", function()
	HaploBoxCharDB = {}
	asFollower()
	plate("nameplate1", "Gank")
	fire("PARTY_KILL", UnitGUID("player"), "Player-Gank")
	advance(3)
	local sent = sentMatching("^Es|")
	eq(#sent, 1, "one report")
	assert(sent[1].msg:match("^Es|Gank|1|0|%d+$"), "name, wins, losses, when: " .. sent[1].msg)
	eq(sent[1].target, "Haplo", "to the leader")
end)

test("a follower whose counts are full sends its whole counts for a new enemy, and the leader shows it", function()
	local saved = {}
	for i = 1, 500 do saved["foe" .. i] = { name = "Foe" .. i, w = 1, l = 0, at = i } end
	HaploBoxCharDB = { enemyStats = saved }
	asFollower()
	plate("nameplate1", "New Foe")
	fire("PARTY_KILL", UnitGUID("player"), "Player-New Foe")
	advance(30)
	eq(#sentMatching("^Es|"), 0, "not the one change")
	local pieces = sentMatching("^Ea|")
	assert(#pieces > 0 and pieces[1].target == "Haplo", "the whole counts to the leader")
	local text = {}
	for _, p in ipairs(pieces) do text[#text + 1] = p.msg:match("^Ea|%d+|%d+|(.*)$") end
	text = table.concat(text)
	assert(text:find(";New Foe,1,0,", 1, true) and not text:find(";Foe1,", 1, true), "the new enemy in, the oldest out")
end)

test("the leader's rows show the team's sums: its own counts and each follower's last report", function()
	HaploBoxCharDB = { enemyStats = { gank = { name = "Gank", w = 2, l = 1, at = 1 } } }
	party("Elya", "Nyra")
	start()
	local win = openWin()
	plate("nameplate1", "Gank")
	addon("Elya", "Es|Gank|1|0|1", "WHISPER")
	addon("Nyra", "Es|Gank|3|4|1", "WHISPER")
	addon("Nyra", "Es|Gank|3|4|1", "PARTY")
	addon("Stranger", "Es|Gank|9|9|1", "WHISPER")
	addon("Nyra", "Es|Gank|x|4|1", "WHISPER")
	addon("Nyra", "Es|Gank|100000|4|1", "WHISPER")
	addon("Nyra", "Es|Gank|9|9", "WHISPER")
	advance(0)
	assert(shownRows(win)[1].info:GetText():find("won 6, lost 5"), "own 2/1 + Elya 1/0 + Nyra 3/4: " .. shownRows(win)[1].info:GetText())
end)

test("saved counts are checked at load and hold at most 500 enemies", function()
	local saved = { ann = { name = "Ann", w = 1, l = 2, at = 5 }, bad = { name = "Other", w = 1, l = 1, at = 1 },
		neg = { name = "Neg", w = -1, l = 0, at = 1 }, num = 5 }
	for i = 1, 600 do saved["foe" .. i] = { name = "Foe" .. i, w = 1, l = 0, at = i } end
	HaploBoxCharDB = { enemyStats = saved }
	start()
	eq(HaploBoxCharDB.enemyStats.bad, nil, "a name that does not match its key")
	eq(HaploBoxCharDB.enemyStats.neg, nil, "a negative count")
	eq(HaploBoxCharDB.enemyStats.num, nil, "not an entry")
	local n = 0
	for _ in pairs(HaploBoxCharDB.enemyStats) do n = n + 1 end
	eq(n, 500, "at most 500")
end)

-- ---------------------------------------------------------------- team sync
local function synced(pattern, to)
	local out = {}
	for _, s in ipairs(sentMatching(pattern)) do
		if not to or s.target == to then out[#out + 1] = s end
	end
	return out
end

test("each change is whispered to every team member in the group, a KOS of an ignored player with the ignore's removal", function()
	local db = { modules = { enemies = true } }
	party("Elya", "Nyra", "Stranger")
	start(db)
	local win = openWin()
	plate("nameplate1", "Gank Smith")
	advance(0)
	local r = shownRows(win)[1]
	r.scripts.OnClick(r)
	local at = HB.ServerTime()
	pick("Ignore")
	advance(0.1)
	local sent = synced("^Ek|")
	eq(#sent, 2, "to the two team members, not the stranger")
	eq(sent[1].channel, "WHISPER", "a whisper")
	eq(sent[1].msg, "Ek|i1p" .. at .. ",Gank Smith", "list, on, player, when, name")
	tab(win, "ignored")
	r = shownRows(win)[1]
	r.scripts.OnClick(r)
	pick("Stop ignoring")
	advance(1)
	eq(synced("^Ek|i0p")[1].msg, "Ek|i0p" .. (at + 1) .. ",Gank Smith", "a removal in the same second: dated one later")
	W.sent = {}
	TargetFrame = CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate")   -- as the game's
	TargetFrame.HasAnySecretAspect = function() return false end
	enemy("target", "Bo")
	fire("PLAYER_TARGET_CHANGED")
	local b = select(4, HB.Test.Enemies())
	db.enemyIgnore.bo = E("Bo", at)
	b.scripts.OnClick(b)
	advance(1)
	eq(#synced("^Ek|k1p%d+,Bo$", "Elya"), 1, "the KOS, dated after the ignore")
	eq(onList("i", "bo"), nil, "no longer ignored: the KOS decides, here and on each team member")
	eq(onList("k", "bo"), "Bo", "on the KOS list")
	TargetFrame = nil
end)

test("one player ignored and KOS by two team members at once: the KOS stays, in either order", function()
	local db = { modules = { enemies = true } }
	party("Elya", "Nyra")
	start(db)
	for _, order in ipairs({ { "i", "k", "Zed" }, { "k", "i", "Zoe" } }) do
		local name = order[3]
		local key = HB.Norm(name)
		addon("Elya", "Ek|" .. order[1] .. "1p900100," .. name, "WHISPER")
		addon("Nyra", "Ek|" .. order[2] .. "1p900100," .. name, "WHISPER")
		eq(onList("k", key), name, "the KOS: " .. name)
		eq(onList("i", key), nil, "not ignored: " .. name)
		addon("Elya", "Ek|i1p900200," .. name, "WHISPER")
		eq(onList("i", key), name, "a later ignore wins: " .. name)
		eq(onList("k", key), nil, "and the KOS is off: " .. name)
	end
end)

test("a team member's change: the later one wins, a removal wins the same second; strangers, group channels and bad entries dropped", function()
	local db = { modules = { enemies = true } }
	party("Elya", "Nyra")
	start(db)
	addon("Elya", "Ek|k1p900100,Gank", "WHISPER")
	eq(listed(db.enemyKos, "gank"), "Gank", "taken")
	addon("Nyra", "Ek|k0p900050,Gank", "WHISPER")
	eq(listed(db.enemyKos, "gank"), "Gank", "an older removal: not taken")
	addon("Nyra", "Ek|k0p900100,Gank", "WHISPER")
	eq(listed(db.enemyKos, "gank"), "off", "a removal the same second wins")
	addon("Elya", "Ek|k1p900100,Gank", "WHISPER")
	eq(listed(db.enemyKos, "gank"), "off", "and stays")
	addon("Elya", "Ek|k1g900100,Reds", "WHISPER")
	eq(listed(db.enemyKos, "guild:reds"), "Reds", "a guild")
	addon("Stranger", "Ek|k1p900100,A1", "WHISPER")
	addon("Elya", "Ek|k1p900100,A2", "PARTY")
	addon("Elya", "Ek|i1g900100,A3", "WHISPER")
	addon("Elya", "Ek|k1p" .. (HB.ServerTime() + 301) .. ",A4", "WHISPER")
	addon("Elya", "Ek|k1p900100,A5;k1p1,A6", "WHISPER")
	addon("Elya", "Ek|k1p900100," .. string.rep("a", 65), "WHISPER")
	addon("Elya", "Ek|k1p99999999999,A7", "WHISPER")
	for _, k in ipairs({ "a1", "a2", "a3", "a4", "a5", "a6", "a7" }) do eq(db.enemyKos[k], nil, "dropped: " .. k) end
	eq(db.enemyIgnore["guild:a3"], nil, "an ignored guild: dropped")
end)

test("ignore, then KOS, then KOS off: off both lists in any order, also from whole lists", function()
	local db = { modules = { enemies = true } }
	party("Elya", "Nyra")
	start(db)
	local orders = {
		Pat = { "i1p900010", "k1p900020", "k0p900030" },
		Pam = { "k0p900030", "k1p900020", "i1p900010" },
		Pia = { "k0p900030", "i1p900010", "k1p900020" },
	}
	for name, order in pairs(orders) do
		for _, c in ipairs(order) do addon("Elya", "Ek|" .. c .. "," .. name, "WHISPER") end
		eq(onList("i", HB.Norm(name)), nil, "no ignore: " .. name)
		eq(onList("k", HB.Norm(name)), nil, "no KOS: " .. name)
	end
	addon("Elya", "El|0|1|1|i1p900010,Pug;k0p900030,Pug", "WHISPER")
	eq(onList("i", "pug"), nil, "whole lists: no ignore")
end)

test("KOS, then ignore and KOS again in one second: the KOS in either order, also after whole lists", function()
	local db = { modules = { enemies = true } }
	party("Elya", "Nyra")
	start(db)
	local orders = { Kay = { "k1p900010", "i1p900020", "k1p900020" }, Kim = { "k1p900020", "i1p900020", "k1p900010" } }
	for name, order in pairs(orders) do
		for _, c in ipairs(order) do addon("Elya", "Ek|" .. c .. "," .. name, "WHISPER") end
		eq(onList("k", HB.Norm(name)), name, "KOS: " .. name)
		eq(onList("i", HB.Norm(name)), nil, "not ignored: " .. name)
	end
	addon("Nyra", "El|0|1|1|i1p900020,Kay;k1p900010,Kay", "WHISPER")
	eq(onList("k", "kay"), "Kay", "after whole lists: still KOS")
	eq(onList("i", "kay"), nil, "and not ignored")
end)

test("a removal kept makes room for a new entry; a list full of live entries takes no more", function()
	local saved = { old = E("Old", 5, true) }
	for i = 1, 499 do saved["foe" .. i] = E("Foe" .. i, 10) end
	local db = { modules = { enemies = true }, enemyKos = saved }
	party("Elya")
	start(db)
	addon("Elya", "Ek|k1p900100,New", "WHISPER")
	eq(listed(db.enemyKos, "new"), "New", "taken")
	eq(db.enemyKos.old, nil, "the oldest removal dropped for it")
	addon("Elya", "Ek|k1p900100,More", "WHISPER")
	eq(db.enemyKos.more, nil, "full of live entries: not taken")
end)

test("at the cap: KOS entries a later ignore decides over make room", function()
	local kosSaved, ignSaved = {}, {}
	for i = 1, 500 do
		kosSaved["foe" .. i] = E("Foe" .. i, 10)
		ignSaved["foe" .. i] = E("Foe" .. i, 20)
	end
	local db = { modules = { enemies = true }, enemyKos = kosSaved, enemyIgnore = ignSaved }
	party("Elya")
	start(db)
	eq(onList("k", "foe1"), nil, "every KOS decided over by a later ignore")
	addon("Elya", "Ek|k1p900100,New", "WHISPER")
	eq(onList("k", "new"), "New", "a new KOS taken in the room of one not live")
end)

test("at the cap: a dropped KOS removal takes the older ignore it decided over along", function()
	local kos2, ign2 = { zed = E("Zed", 30, true) }, { zed = E("Zed", 20) }
	for i = 1, 499 do kos2["foe" .. i] = E("Foe" .. i, 40) end
	local db = { modules = { enemies = true }, enemyKos = kos2, enemyIgnore = ign2 }
	party("Elya")
	start(db)
	eq(onList("i", "zed"), nil, "the later KOS removal decides: not ignored")
	addon("Elya", "Ek|k1p900100,Neo", "WHISPER")
	eq(onList("k", "neo"), "Neo", "taken in the removal's room")
	eq(onList("i", "zed"), nil, "the ignore it beat does not come back")
end)

test("a team member coming into the group gets the digest once; equal lists end there", function()
	local db = { modules = { enemies = true }, enemyKos = { gank = E("Gank", 100) } }
	W.units = {}
	start(db)
	eq(#synced("^Eh|"), 0, "nobody in the group")
	party("Elya")
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	local hello = synced("^Eh|")
	eq(#hello, 1, "the digest to Elya")
	eq(hello[1].target, "Elya", "by whisper")
	party("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	eq(#synced("^Eh|"), 2, "Nyra came in: one more, not again to Elya")
	addon("Elya", hello[1].msg, "WHISPER")
	advance(1)
	eq(#synced("^El|"), 0, "the same digest: no lists sent")
end)

test("different lists settle in one exchange: whole lists answered once, merged entry by entry", function()
	local db = { modules = { enemies = true }, enemyKos = { gank = E("Gank", 100) }, enemyIgnore = { cy = E("Cy", 100) } }
	party("Elya")
	start(db)
	advance(31)   -- past the crossing of the two greetings
	addon("Elya", "Eh|1", "WHISPER")
	advance(1)
	local asked = synced("^El|1|")
	eq(#asked, 1, "a digest that differs: the whole lists, asking for theirs")
	eq(asked[1].msg, "El|1|1|1|i1p100,Cy;k1p100,Gank", "both lists, sorted")
	W.sent = {}
	addon("Elya", "El|1|1|1|k0p200,Gank;k1g150,Reds;x1p1,Bad;k1p100,Gank Smith", "WHISPER")
	advance(1)
	eq(listed(db.enemyKos, "gank"), "off", "a newer removal taken")
	eq(listed(db.enemyKos, "guild:reds"), "Reds", "a new guild taken")
	eq(listed(db.enemyKos, "gank smith"), "Gank Smith", "a bad entry skips only itself")
	local back = synced("^El|0|")
	eq(#back, 1, "this toon had what Elya lacked: its lists sent back")
	eq(back[1].target, "Elya", "to Elya")
	W.sent = {}
	addon("Elya", "El|0|1|1|k0p200,Gank", "WHISPER")
	advance(1)
	eq(#synced("^El|"), 0, "an answer is not answered, though the lists still differ")
	addon("Elya", "El|1|1|1|i1p100,Cy;k0p200,Gank;k1g150,Reds;k1p100,Gank Smith", "WHISPER")
	advance(1)
	eq(#synced("^El|"), 0, "asked with the same lists: nothing to send back")
	addon("Stranger", "El|1|1|1|k1p100,Zed", "WHISPER")
	eq(db.enemyKos.zed, nil, "a stranger's lists: dropped")
end)

test("the same key at the same second under two spellings: both toons keep the name sorting first", function()
	local db = { modules = { enemies = true }, enemyKos = { gank = E("gank", 900100) } }
	party("Elya")
	start(db)
	addon("Elya", "Ek|k1p900100,Gank", "WHISPER")
	eq(listed(db.enemyKos, "gank"), "Gank", "the name sorting first taken")
	addon("Elya", "Ek|k1p900100,gank", "WHISPER")
	eq(listed(db.enemyKos, "gank"), "Gank", "and kept")
end)

test("two toons greeting each other: only the one whose name sorts first answers", function()
	local db = { modules = { enemies = true }, enemyKos = { gank = E("Gank", 100) } }
	party("Elya", "Nyra")
	start(db)
	advance(1)
	addon("Elya", "Eh|1", "WHISPER")
	advance(1)
	eq(#synced("^El|", "Elya"), 0, "Elya sorts before Haplo: Elya answers, not this toon")
	addon("Nyra", "Eh|1", "WHISPER")
	advance(1)
	eq(#synced("^El|1|", "Nyra"), 1, "Haplo sorts before Nyra: this toon answers")
end)

test("a follower sends its whole counts to a leader that comes into the group or greets it", function()
	HaploBoxCharDB = { enemyStats = { gank = { name = "Gank", w = 2, l = 1, at = 1 }, bo = { name = "Bo", w = 0, l = 3, at = 1 } } }
	asFollower()
	party("Nyra")
	fire("GROUP_ROSTER_UPDATE")
	party("Haplo", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	advance(1)
	local sent = synced("^Ea|", "Haplo")
	eq(#sent, 1, "the leader came into the group")
	assert(sent[1].msg:find("Gank,2,1") and sent[1].msg:find("Bo,0,3"), "both counts: " .. sent[1].msg)
	W.sent = {}
	addon("Haplo", "Eh|5", "WHISPER")
	advance(1)
	eq(#synced("^Ea|", "Haplo"), 1, "the leader greeted it after a reload: sent again")
end)

test("whole counts to one leader go one text at a time; one asked for meanwhile follows with the counts then", function()
	local saved = {}
	for i = 1, 40 do saved["foe" .. i] = { name = "Foe" .. i, w = 1, l = 0, at = i } end
	HaploBoxCharDB = { enemyStats = saved }
	asFollower()
	W.sent = {}
	addon("Haplo", "Eh|5", "WHISPER")   -- three greetings before the first piece goes out
	addon("Haplo", "Eh|5", "WHISPER")
	addon("Haplo", "Eh|5", "WHISPER")
	advance(30)
	local starts = 0
	for _, s in ipairs(synced("^Ea|", "Haplo")) do
		if s.msg:find("^Ea|1|") then starts = starts + 1 end
	end
	eq(starts, 2, "the text under way, then one more for the asks meanwhile")
end)

test("the leader takes a follower's whole counts in place of its earlier ones", function()
	HaploBoxCharDB = {}
	party("Elya", "Nyra")
	start()
	local win = openWin()
	plate("nameplate1", "Gank")
	local function row() return shownRows(win)[1].info:GetText() end
	addon("Elya", "Es|Gank|9|3|5", "WHISPER")
	addon("Elya", "Ea|1|1|100;Gank,2,1,50;Bo,0,3,50;Bad,x,1,50", "WHISPER")
	advance(0)
	assert(row():find("won 2, lost 1"), "counts changed later (dropped and seen again) in place of older ones: " .. row())
	addon("Elya", "Ea|1|2|120;Gank,2,", "WHISPER")
	addon("Elya", "Es|Gank|3|1|130", "WHISPER")   -- a newer count while the whole counts are on their way
	addon("Elya", "Ea|2|2|1,50;Bo,0,3,50", "WHISPER")
	advance(0)
	assert(row():find("won 3, lost 1"), "the newer count stays: " .. row())
	addon("Stranger", "Ea|1|1|140;Gank,50,50,140", "WHISPER")
	advance(0)
	assert(row():find("won 3, lost 1"), "a stranger's counts: dropped")
	addon("Elya", "Ea|1|1|150;Bo,0,4,150", "WHISPER")
	advance(0)
	assert(not row():find("won"), "a count left out of a newer text is gone: " .. row())
	addon("Elya", "Es|Gank|1|0|160", "WHISPER")
	addon("Elya", "Ea|1|1|155;Bo,0,4,150", "WHISPER")
	advance(0)
	assert(row():find("won 1, lost 0"), "a count newer than the text stays though left out: " .. row())
end)

test("a plate or target whose name was secret gets its mark and button after combat", function()
	local db = { modules = { enemies = true }, enemyKos = { gank = E("Gank") } }
	start(db)
	W.plates = { nameplate1 = CreateFrame("Frame") }
	W.plates.nameplate1.HasAnySecretAspect = function() return false end
	W.secrets = { Gank = true }
	plate("nameplate1", "Gank")
	local marks = select(3, HB.Test.Enemies())
	assert(not (marks.nameplate1 and marks.nameplate1:IsShown()), "no mark while the name is secret")
	W.secrets = nil
	fire("PLAYER_REGEN_ENABLED")
	eq(marks.nameplate1 and marks.nameplate1:IsShown(), true, "marked after combat")
end)

test("unlock mode resizes the window within its bounds; the tabs and rows follow; the size stays in the layout", function()
	start()
	plate("nameplate1", "Gank")
	local win = openWin()
	eq(win.width, 420, "the default width")
	eq(win.height, 360, "the default height")
	HB.Unlock.Open()
	local el = HB.Test.UnlockMover("enemies").el
	HB.layout.enemiesPos = { 100, 700 }
	el.apply()
	local resize = el.resize
	resize.start()
	resize.drag(-60, 100)
	resize.stop()
	eq(HB.layout.enemiesSize[1], 360, "narrower")
	eq(HB.layout.enemiesSize[2], 260, "a drag up makes it shorter")
	eq(win.width, 360, "applied")
	eq(win.content.width, 360 - 16 - 12, "the list follows")
	eq(win.rows[1].width, 360 - 16 - 12, "and its rows")
	eq(win.tabs[4].width, (360 - 16 - 18) / 4, "the tabs share the width")
	eq(win.point[1] == "TOPLEFT" and win.point[4] == 100 and win.point[5] == 700, true, "the top-left corner stays")
	resize.start()
	resize.drag(-1000, 1000)
	resize.stop()
	eq(HB.layout.enemiesSize[1], 320, "never narrower than the tabs need")
	eq(HB.layout.enemiesSize[2], 140, "never below the smallest height")
	resize.start()
	resize.drag(50, -50)
	resize.cancel()
	eq(HB.layout.enemiesSize[1], 320, "a cancelled resize puts the size back")
	eq(HB.Profiles.InLayout("enemiesSize"), true, "the size is in the layout")
	eq(HB.Profiles.InLayout("enemiesPos"), true, "and the place")
	eq(HB.Profiles.CheckLayout("enemiesSize", { 9999, 200 }), nil, "an imported size out of bounds is refused")
	eq(win.empty.points.RIGHT ~= nil, true, "the empty-list text ends at the window's edge")
	eq(win.guildNote.points.RIGHT ~= nil, true, "the guild status ends at the window's edge")
	eq(win.guildNote.wordWrap, false, "on one line, cut short")
	HB.Unlock.Close()
end)

test("the small window: Nearby alone, one line a player, its own size within its own bounds", function()
	start({ enemiesCompact = true })
	local win = openWin()
	eq(win.empty:GetText(), "Nobody nearby.", "a short empty-list line")
	plate("nameplate1", "Gank")
	plate("nameplate2", "Averyveryverylongname-Averylongrealmname")
	SlashCmdList.HAPLOBOX("enemies")
	SlashCmdList.HAPLOBOX("enemies")
	win.scripts.OnShow(win)
	advance(0)
	local long
	for _, row in ipairs(win.rows) do
		if row.entry and row.entry.name:find("^Averyvery") then long = row end
	end
	long.scripts.OnClick(long)
	assert(HB.UI.OpenMenu().rows[2].label:GetText() == "Kill on sight", "the menu offers it")
	HB.UI.OpenMenu().rows[2].scripts.OnClick(HB.UI.OpenMenu().rows[2])
	advance(0)
	win.scripts.OnShow(win)
	eq(long.name:GetText():sub(1, 16), "|cffff3333KOS|r ", "a kill-on-sight mark before a long name")
	eq(#win.tabs, 0, "no tabs")
	eq(win.guild:IsShown(), false, "no guild bar")
	eq(win.scroll.points.TOPLEFT[3], -28, "the list starts under the title")
	eq(win.scroll.points.BOTTOMRIGHT[3], 8, "and ends at the window's edge")
	eq(win.width .. "x" .. win.height, "220x160", "the default size")
	local r
	for _, row in ipairs(win.rows) do if row.entry and row.entry.name == "Gank" then r = row end end
	eq(r.height, 16, "one line")
	eq(r.info, nil, "no second line")
	local text = r.name:GetText()
	assert(text:find("Gank") and text:find("  10  ") and text:find("0:00"), "the name, level and how long ago: " .. text)
	eq(text:find("KOS"), nil, "no mark when not on the list")
	r.scripts.OnClick(r)
	eq(HB.UI.OpenMenu().rows[1].label:GetText(), "Ignore", "the row's menu")
	HB.Unlock.Open()
	local el = HB.Test.UnlockMover("enemies").el
	HB.layout.enemiesPos = { 100, 700 }
	el.apply()
	el.resize.start()
	el.resize.drag(-1000, 1000)
	el.resize.stop()
	eq(HB.layout.enemiesSmallSize[1] .. "x" .. HB.layout.enemiesSmallSize[2], "160x60", "much smaller than the full window")
	eq(win.content.width, 160 - 16 - 12, "the list follows")
	eq(HB.layout.enemiesSize, nil, "the full window's size untouched")
	el.resize.start()
	el.resize.drag(50, -50)
	el.resize.cancel()
	eq(HB.layout.enemiesSmallSize[1], 160, "a cancelled resize puts the size back")
	HB.Unlock.Close()
	eq(HB.Profiles.InLayout("enemiesSmallSize"), true, "the size is in the layout")
	eq(HB.Profiles.CheckLayout("enemiesSmallSize", { 100, 60 }), nil, "an imported size out of bounds is refused")
	eq(HB.Profiles.CheckLayout("enemiesSmallSize", { 160, 60 })[1], 160, "one inside is kept")
	fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
	fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
	advance(61)
	eq(win:IsShown(), true, "still open")
	win.scripts.OnShow(win)   -- unlock mode showed it again
	eq(win.rows[1]:IsShown(), false, "gone once no longer nearby")
end)

test("the small window is switched by a /reload; switched off the full window comes back with its own size", function()
	start({ enemiesCompact = true, layouts = { main = { enemiesSize = { 500, 300 } } } })
	HB.SetOption("enemiesCompact", false)
	local win = openWin()
	eq(#win.tabs, 0, "still the small window until a /reload")
	start({ enemiesCompact = false, layouts = { main = { enemiesSize = { 500, 300 }, enemiesSmallSize = { 200, 80 } } } })
	win = openWin()
	eq(#win.tabs, 4, "the tabs")
	eq(win.width .. "x" .. win.height, "500x300", "the full window's own size")
	start({ enemiesCompact = true, layouts = { main = { enemiesSize = { 500, 300 }, enemiesSmallSize = { 200, 80 } } } })
	win = openWin()
	eq(win.width .. "x" .. win.height, "200x80", "the small window's saved size")
end)

test("the window shows by itself in the Main view, not in a Follower view; each view keeps its own choice", function()
	start()
	local win = HB.Test.Enemies()
	eq(win:IsShown(), true, "the Main view: shown")
	for _, n in ipairs(UISpecialFrames) do assert(n ~= "HaploBoxEnemyWindow", "Esc leaves it open") end
	win.close.scripts.OnClick(win.close)
	eq(win:IsShown(), false, "its X")
	eq(HB.layout.enemiesShown, false, "kept")
	setMainView(false)
	eq(win:IsShown(), false, "a Follower view: hidden")
	SlashCmdList.HAPLOBOX("enemies")
	eq(win:IsShown(), true, "opened there")
	setMainView(true)
	eq(win:IsShown(), false, "the Main view: still hidden")
	setMainView(false)
	eq(win:IsShown(), true, "the Follower view: still shown")
	eq(HB.Profiles.CheckLayout("enemiesShown", false), false, "a saved choice is kept")
	eq(HB.Profiles.CheckLayout("enemiesShown", 1), nil, "anything else is refused")
end)

test("unlock mode shows the hidden window, also after a layout change, and hides it again", function()
	start()
	local win = HB.Test.Enemies()
	SlashCmdList.HAPLOBOX("enemies")
	eq(win:IsShown(), false, "hidden")
	HB.Unlock.Open()
	eq(win:IsShown(), true, "shown to be placed")
	HB.Profiles.SetPreviewLayout("tank")
	eq(win:IsShown(), true, "still, in another layout")
	HB.Unlock.Close()
	eq(win:IsShown(), false, "hidden again")
end)

test("the button above the team frame shows and hides the window, in combat too; no button without the part", function()
	party("Elya", "Nyra")
	start()
	local win, b = HB.Test.Enemies(), HaploBoxPartyFrame.enemiesButton
	eq(b:IsShown(), true, "the button")
	eq(b.icon.desaturated, false, "lit while the window shows")
	W.combat = true
	b.scripts.OnClick(b)
	eq(win:IsShown(), false, "hidden")
	eq(b.icon.desaturated, true, "dimmed")
	b.scripts.OnClick(b)
	eq(win:IsShown(), true, "shown again")
	eq(b.icon.desaturated, false, "lit")
end)

test("without the Enemy players part the strip has no button for it", function()
	party("Elya", "Nyra")
	start({ modules = { enemies = false } })
	eq(HaploBoxPartyFrame.enemiesButton:IsShown(), false, "no button")
end)

test("the window's guild button and the KOS button on the target have the kit's button height", function()
	login({ modules = { enemies = true } }, standardTeam("Haplo"))
	local win = openWin()
	eq(win.guild.height, 22, "Sync with the guild")
	local kos = select(4, HB.Test.Enemies())
	if kos then eq(kos.height, 22, "KOS +") end
end)

test("an enemy player who comes near plays a sound once; a kill-on-sight enemy plays its own alone", function()
	local SEEN, KOS = 8459, 8959
	local function played(kit)
		local n = 0
		for _, s in ipairs(W.sounds) do if s == kit then n = n + 1 end end
		return n
	end
	party("Elya", "Nyra")
	local db = { modules = { enemies = true }, enemyKos = { gank = E("Gank"), ["guild:reds"] = E("Reds") }, enemyIgnore = { cy = E("Cy") } }
	start(db)
	W.sounds = {}
	plate("nameplate1", "Ata")
	eq(played(SEEN), 1, "a new enemy")
	W.now = W.now + 60
	fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	eq(played(SEEN), 1, "still nearby at 60 seconds: not again")
	W.now = W.now + 61
	fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	eq(played(SEEN), 2, "back after more than a minute")
	W.now = W.now + 5
	W.sounds = {}
	plate("nameplate2", "Gank")
	eq(played(KOS), 1, "a kill-on-sight player: its own sound")
	eq(played(SEEN), 0, "and not this one")
	W.now = W.now + 90
	HB.db.sounds.enemyKos = false
	fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
	eq(#W.sounds, 1, "nor with the kill-on-sight sound switched off")
	HB.db.sounds.enemyKos = "RAID_WARNING"
	W.now = W.now + 5
	W.sounds = {}
	plate("nameplate3", "Bea", { guilds = "Reds" })
	eq(played(SEEN), 0, "a member of a kill-on-sight guild neither")
	eq(played(KOS), 1, "but the kill-on-sight sound")
	W.now = W.now + 5
	W.sounds = {}
	plate("nameplate4", "Cy")
	eq(#W.sounds, 0, "an ignored player: nothing")
	addon("Elya", "Ep|Dex|-1|ROGUE||Duskwood", "WHISPER")
	eq(played(SEEN), 1, "a follower's sighting plays on the leader")
	W.now = W.now + 5
	addon("Nyra", "Ep|Dex|-1|ROGUE||Duskwood", "WHISPER")
	eq(played(SEEN), 1, "the same enemy from another follower: not again")
	W.now = W.now + 5
	W.sounds = {}
	HB.db.sounds.enemySeen = false
	plate("nameplate5", "Eve")
	eq(#W.sounds, 0, "switched off: nothing")
	HB.db.sounds.enemySeen = "PVP_THROUGH_QUEUE"
end)
