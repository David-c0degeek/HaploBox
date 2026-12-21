-- What the quests in the log need and where, for the quest tooltips and pins. Static
-- facts (objectives, the NPCs, objects and items they name, item drop sources, every
-- place and the turn-ins) are read from the installed QuestieDB once per quest and kept
-- while the quest stays in the log; a read that fails keeps nothing, so a QuestieDB
-- that loads later is read on the next change. A quest log change reads only the game:
-- which quests are in the log and which are complete. The facts belong to the QuestieDB
-- they were read from: another one (a reload of it) reads again. Nothing runs until a
-- part uses it.
local HB = HaploBox

local T = {}
HB.QuestTargets = T

-- the game's objective type for each kind of QuestieDB objective
local GAME_TYPE = { creature = "monster", killcredit = "monster", object = "object", item = "item", spell = "item" }

local cache = {}     -- questID -> { questID, records, turnIns, to, ready }, read from the source cacheKey names
local cacheKey       -- HB.QuestDB.SourceKey() the cache was read from
local cacheRevision  -- and its HB.QuestDB.Revision()
local queued = false   -- an update waits for the next frame
local updates = 0      -- updates run
local changes = 0      -- rises when what the targets give may have changed (T.Changes)
local logKey           -- the log's quests as last read: IDs, complete flags, places
local quests = {}    -- the log now: { questID, complete, records, turnIns }
local inLog = {}     -- every quest ID in the log now, QuestieDB's or not
local givers = {}        -- low-level choice key -> { questID, title, level, places } of quests this toon can take
local giversStale = true -- every list worked out again on its next T.Givers
local turnedIn = {}      -- quests turned in this session (the game may flag them a moment later)
local users = {}
local frame

local spawns = {}   -- "npc:12" -> places, kept once read; a failed read is tried again

local function placesOf(kind, id)
	local key = kind .. ":" .. id
	local list = spawns[key]
	if list == nil then
		list = HB.QuestDB.Spawns(kind, id)
		spawns[key] = list
	end
	return list
end

local function addOnce(list, id)
	for _, v in ipairs(list) do if v == id then return end end
	list[#list + 1] = id
end

-- the places of these NPCs and objects; ok false when one could not be read (yet)
local function placesFor(npcs, objects, out)
	local ok = true
	for _, group in ipairs({ { "npc", npcs }, { "object", objects } }) do
		for _, id in ipairs(group[2]) do
			local list = placesOf(group[1], id)
			if list then
				for _, p in ipairs(list) do out[#out + 1] = { map = p.map, x = p.x, y = p.y, kind = group[1], id = id } end
			else
				ok = false
			end
		end
	end
	return out, ok
end

-- Questie's spacing: a place is kept only when at least spread from every kept place with
-- the same key (across counted 1.5 times, in 0-100 map units), most places at most
local function thin(list, spread, most, keyOf)
	local out, kept = {}, {}
	for _, p in ipairs(list) do
		if #out >= most then break end
		local key = keyOf(p)
		local mine = kept[key] or {}
		local near = false
		for _, k in ipairs(mine) do
			local dx, dy = (p.x - k.x) * 150, (p.y - k.y) * 100
			if dx * dx + dy * dy < spread * spread then near = true break end
		end
		if not near then
			mine[#mine + 1] = p
			kept[key] = mine
			out[#out + 1] = p
		end
	end
	return out
end

-- an objective's places in Questie's order: on each map nearest its centre first (a tie
-- keeps the places' order)
local function byCentre(list)
	local order = {}
	for i, p in ipairs(list) do
		local dx, dy = (p.x - 0.5) * 1.5, p.y - 0.5
		order[i] = { p = p, i = i, d = dx * dx + dy * dy }
	end
	table.sort(order, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.i < b.i end)
	local out = {}
	for i, o in ipairs(order) do out[i] = o.p end
	return out
end
local OBJECTIVE_SPREAD, OBJECTIVE_MOST = 2, 1500
local function mapKey(p) return p.map end

-- Fills what a record still lacks (an item's drop sources, places); ready once every
-- read answered, so what failed is tried again on the next change and what answered is
-- not read again.
local function complete(rec)
	local Q = HB.QuestDB
	local ok = true
	if rec.item and not rec.sourced then
		local from = Q.ItemSources(rec.item)
		if from then
			rec.sourced = true
			for _, id in ipairs(from.npcs or {}) do addOnce(rec.npcs, id) end
			for _, id in ipairs(from.objects or {}) do addOnce(rec.objects, id) end
		else
			ok = false
		end
	end
	for _, id in ipairs(rec.objects) do rec.names[id] = rec.names[id] or Q.Name("object", id) end
	local places, found = placesFor(rec.npcs, rec.objects, {})
	for _, p in ipairs(rec.entry.spawns or {}) do places[#places + 1] = { map = p.map, x = p.x, y = p.y, kind = "area" } end
	rec.places, rec.ready = places, ok and found
	rec.pinPlaces = thin(byCentre(places), OBJECTIVE_SPREAD, OBJECTIVE_MOST, mapKey)
end

local function completeTurnIns(quest)
	if not quest.to then quest.to = HB.QuestDB.TurnIns(quest.questID) end
	local to = quest.to
	local places, found = placesFor(to and to.npcs or {}, to and to.objects or {}, {})
	quest.turnIns, quest.ready = places, to ~= nil and found
end

-- One quest's objectives, or nil when the source cannot answer for it now or does not know
-- the quest. A known quest whose objectives the source does not state (a talk-to quest, or
-- a read that failed) comes with none and unstated = true: it is in the log all the same, to
-- be handed in and to hold its chain's next quest.
local function read(questID)
	local Q = HB.QuestDB
	if Q.Status() ~= "ok" then return nil end
	local stated = Q.Objectives(questID)
	local entries = stated or (Q.Basics(questID) and {})
	if not entries then return nil end
	local records = {}
	for _, e in ipairs(entries) do
		local item = e.kind == "item" and e.ids[1] or e.kind == "spell" and e.item or nil
		local rec = { questID = questID, entry = e, item = item, npcs = {}, objects = {}, items = {}, names = {}, places = {} }
		if e.kind == "creature" or e.kind == "killcredit" then
			for _, id in ipairs(e.ids) do addOnce(rec.npcs, id) end
		elseif e.kind == "object" then
			addOnce(rec.objects, e.ids[1])
		end
		if item then addOnce(rec.items, item) end
		local nameKind = (e.kind == "creature" or e.kind == "killcredit") and "npc" or e.kind == "object" and "object" or item and "item"
		rec.name = e.text or (nameKind and Q.Name(nameKind, item or e.ids[1]))
		records[#records + 1] = rec
	end
	return { questID = questID, records = records, turnIns = {}, unstated = stated == nil }
end

-- forgets what another source, or the same one before new records, gave
local function sameSource()
	local key, revision = HB.QuestDB.SourceKey(), HB.QuestDB.Revision()
	if key == cacheKey and revision == cacheRevision then return end
	cache, spawns, cacheKey, cacheRevision = {}, {}, key, revision
	giversStale, changes = true, changes + 1
end

local function update()
	sameSource()
	local now, seen, logged = {}, {}, {}
	local n = HB.Call(C_QuestLog.GetNumQuestLogEntries)
	for i = 1, type(n) == "number" and n or 0 do
		local info = HB.Read("table", C_QuestLog.GetInfo, i)
		local header = info and info.isHeader
		local id = info and not HB.secret(header) and not header and HB.ReadField(info, "questID", "number")
		if id and id > 0 then logged[id] = true end
		local done = id and HB.Read("boolean", C_QuestLog.IsComplete, id)
		if id and id > 0 and done ~= nil and not seen[id] then
			seen[id] = true
			local quest = cache[id] or read(id)
			cache[id] = quest and not quest.unstated and quest or nil   -- unstated: read again, it may answer later
			if quest then
				for _, rec in ipairs(quest.records) do if not rec.ready then complete(rec) end end
				if not quest.ready then completeTurnIns(quest) end
				now[#now + 1] = { questID = id, complete = done, records = quest.records, turnIns = quest.turnIns }
			end
		end
	end
	for id in pairs(cache) do if not seen[id] then cache[id] = nil end end
	quests, inLog = now, logged
	updates = updates + 1
	local parts = {}
	for _, quest in ipairs(now) do
		parts[#parts + 1] = quest.questID .. (quest.complete and "+" or "")
		for _, rec in ipairs(quest.records) do
			parts[#parts + 1] = "r"
			for _, p in ipairs(rec.places) do parts[#parts + 1] = p.map .. ":" .. p.x .. ":" .. p.y end
		end
		parts[#parts + 1] = "t"
		for _, p in ipairs(quest.turnIns) do parts[#parts + 1] = p.map .. ":" .. p.x .. ":" .. p.y end
	end
	local key = table.concat(parts, "|")
	if key ~= logKey then logKey, changes = key, changes + 1 end
	for _, fn in ipairs(users) do
		local ok, err = pcall(fn)
		if not ok then HB.ReportError("quest targets", err) end
	end
end

-- ---------------------------------------------------------------- quests to take

local REPEATABLE = 1    -- specialFlags: a quest that can be done again

-- whether a quest was turned in: true, false, or nil when the game does not say
local function doneState(id)
	if id == 0 then return false end
	if turnedIn[id] then return true end
	return HB.Read("boolean", C_QuestLog.IsQuestFlaggedCompleted, id)
end
local function done(id) return doneState(id) == true end
-- done, or not known: a gate that closes on done stays closed then
local function maybeDone(id) return doneState(id) ~= false end

-- the character as the quest checks see it; nil when a part is not known
local function me()
	local level = HB.Read("number", UnitLevel, "player")
	local raceID = select(3, UnitRace("player"))
	local classID = select(3, UnitClass("player"))
	local race = HB.QuestDB.RaceMask(raceID)
	if not (level and race and type(classID) == "number") then return nil end
	return { level = level, race = race, class = 2 ^ (classID - 1), raceID = raceID, classID = classID,
		trivial = HB.Read("number", C_QuestLog.GetTrivialRange) }
end

-- A quest's level L and required level R as Questie takes them: a scaling quest (-1) is
-- the toon's level, or its required level when that is higher (then both); no level: the
-- toon's; no required level: L.
local function levels(b, c)
	local L, R = b.questLevel, b.requiredLevel
	if L == -1 then
		if R > c.level then L = R else L, R = c.level, c.level end
	elseif L <= 0 then
		L = c.level
	end
	if R <= 0 then R = L end
	return L, R
end

-- Questie's level rule for a window { min (nil: none), max, range (a set range) }
local function levelAllows(b, c, w, parentOn)
	local L, R = levels(b, c)
	if parentOn then return true end
	if b.requiredMaxLevel and b.requiredMaxLevel ~= 0 and c.level > b.requiredMaxLevel then return false end
	if R > w.max then return false end
	if w.max >= L then return not (w.min and w.min > L) end
	return not w.range
end
-- Questie's grey: a quest below the toon's green range, or one it cannot take yet
local function grey(b, c)
	local L, R = levels(b, c)
	return R > c.level or (c.trivial ~= nil and L < c.level - c.trivial)
end

-- a seasonal event's quest only while the event is on (HB.Holidays)
local function gatesAllow(questID, g, active)
	-- a gate the source does not state (nil) holds nothing back; the entry is marked uncertain instead
	local function on(id) return id ~= nil and id ~= 0 and active[id] == true end
	local function past(id) return id ~= nil and maybeDone(id) end
	if g.unchecked then return false end
	local holiday = HB.Holidays.HolidayOf(questID, g.zoneOrSort)
	if holiday and not HB.Holidays.Active(holiday) then return false end
	for _, id in ipairs(g.all or {}) do if not done(id) then return false end end
	if g.any and #g.any > 0 then
		local one = false
		for _, id in ipairs(g.any) do if done(id) then one = true break end end
		if not one then return false end
	end
	for _, id in ipairs(g.exclusiveTo or {}) do if maybeDone(id) or on(id) then return false end end
	local first = g.availableStartingWith
	if first and first ~= 0 and not (on(first) or done(first)) then return false end
	if past(g.availableUntilCompleted) or on(g.disabledByQuest) then return false end
	if on(g.nextQuestInChain) or past(g.nextQuestInChain) then return false end
	if g.parentQuest and g.parentQuest ~= 0 and not on(g.parentQuest) then return false end
	if on(g.breadcrumbForQuestId) or past(g.breadcrumbForQuestId) then return false end
	return true
end

-- The level window of a low-level choice (Questie's): "game" from the toon's level less
-- the game's green range (no lower bound when not known), "all" none, "offset" that many
-- levels under it, each up to the toon's level; "range" the two levels given.
local function windowOf(style, c)
	local kind = style and style.kind
	if kind == "range" then return { min = style.min, max = style.max, range = true } end
	if kind == "all" then return { max = c.level } end
	if kind == "offset" then return { min = c.level - style.offset, max = c.level } end
	return { min = c.trivial and c.level - c.trivial, max = c.level }
end

-- a giver's places as Questie draws its starters: per giver and map, SPREAD apart, MOST
-- a quest
local SPREAD, MOST = 28, 30
local function giverKey(p) return p.kind .. ":" .. p.id .. ":" .. p.map end

-- every quest QuestieDB knows that this toon can take in the window, with its givers'
-- places: NPCs (friendly ones), objects (not of a faction hostile to this toon's), and the
-- droppers of a starting item
local function workOutGivers(style)
	local Q = HB.QuestDB
	local out = {}
	local c, ids = me(), Q.QuestIDs()
	if c and ids then
		local active = inLog
		local w = windowOf(style, c)
		for _, id in ipairs(ids) do
			if HB.QuestDB.IsID(id) and not active[id] then
				local b = Q.Basics(id)
				local eligible = b and Q.Eligible(id, c)
				local g = eligible ~= false and b and Q.Gates(id)
				g = g and levelAllows(b, c, w, g.parentQuest ~= nil and g.parentQuest ~= 0 and active[g.parentQuest] == true) and g
				local by = g and doneState(id) == false and gatesAllow(id, g, active) and Q.Givers(id)
				if by then
					local found = placesFor(Q.ForMyFaction("npc", by.npcs), Q.ForMyFaction("object", by.objects), {})
					for _, item in ipairs(by.items) do
						local from = Q.ItemSources(item)
						if from then placesFor(from.npcs or {}, from.objects or {}, found) end
					end
					local places = thin(found, SPREAD, MOST, giverKey)
					if #places > 0 then
						local L, R = levels(b, c)
						out[#out + 1] = { questID = id, title = Q.Name("quest", id), level = L, requiredLevel = R, places = places,
							repeatable = g.specialFlags ~= nil and HB.QuestDB.HasBit(g.specialFlags, REPEATABLE), grey = grey(b, c),
							zone = g.zoneOrSort, uncertain = eligible == nil or g.unknown == true or nil }
					end
				end
			end
		end
	end
	return out
end

local updateSoon = HB.NextFrame(function()
	queued = false
	update()
end)
local function changed()
	queued = true
	updateSoon()
end

-- whether an update of the targets waits for the next frame (what they hold is older than
-- an event already seen), and how many updates have run
function T.Pending() return queued, updates end

-- A part that uses the targets: fn runs after every change. The first user starts it.
function T.Use(fn)
	for _, f in ipairs(users) do if f == fn then return end end
	users[#users + 1] = fn
	if frame then return end
	frame = CreateFrame("Frame")
	for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP" }) do
		frame:RegisterEvent(e)
	end
	frame:SetScript("OnEvent", function(_, event, questID)
		if event == "QUEST_TURNED_IN" and HB.QuestDB.IsID(questID) then turnedIn[questID] = true end
		-- what can be taken changes only with these; a log update alone (progress) keeps it
		if event ~= "QUEST_LOG_UPDATE" then giversStale, changes = true, changes + 1 end
		changed()
	end)
	changed()
end

-- The quest facts' source changed (setting questFacts): the log's quests, turn-ins and
-- givers are read from the new one at once and every user runs, so none works from a mix
-- of the two; nothing runs before the first user.
function T.SourceChanged()
	if frame then update() end
end

-- A number that rises whenever what the targets give may have changed: the log's quests
-- (IDs, complete flags, objective and turn-in places) or the quests to take (a quest taken,
-- dropped or turned in, a level up, another source or revision, a seasonal event); a log
-- update that changes none of it leaves it.
function T.Changes() return changes end

-- The quests to take are worked out again and every user runs (a seasonal event began
-- or ended); nothing runs before the first user.
function T.Refresh()
	giversStale, changes = true, changes + 1
	if frame then changed() end
end

-- The quests in the log that the quest source knows: { questID, complete, records (none when
-- it states no objectives), turnIns }.
-- A record: { questID, entry, name, npcs, objects, items, names (object ID -> name),
-- places ({ map, x, y, kind, id }), pinPlaces (the places a map shows, spaced as Questie's
-- objective icons) }; turnIns: places.
function T.Quests() return quests end

-- The quests this toon can take (race, class and QuestieDB's quest gates; a quest with
-- a gate not checked here, or not known, is left out) in the level window of a low-level
-- choice style ({ kind = "game" | "all" | "offset" | "range", offset, min, max }; nil:
-- "game"), each with its title, level, required level, givers' places ({ map, x, y, kind,
-- id }), whether it can be done again (repeatable), Questie's grey (below the green
-- range, or not yet takeable), its zoneOrSort (zone: an area above 0, a category below)
-- and uncertain = true when the source does not say whether the character may take it
-- (its class limits or gates are not known; such a quest is listed, not left out). Each style's list is kept until a quest is taken, dropped
-- or turned in, a level up, another QuestieDB or a seasonal event beginning or ending.
function T.Givers(style)
	local key = style and table.concat({ style.kind or "", style.offset or "", style.min or "", style.max or "" }, ":") or ""
	sameSource()
	if giversStale then givers, giversStale = {}, false end
	if not givers[key] then givers[key] = workOutGivers(style) end
	return givers[key]
end

-- the row's text names it: the name alone, "name: count" or "name slain: count" (the
-- game's forms); a longer name that starts the same ("Young Wolfhound") never fits
local function names(text, name)
	if text == name then return true end
	if text:sub(1, #name) ~= name then return false end
	local rest = text:sub(#name + 1)
	return rest:sub(1, 1) == ":" or rest:sub(1, 7) == " slain:"
end

local function rowAt(row, index)
	local text, finished = HB.ReadField(row, "text", "string"), HB.ReadField(row, "finished", "boolean")
	if text and finished ~= nil then return { text = text, finished = finished, index = index } end
end

-- The game's objective row for a record, as { text, finished, index (in the game's
-- list) }: the row QuestieDB names by its index (hidden objectives), else of its type and
-- naming it; with no name, the only row of its type. Anything unreadable, two fitting rows or none: nil (never taken
-- for done).
function T.ObjectiveRow(rec)
	local rows = HB.Read("table", C_QuestLog.GetQuestObjectives, rec.questID)
	local at = rec.entry.index
	if at then return rows and rowAt(rows[at], at) end
	local want = GAME_TYPE[rec.entry.kind]
	local found
	for i, row in ipairs(rows or {}) do
		local kind, text = HB.ReadField(row, "type", "string"), HB.ReadField(row, "text", "string")
		if kind == want and text and (not rec.name or names(text, rec.name)) then
			if found then return nil end
			found = rowAt(row, i)
			if not found then return nil end
		end
	end
	return found
end

-- quests for a tooltip: { questID, title, level } of each the toon's race and class allow,
-- in order, until one does not (stop) or is not known; c: me()
local function listable(ids, c, stop)
	local out = {}
	for _, id in ipairs(ids) do
		local b = HB.QuestDB.Basics(id)
		local eligible = b and HB.QuestDB.Eligible(id, c)
		if b and eligible ~= false then
			out[#out + 1] = { questID = id, title = HB.QuestDB.Name("quest", id) or T.Title(id), level = (levels(b, c)),
				uncertain = eligible == nil or nil }
		elseif stop then
			break
		end
	end
	return out
end

-- Questie's "next in chain": the quests after this one (nextQuestInChain, else
-- breadcrumbForQuestId), up to the first one this toon's race or class rules out or one
-- seen before; {} when none or not known.
function T.Chain(questID)
	local c = me()
	if not c then return {} end
	local ids, seen, id = {}, { [questID] = true }, questID
	while true do
		local g = HB.QuestDB.Gates(id)
		id = g and (g.nextQuestInChain ~= 0 and g.nextQuestInChain or g.breadcrumbForQuestId)
		if not id or id == 0 or seen[id] then break end
		seen[id] = true
		ids[#ids + 1] = id
	end
	return listable(ids, c, true)
end

-- the breadcrumbs (quest IDs) this toon's race and class allow; {} when not known
function T.Breadcrumbs(ids)
	local c = me()
	return c and listable(ids, c, false) or {}
end

-- whether the quest was turned in: true, false, or nil when the game does not say; a
-- quest turned in this session counts at once (the game may flag it a moment later)
function T.TurnedIn(questID) return doneState(questID) end

-- Whether this toon can never take the quest, for reasons playing does not change: its
-- race, class or faction, too high a level, or the other quest of an exclusive pair taken
-- or turned in. A missing quest before it or too low a level is not such a reason. nil
-- when not known, also while the source cannot say whether the character may take it.
function T.CannotTake(questID)
	local c = me()
	local b = c and HB.QuestDB.Basics(questID)
	local g = b and HB.QuestDB.Gates(questID)
	if not g then return nil end
	local eligible = HB.QuestDB.Eligible(questID, c)
	if eligible == false or (b.requiredMaxLevel and b.requiredMaxLevel ~= 0 and c.level > b.requiredMaxLevel) then return true end
	for _, id in ipairs(g.exclusiveTo or {}) do
		if inLog[id] or done(id) then return true end
	end
	if eligible == nil or g.unknown then return nil end
	return false
end

-- Whether this character may take the quest by race and class: true, false, or nil when
-- not known (HB.QuestDB.Eligible)
function T.Eligible(questID)
	local c = me()
	return c and HB.QuestDB.Eligible(questID, c)
end

-- The quest's index in this toon's log: above 0 when it is there, 0 when it is not, nil
-- when the game cannot say (an error, a secret or a value of another type).
function T.LogIndex(questID)
	local ok, index = pcall(C_QuestLog.GetLogIndexForQuestID, questID)
	if not ok or HB.secret(index) then return nil end
	if index == nil then return 0 end
	if type(index) ~= "number" then return nil end
	return index > 0 and index or 0
end

-- true when the quest is in this toon's log (false also when the game cannot say)
function T.InLog(questID) return (T.LogIndex(questID) or 0) > 0 end

-- This toon's objectives of a quest in its log as the game words them: { { text, finished } };
-- a row with no readable text shows its readable count ("3/10"), else it is left out. Second
-- value: true only when the list and each row's text or count and finished flag were read (a
-- share of finished rows is right only then).
-- blizzard: quest-objectives
function T.Objectives(questID)
	local out = {}
	local list = HB.Readable(HB.Call(C_QuestLog.GetQuestObjectives, questID), "table")
	local whole = list ~= nil
	for _, o in ipairs(list or {}) do
		local text = HB.Str(HB.ReadField(o, "text", "string"))
		if not text then
			local have, need = HB.ReadField(o, "numFulfilled", "number"), HB.ReadField(o, "numRequired", "number")
			text = have and need and (have .. "/" .. need)
		end
		local finished = HB.ReadField(o, "finished", "boolean")
		if not (text and finished ~= nil) then whole = false end
		if text then out[#out + 1] = { text = text, finished = finished == true } end
	end
	return out, whole
end

-- the quest's title, or "quest <id>"
function T.Title(questID)
	return HB.Str(HB.Call(C_QuestLog.GetTitleForQuestID, questID)) or ("quest " .. questID)
end
