-- Own windows: the collections window and its mounts page as HaploBox's window.

-- The game's collections journal (Camelot Blizzard_Collections, load on demand): the
-- collections keys toggle it; the micro button opens it too.
local function journal()
	local f = CreateFrame("Frame", "CollectionsJournal", UIParent)
	f.shown = false
	W.addonsLoaded = { Blizzard_Collections = true }
	return f
end

-- W.mounts: the displayed list, in order; each { name, spellID, icon, active, usable, collected,
-- favorite, faction, steady, hide, display, all, source, lore, fanfare, error }
local function mountGame()
	W.mounts, W.summoned, W.dismissed, W.unwrapped, W.picked, W.fanfaresCleared = {}, {}, 0, {}, {}, 0
	local function byID(id) for _, m in ipairs(W.mounts) do if m.id == id then return m end end end
	C_MountJournal = {
		GetNumDisplayedMounts = function() return #W.mounts end,
		GetDisplayedMountInfo = function(i)
			local m = W.mounts[i]
			if not m then return end
			return m.name, m.spellID, m.icon, m.active, m.usable, 0, m.favorite, m.faction ~= nil, m.faction, false,
				m.collected, m.id, m.steady
		end,
		GetNumMounts = function() return #W.mounts end,
		GetMountIDs = function() local ids = {} for _, m in ipairs(W.mounts) do ids[#ids + 1] = m.id end return ids end,
		GetMountInfoByID = function(id)
			local m = byID(id)
			if not m then return end
			return m.name, m.spellID, m.icon, m.active, m.usable, 0, m.favorite, m.faction ~= nil, m.faction, m.hide, m.collected
		end,
		GetMountInfoExtraByID = function(id) local m = byID(id) return m.display, m.lore, m.source end,
		GetMountAllCreatureDisplayInfoByID = function(id) return byID(id).all end,
		NeedsFanfare = function(id) local m = byID(id) return m ~= nil and m.fanfare == true end,
		ClearFanfare = function(id) byID(id).fanfare = nil W.unwrapped[#W.unwrapped + 1] = id end,
		ClearRecentFanfares = function() W.fanfaresCleared = W.fanfaresCleared + 1 end,
		SummonByID = function(id) W.summoned[#W.summoned + 1] = id end,
		Dismiss = function() W.dismissed = W.dismissed + 1 end,
		Pickup = function(i) W.picked[#W.picked + 1] = i end,
		GetMountLink = function(spellID) return "[mount " .. spellID .. "]" end,
		GetMountUsabilityByID = function(id) local m = byID(id) return m.usable, m.error end,
	}
	local function color(r, g, b) return { GetRGB = function() return r, g, b end } end
	NORMAL_FONT_COLOR, GRAY_FONT_COLOR, GREEN_FONT_COLOR = color(1, 0.82, 0), color(0.5, 0.5, 0.5), color(0.1, 1, 0.1)
	HIGHLIGHT_FONT_COLOR, RED_FONT_COLOR = color(1, 1, 1), color(1, 0.1, 0.1)
	MOUNTS, MOUNT, UNWRAP, BINDING_NAME_DISMOUNT, TOTAL_MOUNTS = "Mounts", "Mount", "Unwrap", "Dismount", "Total"
	MOUNT_JOURNAL_STEADY_FLIGHT_ONLY, NEW_CAPS, ERR_NO_RIDING_SKILL = "Steady flight only", "NEW", "No mounts"
	MOUNT_UNWRAP_TOOLTIP, MOUNT_SUMMON_TOOLTIP, COLLECTIONS = "Unwrap it", "Summon it", "Collections"
	SOUNDKIT.UI_TOYBOX_TABS = 5
	W.linked, MacroFrame = nil, nil
	ChatFrameUtil = { InsertLink = function(l) W.linked = l return true end }
	GameTooltip.SetMountBySpellID = function(self, id) self.mountSpell = id end
end

local function mount(id, o)
	o = o or {}
	o.id, o.name = id, o.name or ("Mount " .. id)
	o.spellID, o.icon = o.spellID or id * 10, o.icon or id * 100
	if o.usable == nil then o.usable = true end
	if o.collected == nil then o.collected = true end
	if o.display == nil and not o.noDisplay then o.display = id * 1000 end
	return o
end

-- the game's own key handling, as in the character tests
local function toggleGame() if CollectionsJournal:IsShown() then CollectionsJournal:Hide() else CollectionsJournal:Show() end end
local COMMANDS = { TOGGLECOLLECTIONS = toggleGame, TOGGLECOLLECTIONSMOUNTJOURNAL = toggleGame }
local function press(key)
	local o = W.overrides and W.overrides[key]
	if o and o.button then _G[o.button].scripts.OnClick(_G[o.button], o.mouse, true) return end
	local command = o and o.command or GetBindingAction(key)
	if COMMANDS[command] then COMMANDS[command]() end
end

local function start(on, keys)
	liveShowHide()
	journal()
	mountGame()
	W.mounts = { mount(1, { name = "Horse" }), mount(2, { name = "Raptor", usable = false }),
		mount(3, { name = "Drake", collected = false, usable = false }) }
	W.shift, W.combat = false, false
	W.bindings = keys or { TOGGLECOLLECTIONS = { "SHIFT-P" }, TOGGLECOLLECTIONSMOUNTJOURNAL = { "J" } }
	login({ modules = { ownwindows = true }, owMounts = on ~= false })
end

local function ours() return HB.Test.OwnWindow("collections") end
local function shown(f) return f ~= nil and f:IsShown() end
local function page() return ours().pages.mounts end
-- the rows laid out in a list tall enough for all of them
local function rows()
	local list = page().list
	list:SetHeight(400)
	list:Layout()
	local out = {}
	for _, r in ipairs(page().list.rows) do if r:IsShown() then out[#out + 1] = r end end
	return out
end

test("switched off: the keys stay the game's", function()
	start(false)
	eq(W.overrides and W.overrides.J, nil, "J not taken")
	press("J")
	eq(shown(CollectionsJournal), true, "the game's journal")
	eq(ours(), nil, "ours never built")
end)

test("the mount key opens ours on the mounts page; again closes it", function()
	start(true)
	eq(W.overrides.J.button, "HaploBoxOwnCollectionsKeymounts", "J is ours")
	press("J")
	eq(shown(ours()), true, "ours")
	eq(shown(CollectionsJournal), false, "the game's untouched")
	eq(ours().tab, "mounts", "on mounts")
	eq(#rows(), 3, "three rows")
	eq(page().count:GetText(), "Total: 2", "the collected mounts")
	press("J")
	eq(shown(ours()), false, "closed")
end)

test("the collections key opens ours on its last page; a second press closes it", function()
	start(true)
	eq(W.overrides["SHIFT-P"].button, "HaploBoxOwnCollectionsKeylast", "Shift-P is ours")
	press("SHIFT-P")
	eq(shown(ours()), true, "ours")
	eq(ours().tab, "mounts", "the first page on")
	press("SHIFT-P")
	eq(shown(ours()), false, "closed")
end)

test("the game's journal shows: ours closes and the keys are the game's until it hides", function()
	start(true)
	press("J")
	CollectionsJournal:Show()
	eq(shown(ours()), false, "ours closed")
	eq(W.overrides.J, nil, "J is the game's")
	press("J")
	eq(shown(CollectionsJournal), false, "the game's key closed the game's")
	eq(W.overrides.J.button, "HaploBoxOwnCollectionsKeymounts", "J is ours again")
end)

test("the game's journal opened in combat: a press still bound to ours leaves it be", function()
	start(true)
	W.combat = true
	CollectionsJournal:Show()
	eq(W.overrides.J ~= nil, true, "the override waits for combat's end")
	press("J")
	eq(shown(ours()), false, "ours stays closed")
	eq(shown(CollectionsJournal), true, "the game's stays open")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(W.overrides.J, nil, "after combat the key is the game's")
	CollectionsJournal:Hide()
	eq(W.overrides.J.button, "HaploBoxOwnCollectionsKeymounts", "ours again once it hides")
end)

test("Shift with a plain key runs the game's binding; a key with a modifier gets no Shift fallback", function()
	start(true, { TOGGLECOLLECTIONS = { "SHIFT-P" }, TOGGLECOLLECTIONSMOUNTJOURNAL = { "J" } })
	eq(W.overrides["SHIFT-J"].command, "TOGGLECOLLECTIONSMOUNTJOURNAL", "Shift-J: the game's binding")
	eq(W.overrides["SHIFT-SHIFT-P"], nil, "no fallback on Shift-P")
end)

test("rows: usable plain, collected but unusable red, not collected faded", function()
	start(true)
	press("J")
	local r = rows()
	eq(r[1].name:GetText(), "Horse", "first")
	eq(r[1].icon.desaturated, false, "usable: full colour")
	eq(r[1].tint:IsShown(), false, "usable: no red")
	eq(r[2].icon.desaturated, true, "unusable: desaturated")
	eq(r[2].icon.vertex[1] > r[2].icon.vertex[2], true, "unusable: red icon")
	eq(r[2].tint:IsShown(), true, "unusable: red row")
	eq(r[3].tint:IsShown(), false, "not collected: no red")
	eq(r[3].icon.alpha, 0.25, "not collected: faded")
	eq(r[1].selected:IsShown(), true, "the first is picked")
end)

test("a new mount shows NEW and the gift icon; favourite, faction and steady flight marks", function()
	start(true)
	W.mounts = { mount(1, { fanfare = true, usable = false, favorite = true, faction = 1, steady = true }) }
	press("J")
	local r = rows()[1]
	eq(r.new:IsShown(), true, "NEW")
	eq(r.icon.texture, "Interface/Icons/Item_Shop_GiftBox01", "the gift icon")
	eq(r.icon.desaturated, false, "a new one is plain")
	eq(r.favorite:IsShown(), true, "the star")
	eq(r.faction.atlas, "MountJournalIcons-Alliance", "the faction")
	eq(r.steady:IsShown(), true, "steady flight only")
	eq(page().use:GetText(), "Unwrap", "Unwrap")
	eq(page().use:IsEnabled(), true, "enabled while new")
end)

test("a click picks a mount: its name, source, description and model", function()
	start(true)
	W.mounts[2].source, W.mounts[2].lore = "Vendor", "Fast."
	press("J")
	rows()[2].scripts.OnClick(rows()[2], "LeftButton")
	eq(page().name:GetText(), "Raptor", "the name")
	eq(page().source:GetText(), "Vendor", "the source")
	eq(page().lore:GetText(), "Fast.", "the description")
	eq(page().model.model.displayInfo, 2000, "its creature")
	eq(page().use:IsEnabled(), false, "not usable: Mount disabled")
end)

test("a mount without its own display shows the first of its displays", function()
	start(true)
	W.mounts = { mount(1, { noDisplay = true, all = { { creatureDisplayID = 77 } } }) }
	press("J")
	eq(page().model.model.displayInfo, 77, "the first display")
end)

test("no mounts at all: the game's message", function()
	start(true)
	W.mounts = {}
	press("J")
	eq(page().none:IsShown(), true, "the message")
	eq(page().info:IsShown(), false, "nothing picked")
	eq(page().use:IsEnabled(), false, "Mount disabled")
end)

test("Shift-click links the mount; with the macro frame open, its spell's name", function()
	start(true)
	press("J")
	W.modified = { CHATLINK = true }
	rows()[1].scripts.OnClick(rows()[1], "LeftButton")
	eq(W.linked, "[mount 10]", "the link")
	MacroFrame = CreateFrame("Frame", "MacroFrame", UIParent)
	C_Spell.GetSpellName = function(id) return "spell " .. id end
	rows()[1].scripts.OnClick(rows()[1], "LeftButton")
	eq(W.linked, "spell 10", "the name into the macro")
	W.modified = nil
end)

test("a drag picks up a collected mount, not one still to collect", function()
	start(true)
	press("J")
	rows()[2].scripts.OnDragStart(rows()[2])
	rows()[3].scripts.OnDragStart(rows()[3])
	eq(#W.picked, 1, "one picked up")
	eq(W.picked[1], 2, "by its displayed index")
end)

test("Mount summons, Dismount dismisses, Unwrap clears the new mark", function()
	start(true)
	press("J")
	page().use.scripts.OnClick(page().use)
	eq(W.summoned[1], 1, "summoned")
	W.mounts[1].active = true
	fire("COMPANION_UPDATE", "MOUNT")
	eq(page().use:GetText(), "Dismount", "Dismount")
	page().use.scripts.OnClick(page().use)
	eq(W.dismissed, 1, "dismissed")
	W.mounts[1].active, W.mounts[1].fanfare = false, true
	fire("COMPANION_UPDATE", "MOUNT")
	page().use.scripts.OnClick(page().use)
	eq(W.unwrapped[1], 1, "unwrapped")
	eq(page().use:GetText(), "Mount", "Mount again")
end)

test("the Mount button's tooltip names why the mount cannot be used, while it is off too", function()
	start(true)
	W.mounts[1].error, W.mounts[1].usable = "You can't mount here.", false
	press("J")
	eq(page().use:IsEnabled(), false, "off")
	eq(page().use.motionWhileDisabled, true, "its tooltip still shows")
	page().use.hooks.OnEnter[1](page().use)
	local found = false
	for _, l in ipairs(GameTooltip.lines or {}) do if l == "You can't mount here." or (type(l) == "table" and l[1] == "You can't mount here.") then found = true end end
	eq(found, true, "the error line")
end)

test("the list repaints on mount events only, and closing clears the recent fanfares", function()
	start(true)
	press("J")
	W.mounts[1].name = "Steed"
	fire("COMPANION_UPDATE", "CRITTER")
	eq(rows()[1].name:GetText(), "Horse", "a pet's update: no repaint")
	fire("COMPANION_UPDATE", "MOUNT")
	eq(rows()[1].name:GetText(), "Steed", "a mount's update: repainted")
	W.mounts[1].name = "Charger"
	fire("MOUNT_JOURNAL_USABILITY_CHANGED")
	eq(rows()[1].name:GetText(), "Charger", "usability: repainted")
	press("J")
	eq(W.fanfaresCleared, 1, "cleared on close")
end)

test("a mount whose spell the game keeps from us is left out; no link is put in chat without one", function()
	start(true)
	W.mounts[2].spellID = 15
	W.secrets = { [15] = true }
	press("J")
	eq(#rows(), 2, "two rows")
	C_MountJournal.GetMountLink = function() return nil end
	W.modified = { CHATLINK = true }
	rows()[1].scripts.OnClick(rows()[1], "LeftButton")
	eq(W.linked, nil, "no link: nothing inserted")
	W.modified = nil
end)

test("a mount the game keeps from us is left out", function()
	start(true)
	W.mounts[2].name = 13
	W.secrets = { [13] = true }
	press("J")
	eq(#rows(), 2, "two rows")
	eq(rows()[2].name:GetText(), "Drake", "the unreadable one skipped")
end)
