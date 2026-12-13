-- Test registration and shared setup. Loaded after the addon, before a test file.
TEST_NAMES, TEST_FNS = {}, {}
function reloadAddonFile(name)
	local f = assert(loadstring(ADDON_SOURCE[name], "@" .. name))
	f("HaploBox")
end

-- /reload: every addon file runs again in TOC order with fresh locals and frames,
-- then the game loads the saved variables (HaploBoxDB, HaploBoxTeam: kept, as in
-- the game) and logs in; then `seconds` pass (default 5). Pending timers are
-- dropped. hooksecurefunc hooks from the first load stay on the stubs (the game
-- would drop them).
function reloadUI(seconds)
	clearEvents()
	W.timers = {}
	for _, name in ipairs(ADDON_FILES) do reloadAddonFile(name) end
	HB = HaploBox
	fire("ADDON_LOADED", "HaploBox")
	fire("PLAYER_LOGIN")
	advance(seconds or 5)
end

function test(name, fn)
	TEST_NAMES[#TEST_NAMES + 1] = name
	TEST_FNS[#TEST_FNS + 1] = fn
end

function eq(actual, expected, what)
	if actual ~= expected then
		error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
	end
end

-- numbers equal but for float rounding
function near(a, b, what) assert(math.abs(a - b) < 1e-6, what .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end

HB = HaploBox

-- Loads the saved variables and logs in, as the game does.
LAYOUT_KEYS = { "partyPos", "leadPos", "decursePos", "teamBuffsPos", "teamDebuffsPos", "teamW", "teamRowH", "teamMiniW", "teamMiniH", "teamRaidW", "teamRaidH",
	"teamSimpleW", "teamSimpleH", "meterPos1", "meterPos2", "meterPos3", "meterW1", "meterW2", "meterW3",
	"meterRows1", "meterRows2", "meterRows3", "meterDock1", "meterDock2", "meterDock3", "partyScale", "decurseSize", "decurseVertical", "bagsPos", "bankPos", "bagBarPos", "itemSearchPos", "cheapestPos", "loadoutPos", "chatCopyPos", "owClockPos", "owAddonsPos", "owCharacterPos", "owSpellbookPos", "owInspectPos",
	"ufPlayerPos", "ufPetPos", "ufTargetPos", "ufTargetTargetPos", "ufFocusPos", "buffsPos", "debuffsPos", "xpBarPos", "repBarPos", "flightBarPos", "questTrackerPos", "wmPos", "ufResourcesPos", "minimapPos", "minimapSize",
	"abPosmain", "abPosbottomleft", "abPosbottomright", "abPosright", "abPosleft", "abPosbar5", "abPosbar6", "abPosbar7", "abPosstance", "abPospet", "abPosvehicle" }
-- this character's view as the button sets it: the Main view (true) or the Follower view
function setMainView(main)
	if HB.Profiles.IsMainView() ~= main then HB.ToggleMainView() end
end

function login(db, team)
	-- tests written before the starter profiles per role: none unless asked for
	if db and db.profilesSeeded == nil then db.profilesSeeded = true end
	-- tests written before the standard Main layout: an empty one unless given
	if db then
		db.layouts = db.layouts or {}
		db.layouts.main = db.layouts.main or {}
	end
	-- frame positions and sizes given with the settings: in every layout, so whichever
	-- one this window uses has them
	if db then
		for _, k in ipairs(LAYOUT_KEYS) do
			if db[k] ~= nil then
				db.layouts = db.layouts or {}
				for _, kind in ipairs({ "main", "tank", "healer", "dps" }) do
					db.layouts[kind] = db.layouts[kind] or {}
					db.layouts[kind][k] = CopyTable({ db[k] })[1]
				end
			end
		end
	end
	HaploBoxDB, HaploBoxTeam = db, team
	fire("ADDON_LOADED", "HaploBox")
	fire("PLAYER_LOGIN")
	advance(5)
	W.sent, W.printed = {}, {}
end

-- A party of the leader Haplo (this toon unless W.me says otherwise) and followers.
function party(...)
	W.units = {}
	for i, name in ipairs({ ... }) do W.units["party" .. i] = name end
end

function standardTeam(leader)
	return {
		leader = leader or "Haplo",
		order = { "Haplo", "Elya", "Nyra" },
		roles = { Haplo = "tank", Elya = "healer", Nyra = "dps" },
	}
end

-- an addon message from another toon
function addon(sender, msg, channel)
	fire("CHAT_MSG_ADDON", "HaploBox", msg, channel or "PARTY", sender)
end

-- Quests to take: each row is a quest's fields; it is given by its own NPC standing a
-- little east of the player (row i: 6 yards per step). Numbers QuestieDB reads as 0 when
-- missing are filled in here. The player: level 10, Human (race 1), Mage.
local QUEST_KEYS = { name = 1, startedBy = 2, finishedBy = 3, requiredLevel = 4, questLevel = 5, requiredRaces = 6,
	requiredClasses = 7, objectives = 10, sourceItemId = 11, preQuestGroup = 12, preQuestSingle = 13, exclusiveTo = 16,
	requiredSkill = 18, requiredMinRep = 19, requiredMaxRep = 20, requiredSourceItems = 21, nextQuestInChain = 22,
	questFlags = 23, specialFlags = 24, parentQuest = 25, breadcrumbForQuestId = 27, requiredSpell = 30,
	requiredSpecialization = 31, requiredMaxLevel = 32, availableUntilCompleted = 33, availableStartingWith = 34,
	requiredRanks = 35, disabledByQuest = 36, objectivesText = 8, zoneOrSort = 17, reputationReward = 26, breadcrumbs = 28 }
local NUMBER_FIELDS = { "requiredLevel", "questLevel", "requiredRaces", "requiredClasses", "nextQuestInChain", "zoneOrSort",
	"specialFlags", "parentQuest", "breadcrumbForQuestId", "requiredSpell", "requiredSpecialization", "requiredMaxLevel",
	"availableUntilCompleted", "availableStartingWith", "disabledByQuest", "sourceItemId" }
-- A row may name its givers (givers: { { spawns, friendly } }, each its own NPC) or a
-- starting item dropped by an NPC (drop = true) instead of the one giver; flags: the
-- quest's QuestieDB flags (2: it starts for the whole group).
local STARTER_FIELDS = { id = true, givers = true, drop = true, flags = true }
-- opts: contract (questieDB's), npcs (more NPCs: id -> { name, spawns }), zones (QuestieDB's
-- AreaID -> UiMapID tables; default: area 12 is map 1429)
function giverDB(rows, opts)
	opts = opts or {}
	local flags, fields, npcs, items = {}, {}, {}, {}
		for i, row in ipairs(rows) do
			local giver = 9000 + i
			local here = { [12] = { { 50 + 0.2 * i, 50 } } }
			local starters = { { giver } }
			if row.givers then
				starters[1] = {}
				for k, def in ipairs(row.givers) do
					local id = 20000 + i * 100 + k
					starters[1][k] = id
					npcs[id] = { name = def.name or ("Giver " .. i .. "." .. k), spawns = def.spawns or here, friendlyToFaction = def.friendly }
				end
			elseif row.drop then
				starters = { {}, {}, { 7000 + i } }
				items[7000 + i] = { name = "Letter " .. i, npcDrops = { 9500 + i } }
				npcs[9500 + i] = { name = "Dropper " .. i, spawns = { [12] = { { 50 + 0.2 * i, 51 } } } }
			else
				npcs[giver] = { name = "Giver " .. i, spawns = here }
			end
			flags[row.id] = row.flags or 0
			local f = { name = row.name or ("Quest " .. row.id), startedBy = starters, finishedBy = { {} }, objectives = {} }
			for _, k in ipairs(NUMBER_FIELDS) do f[k] = 0 end
			for k, v in pairs(row) do if not STARTER_FIELDS[k] then f[k] = v end end
			fields[row.id] = f
		end
		for id, def in pairs(opts.npcs or {}) do npcs[id] = def end
		questieDB(flags, nil, fields, {
			keys = QUEST_KEYS, races = { [1] = 1, [4] = 8 }, contract = opts.contract, Npc = npcs, Item = items,
			zones = opts.zones or { base = "return { [12] = 1429 }", over = "return {}" },
		})
end

-- shows and hides run OnShow and OnHide, as in the game
function liveShowHide()
	local meta = getmetatable(UIParent)
	local base = meta.__index
	local show, hide = base(UIParent, "Show"), base(UIParent, "Hide")
	-- a frame's shown children become visible or hidden with it
	local function run(self, k)
		if self.scripts and self.scripts[k] then self.scripts[k](self) end
		for _, fn in ipairs((self.hooks or {})[k] or {}) do fn(self) end
		for kid in pairs(frameKids[self] or {}) do
			if rawget(kid, "shown") ~= false then run(kid, k) end
		end
	end
	local live = {
		Show = function(self) local was = self.shown ~= false show(self) if not was then run(self, "OnShow") end end,
		Hide = function(self) local was = self.shown ~= false hide(self) if was then run(self, "OnHide") end end,
	}
	live.SetShown = function(self, on) if on then live.Show(self) else live.Hide(self) end end
	meta.__index = function(t, k) return live[k] or base(t, k) end
end
