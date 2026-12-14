-- TEMPORARY probe (removed once the owner's in-game run has shown whether HaploBox's own trade
-- window can set money and accept): /hb tradeprobe opens a small window beside an open trade with
-- the calls a HaploBox trade window would make from its own clicks (TradeFrame.lua's money input
-- and Trade and Cancel buttons), and an overlay button (HB.SecureLayer.Overlay) to check secure
-- clicks over it. It logs each call, what the trade shows a frame later, and the trade events.
-- Nothing happens until the owner types the command (events are logged only from then on, until
-- clear).
local HB = HaploBox

local M = HB.NewModule("tradeprobe", {
	title = "Trade window probe",
	help = "Temporary: /hb tradeprobe tests whether a HaploBox trade window could set money and accept.",
	default = false,
})

local MAX_LOG = 500
local ASK = "tradeProbeMoney"
local armed = false   -- a probe run is on: events are logged
local run = 0         -- counts clears: an observation queued before one is dropped
local visit = 0       -- counts trade opens and closes: a question or reading belongs to its trade
local trading = false -- a trade is open (between TRADE_SHOW and TRADE_CLOSED)
local win, layer

local function show(v)
	if HB.secret(v) then return "<secret>" end
	return tostring(v)
end

-- every line is also kept in the saved data (tradeProbeLog, newest 500), to read from the
-- SavedVariables file after a logout
local function say(text)
	HB.print("trade probe: " .. text)
	local log = HB.db.tradeProbeLog or {}
	HB.db.tradeProbeLog = log
	log[#log + 1] = ("%.1f [%s] "):format(GetTime(), InCombatLockdown() and "combat" or "free") .. text
	while #log > MAX_LOG do table.remove(log, 1) end
end

-- the trade as the game holds it now
-- blizzard: trade-probe
local function state()
	local ok, mine = pcall(GetPlayerTradeMoney)
	local ok2, theirs = pcall(GetTargetTradeMoney)
	return ("your money %s, partner's money %s, partner %s"):format(ok and show(mine) or "error",
		ok2 and show(theirs) or "error", show(HB.Call(GetUnitName, "NPC")))
end

-- the window's buttons act only in an open trade while the probe is armed
local function ready()
	if armed and trading then return true end
	HB.print("trade probe: " .. (armed and "no trade is open" or "the probe was cleared: /hb tradeprobe to start again"))
	return false
end

-- one call from a click of ours: logged before it runs, its result, the trade a frame later
-- (unless the probe was cleared, or that trade closed, by then)
local function try(what, fn)
	if not ready() then return end
	say("calling " .. what)
	local mine, trade = run, visit
	local ok, err = pcall(fn)
	say(what .. (ok and " returned" or (" raised an error: " .. show(err))))
	C_Timer.After(0, function()
		if run ~= mine then return end
		say("a frame later: " .. (trade == visit and state() or "the trade closed, no reading"))
	end)
end

-- the money question, bound to this trade: closed quietly when it ends
-- blizzard: trade-probe
local function askMoney()
	if not ready() then return end
	local asked = visit
	HB.UI.Ask({ id = ASK, text = "Trade probe: money to offer", money = true, acceptText = ACCEPT, declineText = CANCEL,
		accept = function(_, copper)
			if asked ~= visit then return end
			try(("C_TradeInfo.SetTradeMoney(%d)"):format(copper or 0), function() C_TradeInfo.SetTradeMoney(copper or 0) end)
		end })
end

local function button(text, x, y, onClick)
	local b = HB.UI.Button(win, text, 110, 22)
	b:SetPoint("TOPLEFT", x, y)
	b:SetScript("OnClick", onClick)
	return b
end

-- out of combat only (the overlay is made then)
-- blizzard: trade-probe
local function build()
	win = HB.Unlock.Window("HaploBoxTradeProbeWindow", { id = "tradeprobe", title = "Trade probe",
		defaultPoint = { "CENTER", 300, 0 } })
	win:SetSize(250, 120)
	win.money = button("Money...", 8, -30, askMoney)
	win.trade = button("Trade", 128, -30, function() try("AcceptTrade()", AcceptTrade) end)
	win.cancel = button("Cancel accept", 8, -58, function() try("CancelTradeAccept()", CancelTradeAccept) end)
	win.target = win:CreateTexture(nil, "ARTWORK")
	win.target:SetSize(110, 22)
	win.target:SetPoint("TOPLEFT", 128, -58)
	win.target:SetColorTexture(0.2, 0.4, 0.6, 0.6)
	win.targetText = HB.Style.Text(win, 11)
	win.targetText:SetPoint("CENTER", win.target)
	win.targetText:SetText("Overlay button")
	win.note = HB.Style.Text(win, 10, "textDim")
	win.note:SetPoint("TOPLEFT", 8, -88)
	win.note:SetText("Move me, close and reopen, then click the overlay.")
	layer = HB.SecureLayer.Overlay(win, "HaploBoxTradeProbeLayer")
	layer:Set(win.target, { type = "macro", macrotext = "/run HaploBox.print(\"trade probe: overlay click ok\")" })
end

-- blizzard: trade-probe
local function command(arg)
	local m = HB.Trim(arg or ""):lower():match("^(%S*)")
	if m == "clear" then
		armed = false
		run = run + 1
		HB.UI.HideAsk(ASK)
		HB.db.tradeProbeLog = nil
		HB.print("trade probe: log cleared")
		return
	end
	armed = true
	if m == "report" then say("report: " .. state()) return end
	if m ~= "" then say("commands: (none) open the window; report; clear") return end
	if InCombatLockdown() then say("not in combat: try again after it") return end
	if not win then build() end
	win:Show()
	say("window open: " .. state())
end

function HB.Test.TradeProbe() return win, layer end

-- blizzard: trade-probe
function M:OnEnable()
	self:RegisterSlash("tradeprobe", command, "(none) | report | clear - trade window probe")
	self:RegisterEvent("TRADE_SHOW", function()
		visit = visit + 1
		trading = true
		if armed then say("TRADE_SHOW: " .. state()) end
	end)
	self:RegisterEvent("TRADE_CLOSED", function()
		visit = visit + 1
		trading = false
		HB.UI.HideAsk(ASK)
		if armed then say("TRADE_CLOSED") end
	end)
	for _, e in ipairs({ "PLAYER_TRADE_MONEY", "TRADE_MONEY_CHANGED", "TRADE_ACCEPT_UPDATE", "UI_ERROR_MESSAGE" }) do
		self:RegisterEvent(e, function(a, b)
			if armed then say(("%s %s %s; %s"):format(e, show(a), show(b), state())) end
		end)
	end
	for _, e in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
		self:RegisterEvent(e, function(addon, call)
			if armed and HB.Readable(addon, "string") == "HaploBox" then say(e .. " " .. show(call)) end
		end)
	end
end
