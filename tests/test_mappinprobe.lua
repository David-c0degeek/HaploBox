-- The temporary map pin probe: one pin through the map canvas's provider API.

-- a world map canvas that behaves as Forever's: adding calls OnAdded only, removing
-- calls RemoveAllData then OnRemoved; pins kept per template
local function canvas()
	local map = { providers = {}, pins = {} }
	function map:AddDataProvider(p) self.providers[p] = true p:OnAdded(self) end
	function map:RemoveDataProvider(p) p:RemoveAllData() self.providers[p] = nil p:OnRemoved(self) end
	function map:GetMapID() return 1429 end
	function map:AcquirePin(template)
		local pin = { template = template, icon = CreateFrame("Frame"):CreateTexture() }
		function pin:SetPosition(x, y) self.x, self.y = x, y end
		self.pins[#self.pins + 1] = pin
		return pin
	end
	function map:RemoveAllPinsByTemplate(template)
		for i = #self.pins, 1, -1 do if self.pins[i].template == template then table.remove(self.pins, i) end end
	end
	function map:Refresh() for p in pairs(self.providers) do p:RefreshAllData() end end
	return map
end

local function start(db)
	W.map = { id = 1429, x = 0.45, y = 0.33 }
	WorldMapFrame = canvas()
	login(db or {}, standardTeam("Haplo"))
end

test("on: one pin at once at the player's place; a refresh keeps one; off leaves none", function()
	start()
	SlashCmdList.HAPLOBOX("mapprobe")
	local m = WorldMapFrame
	eq(#m.pins, 1, "one pin right away")
	eq(m.pins[1].template, "HaploBoxMapProbePinTemplate", "its template")
	eq(m.pins[1].x, 0.45, "at the player")
	m:Refresh()
	m:Refresh()
	eq(#m.pins, 1, "still one")
	eq(printedMatching("map probe: pin on map 1429 %(in combat: no%)"), 3, "logged")
	SlashCmdList.HAPLOBOX("mapprobe")
	eq(#m.pins, 0, "none after off")
	eq(next(m.providers), nil, "the provider went")
	SlashCmdList.HAPLOBOX("mapprobe")
	eq(#m.pins, 1, "on again")
end)

test("no position, a blocked action, and a map not loaded yet are each said", function()
	start()
	SlashCmdList.HAPLOBOX("mapprobe")
	W.map = nil
	WorldMapFrame:Refresh()
	eq(#WorldMapFrame.pins, 0, "no pin")
	eq(printedMatching("no position on map 1429"), 1, "said")
	fire("ADDON_ACTION_BLOCKED", "HaploBox", "WorldMapFrame:SetMapID()")
	eq(printedMatching("map probe: blocked WorldMapFrame:SetMapID%(%)"), 1, "blocked logged")
	WorldMapFrame = nil
	start()
	WorldMapFrame = {}
	SlashCmdList.HAPLOBOX("mapprobe")
	eq(printedMatching("not loaded yet"), 1, "inconclusive")
end)

test("the part off: no word", function()
	start({ modules = { mapprobe = false } })
	SlashCmdList.HAPLOBOX("mapprobe")
	eq(#WorldMapFrame.pins, 0, "nothing")
	eq(printedMatching("map probe"), 0, "no word")
end)
