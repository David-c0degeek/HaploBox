-- Own windows: the inspect window as HaploBox's window.

-- The game's inspect window (Camelot Blizzard_InspectUI): InspectFrame_Show sends the request
-- and records the unit; the frame shows on the matching INSPECT_READY; its OnHide drops the
-- inspect data. W.cleared counts ClearInspectPlayer calls, W.notified the requests sent.
local function inspectGame()
	local f = CreateFrame("Frame", "InspectFrame", UIParent)
	f.shown = false
	f:RegisterEvent("INSPECT_READY")
	f:SetScript("OnEvent", function(self, _, guid)
		if self.unit and UnitGUID(self.unit) == guid then self:Show() end
	end)
	W.cleared, W.notified, W.canInspect = 0, {}, true
	function CanInspect() return W.canInspect end
	function NotifyInspect(u) W.notified[#W.notified + 1] = u end
	function ClearInspectPlayer() W.cleared = W.cleared + 1 end
	function InspectFrame_Show(unit)
		f:Hide()
		f.unit = nil
		if not CanInspect(unit, true) then return end
		NotifyInspect(unit)
		f.unit = unit
	end
	W.addonsLoaded = { Blizzard_InspectUI = true }
end

-- the rest of what the page reads
local function unitInfo()
	inventoryGame()
	W.other = { [1] = { texture = 301, quality = 3, id = 7001, link = "[Her Helm]" } }
	W.effective, W.spec = {}, nil
	function UnitEffectiveLevel(u) return W.effective[u] or UnitLevel(u) end
	function UnitSex() return 3 end
	C_SpecializationInfo = { GetInspectSpecialization = function() return W.spec end }
	function GetSpecializationInfoByID(id) if id == 63 then return 63, "Fire" end end
	RAID_CLASS_COLORS.MAGE.colorStr = "ff3fc7eb"
	EFFECTIVE_LEVEL_FORMAT = "%d (%d)"
	PLAYER_LEVEL = "Level %s |c%s%s %s|r"
	PLAYER_LEVEL_NO_SPEC = "Level %s |c%s%s|r"
	VIEW_IN_DRESSUP_FRAME = "View in Dressing Room"
	W.dressed = nil
	C_TransmogCollection = { GetInspectItemTransmogInfoList = function() return { "look" } end }
	function DressUpItemTransmogInfoList(list) W.dressed = list end
	SOUNDKIT.IG_CHARACTER_INFO_OPEN, SOUNDKIT.IG_CHARACTER_INFO_CLOSE, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON = 1, 2, 3
	SOUNDKIT.IG_CHARACTER_INFO_TAB = 4
	-- the game's shared inspect cache: honour (W.honor) and guild (W.guild) of the last answer,
	-- read without a unit, as the game keeps them
	W.honor = { 3, 0, 0, 0, 120, 0, 0, 0, 0 }
	W.season, W.guild = 0, nil
	function GetInspectHonorData() return unpack(W.honor) end
	function GetCurrentArenaSeason() return W.season end
	Enum.PvPRanks = { Rank_1 = 5 }
	function GetText(key) return key end
	EXPANSION_SEASON_NAME, PVP_RANK_NUMBER_AND_TITLE, PVP_RANK_0_NAME = "%sSeason %d", "Rank %d: %s", "No rank"
	PVP_RANK_CURRENT_PROGRESS, HONORABLE_KILLS, HONOR_LIFETIME, HONOR_TODAY = "%d / %d", "Honorable Kills", "Lifetime", "Today"
	INSPECT_GUILD_FACTION, INSPECT_GUILD_NUM_MEMBERS = "%s guild", "%d members"
	C_PaperDollInfo.GetInspectGuildInfo = function() if W.guild then return false, W.guild[2], W.guild[1] end return false, 0, "" end
	function SetDoubleGuildTabardTextures(unit, left, right, banner, border)
		W.tabard = { unit = unit, left = left, right = right, banner = banner, border = border }
	end
end

local function start(on)
	liveShowHide()
	unitInfo()
	inspectGame()
	W.shift = false
	W.units = { target = "Alice", party1 = "Bob" }
	login({ modules = { ownwindows = true }, owInspect = on ~= false })
end

local function ours() return HB.Test.OwnWindow("inspect") end
local function shown(f) return f ~= nil and f:IsShown() end
local function ready(unit) fire("INSPECT_READY", UnitGUID(unit)) end
-- the unit menu's Inspect: the request, then the server's answer
local function inspect(unit, shift)
	W.shift = shift == true
	InspectFrame_Show(unit)
	W.shift = false
end

test("off (the default): the game's inspect window, nothing of ours", function()
	start(false)
	inspect("target")
	ready("target")
	eq(shown(InspectFrame), true, "the game's answers")
	eq(ours(), nil, "no window of ours")
end)

test("a request opens ours on its answer, not before; the game's frame stays shut", function()
	start()
	inspect("target")
	eq(shown(ours()), false, "nothing before the answer")
	ready("target")
	eq(shown(ours()), true, "ours on the answer")
	eq(shown(InspectFrame), false, "the game's never shows")
	eq(ours().title:GetText(), "Alice", "the unit's name")
end)

test("an answer for another unit, or with no request of ours, does nothing", function()
	start()
	ready("target")
	eq(ours(), nil, "no request: nothing")
	inspect("target")
	ready("party1")
	eq(shown(ours()), false, "another GUID: nothing")
end)

test("Shift gives the game's window: its event back, ours shut", function()
	start()
	inspect("target", true)
	ready("target")
	eq(shown(InspectFrame), true, "the game's answers")
	eq(shown(ours()), false, "ours stays shut")
	inspect("target")
	ready("target")
	eq(shown(ours()), true, "the next plain request is ours again")
end)

test("the switch off: the next request is the game's again, without a reload", function()
	start()
	inspect("target")
	ready("target")
	HB.SetOption("owInspect", false)
	eq(shown(ours()), false, "ours closes")
	InspectFrame:Hide()
	inspect("target")
	ready("target")
	eq(shown(InspectFrame), true, "the game's answers")
end)

test("switched off between the request and its answer: ours stays shut", function()
	start()
	inspect("target")
	HB.SetOption("owInspect", false)
	ready("target")
	eq(shown(ours()), false, "off: no window of ours")
end)

test("switched off and on again before a late answer: that request is dropped, the next one is ours", function()
	start()
	inspect("target")
	HB.SetOption("owInspect", false)
	HB.SetOption("owInspect", true)
	ready("target")
	eq(shown(ours()), false, "the dropped request opens nothing of ours")
	eq(shown(InspectFrame), true, "the game's event was back for it")
	eq(W.cleared, 0, "the game's inspect data left alone")
	InspectFrame:Hide()
	inspect("target")
	ready("target")
	eq(shown(ours()), true, "the next request is ours")
	eq(shown(InspectFrame), false, "the game's shut again")
end)

test("a unit whose GUID the game keeps secret stays with the game's window", function()
	start()
	W.secrets = { [UnitGUID("target")] = true }
	inspect("target")
	ready("target")
	eq(shown(ours()), false, "not taken")
	eq(shown(InspectFrame), true, "the game's answers")
	W.secrets = nil
end)

test("the level line leaves out what the game keeps secret", function()
	start()
	W.spec = 63
	W.secrets = { [63] = true }
	inspect("target")
	ready("target")
	eq(ours().level:GetText(), "Level 10 |cff3fc7ebMage|r", "secret spec: none shown")
	W.secrets = { [10] = true }
	ready("target")
	eq(ours().level:GetText(), "Level ?? |cff3fc7ebFire Mage|r", "secret level: ??")
	W.secrets = { MAGE = true }
	ready("target")
	eq(ours().level:GetText(), "", "secret class: no line")
	W.secrets = nil
end)

test("a refused request (CanInspect false) is not taken", function()
	start()
	W.canInspect = false
	inspect("target")
	W.canInspect = true
	ready("target")
	eq(shown(ours()), false, "nothing taken")
	eq(#W.notified, 0, "no request sent")
end)

test("the Blizzard_InspectUI loaded later: hooked on its load", function()
	liveShowHide()
	unitInfo()
	W.units = { target = "Alice" }
	login({ modules = { ownwindows = true }, owInspect = true })
	inspectGame()
	fire("ADDON_LOADED", "Blizzard_InspectUI")
	inspect("target")
	ready("target")
	eq(shown(ours()), true, "ours")
	eq(shown(InspectFrame), false, "the game's shut")
end)

test("the slots are read-only and show the unit's items", function()
	start()
	inspect("target")
	ready("target")
	local head = ours().slots.HeadSlot
	eq(head.unit, "target", "the inspected unit")
	eq(head.readOnly, true, "read-only")
	eq(head.shownTexture, 301, "her helm")
	head.scripts.OnClick(head, "LeftButton")
	eq(#W.picked, 0, "nothing picked up")
	eq(ours().slots.AmmoSlot, nil, "no ammo slot")
end)

test("read-only holds when the inspected unit is the player", function()
	start()
	W.units.target = W.me
	inspect("target")
	ready("target")
	local head = ours().slots.HeadSlot
	eq(head.isPlayer, true, "the player")
	eq(head.readOnly, true, "still read-only")
end)

test("the level line: spec, no spec, effective level, unknown", function()
	start()
	W.spec = 63
	inspect("target")
	ready("target")
	eq(ours().level:GetText(), "Level 10 |cff3fc7ebFire Mage|r", "with spec")
	W.spec = nil
	ready("target")
	eq(ours().level:GetText(), "Level 10 |cff3fc7ebMage|r", "no spec")
	W.effective.target = 8
	ready("target")
	eq(ours().level:GetText(), "Level 8 (10) |cff3fc7ebMage|r", "effective level")
	W.effective.target = -1
	ready("target")
	eq(ours().level:GetText(), "Level ?? |cff3fc7ebMage|r", "unknown")
end)

test("the model, or the faction logo when it cannot draw", function()
	start()
	inspect("target")
	ready("target")
	eq(shown(ours().model), true, "the model")
	eq(shown(ours().faction), false, "no logo")
	W.hiddenIdentity = { target = true }
	W.faction = "Horde"
	ready("target")
	eq(shown(ours().model), false, "the model refused")
	eq(shown(ours().faction), true, "the logo")
	eq(ours().faction.texture, "Interface\\Timer\\Horde-Logo", "the unit's faction")
	W.hiddenIdentity, W.faction = nil, nil
end)

test("the dressing room button shows the unit's look", function()
	start()
	inspect("target")
	ready("target")
	ours().view.scripts.OnClick(ours().view)
	eq(W.dressed[1], "look", "the inspect transmog list")
end)

test("a target change closes ours for the target; a roster change for another unit", function()
	start()
	inspect("target")
	ready("target")
	fire("PLAYER_TARGET_CHANGED")
	eq(shown(ours()), false, "target changed")
	inspect("party1")
	ready("party1")
	fire("PLAYER_TARGET_CHANGED")
	eq(shown(ours()), true, "target change: not the party member's")
	fire("GROUP_ROSTER_UPDATE")
	eq(shown(ours()), false, "roster changed")
end)

test("closing ours drops the inspect data once", function()
	start()
	inspect("target")
	ready("target")
	ours():Hide()
	eq(W.cleared, 1, "cleared once")
end)

test("not cleared while the talents window inspects", function()
	start()
	PlayerSpellsFrame = { IsInspecting = function() return true end }
	inspect("target")
	ready("target")
	ours():Hide()
	eq(W.cleared, 0, "kept for the talents window")
	PlayerSpellsFrame = nil
end)

test("A shown, Shift-inspect B: B's data kept, B's answer to the game's frame", function()
	start()
	inspect("target")
	ready("target")
	inspect("party1", true)
	eq(shown(ours()), false, "ours closes")
	eq(W.cleared, 0, "the newer request keeps its data")
	ready("party1")
	eq(shown(InspectFrame), true, "the stock frame answers")
	eq(InspectFrame.unit, "party1", "for B")
end)

test("A shown, request B, A closes on a target change: B's answer still opens ours", function()
	start()
	inspect("target")
	ready("target")
	inspect("party1")
	fire("PLAYER_TARGET_CHANGED")
	eq(shown(ours()), false, "A closed")
	eq(W.cleared, 0, "B's request kept")
	ready("party1")
	eq(shown(ours()), true, "ours for B")
	eq(ours().title:GetText(), "Bob", "B's name")
end)

test("a second request while shown repaints for the new unit", function()
	start()
	inspect("target")
	ready("target")
	inspect("party1")
	ready("party1")
	eq(shown(ours()), true, "still shown")
	eq(ours().slots.HeadSlot.unit, "party1", "the new unit")
	eq(ours().title:GetText(), "Bob", "the new name")
end)

test("a reused token: the target moved on before the answer, nothing paints", function()
	start()
	local guid = UnitGUID("target")
	inspect("target")
	W.units.target = "Carol"
	fire("INSPECT_READY", guid)
	eq(shown(ours()), false, "the token names another unit now")
end)

test("a token that moved on while shown closes ours on its next update", function()
	start()
	inspect("party1")
	ready("party1")
	local guid = UnitGUID("party1")
	W.units.party1 = "Dave"
	fire("INSPECT_READY", guid)
	eq(shown(ours()), false, "closed")
end)

test("the sounds of the game's window", function()
	start()
	inspect("target")
	W.sounds = {}
	ready("target")
	eq(W.sounds[1], SOUNDKIT.IG_CHARACTER_INFO_OPEN, "open")
	ours():Hide()
	eq(W.sounds[#W.sounds], SOUNDKIT.IG_CHARACTER_INFO_CLOSE, "close")
end)

local function tab(key) local b = ours().tabs[key] b.scripts.OnClick(b) end
local function page(key) return ours().pages[key] end

test("each answer opens on Character; the tabs switch the pages", function()
	start()
	inspect("target")
	ready("target")
	eq(ours().tab, "character", "Character first")
	eq(shown(page("character")), true, "its page")
	W.sounds = {}
	tab("pvp")
	eq(shown(page("pvp")), true, "PvP shown")
	eq(shown(page("character")), false, "Character hidden")
	eq(W.sounds[1], SOUNDKIT.IG_CHARACTER_INFO_TAB, "the tab sound")
	inspect("party1")
	ready("party1")
	eq(ours().tab, "character", "a new answer: Character again")
end)

test("the Guild tab only with a guild; losing it while shown goes back to Character", function()
	start()
	inspect("target")
	ready("target")
	eq(shown(ours().tabs.guild), false, "no guild: no tab")
	W.guild = { "Knights", 42 }
	ready("target")
	eq(shown(ours().tabs.guild), true, "a guild: its tab")
	tab("guild")
	W.guild = nil
	ready("target")
	eq(shown(ours().tabs.guild), false, "gone")
	eq(ours().tab, "character", "back to Character")
end)

test("the PvP page: season, rank, progress and kills, as the game's", function()
	start()
	W.honor = { 3, 0, 0, 0, 120, 0, 2, 400, 1000 }
	W.season = 7
	inspect("target")
	ready("target")
	tab("pvp")
	local p = page("pvp")
	eq(shown(p.season), true, "a season")
	eq(p.season:GetText(), "Season 7", "its name")
	eq(p.rank:GetText(), "Rank 2: PVP_RANK_6_1", "rank and the Alliance title")
	eq(p.progress:GetText(), "400 / 1000", "progress")
	eq(p.bar:GetValue(), 400, "the bar")
	eq(p.kills:GetText(), "Honorable Kills", "kills header")
	eq(p.lifetime:GetText(), "Lifetime: 120", "lifetime")
	eq(p.today:GetText(), "Today: 3", "today")
	W.honor = { 5, 0, 0, 0, 125, 0, 0, 0, 0 }
	W.season = 0
	fire("INSPECT_HONOR_UPDATE")
	eq(shown(p.season), false, "no season: hidden")
	eq(p.rank:GetText(), "No rank", "no rank")
	eq(p.today:GetText(), "Today: 5", "repainted on the honour update")
end)

test("unreadable honour values count as 0", function()
	start()
	W.honor = { 3, 0, 0, 0, 121, 0, 0, 0, 0 }
	W.secrets = { [121] = true, [3] = true }
	inspect("target")
	ready("target")
	eq(page("pvp").lifetime:GetText(), "Lifetime: 0", "secret lifetime")
	eq(page("pvp").today:GetText(), "Today: 0", "secret today")
	W.secrets = nil
end)

test("the Guild page: name, faction, members and the banner on our textures", function()
	start()
	W.guild = { "Knights", 42 }
	inspect("target")
	ready("target")
	tab("guild")
	local p = page("guild")
	eq(p.name:GetText(), "Knights", "name")
	eq(p.faction:GetText(), "Alliance guild", "faction")
	eq(p.members:GetText(), "42 members", "members")
	eq(W.tabard.unit, "target", "the unit's tabard")
	eq(W.tabard.left, p.left, "left emblem")
	eq(W.tabard.right, p.right, "right emblem")
	eq(W.tabard.banner, p.banner, "banner")
	eq(W.tabard.border, p.border, "border")
	W.secrets = { [42] = true }
	ready("target")
	eq(p.faction:GetText(), "", "secret count: no faction line")
	eq(p.members:GetText(), "", "nor members")
	W.secrets = nil
end)

test("A on PvP, B requested: B's honour update leaves A's page; B's answer brings B's", function()
	start()
	W.honor = { 1, 0, 0, 0, 10, 0, 0, 0, 0 }
	inspect("target")
	ready("target")
	tab("pvp")
	inspect("party1")
	W.honor = { 9, 0, 0, 0, 90, 0, 0, 0, 0 }
	fire("INSPECT_HONOR_UPDATE")
	eq(page("pvp").today:GetText(), "Today: 1", "A's numbers kept")
	tab("character")
	tab("pvp")
	eq(page("pvp").today:GetText(), "Today: 1", "nor on entering the tab")
	ready("party1")
	eq(ours().tab, "character", "B on Character")
	tab("pvp")
	eq(page("pvp").today:GetText(), "Today: 9", "B's numbers")
end)

test("A on Guild, B requested: a repaint before B's answer keeps A's guild", function()
	start()
	W.guild = { "Knights", 42 }
	inspect("target")
	ready("target")
	tab("guild")
	inspect("party1")
	W.guild = { "Rogues", 7 }
	ready("target")
	eq(page("guild").name:GetText(), "Knights", "A's guild kept")
	ready("party1")
	tab("guild")
	eq(page("guild").name:GetText(), "Rogues", "B's guild on B's answer")
end)

test("the rank title follows the unit's faction", function()
	start()
	eq(HB.PvPRankTitle(3, "target"), "PVP_RANK_7_1", "Alliance")
	W.faction = "Horde"
	eq(HB.PvPRankTitle(3, "target"), "PVP_RANK_7_0", "Horde")
	eq(HB.PvPRankTitle(0, "target"), "No rank", "none")
	W.faction = nil
end)
