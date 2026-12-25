-- The style kit: one place for HaploBox's fonts, colours, borders and pixel sizes.
-- Frames ask the kit instead of hard-coding a look, so a change here (or the
-- player's font and accent choice) restyles every HaploBox frame.
--
-- Fonts: HaploBox's own font objects (HaploBoxGameFontHighlight and so on) copy the
-- game's GameFont* objects and only swap the typeface, so sizes and colours stay as
-- the game sets them. Never call SetFont on a game font object: other UI uses them.
-- Settings: styleFont (a key of S.FONTS, or "game"), styleAccent ("teal" or "class").
local HB = HaploBox

local S = {}
HB.Style = S

S.INSET = 8   -- between a window's edge and what it holds

local FONT_DIR = "Interface\\AddOns\\HaploBox\\Media\\Fonts\\"
S.FONTS = {
	fira = { normal = FONT_DIR .. "FiraSans-Medium.ttf", bold = FONT_DIR .. "FiraSans-Bold.ttf" },
	-- Arial's letter widths at full width (the game ships only Arial Narrow)
	liberation = { normal = FONT_DIR .. "LiberationSans-Regular.ttf", bold = FONT_DIR .. "LiberationSans-Bold.ttf" },
	-- made for low vision: letters that are hard to mix up
	atkinson = { normal = FONT_DIR .. "AtkinsonHyperlegible-Regular.ttf", bold = FONT_DIR .. "AtkinsonHyperlegible-Bold.ttf" },
	-- the game's own Latin fonts, in every client ("game" is its standard one)
	arialn = { normal = "Fonts\\ARIALN.TTF" },
	morpheus = { normal = "Fonts\\MORPHEUS.TTF" },
	skurri = { normal = "Fonts\\SKURRI.TTF" },
}
local TEAL = { 0.047, 0.824, 0.616 }  -- #0CD29D

-- Colour tokens. The team frame's status colours live here too, so every frame
-- reads one table.
S.COLORS = {
	bg       = { 0.06, 0.063, 0.071, 0.99 },  -- window and tooltip background
	bgSolid  = { 0.06, 0.063, 0.071, 1.00 },  -- bg for a page over the game's own content, which must not show through
	none     = { 0.00, 0.00, 0.00, 0.00 },  -- no fill (a border without a background)
	border   = { 0.00, 0.00, 0.00, 1.00 },  -- one-pixel frame edge
	text     = { 1.00, 1.00, 1.00 },
	textDim  = { 0.63, 0.65, 0.69 },
	control  = { 0.125, 0.137, 0.161, 1 },
	hover    = { 0.165, 0.18, 0.208, 1 },
	divider  = { 0.19, 0.20, 0.23, 1 },
	wash     = { 1.00, 1.00, 1.00, 0.20 },  -- over an icon: the mouse is on it
	press    = { 0.00, 0.00, 0.00, 0.40 },  -- over an icon: held down
	rowBg    = { 0.14, 0.15, 0.18, 0.95 },
	health   = { 0.98, 0.55, 0.13 },
	healthBg = { 0.30, 0.17, 0.08, 0.90 },
	power    = { 0.30, 0.55, 0.95 },
	powerBg  = { 0.12, 0.14, 0.20, 0.90 },
	ok       = { 0.17, 0.33, 0.20, 0.95 },  -- following the leader
	chain    = { 0.10, 0.30, 0.33, 0.95 },  -- following the healer or another toon (teal)
	lead     = { 0.36, 0.30, 0.10, 0.95 },
	paused   = { 0.55, 0.38, 0.08, 0.95 },
	broken   = { 0.55, 0.16, 0.14, 0.95 },
	unknown  = { 0.25, 0.25, 0.28, 0.95 },
	pet      = { 0.45, 0.70, 0.35 },
	aggro    = { 1.00, 0.18, 0.12 },
	xp       = { 0.49, 0.31, 0.68 },
	rested   = { 0.24, 0.39, 0.62 },
	xpBg     = { 0.16, 0.12, 0.22, 0.90 },
	footer   = { 0.10, 0.11, 0.13, 0.95 },
	gold     = { 1.00, 0.82, 0.30 },
	good     = { 0.30, 0.90, 0.30 },  -- text: done, available, on course
	info     = { 0.50, 0.80, 1.00 },  -- text: a heading or a place of the guide
	warn     = { 1.00, 0.60, 0.20 },  -- text: something is needed first
	bad      = { 1.00, 0.30, 0.25 },  -- text: wrong way
}

-- text in the class colour of a class file name, or the text as it is when the colour
-- is not known
function S.ClassText(classFile, text)
	local r, g, b = S.ClassColor(classFile)
	if not r then return text end
	return S.ColorText(r, g, b, text)
end

-- text wrapped in a colour code (r, g, b from 0 to 1)
function S.ColorText(r, g, b, text)
	return string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, text)
end

-- text in the dim grey of ordinary text: a placeholder, a unit, a side note
function S.DimText(text)
	local c = S.COLORS.textDim
	return S.ColorText(c[1], c[2], c[3], text)
end

-- the class colour of a class file name ("MAGE"), or nil: the game's own colour,
-- then a class-colour addon's table, then the built-in one
function S.ClassColor(classFile)
	if HB.secret(classFile) or classFile == nil then return nil end
	local game = HB.Call(C_ClassColor and C_ClassColor.GetClassColor, classFile)
	if game then return game.r, game.g, game.b end
	-- each table on its own: a class-colour addon may list only some classes
	local c = (CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[classFile])
		or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile])
	if c then return c.r, c.g, c.b end
end

-- the accent: teal, or this character's class colour when the player picked that
local function accent()
	if HB.db and HB.db.styleAccent == "class" then
		local r, g, b = S.ClassColor(HB.MyClass())
		if r then return r, g, b end
	end
	return TEAL[1], TEAL[2], TEAL[3]
end

-- r, g, b, a of a colour token; "accent" follows the player's choice
function S.Color(token)
	if token == "accent" then
		local r, g, b = accent()
		return r, g, b, 1
	end
	local c = S.COLORS[token] or S.COLORS.text
	return c[1], c[2], c[3], c[4] or 1
end

-- the font file for kind "normal" or "bold"; nil means the game's own font
function S.Font(kind)
	local set = S.FONTS[HB.db and HB.db.styleFont or "fira"]
	return set and (set[kind or "normal"] or set.normal) or nil
end

-- frame -> its scale relative to UIParent's when last read
local known = setmetatable({}, { __mode = "k" })

-- the size of one screen pixel in frame's coordinates (UIParent when nil). A frame whose
-- scale the game hides (in combat) is taken at its scale relative to UIParent when last read.
function S.Pixel(frame)
	local _, h = GetPhysicalScreenSize()
	local target = frame or UIParent
	local scale = HB.Read("number", target.GetEffectiveScale, target)
	local base = HB.Read("number", UIParent.GetEffectiveScale, UIParent)
	if frame and base and base > 0 then
		if scale and scale > 0 then known[frame] = scale / base
		elseif known[frame] then scale = base * known[frame] end
	end
	if not h or h <= 0 or not scale or scale <= 0 then return 1 end
	return 768 / h / scale
end

-- Whole screen pixels for n pixels as drawn on a 1440-line screen, at least one: a thick
-- line or shadow keeps its share of a small window instead of filling it. Borders and
-- shadows are sized again when the window or the UI scale changes (below).
local REF_LINES = 1440
local function lines(n)
	local _, h = GetPhysicalScreenSize()
	if type(h) ~= "number" or h <= 0 then return n end
	return math.max(1, math.floor(n * h / REF_LINES + 0.5))
end
HB.Test.StyleLines = lines

-- A texture drawn where it is, not moved to whole pixels: thin lines that start between
-- pixels, and pictures that move a fraction of a pixel a frame. Returns the texture.
function S.Unsnapped(t)
	if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
	if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
	return t
end

-- The width of a line of n pixels (as on a 1440-line screen, lines) in frame's units:
-- it shrinks with the UI scale like the rest of the frame, but never below one screen
-- pixel. Second value: the line's strength (alpha), below 1 where that one pixel is wider
-- than the line should be (a small window), so the line looks thinner instead of thicker.
function S.Thick(frame, n)
	local _, h = GetPhysicalScreenSize()
	if type(h) ~= "number" or h <= 0 then return n, 1 end
	local scaled, px = 768 / h * lines(n), S.Pixel(frame)
	if px <= scaled then return scaled, 1 end
	return px, math.min(1, n * 768 / REF_LINES / px)
end

-- frames whose border or shadow is sized again when the screen's pixels change
local bordered = setmetatable({}, { __mode = "k" })
local shadowed = setmetatable({}, { __mode = "k" })

-- Whether addon code may not touch o now: the client forbids some objects (seen on the
-- children of the aura buttons it makes), and every call on one but IsForbidden raises an
-- error. A secret answer or a failing call counts as forbidden.
local function forbidden(o)
	if o.IsForbidden == nil then return false end
	local ok, v = HB.PCall(o.IsForbidden, o)
	return not ok or HB.secret(v) or v == true
end

-- frame, or one of the regions in the table (its other values are skipped), is forbidden
local function anyForbidden(frame, regions)
	if forbidden(frame) then return true end
	for _, r in pairs(regions) do
		if type(r) == "table" and forbidden(r) then return true end
	end
	return false
end

-- lays a frame's shadow rings for the pixels now: as many as lines asks (made when
-- needed, the others hidden), together S.Thick wide, fading out
local function layShadow(frame)
	local rings, n = frame.hbShadow, lines(frame.hbShadowSize)
	for _, ring in ipairs(rings) do
		if anyForbidden(frame, ring) then return end
	end
	local spread, strength = S.Thick(frame, frame.hbShadowSize)
	local px = spread / n
	for i = 1, n do
		local ring = rings[i]
		if not ring then
			ring = {}
			for _, side in ipairs({ "top", "bottom", "left", "right" }) do
				ring[side] = S.Unsnapped(frame:CreateTexture(nil, "BACKGROUND", nil, -8))
			end
			rings[i] = ring
		end
		local o = i * px
		for _, t in pairs(ring) do t:ClearAllPoints() t:SetColorTexture(0, 0, 0, 0.55 * strength * (1 - (i - 1) / n)) end
		ring.top:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", -o, o - px)
		ring.top:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", o, o - px)
		ring.top:SetHeight(px)
		ring.bottom:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", -o, -o + px)
		ring.bottom:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", o, -o + px)
		ring.bottom:SetHeight(px)
		ring.left:SetPoint("TOPRIGHT", frame, "TOPLEFT", -o + px, o - px)
		ring.left:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", -o + px, -o + px)
		ring.left:SetWidth(px)
		ring.right:SetPoint("TOPLEFT", frame, "TOPRIGHT", o - px, o - px)
		ring.right:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", o - px, -o + px)
		ring.right:SetWidth(px)
	end
	for i, ring in ipairs(rings) do
		for _, t in pairs(ring) do t:SetShown(frame.hbShadowOn and i <= n) end
	end
end

-- A soft dark shadow round a frame, size pixels wide (as on a 1440-line screen, S.Thick),
-- in rings fading out. on = false hides it (the rings stay made, for a later on).
function S.Shadow(frame, size, on)
	if not frame.hbShadow then
		frame.hbShadow, frame.hbShadowSize = {}, size
		shadowed[frame] = true
	end
	frame.hbShadowOn = on ~= false
	layShadow(frame)
	return frame.hbShadow
end

-- A dark shadow under a text, or none (on = false)
function S.TextShadow(fs, on)
	if not fs.SetShadowOffset then return end
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, on == false and 0 or 1)
end

-- ---------------------------------------------------------------- fonts
local function setFace(target, path, size, flags, fallbackPath)
	if path and target:SetFont(path, size, flags or "") then return end
	target:SetFont(fallbackPath or STANDARD_TEXT_FONT, size, flags or "")
end

-- HaploBox's copies of the game font objects; CreateFontString(nil, layer, name)
-- takes these names
local TEMPLATES = { "GameFontHighlight", "GameFontHighlightSmall", "GameFontNormal", "GameFontNormalSmall",
	"GameFontNormalLarge", "GameFontDisableSmall" }
local objects = {}
local titles = setmetatable({}, { __mode = "k" })

function S.Title(parent, size)
	local fs = parent:CreateFontString(nil, "OVERLAY", "HaploBoxGameFontNormal" .. (size or ""))
	fs:SetTextColor(S.Color("accent"))
	titles[fs] = true
	return fs
end
-- blizzard: game-font-objects
for _, name in ipairs(TEMPLATES) do
	local o = CreateFont("HaploBox" .. name)
	if _G[name] then o:CopyFontObject(_G[name]) end
	objects[name] = o
end

-- HaploBox's copy of a game font object, by the game's name ("GameFontNormal")
function S.FontObject(name) return objects[name] end

-- font strings that set their own size (S.SetFont); weak, so frames can go away
local tracked = setmetatable({}, { __mode = "k" })

function S.SetFont(fs, size, flags, kind)
	tracked[fs] = { size, flags, kind }
	setFace(fs, S.Font(kind), size, flags)
end

-- a text on parent (white unless a colour token or { r, g, b } is given): outlined, to read
-- on the game world, the map, a bar or an icon; plain = true for a text on a HaploBox
-- background
function S.Text(parent, size, colour, plain)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	S.SetFont(fs, size, not plain and "OUTLINE" or nil)
	colour = type(colour) == "string" and S.COLORS[colour] or colour or { 1, 1, 1 }
	fs:SetTextColor(colour[1], colour[2], colour[3])
	return fs
end

-- Back to a shared font object. The game keeps a size set with SetFont over a
-- SetFontObject to the object the string already has, so the object's font is copied
-- onto the string too, and S.Apply copies it again after a style change.
-- blizzard: game-font-objects
function S.UseFontObject(fs, name)
	local o = _G[name]
	if o then fs:SetFont(o:GetFont()) end
	fs:SetFontObject(name)
	tracked[fs] = o and { object = name } or nil
end

-- Re-applies the player's choice to the font objects and every tracked string.
-- Runs once the settings are loaded and after a style setting changes.
-- blizzard: game-font-objects
function S.Apply()
	for fs in pairs(titles) do
		if not forbidden(fs) then fs:SetTextColor(S.Color("accent")) end
	end
	for name, o in pairs(objects) do
		local base = _G[name]
		local basePath, size, flags
		if base then basePath, size, flags = base:GetFont() end  -- all three values
		size = size or 12
		setFace(o, S.Font(name:find("Large") and "bold" or "normal") or basePath, size, flags, basePath)
	end
	for fs, t in pairs(tracked) do
		local o = t.object and _G[t.object]
		if not forbidden(fs) then
			if o then fs:SetFont(o:GetFont())
			elseif not t.object then setFace(fs, S.Font(t[3]), t[1], t[2]) end
		end
	end
end

-- ---------------------------------------------------------------- borders
-- the edges of a border for the pixels now
local function sizeBorder(frame)
	local b = frame.hbBorder
	if anyForbidden(frame, b) then return end
	local px = S.Pixel(frame)
	if b.thick or b.strength then
		local strength = 1
		if b.thick then px, strength = S.Thick(frame, b.thick) end
		for _, side in ipairs({ "top", "bottom", "left", "right" }) do b[side]:SetAlpha(strength) end
		b.strength = b.thick and strength or nil
	end
	b.top:ClearAllPoints() b.top:SetPoint("TOPLEFT") b.top:SetPoint("TOPRIGHT") b.top:SetHeight(px)
	b.bottom:ClearAllPoints() b.bottom:SetPoint("BOTTOMLEFT") b.bottom:SetPoint("BOTTOMRIGHT") b.bottom:SetHeight(px)
	b.left:ClearAllPoints() b.left:SetPoint("TOPLEFT") b.left:SetPoint("BOTTOMLEFT") b.left:SetWidth(px)
	b.right:ClearAllPoints() b.right:SetPoint("TOPRIGHT") b.right:SetPoint("BOTTOMRIGHT") b.right:SetWidth(px)
end

-- A flat background and a one-pixel edge, drawn with the frame's own textures.
-- thick: the line width as on a 1440-line screen (S.Thick); none: one screen pixel at any size.
-- guard (optional): asked before the edge is sized again for new pixels; false skips it
-- (a decoration on a game frame that may not be safe to read then).
function S.Border(frame, bgToken, borderToken, thick, guard)
	local b = frame.hbBorder
	if not b then
		b = { bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8) }
		b.bg:SetAllPoints()
		for _, side in ipairs({ "top", "bottom", "left", "right" }) do
			-- a one-pixel line on a frame that does not start on a whole pixel would be
			-- snapped away on some sides; drawn unsnapped it always shows
			b[side] = S.Unsnapped(frame:CreateTexture(nil, "BORDER", nil, 7))
		end
		frame.hbBorder = b
	end
	b.bgToken, b.borderToken, b.thick = bgToken or "bg", borderToken or "border", thick
	bordered[frame] = guard or true
	sizeBorder(frame)
	b.bg:SetColorTexture(S.Color(b.bgToken))
	for _, side in ipairs({ "top", "bottom", "left", "right" }) do b[side]:SetColorTexture(S.Color(b.borderToken)) end
	return b
end

-- Match a border's thickness on resize, defaulting to one screen pixel.
local insets = setmetatable({}, { __mode = "k" })
local function inset(region, frame, thick)
	if forbidden(region) or forbidden(frame) then return end
	local px = thick and S.Thick(frame, thick) or S.Pixel(frame)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", frame, "TOPLEFT", px, -px)
	region:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -px, px)
end
function S.Inset(region, frame, thick)
	insets[region] = { frame = frame, thick = thick }
	inset(region, frame, thick)
end

-- ---------------------------------------------------------------- new pixels
-- The window size or the UI scale changed (the client applies the UI scale after the
-- frames are made at login, and a window can be resized without a /reload): every
-- border, shadow and inset is sized again, then the parts that lay out by them hear
-- PixelsChanged. Borders, shadows and insets are textures, never protected, so they
-- follow at once, in combat too. PixelsChanged waits for the end of combat, since its
-- listeners move frames inside secure unit frames; the whole pass then runs again.

-- In combat a forbidden frame, and one whose scale is hidden and was never read, waits for
-- the pass after combat. A frame with a secret aspect is sized at once: its border's
-- textures are not secret, and a refusal leaves it for that pass.
local function touchable(frame)
	if forbidden(frame) then return false end
	if known[frame] then return true end
	local scale = HB.Read("number", frame.GetEffectiveScale, frame)
	return scale ~= nil and scale > 0
end

local function borderAgain(frame, guard)
	if guard == true or guard() then sizeBorder(frame) end
end

local function repixel()
	local fight = InCombatLockdown()
	local function again(fn, frame, ...)
		if not fight then fn(frame, ...) elseif touchable(frame) then pcall(fn, frame, ...) end
	end
	for frame, guard in pairs(bordered) do again(borderAgain, frame, guard) end
	for frame in pairs(shadowed) do again(layShadow, frame) end
	for region, spec in pairs(insets) do
		if not fight or touchable(spec.frame) then again(inset, region, spec.frame, spec.thick) end
	end
	if fight then HB.AfterCombat("stylePixels", repixel) return end
	HB.Notify("PixelsChanged")
end
local pixelWatch = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do pixelWatch:RegisterEvent(e) end
pixelWatch:SetScript("OnEvent", repixel)
