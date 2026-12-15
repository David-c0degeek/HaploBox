-- Error catcher: every Lua error, blocked or forbidden action and Lua warning of the
-- session, kept once each with a count, for HaploBox's error window.
-- Errors raised before HaploBox loads are not seen: the error handler is set when the part
-- starts, after the addons whose folders load first.
local HB = HaploBox

local M = HB.NewModule("errors", {
	title = "Error catcher",
	help = "Keeps the Lua errors, blocked actions and warnings of each session, with a count; /hb errors.",
	default = false,
})

HB.Profiles.AccountKey("errors")   -- this client's history, the same in every profile

local SESSIONS, ENTRIES = 10, 200   -- kept in saved data: sessions, and entries over all of them
local MSG_MAX, TEXT_MAX = 500, 2000 -- characters kept of a message, and of a stack or locals
local SECRET = "(secret)"

local db, byKey, keyOf, busy, forwarding
local nested = 0   -- errors raised while one was being recorded: counted, never recorded

local function plain(v, max)
	if v == nil then return nil end
	if HB.secret(v) then return SECRET end
	v = tostring(v)
	return #v > max and v:sub(1, max) or v
end

local function evict()
	local old = table.remove(db.list, 1)
	if keyOf[old] then byKey[keyOf[old]], keyOf[old] = nil, nil end
end

local function prune()
	local keep = {}
	for _, e in ipairs(db.list) do
		if type(e) == "table" and type(e.session) == "number" and e.session > db.session - SESSIONS then keep[#keep + 1] = e end
	end
	while #keep > ENTRIES do table.remove(keep, 1) end
	db.list = keep
end

-- One entry per kind, message and the stack line the error came from; the key keeps more
-- of the message than the entry, so long messages that differ late stay apart.
local function record(kind, msg, stack, locals)
	stack = plain(stack, TEXT_MAX)
	local key = kind .. "\0" .. (plain(msg, TEXT_MAX) or "?") .. "\0" .. (stack and stack:match("^[^\n]*") or "")
	msg = plain(msg, MSG_MAX) or "?"
	local now = time()
	local e = byKey[key]
	if e then
		e.count, e.last = e.count + 1, now
		return
	end
	e = { kind = kind, msg = msg, stack = stack, locals = plain(locals, TEXT_MAX),
		count = 1, first = now, last = now, session = db.session }
	byKey[key], keyOf[e] = e, key
	db.list[#db.list + 1] = e
	if #db.list > ENTRIES then evict() end
end

-- The stack and locals where the error was raised, found the way the game's own handler
-- finds them: the error's call stack height against the current one, both read here.
local function origin()
	local level = GetCallstackHeight() - ((GetErrorCallstackHeight() or 1) - 1)
	local locals = debuglocals(level, true)
	if locals and not HB.secret(locals) then locals = locals:gsub("|([kK])", "%1") end
	return debugstack(level), locals
end

-- the error itself is kept even when its stack and locals cannot be read
local function luaError(msg)
	local ok, stack, locals = pcall(origin)
	if ok then record("error", msg, stack, locals) else record("error", msg) end
end

local function onBlocked(kind)
	return function(addon, func)
		if busy then nested = nested + 1 return end
		busy = true
		pcall(record, kind, (plain(addon, MSG_MAX) or "?") .. " tried to call " .. (plain(func, MSG_MAX) or "?"))
		busy = false
	end
end

local function onWarning(text)
	if busy then nested = nested + 1 return end
	busy = true
	pcall(record, "warning", text)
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

local function summary()
	local list = thisSession()
	local total = 0
	for _, e in ipairs(list) do total = total + e.count end
	HB.print(total .. " caught this session (" .. #list .. " different)" .. (nested > 0 and ", " .. nested .. " more while recording" or ""))
	for i = math.max(1, #list - 4), #list do
		local e = list[i]
		HB.print("x" .. e.count .. " " .. e.kind .. ": " .. e.msg)
	end
end

function HB.Test.ErrorSession() return thisSession() end

function M:OnEnable()
	if C_AddOns.IsAddOnLoaded("!BugGrabber") then
		HB.print("Error catcher: BugGrabber is loaded, so HaploBox's catcher stays off until BugGrabber is disabled.")
		return
	end
	if type(HaploBoxDB.errors) ~= "table" or type(HaploBoxDB.errors.list) ~= "table" then
		HaploBoxDB.errors = { session = 0, list = {} }
	end
	db = HaploBoxDB.errors
	db.session = (tonumber(db.session) or 0) + 1
	byKey, keyOf = {}, {}
	prune()
	self:RegisterEvent("ADDON_ACTION_BLOCKED", onBlocked("blocked"))
	self:RegisterEvent("ADDON_ACTION_FORBIDDEN", onBlocked("forbidden"))
	self:RegisterEvent("LUA_WARNING", onWarning)
	self:RegisterSlash("errors", summary, "- errors caught this session")
	-- last: the handler passes every error on to the one it replaced, so the game still
	-- logs and shows it
	local previous = geterrorhandler()
	seterrorhandler(function(msg, ...)
		if busy then
			nested = nested + 1
		else
			busy = true
			pcall(luaError, msg)
			busy = false
		end
		-- a handler that raises an error into this one again is not called a second time
		if previous and not forwarding then
			forwarding = true
			local ok, result = pcall(previous, msg, ...)
			forwarding = false
			if ok then return result end
		end
	end)
end
