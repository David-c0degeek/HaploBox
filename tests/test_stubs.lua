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
