-- Your buffs and debuffs: HaploBox's windows in place of the game's, beside the minimap.

local function hidden(f) return HB.Test.BlizzardHidden(f) and f.allEventsOff == true and f:GetParent() ~= UIParent end

local function group(w) return w.container.groups[next(w.container.groups)] end

local function start(db, opts)
	opts = opts or {}
	for _, n in ipairs({ "BuffFrame", "DebuffFrame" }) do _G[n] = CreateFrame("Frame", n, UIParent) end
	W.combat = opts.combat
	db = db or {}
	if db.modules == nil then db.modules = { buffs = true } end
	login(db, standardTeam("Haplo"))
end

test("switched off (the default): the game's buff frames stay, no windows", function()
	start({ modules = {} })
	eq(HB.GetModule("buffs").enabled, false, "off by default")
	eq(HaploBoxBuffs, nil, "no buff window")
	eq(hidden(BuffFrame), false, "the game's buff frame stays")
end)

test("on: your buff and debuff windows replace the game's", function()
	start()
	eq(group(HaploBoxBuffs).filter, "HELPFUL", "your buffs window")
	eq(group(HaploBoxDebuffs).filter, "HARMFUL", "your debuffs window")
	eq(hidden(BuffFrame), true, "the game's buff frame hidden")
	eq(hidden(DebuffFrame), true, "and its debuff frame")
	eq(group(HaploBoxBuffs).buttons[1].cancelButtons, "RightButtonUp", "right click cancels a buff")
	eq(group(HaploBoxDebuffs).buttons[1].cancelButtons, nil, "not a debuff")
	local count = group(HaploBoxBuffs).buttons[1].hbCount
	eq(count.fontSize, 12, "stacks at half the 24 pixel icon, as big as the game's")
	eq(count.fontFlags, "OUTLINE", "outlined, readable on any icon")
	eq(HaploBoxBuffs.width, 16 * 24 + 15 * 4, "16 to a line")
	eq(HaploBoxBuffs.height, 3 * 36 + 2 * 4, "three lines for 32 buffs and 3 weapon enchants")
	eq(HaploBoxBuffs.point[1], "TOPRIGHT", "without the minimap part: by the screen's top right")
	eq(HaploBoxBuffs.point[4], -220, "its own default place")
	eq(HaploBoxDebuffs.point[2], HaploBoxBuffs, "the debuff window under the buff window")
end)

test("with HaploBox's minimap: the buff window sits left of it and its left-hand buttons, and follows it", function()
	start({ modules = { buffs = true, minimap = true } })
	local edge = (HB.MinimapEdges())
	local p = HaploBoxBuffs.point
	eq(p[1] .. p[3], "TOPRIGHTTOPLEFT", "its right edge on the minimap's left")
	eq(p[2], edge, "on the outer left edge")
	eq(edge.point[2], HaploBoxMinimap, "which is the minimap frame's")
	eq(edge.point[4] < 0, true, "left of the tracking and calendar buttons")
	eq(HaploBoxBuffs.container.flowAnchor, "TOPRIGHT", "icons start at the right edge")
	eq(HaploBoxBuffs.container.flowGrow[1], AnchorUtil.FlowDirection.Left, "and grow to the left")
	eq(HaploBoxDebuffs.point[2], HaploBoxBuffs, "the debuffs under the buffs")
end)

test("no room left of the minimap: the windows go on its right side, inside the screen", function()
	local width = UIParent.width
	UIParent.width = 1920
	start({ modules = { buffs = true, minimap = true } })
	HB.layout.minimapPos = { 0, 700 }   -- the minimap at the screen's left edge, its buttons on its right
	HB.UpdateMinimap()
	local _, right = HB.MinimapEdges()
	local p = HaploBoxBuffs.point
	eq(p[1] .. p[3], "TOPLEFTTOPRIGHT", "the buff window right of the minimap")
	eq(p[2], right, "past its right-hand buttons")
	eq(right.point[4] > 0, true, "which sit right of the frame")
	eq(HaploBoxBuffs.container.flowAnchor, "TOPLEFT", "icons start at the left edge")
	eq(HaploBoxBuffs.container.flowGrow[1], AnchorUtil.FlowDirection.Right, "and grow to the right")
	local d = HaploBoxDebuffs.point
	eq(d[1] .. d[3], "TOPLEFTBOTTOMLEFT", "the debuffs under it, by its left edge")
	eq(HaploBoxDebuffs.container.flowAnchor, "TOPLEFT", "growing the same way")
	local l, _, w = HB.Unlock.RectOf(HaploBoxBuffs)
	eq(l >= 0 and l + w <= 1920, true, "inside the screen")
	UIParent.width = width
end)

test("a place saved in unlock mode wins; reset goes back beside the minimap", function()
	local width = UIParent.width
	UIParent.width = 1920
	start({ modules = { buffs = true, minimap = true } })
	HB.Unlock.Open()
	local el = HB.Test.UnlockMover("playerbuffs").el
	el.place(20, 700)
	eq(HaploBoxBuffs.point[1] .. HaploBoxBuffs.point[4], "TOPLEFT20", "where it was put")
	eq(HaploBoxBuffs.container.flowAnchor, "TOPLEFT", "on the left: icons start at the left edge")
	eq(HB.Profiles.InLayout("buffsPos"), true, "saved in the layout")
	eq(HaploBoxDebuffs.point[2], HaploBoxBuffs, "the unsaved debuffs follow it")
	el.reset()
	eq(HaploBoxBuffs.point[2], (HB.MinimapEdges()), "beside the minimap again")
	HB.Unlock.Close()
	UIParent.width = width
end)

test("in combat nothing moves until it ends", function()
	start({ modules = { buffs = true, minimap = true } }, { combat = true })
	eq(HaploBoxBuffs, nil, "no windows made in combat")
	eq(hidden(BuffFrame), false, "the game's stays meanwhile")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(HaploBoxBuffs.point[2], (HB.MinimapEdges()), "made and placed after combat")
	eq(hidden(BuffFrame), true, "the game's hidden then")
end)

test("the game refuses a window: its own frame stays, the other is still replaced", function()
	W.failAuraFilter = "HELPFUL"
	start()
	W.failAuraFilter = nil
	eq(HaploBoxBuffs == nil or not HaploBoxBuffs:IsShown(), true, "no buff window")
	eq(hidden(BuffFrame), false, "the game's buff frame stays")
	eq(hidden(DebuffFrame), true, "the debuff frame replaced")
	eq(HaploBoxDebuffs.point[4], -220, "the debuffs at their own place")
end)

test("icon size waits for /reload; the text shadow switches at once", function()
	start({ buffsSize = "28" })
	eq(group(HaploBoxBuffs).layout.elementWidth, 28, "28 px icons")
	HB.SetOption("buffsSize", "32")
	eq(group(HaploBoxBuffs).layout.elementWidth, 28, "unchanged until /reload")
	local ab = HaploBoxBuffs.look.buttons[1]
	eq(ab.hbTime.shadowColor[4], 1, "a shadow under its time")
	HB.SetOption("buffsShadow", false)
	eq(ab.hbTime.shadowColor[4], 0, "off")
	eq(ab.hbCount.shadowColor[4], 0, "and under its stacks")
end)

test("each icon: a one-pixel HaploBox edge, the icon inside it; debuffs: the edge in the dispel colour", function()
	start()
	local ab = HaploBoxBuffs.look.buttons[1]
	local face, px = ab.hbFace, HB.Style.Pixel(ab.hbFace)
	local r, g, b = HB.Style.Color("border")
	eq(face.hbBorder.top.color[1] == r and face.hbBorder.top.color[2] == g and face.hbBorder.top.color[3] == b, true, "the HaploBox edge colour")
	eq(face.hbShadow, nil, "no soft shadow round the icon")
	local p = ab.iconTexture.point
	eq(p[1] == "BOTTOMRIGHT" and p[2] == face and p[4] == -px and p[5] == px, true, "the icon one pixel in")
	eq(ab.dispelTextures, nil, "a buff has no dispel colour")
	local db = HaploBoxDebuffs.look.buttons[1]
	local d = db.dispelTextures[1]
	eq(d.options.style, Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset, "the game tints it")
	eq(d.texture.point, nil, "fills the face") -- SetAllPoints, no single anchor
	eq(d.texture.layer .. d.texture.sublevel, "ARTWORK-1", "over the edge")
	eq(db.iconTexture.layer .. db.iconTexture.sublevel, "ARTWORK0", "under the icon")
	eq(d.texture:IsShown(), false, "hidden until the game shows it")
end)

test("the game refuses the dispel colour: the debuff keeps the plain HaploBox edge", function()
	W.failDispelTexture = true
	start()
	W.failDispelTexture = nil
	local db = HaploBoxDebuffs.look.buttons[1]
	eq(db.dispelTextures, nil, "nothing registered")
	eq(db.hbFace.hbBorder.top:IsShown(), true, "the edge shows")
	local white = 0
	for _, t in ipairs(db.hbFace.textures) do
		if t.color and t.color[1] == 1 and t.color[2] == 1 and t.color[3] == 1 and t:IsShown() then white = white + 1 end
	end
	eq(white, 0, "no white square")
end)

test("the game refuses your debuff window: its debuff frame stays", function()
	W.failAuraFilter = "HARMFUL"
	start()
	W.failAuraFilter = nil
	eq(hidden(DebuffFrame), false, "the game's debuff frame stays")
	eq(hidden(BuffFrame), true, "the buff frame replaced")
end)

test("the game takes only half of a growth change: the old one comes back", function()
	local width = UIParent.width
	UIParent.width = 1920
	start()
	local c = HaploBoxBuffs.container
	local real = c.SetFlowLayoutGrowthDirection
	c.SetFlowLayoutGrowthDirection = function(self, h, v)
		if h == AnchorUtil.FlowDirection.Right then error("refused") end
		return real(self, h, v)
	end
	HB.layout.buffsPos = { 20, 700 }
	HB.Test.UpdateBuffs()
	c.SetFlowLayoutGrowthDirection = real
	eq(c.flowAnchor, "TOPRIGHT", "back to the right edge")
	eq(c.flowGrow[1], AnchorUtil.FlowDirection.Left, "growing left, as before")
	UIParent.width = width
end)

test("a narrow window with no room either side: the windows go under the minimap, inside the screen", function()
	local width, height = UIParent.width, UIParent.height
	UIParent.width, UIParent.height = 640, 480
	start({ modules = { buffs = true, minimap = true } })
	HB.layout.minimapPos = { 640 - 196 - 42 - 4, 470 }   -- right-aligned, its buttons on its left
	HB.UpdateMinimap()
	local function inside(where)
		for _, w in ipairs({ HaploBoxBuffs, HaploBoxDebuffs }) do
			local l, b, ww, hh = HB.Unlock.RectOf(w)
			eq(l >= 0 and l + ww <= 640 and b >= 0 and b + hh <= 480, true,
				where .. ": " .. w:GetName() .. " inside the screen: x " .. l .. " to " .. (l + ww) .. ", y " .. b .. " to " .. (b + hh))
		end
	end
	local _, mb = HB.Unlock.RectOf(HaploBoxMinimap)
	local _, bb, _, bh = HB.Unlock.RectOf(HaploBoxBuffs)
	eq(bb + bh <= mb, true, "under the map")
	eq(HaploBoxBuffs.container.flowAnchor, "TOPRIGHT", "filling from the right edge")
	inside("map high and right")
	HB.layout.minimapPos = { 398, 196 }   -- low: no room under it
	HB.UpdateMinimap()
	inside("map low")
	HB.layout.minimapPos = { 200, 470 }   -- in the middle, high
	HB.UpdateMinimap()
	inside("map in the middle")
	HB.layout.minimapPos = { 200, 300 }   -- room neither under nor over it
	HB.UpdateMinimap()
	inside("map in the middle of the height")
	UIParent.width, UIParent.height = width, height
end)

test("first placement already fits both windows: a low map in a small window", function()
	local width, height = UIParent.width, UIParent.height
	UIParent.width, UIParent.height = 640, 480
	start({ modules = { buffs = true, minimap = true }, minimapPos = { 398, 286 } })
	for _, w in ipairs({ HaploBoxBuffs, HaploBoxDebuffs }) do
		local l, b, ww, hh = HB.Unlock.RectOf(w)
		eq(l >= 0 and l + ww <= 640 and b >= 0 and b + hh <= 480, true, "at login: " .. w:GetName() .. " y " .. b .. " to " .. (b + hh))
	end
	UIParent.width, UIParent.height = width, height
end)

test("first placement already fits both windows: a low map with room beside it", function()
	local width, height = UIParent.width, UIParent.height
	UIParent.width, UIParent.height = 1920, 1080
	start({ modules = { buffs = true, minimap = true }, minimapPos = { 1680, 120 }, minimapSize = 120, buffsSize = "32" })
	local p = HaploBoxBuffs.point
	eq(p[1] .. p[3], "TOPRIGHTTOPLEFT", "left of the map")
	for _, w in ipairs({ HaploBoxBuffs, HaploBoxDebuffs }) do
		local l, b, ww, hh = HB.Unlock.RectOf(w)
		eq(l >= 0 and l + ww <= 1920 and b >= 0 and b + hh <= 1080, true, "low beside the map: " .. w:GetName() .. " y " .. b .. " to " .. (b + hh))
	end
	UIParent.width, UIParent.height = width, height
end)

-- the buff window's weapon enchant slots, as { enabled, ... } by slot 0, 1, 2
local function enchants(w)
	local out = {}
	for slot = 0, 2 do
		local e = w.container.enchants and w.container.enchants[slot]
		out[#out + 1] = e == nil and "none" or (e.enabled and "on" or "off")
	end
	return table.concat(out, " ")
end
local TWO, THREE = 2 * 36 + 4, 3 * 36 + 2 * 4   -- the holder's height for two and three lines

test("weapon enchants lead the buff window: three slots the game fills, with the HaploBox look and the cancel click", function()
	start()
	eq(enchants(HaploBoxBuffs), "on on on", "main hand, off hand and ranged")
	eq(HaploBoxDebuffs.container.enchants, nil, "none in the debuff window")
	local ab = HaploBoxBuffs.container.enchants[0].button
	eq(ab.width .. "x" .. ab.height, "24x36", "sized as a buff icon")
	assert(ab.hbFace and ab.hbFace.hbBorder, "the HaploBox edge")
	eq(ab.cancelButtons, "RightButtonUp", "right click cancels it, as a buff")
	eq(HaploBoxBuffs.container.enchants[0].opts.hidePermanent, nil, "one without a time is shown too")
	local l = HaploBoxBuffs.container.enchantLayout
	eq(l.elementWidth .. " " .. l.elementHeight .. " " .. l.elementSpacing, "24 36 4", "laid out as the buffs are")
	eq(l.placement, nil, "the game's default place: before the buffs")
	eq(l.forceNewLine, nil, "on the buffs' first line")
	eq(HaploBoxBuffs.height, THREE, "the window spans 35 icons at 16 a line")
end)

test("the weapon enchant switch works without /reload, waits for combat, and the unsaved debuff window follows", function()
	start({ buffsEnchants = false })
	eq(enchants(HaploBoxBuffs), "off off off", "started switched off")
	eq(HaploBoxBuffs.height, TWO, "two lines")
	eq(HaploBoxDebuffs.point[2], HaploBoxBuffs, "the debuff window under the buff window")
	HB.SetOption("buffsEnchants", true)
	eq(enchants(HaploBoxBuffs), "on on on", "on at once")
	eq(HaploBoxBuffs.height, THREE, "a line more, and the debuff window hangs under it")
	local c, asked = HaploBoxBuffs.container, 0
	local switch = c.SetItemEnchantmentEnabled
	c.SetItemEnchantmentEnabled = function(...) asked = asked + 1 return switch(...) end
	W.combat = true
	HB.SetOption("buffsEnchants", false)
	eq(enchants(HaploBoxBuffs), "on on on", "in combat: not yet")
	eq(asked, 0, "and the game is not asked")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(asked, 3, "after combat: each slot once")
	eq(enchants(HaploBoxBuffs), "off off off", "all off")
	eq(HaploBoxBuffs.height, TWO, "two lines again")
end)

test("a place saved for the debuff window stays when the weapon enchants change the buff window's height", function()
	UIParent:SetSize(1600, 900)
	start({ debuffsPos = { 300, 500 } })
	local p = HaploBoxDebuffs.point
	eq(p[2] == UIParent and p[4] == 300 and p[5] == 500, true, "the saved corner")
	HB.SetOption("buffsEnchants", false)
	p = HaploBoxDebuffs.point
	eq(p[2] == UIParent and p[4] == 300 and p[5] == 500, true, "unchanged")
	UIParent.width, UIParent.height = nil, nil
end)

test("the game refuses a weapon enchant slot: the buff window keeps its buffs and counts only the slots it has", function()
	W.failEnchantSlot = 1
	start()
	eq(enchants(HaploBoxBuffs), "on none on", "the off hand refused, the others taken")
	eq(group(HaploBoxBuffs).filter, "HELPFUL", "the buffs are there")
	eq(HaploBoxBuffs.height, THREE, "34 icons: still three lines")
	eq(hidden(BuffFrame), true, "the window still replaces the game's")
	W.failEnchantSlot = nil
end)

test("the game refuses to switch the weapon enchants off: they stay counted in the window's size", function()
	start()
	W.failEnchantToggle = true
	HB.SetOption("buffsEnchants", false)
	eq(enchants(HaploBoxBuffs), "on on on", "still on in the game")
	eq(HaploBoxBuffs.height, THREE, "so the window still spans them")
	W.failEnchantToggle = nil
	HB.SetOption("buffsEnchants", true)
	HB.SetOption("buffsEnchants", false)
	eq(enchants(HaploBoxBuffs), "off off off", "taken the next time")
	eq(HaploBoxBuffs.height, TWO, "and the size follows")
end)

test("a client without weapon enchant slots: the buff window as before", function()
	local slots = AuraContainerItemEnchantmentSlot
	AuraContainerItemEnchantmentSlot = nil
	start()
	eq(HaploBoxBuffs.container.enchants, nil, "none asked for")
	eq(HaploBoxBuffs.height, TWO, "two lines")
	AuraContainerItemEnchantmentSlot = slots
end)
