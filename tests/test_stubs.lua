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
	eq(true, true, "a frame that is not protected takes it")
	W.combat = false
	b:SetWidth(5)
	eq(true, true, "out of combat the protected one takes it")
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
