-- Own windows: the dressing room as HaploBox's window, taking over the game's DressUpFrame (a UI panel).

-- an actor of a model scene, logging what it is given
local function actor(tag)
	local a = { tag = tag, log = {} }
	local function log(s) a.log[#a.log + 1] = s end
	function a:TryOn(link) log("try " .. link) return 0 end
	function a:SetItemTransmogInfo(info, slot)
		log("info " .. info.appearanceID .. "/" .. (info.secondaryAppearanceID or 0) .. (slot and ("@" .. slot) or ""))
	end
	function a:GetItemTransmogInfo() return { appearanceID = 5, secondaryAppearanceID = 0 } end
	function a:GetItemTransmogInfoList() return W.wearing end
	function a:Undress() log("undress") end
	function a:SetModelByCreatureDisplayID(id) log("display " .. id) end
	function a:SetModelByHyperlink(link) log("hyperlink " .. link) end
	function a:SetAnimationBlendOperation() end
	function a:SetAnimation(id) log("anim " .. id) end
	return a
end

-- a model scene: W.sceneLog its calls; SetupPlayerForModelScene makes its player
local function sceneStub(s)
	s.actors = {}
	local function log(x) W.sceneLog[#W.sceneLog + 1] = x end
	function s:ClearScene() end
	function s:SetViewInsets() end
	function s:ReleaseAllActors() self.player = nil end
	function s:TransitionToModelSceneID(id) log("scene " .. id) end
	function s:GetPlayerActor() return self.player end
	function s:GetActorByTag(tag)
		self.actors[tag] = self.actors[tag] or actor(tag)
		return self.actors[tag]
	end
	function s:AttachPlayerToMount() log("rider") end
end

-- the game's dressing room: DressUpFrame, a UI panel closed by HideUIPanel out of combat; the
-- game's previews (W.side: a side dressing room takes them instead) show it through ShowUIPanel
local function dressGame()
	W.sceneLog, W.chat = {}, {}
	W.wearing = { { appearanceID = 11 }, { appearanceID = 12 } }
	local base = CreateFrame
	CreateFrame = function(kind, ...)
		local f = base(kind, ...)
		if kind == "ModelScene" then sceneStub(f) end
		return f
	end
	function SetupPlayerForModelScene(s, _, ids)
		s.player = actor("player")
		W.sceneLog[#W.sceneLog + 1] = "setup" .. (ids and (" " .. table.concat(ids, ",")) or "")
	end
	local game = CreateFrame("Frame", "DressUpFrame", UIParent)
	game.shown = false
	local side = CreateFrame("Frame", "SideDressUpFrame", UIParent)
	side.shown = false
	-- in combat on an insecure path (W.insecure) the game refuses: nothing shows; so it does
	-- (W.refuse) for a left panel while a center panel lets none open
	function ShowUIPanel(p) if not (W.refuse or (W.combat and W.insecure)) then p:Show() end end
	function HideUIPanel(p) if not W.combat then p:Hide() end end
	function SetDressUpBackground() end
	-- GetFrameAndSetBackground: the side dressing room when it accepts, else DressUpFrame
	local function target(forced)
		if forced then return forced end
		local f = W.side and side or game
		SetDressUpBackground(f)
		return f
	end
	function DressUpVisualLink(forced, link) ShowUIPanel(target(forced)) return link ~= nil end
	function DressUpVisual(link, ...) return DressUpVisualLink(nil, link, ...) end
	function DressUpLink(link, forced) return DressUpVisualLink(forced, link) end
	function DressUpItemTransmogInfo(_, forced) ShowUIPanel(target(forced)) return true end
	function DressUpItemTransmogInfoList() ShowUIPanel(target()) end
	function DressUpCollectionAppearance() ShowUIPanel(target()) return true end
	function DressUpTransmogSet(_, forced) ShowUIPanel(target(forced)) end
	-- as the game's: no show for a missing mount, or one with no display and no link to model it
	function DressUpMount(id, forced, fromLink, link)
		if not id or id == 0 then return false end   -- before it picks a frame
		if not (fromLink and link) and not C_MountJournal.GetMountInfoExtraByID(id) then return false end
		ShowUIPanel(target(forced))
		return true
	end
	function DressUpBattlePet(creatureID, displayID, _, _, forced)
		if not displayID and not creatureID then return false end
		ShowUIPanel(target(forced))
		return true
	end
	-- the transmogrifier's custom set: the game's dropdown loads it through the list preview
	function game:ShowCustomSet(id) DressUpItemTransmogInfoList(C_TransmogCollection.GetCustomSetItemTransmogInfoList(id)) end
	C_PlayerInfo = { GetAlternateFormInfo = function() return false, false end }
	C_TransmogCollection = {
		GetCustomSetItemTransmogInfoList = function(id) return { { appearanceID = id }, { appearanceID = id + 1 } } end,
		GetCategoryInfo = function() return "Swords", true, true, true, true end,
		GetCustomSetHyperlinkFromItemTransmogInfoList = function(list) return "[outfit " .. #list .. "]" end,
	}
	C_Transmog = { CanHaveSecondaryAppearanceForSlotID = function() return W.secondary == true end }
	ItemLocation = { CreateFromEquipmentSlot = function(_, slot) return { slot = slot } end }
	TransmogUtil = {
		IsSecondaryTransmoggedForItemLocation = function() return W.secondary == true end,
		IsCategoryLegionArtifact = function() return false end,
	}
	ItemUtil = { CreateItemTransmogInfo = function(id)
		return { appearanceID = id, secondaryAppearanceID = 0, ConfigureSecondaryForMainHand = function() end }
	end }
	Constants = Constants or {}
	Constants.Transmog = { NoTransmogID = 0 }
	INVSLOT_MAINHAND = 16
	C_MountJournal = { GetMountInfoExtraByID = function() return 900, nil, nil, false, nil, 44, 0, nil, false end }
	C_PetJournal = { GetPetModelSceneInfoBySpeciesID = function() return nil, 55 end }
	Enum.ModelBlendOperation = { None = 0, Anim = 1 }
	ChatFrameUtil = { InsertLink = function() return false end, OpenChat = function(t) W.chat[#W.chat + 1] = t end }
	CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD = 1, 1
	DRESSUP_FRAME, RESET, LINK_TRANSMOG_CUSTOM_SET, TRANSMOG_CUSTOM_SET_POST_IN_CHAT = "Dressing Room", "Reset", "Link", "Post in chat"
	SOUNDKIT.GS_TITLE_OPTION_OK = 21
end

local function start(db)
	dressGame()
	liveShowHide()
	W.shift, W.combat, W.insecure, W.refuse = false, false, false, false
	db = db or {}
	db.modules = db.modules or { ownwindows = true }
	if db.owDressUp == nil then db.owDressUp = true end
	login(db)
	advance(0.1)
end

local function ours() return HB.Test.OwnWindow("dressup") end
local function ui() return HB.Test.DressUp() end
local function shown(f) return f ~= nil and f:IsShown() end
local function scene() return table.concat(W.sceneLog, "|") end
local function worn() return table.concat(ui().scene.player.log, "|") end

test("dressing room: off (the default): the game's opens", function()
	dressGame()
	liveShowHide()
	login({ modules = { ownwindows = true } })
	DressUpLink("item:1")
	eq(shown(DressUpFrame), true, "the game's")
	eq(shown(ours()), false, "not ours")
end)

test("dressing room: on, a preview opens ours; items add up until it closes", function()
	start()
	DressUpLink("item:1")
	eq(shown(ours()), true, "ours")
	eq(shown(DressUpFrame), false, "the game's closed")
	eq(scene(), "scene 596|setup", "the player in the game's dressing scene")
	eq(worn(), "try item:1", "the item tried on")
	DressUpLink("item:2")
	eq(scene(), "scene 596|setup", "no fresh model while ours shows the player")
	eq(worn(), "try item:1|try item:2", "items add up")
	ours():Hide()
	DressUpLink("item:3")
	eq(scene(), "scene 596|setup|scene 596|setup", "reopened: a fresh model")
	eq(worn(), "try item:3", "with only the new item")
end)

test("dressing room: a set and a forced list start a fresh model; a custom set is applied once", function()
	start()
	DressUpLink("item:1")
	DressUpTransmogSet({ 7, 8 })
	eq(scene(), "scene 596|setup|scene 596|setup 7,8", "the set's own model, even while open")
	DressUpItemTransmogInfoList({ { appearanceID = 31 } }, false, true)
	eq(scene(), "scene 596|setup|scene 596|setup 7,8|scene 596|setup", "forced: fresh")
	eq(worn(), "info 31/0@1", "the list, by slot")
	DressUpFrame:ShowCustomSet(40)
	eq(worn(), "info 31/0@1|info 40/0@1|info 41/0@2", "the custom set's two slots, once")
end)

test("dressing room: one transmog appearance, and a collection appearance's secondary rule", function()
	start()
	DressUpItemTransmogInfo({ appearanceID = 61 })
	eq(worn(), "info 61/0", "one appearance")
	W.secondary = true
	DressUpCollectionAppearance(70, { slotID = 3, IsSecondary = function() return false end }, nil)
	eq(worn(), "info 61/0|info 70/5", "the primary changes, the old one kept as secondary")
	W.secondary = false
	DressUpCollectionAppearance(80, { slotID = 16, IsSecondary = function() return false end }, 9)
	eq(worn(), "info 61/0|info 70/5|info 80/0@16", "a weapon for either hand: its slot")
end)

test("dressing room: mounts and pets on their own scenes; the player buttons hide for them", function()
	start()
	DressUpMount(12)
	eq(scene(), "scene 44|rider", "the mount's scene, with the player")
	eq(ui().scene.actors.unwrapped.log[1], "display 900", "the mount")
	eq(shown(ui().buttons), false, "no player buttons")
	DressUpBattlePet(1, 777, 5)
	eq(ui().scene.actors.pet.log[1], "display 777", "the pet")
	DressUpLink("item:1")
	eq(W.sceneLog[#W.sceneLog], "setup", "back to the player: a fresh model")
	eq(shown(ui().buttons), true, "the player buttons")
end)

test("dressing room: Reset, Undress and Link", function()
	start()
	DressUpLink("item:1")
	local b = ui().buttons
	b.undress.scripts.OnClick(b.undress)
	eq(worn(), "try item:1|undress", "undressed")
	b.reset.scripts.OnClick(b.reset)
	eq(W.sceneLog[#W.sceneLog], "setup", "your own gear again")
	b.link.scripts.OnClick(b.link)
	local menu = HB.UI.OpenMenu()
	eq(menu ~= nil, true, "the link menu")
	menu.items[1].pick()
	eq(W.chat[1], "[outfit 2]", "the outfit's link into a new chat line")
end)

test("dressing room: a side dressing room, combat or Shift leave ours alone", function()
	start()
	W.side = true
	DressUpLink("item:1")
	eq(shown(ours()), false, "the side dressing room took it")
	eq(scene(), "", "ours untouched")
	W.side = false
	W.combat = true
	DressUpLink("item:2")
	eq(shown(DressUpFrame), true, "in combat: the game's")
	eq(shown(ours()), false, "not ours")
	eq(scene(), "", "nothing dressed on ours")
	W.combat = false
	DressUpFrame:Hide()
	W.shift = true
	DressUpLink("item:3")
	eq(shown(DressUpFrame), true, "Shift: the game's")
	eq(scene(), "", "still nothing on ours")
end)

test("dressing room: a show of the game's frame with no preview after it dresses nothing else", function()
	start()
	ShowUIPanel(DressUpFrame)   -- shown by something that is no preview (its model refresh)
	eq(shown(ours()), true, "ours")
	W.side = true
	DressUpLink("item:9")
	eq(scene(), "", "the side dressing room's item, in the same frame, is not put on ours")
	DressUpLink("item:8", SideDressUpFrame)
	eq(scene(), "", "nor a preview forced to the side dressing room")
	W.side = false
	DressUpLink("item:7")
	eq(worn(), "try item:7", "the next preview to the dressing room is")
end)

test("dressing room: only the frame the running preview picked counts", function()
	start()
	DressUpLink("item:1")
	ours():Hide()
	ShowUIPanel(DressUpFrame)
	local before = scene()
	DressUpMount(nil)
	eq(scene(), before, "a preview that stopped before picking a frame dresses nothing")
	ours():Hide()
	ShowUIPanel(DressUpFrame)
	before = scene()
	SetDressUpBackground(DressUpFrame)   -- the background set outside a preview
	DressUpLink("item:8", SideDressUpFrame)
	eq(scene(), before, "a preview forced to the side dressing room dresses nothing")
end)

test("dressing room: a preview the game's frame kept after an earlier show leaves ours alone", function()
	start()
	DressUpLink("item:1")
	ShowUIPanel(DressUpFrame)
	W.combat = true
	DressUpFrame:Show()   -- the game's kept in combat
	DressUpLink("item:2")
	eq(worn(), "try item:1", "nothing tried on ours")
end)

test("dressing room: in combat the game refuses its frame from add-on code; ours opens for the preview", function()
	start()
	W.combat, W.insecure = true, true
	DressUpLink("item:1")
	eq(shown(DressUpFrame), false, "the game's refused")
	eq(shown(ours()), true, "ours opened")
	eq(scene(), "scene 596|setup", "the player in the game's dressing scene")
	eq(worn(), "try item:1", "the item tried on")
	DressUpLink("item:2")
	eq(scene(), "scene 596|setup", "the next item: no fresh model while ours shows the player")
	eq(worn(), "try item:1|try item:2", "items add up")
	DressUpTransmogSet({ 7, 8 })
	eq(scene(), "scene 596|setup|scene 596|setup 7,8", "a set: a fresh model, as out of combat")
	DressUpMount(3)
	eq(ui().state.mode, "mount", "a mount on its own scene")
end)

test("dressing room: in combat, a preview that returned before its show opens nothing", function()
	start()
	W.combat, W.insecure = true, true
	ShowUIPanel(DressUpFrame)   -- refused, outside any preview
	DressUpMount(nil, DressUpFrame)
	eq(shown(ours()), false, "a missing mount after an unrelated refused show")
	DressUpMount(0, DressUpFrame)
	eq(shown(ours()), false, "mount 0")
	C_MountJournal.GetMountInfoExtraByID = function() return nil, nil, nil, false, nil, 44, 0, nil, false end
	DressUpMount(4, DressUpFrame)
	eq(shown(ours()), false, "a mount with no display and no link")
	DressUpMount(4, DressUpFrame, true, "mount:4")
	eq(shown(ours()), true, "one with its link to model it does show")
	ours():Hide()
	W.sceneLog = {}
	DressUpBattlePet(nil, nil, 9, nil, DressUpFrame)
	eq(shown(ours()), false, "a pet with neither ID")
	eq(scene(), "", "nothing dressed")
end)

test("dressing room: a show the game refuses out of combat stays refused", function()
	start()
	W.refuse = true   -- a center panel open that lets no left panel show
	DressUpLink("item:1")
	eq(shown(DressUpFrame), false, "the game's refused")
	eq(shown(ours()), false, "ours not opened either")
	eq(scene(), "", "nothing dressed")
end)

test("dressing room: in combat, a secure show, a side dressing room, Shift or the switch off open nothing of ours", function()
	start()
	W.combat = true
	DressUpLink("item:1")
	eq(shown(DressUpFrame), true, "secure: the game's shows")
	eq(shown(ours()), false, "ours stays closed")
	DressUpFrame:Hide()
	W.insecure = true
	W.side = true
	DressUpLink("item:2")
	eq(shown(ours()), false, "a side dressing room's preview")
	W.side = false
	W.shift = true
	DressUpLink("item:3")
	eq(shown(ours()), false, "Shift")
	W.shift = false
	HB.SetOption("owDressUp", false)
	DressUpLink("item:4")
	eq(shown(ours()), false, "the switch off")
	eq(scene(), "", "nothing dressed")
end)
