-- The stubs themselves: they model what the game does where a test relies on it.

test("stubs: an event reaches its frames in the order they registered", function()
	local got, want = {}, {}
	for i = 1, 40 do
		local f = CreateFrame("Frame")
		f:RegisterEvent("STUB_ORDER")
		f:SetScript("OnEvent", function() got[#got + 1] = i end)
		want[i] = i
	end
	fire("STUB_ORDER")
	eq(table.concat(got, ","), table.concat(want, ","), "registration order")
end)

test("stubs: a widget method the game does not have fails as in the game; one it has works", function()
	local f = CreateFrame("Frame")
	local ok, err = pcall(function() f:SetWidht(10) end)
	eq(ok, false, "a misspelt method is an error")
	eq(tostring(err):find("SetWidht") ~= nil, true, "naming it: " .. tostring(err))
	eq(f.NoSuchChild, nil, "a missing key reads nil")
	eq(type(f.SetToplevel), "function", "a game method without its own stub")
end)

test("stubs: in combat a protected frame refuses every method the documentation marks protected", function()
	local b = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
	W.combat = true
	for _, m in ipairs({ "SetWidth", "EnableMouse", "SetScale", "SetAttribute", "Show" }) do
		local ok, err = pcall(b[m], b, 1)
		eq(ok == false and tostring(err):find("protected frame in combat") ~= nil, true, m .. ": " .. tostring(err))
	end
	local plain = CreateFrame("Frame", nil, UIParent)
	plain:SetWidth(5)
	eq(plain.width, 5, "a frame that is not protected takes it")
	W.combat = false
	b:SetWidth(5)
	eq(b.width, 5, "out of combat the protected one takes it")
end)

-- IsProtected's two results as one string
local function prot(f)
	local is, explicit = f:IsProtected()
	return tostring(is) .. " " .. tostring(explicit)
end

test("stubs: a plain frame is protected, not explicitly, once a protected frame is anchored to it", function()
	local b = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
	local a = CreateFrame("Frame", nil, UIParent)
	eq(prot(b), "true true", "a secure button: protected, explicitly")
	eq(prot(a), "false false", "a plain frame")
	-- the other direction: a plain frame anchored to the button stays plain
	local hanger = CreateFrame("Frame", nil, UIParent)
	hanger:SetPoint("LEFT", b, "RIGHT", 4, 0)
	eq(prot(hanger), "false false", "a plain frame anchored to the button")
	W.combat = true
	a:SetWidth(4)
	eq(a.width, 4, "before the anchor the plain frame takes a protected method in combat")
	W.combat = false
	b:SetPoint("CENTER", a, "CENTER")
	eq(prot(a), "true false", "the button anchored to it: protected, not explicitly")
	W.combat = true
	local ok, err = pcall(a.SetWidth, a, 5)
	eq(ok == false and tostring(err):find("protected frame in combat") ~= nil, true, "and refused in combat: " .. tostring(err))
	eq(a.width, 4, "its width as it was")
	W.combat = false
	a:SetWidth(5)
	eq(a.width, 5, "out of combat it takes it")
end)

test("stubs: filling a frame anchors to it too, and a frame protected by an anchor passes it on", function()
	local b = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
	local a, c = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
	b:SetAllPoints(a)
	eq(prot(a), "true false", "filled by a secure button")
	a:SetPoint("TOP", c, "BOTTOM")
	eq(prot(c), "true false", "the frame it hangs on in turn")
	-- a parent of a secure frame is protected the same way, and passes it on the same way
	local holder, d = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
	CreateFrame("Button", nil, holder, "SecureActionButtonTemplate")
	eq(prot(holder), "true false", "a secure button's parent")
	holder:SetPoint("LEFT", d, "RIGHT")
	eq(prot(d), "true false", "what that parent hangs on")
end)

test("stubs: anchors that protect nothing: a plain frame's, offsets without a frame, the screen", function()
	local plain, target = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
	plain:SetPoint("CENTER", target, "CENTER")
	plain:SetAllPoints(target)
	eq(prot(target), "false false", "a plain frame anchored to it")
	local b = CreateFrame("Button", nil, target, "SecureActionButtonTemplate")
	local other = CreateFrame("Frame", nil, UIParent)
	b:SetPoint("CENTER", 3, 4)
	b:SetPoint("CENTER")
	b:SetAllPoints()
	eq(prot(other), "false false", "offsets only, or the parent: no other frame touched")
	b:SetPoint("CENTER", UIParent, "CENTER")
	b:SetAllPoints(UIParent)
	eq(prot(UIParent), "false false", "the screen is never protected")
	W.combat = true
	UIParent:SetWidth(UIParent.width or 1024)
	W.combat = false
end)

test("a stub secret refuses arithmetic, ordering, concatenation, indexing and calling, each on its own", function()
	local s = W.secret()
	eq(issecretvalue(s), true, "the game calls it secret")
	local uses = {
		add = function() return s + 1 end, added = function() return 1 + s end, subtract = function() return s - 1 end,
		multiply = function() return s * 2 end, divide = function() return s / 2 end, modulo = function() return s % 2 end,
		power = function() return s ^ 2 end, negate = function() return -s end,
		concat = function() return s .. "" end, concatenated = function() return "" .. s end,
		less = function() return s < W.secret() end, lessOrEqual = function() return s <= W.secret() end,
		index = function() return s.x end, write = function() s.x = 1 end, call = function() return s() end,
	}
	for name, use in pairs(uses) do
		local ok, err = pcall(use)
		eq(ok, false, name .. " is refused")
		assert(tostring(err):find("a secret value was used", 1, true), name .. ": " .. tostring(err))
	end
	eq(not s, false, "a truth test is not refused here (the source scan covers it)")
	eq(s == 1, false, "nor an equality against a plain value")
	W.secrets = nil
end)

test("UnitIsUnit answers a secret only for a compound token on a restricted map", function()
	W.units.target, W.units.targettarget = "Mob", "Haplo"
	eq(UnitIsUnit("targettarget", "player"), true, "plain off a restricted map")
	W.restrictedMap = true
	eq(issecretvalue(UnitIsUnit("targettarget", "player")), true, "a compound token first")
	eq(issecretvalue(UnitIsUnit("player", "party1target")), true, "or second")
	eq(issecretvalue(UnitIsUnit("targettarget", "softinteract")), true, "also against the soft-interact target")
	eq(issecretvalue(UnitIsUnit("softinteract", "targettarget")), true, "in either order")
	eq(UnitIsUnit("target", "player"), false, "plain tokens stay readable")
	W.restrictedMap, W.secrets, W.units.target, W.units.targettarget = nil, nil, nil, nil
end)
