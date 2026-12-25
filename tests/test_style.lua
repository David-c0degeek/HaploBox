-- The style kit (Style.lua): colour tokens, the accent, fonts with fallbacks, pixel
-- size and borders. The game's own font objects are never changed.

local S
local FIRA = "Interface\\AddOns\\HaploBox\\Media\\Fonts\\FiraSans-Medium.ttf"
local FIRA_BOLD = "Interface\\AddOns\\HaploBox\\Media\\Fonts\\FiraSans-Bold.ttf"


test("colour tokens, unknown tokens and the teal accent", function()
	login({}, standardTeam("Haplo"))
	S = HB.Style
	local r, _, _, a = S.Color("health")
	eq(r, 0.98, "health red") eq(a, 1, "alpha defaults to 1")
	local g, b
	r, g, b = S.Color("no such token")
	eq(r + g + b, 3, "unknown token falls back to white text")
	r, g, b = S.Color("accent")
	near(r, 0.047, "teal r") near(g, 0.824, "teal g") near(b, 0.616, "teal b")
end)

test("class accent: this character's class colour, teal when the class is unknown or secret", function()
	login({ styleAccent = "class" }, standardTeam("Haplo"))
	S = HB.Style
	local r, _, b = S.Color("accent")
	near(r, 0.25, "mage r") near(b, 0.92, "mage b")
	W.secrets = { MAGE = true }
	r = S.Color("accent")
	near(r, 0.047, "secret class: teal")
	W.secrets = nil
	local saved = RAID_CLASS_COLORS
	RAID_CLASS_COLORS = nil
	r = S.Color("accent")
	near(r, 0.047, "no class colours: teal")
	RAID_CLASS_COLORS = saved
end)

test("HaploBox fonts use Fira Sans, keep the game's sizes and never change the game's font objects", function()
	login({}, standardTeam("Haplo"))
	local path, size = HaploBoxGameFontHighlight:GetFont()
	eq(path, FIRA, "normal text in Fira Sans Medium")
	eq(size, 12, "size copied from GameFontHighlight")
	local p, sz = HaploBoxGameFontNormalLarge:GetFont()
	eq(p, FIRA_BOLD, "large headings in Fira Sans Bold")
	eq(sz, 16, "large size kept")
	local _, small, flags = HaploBoxGameFontDisableSmall:GetFont()
	eq(small, 10, "small size kept") eq(flags, "OUTLINE", "flags kept")
	eq((GameFontHighlight:GetFont()), STANDARD_TEXT_FONT, "the game's object is untouched")
	eq(W.gameFontChanged, nil, "no SetFont on any game font object")
end)

test("the game font choice and a font file the client cannot load both fall back to the game's font", function()
	login({ styleFont = "game" }, standardTeam("Haplo"))
	eq((HaploBoxGameFontHighlight:GetFont()), STANDARD_TEXT_FONT, "game font chosen")
	local _, sz, flags = HaploBoxGameFontDisableSmall:GetFont()
	eq(sz, 10, "game font: size kept") eq(flags, "OUTLINE", "game font: flags kept")
	HB.SetOption("styleFont", "fira")
	eq((HaploBoxGameFontHighlight:GetFont()), FIRA, "switching applies at once")
	W.badFonts = { [FIRA] = true }
	HB.Style.Apply()
	eq((HaploBoxGameFontHighlight:GetFont()), STANDARD_TEXT_FONT, "unloadable file: game font")
	W.badFonts = nil
end)

test("a string with its own size follows a font change and keeps its size and outline", function()
	login({}, standardTeam("Haplo"))
	local fs = UIParent:CreateFontString()
	HB.Style.SetFont(fs, 8, "OUTLINE")
	eq(fs.font, FIRA, "kit font") eq(fs.fontSize, 8, "size") eq(fs.fontFlags, "OUTLINE", "flags")
	HB.SetOption("styleFont", "game")
	eq(fs.font, STANDARD_TEXT_FONT, "followed the change")
	eq(fs.fontSize, 8, "same size")
end)

test("a style change tells the modules and refuses unknown values", function()
	local seen = 0
	HB.NewModule("probe", { home = "advanced", OnEnable = function(m) m:RegisterCallback("StyleChanged", function() seen = seen + 1 end) end })
	login({}, standardTeam("Haplo"))
	eq(HB.SetOption("styleAccent", "class"), "class", "class accepted")
	eq(seen, 1, "StyleChanged once")
	eq(HB.SetOption("styleAccent", "pink"), nil, "unknown accent refused")
	eq(HB.SetOption("styleFont", "comic"), nil, "unknown font refused")
	eq(seen, 1, "refused values change nothing")
end)

test("one screen pixel and a one-pixel border", function()
	login({}, standardTeam("Haplo"))
	W.screenH = 1440
	near(HB.Style.Pixel(), 768 / 1440, "pixel at scale 1")
	local f = CreateFrame("Frame", nil, UIParent)
	local b = HB.Style.Border(f)
	near(b.top.height, 768 / 1440, "top edge one pixel high")
	near(b.left.width, 768 / 1440, "left edge one pixel wide")
	eq(HB.Style.Border(f), b, "made once, reused")
	W.screenH = 2160
	local g = CreateFrame("Frame", nil, UIParent)
	near(HB.Style.Border(g).top.height, 768 / 2160, "a 4K screen: still one pixel")
	eq(HB.Test.StyleLines(2), 3, "a thick line keeps its share: 3 pixels for 2 on 1440 lines")
	W.screenH = 348
	eq(HB.Test.StyleLines(2), 1, "a small window: never less than one")
	W.screenH = nil
end)

test("a thick border drawn fainter on a small window is solid again as a plain border", function()
	login({}, standardTeam("Haplo"))
	W.screenH = 348
	local f = CreateFrame("Frame", nil, UIParent)
	f.scale = 0.65
	HB.Style.Border(f, nil, nil, 2)
	eq(f.hbBorder.top.alpha < 1, true, "fainter")
	HB.Style.Border(f)
	eq(f.hbBorder.top.alpha, 1, "solid")
	W.screenH = nil
end)

test("in combat borders, shadows and insets follow a window size change at once, a hidden scale as last read; a frame never read, and PixelsChanged, wait for the end of combat", function()
	login({}, standardTeam("Haplo"))
	W.screenH = 1440
	local plain, aspect, scaled = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
	local unread = CreateFrame("Frame", nil, UIParent)
	aspect.HasAnySecretAspect = function() return true end
	scaled.scale = 0.77
	for _, f in ipairs({ plain, aspect, scaled }) do HB.Style.Border(f) end
	HB.Style.Shadow(plain, 4)
	local icon = plain:CreateTexture()
	HB.Style.Inset(icon, plain)
	local heard = 0
	HB.GetModule("unitframes"):RegisterCallback("PixelsChanged", function() heard = heard + 1 end)
	W.secrets = { [0.77] = true, [0.66] = true }
	unread.scale = 0.66
	HB.Style.Border(unread)
	W.screenH = 720
	W.combat = true
	UIParent.scale = 0.5
	scaled.scale = 0.385   -- its effective scale follows UIParent's
	W.secrets = { [0.385] = true, [0.66] = true }
	fire("DISPLAY_SIZE_CHANGED")
	near(plain.hbBorder.top.height, 768 / 720, "a plain border at once")
	near(plain.hbShadow[1].top.height, 768 / 720, "its shadow at once")
	near(icon.point[5], 768 / 720, "its inset at once")
	near(aspect.hbBorder.top.height, 768 / 720, "a frame with a secret aspect at once")
	near(scaled.hbBorder.top.height, 768 / 720 / 0.385, "a secret scale: its share of UIParent's as last read")
	local before = unread.hbBorder.top.height
	near(before, 1, "a scale never read: a plain unit until it can be read")
	eq(heard, 0, "PixelsChanged waits")
	W.secrets = {}
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	near(scaled.hbBorder.top.height, 768 / 720 / 0.385, "after combat: the same, read again")
	UIParent.scale = nil
	near(unread.hbBorder.top.height, 768 / 720 / 0.66, "after combat: the one never read sized at its scale")
	eq(heard, 1, "PixelsChanged once after combat")
	W.screenH = nil
end)

-- An object the client forbids to addon code: every setter named raises while it is forbidden.
local function forbid(o, ...)
	o.forbidden = true
	o.IsForbidden = function(self) return self.forbidden end
	for _, method in ipairs({ ... }) do
		local was = o[method]
		o[method] = function(self, ...)
			if self.forbidden then error("forbidden object") end
			return was(self, ...)
		end
	end
	return o
end
local TEXTURE = { "ClearAllPoints", "SetPoint", "SetHeight", "SetWidth", "SetAlpha", "SetShown", "SetColorTexture" }

test("a forbidden object is left alone by a pixel change and a style change, and follows once the client allows it again", function()
	login({}, standardTeam("Haplo"))
	W.screenH = 1440
	local function frame() return CreateFrame("Frame", nil, UIParent) end
	local whole, edge, shade, ring, holder, host = frame(), frame(), frame(), frame(), frame(), frame()
	for _, f in ipairs({ whole, edge, shade, ring }) do HB.Style.Border(f) end
	HB.Style.Shadow(shade, 4)
	HB.Style.Shadow(ring, 4)
	local inRegion, inFrame = holder:CreateTexture(), host:CreateTexture()
	HB.Style.Inset(inRegion, holder)
	HB.Style.Inset(inFrame, host)
	local text = HB.Style.Text(holder, 12)
	local title = HB.Style.Title(holder)
	-- the frame itself; one edge of an allowed frame; one shadow texture of an allowed frame;
	-- a frame with a shadow; an inset region; an inset's frame; a text and a title
	forbid(whole)
	for _, side in ipairs({ "top", "bottom", "left", "right" }) do forbid(whole.hbBorder[side], unpack(TEXTURE)) end
	forbid(edge.hbBorder.left, unpack(TEXTURE))
	forbid(shade.hbShadow[#shade.hbShadow].right, unpack(TEXTURE))
	forbid(ring)
	for _, r in ipairs(ring.hbShadow) do for _, t in pairs(r) do forbid(t, unpack(TEXTURE)) end end
	forbid(inRegion, unpack(TEXTURE))
	forbid(host)   -- its inset region stays allowed: the frame it is laid in is not
	forbid(text, "SetFont")
	forbid(title, "SetTextColor")
	local was = 768 / 1440
	W.screenH = 720
	fire("DISPLAY_SIZE_CHANGED")
	HB.Style.Apply()
	near(whole.hbBorder.top.height, was, "a forbidden frame: its border left")
	near(edge.hbBorder.top.height, was, "one forbidden edge: no edge of that border written")
	near(shade.hbShadow[1].top.height, was, "one forbidden shadow texture: no ring written")
	near(inRegion.point[5], was, "a forbidden inset region left")
	near(inFrame.point[5], was, "an inset in a forbidden frame left")
	-- an answer that is secret, or a failing call, counts as forbidden
	local secret, failing = frame(), frame()
	HB.Style.Border(secret)
	HB.Style.Border(failing)
	W.secrets = { hidden = true }
	secret.IsForbidden = function() return "hidden" end
	failing.IsForbidden = function() error("no") end
	W.screenH = 1440
	fire("DISPLAY_SIZE_CHANGED")
	near(secret.hbBorder.top.height, 768 / 720, "a secret answer: left")
	near(failing.hbBorder.top.height, 768 / 720, "a failing answer: left")
	W.secrets = {}
	-- allowed again: the next pass sizes them
	for _, o in ipairs({ whole, edge.hbBorder.left, shade.hbShadow[#shade.hbShadow].right, inRegion, host, inFrame, text, title }) do o.forbidden = false end
	for _, side in ipairs({ "top", "bottom", "left", "right" }) do whole.hbBorder[side].forbidden = false end
	W.screenH = 720
	fire("UI_SCALE_CHANGED")
	HB.Style.Apply()
	near(whole.hbBorder.top.height, 768 / 720, "allowed again: the border follows")
	near(edge.hbBorder.top.height, 768 / 720, "the border with the one edge too")
	near(shade.hbShadow[1].top.height, 768 / 720, "the shadow too")
	near(inRegion.point[5], 768 / 720, "the inset too")
	near(inFrame.point[5], 768 / 720, "and the inset in the frame")
	W.screenH = nil
end)

test("a window size change sizes every border and inset again; a guarded border is skipped while its guard says no", function()
	login({}, standardTeam("Haplo"))
	W.screenH = 1440
	local plain, skinned = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
	local safe = false
	HB.Style.Border(plain)
	HB.Style.Border(skinned, "bg", "border", nil, function() return safe end)
	local icon = plain:CreateTexture()
	HB.Style.Inset(icon, plain)
	local heard = 0
	HB.GetModule("unitframes"):RegisterCallback("PixelsChanged", function() heard = heard + 1 end)
	W.screenH = 720
	fire("DISPLAY_SIZE_CHANGED")
	near(plain.hbBorder.top.height, 768 / 720, "an ordinary border: one pixel of the new size")
	near(skinned.hbBorder.top.height, 768 / 1440, "the guarded one left as it was")
	near(icon.point[5], 768 / 720, "the inset follows")
	eq(heard, 1, "PixelsChanged sent")
	safe = true
	fire("UI_SCALE_CHANGED")
	near(skinned.hbBorder.top.height, 768 / 720, "its guard says yes: sized again")
	W.screenH = nil
end)

test("the team frame has the kit's background behind its rows, so the gaps between rows are dark", function()
	W.screenH = 1080
	party("Elya", "Nyra")
	login({ teamFrame = "show" }, standardTeam("Haplo"))
	local b = HaploBoxPartyFrame.hbBorder
	assert(b, "background drawn")
	eq(b.bgToken, "bg", "kit background")
	near(b.top.height, 768 / 1080, "one pixel at scale 1")
	HB.SetOption("partyScale", 1.5)
	near(b.top.height, 768 / 1080 / 1.5, "still one screen pixel at scale 1.5")
	W.screenH = nil
end)

test("Liberation Sans (like Arial) and Atkinson Hyperlegible are fonts to pick, normal and bold", function()
	local DIR = "Interface\\AddOns\\HaploBox\\Media\\Fonts\\"
	login({}, standardTeam("Haplo"))
	for choice, file in pairs({ liberation = "LiberationSans", atkinson = "AtkinsonHyperlegible" }) do
		HB.SetOption("styleFont", choice)
		eq((HaploBoxGameFontHighlight:GetFont()), DIR .. file .. "-Regular.ttf", choice .. " normal")
		eq(HB.Style.Font("bold"), DIR .. file .. "-Bold.ttf", choice .. " bold")
	end
end)

test("the game's own fonts are choices too; their headings use the same file", function()
	login({}, standardTeam("Haplo"))
	for choice, path in pairs({ arialn = "Fonts\\ARIALN.TTF", morpheus = "Fonts\\MORPHEUS.TTF", skurri = "Fonts\\SKURRI.TTF" }) do
		eq(HB.SetOption("styleFont", choice) ~= nil, true, choice .. " accepted")
		eq((HaploBoxGameFontHighlight:GetFont()), path, choice .. " normal")
		eq((HaploBoxGameFontNormalLarge:GetFont()), path, choice .. " headings")
	end
end)
