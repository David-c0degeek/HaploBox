-- Assist-or-cast buttons. Not yet checked in the game: do not rely on it.
--
-- Three hidden secure buttons take the spell from the player's own macro:
--   /click HaploBoxAssist Frostbolt        damage
--   /click HaploBoxHelp Flash_Heal         heals, HoTs, buffs ("_" stands for a space)
--   /click HaploBoxHealTank Flash_Heal     the same, on the team's tank
-- /click passes the second word as the mouse button; a secure pre-click snippet
-- turns it into a spell cast, so HaploBox never edits macros, never presses a
-- button and needs no list of spells. Spell names are read as typed (any language);
-- control characters and ; [ ] / | \ are refused, and so are the real mouse button
-- names (a key binding click without a spell does nothing).
-- The snippet evaluates the conditions below with SecureCmdOptionParse at click time
-- and sets type "spell", the spell and the unit; no match casts nothing. It is not a
-- type "macro" button: a macro started from inside the player's macro is ignored.
--   Assist, active:   [@<leader's party token>target,harm,nodead]
--   Assist, inactive: []                      (your own target, as a plain cast)
--   Help, active:     [mod:shift,@player][@<leader>,help,nodead]<last>
--   Help, inactive:   [mod:shift,@player]<last>
--   Heal tank:        [mod:shift,@player][@<tank>,help,nodead]<last>
--                     (<tank> is @player when this toon is the tank)
--   Heal tank, none:  [mod:shift,@player]<last>
-- The tank is the one accepted team member in the party with the Tank role, found
-- out of combat whether or not /hb cast is on; two such members, or none, is none.
-- It is aimed at by name, so slots moving in combat cannot retarget it: in combat it
-- keeps the name picked out of combat until the next update after combat.
-- <last> follows the game's Auto Self Cast (autoSelfCast): on, a living friendly
-- target, else yourself ([@target,help,nodead][@player]); off, [] (the normal
-- target, as a plain cast). A button cast with no unit gets no auto self-cast from
-- the game, so HaploBox writes it out.
-- No mouseover anywhere (owner decision). Active means: this toon is a follower in
-- the accepted team, in a party (not a raid), the leader is in it, and the player turned it on
-- (/hb cast on, saved). Someone outside the team in the party changes nothing (owner
-- decision): the leader is found by name among the party.
--
-- Assist uses a party token, which can move to someone else in combat. So once
-- armed, it is disarmed (its conditions and any built cast emptied: a click does
-- nothing) by secure code the moment the group changes in any way, also in combat:
--   * a group header that lists only the leader runs DISARM on every roster or name
--     update (refreshUnitChange), and when the leader's row loses its unit;
--   * a state driver runs DISARM whenever the group is no longer a party.
-- HaploBox arms it again only out of combat, after checking the group again.
local HB = HaploBox

local M = HB.NewModule("cast", {
	home = "combat",
	title = "Assisted casting (/click HaploBoxAssist, HaploBoxHelp, HaploBoxHealTank)",
	help = "Hidden buttons for your macros: attack the leader's target, help a teammate or heal the tank.",
	defaults = {
		castAssist = false,  -- HaploBoxAssist/HaploBoxHelp cast for the leader (opt-in, saved)
	},
	options = {
		follow = {
			{ "castAssist", "toggle", "HaploBoxAssist and HaploBoxHelp cast for the leader", who = "followers",
				help = "Your own macros: /click HaploBoxAssist Frostbolt, /click HaploBoxHelp Flash_Heal (_ for spaces). Not yet checked in the game." },
		},
	},
})

local pending = false
local warned = false

local function newButton(name)
	local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")  -- blizzard: secure-templates
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:Hide()  -- reached with /click from the player's macro
	-- /click gives no "down" edge: act on the up click whatever ActionButtonUseKeyDown says
	b:SetAttribute("useOnKeyDown", false)
	b:SetAttribute("hb-prefix", "")
	return b
end
local assistBtn, helpBtn, tankBtn  -- made in OnEnable

local DISARM = [[
local b = self:GetFrameRef("assist")
if b and b:GetAttribute("hb-armed") then
	b:SetAttribute("hb-prefix", "")
	b:SetAttribute("type", nil)
	b:SetAttribute("spell", nil)
	b:SetAttribute("unit", nil)
	b:SetAttribute("hb-armed", nil)
end
]]


-- Runs before the button's own click: the clicked "button" is the spell.
local BUILD = [==[
local spell = button
local ok = type(spell) == "string" and strlen(spell) >= 1 and strlen(spell) <= 60
	and not strfind(spell, "[%c;%[%]/|\\]")
	and spell ~= "LeftButton" and spell ~= "RightButton" and spell ~= "MiddleButton"
	and spell ~= "Button4" and spell ~= "Button5"
local prefix = self:GetAttribute("hb-prefix") or ""
local action, target
if ok and prefix ~= "" then
	action, target = SecureCmdOptionParse(prefix .. " " .. gsub(spell, "_", " "))
end
if action and action ~= "" then
	self:SetAttribute("type", "spell")
	self:SetAttribute("spell", action)
	self:SetAttribute("unit", target)
else
	self:SetAttribute("type", nil)
	self:SetAttribute("spell", nil)
	self:SetAttribute("unit", nil)
end
]==]

-- ---------------------------------------------------------------- secure parts
local leaderHeader
local wrapReady = nil  -- the click builder; nil: not tried; false: not on this client
local harmReady = nil  -- the secure disarm for Assist
local tankWrap = true  -- false: this client refused the Heal tank button

local function setupWrap()
	if wrapReady ~= nil then return wrapReady end
	wrapReady = false
	if not SecureHandlerWrapScript then return false end
	local ok, w = pcall(CreateFrame, "Frame", "HaploBoxCastWrap", UIParent, "SecureHandlerBaseTemplate")  -- blizzard: secure-templates
	if not ok or not w then return false end
	local ok1 = pcall(SecureHandlerWrapScript, assistBtn, "OnClick", w, BUILD)
	local ok2 = pcall(SecureHandlerWrapScript, helpBtn, "OnClick", w, BUILD)
	-- A client can reject the new button without losing its existing casts.
	local ok3 = pcall(SecureHandlerWrapScript, tankBtn, "OnClick", w, BUILD)
	if not ok3 then tankWrap = false end
	wrapReady = (ok1 and ok2) and true or false
	return wrapReady
end

local function secureRoster(name, stateName, button, showPlayer)
	if not (SecureHandlerSetFrameRef and RegisterStateDriver) then return nil end
	local ok, h = pcall(CreateFrame, "Frame", name, UIParent, "SecureGroupHeaderTemplate")  -- blizzard: secure-templates
	if not ok or not h then return nil end
	for k, v in pairs({
		template = "SecureHandlerAttributeTemplate", templateType = "Frame",  -- blizzard: secure-templates
		showParty = true, showPlayer = showPlayer, showRaid = false, showSolo = false,
		sortMethod = "NAMELIST", nameList = "", unitsPerColumn = 1, maxColumns = 1,
	}) do h:SetAttribute(k, v) end
	h:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -100, 100)  -- holds no visible rows
	h:SetAttribute("startingIndex", 0)  -- one row even with nobody listed
	h:Show()
	h:SetAttribute("startingIndex", 1)
	local c = h:GetAttribute("child1")
	if not c then h:Hide() return nil end
	SecureHandlerSetFrameRef(c, "assist", button)
	c:SetAttribute("refreshUnitChange", DISARM)
	c:SetAttribute("_onattributechanged", "if name == 'unit' then " .. DISARM .. " end")
	local made, ctx = pcall(CreateFrame, "Frame", stateName, UIParent, "SecureHandlerStateTemplate")  -- blizzard: secure-templates
	if not made or not ctx then h:Hide() return nil end
	SecureHandlerSetFrameRef(ctx, "assist", button)
	ctx:SetAttribute("_onstate-hbctx", "if newstate ~= 'party' then " .. DISARM .. " end")
	RegisterStateDriver(ctx, "hbctx", "[group:raid] raid; [group:party] party; solo")
	return h
end

-- ---------------------------------------------------------------- state
local function partyToken(name)
	local key = HB.Norm(name)
	for _, u in ipairs(HB.PartyUnits()) do
		if HB.Norm(HB.UnitIdent(u)) == key then return u end
	end
end

-- The game's Auto Self Cast setting; off when it cannot be read.
local function autoSelfCast() return HB.CVarBool("autoSelfCast") == true end

-- The leader's name and token when assisted casting applies, else nil and why.
local function context()
	if not IsInGroup() then return nil, nil, "solo" end
	if IsInRaid() then return nil, nil, "in a raid" end
	local status = HB.GroupStatus()
	if status ~= "team" and status ~= "mixed" then return nil, nil, "group not confirmed yet" end
	-- with someone else in the party, "team" no longer proves that this toon is in it
	if not HB.IsTeamName(HB.UnitIdent("player")) then return nil, nil, "this toon is not in the team" end
	if HB.IAmLeader() then return nil, nil, "you are the leader" end
	local leader = HB.Leader()
	if leader and not HB.InTeamOrder(leader) then return nil, nil, "the leader is not in the team" end
	local token = leader and partyToken(leader)
	if not token then return nil, nil, "the leader is not in the group" end
	return leader, token
end

local function teamTank()
	if not IsInGroup() or IsInRaid() then return nil end
	local status = HB.GroupStatus()
	if status ~= "team" and status ~= "mixed" then return nil end
	if not HB.InTeamOrder(HB.UnitIdent("player")) then return nil end
	local tank, token
	for _, unit in ipairs(HB.PartyUnits(true)) do
		local name = HB.UnitIdent(unit)
		if not name then return nil end
		if HB.InTeamOrder(name) and HB.RoleOf(name) == "tank" then
			if tank then return nil end
			tank, token = name, unit
		end
	end
	return tank, token
end

-- A small line under the team frame while assisted casting is on or waiting.
local note
local function showState()
	local frame = HaploBoxPartyFrame
	if not frame then return end
	if not note then
		note = frame:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
		note:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 2, -16)
	end
	local text
	local on = HB.db.castAssist
	if pending then
		text = "|cffffaa00assisted casting: " .. (on and "on" or "off") .. ", buttons update after combat|r"
	elseif on then
		text = harmReady == false and "|cffffaa00assisted casting: heals only (damage not available here)|r"
			or "|cff66ff66assisted casting: on|r"
	end
	note:SetText(text or "")
	note:SetShown(text and true or false)
end
HB.Test.CastStateText = function() return note and note:IsShown() and note:GetText() or nil end

local function update()
	if not M.enabled then return end
	-- solo, a raid or a group not confirmed yet make the buttons cast normally
	local leader, token = context()
	if InCombatLockdown() then
		pending = true
		showState()
		return
	end
	pending = false
	if not setupWrap() then
		if not warned then
			warned = true
			HB.print("HaploBoxAssist and HaploBoxHelp are not available on this client: they do nothing")
		end
		for _, b in ipairs({ assistBtn, helpBtn, tankBtn }) do
			b:SetAttribute("hb-prefix", "")
			b:SetAttribute("type", nil)
		end
		showState()
		return
	end
	local active = HB.db.castAssist and leader
	if active and harmReady == nil then
		leaderHeader = secureRoster("HaploBoxLeaderHeader", "HaploBoxCastContext", assistBtn, false)
		harmReady = leaderHeader ~= nil
	end
	local harm = active and harmReady
	-- name list first: the header's own update disarms, then the prefixes are set below
	if leaderHeader then leaderHeader:SetAttribute("nameList", harm and HB.HeaderName(leader) or "") end
	local assist, armed
	if harm then
		assist, armed = "[@" .. token .. "target,harm,nodead]", true
	elseif active then
		assist = ""  -- assisted, but no secure disarm here: do nothing rather than cast at your own target
	else
		assist = "[]"
	end
	assistBtn:SetAttribute("hb-prefix", assist)
	assistBtn:SetAttribute("hb-armed", armed)
	assistBtn:SetAttribute("type", nil)
	local last = autoSelfCast() and "[@target,help,nodead][@player]" or "[]"
	helpBtn:SetAttribute("hb-prefix", active and ("[mod:shift,@player][@" .. leader .. ",help,nodead]" .. last)
		or ("[mod:shift,@player]" .. last))
	helpBtn:SetAttribute("type", nil)
	-- Heal tank aims by name, so a party slot moving in combat cannot retarget it.
	-- The name is the one picked out of combat; it stays until the next update.
	local tank, tankUnit = teamTank()
	local aim = tank and (tankUnit == "player" and "player" or tank)
	tankBtn:SetAttribute("hb-prefix", not tankWrap and ""
		or aim and ("[mod:shift,@player][@" .. aim .. ",help,nodead]" .. last)
		or ("[mod:shift,@player]" .. last))
	tankBtn:SetAttribute("type", nil)
	showState()
end

function HB.Test.CastPending() return pending end
function HB.AssistCastOn() return HB.db.castAssist and true or false end

local function SetAssistCast(on)
	if on then
		local leader, _, why = context()
		HB.SetOption("castAssist", true)
		HB.print("assisted casting on (kept after logging in). Not yet checked in the game."
			.. (leader and "" or (" Casting normally for now: " .. why .. ".")))
	else
		HB.SetOption("castAssist", false)
		HB.print("assisted casting off")
	end
	if pending then HB.print("|cffffaa00takes effect when combat ends|r") end
end

function HB.CastCommand(rest)
	local cmd = ((rest or ""):match("^(%S*)") or ""):lower()
	if cmd == "on" or cmd == "off" then
		SetAssistCast(cmd == "on")
		return
	end
	HB.print("make your own macros, for example:")
	HB.print("  |cffffff00/click HaploBoxAssist Frostbolt|r  damage at the leader's target")
	HB.print("  |cffffff00/click HaploBoxHelp Flash_Heal|r  heal, HoT or buff on the leader (Shift: yourself; _ for spaces)")
	local _, _, why = context()
	HB.print("assisted casting: " .. (HB.db.castAssist and "on" or "off") .. (why and (" (" .. why .. ")") or "")
		.. (pending and ", |cffffaa00waits for the end of combat|r" or "") .. ". /hb cast on|off")
end

local function onEvent(event, name)
	if event == "CVAR_UPDATE" then
		-- only the self-cast setting matters; other settings never touch the buttons
		if type(name) ~= "string" or name:lower() ~= "autoselfcast" then return end
		update()
		return
	end
	if event == "PLAYER_LOGIN" then
		C_Timer.After(3, update)
	else
		update()  -- at once: a group change in combat marks the update pending
		C_Timer.After(0.2, update)
	end
end

function M:OnEnable()
	self:RegisterCallback("SettingChanged", function(key, _, switching)
		if key == "castAssist" and not switching then update() end
	end)
	self:RegisterSlash("cast", HB.CastCommand, "[on|off] - /click HaploBoxAssist <spell> and /click HaploBoxHelp <spell> cast for the leader (not yet checked in the game)")
	-- UNIT_NAME_UPDATE of any unit, not only group members: the leader header disarms on each one
	for _, e in ipairs({ "PLAYER_LOGIN", "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED", "UNIT_NAME_UPDATE", "PARTY_LEADER_CHANGED", "CVAR_UPDATE" }) do
		self:RegisterEvent(e, function(name) onEvent(e, name) end)
	end
	assistBtn = newButton("HaploBoxAssist")
	helpBtn = newButton("HaploBoxHelp")
	tankBtn = newButton("HaploBoxHealTank")
	self:RegisterCallback("ProfileChanged", function() update() end)
	self:RegisterCallback("TeamChanged", function() C_Timer.After(0.2, update) end)   -- the leader or a role changed
end
HB.Test.UpdateCastButtons = update
