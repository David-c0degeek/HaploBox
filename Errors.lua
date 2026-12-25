-- Error catcher: every Lua error, blocked or forbidden action and Lua warning of the
-- session, kept once each with a count, for HaploBox's error window.
-- Errors raised before HaploBox loads are not seen: the error handler is set when the part
-- starts, after the addons whose folders load first.
local HB = HaploBox

local M = HB.NewModule("errors", {
	home = "advanced",
	title = "Error catcher",
	help = "Keeps the Lua errors, blocked actions and warnings of each session, with a count, in a window; /hb errors.",
	default = false,
	defaults = {
		errorsHideGameWindow = true,   -- the game's own Lua error window held off while the catcher runs
	},
	options = {
		advanced = {
			{ "errorsHideGameWindow", "toggle", "Hide the game's own Lua error window",
				help = "While the Error catcher runs, the game's own error window stays closed (its scriptErrors setting is held off); errors are in /hb errors. Switch this or the Error catcher off and the setting goes back to what it was." },
		},
	},
})

HB.Profiles.AccountKey("errors")   -- this client's history, the same in every profile

local SESSIONS, ENTRIES = 10, 200   -- kept in saved data: sessions, and entries over all of them
local MSG_MAX, TEXT_MAX = 500, 2000 -- characters kept of a message, and of a stack or locals
local SECRET, NOT_TEXT = "(secret)", "(not text)"
local NOTICE_GAP = 10   -- seconds between chat lines about new errors
local LINK = "addon:HaploBox:errors"   -- the chat line's link: a click opens the window
local RELAY_WAITING, RELAY_GAP = 5, 10   -- a follower's reports to the leader: at most waiting, seconds apart
local FIELD_MAX = 64
local GAME_WINDOW = "scriptErrors"   -- blizzard: error-window-cvar
local KINDS = { error = true, blocked = true, forbidden = true, warning = true }

local db, byKey, keyOf, busy, forwarding
local win, shown, allSessions, redrawQueued, drawing   -- the window, the entry it shows, its list, a redraw waiting or running
local counter
local fresh, firstFresh, noticeAt, noticeQueued = 0, nil, nil, false   -- new errors not yet told in chat
local nested = 0   -- errors raised while one was being recorded: counted, never recorded
local toLeader

-- A value as text to keep: only a string or a number is read. Anything else could run
-- code of its own when made into text, and would read differently each time.
local function plain(v, max)
	if v == nil then return nil end
	if HB.secret(v) then return SECRET end
	if type(v) == "number" then v = tostring(v) end
	if type(v) ~= "string" then return NOT_TEXT end
	return #v > max and v:sub(1, max) or v
end

local function evict()
	local old = table.remove(db.list, 1)
	if keyOf[old] then byKey[keyOf[old]], keyOf[old] = nil, nil end
end

local function optional(v, kind) return v == nil or type(v) == kind end
local function valid(e)
	return type(e) == "table" and type(e.session) == "number" and type(e.kind) == "string"
		and type(e.msg) == "string" and type(e.count) == "number" and optional(e.stack, "string")
		and optional(e.locals, "string") and optional(e.first, "number") and optional(e.last, "number")
		and optional(e.from, "string")
end

local function prune()
	local keep = {}
	for _, e in ipairs(db.list) do
		if valid(e) and e.session > db.session - SESSIONS then keep[#keep + 1] = e end
	end
	while #keep > ENTRIES do table.remove(keep, 1) end
	db.list = keep
end

-- The counter and the window redraw on the next frame, and new errors are told in chat
-- at most once every NOTICE_GAP seconds: nothing is drawn or printed inside the error handler.
local refresh
-- A draw that fails hands its error on while still marked as drawing, so recording that
-- error queues no new draw.
local function queueRedraw()
	if not counter or redrawQueued or drawing then return end
	redrawQueued = true
	C_Timer.After(0, function()
		redrawQueued, drawing = false, true
		local ok, err = pcall(refresh)
		if not ok then geterrorhandler()(err) end
		drawing = false
	end)
end

local function notice()
	noticeQueued = false
	if fresh == 0 then return end
	local text = fresh == 1 and "Error caught: " .. (firstFresh:sub(1, 80):gsub("|", "||")) or fresh .. " errors caught"
	fresh, firstFresh, noticeAt = 0, nil, GetTime()
	HB.print(text .. " - |H" .. LINK .. "|h|cffff4040[/hb errors]|r|h")
end

local function queueNotice(msg)
	fresh, firstFresh = fresh + 1, firstFresh or msg
	if noticeQueued then return end
	noticeQueued = true
	C_Timer.After(noticeAt and math.max(0, noticeAt + NOTICE_GAP - GetTime()) or 0, notice)
end

-- One entry per kind and message, so a repeat is known before its stack is read; the key
-- keeps more of the message than the entry, so long messages that differ late stay apart.
-- The same message raised from another place counts on the one entry, which keeps the
-- stack of its first time. A follower's report is keyed by its sender and fields alone
-- (source), apart from this toon's own errors. origin: gives a new entry its stack and
-- locals; an entry is kept without them when it fails. from: the follower's name to show.
-- Returns whether the entry is new, and the entry.
local function record(kind, msg, origin, from, source)
	local key = source and ("R\0" .. kind .. "\0" .. source) or ("L\0" .. kind .. "\0" .. (plain(msg, TEXT_MAX) or "?"))
	msg = plain(msg, MSG_MAX) or "?"
	local now = time()
	local e = byKey[key]
	if e then
		e.count, e.last = e.count + 1, now
		queueRedraw()
		return false, e
	end
	local ok, stack, locals = HB.PCall(origin)
	if not ok then stack, locals = nil, nil end
	e = { kind = kind, msg = msg, stack = plain(stack, TEXT_MAX), locals = plain(locals, TEXT_MAX),
		count = 1, first = now, last = now, session = db.session, from = from }
	byKey[key], keyOf[e] = e, key
	db.list[#db.list + 1] = e
	if #db.list > ENTRIES then evict() end
	queueRedraw()
	queueNotice(msg)
	return true, e
end

-- ---------------------------------------------------------------- team
-- A follower tells the leader of each new error by addon whisper, with what it is and where
-- it came from only: the message, stack and locals can hold chat text or names and stay
-- in the follower's own window.

-- A word from the game's own data (an addon folder, a file, a function), or "?"
local function field(v)
	v = plain(v, FIELD_MAX)
	if not v or v == SECRET then return "?" end
	v = v:gsub("[^%w_%-%.:]", "")
	return v ~= "" and v or "?"
end

-- The addon and file:line of the stack's first frame, written by the client; the message
-- is never read, since any code can raise one that looks like a place. A chunk loaded from
-- a string shows as [string "..."] whatever its name, so it stays unknown.
local function placeOf(stack)
	if type(stack) ~= "string" or HB.secret(stack) then return "?", "?" end
	local line = stack:match("^[^\n]*")
	local addon, file, n = line:match("^%[?Interface[/\\]AddOns[/\\]([^/\\%]]+)[/\\].-([^/\\%]]+%.lua)%]?:(%d+):")
	if not addon then return "?", "?" end
	return field(addon), field(file .. ":" .. n)
end

-- Sent from the next frame on, never inside the error handler.
local function relay(kind, addon, place)
	toLeader("Er|" .. kind .. "|" .. addon .. "|" .. place)
end

local function onReport(sender, msg)
	if #msg > 160 or not HB.IAmLeader() or not HB.FromTeamHere(sender) then return end
	local kind, addon, place = msg:match("^Er|(%a+)|([%w_%-%.:?]+)|([%w_%-%.:?]+)$")
	if not KINDS[kind] then return end
	local who = HB.ShortName(sender)
	record(kind, who .. ": " .. (addon == "?" and "unknown addon" or addon .. " " .. place), nil, who,
		HB.Norm(sender) .. "\0" .. addon .. "\0" .. place)
end

-- The stack and locals where the error was raised, found the way the game's own handler
-- finds them: the error's call stack height against the current one, both read here.
local function origin()
	local level = GetCallstackHeight() - ((GetErrorCallstackHeight() or 1) - 1)
	local locals = debuglocals(level, true)
	if locals and not HB.secret(locals) then locals = locals:gsub("|([kK])", "%1") end
	return debugstack(level), locals
end

-- the error's entry
local function luaError(msg)
	local new, e = record("error", msg, origin)
	if new then relay("error", placeOf(e.stack)) end
	return e
end

local function onBlocked(kind)
	return function(addon, func)
		if busy then nested = nested + 1 return end
		busy = true
		local ok, new = pcall(record, kind, (plain(addon, MSG_MAX) or "?") .. " tried to call " .. (plain(func, MSG_MAX) or "?"))
		if ok and new then pcall(relay, kind, field(addon), field(func)) end
		busy = false
	end
end

local function onWarning(text)
	if busy then nested = nested + 1 return end
	busy = true
	local ok, new = pcall(record, "warning", text)
	if ok and new then pcall(relay, "warning", "?", "?") end
	busy = false
end

-- This session's entries, oldest first.
local function thisSession()
	local list = {}
	if not db then return list end
	for _, e in ipairs(db.list) do
		if e.session == db.session then list[#list + 1] = e end
	end
	return list
end

-- ---------------------------------------------------------------- window
local function listed()
	if not allSessions then return thisSession() end
	local list = {}
	for _, e in ipairs(db.list) do list[#list + 1] = e end
	return list
end

local function indexOf(list, e)
	for i, x in ipairs(list) do if x == e then return i end end
end

local function stamp(t) return type(t) == "number" and date("%H:%M:%S", t) or "?" end

local function detail(e)
	local text = e.msg
	if e.stack then text = text .. "\n\nStack:\n" .. e.stack end
	if e.locals then text = text .. "\n\nLocals:\n" .. e.locals end
	if e.from then text = text .. "\n\nThe full text is in " .. e.from .. "'s own error window." end
	return text
end

-- The shown entry is held by reference, so new errors move neither it nor a selection in
-- the copy box: its text is set again only when another entry is shown.
local function redraw()
	if not win:IsShown() then return end
	local list = listed()
	local i = shown and indexOf(list, shown) or #list
	local e = list[i]
	shown = e
	if e ~= win.textOf then
		win.text:SetText(e and detail(e) or "")
		win.textOf = e
	end
	if e then
		win.head:SetText(i .. " of " .. #list .. " - " .. e.kind .. " - x" .. e.count .. " - first " .. stamp(e.first)
			.. ", last " .. stamp(e.last) .. (e.from and " - from " .. e.from or "")
			.. (e.session ~= db.session and " - earlier session" or ""))
	else
		win.head:SetText(allSessions and "No errors kept" or "No errors this session")
	end
	win.prev:SetEnabled(i > 1)
	win.next:SetEnabled(i < #list)
	win.scope:SetText(allSessions and "This session" or "All sessions")
	win.foot:SetText("Caught since HaploBox loaded" .. (nested > 0 and (", " .. nested .. " more while recording") or ""))
end

local function updateCounter()
	local n = 0
	for _, e in ipairs(thisSession()) do n = n + e.count end
	counter:SetText("|cffff4040Errors " .. n .. "|r")
	counter:SetShown(n > 0 or counter.previewing == true)
end

function refresh()
	updateCounter()
	redraw()
end

local function step(d)
	local list = listed()
	local i = indexOf(list, shown) or #list
	shown = list[math.max(1, math.min(#list, i + d))]
	redraw()
end

local function clear()
	wipe(db.list)
	byKey, keyOf, shown = {}, {}, nil
	refresh()
end

local function toggle()
	if win:IsShown() then win:Hide() return end
	shown = nil   -- the newest
	win:Show()
end

local function build()
	local INSET = HB.Style.INSET
	win = HB.Unlock.Window("HaploBoxErrors", { id = "errors", title = "Errors", posKey = "errorsPos",
		defaultPoint = { "CENTER", 0, 60 }, onShow = function() redraw() end })
	win:SetSize(560, 400)
	win.head = win:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	win.head:SetPoint("TOPLEFT", INSET, -32)
	win.head:SetPoint("RIGHT", -INSET, 0)
	win.head:SetJustifyH("LEFT")
	local area = HB.UI.ScrollArea(win)
	area:SetPoint("TOPLEFT", INSET, -52)
	area:SetPoint("BOTTOMRIGHT", -INSET - 10, INSET + HB.UI.BUTTON_H + 10)   -- clear of its scroll bar and of the buttons
	win.text = CreateFrame("EditBox", nil, area)
	win.text:SetMultiLine(true)
	win.text:SetAutoFocus(false)
	win.text:SetFontObject("HaploBoxGameFontHighlightSmall")
	win.text:SetWidth(522)
	win.text:SetScript("OnEscapePressed", function() win:Hide() end)
	area:SetScrollChild(win.text)
	win.prev = HB.UI.Button(win, "<", 24)
	win.prev:SetPoint("BOTTOMLEFT", INSET, INSET)
	win.prev:SetScript("OnClick", function() step(-1) end)
	win.next = HB.UI.Button(win, ">", 24)
	win.next:SetPoint("LEFT", win.prev, "RIGHT", 4, 0)
	win.next:SetScript("OnClick", function() step(1) end)
	win.scope = HB.UI.Button(win, "All sessions", 100)
	win.scope:SetPoint("LEFT", win.next, "RIGHT", 8, 0)
	win.scope:SetScript("OnClick", function() allSessions = not allSessions redraw() end)
	win.clear = HB.UI.Button(win, "Clear", 70)
	win.clear:SetPoint("BOTTOMRIGHT", -INSET, INSET)
	win.clear:SetScript("OnClick", clear)
	win.foot = win:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontHighlightSmall")
	win.foot:SetPoint("LEFT", win.scope, "RIGHT", 10, 0)
	win.foot:SetPoint("RIGHT", win.clear, "LEFT", -10, 0)
	win.foot:SetJustifyH("LEFT")
end

local function buildCounter()
	counter = HB.UI.Button(UIParent, "", 90)
	counter.posKey, counter.defaultPoint = "errorsCounterPos", { "TOPRIGHT", -260, -8 }
	counter:SetFrameStrata("HIGH")
	counter:Hide()
	counter:SetScript("OnClick", toggle)
	HB.Unlock.PlaceWindow(counter)
	-- unlock mode shows it while it previews; its own state is worked out again on both ends
	HB.Unlock.Register("errorscounter", HB.Unlock.CornerElement("Error counter", "errorsCounterPos", function() return counter end, {
		preview = function(on)
			counter.previewing = on or nil
			updateCounter()
		end,
	}))
	HB.Unlock.DragBy(counter, counter, "errorscounter")
end

local function onLink(_, link)
	if link == LINK then toggle() end
end

-- /hb taint: which of a few game values an addon wrote last, by asking issecurevariable
-- per key. No value is read and nothing is written. A group is a table and the keys to ask
-- (all its string keys unless listed); a group without a table asks global names. The bag
-- opener's and the panel manager's own state are locals of the game's files, so the
-- nearest values an addon can reach are asked instead.
local BAG_FUNCTIONS = { "ToggleAllBags", "ToggleBackpack", "ToggleBag", "ToggleBackpack_Combined", "OpenAllBags",
	"CloseAllBags", "OpenBackpack", "OpenBag", "OpenAllBagsMatchingContext" }

-- blizzard: taint-reading
local function taintGroups()
	return {
		{ "bank panel", table = BankFrame and BankFrame.BankPanel },
		{ "bag functions (the opener's own state cannot be asked)", keys = BAG_FUNCTIONS },
		{ "cached settings", table = CVarCallbackRegistry and CVarCallbackRegistry.cvarValueCache },
		{ "panel list (the panel manager's own slots cannot be asked)", table = UIPanelWindows },
		-- hiding the quest tracker removes it from this container's showingFrames, which is
		-- keyed by frame: the field can be asked, its entries cannot
		{ "right-side container (the entries of its showingFrames cannot be asked)", table = RightManagedFrameContainer },
	}
end

-- The windows HaploBox hands to the panel manager, opens, hides or skins. A chat draft
-- opens in the box the game would pick now, which is the default one only in some chat
-- settings: both are asked, each under its own name.
-- blizzard: taint-reading
local function taintWindows()
	local default = DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox
	local draft = HB.Call(ChatFrameUtil.ChooseBoxForSend)
	local list = {
		{ "game menu", table = GameMenuFrame }, { "settings panel", table = SettingsPanel },
		{ "quest window", table = QuestFrame }, { "gossip", table = GossipFrame },
		{ draft == default and "chat edit box (the default, where a draft opens now)" or "default chat edit box", table = default },
		{ "quest log", table = QuestMapFrame },
		{ "world map", table = WorldMapFrame }, { "quest tracker", table = ObjectiveTrackerFrame },
		{ "character", table = CharacterFrame }, { "spellbook", table = PlayerSpellsFrame },
		{ "professions", table = ProfessionsFrame }, { "mail", table = MailFrame },
		{ "vendor", table = MerchantFrame }, { "auction house", table = AuctionHouseFrame },
		{ "social", table = FriendsFrame },
	}
	if draft ~= default then list[#list + 1] = { "chat edit box a draft opens in now", table = draft } end
	return list
end

-- a group's line, and "clean" or "absent" when it is only that
local function taintLine(group)
	local keys = group.keys
	if not keys then
		if type(group.table) ~= "table" then return "not there", "absent" end
		keys = {}
		if not HB.PCall(function() for k in pairs(group.table) do if type(k) == "string" then keys[#keys + 1] = k end end end) then
			return "could not be read"
		end
		table.sort(keys)
	end
	local marked, failed = {}, 0
	for _, key in ipairs(keys) do
		local ok, secure, who
		if group.table then ok, secure, who = HB.PCall(issecurevariable, group.table, key)
		else ok, secure, who = HB.PCall(issecurevariable, key) end
		if not ok then failed = failed + 1
		elseif not secure then marked[#marked + 1] = key .. " (" .. (type(who) == "string" and who ~= "" and who or "unknown") .. ")" end
	end
	-- a group in which no ask succeeded is not called clean
	if failed > 0 and failed == #keys then return "none of " .. failed .. " could be asked" end
	if failed > 0 then
		return (marked[1] and table.concat(marked, ", ") or ("clean (" .. (#keys - failed) .. " asked)")) .. "; " .. failed .. " could not be asked"
	end
	if marked[1] then return table.concat(marked, ", ") end
	return "clean (" .. #keys .. " asked)", "clean"
end

-- One line per group. A window gets its own line only when a key is marked or an ask
-- failed; the clean ones and the ones not loaded are named together.
local function taintReport()
	if InCombatLockdown() then HB.print("taint: not in combat") return end
	for _, group in ipairs(taintGroups()) do HB.print("taint: " .. group[1] .. ": " .. taintLine(group)) end
	local names = { clean = {}, absent = {} }
	for _, window in ipairs(taintWindows()) do
		local line, fold = taintLine(window)
		if fold then table.insert(names[fold], window[1]) else HB.print("taint: " .. window[1] .. ": " .. line) end
	end
	if names.clean[1] then HB.print("taint: windows clean: " .. table.concat(names.clean, ", ")) end
	if names.absent[1] then HB.print("taint: windows not there: " .. table.concat(names.absent, ", ")) end
end

function HB.Test.ErrorWindow() return win, counter end
function HB.Test.ErrorSession() return thisSession() end

-- The game shows its own error window only while its setting is on. hold: the setting is
-- switched off and the value it had is kept in saved data; otherwise a kept value is
-- written back. A setting that cannot be read is left alone.
local function holdGameWindow(hold)
	local saved = HaploBoxDB.errors
	if type(saved) ~= "table" then return end
	if hold then
		local now = HB.CVar(GAME_WINDOW)
		if not now then return end
		if saved.gameWindowWas == nil then saved.gameWindowWas = now end
		if now ~= "0" then C_CVar.SetCVar(GAME_WINDOW, "0") end
	else
		if type(saved.gameWindowWas) == "string" then C_CVar.SetCVar(GAME_WINDOW, saved.gameWindowWas) end
		saved.gameWindowWas = nil
	end
end

function M:OnOff() holdGameWindow(false) end

function M:OnEnable()
	self:RegisterSlash("taint", taintReport, "- which of a few game values (bank, bags, cached settings, panels, windows) an addon wrote last")
	if C_AddOns.IsAddOnLoaded("!BugGrabber") then
		HB.print("Error catcher: BugGrabber is loaded, so HaploBox's catcher stays off until BugGrabber is disabled.")
		holdGameWindow(false)
		return
	end
	-- the registrations that can refuse come before anything is made
	self:RegisterComm("Er", onReport)
	self:RegisterSlash("errors", toggle, "- show or hide the errors caught")
	if type(HaploBoxDB.errors) ~= "table" or type(HaploBoxDB.errors.list) ~= "table" then
		HaploBoxDB.errors = { session = 0, list = {} }
	end
	db = HaploBoxDB.errors
	db.session = (tonumber(db.session) or 0) + 1
	byKey, keyOf = {}, {}
	prune()
	toLeader = HB.LeaderQueue("errors", RELAY_WAITING, RELAY_GAP)
	self:RegisterEvent("ADDON_ACTION_BLOCKED", onBlocked("blocked"))
	self:RegisterEvent("ADDON_ACTION_FORBIDDEN", onBlocked("forbidden"))
	self:RegisterEvent("LUA_WARNING", onWarning)
	build()
	buildCounter()
	holdGameWindow(HB.db.errorsHideGameWindow)
	self:RegisterCallback("SettingChanged", function(key, value)
		if key == "errorsHideGameWindow" then holdGameWindow(value) end
	end)
	self:RegisterCallback("ProfileChanged", function()
		HB.Unlock.PlaceWindow(win)
		HB.Unlock.PlaceWindow(counter)
	end)
	EventRegistry:RegisterCallback("SetItemRef", onLink, M)   -- blizzard: error-chat-link
	-- last: the handler passes an error on to the one it replaced, so the game still logs
	-- and shows it: a repeat when due, and always one that could not be recorded here
	local previous = geterrorhandler()
	HB.ErrorCatcher = function(msg, ...)
		local due = true
		if busy then
			nested = nested + 1
		else
			busy = true
			local ok, e = pcall(luaError, msg)
			busy = false
			if ok then due = HB.ReportDue(e.count) end
		end
		-- a handler that raises an error into this one again is not called a second time
		if previous and due and not forwarding then
			forwarding = true
			local ok, result = pcall(previous, msg, ...)
			forwarding = false
			if ok then return result end
		end
	end
	seterrorhandler(HB.ErrorCatcher)
end
