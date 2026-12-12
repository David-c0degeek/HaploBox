-- TEMPORARY probe (removed once the owner's in-game check has picked how HaploBox's own
-- windows take over the game's): /hb takeprobe <method> arms one way of keeping a game
-- window from showing, on one window per opening kind, and after each opening reports what
-- the game did: whether each window shows, which panel slots are taken, the character micro
-- button, HaploBox's stand-in, combat, and any blocked action. /hb takeprobe off undoes the
-- method; /hb takeprobe clear empties the saved log. One method per UI session: /reload
-- between methods, so the taint of one does not colour the next.
local HB = HaploBox

local M = HB.NewModule("takeprobe", {
	title = "Takeover probe",
	help = "Temporary: /hb takeprobe <method> tests how a HaploBox window could take over a game window.",
})

-- one game window per opening kind, in report order
-- blizzard: takeover-probe
local WINDOWS = {
	{ "TimeManagerFrame", "toggle" }, { "AddonList", "toggle" }, { "CharacterFrame", "toggle" },
	{ "GossipFrame", "event" }, { "QuestFrame", "event" },
	{ "MerchantFrame", "interaction" },
}
local KIND, ORDER = {}, {}
for _, w in ipairs(WINDOWS) do KIND[w[1]] = w[2] ORDER[#ORDER + 1] = w[1] end
-- the opening kinds each method is tried on
local METHODS = {
	none = { toggle = true, event = true, interaction = true },
	hide = { toggle = true, event = true, interaction = true },
	hidepanel = { toggle = true, event = true, interaction = true },
	park = { toggle = true, event = true, interaction = true },
	unregister = { event = true },
	register = { interaction = true },
	binding = { toggle = true },
}
local QUEST_EVENTS = { "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }
local SLOTS = { "left", "center", "right", "doublewide", "fullscreen" }
local PROBE_FRAME, PROBE_BUTTON = "HaploBoxTakeProbeFrame", "HaploBoxTakeProbeButton"

-- attempt grows on every arm and off: a report scheduled under one attempt is dropped once
-- another starts, so every sample carries the method that was armed when it was taken
local method, attempt, hooked, parked, unregistered, reportFor = nil, 0, {}, {}, false, nil
local hidden, ours, keyButton

-- every line is also kept in the saved data (takeProbeLog, newest 2000), so the result can be
-- read from the SavedVariables file after a logout instead of copied from chat
local function say(text)
	HB.print("takeover probe: " .. text)
	local log = HB.db.takeProbeLog or {}
	HB.db.takeProbeLog = log
	log[#log + 1] = ("%.1f [%s] "):format(GetTime(), tostring(method)) .. text
	if #log > 2000 then table.remove(log, 1) end
end
local function inCombat() return InCombatLockdown() and "yes" or "no" end
-- blizzard: takeover-probe
local function gameFrame(name)
	local f = rawget(_G, name)
	if type(f) == "table" and type(f.IsShown) == "function" then return f end
end
local function applies(name) return method ~= nil and METHODS[method][KIND[name]] == true end
local function state(name, f)
	return ("%s shown=%s visible=%s"):format(name, tostring(f:IsShown()), tostring(f:IsVisible()))
end

local function report(why)
	say(why .. " (in combat: " .. inCombat() .. ")")
	for _, name in ipairs(ORDER) do
		local f = gameFrame(name)
		say(f and state(name, f) or (name .. " not loaded"))
	end
	say(state("stand-in", ours))
	local taken = {}
	-- blizzard: takeover-probe
	for _, slot in ipairs(SLOTS) do
		local p = GetUIPanel and GetUIPanel(slot)
		if p then taken[#taken + 1] = slot .. "=" .. tostring(p.GetName and p:GetName()) end
	end
	say("panel slots: " .. (#taken > 0 and table.concat(taken, ", ") or "none"))
	-- blizzard: takeover-probe
	local b = rawget(_G, "CharacterMicroButton")
	if b and b.GetButtonState then say("character micro button: " .. tostring(b:GetButtonState())) end
end

local function reportSoon(why)
	if not method or reportFor == attempt then return end
	local mine = attempt
	reportFor = mine
	C_Timer.After(0.3, function()
		if attempt ~= mine then return end
		reportFor = nil
		report(why)
	end)
end

local function onShow(f)
	if not method then return end
	local name = f:GetName()
	say(name .. " showed")
	if method == "park" and not parked[f] then say(name .. " was not parked: this opening is no park trial") end
	if applies(name) then
		if method == "hide" then f:Hide()
		-- blizzard: takeover-probe
		elseif method == "hidepanel" then HideUIPanel(f) end
	end
	reportSoon("after " .. name)
end

-- blizzard: takeover-probe
local function merchantInfo(ourFrame)
	if ourFrame then return { frame = PROBE_FRAME } end
	return { frame = "MerchantFrame", showFunc = MerchantFrame_MerchantShow, hideFunc = MerchantFrame_MerchantClosed }
end

-- the armed method on every target window that exists now: at arming, and again for a
-- window whose addon loads later (the clock), before that window first opens; a window
-- that loads in combat is parked when combat ends, and an opening before that is marked
-- blizzard: takeover-probe
local function applyToPresent()
	for _, name in ipairs(ORDER) do
		local f = gameFrame(name)
		if f and not hooked[f] then
			hooked[f] = true
			f:HookScript("OnShow", onShow)
		end
		if f and method == "park" and not parked[f] then
			if InCombatLockdown() then
				say(name .. " loaded in combat: not parked until combat ends")
			else
				parked[f] = f:GetParent()
				f:SetParent(hidden)
			end
		end
	end
	if method == "unregister" and not unregistered then
		local g, q = rawget(_G, "CustomGossipFrameManager"), gameFrame("QuestFrame")
		if g and q then
			unregistered = true
			g:UnregisterEvent("GOSSIP_SHOW")
			for _, e in ipairs(QUEST_EVENTS) do q:UnregisterEvent(e) end
		end
	end
end

-- blizzard: takeover-probe
local function undo()
	for f, parent in pairs(parked) do f:SetParent(parent) end
	parked = {}
	if unregistered then
		unregistered = false
		local g, q = rawget(_G, "CustomGossipFrameManager"), gameFrame("QuestFrame")
		if g then g:RegisterEvent("GOSSIP_SHOW") end
		if q then for _, e in ipairs(QUEST_EVENTS) do q:RegisterEvent(e) end end
	end
	if method == "register" then
		RegisterPlayerInteraction(Enum.PlayerInteractionType.Merchant, merchantInfo(false))
	elseif method == "binding" then
		ClearOverrideBindings(keyButton)
	end
	ours:Hide()
	method, attempt, reportFor = nil, attempt + 1, nil
end

-- blizzard: takeover-probe
local function arm(m)
	method, attempt = m, attempt + 1
	if m == "register" then
		RegisterPlayerInteraction(Enum.PlayerInteractionType.Merchant, merchantInfo(true))
	elseif m == "binding" then
		for _, key in ipairs({ GetBindingKey("TOGGLECHARACTER0") }) do
			SetOverrideBindingClick(keyButton, false, key, PROBE_BUTTON)
		end
	end
	applyToPresent()
end

local function command(arg)
	local m = HB.Trim(arg or ""):lower()
	if m == "" or m == "report" then report("report") return end
	if m == "clear" then HB.db.takeProbeLog = nil HB.print("takeover probe: log cleared") return end
	if m ~= "off" and not METHODS[m] then
		say("methods: none, hide, hidepanel, park, unregister, register, binding; off; report; clear")
		return
	end
	if InCombatLockdown() and (m == "park" or m == "binding" or method == "park" or method == "binding") then
		say("park and binding change only out of combat; nothing changed")
		return
	end
	if method then undo() end
	if m == "off" then say("off") return end
	arm(m)
	say(m .. " armed: open each window, wait a second, then close it with Esc; /reload before the next method")
end

local function onEvent(event, ...)
	if not method then return end
	if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
		local addon, call = ...
		if addon == "HaploBox" then say(event .. " " .. tostring(call)) end
		return
	end
	if event == "ADDON_LOADED" or event == "PLAYER_REGEN_ENABLED" then applyToPresent() return end
	reportSoon("after " .. event)
end

local function makeStandIn()
	ours = CreateFrame("Frame", PROBE_FRAME, UIParent)
	ours:SetSize(260, 60)
	ours:SetPoint("CENTER")
	ours:EnableMouse(true)
	local bg = ours:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.1, 0.1, 0.1, 0.9)
	local text = HB.Style.Text(ours, 12)
	text:SetPoint("CENTER")
	text:SetText("HaploBox stand-in (Esc or click closes it)")
	ours:Hide()
	ours:SetScript("OnShow", function() if method then say("the stand-in showed") reportSoon("after the stand-in") end end)
	ours:SetScript("OnMouseUp", function(f) f:Hide() end)
	if UISpecialFrames then table.insert(UISpecialFrames, PROBE_FRAME) end
end

function M:OnEnable()
	hidden = CreateFrame("Frame")
	hidden:Hide()
	makeStandIn()
	keyButton = CreateFrame("Button", PROBE_BUTTON, UIParent)
	keyButton:SetScript("OnClick", function()
		ours:SetShown(not ours:IsShown())
		reportSoon("after the character key")
	end)
	self:RegisterSlash("takeprobe", command, "<method> - takeover probe (none, hide, hidepanel, park, unregister, register, binding; off; report; clear)")
	for _, e in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "ADDON_LOADED", "PLAYER_REGEN_ENABLED", "GOSSIP_SHOW",
		"PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }) do
		self:RegisterEvent(e, function(...) onEvent(e, ...) end)
	end
end
