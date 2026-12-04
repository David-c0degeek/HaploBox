-- Click-casting on HaploBox's own frames: team rows (main and healer view) and the
-- pet bars under them, and on Blizzard's unit frames while Clique is not loaded. A
-- mouse button with optional modifiers casts one chosen spell or macro on that
-- frame's unit; one click is one cast.
--
--   * Bindings are kept per character (HaploBoxCharDB) and start empty: a plain left
--     click still targets.
--   * Secure attributes change only out of combat. An edit in combat is saved at
--     once and applied, in one pass, when combat ends.
--   * While at least one binding exists, HaploBox's frames are taken out of
--     ClickCastFrames (Clique and others then let go of them) before HaploBox writes
--     its own keys; when the last binding goes they are handed back.
--   * Blizzard's unit frames (player, pet, target, target of target, focus, party and
--     raid frames) get the same keys while Clique is not loaded and the setting is on.
--     Their own defaults are wildcard keys ("*type1", "*type2"), which ours override
--     without touching them. Each key's value from before is saved and put back when
--     HaploBox lets go, unless someone else has written that key since.
--   * Blizzard's own click bindings are never changed. The game runs them before a
--     frame's attributes, so HaploBox names every binding of ours they override.
local HB = HaploBox
local BuildClickEditor  -- defined further down, called earlier

local M = HB.NewModule("clickcast", {
	title = "Click-casting on HaploBox frames",
	defaults = {
		clickBlizzard = true,   -- also on Blizzard's unit frames while Clique is not loaded
	},
	options = {
		combat = {
			{ "clickEditor", "custom", "Click-casting on the team rows and pet bars",
				build = function(...) return BuildClickEditor(...) end },
			{ "clickBlizzard", "toggle", "Click-casting also on Blizzard's unit frames",
				help = "Player, pet, target, target of target, focus, party and raid frames get the same bindings. Off while Clique is loaded: Clique keeps them then." },
		},
	},
})

local MAX = 30
local BUTTONS = { "LeftButton", "RightButton", "MiddleButton", "Button4", "Button5" }
local BUTTON_TEXT = { "Left", "Right", "Middle", "Button 4", "Button 5" }
local MOD_ORDER = { "alt", "ctrl", "shift" }   -- the game's order for attribute prefixes

local pending = false
local TARGET_MACRO = "/target [@mouseover,exists]"

-- ---------------------------------------------------------------- the saved list
-- "Shift-Ctrl" or "ctrl-shift-" -> "ctrl-shift-"; nil for anything else
local function normMods(s)
	s = type(s) == "string" and s:lower() or ""
	local have = {}
	for w in s:gmatch("%a+") do
		if w == "control" then w = "ctrl" end
		if w ~= "alt" and w ~= "ctrl" and w ~= "shift" then return nil end
		have[w] = true
	end
	local out = ""
	for _, m in ipairs(MOD_ORDER) do if have[m] then out = out .. m .. "-" end end
	return out
end

local function clean(e)
	if type(e) ~= "table" then return nil end
	local n = tonumber(e.button)
	if not n or n < 1 or n > #BUTTONS or n ~= math.floor(n) then return nil end
	local mods = normMods(e.mods)
	if not mods then return nil end
	-- target: the hovered row's unit becomes the target (any button and modifiers)
	if e.kind == "target" then return { button = n, mods = mods, kind = "target", value = "" } end
	-- menu: the hovered row's unit menu (trade, whisper, inspect), on any button and modifiers
	if e.kind == "menu" then return { button = n, mods = mods, kind = "menu", value = "" } end
	if e.kind ~= "spell" and e.kind ~= "macro" then return nil end
	if type(e.value) ~= "string" then return nil end
	local v = e.value:gsub("^%s+", ""):gsub("%s+$", "")
	if v == "" or #v > (e.kind == "macro" and 255 or 100) then return nil end
	return { button = n, mods = mods, kind = e.kind, value = v }
end

-- The list, cleaned: bad entries dropped, one entry per button and modifiers (the
-- later one wins), at most MAX.
local function list()
	HaploBoxCharDB = type(HaploBoxCharDB) == "table" and HaploBoxCharDB or {}
	local raw = type(HaploBoxCharDB.clickBindings) == "table" and HaploBoxCharDB.clickBindings or {}
	local out, at = {}, {}
	for _, e in ipairs(raw) do
		local c = clean(e)
		if c then
			local key = c.mods .. c.button
			if at[key] then out[at[key]] = c else
				if #out < MAX then out[#out + 1] = c at[key] = #out end
			end
		end
	end
	HaploBoxCharDB.clickBindings = out
	return out
end
HB.ClickBindings = list

local function describe(e)
	local mods = e.mods:gsub("(%a+)%-", function(m) return m:sub(1, 1):upper() .. m:sub(2) .. "+" end)
	local what = e.kind == "target" and "Target" or e.kind == "menu" and "Menu" or e.kind == "macro" and ("macro " .. e.value) or e.value
	return mods .. BUTTON_TEXT[e.button] .. ": " .. what
end
HB.DescribeClickBinding = describe

-- ---------------------------------------------------------------- frames and Clique
-- HaploBox owns the clicks on its frames while this module runs with a binding.
function HB.ClickCastOwnsFrames() return M.enabled and #list() > 0 end

local function frames()
	local out = {}
	for _, r in ipairs(HB.AllPartyRows and HB.AllPartyRows() or {}) do
		if not r.awayRow then
			out[#out + 1] = r
		end
	end
	for _, p in ipairs(HB.AllPetTiles and HB.AllPetTiles() or {}) do out[#out + 1] = p end
	return out
end

local function clearOurs(f)
	for _, key in ipairs(f.hbClickKeys or {}) do f:SetAttribute(key, nil) end
	f.hbClickKeys = nil
	f:SetAttribute("type1", "target")   -- the frame's own plain left click
	f:SetAttribute("*type2", "togglemenu")   -- and right click: the unit's menu
end

-- The unit's menu, chosen the way the game does for unit frames. Our own click type:
-- the game drops its "menu"/"togglemenu" types on clicks without one of its own
-- interaction bindings (Shift+Right has none), but runs a frame function by type name.
local function menuKind(unit)
	if unit:match("^party%d$") then return "PARTY" end
	if UnitIsUnit(unit, "player") then return "SELF" end
	if UnitIsUnit(unit, "pet") then return "PET" end
	if UnitIsOtherPlayersPet and UnitIsOtherPlayersPet(unit) then return "OTHERPET" end
	if UnitIsPlayer(unit) then
		if UnitInRaid(unit) then return "RAID_PLAYER" end
		if UnitInParty(unit) then return "PARTY" end
		return "PLAYER"
	end
	if UnitIsUnit(unit, "target") then return "TARGET" end
end
local function openMenu(self, unit)
	if type(unit) ~= "string" or not UnitExists(unit) or not UnitPopup_OpenMenu then return end
	if SpellIsTargeting and SpellIsTargeting() then SpellStopTargeting() return end
	local ok, which = pcall(menuKind, unit:lower())
	if ok and which then pcall(UnitPopup_OpenMenu, which, { ownerFrame = self, unit = unit }) end
end

-- The keys and values for a list of bindings, in order, and whether Menu is used.
local function attrs(binds)
	local out, menu = {}, false
	local function set(k, v) out[#out + 1] = { k, v } end
	for _, e in ipairs(binds) do
		local n = e.button
		-- The game runs "target" and "menu" only on the clicks its own click bindings
		-- route there, so a Target on another button is a macro on the hovered row
		-- (nothing happens when nothing is hovered).
		if e.kind == "target" and n == 1 and e.mods == "" then
			set("type1", "target")   -- the frame's own left click (it also drops a spell or item on the unit)
		elseif e.kind == "target" then
			set(e.mods .. "type" .. n, "macro")
			set(e.mods .. "macrotext" .. n, TARGET_MACRO)
		elseif e.kind == "menu" then
			menu = true   -- the frame's hbmenu field, which the game calls by the type name
			set(e.mods .. "type" .. n, "hbmenu")
		elseif e.kind == "spell" then
			set(e.mods .. "type" .. n, "spell")
			set(e.mods .. "spell" .. n, e.value)
		else
			set(e.mods .. "type" .. n, "macro")
			set(e.mods .. "macrotext" .. n, e.value)
		end
	end
	return out, menu
end

local function write(f, binds)
	local keys = {}
	local list_, menu = attrs(binds)
	for _, kv in ipairs(list_) do f:SetAttribute(kv[1], kv[2]) keys[#keys + 1] = kv[1] end
	if menu then f.hbmenu = openMenu end
	f.hbClickKeys = keys
end

-- ---------------------------------------------------------------- Blizzard's unit frames
local STATIC = { "PlayerFrame", "PetFrame", "TargetFrame", "TargetFrameToT", "FocusFrame", "FocusFrameToT" }
local COMPACT = { "^CompactPartyFrameMember%d+$", "^CompactPartyFramePet%d+$", "^CompactRaidFrame%d+$",
	"^CompactRaidGroup%d+Member%d+$" }
local seen = {}      -- party and raid frames the game set up, kept across combat
local managed = {}   -- every Blizzard frame HaploBox wrote to: { keys = { key = { orig, wrote } }, menu }

local function cliqueLoaded()
	local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	if not isLoaded then return false end
	local ok, v = pcall(isLoaded, "Clique")
	return ok and v and true or false
end
local function blizzardAllowed() return M.enabled and HB.db.clickBlizzard ~= false and not cliqueLoaded() end

-- a party or raid frame of Blizzard's (never a nameplate or a forbidden frame)
local function compactFrame(f)
	if type(f) ~= "table" or not f.SetAttribute then return false end
	if f.IsForbidden then
		local ok, forbidden = pcall(f.IsForbidden, f)
		if not ok or forbidden then return false end
	end
	local name = f.GetName and f:GetName()
	if type(name) ~= "string" then return false end
	for _, p in ipairs(COMPACT) do if name:match(p) then return true end end
	return false
end

local function blizzardFrames()
	local out, got = {}, {}
	local function add(f)
		if type(f) == "table" and f.SetAttribute and not got[f] then got[f] = true out[#out + 1] = f end
	end
	for _, n in ipairs(STATIC) do add(_G[n]) end
	for i = 1, 4 do add(_G["PartyMemberFrame" .. i]) add(_G["PartyMemberFrame" .. i .. "PetFrame"]) end
	local pool = PartyFrame and PartyFrame.PartyMemberFramePool
	if pool and pool.EnumerateActive then
		for f in pool:EnumerateActive() do add(f) add(f.PetFrame) end
	end
	local function addCompact(f) if compactFrame(f) then add(f) end end
	for i = 1, 5 do addCompact(_G["CompactPartyFrameMember" .. i]) addCompact(_G["CompactPartyFramePet" .. i]) end
	for i = 1, 40 do addCompact(_G["CompactRaidFrame" .. i]) end
	for g = 1, 8 do for m = 1, 5 do addCompact(_G["CompactRaidGroup" .. g .. "Member" .. m]) end end
	for f in pairs(seen) do add(f) end
	return out
end

-- Our keys on a Blizzard frame. A key we no longer want goes back to what it was; a
-- key someone else has written since we did is theirs (a fresh snapshot if we take it again).
local function blizzardWrite(f, binds)
	local own = managed[f] or { keys = {} }
	managed[f] = own
	local want, menu = attrs(binds)
	-- another addon's hbmenu field on this frame: the game would run it for our Menu
	-- type, so Menu bindings are left out on this frame (spells and macros still go on)
	if menu and f.hbmenu ~= nil and f.hbmenu ~= openMenu then
		local kept = {}
		for _, kv in ipairs(want) do if kv[2] ~= "hbmenu" then kept[#kept + 1] = kv end end
		want, menu = kept, false
	end
	local wanted = {}
	for _, kv in ipairs(want) do wanted[kv[1]] = true end
	for k, o in pairs(own.keys) do
		if not wanted[k] then
			if f:GetAttribute(k) == o.wrote then f:SetAttribute(k, o.orig) end
			own.keys[k] = nil
		end
	end
	for _, kv in ipairs(want) do
		local k, v = kv[1], kv[2]
		local o, now = own.keys[k], f:GetAttribute(k)
		if not o or now ~= o.wrote then
			o = { orig = now }
			own.keys[k] = o
		end
		f:SetAttribute(k, v)
		o.wrote = v
	end
	if menu and (f.hbmenu == nil or f.hbmenu == openMenu) then
		f.hbmenu, own.menu = openMenu, true
	elseif not menu and own.menu then
		if f.hbmenu == openMenu then f.hbmenu = nil end
		own.menu = nil
	end
end

local function blizzardRestore(f)
	local own = managed[f]
	if not own then return end
	for k, o in pairs(own.keys) do
		if f:GetAttribute(k) == o.wrote then f:SetAttribute(k, o.orig) end
	end
	if own.menu and f.hbmenu == openMenu then f.hbmenu = nil end
	managed[f] = nil
end

-- Blizzard's click bindings that change what a click on our frames does, by our key
-- (modifiers .. button): "wins" for a spell, macro or pet action on the same click
-- (the game runs it before the frame's attributes), "remap" for an interaction
-- binding that turns the click into another button. An interaction that maps a
-- button to itself (the default target and menu) changes nothing. The modifier text
-- comes from the game's GetStringFromModifiers; its wording per locale is not yet
-- checked in the game.
local BTYPE = Enum and Enum.ClickBindingType or {}
local NONE, INTERACTION = BTYPE.None or 0, BTYPE.Interaction or 3
local function blizzardBindings()
	local out = {}
	if not (C_ClickBindings and C_ClickBindings.GetProfileInfo) then return out end
	local ok, info = pcall(C_ClickBindings.GetProfileInfo)
	if not ok or type(info) ~= "table" then return out end
	local toString = GetStringFromModifiers or C_ClickBindings.GetStringFromModifiers
	local effective = C_ClickBindings.GetEffectiveInteractionButton
	for _, b in ipairs(info) do
		local n
		for i, name in ipairs(BUTTONS) do if name == b.button then n = i end end
		local mods = ""
		if toString and b.modifiers then
			local ok2, s = pcall(toString, b.modifiers)
			mods = ok2 and normMods((s or ""):gsub("[^%a]+", " ")) or nil
		end
		if n and mods and b.type ~= NONE then
			if b.type == INTERACTION then
				local ok3, to = false, nil
				if effective then ok3, to = pcall(effective, b.button, b.modifiers) end
				if ok3 and type(to) == "string" and to ~= b.button then out[mods .. n] = { remap = to } end
			else
				out[mods .. n] = { wins = true }
			end
		end
	end
	return out
end

local function conflicts()
	local blizz, out = blizzardBindings(), {}
	for _, e in ipairs(list()) do
		local c = blizz[e.mods .. e.button]
		if c then out[#out + 1] = { e = e, remap = c.remap } end
	end
	return out
end

local function clickName(e) return describe(e):match("^[^:]+") end
local function reportConflicts()
	for _, c in ipairs(conflicts()) do
		if c.remap then
			HB.print("click-casting: Blizzard's click bindings turn " .. clickName(c.e) .. " into " .. c.remap
				.. ", so HaploBox's binding there does not run (Options > Click Casting in the game)")
		else
			HB.print("click-casting: Blizzard's click binding on " .. clickName(c.e)
				.. " wins over HaploBox's (Options > Click Casting in the game)")
		end
	end
end

-- One frame: taken from click-casting addons and bound, or handed back. Out of combat.
local function applyFrame(f, binds, own)
	local given = HB.ClickCastGiven or {}
	do
		if own then
			if given[f] then
				ClickCastFrames[f] = nil   -- a click-casting addon lets go of it first
				given[f] = nil
			end
			clearOurs(f)
			write(f, binds)
			f:RegisterForClicks("AnyUp")
		elseif f.hbClickKeys or f.hbTaken then
			clearOurs(f)
			f:RegisterForClicks("AnyUp")
			ClickCastFrames = ClickCastFrames or {}
			ClickCastFrames[f] = true      -- handed back as it was before
			given[f] = true
		end
		f.hbTaken = own or nil
	end
end

-- The one way bindings reach the frames: out of combat, in one pass.
local function apply()
	if InCombatLockdown() then pending = true return end
	local waited = pending
	pending = false
	local binds = list()
	local own = M.enabled and #binds > 0
	for _, f in ipairs(frames()) do applyFrame(f, binds, own) end
	if own and blizzardAllowed() then
		for _, f in ipairs(blizzardFrames()) do blizzardWrite(f, binds) end
	else
		for f in pairs(managed) do blizzardRestore(f) end
	end
	-- an open editor drops "after combat" (other changes redraw it themselves)
	if waited and HB.RefreshSettingsViews then HB.RefreshSettingsViews() end
end
HB.Test.ClickCastPending = function() return pending end
HB.ApplyClickCast = apply

-- the game set up a party or raid frame (also a recycled one, or one whose unit comes later)
local function blizzardSeen(f)
	if not compactFrame(f) then return end
	seen[f] = true
	if not (M.enabled and #list() > 0 and blizzardAllowed()) then return end
	if InCombatLockdown() then pending = true return end
	blizzardWrite(f, list())
end

-- ---------------------------------------------------------------- editing
local function changed()
	if InCombatLockdown() then
		pending = true
		HB.print("click-casting: saved, applies after combat")
	else
		apply()
	end
	reportConflicts()
	if HB.RefreshSettingsViews then HB.RefreshSettingsViews() end
	if HB.RefreshClickBindLabels then HB.RefreshClickBindLabels() end
end

-- Adds or replaces the binding for this button and modifiers. Returns it, or nil and why.
function HB.AddClickBinding(button, mods, kind, value)
	local e = clean({ button = button, mods = mods, kind = kind, value = value })
	if not e then return nil, "use a button 1-5, modifiers alt/ctrl/shift, and spell <name> or macro <text>" end
	local l = list()
	local replaced = false
	for i, old in ipairs(l) do
		if old.button == e.button and old.mods == e.mods then l[i] = e replaced = true end
	end
	if not replaced then
		if #l >= MAX then return nil, "at most " .. MAX .. " bindings" end
		l[#l + 1] = e
	end
	changed()
	return e
end

function HB.RemoveClickBinding(i)
	local l = list()
	if not l[i] then return nil end
	local e = table.remove(l, i)
	changed()
	return e
end

function HB.ClearClickBindings()
	HaploBoxCharDB.clickBindings = {}
	changed()
end

-- ---------------------------------------------------------------- the settings editor
-- Pick a binding to remove it; below, a button, its modifiers, spell or macro and the
-- text, then Add (it replaces a binding on the same button and modifiers).
local MOD_CHOICES = { "", "shift-", "ctrl-", "alt-", "ctrl-shift-", "alt-shift-", "alt-ctrl-", "alt-ctrl-shift-" }
local MOD_TEXT = { [""] = "no modifier", ["shift-"] = "Shift", ["ctrl-"] = "Ctrl", ["alt-"] = "Alt",
	["ctrl-shift-"] = "Ctrl+Shift", ["alt-shift-"] = "Alt+Shift", ["alt-ctrl-"] = "Alt+Ctrl", ["alt-ctrl-shift-"] = "Alt+Ctrl+Shift" }
local BUTTON_CHOICES, BUTTON_TEXT_BY_N = {}, {}
for i, t in ipairs(BUTTON_TEXT) do BUTTON_CHOICES[i] = i BUTTON_TEXT_BY_N[i] = t end
local KIND_TEXT = { spell = "spell", macro = "macro", target = "Target", menu = "Menu" }

function BuildClickEditor(parent, y, width)
	local UI = HB.UI
	local ed = { form = { button = 2, mods = "", kind = "spell" } }
	local function line(h) local f = CreateFrame("Frame", nil, parent) f:SetPoint("TOPLEFT", 8, y) f:SetSize(width - 16, h) y = y - h - 4 return f end

	local head = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")
	head:SetPoint("TOPLEFT", 8, y - 4)
	head:SetWidth(width - 16)
	head:SetJustifyH("LEFT")
	head:SetText("Click-casting on the team rows and pet bars (this character). Easiest: the HaploBox click-cast button beside your spellbook.")
	y = y - 24

	-- the easy way: from the spellbook
	local row0 = line(22)
	ed.bind = UI.Button(row0, "Bind from the spellbook", 180, 20)
	ed.bind:SetPoint("LEFT")
	ed.bind:SetScript("OnClick", function() if HB.StartClickBind then HB.StartClickBind() end end)
	local hint = row0:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontDisableSmall")
	hint:SetPoint("LEFT", ed.bind, "RIGHT", 8, 0)
	hint:SetText("hover a spell, click with the buttons and keys you want")

	-- the saved bindings: pick one, then Remove
	local row1 = line(22)
	ed.pick = UI.Dropdown(row1, width - 110, {}, {}, function(v) ed.pick:SetValue(v) end)
	ed.pick:SetPoint("LEFT")
	ed.remove = UI.Button(row1, "Remove", 80, 20)
	ed.remove:SetPoint("LEFT", ed.pick, "RIGHT", 6, 0)
	ed.remove:SetScript("OnClick", function()
		if type(ed.pick.value) == "number" then HB.RemoveClickBinding(ed.pick.value) end
	end)

	-- a new binding
	local row2 = line(22)
	ed.button = UI.Dropdown(row2, 100, BUTTON_CHOICES, BUTTON_TEXT_BY_N, function(v) ed.form.button = v ed.button:SetValue(v) end)
	ed.button:SetPoint("LEFT")
	ed.mods = UI.Dropdown(row2, 130, MOD_CHOICES, MOD_TEXT, function(v) ed.form.mods = v ed.mods:SetValue(v) end)
	ed.mods:SetPoint("LEFT", ed.button, "RIGHT", 6, 0)
	ed.kind = UI.Dropdown(row2, 80, { "spell", "macro", "target", "menu" }, KIND_TEXT, function(v) ed.form.kind = v ed.kind:SetValue(v) end)
	ed.kind:SetPoint("LEFT", ed.mods, "RIGHT", 6, 0)
	local row3 = line(22)
	ed.value = UI.Input(row3, width - 110, "spell name, or macro text")
	ed.value:SetPoint("LEFT")
	ed.value:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	ed.add = UI.Button(row3, "Add", 80, 20)
	ed.add:SetPoint("LEFT", ed.value, "RIGHT", 6, 0)
	ed.status = parent:CreateFontString(nil, "ARTWORK", "HaploBoxGameFontDisableSmall")
	ed.status:SetPoint("TOPLEFT", 8, y)
	ed.status:SetWidth(width - 16)
	ed.status:SetJustifyH("LEFT")
	y = y - 30
	local function add()
		local e, why = HB.AddClickBinding(ed.form.button, ed.form.mods, ed.form.kind, ed.value:GetText())
		if e then ed.value:SetText("") ed.value:ClearFocus() end
		ed.error = not e and why or nil
		ed.refresh()
	end
	ed.add:SetScript("OnClick", add)
	ed.value:SetScript("OnEnterPressed", add)

	function ed.refresh()
		local l, blizz = list(), {}
		for _, c in ipairs(conflicts()) do blizz[c.e.mods .. c.e.button] = c end
		local choices, text = {}, {}
		for i, e in ipairs(l) do
			choices[i] = i
			local c = blizz[e.mods .. e.button]
			-- the mark first, so a long macro cannot push it out of the box
			local mark = c and (c.remap and "[Blizzard: " .. c.remap .. "] " or "[Blizzard wins] ") or ""
			local d = describe(e)
			if #d > 48 then d = d:sub(1, 45) .. "..." end
			text[i] = i .. ". " .. mark .. d
		end
		if #l == 0 then choices[1] = false text[false] = "no bindings: a left click targets" end
		ed.pick.choices, ed.pick.choiceText = choices, text
		ed.pick:SetValue(text[ed.pick.value] and ed.pick.value or choices[1])
		ed.remove:SetEnabled(#l > 0)
		ed.button:SetValue(ed.form.button)
		ed.mods:SetValue(ed.form.mods)
		ed.kind:SetValue(ed.form.kind)
		local msg = ed.error and ("|cffff5555" .. ed.error .. "|r")
			or (pending and "|cffffaa00Changes apply when combat ends.|r")
			or "Spells go to the row's member; a macro follows its own targeting. Blizzard's own click bindings run first."
		ed.status:SetText(msg)
	end
	ed.refresh()
	return y, ed.refresh, ed
end

-- /hb click list | add <1-5> [alt-ctrl-shift-] spell <name> | add ... macro <text> | add ... target|menu | remove <n> | clear
local function command(rest)
	local verb, args = (rest or ""):match("^(%S*)%s*(.-)$")
	verb = verb:lower()
	if verb == "add" then
		local button, tail = args:match("^(%d)%s+(.+)$")
		local mods = ""
		local m, after = (tail or ""):match("^([%a%-%+]+%-)%s+(.+)$")
		if m and normMods(m:gsub("[%-%+]", " ")) then mods, tail = normMods(m:gsub("[%-%+]", " ")), after end
		local kind, value = (tail or ""):match("^(%a+)%s+(.+)$")
		local bare = (tail or ""):lower():match("^%s*(%a+)%s*$")
		if not kind and (bare == "target" or bare == "menu") then kind = bare end
		local e, why = HB.AddClickBinding(button, mods, kind and kind:lower(), value)
		if e then HB.print("click-casting: " .. describe(e)) else HB.print("click-casting: " .. why) end
	elseif verb == "remove" then
		local e = HB.RemoveClickBinding(tonumber(args) or 0)
		HB.print(e and ("click-casting: removed " .. describe(e)) or "click-casting: no such binding")
	elseif verb == "clear" then
		HB.ClearClickBindings()
		if not pending then HB.print("click-casting: all bindings removed; HaploBox frames are back with your click-casting addon") end
	else
		local l = list()
		if #l == 0 then HB.print("click-casting: no bindings (a left click targets). /hb click add 2 spell Renew") end
		local blizz = blizzardBindings()
		for i, e in ipairs(l) do
			local c = blizz[e.mods .. e.button]
			local note = c and (c.remap and (" |cffff8800(Blizzard turns it into " .. c.remap .. ")|r") or " |cffff8800(Blizzard wins)|r") or ""
			HB.print(i .. ". " .. describe(e) .. note)
		end
		if pending then HB.print("click-casting: changes apply after combat") end
	end
end

function M:OnEnable()
	list()
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function() if pending then apply() end end)
	-- the game's click-binding window hides its highlights when it closes: check again
	self:RegisterEvent("CLICKBINDINGS_SET_HIGHLIGHTS_SHOWN", function(shown) if shown == false then reportConflicts() end end)
	if HB.SetupClickBind then HB.SetupClickBind(self) end
	-- Blizzard's frames: party and raid frames as the game sets them up, party rows as
	-- they are shown, a profile switch, and Clique loading late (it keeps them then)
	if CompactUnitFrame_SetUnit then hooksecurefunc("CompactUnitFrame_SetUnit", blizzardSeen) end
	for _, name in ipairs({ "InitializePartyMemberFrames", "UpdateMemberFrames" }) do
		if PartyFrame and type(PartyFrame[name]) == "function" then hooksecurefunc(PartyFrame, name, apply) end
	end
	self:RegisterEvent("GROUP_ROSTER_UPDATE", apply)
	self:RegisterEvent("ADDON_LOADED", function(name) if name == "Clique" then apply() end end)
	self:RegisterCallback("ProfileChanged", apply)
	self:RegisterSlash("click", command, "list | add <1-5> [shift-ctrl-alt-] spell <name> | add <1-5> [mods] macro <text> | add <1-5> [mods] target | add <1-5> [mods] menu | remove <n> | clear - click-casting on HaploBox frames")
	-- a row made later (the group header, a bigger team): bound like the others
	table.insert(HB.RowHooks.create, function(r)
		if r.awayRow then return end
		if InCombatLockdown() then pending = true return end
		local binds = list()
		local own = #binds > 0
		applyFrame(r, binds, own)
	end)
	-- the Mini Heal pet tiles: spells on a pet tile go to the pet
	table.insert(HB.RowHooks.petCreate, function(p)
		if InCombatLockdown() then pending = true return end
		local binds = list()
		applyFrame(p, binds, #binds > 0)
	end)
	apply()
	-- Blizzard's frames once the module counts as running (right after this start)
	C_Timer.After(0, apply)
	reportConflicts()
end
