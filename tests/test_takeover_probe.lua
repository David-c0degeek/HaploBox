-- The temporary takeover probe: one candidate method per opening kind, and its report.

local calls
local function win(name)
	return CreateFrame("Frame", name, UIParent)
end
local function open(f)
	f.shown = true
	for _, fn in ipairs((f.hooks or {}).OnShow or {}) do fn(f) end
end

local function start(db)
	calls = { registered = {}, unregistered = {}, interaction = {} }
	W.panels = {}
	function GetUIPanel(slot) return W.panels[slot] end
	Enum = Enum or {}
	Enum.PlayerInteractionType = { Merchant = 5 }
	function RegisterPlayerInteraction(kind, info) calls.interaction[#calls.interaction + 1] = { kind = kind, info = info } end
	function MerchantFrame_MerchantShow() end
	function MerchantFrame_MerchantClosed() end
	for _, n in ipairs({ "TimeManagerFrame", "AddonList", "CharacterFrame", "GossipFrame", "QuestFrame", "MerchantFrame" }) do win(n) end
	_G.CharacterFrame.shown, _G.GossipFrame.shown, _G.QuestFrame.shown = false, false, false
	CustomGossipFrameManager = {
		RegisterEvent = function(_, e) calls.registered[#calls.registered + 1] = "gossip " .. e end,
		UnregisterEvent = function(_, e) calls.unregistered[#calls.unregistered + 1] = "gossip " .. e end,
	}
	local q = _G.QuestFrame
	q.RegisterEvent = function(_, e) calls.registered[#calls.registered + 1] = "quest " .. e end
	q.UnregisterEvent = function(_, e) calls.unregistered[#calls.unregistered + 1] = "quest " .. e end
	CharacterMicroButton = { GetButtonState = function() return "NORMAL" end }
	login(db or {}, standardTeam("Haplo"))
end

local function probe(arg) SlashCmdList.HAPLOBOX("takeprobe " .. arg) end

test("not armed: no game window is hooked, also when an addon loads", function()
	start()
	fire("ADDON_LOADED", "Blizzard_TimeManager")
	eq(_G.QuestFrame.hooks, nil, "no hook")
	probe("hide")
	eq(_G.QuestFrame.hooks ~= nil, true, "hooked once armed")
end)

test("hide: an opened window is hidden at once, and the report shows it with the panel slots", function()
	start()
	probe("hide")
	W.panels.left = _G.CharacterFrame
	open(_G.CharacterFrame)
	eq(_G.CharacterFrame:IsShown(), false, "hidden from its show")
	advance(0.3)
	eq(printedMatching("takeover probe: CharacterFrame showed"), 1, "the show is logged")
	eq(printedMatching("takeover probe: CharacterFrame shown=false visible=false"), 1, "the report says hidden")
	eq(printedMatching("takeover probe: panel slots: left=CharacterFrame"), 1, "the slot it still holds")
	eq(printedMatching("takeover probe: character micro button: NORMAL"), 1, "the micro button")
	local log = HaploBox.db.takeProbeLog
	eq(log[#log]:match("character micro button: NORMAL$") ~= nil, true, "kept in the saved log")
	probe("clear")
	eq(HaploBox.db.takeProbeLog, nil, "cleared")
end)

test("none: the baseline leaves the window shown; hidepanel asks the panel manager", function()
	start()
	probe("none")
	open(_G.AddonList)
	eq(_G.AddonList:IsShown(), true, "untouched")
	probe("hidepanel")
	local asked
	HideUIPanel = function(f) asked = f end
	open(_G.AddonList)
	eq(asked, _G.AddonList, "HideUIPanel on it")
end)

test("park: every window under a hidden frame, given back by off; not in combat", function()
	start()
	local before = _G.MerchantFrame:GetParent()
	probe("park")
	eq(_G.MerchantFrame:GetParent() ~= before, true, "moved")
	eq(_G.MerchantFrame:IsVisible(), false, "unseen")
	probe("off")
	eq(_G.MerchantFrame:GetParent(), before, "given back")
	W.combat = true
	probe("park")
	eq(_G.MerchantFrame:GetParent(), before, "not moved in combat")
	eq(printedMatching("only out of combat"), 1, "said")
end)

test("unregister: the gossip manager and the quest window stop hearing their events; off restores them", function()
	start()
	probe("unregister")
	eq(table.concat(calls.unregistered, ","), "gossip GOSSIP_SHOW,quest QUEST_GREETING,quest QUEST_DETAIL,quest QUEST_PROGRESS,quest QUEST_COMPLETE", "unregistered")
	fire("GOSSIP_SHOW")
	advance(0.3)
	eq(printedMatching("takeover probe: after GOSSIP_SHOW %(in combat: no%)"), 1, "reported on the event")
	probe("off")
	eq(table.concat(calls.registered, ","), "gossip GOSSIP_SHOW,quest QUEST_GREETING,quest QUEST_DETAIL,quest QUEST_PROGRESS,quest QUEST_COMPLETE", "registered again")
end)

test("register: the merchant interaction goes to the stand-in, off gives it back to the merchant window", function()
	start()
	probe("register")
	eq(calls.interaction[1].kind, 5, "the merchant type")
	eq(calls.interaction[1].info.frame, "HaploBoxTakeProbeFrame", "our stand-in")
	probe("off")
	local back = calls.interaction[2].info
	eq(back.frame, "MerchantFrame", "back to the merchant window")
	eq(back.showFunc, MerchantFrame_MerchantShow, "its show function")
	eq(back.hideFunc, MerchantFrame_MerchantClosed, "its hide function")
end)

test("binding: the character key clicks the probe's button, which shows the stand-in; off clears it", function()
	start()
	W.bindings = { TOGGLECHARACTER0 = { "C" } }
	probe("binding")
	eq(W.overrides.C.button, "HaploBoxTakeProbeButton", "the key is ours")
	_G.HaploBoxTakeProbeButton.scripts.OnClick(_G.HaploBoxTakeProbeButton)
	eq(_G.HaploBoxTakeProbeFrame:IsShown(), true, "the stand-in shows")
	local listed = false
	for _, n in ipairs(UISpecialFrames) do if n == "HaploBoxTakeProbeFrame" then listed = true end end
	eq(listed, true, "Esc closes it")
	probe("off")
	eq(W.overrides.C, nil, "cleared")
end)

test("park reaches a window whose addon loads after arming, before it opens; off gives it back", function()
	start()
	_G.TimeManagerFrame = nil
	probe("park")
	local clock = win("TimeManagerFrame")
	local before = clock:GetParent()
	fire("ADDON_LOADED", "Blizzard_TimeManager")
	eq(clock:GetParent() ~= before, true, "parked on load")
	eq(clock.hooks ~= nil, true, "hooked on load")
	probe("off")
	eq(clock:GetParent(), before, "given back")
end)

test("park: a window that loads in combat is parked only after combat, an opening before is marked", function()
	start()
	_G.TimeManagerFrame = nil
	probe("park")
	local clock = win("TimeManagerFrame")
	local before = clock:GetParent()
	W.combat = true
	fire("ADDON_LOADED", "Blizzard_TimeManager")
	eq(clock:GetParent(), before, "not moved in combat")
	eq(clock.hooks ~= nil, true, "still observed")
	open(clock)
	eq(printedMatching("TimeManagerFrame was not parked: this opening is no park trial"), 1, "marked")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(clock:GetParent() ~= before, true, "parked after combat")
	probe("off")
	eq(clock:GetParent(), before, "given back")
end)

test("a sample belongs to the method that took it; nothing is logged once off", function()
	start()
	probe("hide")
	open(_G.CharacterFrame)
	probe("none")   -- switched before the delayed sample
	advance(0.3)
	eq(printedMatching("after CharacterFrame %(in combat"), 0, "the hide sample is dropped, not filed under none")
	probe("off")
	HaploBox.db.takeProbeLog = nil
	open(_G.CharacterFrame)
	fire("ADDON_ACTION_BLOCKED", "HaploBox", "x")
	advance(0.3)
	eq(HaploBox.db.takeProbeLog, nil, "nothing logged while off")
	probe("hide")
	open(_G.CharacterFrame)
	advance(0.3)
	local log = HaploBox.db.takeProbeLog
	eq(log[1]:match("%[hide%] hide armed") ~= nil, true, "the method on every saved line")
	eq(printedMatching("takeover probe: stand%-in shown=false"), 1, "the stand-in in the report")
end)

test("blocked actions, unknown methods and the part switched off", function()
	start()
	probe("hide")
	fire("ADDON_ACTION_BLOCKED", "HaploBox", "CharacterFrame:Hide()")
	eq(printedMatching("takeover probe: ADDON_ACTION_BLOCKED CharacterFrame:Hide%(%)"), 1, "blocked logged")
	probe("sideways")
	eq(printedMatching("methods: none, hide"), 1, "the methods listed")
	local armed = printedMatching("armed")
	start({ modules = { takeprobe = false } })
	probe("hide")
	eq(printedMatching("armed"), armed, "no word while off")
end)
