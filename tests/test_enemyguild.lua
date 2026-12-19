-- Enemy players, guild sync: the kill-on-sight list shared with guild members in Spy Guild
-- KOS Sync's message format. The part and its guild sync are off by default; these tests
-- switch both on.

local function wire() return HB.Test.EnemyGuild end
local NOW = function() return HB.ServerTime() end

local function start(db, roster)
	db = db or {}
	db.modules = db.modules or { enemies = true }
	if db.enemyGuildSync == nil then db.enemyGuildSync = true end
	W.guildRoster = roster or { "Ann Smith", "Ann Jones", "Bob Stone", "Haplo", "Elya" }
	login(db, standardTeam("Haplo"))
	return db
end

-- a text in pieces as the guild's comm library sends one over 255 bytes
local function pieces(text)
	if #text <= 255 then return { text } end
	local out, n = {}, math.ceil(#text / 254)
	for i = 1, n do
		out[i] = (i == 1 and "\001" or i == n and "\003" or "\002") .. text:sub((i - 1) * 254 + 1, i * 254)
	end
	return out
end

local function from(sender, payload, channel)
	for _, p in ipairs(pieces(wire().serialize(payload))) do
		fire("CHAT_MSG_ADDON", "SpyGuildKOS", p, channel or "GUILD", sender)
	end
end

-- the guild messages this toon sent, decoded: to the guild channel, or whispered to one member
local function sent(to)
	local out, spool = {}, {}
	for _, s in ipairs(W.sent) do
		if s.prefix == "SpyGuildKOS" and ((not to and s.channel == "GUILD") or (to and s.target == to)) then
			local c = s.msg:byte(1)
			if c == 1 then
				spool = { s.msg:sub(2) }
			elseif c == 2 then
				spool[#spool + 1] = s.msg:sub(2)
			elseif c == 3 then
				spool[#spool + 1] = s.msg:sub(2)
				out[#out + 1] = wire().deserialize(table.concat(spool))
			else
				out[#out + 1] = wire().deserialize(s.msg)
			end
		end
	end
	return out
end

local function ops(list)
	local out = {}
	for _, p in ipairs(list) do out[#out + 1] = p.op end
	return table.concat(out, ",")
end

local function listed(db, key)
	local e = db.enemyKos[key]
	return e and (e.off and "off" or e.name) or nil
end

local function E(name, at, off) return { name = name, at = at, off = off } end

-- the i-th of a run of letter-only names ("Foeaa", "Foeba", ...)
local function foe(i, pad)
	return "Foe" .. string.char(96 + (i - 1) % 26 + 1) .. string.char(96 + math.floor((i - 1) / 26) % 26 + 1)
		.. string.rep("x", pad or 0)
end

test("serializer: values round trip, and a text in the other addon's form reads", function()
	start()
	local v = { op = "LIST", v = 2, entries = { { name = "a ^b~c\030d\127e\001", added = 12, ok = true, no = false } } }
	local back = wire().deserialize(wire().serialize(v))
	eq(back.entries[1].name, v.entries[1].name, "escaped characters")
	eq(back.entries[1].added, 12, "a number")
	eq(back.entries[1].ok, true, "true")
	eq(back.entries[1].no, false, "false")
	local t = wire().deserialize("^1^T^Sop^SHELLO^Sv^N2^Sn^N3^St^F7036874417766400^f-23^t^^")
	eq(t.op, "HELLO", "a string")
	eq(t.n, 3, "an integer")
	eq(t.t, 7036874417766400 * 2 ^ -23, "a float")
	eq(wire().deserialize("^1^T^Sop^t^^"), nil, "a table with a key and no value")
	eq(wire().deserialize("^1^Sx"), nil, "no end")
	eq(wire().deserialize("^1^S~!^^"), nil, "a bad escape")
	eq(wire().deserialize("^1^N1e999^^"), nil, "an endless number")
	eq(wire().deserialize("^1^Tjunk^t^^"), nil, "a table mark with bytes after it")
	eq(wire().deserialize("^1junk^N1^^"), nil, "stray bytes")
	eq(wire().deserialize("^1^N0x10^^"), nil, "a number in another form")
end)

test("serializer: the bounds admit the other addon's largest messages and refuse more", function()
	start()
	local deep = { op = "LIST", v = 2, entries = { { name = "Gank", added = 1, reasons = { x = true } } } }
	eq(type(wire().deserialize(wire().serialize(deep))), "table", "a list with reasons: four tables deep")
	eq(wire().deserialize(wire().serialize({ { { { { { 1 } } } } } })), nil, "six tables deep")
	local tombs = {}
	for i = 1, 2000 do tombs[i] = { name = "Gank", removed = i } end
	eq(#wire().deserialize(wire().serialize({ op = "LIST", v = 2, tombs = tombs })).tombs, 2000, "2000 removals in one")
	tombs[2001] = { name = "Gank", removed = 1 }
	eq(wire().deserialize(wire().serialize({ op = "LIST", v = 2, tombs = tombs })), nil, "2001")
	eq(wire().deserialize(wire().serialize({ s = string.rep("x", 257) })), nil, "a string over 256 bytes")
end)

test("names: a surname goes as First-Surname and comes back in the game's form", function()
	start()
	eq(wire().toWire("Ann Smith"), "Ann-Smith", "out")
	eq(wire().fromWire("Ann-Smith"), "Ann Smith", "in")
	eq(wire().fromWire("Gank"), "Gank", "a name without a surname")
	eq(wire().fromWire("Ann-Smith-Jones"), nil, "two hyphens")
	eq(wire().fromWire("Bad|Name"), nil, "a separator")
	eq(wire().fromWire("Ann2"), nil, "a digit")
end)

test("a list and changes from the guild merge; a member on another version is counted", function()
	local db = start()
	local now = NOW()
	from("Bob Stone", { op = "LIST", v = 2, entries = { { name = "Ann-Smith", added = now - 10, zone = "x", by = "y" },
		{ name = "Ann-Jones", added = now - 10 } }, tombs = { { name = "Gank", removed = now - 5 } },
		rules = { Reds = { at = now - 3, on = true, by = "Bob" } } })
	eq(listed(db, "ann smith"), "Ann Smith", "an entry, with its surname")
	eq(listed(db, "ann jones"), "Ann Jones", "a second member who shares the given name")
	eq(listed(db, "gank"), "off", "a removal")
	eq(listed(db, "guild:reds"), "Reds", "a guild")
	eq(db.enemyKos["ann smith"].g, true, "marked as from the guild")
	from("Bob Stone", { op = "DELTA", v = 2, del = { name = "Ann-Smith", removed = now - 20 } })
	eq(listed(db, "ann smith"), "Ann Smith", "an older removal does not take a newer entry off")
	from("Bob Stone", { op = "DELTA", v = 2, del = { name = "Ann-Smith", removed = now - 1 } })
	eq(listed(db, "ann smith"), "off", "a newer one does")
	from("Bob Stone", { op = "GUILDKOS", v = 2, guild = "Reds", rule = { at = now, on = false } })
	eq(listed(db, "guild:reds"), "off", "a guild taken off")
	from("Bob Stone", { op = "DELTA", v = 3, add = { name = "Late", added = now } })
	eq(db.enemyKos.late, nil, "another version is not read")
	local win = select(1, HB.Test.Enemies())
	SlashCmdList.HAPLOBOX("enemies")
	win.scripts.OnShow(win)
	for _, b in ipairs(win.tabs) do if b.id == "kos" then b.scripts.OnClick(b) end end
	eq(win.guildNote:GetText(), "Guild messages: 1 from another Spy Guild KOS Sync version ignored", "and counted in the window")
end)

-- add, remove and re-add of one player, in the order given
local function readd(order)
	local now = NOW()
	local msgs = {
		{ op = "DELTA", v = 2, add = { name = "Gank", added = now - 30 } },
		{ op = "DELTA", v = 2, del = { name = "Gank", removed = now - 20 } },
		{ op = "DELTA", v = 2, add = { name = "Gank", added = now - 10 } },
	}
	local db = start()
	for _, i in ipairs(order) do from("Bob Stone", msgs[i]) end
	eq(listed(db, "gank"), "Gank", "on the list")
	eq(db.enemyKos.gank.at, now - 10, "by the re-add")
end

test("add, remove and re-add, in order", function() readd({ 1, 2, 3 }) end)
test("add, remove and re-add, backwards", function() readd({ 3, 2, 1 }) end)

test("a bad or hostile message is dropped whole; a time ahead counts as now", function()
	local db = start()
	local now = NOW()
	from("Bob Stone", { op = "LIST", v = 2, entries = { { name = "Good", added = now }, { name = "Bad|Name", added = now } } })
	eq(db.enemyKos.good, nil, "one bad entry drops the whole message")
	from("Bob Stone", { op = "LIST", v = 2, entries = { { name = "Good", added = "soon" } } })
	eq(db.enemyKos.good, nil, "a time that is no number")
	from("Bob Stone", { op = "DELTA", v = 2, del = { name = "Ahead", removed = now + 10 ^ 9 } })
	eq(db.enemyKos.ahead.at, now, "far ahead: now")
	from("Bob Stone", { op = "DELTA", v = 2, add = { name = "Near", added = now + 30 } })
	eq(db.enemyKos.near.at, now + 30, "less than a minute ahead stays")
	fire("CHAT_MSG_ADDON", "SpyGuildKOS", "\001" .. string.rep("x", 254), "GUILD", "Bob Stone")
	for _ = 1, 700 do fire("CHAT_MSG_ADDON", "SpyGuildKOS", "\002" .. string.rep("x", 254), "GUILD", "Bob Stone") end
	fire("CHAT_MSG_ADDON", "SpyGuildKOS", "\003", "GUILD", "Bob Stone")
	from("Bob Stone", { op = "DELTA", v = 2, add = { name = "After", added = now } })
	eq(listed(db, "after"), "After", "an oversized message dropped, the next read")
end)

test("only the guild: a whisper from outside it, and the team's toons, are not read", function()
	local db = start()
	local now = NOW()
	from("Stranger", { op = "DELTA", v = 2, add = { name = "Gank", added = now } }, "WHISPER")
	eq(db.enemyKos.gank, nil, "a whisper from someone outside the guild")
	from("Elya", { op = "DELTA", v = 2, add = { name = "Gank", added = now } })
	eq(db.enemyKos.gank, nil, "a team toon")
	from("Ann Smith", { op = "DELTA", v = 2, add = { name = "Gank", added = now } }, "WHISPER")
	eq(listed(db, "gank"), "Gank", "a whisper from a guild member")
	from("Haplo", { op = "DELTA", v = 2, add = { name = "Echo", added = now } })
	eq(db.enemyKos.echo, nil, "this toon's own message coming back")
end)

test("this toon's changes go to the guild with names and times alone", function()
	local db = start()
	TargetFrame = CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate")   -- as the game's
	TargetFrame.HasAnySecretAspect = function() return false end
	W.units.target, W.enemies, W.guilds = "Ann Smith", { target = true }, { target = "Reds" }
	fire("PLAYER_TARGET_CHANGED")
	local b = select(4, HB.Test.Enemies())
	b.scripts.OnClick(b)
	b.scripts.OnClick(b)
	W.shift = true
	b.scripts.OnClick(b)
	W.shift = nil
	advance(10)
	local out = sent()
	eq(ops(out), "DELTA,DELTA,GUILDKOS", "three changes")
	eq(out[1].add.name, "Ann-Smith", "the add")
	eq(out[2].del.name, "Ann-Smith", "the removal")
	eq(out[3].guild, "Reds", "the guild")
	local allowed = { op = true, v = true, add = true, del = true, guild = true, rule = true, name = true, added = true,
		removed = true, at = true, on = true }
	local function check(t)
		for k, x in pairs(t) do
			assert(allowed[k], "a field that must not leave: " .. tostring(k))
			if type(x) == "table" then check(x) end
		end
	end
	for _, p in ipairs(out) do check(p) end
	eq(db.enemyKos["ann smith"].off, true, "kept here as well")
	TargetFrame = nil
end)

test("HELLO: a newer member is asked for its list; an older one is not answered", function()
	local db = start({ modules = { enemies = true }, enemyKos = { gank = E("Gank", NOW() - 100) } })
	advance(20)
	eq(ops(sent()), "HELLO", "this toon's summary to the guild after login")
	eq(sent()[1].n, 1, "its count")
	from("Bob Stone", { op = "HELLO", v = 2, n = 1, t = NOW() })
	advance(5)
	eq(ops(sent("Bob Stone")), "PULL", "the newer member asked for its list")
	W.sent = {}
	from("Ann Smith", { op = "HELLO", v = 2, n = 0, t = NOW() - 500 })
	advance(5)
	eq(ops(sent("Ann Smith")), "", "an older member waits for this toon's summary")
	from("Ann Smith", { op = "PULL", v = 2 }, "WHISPER")
	advance(5)
	eq(ops(sent("Ann Smith")), "LIST", "and gets the list when it asks")
	eq(sent("Ann Smith")[1].entries[1].name, "Gank", "the entries")
	eq(db.enemyGuildSync, true, "on")
	W.sent = {}
	fire("CHAT_MSG_ADDON", "SpyGuildKOS", "^1^T^Sop^SHELLO^Sv^N2^Sn^N1.5^St^N" .. NOW() .. "^t^^", "GUILD", "Bob Stone")
	advance(5)
	eq(ops(sent("Bob Stone")), "", "a count that is no whole number")
	from("Bob Stone", { op = "HELLO", v = 2, n = 5, t = NOW() }, "WHISPER")
	advance(5)
	eq(ops(sent("Bob Stone")), "", "a summary whispered")
	from("Bob Stone", { op = "DELTA", v = 2, add = { name = "Soon", added = NOW() + 30 } })
	from("Bob Stone", { op = "HELLO", v = 2, n = 0, t = NOW() + 100000 })
	advance(5)
	eq(ops(sent("Bob Stone")), "", "a summary dated far ahead counts as now: older than this toon's change")
end)

test("equal summaries: the lists are crossed once, after the member's list ended", function()
	local now = NOW()
	local db = start({ modules = { enemies = true }, enemyKos = { gank = E("Gank", now - 100) } })
	from("Bob Stone", { op = "HELLO", v = 2, n = 1, t = now - 100 })
	advance(1)
	eq(ops(sent("Bob Stone")), "PULL", "asked")
	local entries = {}
	for i = 1, 30 do entries[i] = { name = "Foe" .. string.char(96 + (i % 26) + 1) .. string.rep("x", i), added = now - 100 } end
	local text = wire().serialize({ op = "LIST", v = 2, entries = entries })
	for _, p in ipairs(pieces(text)) do
		advance(1)
		fire("CHAT_MSG_ADDON", "SpyGuildKOS", p, "WHISPER", "Bob Stone")
		eq(#sent("Bob Stone"), 1, "nothing sent while its pieces come")
	end
	advance(14)
	eq(#sent("Bob Stone"), 1, "not yet: 15 seconds without a piece")
	advance(30)
	eq(ops(sent("Bob Stone")), "PULL,LIST,LIST", "then this toon's whole list, its own and the member's")
	eq(listed(db, "gank"), "Gank", "kept")
	from("Ann Smith", { op = "HELLO", v = 2, n = 31, t = now - 100 })
	advance(30)
	eq(#sent("Ann Smith"), 0, "once per session")
end)

test("guild messages wait for the team's and go at the prefix's own pace", function()
	local now = NOW()
	local kos = {}
	for i = 1, 200 do kos[foe(i, 40):lower()] = E(foe(i, 40), now - i) end
	start({ modules = { enemies = true }, enemyKos = kos })
	party("Elya", "Nyra")
	W.sent = {}
	from("Ann Smith", { op = "PULL", v = 2 }, "WHISPER")
	advance(5)
	local function lane() local n = 0 for _, s in ipairs(W.sent) do if s.prefix == "SpyGuildKOS" then n = n + 1 end end return n end
	local first = lane()
	assert(first <= 4 + 5, "at most the burst and one a second since the ask: " .. first)
	HB.SendGroup("X|team")
	eq(W.sent[#W.sent] and W.sent[#W.sent].prefix, "HaploBox", "a team message goes ahead of the queued guild pieces")
	advance(10)
	assert(first > 0, "the list started")
	assert(lane() - first <= 11, "then one a second: " .. lane())
	advance(600)
	local got = 0
	for _, p in ipairs(sent("Ann Smith")) do got = got + #(p.entries or {}) end
	eq(got, 200, "the whole list arrived")
end)

test("guild messages wait while the team's wait for their allowance", function()
	start({ modules = { enemies = true }, enemyKos = { gank = E("Gank", NOW() - 1) } })
	party("Elya", "Nyra")
	for i = 1, 10 do HB.SendGroup("X|" .. i) end
	W.sent = {}
	from("Ann Smith", { op = "PULL", v = 2 }, "WHISPER")
	advance(5)
	local firstLane
	for i, s in ipairs(W.sent) do
		if s.prefix == "SpyGuildKOS" and not firstLane then firstLane = i end
	end
	eq(firstLane, 3, "the list goes after the two team messages that waited")
end)

test("from the guild: at most 300, the oldest of them goes first and the team's own stay", function()
	local now = NOW()
	local kos = { mine = E("Mine", now - 10000) }
	local db = start({ modules = { enemies = true }, enemyKos = kos })
	local entries = {}
	for i = 1, 301 do
		entries[#entries + 1] = { name = foe(i), added = now - 1000 + i }
		if #entries == 25 or i == 301 then
			from("Bob Stone", { op = "LIST", v = 2, entries = entries })
			entries = {}
		end
	end
	local n = 0
	for _, e in pairs(db.enemyKos) do if e.g then n = n + 1 end end
	eq(n, 300, "300 from the guild")
	eq(db.enemyKos.foeaa, nil, "the oldest went")
	eq(listed(db, "foeol"), "Foeol", "the newest came")
	eq(listed(db, "mine"), "Mine", "the team's own entry stays, older though it is")
	from("Bob Stone", { op = "DELTA", v = 2, add = { name = "Older", added = now - 5000 } })
	eq(db.enemyKos.older, nil, "an entry older than every one from the guild does not push one out")
	from("Bob Stone", { op = "DELTA", v = 2, del = { name = "Mine", removed = now - 5 } })
	eq(listed(db, "mine"), "off", "the guild takes the team's own entry off")
	eq(db.enemyKos.mine.g, nil, "and it stays the team's own")
	n = 0
	for _, e in pairs(db.enemyKos) do if e.g then n = n + 1 end end
	eq(n, 300, "still 300 from the guild")
end)

test("removals older than 30 days go at login", function()
	W.now = W.now + 40 * 86400
	local now = NOW()
	local db = start({ modules = { enemies = true }, enemyKos = { old = E("Old", now - 31 * 86400, true),
		new = E("New", now - 29 * 86400, true), live = E("Live", now - 40 * 86400) } })
	eq(db.enemyKos.old, nil, "an old removal")
	eq(listed(db, "new"), "off", "a recent one")
	eq(listed(db, "live"), "Live", "an old entry still on the list")
end)

test("off: nothing goes to the guild and nothing from it is read", function()
	local db = start({ modules = { enemies = true }, enemyGuildSync = false })
	advance(30)
	from("Bob Stone", { op = "DELTA", v = 2, add = { name = "Gank", added = NOW() } })
	eq(db.enemyKos.gank, nil, "not read")
	eq(#sent(), 0, "nothing sent")
	HB.SetOption("enemyGuildSync", true)
	from("Bob Stone", { op = "DELTA", v = 2, add = { name = "Gank", added = NOW() } })
	eq(listed(db, "gank"), "Gank", "switched on: read")
	HB.SetOption("enemyGuildSync", false)
	from("Bob Stone", { op = "DELTA", v = 2, add = { name = "Other", added = NOW() } })
	eq(db.enemyKos.other, nil, "switched off again")
end)

test("with Spy Guild KOS Sync loaded the guild sync stays off and says so", function()
	W.addonsLoaded = { SpyGuildKOS = true }
	W.printed = {}
	local db = { modules = { enemies = true }, enemyGuildSync = true }
	W.guildRoster = { "Bob Stone" }
	HaploBoxDB = nil
	login(db, standardTeam("Haplo"))
	from("Bob Stone", { op = "DELTA", v = 2, add = { name = "Gank", added = NOW() } })
	eq(db.enemyKos.gank, nil, "not read")
	W.addonsLoaded = nil
end)

test("switched off while a list goes: the rest of it is dropped", function()
	local kos = {}
	for i = 1, 100 do kos[foe(i, 30):lower()] = E(foe(i, 30), NOW() - i) end
	start({ modules = { enemies = true }, enemyKos = kos })
	from("Ann Smith", { op = "PULL", v = 2 }, "WHISPER")
	advance(6)
	HB.SetOption("enemyGuildSync", false)
	local before = #W.sent
	advance(120)
	eq(#W.sent, before, "nothing more went")
end)

test("a member who left the guild gets no more of its list", function()
	local kos = {}
	for i = 1, 100 do kos[foe(i, 30):lower()] = E(foe(i, 30), NOW() - i) end
	start({ modules = { enemies = true }, enemyKos = kos })
	from("Ann Smith", { op = "PULL", v = 2 }, "WHISPER")
	advance(6)
	W.guildRoster = { "Bob Stone", "Haplo", "Elya" }
	fire("GUILD_ROSTER_UPDATE")
	local before = #sent("Ann Smith")
	local pieces0 = 0
	for _, s in ipairs(W.sent) do if s.target == "Ann Smith" then pieces0 = pieces0 + 1 end end
	advance(120)
	local pieces1 = 0
	for _, s in ipairs(W.sent) do if s.target == "Ann Smith" then pieces1 = pieces1 + 1 end end
	eq(pieces1, pieces0, "no more pieces to the member")
	eq(#sent("Ann Smith"), before, "nothing more went")
end)

test("a follower's change reaches the guild through the leader", function()
	local db = start()
	party("Elya", "Nyra")
	addon("Elya", "Ek|k1p" .. NOW() .. ",Ann Smith", "WHISPER")
	advance(5)
	eq(listed(db, "ann smith"), "Ann Smith", "taken")
	eq(ops(sent()), "DELTA", "and told to the guild")
	eq(sent()[1].add.name, "Ann-Smith", "the player")
end)

test("an ignore that takes a player off the kill-on-sight list tells the guild, and a list shows it off", function()
	local now = NOW()
	local db = start({ modules = { enemies = true }, enemyKos = { gank = E("Gank", now - 100) } })
	SlashCmdList.HAPLOBOX("enemies")
	local win = HB.Test.Enemies()
	win.scripts.OnShow(win)
	for _, b in ipairs(win.tabs) do if b.id == "kos" then b.scripts.OnClick(b) end end
	eq(win.rows[1].entry and win.rows[1].entry.name, "Gank", "listed")
	party("Elya", "Nyra")
	addon("Elya", "Ek|i1p" .. now .. ",Gank", "WHISPER")
	advance(5)
	eq(ops(sent()), "DELTA", "a removal to the guild")
	eq(sent()[1].del and sent()[1].del.removed, now, "dated by the ignore")
	from("Ann Smith", { op = "PULL", v = 2 }, "WHISPER")
	advance(10)
	local list = sent("Ann Smith")[1]
	eq(list.entries, nil, "no entry")
	eq(list.tombs[1].name, "Gank", "a removal")
	eq(db.enemyKos.gank.off, nil, "the kill-on-sight entry itself is kept")
	win.scripts.OnShow(win)
	eq(win.rows[1].entry, nil, "and the tab no longer lists the player")
end)

test("several members asking at once: one list at a time, changes go ahead of it", function()
	local kos = {}
	for i = 1, 100 do kos[foe(i, 30):lower()] = E(foe(i, 30), NOW() - i) end
	start({ modules = { enemies = true }, enemyKos = kos }, { "Ann Smith", "Ann Jones", "Bob Stone", "Cid Rook",
		"Dee Moss", "Eve Pike", "Haplo" })
	for _, who in ipairs({ "Ann Smith", "Ann Jones", "Bob Stone", "Cid Rook", "Dee Moss", "Eve Pike" }) do
		from(who, { op = "PULL", v = 2 }, "WHISPER")
		from(who, { op = "PING", v = 2 })
	end
	advance(6)
	TargetFrame = CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate")   -- as the game's
	TargetFrame.HasAnySecretAspect = function() return false end
	W.units.target, W.enemies = "Zed", { target = true }
	fire("PLAYER_TARGET_CHANGED")
	local b = select(4, HB.Test.Enemies())
	local mark = #W.sent
	b.scripts.OnClick(b)
	advance(2)
	local delta
	for i = mark + 1, #W.sent do if W.sent[i].channel == "GUILD" then delta = i end end
	assert(delta and delta <= mark + 2, "the change went ahead of the queued list pieces")
	TargetFrame = nil
	advance(600)
	local answered, lists = 0, 0
	for _, who in ipairs({ "Ann Smith", "Ann Jones", "Bob Stone", "Cid Rook", "Dee Moss", "Eve Pike" }) do
		local got = sent(who)
		if #got > 0 then answered = answered + 1 end
		if got[1] and got[1].op == "LIST" then lists = lists + 1 end
	end
	assert(answered <= 4, "at most four members answered: " .. answered)
	eq(lists, 1, "one list went; the others ask again at the next summary")
end)

test("a stream of empty pieces is dropped and counted", function()
	local db = start()
	fire("CHAT_MSG_ADDON", "SpyGuildKOS", "\001x", "GUILD", "Bob Stone")
	for _ = 1, 100 do fire("CHAT_MSG_ADDON", "SpyGuildKOS", "\002", "GUILD", "Bob Stone") end
	fire("CHAT_MSG_ADDON", "SpyGuildKOS", "\003", "GUILD", "Bob Stone")
	from("Bob Stone", { op = "LIST", v = 2, entries = { x = { name = "Gank", added = NOW() } } })
	eq(db.enemyKos.gank, nil, "a list that is no list of rows")
	local parts = pieces(wire().serialize({ op = "LIST", v = 2, entries = { { name = foe(1, 300 - 300), added = NOW(),
		zone = string.rep("z", 250) } } }))
	table.insert(parts, 2, "\002")
	for _, p in ipairs(parts) do fire("CHAT_MSG_ADDON", "SpyGuildKOS", p, "GUILD", "Bob Stone") end
	eq(db.enemyKos.foeaa, nil, "a good message with an empty piece in it")
	SlashCmdList.HAPLOBOX("enemies")
	local win = HB.Test.Enemies()
	win.scripts.OnShow(win)
	for _, b in ipairs(win.tabs) do if b.id == "kos" then b.scripts.OnClick(b) end end
	eq(win.guildNote:GetText(), "Guild messages: 3 too large or malformed dropped", "counted")
end)

test("equal summaries: a member's list in several batches, one piece a second, is all taken first", function()
	local now = NOW()
	local db = start({ modules = { enemies = true }, enemyKos = { gank = E("Gank", now - 100) } })
	from("Bob Stone", { op = "HELLO", v = 2, n = 1, t = now - 100 })
	advance(5)
	local texts = {}
	for batch = 0, 2 do
		local entries = {}
		for i = 1, 25 do entries[i] = { name = foe(batch * 25 + i, 6), added = now - 200, zone = "Somewhere" } end
		texts[#texts + 1] = wire().serialize({ op = "LIST", v = 2, entries = entries })
	end
	for _, text in ipairs(texts) do
		for _, p in ipairs(pieces(text)) do
			advance(1)
			fire("CHAT_MSG_ADDON", "SpyGuildKOS", p, "WHISPER", "Bob Stone")
		end
	end
	eq(ops(sent("Bob Stone")), "PULL", "nothing sent while they come")
	advance(120)
	local got = 0
	for _, p in ipairs(sent("Bob Stone")) do got = got + #(p.entries or {}) end
	eq(got, 76, "then all 75 and this toon's own")
	eq(listed(db, "foeaaxxxxxx"), "Foeaaxxxxxx", "taken")
	from("Bob Stone", { op = "HELLO", v = 2, n = 76, t = now - 100 })
	advance(120)
	eq(ops(sent("Bob Stone")), "PULL,LIST,LIST,LIST,LIST", "a member that kept its list (its own setting) is not asked again")
end)

test("at most four replies wait at once", function()
	local who = { "Ann Smith", "Ann Jones", "Bob Stone", "Cid Rook", "Dee Moss", "Eve Pike" }
	start(nil, { "Ann Smith", "Ann Jones", "Bob Stone", "Cid Rook", "Dee Moss", "Eve Pike", "Haplo" })
	for _, name in ipairs(who) do from(name, { op = "PING", v = 2 }) end
	advance(60)
	local answered = 0
	for _, name in ipairs(who) do if ops(sent(name)) == "PONG" then answered = answered + 1 end end
	eq(answered, 4, "four answered; the rest ask again")
end)

test("another guild: what was queued for the first one is dropped", function()
	W.guilds = { player = "Reds" }
	start()
	TargetFrame = CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate")   -- as the game's
	TargetFrame.HasAnySecretAspect = function() return false end
	local b = select(4, HB.Test.Enemies())
	for i = 1, 6 do
		W.units.target, W.enemies = foe(i), { target = true }
		fire("PLAYER_TARGET_CHANGED")
		b.scripts.OnClick(b)
	end
	local before = #sent()
	assert(before < 6, "some still queued: " .. before)
	W.guilds.player = "Blues"
	advance(30)
	eq(#sent(), before, "none of them reached the new guild, even before its roster came")
	TargetFrame = nil
end)

test("a reconciliation's own list goes while another member's list is going", function()
	local now = NOW()
	local kos = {}
	for i = 1, 300 do kos[foe(i, 20):lower()] = E(foe(i, 20), now - 1000) end
	start({ modules = { enemies = true }, enemyKos = kos })
	from("Bob Stone", { op = "HELLO", v = 2, n = 300, t = now - 1000 })
	advance(1)
	eq(ops(sent("Bob Stone")), "PULL", "Bob asked")
	from("Ann Smith", { op = "PULL", v = 2 }, "WHISPER")
	advance(600)
	local got = 0
	for _, p in ipairs(sent("Bob Stone")) do got = got + #(p.entries or {}) end
	eq(got, 300, "Bob got the whole list too")
end)

test("switched off and on: the first start's timers do nothing", function()
	start()
	advance(5)
	HB.SetOption("enemyGuildSync", false)
	HB.SetOption("enemyGuildSync", true)
	advance(30)
	eq(ops(sent()), "HELLO", "one summary after login")
end)

test("another guild: a former member's whisper is not read, before the roster event too", function()
	W.guilds = { player = "Reds" }
	local db = start()
	W.guilds.player = "Blues"
	from("Ann Smith", { op = "DELTA", v = 2, add = { name = "Gank", added = NOW() } }, "WHISPER")
	eq(db.enemyKos.gank, nil, "the former member, the old roster still readable")
	W.guildRoster = { "Bob Stone", "Haplo" }
	from("Bob Stone", { op = "DELTA", v = 2, add = { name = "Foe", added = NOW() } }, "WHISPER")
	eq(db.enemyKos.foe, nil, "nobody's whisper before the new guild's roster comes")
	fire("GUILD_ROSTER_UPDATE")
	from("Ann Smith", { op = "DELTA", v = 2, add = { name = "Gank", added = NOW() } }, "WHISPER")
	eq(db.enemyKos.gank, nil, "the former member after it")
	from("Bob Stone", { op = "DELTA", v = 2, add = { name = "Foe", added = NOW() } }, "WHISPER")
	eq(listed(db, "foe"), "Foe", "a member of the new guild")
end)

test("switched off and on: a list begun before is not finished after", function()
	local db = start()
	local parts = pieces(wire().serialize({ op = "LIST", v = 2, entries = { { name = "Gank", added = NOW(),
		zone = string.rep("z", 250) } } }))
	assert(#parts > 1, "in pieces")
	fire("CHAT_MSG_ADDON", "SpyGuildKOS", parts[1], "GUILD", "Bob Stone")
	HB.SetOption("enemyGuildSync", false)
	HB.SetOption("enemyGuildSync", true)
	for i = 2, #parts do fire("CHAT_MSG_ADDON", "SpyGuildKOS", parts[i], "GUILD", "Bob Stone") end
	eq(db.enemyKos.gank, nil, "the old pieces were dropped")
	from("Bob Stone", { op = "LIST", v = 2, entries = { { name = "Gank", added = NOW(), zone = string.rep("z", 250) } } })
	eq(listed(db, "gank"), "Gank", "a whole one after is read")
end)

test("another guild while switched off and on: still no member until its roster comes", function()
	W.guilds = { player = "Reds" }
	local db = start()
	W.guilds.player = "Blues"
	HB.SetOption("enemyGuildSync", false)
	HB.SetOption("enemyGuildSync", true)
	from("Ann Smith", { op = "DELTA", v = 2, add = { name = "Gank", added = NOW() } }, "WHISPER")
	eq(db.enemyKos.gank, nil, "the former member, the old roster still readable")
	W.guildRoster = { "Bob Stone", "Haplo" }
	fire("GUILD_ROSTER_UPDATE")
	from("Bob Stone", { op = "DELTA", v = 2, add = { name = "Foe", added = NOW() } }, "WHISPER")
	eq(listed(db, "foe"), "Foe", "a member of the new guild after its roster")
end)

test("switched off, the roster is not read; the next start reads it", function()
	local db = start()
	HB.SetOption("enemyGuildSync", false)
	local real, reads = GetNumGuildMembers, 0
	GetNumGuildMembers = function() reads = reads + 1 return real() end
	W.guildRoster = { "Bob Stone", "Haplo" }
	fire("GUILD_ROSTER_UPDATE")
	eq(reads, 0, "not read while off")
	HB.SetOption("enemyGuildSync", true)
	GetNumGuildMembers = real
	eq(reads, 1, "read at the start")
	from("Bob Stone", { op = "DELTA", v = 2, add = { name = "Foe", added = NOW() } }, "WHISPER")
	eq(listed(db, "foe"), "Foe", "a member by the roster read then")
end)
