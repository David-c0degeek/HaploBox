-- Own windows: the dressing room as HaploBox's window, in place of the game's DressUpFrame
-- (Blizzard_UIPanels_Game's DressUpFrames.lua and Blizzard_SharedXMLGame's
-- DressUpModelFrameMixin.lua). Every way the game previews something ends in
-- ShowUIPanel(DressUpFrame); the "panel" kind of OwnWindows closes the game's frame there and
-- shows ours. The game's functions still dress its hidden frame; ours does the same to its own
-- scene, after each call whose window was redirected to ours.
local HB = HaploBox
local OW = HB.OwnWindows

local W, H = 338, 424
local PLAYER_SCENE = 596   -- DressUpFrames.lua's DRESS_UP_FRAME_MODEL_SCENE_ID

local win, scene, buttons
-- mode: "player", "mount" or "battlepet"; redirected: the last show of the game's frame that
-- opened ours; target: the frame the running preview chose (GetFrameAndSetBackground)
local state = {}

local function player() return scene:GetPlayerActor() end

-- a fresh model in the player's own gear, as DressUpFrame_Show
-- blizzard: own-dress-up
local function dressPlayer(itemModifiedAppearanceIDs)
	state.mode = "player"
	scene:ClearScene()
	scene:SetViewInsets(0, 0, 0, 0)
	scene:ReleaseAllActors()
	scene:TransitionToModelSceneID(PLAYER_SCENE, CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD, true)
	local _, inAlternateForm = C_PlayerInfo.GetAlternateFormInfo()
	SetupPlayerForModelScene(scene, nil, itemModifiedAppearanceIDs, false, true, false, not inAlternateForm)
	buttons:SetShown(true)
end

-- DressUpFrame_Show's rule, on our window: a fresh model unless ours already showed the player
local function showPlayer(redirect, forceRefresh, itemModifiedAppearanceIDs)
	if forceRefresh or not redirect.wasShown or redirect.mode ~= "player" then dressPlayer(itemModifiedAppearanceIDs) end
end

-- the previews of DressUpFrames.lua, each repeated on ours; the game's own call has already
-- told the player when an item cannot be worn
-- blizzard: own-dress-up
local function visualLink(redirect, _, link, ...)
	showPlayer(redirect)
	local actor = player()
	if actor then actor:TryOn(link, ...) end
end

local function transmogInfo(redirect, itemTransmogInfo)
	showPlayer(redirect)
	local actor = player()
	if actor and itemTransmogInfo then actor:SetItemTransmogInfo(itemTransmogInfo) end
end

-- blizzard: own-dress-up
local function transmogInfoList(redirect, list, _, forcePlayerRefresh)
	showPlayer(redirect, forcePlayerRefresh)
	local actor = player()
	if not (actor and list) then return end
	for slotID, itemTransmogInfo in ipairs(list) do
		actor:SetItemTransmogInfo(itemTransmogInfo, slotID, slotID ~= INVSLOT_MAINHAND)
	end
end

-- DressUpCollectionAppearance: a secondary appearance changes only its own half
-- blizzard: own-dress-up
local function collectionAppearance(redirect, appearanceID, transmogLocation, categoryID)
	showPlayer(redirect)
	local actor = player()
	if not actor then return end
	local itemTransmogInfo
	if C_Transmog.CanHaveSecondaryAppearanceForSlotID(transmogLocation.slotID) then
		local itemLocation = ItemLocation:CreateFromEquipmentSlot(transmogLocation.slotID)
		if TransmogUtil.IsSecondaryTransmoggedForItemLocation(itemLocation) then
			itemTransmogInfo = actor:GetItemTransmogInfo(transmogLocation.slotID)
			if transmogLocation:IsSecondary() then
				itemTransmogInfo.secondaryAppearanceID = appearanceID
			else
				if itemTransmogInfo.secondaryAppearanceID == Constants.Transmog.NoTransmogID then
					itemTransmogInfo.secondaryAppearanceID = itemTransmogInfo.appearanceID
				end
				itemTransmogInfo.appearanceID = appearanceID
			end
		end
	end
	itemTransmogInfo = itemTransmogInfo or ItemUtil.CreateItemTransmogInfo(appearanceID)
	local weaponSlotID, ignoreChildItems = nil, true
	if categoryID then
		local _, _, _, canMainHand, canOffHand = C_TransmogCollection.GetCategoryInfo(categoryID)
		weaponSlotID = (canMainHand and canOffHand) and transmogLocation.slotID or nil
		if transmogLocation.slotID == INVSLOT_MAINHAND then
			local artifact = TransmogUtil.IsCategoryLegionArtifact(categoryID)
			itemTransmogInfo:ConfigureSecondaryForMainHand(artifact)
			if artifact then ignoreChildItems = false end
		end
	end
	actor:SetItemTransmogInfo(itemTransmogInfo, weaponSlotID, ignoreChildItems)
end

local function transmogSet(redirect, itemModifiedAppearanceIDs)
	showPlayer(redirect, true, itemModifiedAppearanceIDs)
end

-- DressUpMount: the mount's own scene, with the player on it
-- blizzard: own-dress-up
local function mount(_, mountID, _, fromHyperlink, link)
	local displayID, _, _, isSelfMount, _, sceneID, animID, _, noPlayer = C_MountJournal.GetMountInfoExtraByID(mountID)
	state.mode = "mount"
	buttons:SetShown(false)
	scene:ClearScene()
	scene:SetViewInsets(0, 0, 0, 0)
	scene:TransitionToModelSceneID(sceneID, CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD, true)
	local actor = scene:GetActorByTag("unwrapped")
	if not actor then return end
	if fromHyperlink and link then actor:SetModelByHyperlink(link) else actor:SetModelByCreatureDisplayID(displayID) end
	if isSelfMount then
		actor:SetAnimationBlendOperation(Enum.ModelBlendOperation.None)
		actor:SetAnimation(618)   -- MountSelfIdle
	else
		actor:SetAnimationBlendOperation(Enum.ModelBlendOperation.Anim)
		actor:SetAnimation(0)
	end
	scene:AttachPlayerToMount(actor, animID, isSelfMount, noPlayer)
end

-- DressUpBattlePet: the pet's own loadout scene
-- blizzard: own-dress-up
local function battlePet(_, _, displayID, speciesID)
	local _, sceneID = C_PetJournal.GetPetModelSceneInfoBySpeciesID(speciesID)
	state.mode = "battlepet"
	buttons:SetShown(false)
	scene:ClearScene()
	scene:SetViewInsets(0, 0, 50, 0)
	scene:TransitionToModelSceneID(sceneID, CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD, true)
	local actor = scene:GetActorByTag("pet")
	if actor then
		actor:SetModelByCreatureDisplayID(displayID, true)
		actor:SetAnimationBlendOperation(Enum.ModelBlendOperation.None)
	end
end

-- the custom set link, as the game's Link button's menu; copying its slash command stays the
-- game's (CopyToClipboard is restricted)
-- blizzard: own-dress-up
local function linkMenu(owner)
	local actor = player()
	local list = actor and actor:GetItemTransmogInfoList()
	if not list then return end
	HB.UI.ShowMenu(owner, { { TRANSMOG_CUSTOM_SET_POST_IN_CHAT, pick = function()
		local link = C_TransmogCollection.GetCustomSetHyperlinkFromItemTransmogInfoList(list)
		if not ChatFrameUtil.InsertLink(link) then ChatFrameUtil.OpenChat(link) end
	end } })
end

local function build(w)
	win = w
	-- blizzard: own-dress-up
	scene = CreateFrame("ModelScene", nil, w, "PanningModelSceneMixinTemplate")
	scene:SetPoint("TOPLEFT", 8, -30)
	scene:SetPoint("BOTTOMRIGHT", -8, 34)
	buttons = CreateFrame("Frame", nil, w)
	buttons:SetPoint("BOTTOMLEFT", 8, 6)
	buttons:SetSize(W - 16, 22)
	local reset = HB.UI.Button(buttons, RESET, 80, 20)
	reset:SetPoint("LEFT")
	-- blizzard: own-dress-up
	reset:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.GS_TITLE_OPTION_OK)
		dressPlayer()
	end)
	local undress = HB.UI.Button(buttons, "Undress", 80, 20)
	undress:SetPoint("LEFT", reset, "RIGHT", 4, 0)
	undress:SetScript("OnClick", function()
		local actor = player()
		if actor then actor:Undress() end
	end)
	local link = HB.UI.Button(buttons, LINK_TRANSMOG_CUSTOM_SET, 80, 20)
	link:SetPoint("LEFT", undress, "RIGHT", 4, 0)
	link:SetScript("OnClick", linkMenu)
	buttons.reset, buttons.undress, buttons.link = reset, undress, link
end

-- DressUpMount and DressUpBattlePet return before they show anything for these arguments
-- (DressUpFrames.lua); the other previews always reach DressUpFrame_Show
-- blizzard: own-dress-up
local function mountShows(mountID, _, fromHyperlink, link)
	if not mountID or mountID == 0 then return false end
	local displayID = C_MountJournal.GetMountInfoExtraByID(mountID)
	if fromHyperlink and link then return true end
	return displayID ~= nil
end
local function petShows(creatureID, displayID) return creatureID ~= nil or displayID ~= nil end

-- each preview, with the place of its forced frame in its arguments, and for one that can
-- return before it shows, the arguments it shows for
local PREVIEWS = {
	DressUpVisualLink = { visualLink, 1 }, DressUpItemTransmogInfo = { transmogInfo, 2 },
	DressUpItemTransmogInfoList = { transmogInfoList }, DressUpCollectionAppearance = { collectionAppearance },
	DressUpTransmogSet = { transmogSet, 2 }, DressUpMount = { mount, 2, mountShows }, DressUpBattlePet = { battlePet, 5, petShows },
}

-- a preview the game sent to DressUpFrame, repeated on ours when its show opened ours: every
-- preview shows a hidden DressUpFrame (a fresh redirect), and one the game's frame kept
-- (Shift, or combat on a secure path) leaves it shown. In combat the game will not show its
-- panel from add-on code (UIParentPanelManager's CheckProtectedFunctionsAllowed): a preview
-- that reached its show leaves DressUpFrame hidden with no redirect, and ours, which is not
-- protected, opens for it. Out of combat a refused show (a center panel that lets no left
-- panel open) stays the game's answer.
-- blizzard: own-dress-up
local function start()
	hooksecurefunc("SetDressUpBackground", function(frame) state.target = frame end)
	for name, p in pairs(PREVIEWS) do
		local fn, forcedAt, shows = p[1], p[2], p[3]
		hooksecurefunc(name, function(...)
			local target = (forcedAt and select(forcedAt, ...)) or state.target
			local redirect = state.redirected
			state.target, state.redirected = nil, nil
			if target ~= DressUpFrame or DressUpFrame:IsShown() then return end
			if redirect then
				if win then fn(redirect, ...) end
			elseif InCombatLockdown() and (not shows or shows(...)) then
				local wasShown = win ~= nil and win:IsShown()
				if OW.Open("dressup") then fn({ wasShown = wasShown, mode = state.mode }, ...) end
			end
		end)
	end
end

-- blizzard: own-dress-up
OW.Register({
	id = "dressup", kind = "panel", settings = { "owDressUp" }, frame = "DressUpFrame",
	title = DRESSUP_FRAME, name = "DressUp", posKey = "owDressUpPos", size = { W, H },
	loaded = function() return DressUpFrame ~= nil end,
	load = function() return DressUpFrame ~= nil end,
	start = start, build = build, refresh = function() end,
	-- the call that showed the game's frame is still running: its post-hook dresses ours
	redirected = function(_, w) state.redirected = { wasShown = w:IsShown(), mode = state.mode } end,
})

function HB.Test.DressUp() return { scene = scene, buttons = buttons, state = state } end
