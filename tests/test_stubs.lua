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
