-- Mini Heal view (#10): a local layout of the same secure rows.

local function rowFor(unit)
	for i = 1, 10 do
		local r = _G["HaploBoxPartyRow" .. i]
		if r and r.unit == unit then return r end
	end
	error("no row for " .. unit)
end

local function setup(db)
	party("Elya", "Nyra")
	login(db or {}, standardTeam("Haplo"))
	return rowFor("party1")
end

test("Mini Heal hides everything but the health tile, and main brings it back", function()
	local r = setup()
	eq(r.power.shown, true, "main: power bar shown")
	HB.SetOption("teamFrameView", "mini")
	eq(HB.AppliedView(), "mini", "applied out of combat")
	eq(r.power.shown, false, "power hidden")
	eq(r.rested.shown, false, "XP hidden")
	eq(r.box.shown, false, "follow box hidden")
	eq(r.focusText.shown, false, "focus hidden")
	eq(r.moneyText.shown, false, "gold hidden")
	eq(HaploBoxPartyFrame.footer.shown, false, "TEAM line hidden")
	eq(r.attrs.unit, "party1", "the tile targets the same unit")
	HB.SetOption("teamFrameView", "main")
	eq(r.power.shown, true, "power back")
	eq(r.box.shown, true, "follow box back")
	eq(r.focusText.shown, true, "focus back")
	eq(r.health.point[1], "TOPLEFT", "health anchored")
	eq(r.health.point[3], -19, "main anchor restored")
end)

test("updates in Mini Heal do not bring hidden parts back", function()
	local r = setup({ teamFrameView = "mini" })
	W.auras = { party1 = { HELPFUL = {
		{ name = "Fort", icon = 1, duration = 3600, expirationTime = W.now + 3000, sourceUnit = "player" },
	} } }
	fire("UNIT_AURA", "party1")
	fire("UNIT_HEALTH", "party1")
	fire("UNIT_POWER_UPDATE", "party1")
	HB.Test.RefreshPartyFrame()
	eq(r.power.shown, false, "power still hidden")
	for _, b in ipairs(r.buffs) do eq(b.shown, false, "no buff strip") end
end)

test("a view change in combat waits, and the rows keep their layout until then", function()
	local r = setup()
	W.combat = true
	HB.ToggleView()
	eq(HB.db.teamFrameView, "mini", "asked for")
	eq(HB.AppliedView(), "main", "not applied in combat")
	eq(printedMatching("after combat"), 1, "says so")
	fire("UNIT_AURA", "party1")
	HB.Test.RefreshPartyFrame()
	eq(r.power.shown, true, "main layout untouched in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HB.AppliedView(), "mini", "applied after combat")
	eq(r.power.shown, false, "now mini")
end)

test("each view keeps its own size, and bad saved sizes fall back", function()
	setup({ teamW = 300, teamMiniW = 120, teamMiniH = 0 / 0 })
	HB.SetOption("teamFrameView", "mini")
	local r = rowFor("party1")
	eq(r.bg.width, 120, "mini width")
	eq(r.bg.height, 46, "NaN height falls back to 46")
	HB.SetOption("teamFrameView", "main")
	eq(r.bg.width, 300, "main width kept")
	HB.ResetPartyPosition()
	eq(HB.layout.teamMiniW, nil, "reset clears the mini size too")
end)

test("Mini Heal at its smallest keeps the bar buttons and buff text inside the frame", function()
	local r = setup({ teamMiniW = 90 })
	HB.SetOption("teamRequiredBuffs", "Arcane Intellect")
	HB.SetOption("teamFrameView", "mini")
	local frame = HaploBoxPartyFrame
	eq(frame.sendButton.shown, false, "no Send team in Mini Heal")
	eq(frame.gearButton.width + 2 <= 90, true, "the gear fits 90 px")
	eq(r.requiredShort, true, "short required-buff text")
	W.auras = { party1 = { HELPFUL = {} } }
	fire("UNIT_AURA", "party1")
	assert(r.required.text:find("%-1"), "count only: " .. tostring(r.required.text))
	HB.SetOption("teamFrameView", "main")
	eq(frame.sendButton.shown, true, "Send team back")
	eq(r.requiredShort, false, "full text on the main bar")
end)

test("rows are registered for Clique in both views", function()
	setup({ teamFrameView = "mini" })
	eq(ClickCastFrames[HaploBoxPartyRow1], true, "row registered")
end)

test("the view is local: switching sends nothing", function()
	setup()
	W.sent = {}
	HB.ToggleView()
	advance(2)
	eq(#W.sent, 0, "no addon message")
end)

local function resize(dx, dy)
	UIParent:SetSize(1600, 896)
	HB.Unlock.Open()
	local g = HB.Test.UnlockMover("teamframe").grip
	W.cursorX, W.cursorY = 0, 0
	g.scripts.OnMouseDown(g)
	W.cursorX, W.cursorY = dx, dy
	g.scripts.OnUpdate(g)
	g.scripts.OnMouseUp(g)
	HB.Unlock.Close()
	UIParent.width, UIParent.height = nil, nil
end

test("Mini Heal tiles grow far past the main rows' limit; main rows keep theirs", function()
	setup({ teamFrameView = "mini" })
	resize(2000, -2000)
	eq(HB.layout.teamMiniW, 900, "tile width up to 900")
	eq(HB.layout.teamMiniH, 200, "tile height up to 200")
	HB.SetOption("teamFrameView", "main")
	resize(2000, -2000)
	eq(HB.layout.teamW, 500, "main width still stops at 500")
	eq(HB.layout.teamRowH, 70, "main height still stops at 70")
end)

test("a resize of Mini Heal in a row splits the width over the tiles, not the height", function()
	setup({ teamFrameView = "mini", teamMiniRow = true, teamMiniW = 100, teamMiniH = 46 })
	resize(90, -30)   -- three tiles side by side, one row high
	eq(HB.layout.teamMiniW, 130, "each tile gets a third of the width")
	eq(HB.layout.teamMiniH, 76, "the one row gets all the height")
end)

test("tall tiles get bigger name and health text, and main rows the plain fonts again", function()
	local r = setup({ teamFrameView = "mini", teamMiniH = 92 })
	local base = select(2, HaploBoxGameFontHighlightSmall:GetFont())
	eq(r.pctText.fontSize, base * 2, "twice as tall: twice the text")
	HB.SetOption("teamFrameView", "main")
	eq(r.pctText.fontObject, "HaploBoxGameFontHighlightSmall", "main: the shared font again")
	eq(r.pctText.fontSize, nil, "no size of its own")
	HB.SetOption("teamFrameView", "mini")
	HB.SetOption("teamMiniH", 46)
end)

test("large health tiles keep a class stripe and a quieter fill, main restores the full colour", function()
	local r = setup()
	local full = r.health.barColor
	HB.SetOption("teamFrameView", "mini")
	assert(r.health.barColor[3] < full[3], "muted tile")
	eq(r.health.stripe.color[3], full[3], "class stripe")
	eq(r.health.stripe:IsShown(), true, "visible")
	HB.SetOption("teamFrameView", "main")
	eq(r.health.stripe:IsShown(), false, "no stripe on main")
	eq(r.health.barColor[3], full[3], "main fill restored")
end)
