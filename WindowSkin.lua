-- A game window in the HaploBox look: our own background and edge under it, the game's
-- own art faded and the title in our font, without moving the window, replacing its
-- scripts or writing a field on it (its state stays in a table of ours).
-- Apply is all or nothing: anything it needs that is missing, unreadable or refused leaves
-- the window in the game's look whole.
local HB = HaploBox

local WS = {}
HB.WindowSkin = WS

-- frame -> { spec, deco, faded = { region = alpha }, title, font, hooked, on, watching,
--   controls = { control -> { kind, ctl, deco, faded, on, hot, sel, watching,
--     lines, glyph = lines once all its strokes are set } } }
local skins = setmetatable({}, { __mode = "k" })

-- "Inset.NineSlice" read key by key; nil when any step is missing
local function find(frame, path)
	local t = frame
	for key in path:gmatch("[^.]+") do
		t = HB.ReadField(t, key, "table")
		if not t then return nil end
	end
	return t
end

-- The frame's aspects (anchors, strata, alpha) are all plain: a frame of ours may anchor
-- to it. Anything unreadable counts as secret.
function WS.AnchorSafe(frame)
	return type(frame) == "table" and HB.Call(frame.HasAnySecretAspect, frame) == false
end

local function alphaOf(region)
	return HB.Readable(HB.Call(region.GetAlpha, region), "number")
end

-- a global frame name followed by keys ("QuestDetailScrollFrame.ScrollBar")
function WS.Named(path)
	local name, rest = path:match("^([^.]+)%.?(.*)$")
	local global = HB.ReadField(_G, name, "table")
	if global and rest ~= "" then return find(global, rest) end
	return global
end

-- a control a spec names: a key path from the window, else a global name and keys
local function control(frame, path)
	return find(frame, path) or WS.Named(path)
end

-- the active members of a frame pool a spec names, read in one guarded walk: none when
-- anything in it fails
local function members(frame, path)
	local pool = control(frame, path)
	local out = {}
	local ok = pcall(function()
		local called, iter, state, init = HB.PCall(HB.ReadField(pool, "EnumerateActive", "function"), pool)
		if not called then error("unreadable") end
		for member in iter, state, init do
			if HB.Readable(member, "table") then out[#out + 1] = member end
		end
	end)
	return ok and out or {}
end

-- spec fields that list controls of one kind, each a key path or a global name
local FIELDS = { buttons = "button", dropdowns = "dropdown", sidetabs = "sidetab", righttabs = "righttab",
	searchboxes = "field", squares = "square", minitabs = "minitab" }

-- the controls a spec names that are there: { { control, kind } }
local function controlsOf(frame, spec)
	local out = {}
	for field, kind in pairs(FIELDS) do
		for _, path in ipairs(spec[field] or {}) do
			local c = control(frame, path)
			if c then out[#out + 1] = { c, kind } end
		end
	end
	local close = spec.close and control(frame, spec.close)
	if close then out[#out + 1] = { close, "close" } end
	local maxmin = spec.maxmin and control(frame, spec.maxmin)
	for key, kind in pairs({ MaximizeButton = "maximize", MinimizeButton = "minimize" }) do
		local b = HB.ReadField(maxmin, key, "table")
		if b then out[#out + 1] = { b, kind } end
	end
	for _, path in ipairs(spec.tabs or {}) do
		local t = control(frame, path)
		if HB.ReadField(t, 1, "table") then
			for i = 1, #t do
				local tab = HB.ReadField(t, i, "table")
				if tab then out[#out + 1] = { tab, "tab" } end
			end
		elseif t then
			out[#out + 1] = { t, "tab" }
		end
	end
	for _, path in ipairs(spec.scrollbars or {}) do
		local track = HB.ReadField(control(frame, path), "Track", "table")
		local thumb = HB.ReadField(track, "Thumb", "table")
		if track then out[#out + 1] = { track, "track" } end
		if thumb then out[#out + 1] = { thumb, "thumb" } end
	end
	for _, pool in ipairs(spec.pools or {}) do
		for _, member in ipairs(members(frame, pool[1])) do out[#out + 1] = { member, pool[2] } end
	end
	return out
end

local function unfade(faded)
	for region, a in pairs(faded) do
		if alphaOf(region) == 0 then pcall(region.SetAlpha, region, a) end
	end
end

local function near(a, b)
	a = HB.Readable(a, "number")
	return a ~= nil and math.abs(a - b) < 0.002
end

-- a text's colour, read and set through its own kind's API (a SimpleHTML's body is its "P")
local function textColor(fs)
	local called, r, g, b
	if HB.Call(fs.GetObjectType, fs) == "SimpleHTML" then
		called, r, g, b = HB.PCall(fs.GetTextColor, fs, "P")
	else
		called, r, g, b = HB.PCall(fs.GetTextColor, fs)
	end
	if called then return r, g, b end
end
local function setTextColor(fs, c)
	if HB.Call(fs.GetObjectType, fs) == "SimpleHTML" then return pcall(fs.SetTextColor, fs, "P", c[1], c[2], c[3]) end
	return pcall(fs.SetTextColor, fs, c[1], c[2], c[3])
end

-- puts back the colour of each text that still shows ours (one the game coloured anew keeps it)
local function unlight(lit)
	for fs, t in pairs(lit) do
		local r, g, b = textColor(fs)
		if near(r, t.ours[1]) and near(g, t.ours[2]) and near(b, t.ours[3]) then setTextColor(fs, t.was) end
	end
end

local function restoreControl(c)
	unfade(c.faded)
	c.faded = {}
	if c.deco then pcall(c.deco.Hide, c.deco) end
	c.on = false
end

-- Puts back only what still shows our change: art or a title the game set anew since
-- keeps the game's new value.
local function restore(own)
	unfade(own.faded)
	own.faded = {}
	unlight(own.lit)
	own.lit = {}
	for _, c in pairs(own.controls) do
		if c.on then restoreControl(c) end
	end
	if own.deco then pcall(own.deco.Hide, own.deco) end
	local title, font = own.title, own.font
	if font then
		local ok, path, size = pcall(title.GetFont, title)
		if ok and path == font.ours and size == font[2] then pcall(title.SetFont, title, font[1], font[2], font[3]) end
	end
	own.title, own.font, own.on = nil, nil, false
end

-- fades every region of art into faded; false (and every one put back) when one refuses
local function fadeInto(faded, art)
	for region, a in pairs(art) do
		if not pcall(region.SetAlpha, region, 0) then
			unfade(faded)
			for r in pairs(faded) do faded[r] = nil end
			return false
		end
		faded[region] = a
	end
	return true
end

local function fade(own, art)
	if fadeInto(own.faded, art) then return true end
	restore(own)
	return false
end

local onShow
local POOL_TICK = 0.25   -- seconds between looks for new pool members

local function protected(f)
	return HB.Readable(HB.Call(f.IsProtected, f), "boolean") ~= false
end

-- While combat lasts, a window that says it is protected, or will not say, is not touched,
-- nor one with such a control (one its spec names or one already skinned): our decoration
-- on it or its art faded or put back then would be refused or taint its secure code.
local function locked(frame, own)
	if not InCombatLockdown() then return false end
	if protected(frame) then return true end
	for c in pairs(own.controls) do
		if protected(c) then return true end
	end
	for _, entry in ipairs(controlsOf(frame, own.spec)) do
		if protected(entry[1]) then return true end
	end
	return false
end

-- may this spec paint now: its owner's spec.allowed (a group switched off, another skin
-- addon) says no, or the window waits for the end of combat (then this asks again)
local function mayPaint(frame, own, retry)
	local allowed = own.spec.allowed
	if allowed and not allowed() then return false end
	if locked(frame, own) then
		HB.AfterCombat(frame, retry)
		return false
	end
	return true
end

-- the game's art pieces under keys, every one required: false when one is missing
-- a hidden frame of ours on parent for a window's or a control's decoration; nil when refused
local function newDeco(parent)
	local ok, deco = pcall(CreateFrame, "Frame", nil, parent)
	if ok and type(deco) == "table" and pcall(deco.Hide, deco) then return deco end
end

local function pieces(ctl, keys, art)
	for _, key in ipairs(keys) do
		local region = HB.ReadField(ctl, key, "table")
		local a = region and alphaOf(region)
		if not a then return false end
		art[region] = a
	end
	return true
end

local function optional(region, art)
	local a = type(region) == "table" and alphaOf(region)
	if a then art[region] = a end
end

local function spanArt(ctl)
	local art = {}
	return pieces(ctl, { "Begin", "Middle", "End" }, art) and art or nil
end

-- a button drawn by its state textures (normal required; pushed, highlight, disabled)
local function stateArt(ctl)
	local art = {}
	optional(HB.Call(ctl.GetNormalTexture, ctl), art)
	if not next(art) then return nil end
	for _, get in ipairs({ "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
		optional(HB.Call(ctl[get], ctl), art)
	end
	return art
end

-- the one unnamed texture in a layer of a control (a side tab's frame art), or with name the
-- one of that name its global no longer reaches (a template texture a later one of the same
-- key and name shadows), or with kind the one region of that kind ("FontString"), or with
-- beside (a global name) the one whose first anchor is that region (a bar's unnamed end
-- piece); nil when there is none or more than one, or the regions cannot be read
local function unnamedIn(ctl, layer, name, kind, beside)
	local anchor = beside and HB.ReadField(_G, beside, "table")
	if beside and not anchor then return nil end
	local regions = { HB.PCall(HB.ReadField(ctl, "GetRegions", "function"), ctl) }
	if not table.remove(regions, 1) then return nil end
	local named = {}
	for _, key in ipairs({ "Icon", "IconOverlay" }) do
		local r = HB.ReadField(ctl, key, "table")
		if r then named[r] = true end
	end
	for _, get in ipairs({ "GetNormalTexture", "GetHighlightTexture", "GetCheckedTexture" }) do
		local r = HB.Call(ctl[get], ctl)
		if type(r) == "table" then named[r] = true end
	end
	local global = name and HB.ReadField(_G, name, "table")
	if global then named[global] = true end
	-- every other region must say what it is: one that will not could be a second
	-- candidate, so nothing is chosen
	local function says(r, method)
		local ok, v = HB.PCall(HB.ReadField(r, method, "function"), r)
		if not ok or HB.secret(v) then error("unreadable") end
		return v
	end
	local function anchoredTo(r)
		local ok, _, relativeTo = HB.PCall(HB.ReadField(r, "GetPoint", "function"), r, 1)
		if not ok or HB.secret(relativeTo) then error("unreadable") end
		return relativeTo
	end
	local found
	local ok = pcall(function()
		for _, r in ipairs(regions) do
			if not HB.Readable(r, "table") then error("unreadable") end
			if not named[r] and says(r, "GetObjectType") == (kind or "Texture") and says(r, "GetName") == name
				and says(r, "GetDrawLayer") == layer and (not anchor or anchoredTo(r) == anchor) then
				if found then error("more than one") end
				found = r
			end
		end
	end)
	return ok and found or nil
end

-- Thin glyphs of our own, strokes of a line each: turn (radians), length (share of the
-- control's height), dx, dy (shares of its height from where the glyph sits); at: the
-- control's point it sits on, inset by in heights towards its centre
local GLYPHS = {
	x = { at = "CENTER", { math.pi / 4, 0.6 }, { -math.pi / 4, 0.6 } },
	plus = { at = "CENTER", { 0, 0.5 }, { math.pi / 2, 0.5 } },
	minus = { at = "CENTER", { 0, 0.5 } },
	down = { at = "RIGHT", inset = 0.55, { -math.pi / 4, 0.3, -0.1, 0 }, { math.pi / 4, 0.3, 0.1, 0 } },
}

-- blizzard: window-look
-- Per kind of control: art(ctl), the game's art to fade (nil when a required piece is
-- missing); ours: a fill (bg) and edge in these colours, hover: what turns accent under the
-- mouse (the edge or the fill), glyph: one of GLYPHS drawn on it; selected(ctl): true or
-- false as the game shows it, nil unreadable (selectedBg: a selected one's fill); span: the
-- two art pieces ours reaches from and to when both are there (else the control's own rect)
local KINDS = {
	-- a panel button (UIPanelButtonTemplate: Middle) or a red three-slice one
	-- (ThreeSliceButtonTemplate: Center): its three pieces and its highlight
	button = { bg = "footer", edge = "unknown", hover = "edge", art = function(ctl)
		local art = {}
		if not pieces(ctl, { "Left", "Right" }, art) then return nil end
		local middle = HB.ReadField(ctl, "Middle", "table") and "Middle" or "Center"
		if not pieces(ctl, { middle }, art) then return nil end
		optional(HB.Call(ctl.GetHighlightTexture, ctl), art)
		return art
	end },
	-- a close button and a window's maximize and minimize buttons: their state textures
	close = { bg = "footer", edge = "unknown", hover = "edge", glyph = "x", art = stateArt },
	maximize = { bg = "footer", edge = "unknown", hover = "edge", glyph = "plus", art = stateArt },
	minimize = { bg = "footer", edge = "unknown", hover = "edge", glyph = "minus", art = stateArt },
	-- a square icon button (SquareIconButtonTemplate, the social window's Battle.net menu
	-- button): its state textures; its icon stays
	square = { bg = "footer", edge = "unknown", hover = "edge", art = stateArt },
	-- a search box: one Background (SearchBoxNineSliceTemplate) or Left, Middle and Right
	-- (SearchBoxTemplate, whose Left reaches past the box: ours spans Left to Right then).
	-- Its magnifier, clear button and instruction text stay; lit while it has the focus
	field = { bg = "footer", edge = "unknown", hover = "edge", span = { "Left", "Right" }, art = function(ctl)
		local art = {}
		if HB.ReadField(ctl, "Background", "table") then
			return pieces(ctl, { "Background" }, art) and art or nil
		end
		return pieces(ctl, { "Left", "Middle", "Right" }, art) and art or nil
	end, selected = function(ctl)
		return HB.Readable(HB.Call(ctl.HasFocus, ctl), "boolean")
	end },
	-- a drop-down (WowStyle1DropdownTemplate, its filter variant): its field and its arrow,
	-- whose atlas the game swaps by state; its text and a filter's reset button stay above ours
	dropdown = { bg = "footer", edge = "unknown", hover = "edge", glyph = "down", art = function(ctl)
		local art = {}
		if not pieces(ctl, { "Background" }, art) then return nil end
		optional(HB.ReadField(ctl, "Arrow", "table"), art)
		return art
	end },
	-- a large side tab (LargeSideTabButtonTemplate): its frame, selected and hover art; the
	-- icon and the game's attention glow stay. Selected while the game shows SelectedTexture
	sidetab = { bg = "bg", edge = "unknown", hover = "edge", selectedBg = "footer", art = function(ctl)
		local art = {}
		if not pieces(ctl, { "Background" }, art) then return nil end
		for _, key in ipairs({ "SelectedTexture", "HighlightTexture" }) do
			optional(HB.ReadField(ctl, key, "table"), art)
		end
		return art
	end, selected = function(ctl)
		local t = HB.ReadField(ctl, "SelectedTexture", "table")
		return t and HB.Readable(HB.Call(t.IsShown, t), "boolean")
	end },
	-- a right side tab (RightSideTabTemplate): its one unnamed frame texture and its state
	-- textures; the icon stays. Selected while the game has it checked
	righttab = { bg = "bg", edge = "unknown", hover = "edge", selectedBg = "footer", art = function(ctl)
		local frameArt = unnamedIn(ctl, "BORDER")
		local art = {}
		optional(frameArt, art)
		if not next(art) then return nil end
		for _, get in ipairs({ "GetNormalTexture", "GetHighlightTexture", "GetCheckedTexture" }) do
			optional(HB.Call(ctl[get], ctl), art)
		end
		return art
	end, selected = function(ctl)
		return HB.Readable(HB.Call(ctl.GetChecked, ctl), "boolean")
	end },
	-- a panel tab (PanelTabButtonTemplate): its pieces in both states and its highlight;
	-- selected when the game hid its unselected Left (PanelTemplates_SelectTab), nil unreadable
	tab = { bg = "bg", edge = "unknown", hover = "edge", selectedBg = "footer", art = function(ctl)
		local art = {}
		if not pieces(ctl, { "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive" }, art) then return nil end
		for _, key in ipairs({ "LeftHighlight", "MiddleHighlight", "RightHighlight" }) do
			optional(HB.ReadField(ctl, key, "table"), art)
		end
		return art
	end, selected = function(ctl)
		local left = HB.ReadField(ctl, "Left", "table")
		local shown = left and HB.Readable(HB.Call(left.IsShown, left), "boolean")
		if shown == nil then return nil end
		return not shown
	end },
	-- a minimal tab (MinimalTabTemplate): its three pieces, whose atlases the game swaps when
	-- it is selected; selected as the game's own IsSelected says, nil unreadable
	minitab = { bg = "bg", edge = "unknown", hover = "edge", selectedBg = "footer", art = function(ctl)
		local art = {}
		return pieces(ctl, { "Left", "Middle", "Right" }, art) and art or nil
	end, selected = function(ctl)
		return HB.Readable(HB.Call(ctl.IsSelected, ctl), "boolean")
	end },
	-- a minimal scroll bar's track and its thumb
	track = { bg = "footer", edge = "footer", art = spanArt },
	thumb = { bg = "unknown", edge = "unknown", hover = "fill", art = spanArt },
}

-- a skinned control's colours: accent where its kind lights up while the mouse is on it,
-- and a selected tab's own fill and accent edge
local function edge(c, hot)
	local kind = KINDS[c.kind]
	c.hot = hot
	local read = kind.selected and kind.selected(c.ctl)
	if read ~= nil then c.sel = read end   -- unreadable: the last state read stands
	local sel = c.sel or false
	local b = c.deco and c.deco.hbBorder
	if b then
		local line = (hot and kind.hover == "edge" or sel) and "accent" or kind.edge
		local fill = hot and kind.hover == "fill" and "accent" or sel and kind.selectedBg or kind.bg
		for _, side in ipairs({ "top", "bottom", "left", "right" }) do b[side]:SetColorTexture(HB.Style.Color(line)) end
		b.bg:SetColorTexture(HB.Style.Color(fill))
	end
	for _, l in ipairs(c.glyph or {}) do l:SetColorTexture(HB.Style.Color(hot and "accent" or "text")) end
end

-- blizzard: window-look
-- One control in our look, all or nothing on its own: anything missing or refused leaves
-- it in the game's look (the window stays skinned).
local function paintControl(own, ctl, kind)
	local c = own.controls[ctl]
	if not c then
		c = { kind = kind, ctl = ctl, faded = {} }
		own.controls[ctl] = c
	end
	local def = KINDS[kind]
	local art = def.art(ctl)
	if not art or not WS.AnchorSafe(ctl) then return end
	c.deco = c.deco or newDeco(ctl)
	if not c.deco then return end
	local deco = c.deco
	local placed = pcall(function()
		local from = def.span and HB.ReadField(ctl, def.span[1], "table")
		local to = def.span and HB.ReadField(ctl, def.span[2], "table")
		deco:ClearAllPoints()
		if from and to then
			deco:SetPoint("TOPLEFT", from, "TOPLEFT")
			deco:SetPoint("BOTTOMRIGHT", to, "BOTTOMRIGHT")
		else
			deco:SetAllPoints(ctl)
		end
		deco:SetFrameLevel(math.max(0, (ctl:GetFrameLevel() or 1) - 1))
		HB.Style.Border(deco, def.bg, def.edge, nil, function() return WS.AnchorSafe(ctl) end)
		if (def.hover or def.selected) and not c.watching then
			-- the mouse on it and the game's selection, seen from our own frame (no hook on
			-- the control, whose scripts the game may replace): recoloured when either
			-- changes; an unreadable one keeps its last state
			deco:SetScript("OnUpdate", function()
				if not c.on or (InCombatLockdown() and protected(ctl)) then return end
				local over = def.hover and HB.Readable(HB.Call(ctl.IsMouseOver, ctl), "boolean")
				if over == nil then over = c.hot or false end
				local sel = def.selected and def.selected(ctl)
				if over ~= (c.hot or false) or (sel ~= nil and sel ~= c.sel) then edge(c, over) end
			end)
			c.watching = true
		end
		if def.glyph then
			local glyph = GLYPHS[def.glyph]
			local h = ctl:GetHeight() or 24
			local x0 = glyph.at == "RIGHT" and -(glyph.inset or 0) * h or 0
			c.lines = c.lines or {}
			for i, stroke in ipairs(glyph) do
				c.lines[i] = c.lines[i] or HB.Style.Unsnapped(deco:CreateTexture(nil, "ARTWORK"))
				c.lines[i]:SetPoint(glyph.at == "RIGHT" and "CENTER" or glyph.at, deco, glyph.at,
					x0 + (stroke[3] or 0) * h, (stroke[4] or 0) * h)
				c.lines[i]:SetRotation(stroke[1])
				c.lines[i]:SetSize(stroke[2] * h, HB.Style.Thick(deco, 2))
			end
			c.glyph = c.lines
		end
		edge(c, false)
	end)
	if not placed then
		pcall(deco.Hide, deco)
		return
	end
	if not fadeInto(c.faded, art) then
		pcall(deco.Hide, deco)
		return
	end
	if not pcall(deco.Show, deco) then
		restoreControl(c)
		return
	end
	c.on = true
end

-- the spec's art fields in order: how each entry is found, and whether a miss refuses the
-- window (art and globalart) or is passed over
local function global(_, name) return HB.ReadField(_G, name, "table") end
local function hosted(frame, at)
	local host = find(frame, at[1])
	return host and unnamedIn(host, at[2], at[3], nil, at.beside)
end
local ART_FIELDS = {
	{ "art", find, true }, { "extra", find }, { "globalart", global, true }, { "globalextra", global },
	{ "unnamed", hosted }, { "shadowed", hosted },
}

-- Reads everything again (the game may have replaced its art or made the window secret
-- since), then skins; on any refusal the window keeps the game's look.
local function paint(frame, own)
	local spec = own.spec
	if type(spec.art) ~= "table" then return false end
	-- the texts it lights, every one required and readable
	local texts = {}
	for _, kind in ipairs({ "title", "text" }) do
		for _, entry in ipairs((spec.texts or {})[kind] or {}) do
			local fs
			if type(entry) == "table" then
				local host = control(frame, entry[1])
				fs = host and unnamedIn(host, entry[2], nil, "FontString")
			else
				fs = control(frame, entry)
			end
			if not fs then return false end
			local r, g, b = textColor(fs)
			if not (HB.Readable(r, "number") and HB.Readable(g, "number") and HB.Readable(b, "number")) then return false end
			texts[#texts + 1] = { fs = fs, kind = kind, was = { r, g, b } }
		end
	end
	local art = {}
	for _, field in ipairs(ART_FIELDS) do
		for _, entry in ipairs(spec[field[1]] or {}) do
			local region = field[2](frame, entry)
			local a = region and alphaOf(region)
			if a then
				art[region] = a
			elseif field[3] then
				return false
			end
		end
	end
	if not WS.AnchorSafe(frame) then return false end
	if not own.hooked then
		if not pcall(frame.HookScript, frame, "OnShow", onShow) then return false end
		own.hooked = true
	end
	own.deco = own.deco or newDeco(frame)
	if not own.deco then return false end
	local deco = own.deco
	local placed = pcall(function()
		deco:SetAllPoints(frame)
		deco:SetFrameLevel(math.max(0, (frame:GetFrameLevel() or 1) - 1))
		local fill, line = "bg", "border"
		if spec.bare then fill, line = "none", "none" end
		HB.Style.Border(deco, fill, line, nil, function() return WS.AnchorSafe(frame) end)
		if spec.pools and not own.watching then
			-- a pool member the game acquires while the window stays open: painted on the
			-- next tick, the members already ours left as they are
			local wait = 0
			deco:SetScript("OnUpdate", function(_, elapsed)
				wait = wait - (elapsed or 0)
				if wait > 0 then return end
				wait = POOL_TICK
				if not own.on or locked(frame, own) then return end
				for _, pool in ipairs(own.spec.pools or {}) do
					for _, member in ipairs(members(frame, pool[1])) do
						local c = own.controls[member]
						if not (c and c.on) then paintControl(own, member, pool[2]) end
					end
				end
			end)
			own.watching = true
		end
	end)
	if not placed then
		pcall(deco.Hide, deco)
		return false
	end
	if not fade(own, art) then return false end
	if not pcall(deco.Show, deco) then
		restore(own)
		return false
	end
	-- the texts that sat on the game's parchment, in the light colours of the game's dark
	-- material
	if #texts > 0 then
		local text, title = GetMaterialTextColors("Stone")
		for _, t in ipairs(texts) do
			local c = t.kind == "title" and title or text
			if not setTextColor(t.fs, c) then
				restore(own)
				return false
			end
			own.lit[t.fs] = { was = t.was, ours = c }
		end
	end
	own.on = true
	-- the title: optional, left in the game's font when anything refuses
	local title = spec.title and control(frame, spec.title)
	if title and type(title.GetFont) == "function" then
		local ok, path, size, flags = pcall(title.GetFont, title)
		size = ok and HB.Readable(size, "number")
		local ours = HB.Style.Font("bold")
		if size and not HB.secret(path) and not HB.secret(flags) then
			local called, done = pcall(title.SetFont, title, ours, size, flags)
			if called and done then own.title, own.font = title, { path, size, flags, ours = ours } end
		end
	end
	for _, entry in ipairs(controlsOf(frame, spec)) do paintControl(own, entry[1], entry[2]) end
	return true
end

-- a show after the game painted its art again: put ours back from scratch
function onShow(frame)
	local own = skins[frame]
	if own and own.on and mayPaint(frame, own, function() onShow(frame) end) then
		restore(own)
		paint(frame, own)
	end
end

-- spec.art: the game's art to fade, every one required (dotted keys: "Inset.Bg")
-- spec.extra: art faded when it is there; spec.globalart and spec.globalextra: the same two
-- for art that has only a global name (never a fallback for a key path); spec.unnamed:
-- { { path, layer } } the one unnamed texture in that layer of the frame at path, faded when
-- there is exactly one (with beside = a global name: the one anchored to that region);
-- spec.shadowed: { { path, layer, name } } the same for the one texture
-- of that name its global no longer reaches ("" is the window itself)
-- spec.texts: { title = { entries }, text = { entries } } font strings (a SimpleHTML: its
-- body) that sat on the game's parchment, in the game's light "Stone" title and text colours,
-- every one required; their own colours put back with the window; an entry is a path, or
-- { path, layer } for the one unnamed font string in that layer of the frame at path
-- spec.changed: called once the window's look has changed, an Apply or Remove held for the
-- end of combat included
-- spec.bare: our decoration without fill or edge (the window fills a frame that has ours)
-- spec.title: the title font string (a key path, else a global name), in our font when
-- there and readable
-- spec.buttons: the window's panel buttons (UIPanelButtonTemplate or a red three-slice
-- one), each a key path from the window or a global frame name; spec.dropdowns,
-- spec.sidetabs (LargeSideTabButtonTemplate), spec.righttabs (RightSideTabTemplate),
-- spec.searchboxes and spec.squares (square icon buttons) the same; spec.close: its close button (UIPanelCloseButton); spec.maxmin: its
-- MaximizeMinimizeButtonFrame; spec.tabs: panel tabs, one or a list of them; spec.minitabs:
-- minimal tabs (MinimalTabTemplate);
-- spec.scrollbars: minimal scroll bars; spec.pools: { { path, kind } } frame pools whose
-- active members are controls of that kind, the ones acquired while the window shows
-- painted within POOL_TICK.
-- Each control is skinned or left whole on its own, and put back with the window.
-- spec.allowed: asked before anything is painted, now, on a repaint or after combat;
-- false leaves the window as it is
-- Returns true when the window is in our look. Again on a skinned window: everything
-- read and painted again (new colours after a style change). A protected window in combat
-- is skinned when combat ends (false until then).
function WS.Apply(frame, spec)
	if type(frame) ~= "table" then return false end
	local own = skins[frame]
	if not own then
		own = { faded = {}, controls = {}, lit = {} }
		skins[frame] = own
	end
	own.spec = spec
	if not mayPaint(frame, own, function() WS.Apply(frame, spec) end) then return false end
	HB.CancelAfterCombat(frame)   -- an older queued Apply or Remove of this window is stale now
	if own.on then restore(own) end
	local painted = paint(frame, own)
	if spec.changed then spec.changed() end
	return painted
end

-- Puts a skinned window back in the game's look (its art and title font back, our
-- decoration hidden); a show then paints nothing until the next Apply. A protected window
-- in combat is put back when combat ends; the latest Apply or Remove of a window wins.
function WS.Remove(frame)
	local own = type(frame) == "table" and skins[frame]
	if not own then return end
	if locked(frame, own) then
		HB.AfterCombat(frame, function() WS.Remove(frame) end)
		return
	end
	HB.CancelAfterCombat(frame)
	if own.on then restore(own) end
	if own.spec.changed then own.spec.changed() end
end

-- the window is in our look now
function WS.Skinned(frame)
	local own = type(frame) == "table" and skins[frame]
	return own ~= nil and own ~= false and own.on == true
end
