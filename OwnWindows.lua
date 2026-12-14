-- Own windows: HaploBox's own windows in place of the game's, each on its own switch (off in
-- code). A window file registers its window with HB.OwnWindows.Register(def):
--   def = { id, settings (its switches: on while any is on), frame (the game frame's name), addon (the game's
--           load-on-demand addon), loaded = fn() is it loaded, load = fn() loads it with the
--           game's loader and answers whether it is there, open = fn(contextKey) the game's own opener (a panel's with the context key the game's window goes back to), title, name (frame name
--           part), posKey, size = { w, h }, build = fn(win), refresh = fn(win) on each show,
--           kind (below) }
-- The game's window is taken over by how it opens (def.kind):
--   "plain": a frame that is no UI panel (the game's panel manager keeps no slot for it) is
--            hidden from its OnShow and ours toggles instead, in combat too; the game's Toggle
--            then toggles ours.
--   "panel": a UI panel is closed from its OnShow with HideUIPanel, out of combat only, and
--            ours shows (a game opening never closes ours); in combat, or when the panel
--            stays shown, the game's window stays and ours closes.
-- Shift held at the opening, or the window's "Game window" button (a window with def.open), lets the game's window
-- stay and closes ours; so does a window switched off (its hook stays until a /reload, doing
-- nothing). One of the two shows at a time. Optional: def.start(part) once when the window
-- is first on (its events), def.redirected(gameFrame, win) after a redirect closed the
-- game's panel (before ours shows), def.handedOver() after the game's window stays and ours closed,
-- def.passes(gameFrame) true when this opening stays the game's (a page not ours yet).
--   "keys": a window HaploBox never opens or closes (the game's runs it tainted from addon
--            code, and the taint stays in its fields): ours opens only from our keys and our
--            own entry points; when the game's shows, ours closes and our keys step aside, so
--            the game's own bindings run until it hides. Shift with a key runs the game's
--            binding (an override to the command itself, where that Shift key is unbound).
--            HaploBox's own binding for it toggles ours (OW.Toggle). def.switched(win) runs when
--            one of its switches changes while ours shows. With no def.frame, a window of
--            HaploBox's own that takes no game window (the guild view beside the game's).
--   "request": a window the game shows when the answer to a request it sent arrives (inspect:
--            the game's opener def.request asks the server, its frame shows on def.event). A
--            post-hook on the opener: while ours is on and Shift is not held,
--            def.accept(true, ...) may take the request, and the game frame's def.event is
--            unregistered so it never shows; otherwise (def.accept(false, ...) or not taken)
--            the event is registered again, the game's frame answers as before and ours
--            closes. On def.event, def.answer(...) true shows ours, painted by def.show(win).
--            Switched off, def.cancel() drops a request taken and the game's event is back.
--            No Game window button: the game's opener would run from addon code.
--   "event": a window the game shows from its own frames' events (the NPC dialog): while ours
--            is switched on, def.routes = { { frame, events } } are unregistered from the
--            game's frames, so the game's never shows, and ours answers those events itself
--            (def.start). The switch applies at once both ways (RegisterEvent puts the game's
--            route back as it was): switched on while def.busy() (a game session open), the
--            route waits until one of def.ends has passed; switched off, ours closes and the
--            game's frames get their events again. Closing ours ends the session with
--            def.finish() unless the game ended it (OW.EndSession). def.when(), optional: the
--            route is ours only while it is true too; OW.Reroute(id) applies its change, both
--            ways after any open session (ours or the game's) has ended. def.begins, optional:
--            the events that start a session before any frame shows (a book's text on its
--            way); from the begin to def.ends the session stays with the side it began on,
--            whatever the switch, and switched off before ours shows it ends (def.finish). No Shift and no Game window
--            button: the event has passed, and handing it to the game's frame from addon code
--            would run it tainted.
--   "interaction": a window the game's interaction manager opens (a trainer): our frame is
--            registered for def.interaction (RegisterPlayerInteraction) and def.unroute()
--            turns off any other route of the game's (an internal event); def.showEvent opens
--            ours too, def.closeEvent and the manager's hide close it, and closing ours ends
--            the game's session with def.finish() unless the game ended it. The route is
--            installed at login or reload only, while the switch is on, and serves the whole
--            session: the switch applies after a /reload both ways (the game's own route,
--            locals of its code, cannot be put back from addon code), and a live game session
--            is never taken. No Shift and no Game window button: the game's window would show
--            from addon code. def.opened(win) before each opening, def.ended() after each.
--   "beside": a panel of HaploBox's beside a game window that stays the game's (the flight list
--            beside the flight map): while the window is on, def.frame's show builds ours
--            (def.build), places it (def.place(panel, gameFrame)) and shows it (def.refresh on
--            each show); the game window's hide hides it, and so does switching it off, at once.
--            No keys, no Shift and no Game window button.
-- A panel window may also take: def.switches, the game frame's method that changes its page
-- while it is shown (hooked: the same redirect runs after it). A window may take:
-- def.bindings = { command = tab },
-- the game's key binding commands whose keys open ours on that tab (tab "last": the page ours
-- showed last; a second press closes ours on any page) through override
-- bindings set out of combat, with def.blocked(tab) (the game refuses that page; tab nil: the whole window), def.openTab(tab)
-- (the game's opener for that tab; not for "keys"), def.tabOf(win) and def.select(win, tab); def.tabOn(tab)
-- answers whether that page of a window with several switches is on (an off page stays the
-- game's: its key and the game's page are not taken, and ours closes when it shows it).
-- def.secure: the window holds secure buttons (HB.SecureLayer, as win.layer before build).
-- It is built as soon as it is on, out of combat, so its page and buttons are ready before
-- any combat; its keys are bound only then, and in combat they show or hide the layer.
-- OW.Yield(id, on): an open "interaction" or "event" session's window steps aside for another
-- addon's window (on: ours hides, the game's session stays open, def.yielded() drops what ours
-- had pending) and comes back (off); a second opening of a yielded session does not show ours,
-- and def.ended runs once when the game ends it.
local HB = HaploBox
local OW = {}
HB.OwnWindows = OW

local M = HB.NewModule("ownwindows", { title = "Own windows", default = false,
	help = "HaploBox's own windows in place of the game's, each on its own switch.",
	defaults = { owDressUp = false, owItemText = false, owDialog = false, owTrainer = false, owMerchant = false, owGuildBank = false, owGuild = false, owFriends = false, owCalendar = false, owChannels = false, owLoot = false, owStable = false, owFlightList = false, owClock = false, owAddons = false, owGear = false, owInspect = false, owReputation = false, owCurrency = false, owPvp = false, owSkills = false, owStatistics = false, owSpellbook = false, owMounts = false, owPets = false, owToys = false, owTalents = false },
	options = {
		screen = {
			{ "owClock", "toggle", "Own window: clock",
				help = "The clock with its alarm and stopwatch opens as HaploBox's window, from the minimap clock too. Shift-click, or its Game window button, opens the game's clock, where the alarm's time and message are set." },
			{ "owAddons", "toggle", "Own window: add-on list",
				help = "The add-on list opens as HaploBox's window from the game menu (out of combat; in combat the game's list opens). Shift, or its Game window button, opens the game's list, starting from the saved state." },
			{ "owGear", "toggle", "Own window: character, gear",
				help = "The character window's gear tab opens as HaploBox's window, from its key (C), in combat too: your gear slots (click, drag or drop to swap; Shift-click links) and your model (drop an item on it to wear it). Right-click does not use an item: use it from your action bars. Your stats beside them, from the game's own figures, your gear sets (pick, equip, save, edit, delete) or your titles to choose one. Hold Alt over a slot for the items that fit it. The game's character window (the character button, or Shift with our key) stays the game's, its tabs too; while it shows, our keys are the game's." },
			{ "owInspect", "toggle", "Own window: inspect",
				help = "Inspecting someone (the unit menu's Inspect, or /inspect) opens HaploBox's window: their gear (tooltips and links), model, level, spec and class, and their look in the dressing room. Shift while choosing Inspect opens the game's window." },
			{ "owReputation", "toggle", "Own window: character, reputation",
				help = "The character window's reputation tab opens as HaploBox's window, from its key (U), in combat too. The game's character window (the character button, C while the gear tab is off, or Shift with our key) stays the game's, its tabs too; while it shows, our keys are the game's." },
			{ "owCurrency", "toggle", "Own window: character, currency",
				help = "The character window's currency tab opens as HaploBox's window, from its key, in combat too. The transfer opens the game's own menu. The backpack's currencies open the game's window. The game's character window (the character button, C while the gear tab is off, or Shift with our key) stays the game's, its tabs too; while it shows, our keys are the game's." },
			{ "owPvp", "toggle", "Own window: character, PvP",
				help = "The character window's PvP tab opens as HaploBox's window, read-only, from its key, in combat too. The game's character window (the character button, C while the gear tab is off, or Shift with our key) stays the game's, its tabs too; while it shows, our keys are the game's." },
			{ "owSkills", "toggle", "Own window: character, skills",
				help = "The character window's skills tab in HaploBox's window, from its Skills tab (open the window with one of its keys). The game's character window (the character button, C while the gear tab is off, or Shift with our key) stays the game's, its tabs too; while it shows, our keys are the game's." },
			{ "owSpellbook", "toggle", "Own window: spellbook",
				help = "The spellbook opens as HaploBox's window, from its keys and the game's ways in; the talents stay the game's. Click a spell to cast it. In combat a spell shown when combat started still casts, and the page, tab, search and filters stay as they were until it ends. Shift, or the Game window button, opens the game's." },
			{ "owMounts", "toggle", "Own window: collections, mounts",
				help = "The collections window's mounts page opens as HaploBox's window, from the collections key and the mount journal key, in combat too: your mounts (click one for its model, source and description; drag one to your action bars; Shift-click links it; right-click to mount or set it as a favourite), the search and filters (the game's own, shared with its window), the count, and Mount, Dismount or Unwrap for the one shown. The game's collections window (the micro button) stays the game's; while it shows, our keys are the game's. The Shift fallback to the game's window exists only on a key without a modifier whose Shift chord is free, so on Shift+P use the micro button." },
			{ "owPets", "toggle", "Own window: collections, pets",
				help = "The collections window's pets page opens as HaploBox's window, from the collections key and the pet journal key, in combat too: your pets (click one for its model; hover its name for the source and description; drag one to your action bars; Shift-click links it; right-click to summon or set it as a favourite), the search and filters (the game's own, shared with its window), the count, and Summon, Dismiss or Unwrap for the one shown. The game's collections window (the micro button) stays the game's; while it shows, our keys are the game's." },
			{ "owToys", "toggle", "Own window: collections, toys",
				help = "The collections window's toys page opens as HaploBox's window, from the collections key and the toy box key, in combat too: your toys and the ones still to collect, a page at a time (the arrows or the mouse wheel). Click an owned toy to use it, out of combat only: in combat you can still turn pages, search, filter, link toys and set favourites. Drag one to your action bars; Shift-click links it; right-click to set it as a favourite; click a new one to open it. The search and filters are the game's own, shared with its window. The game's collections window (the micro button) stays the game's; while it shows, our keys are the game's." },
			{ "owStatistics", "toggle", "Own window: character, statistics",
				help = "The character window's statistics tab in HaploBox's window, read-only, from its Statistics tab (open the window with one of its keys). The game's character window (the character button, C while the gear tab is off, or Shift with our key) stays the game's, its tabs too; while it shows, our keys are the game's." },
			{ "owTalents", "toggle", "Own window: talents",
				help = "The talents open as HaploBox's window from the talents key, in combat too: your active spec's tree as the game lays it out, each talent's rank and state, the links between talents, the gates, each tree's points spent and the points left. Hover a talent for its tooltip; Shift-click links it; drag one to your action bars. Click to learn a rank, right-click to unlearn one; Apply learns the changes, Undo drops them, Reset refunds a tree. The game's talent window (the micro button, inspect, or Shift with our key) stays the game's; while it shows, our key is the game's." },
			{ "owDialog", "toggle", "Own window: NPC dialog",
				help = "Talking to an NPC opens HaploBox's window for its gossip and its quests: the NPC's text, the quests it offers and those you can hand in, its options and its friendship." },
			{ "owTrainer", "toggle", "Own window: trainer",
				help = "Trainers open HaploBox's window: what they teach, with its cost and requirements, the game's filters, categories and Train. A change of this switch applies after a /reload." },
			{ "owDressUp", "toggle", "Own window: dressing room",
				help = "Previews (Ctrl-click an item or a link, a mount, a pet or an appearance) open in HaploBox's dressing room: items add up on your model until you close it, Reset puts your own gear back, Undress takes it all off, and Link posts the outfit in chat. Mounts and pets show on their own. In combat, or with Shift, the game's dressing room opens. Outfits (save, rename, delete), the outfit's slot list and a set's item list stay in the game's dressing room." },
			{ "owItemText", "toggle", "Own window: books and letters",
				help = "Books, letters and plaques open in HaploBox's window: the title, the text in the game's fonts for its material, who wrote it, the page number with Previous and Next, and the translation bar. Switched on, it takes the next book after one the game has open or is opening. Switched off, HaploBox's window closes with its book at once, also one still opening: open it again." },
			{ "owLoot", "toggle", "Own window: loot",
				help = "Loot opens in HaploBox's window: each item, currency and coin with its quality, count and the game's tooltip; click to take it. It opens at its own place, or under the mouse with the game's \"Loot under mouse\" setting. Master loot keeps the game's window." },
			{ "owStable", "toggle", "Own window: pet stable",
				help = "The hunter's stable opens in HaploBox's window: the pet you pick with its level, family, loyalty, happiness and diet, its model and experience; your current pet and the stabled ones (click to show one, drag a pet onto another slot to swap them), and buying a stable slot. Switched on, it takes the next stable after one the game has open." },
			{ "owFlightList", "toggle", "Own window: flight list",
				help = "A list beside the game's flight map (which stays the game's): where you are, then every place you can fly to by name, with its zone and fare, and a filter box. Hover a place to see its route on the map; click it to fly there." },
			{ "owMerchant", "toggle", "Own window: merchant",
				help = "Vendors open HaploBox's window: their wares a page at a time (the arrows or the mouse wheel), the last item you sold, and the items you can buy back. Right-click to buy, left-click to pick up and drop into a bag, Shift-click to buy several; the game's questions come first where it asks them. Repair, Sell all junk, the item filter and the merchant's currencies as the game's; it steps aside while TradeSkillMaster's vendoring window shows. A change of this switch applies after a /reload." },
			{ "owGuildBank", "toggle", "Own window: guild bank",
				help = "The guild bank opens HaploBox's window: the bank's tabs (a grey one you may not view), its items (click to pick up or drop, right-click to take one into your bags, Shift-click to split a stack, modified clicks to link), the game's item search, the tab's access and the withdrawals you have left, the guild's money with Deposit and Withdraw, the guild's emblem, the item and money logs, each tab's info text (edited by those the guild lets), and buying a tab for the guild master. Right-click a bag item to deposit it. A change of this switch applies after a /reload." },
			{ "owGuild", "toggle", "Own window: guild view",
				help = "A read-only guild view beside the game's guild and communities window (which stays the game's): the roster as the game shows it, sorted by a column's title (a second click reverses), with Show offline; the guild's message, challenges, information and news with the game's news filters; the guild's event log; its perks, rewards and reputation. Opens with its key (Esc > Options > Keybindings > AddOns > HaploBox), /hb guild or the minimap's Guild view button; the game's key still opens the game's window." },
			{ "owFriends", "toggle", "Own window: friends",
				help = "The friends window opens as HaploBox's window from the social keys, in combat too: your Battle.net friends under Favorites and Friends (click a title to fold it), each with their presence, name, character and where, the game's tooltip, its right-click menu and the invite button; your presence and BattleTag above them. Pages for Quick Join (join a group your friends queue with), friend requests (accept, decline, block invites) and the ignore and block lists, and Add Friend. /hb friends shows or hides it. The game's friends window (the Quick Join button and toasts, or Shift with our key) stays the game's; while it shows, our keys are the game's." },
			{ "owCalendar", "toggle", "Own window: calendar",
				help = "The calendar opens as HaploBox's window wherever the game's would (the minimap clock, /calendar, a calendar link, the guild news): the month with its events, holidays and raid lockouts, the game's tooltip for each day, a day's events in a list beside it (right-click one to answer it), the holiday and raid descriptions, a player's, guild's or community event with your answers and its invite list, and the game's filters. Making and editing events stays in the game's calendar (Shift when opening it, or the Game window button)." },
			{ "owChannels", "toggle", "Own window: chat channels",
				help = "The chat channels window opens as HaploBox's window wherever the game's would (its key, the chat window's channels button, a channel link): your channels under their headers (click a header to fold it), the members of the channel you pick with their owner, moderator, guide and newcomer marks and the game's right-click menu (whisper, target, promote, report), Join and Leave on a channel's right-click menu, and Add for a new channel with an optional password. /hb channels shows or hides it. Voice chat and the community channels stay in the game's window (Shift when opening it, or the Game window button)." },
		},
	},
})

local defs = {}       -- id -> def
local wins = {}       -- id -> our window, made on its first open
local passOnce = {}   -- id -> true: the next show of the game's window stays (our Game window button)
local hooked = {}     -- id -> true once the game frame's OnShow is hooked
local installed = {}  -- id -> true: an "interaction" window's route serves this session
local visit = {}      -- id -> "ours" or "game": the side an "event" session with def.begins began on
local tracked = {}    -- id -> true: its def.begins and def.ends are watched
local sessions = {}   -- id -> true: the game's session of an "interaction" or "event" window is open
local yielded = {}    -- id -> true: that open session's window stepped aside (OW.Yield)
local routed = {}     -- id -> true: an "event" window's routes are ours
local panels = {}     -- id -> a "beside" window's panel, made on its first show
local openGame, bindKeys

function OW.Register(def)
	def.switchedBy = {}
	for _, s in ipairs(def.settings) do def.switchedBy[s] = true end
	defs[def.id] = def
end

local function switched(def)
	for _, s in ipairs(def.settings) do
		if HB.db[s] == true then return true end
	end
	return false
end
local function on(def)
	if def.kind == "interaction" then return installed[def.id] == true end
	if def.kind == "event" then return routed[def.id] == true end
	return M.enabled and switched(def)
end
local function tabOn(def, tab) return not def.tabOn or def.tabOn(tab) end

-- a "beside" window's panel: shown beside its game window while both are on and shown
-- blizzard: own-windows
local function showBeside(def)
	local game, p = _G[def.frame], panels[def.id]
	if not (on(def) and game and game:IsShown()) then
		if p then p:Hide() end
		return
	end
	if not p then
		p = CreateFrame("Frame", "HaploBoxOwn" .. def.name .. "Panel", UIParent)
		p:SetSize(def.size[1], def.size[2])
		p:SetFrameStrata(game:GetFrameStrata())
		p:EnableMouse(true)
		p:Hide()
		HB.Style.Border(p)
		p.title = HB.Style.Text(p, 13, "accent")
		p.title:SetPoint("TOPLEFT", 8, -8)
		p.title:SetText(def.title)
		def.build(p)
		p:SetScript("OnShow", function(self) def.refresh(self) end)
		panels[def.id] = p
	end
	p:ClearAllPoints()
	def.place(p, game)
	if p:IsShown() then def.refresh(p) else p:Show() end
end

-- blizzard: own-windows
local function hookBeside(def)
	if hooked[def.id] or not _G[def.frame] then return end
	hooked[def.id] = true
	_G[def.frame]:HookScript("OnShow", function() showBeside(def) end)
	_G[def.frame]:HookScript("OnHide", function() if panels[def.id] then panels[def.id]:Hide() end end)
end

local reroute

local function window(def)
	local w = wins[def.id]
	if w then return w end
	w = HB.Unlock.Window("HaploBoxOwn" .. def.name .. "Window", { id = "own" .. def.id, title = def.title,
		posKey = def.posKey, defaultPoint = { "CENTER", 0, 80 },
		onShow = function(self) if def.refresh then def.refresh(self) end end })
	w:SetSize(def.size[1], def.size[2])
	if def.open then
		w.gameButton = HB.UI.Button(w, "Game window", 96, 20)
		w.gameButton:SetPoint("TOPRIGHT", w.close, "TOPLEFT", -4, 0)
		w.gameButton:SetScript("OnClick", function() openGame(def.id) end)
	end
	if def.secure then w.layer = HB.SecureLayer.New(w, "HaploBoxOwn" .. def.name .. "Layer") end
	def.build(w)
	if def.kind == "interaction" or def.kind == "event" then
		-- closed by the player (close, Esc): the game's session ends too
		w:HookScript("OnHide", function()
			if yielded[def.id] then return end
			if sessions[def.id] then
				sessions[def.id] = nil
				def.finish()
			end
			if def.ended then def.ended() end
			-- a route waiting for this session (def.when) goes back before the next event
			if def.kind == "event" then reroute(def) end
		end)
	end
	-- a panel opened from the game menu goes back to it when the player closes ours, as the
	-- game's does; hooked after the window's own close handling, which runs first
	-- blizzard: own-windows
	w:HookScript("OnHide", function(self)
		local key = self.returnKey
		self.returnKey = nil
		if key ~= nil and key == G_GameMenuFrameContextKey and not InCombatLockdown() then ShowUIPanel(GameMenuFrame) end
	end)
	wins[def.id] = w
	return w
end

local function toggleOurs(def)
	local w = window(def)
	w:SetShown(not w:IsShown())
end

-- the game's window stays: ours closes
local function giveWay(def)
	local w = wins[def.id]
	if not (w and w:IsShown()) then return end
	w.returnKey = nil   -- the game's window keeps its own way back
	w:Hide()
	if def.handedOver then def.handedOver() end
end

-- the game's panel shows (or changes its page): ours instead, out of combat
-- blizzard: own-windows
local function takeOver(def, self)
	if passOnce[def.id] then passOnce[def.id] = nil return end
	if not on(def) then return end
	if IsShiftKeyDown() or (def.passes and def.passes(self)) then giveWay(def) return end
	if def.kind == "plain" then
		self:Hide()
		toggleOurs(def)
		return
	end
	if InCombatLockdown() then giveWay(def) return end
	local key = self.uiPanelContextKey   -- where the game's would go back to on close
	HideUIPanel(self)
	if self:IsShown() then giveWay(def) return end
	local w = window(def)
	if def.redirected then def.redirected(self, w) end
	if key then w.returnKey = key end   -- a later opener without one keeps the way back
	-- closing the game's panel brought the menu back (UIPanel.FrameHidden): ours takes its place
	if key ~= nil and key == G_GameMenuFrameContextKey and GameMenuFrame:IsShown() then HideUIPanel(GameMenuFrame) end
	w:Show()
end

-- the game sent a request (its opener has run): ours takes it, or the game's frame answers it
-- as before and ours closes
-- blizzard: own-windows
local function onRequest(def, ...)
	local game = _G[def.frame]
	if def.accept(on(def) and not IsShiftKeyDown(), ...) then
		game:UnregisterEvent(def.event)
	else
		game:RegisterEvent(def.event)
		giveWay(def)
	end
end

local function onAnswer(def, ...)
	if not (on(def) and def.answer(...)) then return end
	local w = window(def)
	def.show(w)
	w:Show()
end

-- the game opened its interaction: ours shows (again, when both of its routes came)
local function openSession(def)
	if yielded[def.id] and sessions[def.id] then return end
	local w = window(def)
	sessions[def.id] = true
	if def.opened then def.opened(w) end
	if w:IsShown() then def.refresh(w) else w:Show() end
end

-- the game ended it: ours closes without ending it again
local function endSession(def)
	if not sessions[def.id] then return end
	sessions[def.id] = nil
	if yielded[def.id] then
		yielded[def.id] = nil
		if def.ended then def.ended() end
		if def.kind == "event" then reroute(def) end
		return
	end
	if wins[def.id] then wins[def.id]:Hide() end
end

-- An "event" window's routes follow its switch: taken while it is on and no game session
-- is open, given back at once when it is off (ours closes first, ending its session).
-- blizzard: own-windows
function reroute(def)
	if not hooked[def.id] then return end
	local want = switched(def) and (not def.when or def.when())
	if want == (routed[def.id] == true) then return end
	if want then
		if def.busy() or visit[def.id] == "game" then return end   -- after the game's session ends (def.ends)
		for _, r in ipairs(def.routes) do
			for _, e in ipairs(r.events) do _G[r.frame]:UnregisterEvent(e) end
		end
		routed[def.id] = true
	else
		if switched(def) then
			-- def.when turned false: after the open session ends (def.ends)
			if sessions[def.id] or def.busy() or visit[def.id] == "ours" then return end
		elseif visit[def.id] == "ours" and not sessions[def.id] then
			-- switched off before ours showed its session: it ends, so the game's frame never
			-- gets the rest of a session it did not begin
			visit[def.id] = nil
			def.finish()
		end
		routed[def.id] = nil
		if wins[def.id] then wins[def.id]:Hide() end
		for _, r in ipairs(def.routes) do
			for _, e in ipairs(r.events) do _G[r.frame]:RegisterEvent(e) end
		end
	end
end

-- whose a session with def.begins is, from its begin to its end, whatever the switch
local function track(def)
	if tracked[def.id] then return end
	tracked[def.id] = true
	for _, e in ipairs(def.begins) do M:RegisterEvent(e, function() visit[def.id] = routed[def.id] and "ours" or "game" end) end
	for _, e in ipairs(def.ends) do M:RegisterEvent(e, function() visit[def.id] = nil end) end
end

local function watchRoute(def)
	if def.kind ~= "event" or hooked[def.id] then return end
	hooked[def.id] = true
	-- once the game's frame has answered the end of its session
	for _, e in ipairs(def.ends) do M:RegisterEvent(e, function() C_Timer.After(0, function() reroute(def) end) end) end
	reroute(def)
end

-- blizzard: own-windows
local function install(def)
	if installed[def.id] then return end
	installed[def.id] = true
	RegisterPlayerInteraction(def.interaction, { frame = "HaploBoxOwn" .. def.name .. "Window",
		showFunc = function() openSession(def) end, hideFunc = function() endSession(def) end })
	if def.unroute then def.unroute() end
	M:RegisterEvent(def.showEvent, function() openSession(def) end)
	M:RegisterEvent(def.closeEvent, function() endSession(def) end)
end

-- blizzard: own-windows
local function hookGame(def)
	local f = def.frame and _G[def.frame]
	if hooked[def.id] or not f or def.kind == "interaction" or def.kind == "event" then return end
	hooked[def.id] = true
	if def.kind == "request" then
		hooksecurefunc(def.request, function(...) onRequest(def, ...) end)
		M:RegisterEvent(def.event, function(...) onAnswer(def, ...) end)
		return
	end
	if def.kind == "keys" then
		f:HookScript("OnShow", function()
			if on(def) then giveWay(def) end
			bindKeys()
		end)
		f:HookScript("OnHide", function() bindKeys() end)
		return
	end
	f:HookScript("OnShow", function(self) takeOver(def, self) end)
	if def.switches then
		hooksecurefunc(f, def.switches, function(self) if self:IsShown() then takeOver(def, self) end end)
	end
end

-- Keys: each binding command's keys click a hidden button of ours (override bindings, set
-- and cleared out of combat; a change in combat waits for its end). The click opens ours,
-- or goes to the game's opener while ours is off, Shift is held or the game's window shows
-- (its own hooks then decide). A "keys" window calls no opener: its keys are not taken while
-- the game's shows or ours is off, so a press that still reaches ours (a change in combat)
-- opens ours, or does nothing for a page switched off.
local function gameShown(def)
	local f = _G[def.frame]   -- blizzard: own-windows
	return f ~= nil and f:IsShown()
end

local keyButtons = {}   -- id -> { tab -> button }
local bindPending = false

local function onKey(def, tab)
	if def.blocked and def.blocked(tab) then return end
	if def.kind == "keys" then
		-- a press still bound while the game's shows (its keys wait for combat to end) leaves it be
		if not (on(def) and tabOn(def, tab)) or gameShown(def) then return end
	else
		local game = _G[def.frame]   -- blizzard: own-windows
		if not on(def) or not tabOn(def, tab) or IsShiftKeyDown() or (game and game:IsShown()) then def.openTab(tab) return end
	end
	local w = window(def)
	if w:IsShown() and (tab == "last" or def.tabOf(w) == tab) then w:Hide() return end
	def.select(w, tab)
	w:Show()
end

-- blizzard: own-windows
bindKeys = function()
	if InCombatLockdown() then bindPending = true return end
	bindPending = false
	for id, def in pairs(defs) do
		if def.bindings then
			keyButtons[id] = keyButtons[id] or {}
			for command, tab in pairs(def.bindings) do
				local b = keyButtons[id][tab]
				-- a secure window's keys wait for it to be built
				local live = on(def) and tabOn(def, tab) and (not def.secure or wins[id] ~= nil)
					and not (def.kind == "keys" and gameShown(def))
				if not b and live then   -- a window or page never switched on makes nothing
					local name = "HaploBoxOwn" .. def.name .. "Key" .. tab
					if def.secure then
						b = wins[id].layer:KeyButton(name, function() onKey(def, tab) end)
					else
						b = CreateFrame("Button", name, UIParent)
						b:RegisterForClicks("AnyDown")
						b:SetScript("OnClick", function() onKey(def, tab) end)
					end
					b:Hide()
					keyButtons[id][tab] = b
				end
				if b then
					ClearOverrideBindings(b)
					if live then
						for _, key in ipairs({ GetBindingKey(command) }) do
							if key ~= "" then
								SetOverrideBindingClick(b, false, key, b:GetName(), "LeftButton")
								local shifted = "SHIFT-" .. key
								if def.kind == "keys" and not key:match("^%u+%-.") and GetBindingAction(shifted) == "" then
									SetOverrideBinding(b, false, shifted, command)
								end
							end
						end
					end
				end
			end
		end
	end
end

local started = {}
local function start(def)
	if started[def.id] or not def.start then return end
	started[def.id] = true
	def.start(M)
end

-- a secure window is built once it is on, out of combat, then its keys are bound
local function prepare(def)
	if not def.secure or wins[def.id] then return end
	if InCombatLockdown() then
		HB.AfterCombat("ownWindow" .. def.id, function() if switched(def) then prepare(def) end end)
		return
	end
	window(def)
	bindKeys()
end

-- the game's own window: ours closes, the game's stays this once
openGame = function(id)
	local def = defs[id]
	if not def.load() then return end
	local key
	if wins[id] then
		key, wins[id].returnKey = wins[id].returnKey, nil   -- handed to the game's window
		wins[id]:Hide()
	end
	passOnce[id] = true
	def.open(key)
	passOnce[id] = nil
end

-- HaploBox's own entry points (the minimap clock): ours, or the game's while the window is
-- off or Shift is held (its hook sees Shift and lets the game's window stay). A panel
-- window opens through the game's own opener, so its hook decides: never a raw Hide on a
-- UI panel; while ours shows, the entry closes ours.
function OW.Toggle(id)
	local def = defs[id]
	if def.kind == "keys" then
		local shown = wins[id] ~= nil and wins[id]:IsShown()
		-- the game's window shown stays in charge; the game's rule against the window holds
		if not on(def) or (def.blocked and def.blocked()) or (gameShown(def) and not shown) then return end
		toggleOurs(def)
		return
	end
	if def.kind == "panel" then
		if wins[id] and wins[id]:IsShown() then wins[id]:Hide() else def.open() end
		return
	end
	if not on(def) or IsShiftKeyDown() then
		if wins[id] then wins[id]:Hide() end   -- one of the two at a time
		def.open()
		return
	end
	if not def.load() then return end
	hookGame(def)
	local game = _G[def.frame]   -- blizzard: own-windows
	if game and game:IsShown() then game:Hide() end   -- the game's, let through before: ours replaces it
	toggleOurs(def)
end

-- the keys bound again now (after combat when in it): a window's page became available or not
function OW.BindKeys() bindKeys() end
-- a "panel" window whose game panel the game refused to show (in combat, from add-on code):
-- ours shows while it is on and Shift is not held; the game's panel is not touched
function OW.Open(id)
	local def = defs[id]
	if not (def and def.kind == "panel" and on(def)) or IsShiftKeyDown() then return nil end
	local w = window(def)
	w:Show()
	return w
end
-- the window is in use: its part and a switch of it on
function OW.IsOn(id) return defs[id] ~= nil and on(defs[id]) end

function HB.Test.OwnWindow(id) return wins[id] end
HB.Test.OwnWindowSession = function(id) return sessions[id] end

-- An "interaction" or "event" window's session: the game opened it (ours shows, or repaints),
-- or the game ended it (ours closes without ending it again); Owns: ours answers its route now.
function OW.OpenSession(id) openSession(defs[id]) end
function OW.EndSession(id) endSession(defs[id]) end
function OW.Yield(id, yield)
	local def, w = defs[id], wins[id]
	if not (def and w and sessions[id]) then return end
	if yield then
		if yielded[id] then return end
		yielded[id] = true
		if def.yielded then def.yielded() end
		w:Hide()
	elseif yielded[id] then
		yielded[id] = nil
		w:Show()
	end
end
function OW.Owns(id) return on(defs[id]) end
function OW.Reroute(id)
	local def = defs[id]
	if def and def.kind == "event" then reroute(def) end
end

function M:OnEnable()
	-- the part is marked enabled only after this returns: the switch alone decides here
	for _, def in pairs(defs) do
		if def.kind == "event" and def.begins then track(def) end
		if switched(def) then
			if def.kind == "beside" then hookBeside(def) end
			if def.kind == "interaction" then install(def) end
			watchRoute(def)
			start(def)
			if def.loaded and def.loaded() then hookGame(def) end
			prepare(def)
		end
	end
	self:RegisterEvent("UPDATE_BINDINGS", bindKeys)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function() if bindPending then bindKeys() end end)
	C_Timer.After(0, bindKeys)   -- once the part counts as on
	self:RegisterEvent("ADDON_LOADED", function(addon)
		for _, def in pairs(defs) do
			if def.addon == addon and on(def) then hookGame(def) end
		end
	end)
	self:RegisterCallback("SettingChanged", function(key)
		for _, def in pairs(defs) do
			if def.switchedBy[key] then
				if def.kind == "beside" then
					if switched(def) then hookBeside(def) end
					showBeside(def)
				end
				if def.kind == "event" then
					watchRoute(def)
					reroute(def)
				end
				-- an "event" window answers its events from its switch on, its route maybe still waiting
				if on(def) or (def.kind == "event" and switched(def)) then start(def) prepare(def) end
				if on(def) and def.loaded and def.loaded() then hookGame(def) end
				-- blizzard: own-windows
				if def.kind == "request" and hooked[def.id] and not on(def) then
					def.cancel()
					_G[def.frame]:RegisterEvent(def.event)
				end
				local w = wins[def.id]
				-- the shown page switched back to the game's: ours closes, the next opening picks
				if w and (not on(def) or (def.tabOf and not tabOn(def, def.tabOf(w)))) then w:Hide() end
				if w and w:IsShown() and def.switched then def.switched(w) end
				if def.bindings then bindKeys() end
			end
		end
	end)
	self:RegisterCallback("ProfileChanged", function()   -- another layout: another place
		for _, w in pairs(wins) do HB.Unlock.PlaceWindow(w) end
	end)
end
