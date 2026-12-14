-- The temporary trade window probe: from its own window's clicks it makes the calls a HaploBox
-- trade window would make, and logs what came of each.

local function start()
	W.tp = { calls = {}, money = 0, theirs = 0, off = W.tpOff }
	local function call(s) W.tp.calls[#W.tp.calls + 1] = s end
	C_TradeInfo = { SetTradeMoney = function(c) call("money " .. c) W.tp.money = c end }
	function AcceptTrade() call("accept") end
	function CancelTradeAccept() call("cancel") if W.tp.refuse then error("blocked") end end
	function GetPlayerTradeMoney() return W.tp.money end
	function GetTargetTradeMoney() return W.tp.theirs end
	function GetUnitName(unit) return unit == "NPC" and "Elya" or nil end
	ACCEPT, CANCEL = "Accept", "Cancel"
	login({ modules = { tradeprobe = W.tp.off ~= true } }, standardTeam("Haplo"))
end
local function probe(arg) SlashCmdList.HAPLOBOX("tradeprobe " .. arg) end
local function logged(s)
	for _, line in ipairs(HB.db.tradeProbeLog or {}) do if line:find(s, 1, true) then return true end end
	return false
end
local function win() return (HB.Test.TradeProbe()) end
local function click(b) b.scripts.OnClick(b) end

test("trade probe: nothing is called or logged until the command asks", function()
	start()
	fire("TRADE_SHOW")
	fire("ADDON_ACTION_BLOCKED", "HaploBox", "AcceptTrade()")
	eq(#W.tp.calls, 0, "no call")
	eq(HB.db.tradeProbeLog, nil, "nothing saved")
end)

test("trade probe: its window's clicks make the trade window's calls and log the trade a frame later", function()
	start()
	fire("TRADE_SHOW")
	probe("")
	eq(win():IsShown(), true, "the window opens")
	eq(logged("window open: your money 0, partner's money 0, partner Elya"), true, "the trade as it is")
	click(win().trade)
	eq(table.concat(W.tp.calls, "|"), "accept", "AcceptTrade from the click")
	eq(logged("calling AcceptTrade()"), true, "logged before the call")
	W.tp.refuse = true
	click(win().cancel)
	eq(logged("CancelTradeAccept() raised an error: "), true, "a refused call is logged")
	click(win().money)
	HB.Test.Answer(true)
	eq(W.tp.calls[3], "money 0", "the money question's accept sets the trade's money")
	advance(0.1)
	eq(logged("a frame later: your money 0"), true, "the trade a frame later")
	fire("TRADE_ACCEPT_UPDATE", 1, 0)
	eq(logged("TRADE_ACCEPT_UPDATE 1 0"), true, "the accept states logged")
	fire("ADDON_ACTION_BLOCKED", "HaploBox", "AcceptTrade()")
	eq(logged("ADDON_ACTION_BLOCKED AcceptTrade()"), true, "a blocked action logged")
end)

test("trade probe: a money question asked in one trade does nothing in a later one", function()
	start()
	fire("TRADE_SHOW")
	probe("")
	click(win().money)
	eq(HB.Test.UIAsking() ~= nil, true, "asked")
	fire("TRADE_CLOSED")
	eq(HB.Test.UIAsking(), nil, "the trade ended: the question went with it")
	fire("TRADE_SHOW")
	HB.Test.Answer(true)
	eq(#W.tp.calls, 0, "no money set in the next trade")
end)

test("trade probe: its buttons do nothing outside an open trade or once cleared", function()
	start()
	probe("")
	click(win().money)
	eq(HB.Test.UIAsking(), nil, "no trade open: no money question")
	click(win().trade)
	eq(#W.tp.calls, 0, "no trade open: no call")
	fire("TRADE_SHOW")
	click(win().money)
	probe("clear")
	eq(HB.Test.UIAsking(), nil, "clear closes the money question")
	click(win().trade)
	eq(#W.tp.calls, 0, "cleared: no call")
	eq(HB.db.tradeProbeLog, nil, "and nothing logged")
end)

test("trade probe: a reading due after its trade closed does not report the next trade", function()
	start()
	fire("TRADE_SHOW")
	probe("")
	click(win().trade)
	fire("TRADE_CLOSED")
	fire("TRADE_SHOW")
	W.tp.money = 5
	advance(0.1)
	eq(logged("a frame later: the trade closed, no reading"), true, "the old trade's reading is dropped")
	eq(logged("a frame later: your money 5"), false, "the new offer is not put on the old click")
end)

test("trade probe: a trade that closes during the call itself gets no reading either", function()
	start()
	fire("TRADE_SHOW")
	probe("")
	function AcceptTrade() fire("TRADE_CLOSED") end
	click(win().trade)
	advance(0.1)
	eq(logged("a frame later: the trade closed, no reading"), true, "closed inside the call: no reading")
end)

test("trade probe: the overlay button is set over its target; clear forgets the log", function()
	start()
	probe("")
	local _, layer = HB.Test.TradeProbe()
	eq(layer.entries[win().target] ~= nil, true, "the overlay button is set over its target")
	probe("clear")
	eq(HB.db.tradeProbeLog, nil, "cleared")
	fire("TRADE_SHOW")
	eq(HB.db.tradeProbeLog, nil, "and no longer armed")
end)

test("trade probe: off, it has no command", function()
	W.tpOff = true
	start()
	W.tpOff = nil
	eq(HB.IsModuleOn("tradeprobe"), false, "off")
	probe("")
	eq(HB.db.tradeProbeLog, nil, "nothing logged")
	eq(#W.tp.calls, 0, "no call")
end)
