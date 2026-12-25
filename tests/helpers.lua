-- Test registration and shared setup. Loaded after the addon, before a test file.
TEST_NAMES, TEST_FNS = {}, {}
function reloadAddonFile(name)
	local f = assert(loadstring(ADDON_SOURCE[name], "@" .. name))
	f("HaploBox")
end

local loggedIn = false
local function reloadFiles()
	clearEvents()
	W.timers, W.tickers = {}, {}
	for _, name in ipairs(ADDON_FILES) do reloadAddonFile(name) end
	HB = HaploBox
end

-- /reload: every addon file runs again in TOC order with fresh locals and frames,
-- then the game loads the saved variables (HaploBoxDB, HaploBoxTeam: kept, as in
-- the game) and logs in; then `seconds` pass (default 5). Pending timers and
-- tickers are dropped. hooksecurefunc hooks from the first load stay on the stubs
-- (the game would drop them).
function reloadUI(seconds)
	reloadFiles()
	fire("ADDON_LOADED", "HaploBox")
	fire("PLAYER_LOGIN")
	advance(seconds or 5)
end

function test(name, fn)
	TEST_NAMES[#TEST_NAMES + 1] = name
	TEST_FNS[#TEST_FNS + 1] = fn
end

-- Runs test i: false when it passed, else why. An error that reached the game's error
-- handler fails it too, so an error a handler caught cannot pass unseen; a test that
-- causes one on purpose takes it out of W.reported.
function runTest(i)
	local ok, e = pcall(TEST_FNS[i])
	if not ok then return tostring(e) end
	if W.reported[1] then return "error reported: " .. W.reported[1] end
	return false
end

function eq(actual, expected, what)
	if actual ~= expected then
		error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
	end
end

-- numbers equal but for float rounding
function near(a, b, what) assert(math.abs(a - b) < 1e-6, what .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
-- a stored colour ({ r, g, b, ... }) against r, g, b
function sameColor(c, r, g, b) return c and math.abs(c[1] - r) < 1e-6 and math.abs(c[2] - g) < 1e-6 and math.abs(c[3] - b) < 1e-6 end

HB = HaploBox

-- Loads the saved variables and logs in, as the game does.
LAYOUT_KEYS = { "partyPos", "leadPos", "decursePos", "teamBuffsPos", "teamDebuffsPos", "teamW", "teamRowH", "teamMiniW", "teamMiniH", "teamRaidW", "teamRaidH",
	"teamSimpleW", "teamSimpleH", "meterPos1", "meterPos2", "meterPos3", "meterW1", "meterW2", "meterW3",
	"meterRows1", "meterRows2", "meterRows3", "meterDock1", "meterDock2", "meterDock3", "partyScale", "decurseSize", "decurseVertical", "bagsPos", "bankPos", "bagBarPos", "itemSearchPos", "cheapestPos", "loadoutPos", "trainingRanksPos", "chatCopyPos", "errorsPos", "errorsCounterPos",
	"ufPlayerPos", "ufPetPos", "ufTargetPos", "ufTargetTargetPos", "ufFocusPos", "buffsPos", "debuffsPos", "xpBarPos", "repBarPos", "flightBarPos", "questTrackerPos", "guideWindowPos", "guideArrowPos", "wmPos", "ufResourcesPos", "minimapPos", "minimapSize",
	"abPosmain", "abPosbottomleft", "abPosbottomright", "abPosright", "abPosleft", "abPosbar5", "abPosbar6", "abPosbar7", "abPosstance", "abPospet", "abPosvehicle" }
-- this character's view as the button sets it: the Main view (true) or the Follower view
function setMainView(main)
	if HB.Profiles.IsMainView() ~= main then HB.ToggleMainView() end
end

function login(db, team)
	-- tests written before the starter profiles per role: none unless asked for
	local prep = type(db) == "table"   -- a damaged saved root is passed on as it is
	if prep and db.profilesSeeded == nil then db.profilesSeeded = true end
	-- tests written before the standard Main layout: an empty one unless given
	if prep then
		db.layouts = db.layouts or {}
		db.layouts.main = db.layouts.main or {}
	end
	-- frame positions and sizes given with the settings: in every layout, so whichever
	-- one this window uses has them
	if prep then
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
	-- a second login in one test is a /reload: the game sends ADDON_LOADED once per load
	if loggedIn then reloadFiles() end
	loggedIn = true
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
-- opts: contract (questieDB's), npcs (more NPCs: id -> { name, spawns }), items (more items:
-- id -> { name, npcDrops }), zones (QuestieDB's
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
		for id, def in pairs(opts.items or {}) do items[id] = def end
		questieDB(flags, nil, fields, {
			keys = QUEST_KEYS, races = { [1] = 1, [2] = 2, [4] = 8 }, contract = opts.contract, Npc = npcs, Item = items,
			zones = opts.zones or { base = "return { [12] = 1429 }", over = "return {}" },
		})
end

-- A world map canvas that behaves as Forever's: adding calls OnAdded only, removing calls
-- RemoveAllData then OnRemoved; pins kept per template, each with its template's mixin
-- (<name>Template -> <name>Mixin); the canvas wires a new pin's OnEnter and OnLeave to the
-- mixin's OnMouseEnter and OnMouseLeave. Acquiring a pin sets its mouse pass-through
-- (MapCanvasPinMixin:CheckMouseButtonPassthrough), a protected call: refused in combat.
function mapCanvas(mapID)
	local map = { providers = {}, pins = {}, shown = true, mapID = mapID or 1429 }
	function map:AddDataProvider(p) self.providers[p] = true p:OnAdded(self) end
	function map:RemoveDataProvider(p) p:RemoveAllData() self.providers[p] = nil p:OnRemoved(self) end
	function map:GetMapID() return self.mapID end
	function map:IsShown() return self.shown end
	function map:AcquirePin(template)
		if W.combat then error("SetPassThroughButtons on a protected frame in combat", 2) end
		local pin = Mixin(CreateFrame("Frame"), _G[(template:gsub("Template$", "Mixin"))] or {})
		pin.template = template
		pin.icon = pin:CreateTexture()
		pin:SetScript("OnEnter", pin.OnMouseEnter)
		pin:SetScript("OnLeave", pin.OnMouseLeave)
		pin.SetPosition = function(p, x, y) p.x, p.y = x, y end
		pin.UseFrameLevelType = function(p, level) p.levelType = level end
		if pin.OnLoad then pin:OnLoad() end
		self.pins[#self.pins + 1] = pin
		return pin
	end
	function map:RemoveAllPinsByTemplate(template)
		for i = #self.pins, 1, -1 do if self.pins[i].template == template then table.remove(self.pins, i) end end
	end
	function map:Refresh() for p in pairs(self.providers) do p:RefreshAllData() end end
	return map
end

-- A HaploBox window (HB.Unlock.Window) that is open: a drag saves its top-left corner
-- in HB.layout[key], a hide while held saves nothing, Esc closes it, and while open it
-- moves to the place a new layout gives it.
function checkWindowDrag(w, key)
	w.GetLeft = function() return 100 end
	w.GetBottom = function() return 200 end
	w.GetWidth = function() return 300 end
	w.GetHeight = function() return 150 end
	w.scripts.OnDragStart(w)
	w.scripts.OnDragStop(w)
	eq(HB.layout[key][1] .. "," .. HB.layout[key][2], "100,350", "top-left corner saved")
	HB.layout[key] = nil
	w.scripts.OnDragStart(w)
	w:Hide()
	for _, fn in ipairs(w.hooks and w.hooks.OnHide or {}) do fn(w) end   -- as the game runs it
	w.scripts.OnDragStop(w)
	eq(HB.layout[key], nil, "closed while held: nothing saved")
	local esc = false
	for _, n in ipairs(UISpecialFrames) do if n == w:GetName() then esc = true end end
	eq(esc, true, "Esc closes it")
	w:Show()
	w.scripts.OnDragStart(w)
	HB.Profiles.PutLayout(HB.Profiles.LayoutKind(), { [key] = { 120, 640 } })
	local p = w.point
	eq(p[1] .. "," .. p[4] .. "," .. p[5], "TOPLEFT,120,640", "an open window follows a layout change")
	w.scripts.OnDragStop(w)
	eq(HB.layout[key][1] .. "," .. HB.layout[key][2], "120,640", "a drag held through the change saves nothing")
end

function clickPopup(button)  -- 1 = Accept, 2 = Decline
	HaploBox.Test.Answer(button == 1)
end

-- Kilobytes Lua allocates running fn n times, with the collector stopped.
function allocatedKB(fn, n)
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	for _ = 1, n do fn() end
	local kb = collectgarbage("count") - before
	collectgarbage("restart")
	return kb
end

-- HaploBox's own quest facts (QuestFacts.lua) read from these tables instead of
-- GuideFacts.lua's, from the next call on
function ownFacts(tables)
	HaploBox.GuideFacts = function() return tables end
	reloadAddonFile("QuestFacts.lua")
end

-- walked cells as the guide recorder keeps their directions (no build or day): each walk a
-- list of cells { ax, ay } stepped through in order
function walkedCells(walks)
	local cells = {}
	for _, walk in ipairs(walks) do
		for i, a in ipairs(walk) do
			local key = a[1] .. ":" .. a[2]
			cells[key] = cells[key] or 0
			local b = walk[i + 1]
			if b then
				local bit = HB.WalkGraph.DIRS[(b[1] - a[1]) .. ":" .. (b[2] - a[2])]
				if not HB.QuestDB.HasBit(cells[key], bit) then cells[key] = cells[key] + bit end
			end
		end
	end
	return cells
end

-- walks (lists of { ax, ay } cells) saved as today's walked cells on continent 0
function walkedGround(walks)
	local cells = {}
	for key, mask in pairs(walkedCells(walks)) do cells[key] = mask + 256 + 65536 * math.floor(time() / 86400) end
	HaploBoxDB.guideRecords = { v = 1, builds = { "1.60.1.71542" }, quests = {}, npcs = {}, objects = {}, cells = { [0] = cells } }
end

-- a straight run of cells from a to b (one row, column or diagonal)
function cellRun(a, b)
	local out, dx, dy = {}, b[1] - a[1], b[2] - a[2]
	local n = math.max(math.abs(dx), math.abs(dy))
	for i = 0, n do out[#out + 1] = { a[1] + (n > 0 and math.floor(dx / n * i) or 0), a[2] + (n > 0 and math.floor(dy / n * i) or 0) } end
	return out
end
