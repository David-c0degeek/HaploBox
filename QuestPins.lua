-- Quest pins on the minimap and, switched on, the world map: where the quests in the
-- log need you (their mobs, objects, item drops and places), once a quest is complete,
-- where it is turned in, who gives the quests this toon can take (HB.QuestTargets) and,
-- each switched on its own, town services such as innkeepers (HB.TownServices). From the
-- quest targets (HB.QuestTargets): the places are read once per quest, a quest log
-- change only says which are still needed, and drawing reads neither. The minimap
-- maths are the gathering pins' (HB.MinimapMath), with the same square-corner rule. The
-- world map gets the same points through its own data provider (the map canvas draws
-- them when it shows or changes map), on every map that holds their place: the zone's
-- own, the maps beside it and the continent and world maps above it.
-- On the leader a pin also lists the toons that still need its objective (from their
-- quest reports, HB.TeamQuests), and an objective the leader finished stays, dimmed,
-- while a toon still needs it.
local HB = HaploBox

-- how the fade sliders show their values
local function inYards(v) return v .. " yd" end
local function percent(v) return math.floor(v * 100 + 0.5) .. "%" end

-- one town kind per profession (HB.TownServices.Professions): kind, switch, what the
-- tooltip calls it
local TRAINERS = {}
for _, p in ipairs(HB.TownServices.Professions()) do
	TRAINERS[#TRAINERS + 1] = { "trainer:" .. p, "questPinTrainer" .. (p:gsub(" ", "")), p .. " trainer", profession = p }
end
local function withTrainers(defaults)
	for _, t in ipairs(TRAINERS) do defaults[t[2]] = false end
	return defaults
end
local trainerOptions = {}
for _, t in ipairs(TRAINERS) do
	trainerOptions[#trainerOptions + 1] = { t[2], "toggle", t.profession,
		help = "On an English game client only: QuestieDB names them in the client's language." }
end

local M = HB.NewModule("questpins", {
	shortTitle = "Quest pins",
	title = "Quest pins on the minimap and world map",
	help = "Your quests' mobs, objects, turn-ins, the givers of quests you can take and town services show on the minimap and, switched on, the world map.",
	defaults = withTrainers({
		questPinObjectives = true,
		questPinTurnIns = true,
		questPinGivers = true,
		questPinTeam = true,   -- leader: which toons still need an objective
		questPinWorldMap = false,   -- until checked in game in combat
		questPinWideMaps = true,
		questPinLowLevel = "game",
		questPinLevelOffset = "7",
		questPinMinLevel = "1",
		questPinMaxLevel = "60",
		questPinRepeatable = true,
		questPinPvP = true,
		questPinDungeon = true,
		questPinRaid = true,
		questPinInnkeeper = true,
		questPinFlightMaster = true,
		questPinMailbox = true,
		questPinMeetingStone = true,
		questPinBanker = false,
		questPinAuctioneer = false,
		questPinRepair = false,
		questPinStableMaster = false,
		questPinBattlemaster = false,
		questPinSpiritHealer = false,
		questPinClassTrainer = false,
		questPinWeaponMaster = false,
		questPinPortalTrainer = false,
		questPinRidingTrainer = false,
		questPinFood = false,
		questPinDrink = false,
		questPinPetFood = false,
		questPinAmmo = false,
		questPinReagents = false,
		questPinPoisons = false,
		questPinTradeGoods = false,
		questPinBags = false,
		questPinPotions = false,
		questPinGeneralGoods = false,
		questPinQuartermaster = false,
		questPinEdge = true,
		questPinFadeFar = true,
		questPinFadeNear = true,
		questPinFadeFrom = 200,
		questPinFadeNearYards = 50,
		questPinFadeNearLevel = 0.5,
		questPinMinimapScale = 1,
		questPinMinimapTownScale = 1,
		questPinMapScale = 1,
		questPinMapTownScale = 1,
		questPinMinimap = true,
		questPinMapButton = true,
	}),
	options = {
		quests = {
			{ "questPinObjectives", "toggle", "Objectives (mobs, objects, item drops, places)" },
			{ "questPinTurnIns", "toggle", "Turn-ins of complete quests" },
			{ "questPinGivers", "toggle", "Quest givers of quests you can take",
				help = "From QuestieDB: your level, race, class and the quests you have done. A quest that also needs a profession or reputation is left out; a seasonal event's quests show while the event runs (Seasonal events)." },
			{ "questPinLowLevel", "cycle", "Quests to take by level", choices = { "game", "all", "offset", "range" },
				text = { game = "up to the game's grey", all = "all lower ones too", offset = "some levels under mine", range = "a level range" },
				help = "As in Questie. Grey quests show with a grey mark." },
			{ "questPinLevelOffset", "cycle", "Levels under mine", choices = { "3", "5", "7", "10", "15" }, range = { 1, 80 } },
			{ "questPinMinLevel", "cycle", "Level range from", choices = { "1", "10", "20", "30", "40", "50", "60" }, range = { 1 } },
			{ "questPinMaxLevel", "cycle", "Level range to", choices = { "10", "20", "30", "40", "50", "60", "70", "80" }, range = { 1 } },
			{ "questPinRepeatable", "toggle", "Quests that can be done again" },
			{ "questPinPvP", "toggle", "PvP quests", help = "Left out only when the game says a quest is one." },
			{ "questPinDungeon", "toggle", "Dungeon quests", help = "Left out only when the game says a quest is one." },
			{ "questPinRaid", "toggle", "Raid quests", help = "Left out only when the game says a quest is one." },
			{ "questPinEdge", "toggle", "Pins beyond the minimap float on its edge" },
			{ "questPinFadeFar", "toggle", "Fade pins far away", help = "As Questie: from the distance below, gone 100 yards later." },
			{ "questPinFadeFrom", "slider", "Fade from", range = { 100, 1000 }, step = 10, format = inYards },
			{ "questPinFadeNear", "toggle", "Fade pins over you", help = "As Questie: within the distance below, down to the level below at your spot." },
			{ "questPinFadeNearYards", "slider", "Fade over you within", range = { 0, 200 }, step = 5, format = inYards },
			{ "questPinFadeNearLevel", "slider", "Fade over you down to", range = { 0.1, 1 }, step = 0.1, format = percent },
			{ "questPinMinimapScale", "scale", "Quest pin size on the minimap", range = { 0.5, 2 } },
			{ "questPinMinimapTownScale", "scale", "Town pin size on the minimap", range = { 0.5, 2 } },
			{ "questPinMapScale", "scale", "Quest pin size on the world map", range = { 0.5, 2 } },
			{ "questPinMapTownScale", "scale", "Town pin size on the world map", range = { 0.5, 2 } },
			{ "questPinMinimap", "toggle", "On the minimap" },
			{ "questPinMapButton", "toggle", "A button on the world map", help = "Left click: the world map pins on or off. Right click: Questie's quick menu of pin kinds." },
			{ "questPinWorldMap", "toggle", "Also on the world map",
				help = "The same pins on the world map: on the zone's map and the maps beside and above it. Not yet checked in the game in combat: switch it on to try it." },
			{ "questPinWideMaps", "toggle", "Also on continent and world maps", help = "Smaller there." },
			{ "questPinTeam", "toggle", "Which toons still need each objective", who = "leader",
				help = "An objective you finished stays, dimmed, while a toon still needs it or its progress is not known." },
		},
		town = {
			{ "questPinInnkeeper", "toggle", "Innkeepers" },
			{ "questPinFlightMaster", "toggle", "Flight masters" },
			{ "questPinMailbox", "toggle", "Mailboxes", help = "On an English game client only: QuestieDB names them in the client's language." },
			{ "questPinMeetingStone", "toggle", "Meeting stones", help = "On an English game client only: QuestieDB names them in the client's language." },
			{ "questPinBanker", "toggle", "Bankers" },
			{ "questPinAuctioneer", "toggle", "Auctioneers" },
			{ "questPinRepair", "toggle", "Repairs" },
			{ "questPinStableMaster", "toggle", "Stable masters" },
			{ "questPinBattlemaster", "toggle", "Battlemasters" },
			{ "questPinSpiritHealer", "toggle", "Spirit healers" },
			{ "questPinClassTrainer", "toggle", "Your class trainers", help = "On an English game client only: QuestieDB names them in the client's language." },
			{ "questPinWeaponMaster", "toggle", "Weapon masters", help = "On an English game client only: QuestieDB names them in the client's language." },
			{ "questPinPortalTrainer", "toggle", "Portal trainers (Mages)", help = "On an English game client only: QuestieDB names them in the client's language." },
			{ "questPinRidingTrainer", "toggle", "Riding trainers", help = "On an English game client only: QuestieDB names them in the client's language." },
			{ "questPinFood", "toggle", "Food vendors", help = "What your level can eat." },
			{ "questPinDrink", "toggle", "Drink vendors", help = "What your level can drink." },
			{ "questPinPetFood", "toggle", "Pet food vendors", help = "What your pet eats, for your level. Needs a pet out." },
			{ "questPinAmmo", "toggle", "Ammo vendors", help = "Arrows and bullets your level can use." },
			{ "questPinReagents", "toggle", "Reagent vendors", help = "Vendors of any reagent, not only your class's." },
			{ "questPinPoisons", "toggle", "Poison vendors", help = "On an English game client only: QuestieDB names them in the client's language." },
			{ "questPinTradeGoods", "toggle", "Trade goods vendors" },
			{ "questPinBags", "toggle", "Bag vendors" },
			{ "questPinPotions", "toggle", "Potion vendors" },
			{ "questPinGeneralGoods", "toggle", "General goods vendors", help = "On an English game client only: QuestieDB names them in the client's language." },
			{ "questPinQuartermaster", "toggle", "Quartermasters", help = "Reputation, honor, battleground and cloth quartermasters. On an English game client only: QuestieDB names them in the client's language." },
		},
		trainers = trainerOptions,
	},
})

local T = HB.QuestTargets
local MM = HB.MinimapMath
local MAX_PINS = 100
local MINIMAP_PIN = 12   -- a minimap pin's size at scale 1
local EVERY = 0.2   -- seconds between redraws while there are points
-- the pictures, as Questie's kinds, from the game's own textures; blue: a quest that
-- can be done again
local LOOKS = {
	slay = { texture = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull" },
	loot = { texture = "Interface\\Cursor\\LootAll" },
	object = { texture = "Interface\\Cursor\\Interact" },
	talk = { texture = "Interface\\Cursor\\Speak" },
	event = { atlas = "QuestObjective" },
	available = { atlas = "QuestNormal" },
	repeatable = { atlas = "QuestNormal", blue = true },
	turnin = { atlas = "QuestTurnin" },
	repeatableTurnin = { atlas = "QuestTurnin", blue = true },
	grey = { atlas = "QuestNormal", grey = true },
	innkeeper = { texture = "Interface\\Cursor\\Innkeeper" },
	flightMaster = { texture = "Interface\\Cursor\\Taxi" },
	mailbox = { texture = "Interface\\Cursor\\Mail" },
	meetingStone = { texture = "Interface\\Icons\\INV_Misc_Rune_01" },
	banker = { texture = "Interface\\Icons\\INV_Misc_Bag_08" },
	auctioneer = { texture = "Interface\\Icons\\INV_Misc_Coin_01" },
	repair = { texture = "Interface\\Cursor\\Repair" },
	stableMaster = { texture = "Interface\\Icons\\Ability_Hunter_BeastTaming" },
	battlemaster = { texture = "Interface\\Icons\\INV_BannerPVP_01" },
	spiritHealer = { texture = "Interface\\Icons\\Spell_Holy_GuardianSpirit" },
	classTrainer = { texture = "Interface\\Cursor\\Trainer" },
	weaponMaster = { texture = "Interface\\Icons\\INV_Sword_04" },
	portalTrainer = { texture = "Interface\\Icons\\Spell_Arcane_PortalStormwind" },
	ridingTrainer = { texture = "Interface\\Icons\\Spell_Nature_Swiftness" },
	food = { texture = "Interface\\Icons\\INV_Misc_Food_14" },
	drink = { texture = "Interface\\Icons\\INV_Drink_07" },
	petFood = { texture = "Interface\\Icons\\Ability_Hunter_BeastTraining" },
	ammo = { texture = "Interface\\Icons\\INV_Ammo_Arrow_02" },
	reagents = { texture = "Interface\\Icons\\INV_Misc_Dust_02" },
	poisons = { texture = "Interface\\Icons\\Trade_BrewPoison" },
	tradeGoods = { texture = "Interface\\Icons\\INV_Fabric_Linen_01" },
	bags = { texture = "Interface\\Icons\\INV_Misc_Bag_09" },
	potions = { texture = "Interface\\Icons\\INV_Potion_51" },
	generalGoods = { texture = "Interface\\Cursor\\Buy" },
	quartermaster = { texture = "Interface\\Icons\\INV_Misc_Token_ArgentDawn" },
}
local PROFESSION_ICON = { Alchemy = "Trade_Alchemy", Blacksmithing = "Trade_BlackSmithing", Cooking = "INV_Misc_Food_15",
	Enchanting = "Trade_Engraving", Engineering = "Trade_Engineering", ["First Aid"] = "Spell_Holy_SealOfSacrifice",
	Fishing = "Trade_Fishing", Herbalism = "Trade_Herbalism", Leatherworking = "Trade_LeatherWorking", Mining = "Trade_Mining",
	Skinning = "INV_Misc_Pelt_Wolf_01", Tailoring = "Trade_Tailoring" }
for _, t in ipairs(TRAINERS) do
	LOOKS[t[1]] = { texture = "Interface\\Icons\\" .. PROFESSION_ICON[t.profession] }
end
-- the town services (HB.TownServices): kind, switch, what the tooltip calls it; the
-- kind is the look
local TOWN = {
	{ "innkeeper", "questPinInnkeeper", "Innkeeper" }, { "flightMaster", "questPinFlightMaster", "Flight master" },
	{ "mailbox", "questPinMailbox", "Mailbox" }, { "meetingStone", "questPinMeetingStone", "Meeting stone" },
	{ "banker", "questPinBanker", "Banker" }, { "auctioneer", "questPinAuctioneer", "Auctioneer" },
	{ "repair", "questPinRepair", "Repairs" }, { "stableMaster", "questPinStableMaster", "Stable master" },
	{ "battlemaster", "questPinBattlemaster", "Battlemaster" }, { "spiritHealer", "questPinSpiritHealer", "Spirit healer" },
	{ "classTrainer", "questPinClassTrainer", "Class trainer" },
	{ "weaponMaster", "questPinWeaponMaster", "Weapon master" },
	{ "portalTrainer", "questPinPortalTrainer", "Portal trainer" },
	{ "ridingTrainer", "questPinRidingTrainer", "Riding trainer" },
	{ "food", "questPinFood", "Food vendor" },
	{ "drink", "questPinDrink", "Drink vendor" },
	{ "petFood", "questPinPetFood", "Pet food vendor" },
	{ "ammo", "questPinAmmo", "Ammo vendor" },
	{ "reagents", "questPinReagents", "Reagent vendor" },
	{ "poisons", "questPinPoisons", "Poison vendor" },
	{ "tradeGoods", "questPinTradeGoods", "Trade goods" },
	{ "bags", "questPinBags", "Bag vendor" },
	{ "potions", "questPinPotions", "Potion vendor" },
	{ "generalGoods", "questPinGeneralGoods", "General goods" },
	{ "quartermaster", "questPinQuartermaster", "Quartermaster" },
}
-- QuestieDB's picture of a hidden objective (Questie's numbering): kill, loot, event,
-- object, talk, interact, mount up
local EXTRA = { [1] = "slay", [2] = "loot", [3] = "event", [4] = "object", [5] = "talk", [17] = "object", [19] = "event" }

-- a pin's texture as its look (pins are reused: every part is set each time)
local function paint(tex, look)
	local a = LOOKS[look]
	if a.atlas then tex:SetAtlas(a.atlas) else tex:SetTexture(a.texture) end
	tex:SetDesaturated(a.blue or a.grey or false)
	if a.blue then tex:SetVertexColor(0.45, 0.75, 1)
	elseif a.grey then tex:SetVertexColor(0.7, 0.7, 0.7)
	else tex:SetVertexColor(1, 1, 1) end
end

-- an objective's picture at one of its places: an item from an object shows the object
local function objectiveLook(rec, place)
	local kind = rec.entry.kind
	if kind == "creature" or kind == "killcredit" then return "slay" end
	if kind == "object" then return "object" end
	if kind == "item" or kind == "spell" then return place.kind == "object" and "object" or "loot" end
	if kind == "extra" then return EXTRA[rec.entry.icon] or "event" end
	return "event"
end

local points = {}   -- map -> { { x, y, kind, questID, label } }
local any = false
local pins = {}
local updater
local refresh, refreshMap, pinTooltip, nearby, placer

-- A toon's need for an objective (the game's row index) from its report to the
-- leader: its progress "3/10", "?" when not known, nil when done or not on the quest
-- (also with no report). Reports carry counts only: 0/0 proves nothing.
local function need(name, questID, index)
	local kind, q = HB.TeamQuests.State(name, questID)
	if kind == "unknown" then return "?" end
	if kind ~= "on" then return nil end
	local o = index and q.objectives and q.objectives[index]
	if not o or o.need == 0 then return "?" end
	if o.have >= o.need then return nil end
	return o.have .. "/" .. o.need
end

-- the name in its class colour, when the class is known
local function coloured(name)
	return HB.Style.ClassText(HB.ClassOf(name), HB.ShortName(name))
end

-- the toons that still need a record's objective: { "Elya 3/10", "Nyra ?" }
local function teamNeeds(team, rec, index)
	local out = {}
	for _, name in ipairs(team) do
		local n = need(name, rec.questID, index)
		if n then out[#out + 1] = coloured(name) .. " " .. n end
	end
	return out
end

-- the game's tags of the kinds a switch can leave out; a quest's tag is kept once the
-- game names it (an unknown one is asked again on the next build)
local TAG_SWITCH = { [41] = "questPinPvP", [81] = "questPinDungeon", [62] = "questPinRaid", [88] = "questPinRaid", [89] = "questPinRaid" }
-- the game's tag of a quest: { id, name }; a quest with none (or none readable yet) is
-- asked again later, as its data can come in after
local tags = {}
local function tagInfo(questID)
	local known = tags[questID]
	if known == nil or known.name == nil then   -- a name not readable yet is asked again
		local ok, info = pcall(C_QuestLog.GetQuestTagInfo, questID)
		local id = ok and HB.ReadField(info, "tagID", "number")
		if id then tags[questID] = { id = id, name = HB.ReadField(info, "tagName", "string") } end
	end
	return tags[questID]
end
local function tagOf(questID)
	local t = tagInfo(questID)
	return t and t.id
end

-- a quest's title with the game's tag after it: "Title (Dungeon)"
local function tagged(questID, title)
	local t = tagInfo(questID)
	return (title or "?") .. (t and t.name and t.name ~= "" and " (" .. t.name .. ")" or "")
end

-- whether a switch leaves this quest to take out (only a known category)
local function switchedOff(g)
	if g.repeatable and not HB.db.questPinRepeatable then return true end
	if HB.db.questPinPvP and HB.db.questPinDungeon and HB.db.questPinRaid then return false end
	local switch = TAG_SWITCH[tagOf(g.questID)]
	return switch ~= nil and not HB.db[switch]
end

-- the low-level choice as QuestTargets takes it
local function lowLevel()
	local d = HB.db
	return { kind = d.questPinLowLevel, offset = tonumber(d.questPinLevelOffset), min = tonumber(d.questPinMinLevel),
		max = tonumber(d.questPinMaxLevel) }
end

-- the points to show, from the targets, the live quest log and, on the leader, the
-- team's reports
local function build()
	local new, found = {}, false
	local names = {}   -- "kind:id" -> a giver's or turn-in's name, read once a build
	local function nameOf(p)
		local key = p.kind and p.id and (p.kind .. ":" .. p.id)
		if not key then return nil end
		if names[key] == nil then names[key] = HB.QuestDB.Name(p.kind, p.id) or false end
		return names[key] or nil
	end
	local function add(p, kind, look, questID, label, team, dim, title, level, uncertain)
		local list = new[p.map] or {}
		-- src: the place read for this objective or turn-in, kept while the quest stays;
		-- giver: who stands there (givers and turn-ins), for the tooltip
		list[#list + 1] = { x = p.x, y = p.y, kind = kind, look = look, questID = questID, label = label, team = team,
			dim = dim, src = p, title = title, level = level, uncertain = uncertain,
			giver = (kind == "available" or kind == "turnin") and nameOf(p) or nil }
		new[p.map] = list
		found = true
	end
	local reports = HB.GetModule("teamquests")
	local withTeam = HB.db.questPinTeam and HB.IAmLeader() and reports and reports.enabled
	local team = withTeam and HB.TeamMembersInGroup("any") or {}
	for _, quest in ipairs(T.Quests()) do
		if quest.complete and HB.db.questPinTurnIns then
			local again = HB.Readable(select(2, pcall(C_QuestLog.IsRepeatableQuest, quest.questID)), "boolean")
			local look = again and "repeatableTurnin" or "turnin"
			local level = #quest.turnIns > 0 and HB.QuestDB.Level(quest.questID) or 0
			local title = T.Title(quest.questID)
			for _, p in ipairs(quest.turnIns) do add(p, "turnin", look, quest.questID, "Turn in", nil, nil, title, level) end
		end
		if HB.db.questPinObjectives then
			for _, rec in ipairs(quest.records) do
				local row = T.ObjectiveRow(rec)
				local mine = not quest.complete and not (row and row.finished)
				local others = teamNeeds(team, rec, row and row.index)
				if mine or #others > 0 then
					local label = row and row.text or rec.name or "?"
					local title = T.Title(quest.questID)
					for _, p in ipairs(rec.pinPlaces) do
						add(p, "objective", objectiveLook(rec, p), quest.questID, label, others, not mine, title)
					end
				end
			end
		end
	end
	if HB.db.questPinGivers then
		for _, g in ipairs(T.Givers(lowLevel())) do
			if not switchedOff(g) then
				local label = g.level > 0 and ("Level " .. g.level) or "Quest"
				local look = g.grey and "grey" or g.repeatable and "repeatable" or "available"
				for _, p in ipairs(g.places) do
					add(p, "available", look, g.questID, label, nil, nil, g.title, g.level, g.uncertain)
				end
			end
		end
	end
	for _, list in ipairs({ TOWN, TRAINERS }) do
		for _, t in ipairs(list) do
			if HB.db[t[2]] then
				for _, p in ipairs(HB.TownServices.Places(t[1], build) or {}) do add(p, "town", t[1], nil, t[3], nil, nil, p.name) end
			end
		end
	end
	points, any = new, found
	if refresh then refresh() end
	if refreshMap then refreshMap() end
end

-- leaving a pin hides only a tooltip it still owns
local function hideTip(f) if GameTooltip and GameTooltip:GetOwner() == f then GameTooltip:Hide() end end

local function pin(i)
	if pins[i] then return pins[i] end
	local p = CreateFrame("Frame", nil, Minimap)
	p.onMinimap = true
	p.icon = HB.Style.Unsnapped(p:CreateTexture(nil, "OVERLAY"))   -- moves smoothly with the minimap
	p.icon:SetAllPoints()
	p:SetScript("OnEnter", pinTooltip)
	p:SetScript("OnLeave", hideTip)
	pins[i] = p
	return p
end

-- Questie's minimap fade at a distance in yards: from questPinFadeFrom to nothing 100
-- yards later, and within questPinFadeNearYards toward questPinFadeNearLevel at the
-- player (the far fade first where both apply, as Questie)
local function fade(yards)
	local db = HB.db
	if db.questPinFadeFar and yards > db.questPinFadeFrom then return 1 - math.min(100, yards - db.questPinFadeFrom) / 100 end
	local near, level = db.questPinFadeNearYards, db.questPinFadeNearLevel
	if db.questPinFadeNear and yards < near then return level + yards * (1 - level) / near end
	return 1
end

-- a minimap pin's side for its kind
local function pinSize(p)
	return MINIMAP_PIN * (p.kind == "town" and HB.db.questPinMinimapTownScale or HB.db.questPinMinimapScale)
end

-- another map's points count on the minimap within HereBeDragons' reach: east plus north
-- distance in yards on the player's map, so turning does not change them
local NEIGHBOUR_YARDS = 500

local candidates, candidateEntries = {}, {}   -- this redraw's minimap pins to be, from tables kept between redraws

local function consider(snap, p, x, y)
	local sx, sy = MM.ToOffset(snap.map, x, y, snap)
	local inside = sx and MM.Inside(sx, sy, snap.radius)
	if sx and (inside or HB.db.questPinEdge) then
		-- the real distance orders and fades; an edge pin only sits elsewhere
		local d = sx * sx + sy * sy
		local alpha = fade(math.sqrt(d) * snap.ypp)
		if alpha >= 0.01 then   -- faded to nothing (100 yards past questPinFadeFrom): not drawn
			if not inside then sx, sy = MM.Edge(sx, sy, snap.radius, pinSize(p)) end
			local n = #candidates + 1
			local e = candidateEntries[n] or {}
			candidateEntries[n], candidates[n] = e, e
			e.p, e.sx, e.sy, e.d, e.inside, e.alpha, e.x, e.y = p, sx, sy, d, inside, alpha, x, y
		end
	end
end

-- on the map before on the edge, quest points before town services, the nearest first
local function nearFirst(a, b)
	if a.inside ~= b.inside then return a.inside end
	local ta, tb = a.p.kind == "town", b.p.kind == "town"
	if ta ~= tb then return tb end
	return a.d < b.d
end

-- the points of the player's map, and the other maps' near it, on the visible minimap
-- and, floating, beyond its edge: on the map before on the edge (so a pin beside the
-- player is never pushed out by ones far off), then quest points before town services,
-- the nearest first
function refresh()
	local used = 0
	local snap = M.enabled and HB.db.questPinMinimap and any and Minimap and MM.Snapshot()
	if snap then
		wipe(candidates)
		for _, p in ipairs(points[snap.map] or {}) do consider(snap, p, p.x, p.y) end
		for from, list in pairs(points) do
			local place = from ~= snap.map and placer(from, snap.map)
			if place then
				for _, p in ipairs(list) do
					local x, y = place(p.x, p.y)
					if math.abs(x - snap.px) * snap.w + math.abs(y - snap.py) * snap.h < NEIGHBOUR_YARDS then consider(snap, p, x, y) end
				end
			end
		end
		table.sort(candidates, nearFirst)
		local through = HB.MinimapClickThrough and HB.MinimapClickThrough()
		for i = 1, math.min(#candidates, MAX_PINS) do
			local n = candidates[i]
			used = used + 1
			local f = pin(used)
			-- the pin's mapPos table is kept and filled again (a hidden pin is not followed)
			local at = f.mapPos or {}
			at.map, at.x, at.y, at.edge = snap.map, n.x, n.y, HB.db.questPinEdge
			f.questPoint, f.mapPos = n.p, at
			paint(f.icon, n.p.look)
			local size = pinSize(n.p)
			f:SetSize(size, size)
			f:SetAlpha((n.p.dim and 0.5 or 1) * n.alpha)
			f:ClearAllPoints()
			f:SetPoint("CENTER", Minimap, "CENTER", n.sx, n.sy)
			f:EnableMouse(not through)
			f:Show()
		end
		for _, e in ipairs(candidates) do e.p = nil end   -- the kept entries hold no point past this redraw
	end
	for i = used + 1, #pins do pins[i]:Hide() pins[i].questPoint = nil end
	-- a tooltip open on a pin is redrawn when the same objective's place changes data, and
	-- closes when the pin now shows another one or none
	local owner = GameTooltip and GameTooltip:GetOwner()
	for _, f in ipairs(pins) do
		local was, now = f.tipPoint, f.questPoint
		if f == owner and was and was ~= now then
			f.tipPoint = nil
			if now and now.src == was.src then pinTooltip(f) else GameTooltip:Hide() end
		elseif f == owner and was and select(2, nearby(f)) ~= f.tipKey then
			pinTooltip(f)   -- the same point, other pins near it (a zoom, a pin moved in or out)
		end
	end
	if updater then updater:SetShown(M.enabled and any and HB.db.questPinMinimap == true) end
end

-- ---------------------------------------------------------------- world map
local TEMPLATE = "HaploBoxQuestMapPinTemplate"   -- QuestPins.xml
local MAP_PIN = 14   -- its size
local MAP_MAX = 1500   -- pins on one map at most
local provider, onMap   -- the world map's data provider, and the map it is on

local worldMap = HB.WorldMapCanvas

-- A point of map from on map to, as a function (x, y) -> x, y on to, or false when to never
-- shows from. to above from (continent, world): the game's rectangle of from on to.
-- Otherwise both maps through world positions, each sampled inside itself, on the same
-- continent only.
local placers = {}   -- "from>to" -> function or false
local worlds = {}    -- map -> its map-to-world transform, or false

local function mapField(id, key)
	local ok, info = pcall(C_Map.GetMapInfo, id)
	return ok and HB.ReadField(info, key, "number") or nil
end

local function above(top, id)
	for _ = 1, 20 do
		id = mapField(id, "parentMapID")
		if not id or id == 0 then return false end
		if id == top then return true end
	end
	return false
end

-- world = o + x * (ex - o) + y * (ey - o), from the map's corners (0, 0), (1, 0), (0, 1)
local function toWorld(id)
	if worlds[id] ~= nil then return worlds[id] end
	local s = {}
	for i, v in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 } }) do
		local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, id, CreateVector2D(v[1], v[2]))
		cont = ok and HB.Readable(cont, "number")
		local x, y = ok and HB.ReadField(pos, "x", "number"), ok and HB.ReadField(pos, "y", "number")
		if not (cont and x and y) or (s[1] and s[1].cont ~= cont) then s = nil break end
		s[i] = { cont = cont, x = x, y = y }
	end
	local w = false
	if s then
		w = { cont = s[1].cont, ox = s[1].x, oy = s[1].y, xx = s[2].x - s[1].x, xy = s[2].y - s[1].y,
			yx = s[3].x - s[1].x, yy = s[3].y - s[1].y }
		w.det = w.xx * w.yy - w.yx * w.xy
		if w.det == 0 then w = false end   -- a map with no extent places nothing
	end
	worlds[id] = w
	return w
end

function placer(from, to)
	local key = from .. ">" .. to
	if placers[key] ~= nil then return placers[key] end
	local p = false
	if above(to, from) then
		local ok, l, r, t, b = pcall(C_Map.GetMapRectOnMap, from, to)
		l, r = ok and HB.Readable(l, "number"), ok and HB.Readable(r, "number")
		t, b = ok and HB.Readable(t, "number"), ok and HB.Readable(b, "number")
		if l and r and t and b then p = function(x, y) return l + x * (r - l), t + y * (b - t) end end
	else
		local s, m = toWorld(from), toWorld(to)
		local det = s and m and s.cont == m.cont and m.det
		if det then
			p = function(x, y)
				local dx = s.ox + x * s.xx + y * s.yx - m.ox
				local dy = s.oy + x * s.xy + y * s.yy - m.oy
				return (dx * m.yy - dy * m.yx) / det, (dy * m.xx - dx * m.xy) / det
			end
		end
	end
	placers[key] = p
	return p
end

-- the pin size on a map: smaller on the continent and world maps; nil when they are
-- switched off
local function sizeOn(mapID)
	local kind, types = mapField(mapID, "mapType"), Enum.UIMapType
	local k = 1
	if kind == types.Continent then k = 0.9 elseif kind == types.World or kind == types.Cosmic then k = 0.85 end
	if k < 1 and not HB.db.questPinWideMaps then return nil end
	return MAP_PIN * k
end

-- the world map's pins now drawn by the provider
local drawn = {}

-- how near another pin's place must be to share a pin's tooltip (Questie's cluster, on the
-- place's own map, 0-1): 1 hundredth on a zone map, 4 on a continent, 6 on the world; on
-- the minimap half a hundredth, less zoomed in
-- blizzard: minimap-frame
local function reach(onMinimap)
	if onMinimap then
		local ok, zoom = pcall(Minimap.GetZoom, Minimap)
		zoom = ok and HB.Readable(zoom, "number") or 0
		return 0.005 / (1 + zoom)
	end
	local map = worldMap()
	local id = map and map:GetMapID()
	local kind, types = id and mapField(id, "mapType"), Enum.UIMapType
	if kind == types.Continent then return 0.04 end
	if kind == types.World or kind == types.Cosmic then return 0.06 end
	return 0.01
end

local KIND_TEXT = { available = "(Available)", repeatable = "(Repeatable)", grey = "(Available)", turnin = "(Complete)",
	repeatableTurnin = "(Complete)" }

-- the game's colour for a quest of this level against the toon's
local function difficulty(level)
	local ok, c = pcall(GetQuestDifficultyColor, level)
	c = ok and HB.Readable(c, "table")
	local r, g, b = c and HB.ReadField(c, "r", "number"), c and HB.ReadField(c, "g", "number"), c and HB.ReadField(c, "b", "number")
	if r and g and b then return r, g, b end
	return 1, 1, 1
end

-- the points of the shown pins near a hovered one (its own first), and a key that changes
-- when they do
function nearby(hovered)
	local h = hovered.questPoint
	local d = reach(hovered.onMinimap)
	local out, key = {}, {}
	for _, f in ipairs(hovered.onMinimap and pins or drawn) do
		local q = f.questPoint
		if q and (f == hovered or (f:IsShown() and q.src.map == h.src.map
			and math.max(math.abs(q.src.x - h.src.x), math.abs(q.src.y - h.src.y)) < d)) then
			out[#out + 1] = q
			key[#key + 1] = tostring(q)
		end
	end
	return out, table.concat(key, " ")
end

-- Questie's Shift details under a giver's or turn-in's quest: the objective text, the
-- instance of a dungeon or raid quest, reputation rewards, the next quests in its chain
-- and its breadcrumbs, each that this toon may take
local INDENT = "    "
local function questList(head, list)
	if #list == 0 then return end
	GameTooltip:AddLine(INDENT .. head, 0.86, 0.86, 0.86)
	for _, n in ipairs(list) do
		local r, g, b = difficulty(n.level or 0)
		GameTooltip:AddLine(INDENT .. "  [" .. ((n.level or 0) > 0 and n.level or "?") .. "] " .. n.title, r, g, b)
	end
end

-- what the game says a quest in the log rewards: experience (not at the level cap) and
-- money; nothing for a quest not in the log, which the game does not answer for
-- blizzard: quest-rewards
local function rewards(questID)
	if (T.LogIndex(questID) or 0) == 0 then return end
	local parts = {}
	local xp = not HB.AtMaxLevel() and HB.Read("number", GetQuestLogRewardXP, questID)
	if xp and xp > 0 then parts[#parts + 1] = xp .. " xp" end
	local money = HB.Read("number", GetQuestLogRewardMoney, questID)
	local coins = money and money > 0 and HB.Read("string", GetMoneyString, money)
	if coins then parts[#parts + 1] = coins end
	if #parts > 0 then GameTooltip:AddLine(INDENT .. table.concat(parts, ", "), 0.86, 0.86, 0.86) end
end

local function shiftDetails(questID)
	rewards(questID)
	local d = HB.QuestDB.Details(questID)
	if not d then return end
	for _, l in ipairs(d.text) do GameTooltip:AddLine(INDENT .. l, 0.86, 0.86, 0.86, true) end
	local kind = TAG_SWITCH[tagOf(questID)]
	if (kind == "questPinDungeon" or kind == "questPinRaid") and d.zone > 0 then
		local place = HB.Read("string", C_Map.GetAreaInfo, d.zone)
		if place then GameTooltip:AddLine(INDENT .. "Instance: " .. place, 0.7, 0.7, 0.7) end
	end
	for _, r in ipairs(d.reputation) do
		local faction = HB.Call(C_Reputation and C_Reputation.GetFactionDataByID, r.faction)
		local name = faction and HB.ReadField(faction, "name", "string") or ("faction " .. r.faction)
		GameTooltip:AddLine(INDENT .. (r.value > 0 and "+" or "") .. r.value .. " " .. name, 0.3, 0.6, 1)
	end
	questList("Next in chain:", T.Chain(questID))
	questList("Breadcrumbs:", T.Breadcrumbs(d.breadcrumbs))
end

-- Questie's grouped tooltip: every shown pin whose place is on the hovered one's map and
-- near it, givers and turn-ins by who stands there, then objectives by quest, then town
-- services; each line once
function pinTooltip(hovered)
	local h = hovered.questPoint
	if not (h and GameTooltip) then return end
	hovered.tipPoint = h
	local near
	near, hovered.tipKey = nearby(hovered)
	local givers, names, quests, order, town, seen = {}, {}, {}, {}, {}, {}
	local function once(key)
		if seen[key] then return false end
		seen[key] = true
		return true
	end
	for _, q in ipairs(near) do
		if q.kind == "available" or q.kind == "turnin" then
			local name = q.giver or "?"
			if not givers[name] then givers[name], names[#names + 1] = {}, name end
			if once(name .. "|" .. q.kind .. "|" .. q.questID) then table.insert(givers[name], q) end
		elseif q.kind == "objective" then
			if not quests[q.questID] then quests[q.questID], order[#order + 1] = {}, q.questID end
			if once(q.questID .. "|" .. q.label) then table.insert(quests[q.questID], q) end
		elseif q.kind == "town" then
			if once((q.title or "") .. "|" .. q.label) then town[#town + 1] = q end
		end
	end
	table.sort(names)
	GameTooltip:SetOwner(hovered, "ANCHOR_RIGHT")
	local first = true
	local function head(text, r, g, b)
		if first then GameTooltip:SetText(text, r, g, b) else GameTooltip:AddLine(text, r, g, b) end
		first = false
	end
	local shift = IsShiftKeyDown() == true
	for i, name in ipairs(names) do
		if i == 1 and not shift then
			GameTooltip:AddDoubleLine(name, "(Hold Shift)", 0.2, 1, 0.2, 0.43, 0.43, 0.43)
			first = false
		else
			head(name, 0.2, 1, 0.2)
		end
		local list = givers[name]
		table.sort(list, function(a, b)
			if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
			return a.questID < b.questID
		end)
		for _, q in ipairs(list) do
			local r, g, b = difficulty(q.level or 0)
			local level = (q.level or 0) > 0 and q.level or "?"
			GameTooltip:AddDoubleLine("[" .. level .. "] " .. tagged(q.questID, q.title), KIND_TEXT[q.look] or "", r, g, b, 1, 1, 0)
			if q.uncertain then GameTooltip:AddLine("  not sure this character can take it", 0.8, 0.8, 0.8) end
			if shift then shiftDetails(q.questID) end
		end
	end
	for _, id in ipairs(order) do
		local list = quests[id]
		local title = tagged(id, list[1].title)
		if first and not shift then
			GameTooltip:AddDoubleLine(title, "(Hold Shift)", 1, 0.82, 0, 0.43, 0.43, 0.43)
			first = false
		else
			head(title, 1, 0.82, 0)
		end
		if shift then rewards(id) end
		for _, q in ipairs(list) do
			GameTooltip:AddLine("  " .. q.label, 1, 1, 1)
			for _, t in ipairs(q.team or {}) do GameTooltip:AddLine("    " .. t, 0.8, 0.8, 0.8) end
		end
	end
	for _, q in ipairs(town) do
		head(q.title or q.label, 1, 1, 1)
		if q.title then GameTooltip:AddLine("  " .. q.label, 0.8, 0.8, 0.8) end
	end
	GameTooltip:Show()
end

-- the pin's hover, which the map canvas calls for a pin with mouse motion on (the
-- template's enableMouseMotion; clicks stay off, so they reach the map); a new pin
-- sits with the map's points of interest: the default level lies under the zone's own
-- explored-area art and fog, which would hide the pins inside the zone
HaploBoxQuestMapPinMixin = {
	OnMouseEnter = pinTooltip,
	OnMouseLeave = hideTip,
	OnLoad = function(self) self:UseFrameLevelType("PIN_FRAME_LEVEL_AREA_POI") end,
}

-- blizzard: map-canvas-pins
local function makeProvider()
	local p = CreateFromMixins(MapCanvasDataProviderMixin)
	-- only HaploBox's own pins
	-- a tooltip on one of them closes first: its pin is released
	function p:RemoveAllData()
		local owner = GameTooltip and GameTooltip:GetOwner()
		for _, f in ipairs(drawn) do
			if f == owner then GameTooltip:Hide() break end
		end
		drawn = {}
		local map = self:GetMap()
		if map then map:RemoveAllPinsByTemplate(TEMPLATE) end
	end
	function p:RefreshAllData()
		self:RemoveAllData()
		-- a new pin sets its mouse pass-through, a protected call: in combat the pins wait
		if InCombatLockdown() then HB.AfterCombat("questMapPins", refreshMap) return end
		local map = self:GetMap()
		local shownID = map and map:GetMapID()
		local size = shownID and sizeOn(shownID)
		if not size then return end
		local function draw(q, x, y)
			local f = map:AcquirePin(TEMPLATE)
			f.questPoint = q
			paint(f.icon, q.look)
			f:SetAlpha(q.dim and 0.5 or 1)
			local k = q.kind == "town" and HB.db.questPinMapTownScale or HB.db.questPinMapScale
			f:SetSize(size * k, size * k)
			f:SetPosition(x, y)
			drawn[#drawn + 1] = f
		end
		-- quest points before town services, and in each the shown map's own points first,
		-- so the cap leaves out services, then others' points
		for _, town in ipairs({ false, true }) do
			for _, q in ipairs(points[shownID] or {}) do
				if (q.kind == "town") == town then
					if #drawn >= MAP_MAX then return end
					draw(q, q.x, q.y)
				end
			end
			for from, list in pairs(points) do
				local place = from ~= shownID and placer(from, shownID)
				if place then
					for _, q in ipairs(list) do
						if (q.kind == "town") == town then
							if #drawn >= MAP_MAX then return end
							local x, y = place(q.x, q.y)
							if x >= 0 and x <= 1 and y >= 0 and y <= 1 then draw(q, x, y) end
						end
					end
				end
			end
		end
	end
	return p
end

-- the provider is on the world map while the switch is on (called only from the running
-- part; the map loads on demand: it is added once the map is there)
local function placeProvider()
	local map = worldMap()
	local want = HB.db.questPinWorldMap and map or nil
	if onMap and onMap ~= want then
		onMap:RemoveDataProvider(provider)
		onMap = nil
	end
	if want and not onMap then
		provider = provider or makeProvider()
		want:AddDataProvider(provider)
		onMap = want
		provider:RefreshAllData()   -- adding a provider does not draw it
	end
end

-- ---------------------------------------------------------------- the world map button
-- Questie's world map button, as a HaploBox button and menu: under the game's own buttons at the map's top right; left
-- click, the world map pins on or off; right click, the quick menu. Made and placed only
-- out of combat and only on a map and container any frame of ours may anchor to; every
-- write is to our own button.
local button
local function flip(key) HB.SetOption(key, not HB.db[key]) end

local function menu(owner)
	local function check(text, key, showState)
		local item = { checked = function() return HB.db[key] == true end }
		local function label()
			item.text = showState and (text .. (item.checked() and " (on)" or " (off)")) or text
		end
		item.toggle = function() flip(key) label() end
		label()
		return item
	end
	local town, trainers = {}, {}
	for _, t in ipairs(TOWN) do town[#town + 1] = check(t[3], t[2]) end
	for _, t in ipairs(TRAINERS) do trainers[#trainers + 1] = check(t.profession, t[2]) end
	HB.UI.ShowMenu(owner, {
		{ title = "Quest pins" },
		check("World map pins", "questPinWorldMap", true),
		check("Minimap pins", "questPinMinimap", true),
		{ divider = true },
		check("Objectives", "questPinObjectives"),
		check("Turn-ins", "questPinTurnIns"),
		check("Quests to take", "questPinGivers"),
		{ text = "Low-level quests", checked = function() return HB.db.questPinLowLevel == "all" end, toggle = function()
			HB.SetOption("questPinLowLevel", HB.db.questPinLowLevel == "all" and "game" or "all")
		end },
		check("Repeatable quests", "questPinRepeatable"),
		{ text = "Town services", submenu = town },
		{ text = "Profession trainers", submenu = trainers },
		{ divider = true },
		{ text = "Settings", pick = function() HB.OpenOptions(M.id) end },
	}, { point = "TOPRIGHT", relativePoint = "TOPLEFT", x = -2, y = 0 })
end

local function buttonTip(f)
	if not GameTooltip then return end
	GameTooltip:SetOwner(f, "ANCHOR_LEFT")
	GameTooltip:SetText("HaploBox quest pins")
	GameTooltip:AddLine(HB.db.questPinWorldMap and "World map pins on" or "World map pins off", 1, 1, 1)
	GameTooltip:AddLine("Left click to toggle world map pins", 1, 1, 1)
	GameTooltip:AddLine("Right click: menu", 1, 1, 1)
	GameTooltip:Show()
end

-- the map's canvas container when the map and the container are safe to anchor to, else nil
local function safeContainer(map)
	local ok, container = pcall(map.GetCanvasContainer, map)
	if ok and container and HB.Skins.AnchorSafe(map) and HB.Skins.AnchorSafe(container) then return container end
end

-- the button's map is still safe to anchor to, and the button itself
local function buttonSafe()
	local map = worldMap()
	return map ~= nil and safeContainer(map) ~= nil and HB.Skins.AnchorSafe(button)
end

-- made and shown while its switch is on and the map and its container are safe to anchor
-- to, checked at every placing; else hidden and tried again after the next combat (out of
-- combat only: it is the map's child)
local function placeButton()
	local map = worldMap()
	if not map then return end
	if InCombatLockdown() then HB.AfterCombat("questPinButton", placeButton) return end
	local want = HB.db.questPinMapButton == true
	local container = safeContainer(map)
	if not (want and container) then
		if button then button:Hide() end
		if want then HB.AfterCombat("questPinButton", placeButton) end
		return
	end
	if not button then
		local below = 0
		if map.WorldMapTrackingOptionsButton then below = below + 1 end
		if map.WorldMapTrackingPinButton then below = below + 1 end
		button = HB.UI.Button(map, "", 26, 26)
		HB.Style.Border(button, "footer", "unknown", nil, buttonSafe)   -- its edge is sized again only while safe
		button:SetPoint("TOPRIGHT", container, "TOPRIGHT", -7, -5 - 32 * below)
		button:SetFrameStrata("HIGH")
		button.icon = button:CreateTexture(nil, "ARTWORK")
		button.icon:SetAtlas("QuestNormal")
		button.icon:SetSize(18, 18)
		button.icon:SetPoint("CENTER")
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		button:SetScript("OnClick", function(f, which)
			if which ~= "RightButton" then flip("questPinWorldMap") elseif buttonSafe() then menu(f) end
		end)
		button:HookScript("OnEnter", buttonTip)
		button:HookScript("OnLeave", hideTip)
	end
	button.icon:SetDesaturated(not HB.db.questPinWorldMap)
	button.highlight = HB.db.questPinWorldMap
	button:Paint()
	button:Show()
end

function HB.Test.QuestPinsButton() return button end

-- new points: redrawn now when the map is open (a closed map draws on its next show)
function refreshMap()
	if onMap and onMap:IsShown() then provider:RefreshAllData() end
end

function HB.Test.QuestPinsUpdater() return updater end
function HB.Test.QuestPinsShown()
	local out = {}
	for _, p in ipairs(pins) do if p:IsShown() then out[#out + 1] = p end end
	return out
end

function M:OnEnable()
	if not updater then
		updater = CreateFrame("Frame")
		updater:Hide()
		local elapsed = 0
		updater:SetScript("OnUpdate", function(_, dt)
			elapsed = elapsed + (dt or 0)
			if elapsed < EVERY then MM.Follow(pins) return end
			elapsed = 0
			refresh()
		end)
	end
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if key:match("^questPin") and not switching then placeProvider() placeButton() build() end
	end)
	self:RegisterCallback("ProfileChanged", placeProvider)
	self:RegisterCallback("ProfileChanged", placeButton)
	self:RegisterEvent("ADDON_LOADED", function(name)
		if name == "Blizzard_WorldMap" then placeProvider() placeButton() end
	end)
	-- Shift pressed or let go over a pin: its tooltip with or without the details
	self:RegisterEvent("MODIFIER_STATE_CHANGED", function(key)
		if key ~= "LSHIFT" and key ~= "RSHIFT" then return end
		local owner = GameTooltip and GameTooltip:GetOwner()
		if not (owner and owner.tipPoint) then return end
		for _, list in ipairs({ pins, drawn }) do
			for _, f in ipairs(list) do if f == owner then pinTooltip(f) return end end
		end
	end)
	placeProvider()
	placeButton()
	self:RegisterCallback("ProfileChanged", build)
	self:RegisterCallback("TeamQuestsChanged", build)
	self:RegisterCallback("ItemInfoLoaded", HB.TownServices.ItemLoaded)
	self:RegisterEvent("UNIT_PET", function(unit) if unit == "player" then build() end end)
	T.Use(build)
end
