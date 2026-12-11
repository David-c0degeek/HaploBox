-- The window skin: our look on a game window, all or nothing, without moving it,
-- replacing its scripts or writing a field on it.

local WS = HB.WindowSkin
local SPEC = { art = { "NineSlice", "Bg", "TopTileStreaks" }, extra = { "Inset.NineSlice", "Inset.Bg" },
	title = "TitleContainer.TitleText" }
local LAYOUT = { SetPoint = true, ClearAllPoints = true, SetAllPoints = true, SetSize = true, SetWidth = true,
	SetHeight = true, SetScale = true, SetParent = true, SetScript = true }

local function region(alpha)
	local r = CreateFrame("Frame")
	r.alpha = alpha or 1
	r.GetAlpha = function(self) return self.alpha end
	return r
end

-- a window shaped like the game's ButtonFrameTemplate; calls: layout calls on it or its art
local function window()
	local f = CreateFrame("Frame", "TestWindow")
	f.NineSlice, f.Bg, f.TopTileStreaks = region(), region(0.8), region()
	f.Inset = CreateFrame("Frame")
	f.Inset.Bg = region()
	f.TitleContainer = CreateFrame("Frame")
	f.TitleContainer.TitleText = CreateFrame("Frame")
	f.TitleContainer.TitleText.font, f.TitleContainer.TitleText.fontSize = "Fonts\\GAME.TTF", 14
	f.HasAnySecretAspect = function() return false end
	f.calls = {}
	for _, t in ipairs({ f, f.NineSlice, f.Bg, f.TopTileStreaks, f.Inset.Bg }) do
		for m in pairs(LAYOUT) do t[m] = function() f.calls[#f.calls + 1] = m end end
	end
	local keys = { keysBefore = true }
	for k in pairs(f) do keys[k] = true end
	f.keysBefore = keys
	return f
end

local function newKeys(f)
	local out = {}
	for k in pairs(f) do
		if not f.keysBefore[k] and k ~= "hooks" then out[#out + 1] = tostring(k) end   -- hooks: the stub's HookScript record
	end
	return table.concat(out, ",")
end

test("a window is skinned once: its art faded, our title font, nothing moved or written", function()
	login({})
	local f = window()
	eq(WS.Apply(f, SPEC), true, "skinned")
	eq(WS.Apply(f, SPEC), true, "again: still skinned")
	eq(f.NineSlice.alpha, 0, "edge art faded")
	eq(f.Bg.alpha, 0, "background faded")
	eq(f.Inset.Bg.alpha, 0, "an extra faded")
	eq(f.TitleContainer.TitleText.font, HB.Style.Font("bold"), "our font")
	eq(f.TitleContainer.TitleText.fontSize, 14, "the game's size")
	eq(#f.hooks.OnShow, 1, "one show hook")
	eq(#f.calls, 0, "no layout or script call on the window or its art")
	eq(newKeys(f), "", "no field written on the window")
end)

test("a protected window in combat is left alone until combat ends, then skinned once", function()
	login({})
	local f = window()
	f.IsProtected = function() return true end
	f.keysBefore.IsProtected = true
	W.combat = true
	eq(WS.Apply(f, SPEC), false, "waits")
	eq(f.NineSlice.alpha, 1, "its art untouched")
	eq(f.hooks, nil, "no hook yet")
	eq(newKeys(f), "", "nothing written")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.NineSlice.alpha, 0, "skinned when combat ends")
	eq(#f.hooks.OnShow, 1, "one show hook")
	-- shown again in combat after the game painted its art again: repainted after combat
	f.NineSlice.alpha = 1
	W.combat = true
	for _, fn in ipairs(f.hooks.OnShow) do fn(f) end
	eq(f.NineSlice.alpha, 1, "not repainted in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.NineSlice.alpha, 0, "repainted after combat")
end)

test("a window that will not say whether it is protected counts as protected in combat; an unprotected one is skinned at once", function()
	login({})
	local f = window()
	f.IsProtected = function() error("no") end
	W.combat = true
	eq(WS.Apply(f, SPEC), false, "unreadable: waits")
	local g = window()
	eq(WS.Apply(g, SPEC), true, "not protected: skinned in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.NineSlice.alpha, 0, "the first skinned after combat")
end)

test("a spec that says no, now or when combat ends, leaves the window as it is", function()
	login({})
	local yes = false
	local spec = { art = SPEC.art, extra = SPEC.extra, title = SPEC.title, allowed = function() return yes end }
	local f = window()
	eq(WS.Apply(f, spec), false, "not allowed")
	eq(f.NineSlice.alpha, 1, "untouched")
	yes = true
	f.IsProtected = function() return true end
	W.combat = true
	WS.Apply(f, spec)
	yes = false
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.NineSlice.alpha, 1, "still untouched: asked again when combat ended")
	eq(f.hooks, nil, "no hook")
end)

test("Remove puts the game's look back; a protected window in combat when combat ends, the latest ask winning", function()
	login({})
	local f = window()
	WS.Apply(f, SPEC)
	WS.Remove(f)
	eq(f.NineSlice.alpha, 1, "put back")
	f.IsProtected = function() return true end
	f.keysBefore.IsProtected = true
	WS.Apply(f, SPEC)
	W.combat = true
	WS.Remove(f)
	eq(f.NineSlice.alpha, 0, "protected in combat: still ours")
	WS.Apply(f, SPEC)   -- off then on in the same fight
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.NineSlice.alpha, 0, "the last ask, on, wins")
	W.combat = true
	WS.Remove(f)          -- queued while protected
	f.IsProtected = function() return false end
	WS.Apply(f, SPEC)     -- runs at once: the queued Remove is stale
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(f.NineSlice.alpha, 0, "a newer Apply that ran at once beats the queued Remove")
	eq(newKeys(f), "", "nothing written")
end)

-- the window turns secret and is shown: everything goes back to the game's look
local function turnSecret(f)
	f.HasAnySecretAspect = function() return true end
	for _, fn in ipairs(f.hooks.OnShow) do fn(f) end
end

test("put back: the game's art, alpha and title font come back, and it can be skinned again", function()
	login({})
	local f = window()
	WS.Apply(f, SPEC)
	turnSecret(f)
	eq(f.NineSlice.alpha, 1, "edge art back")
	eq(f.Bg.alpha, 0.8, "its own alpha")
	eq(f.TitleContainer.TitleText.font, "Fonts\\GAME.TTF", "the game's font")
	f.HasAnySecretAspect = function() return false end
	eq(WS.Apply(f, SPEC), true, "skinned again")
	eq(f.NineSlice.alpha, 0, "faded again")
	eq(#f.hooks.OnShow, 1, "still one hook")
end)

test("anything required missing, unreadable or secret leaves the window as the game drew it", function()
	login({})
	local cases = {
		["no background"] = function(f) f.Bg = nil end,
		["a secret alpha"] = function() W.secrets = { [0.8] = true } end,
		["secret aspects"] = function(f) f.HasAnySecretAspect = function() return true end end,
		["a secret answer"] = function() W.secrets = { [false] = true } end,
		["the check errors"] = function(f) f.HasAnySecretAspect = function() error("refused") end end,
		["no check"] = function(f) f.HasAnySecretAspect = nil end,
	}
	for name, spoil in pairs(cases) do
		local f = window()
		spoil(f)
		eq(WS.Apply(f, SPEC), false, name)
		W.secrets = nil
		eq(f.NineSlice.alpha, 1, name .. ": art left")
		eq(f.TitleContainer.TitleText.font, "Fonts\\GAME.TTF", name .. ": font left")
	end
	local f = window()
	f.Inset, f.TitleContainer = nil, nil
	eq(WS.Apply(f, SPEC), true, "optional parts missing: skinned")
	eq(f.Bg.alpha, 0, "faded")
end)

test("a refusal part way puts back what changed and keeps our decoration hidden", function()
	login({})
	local f = window()
	local CF = CreateFrame
	CreateFrame = function(...)
		local d = CF(...)
		d.SetAllPoints = function() error("anchor refused") end
		return d
	end
	eq(WS.Apply(f, SPEC), false, "the decoration's anchor refused")
	CreateFrame = CF
	eq(f.NineSlice.alpha, 1, "nothing faded")
	local g = window()
	g.Bg.SetAlpha = function(self, a) if a == 0 then error("refused") end self.alpha = a end
	eq(WS.Apply(g, SPEC), false, "a fade refused")
	eq(g.NineSlice.alpha, 1, "the others back")
	eq(g.TopTileStreaks.alpha, 1, "the others back")
	for name, refuse in pairs({ throws = function() error("refused") end, ["says no"] = function() return false end }) do
		local h = window()
		h.TitleContainer.TitleText.SetFont = refuse
		eq(WS.Apply(h, SPEC), true, "a title font that " .. name .. ": skinned")
		eq(h.TitleContainer.TitleText.font, "Fonts\\GAME.TTF", name .. ": the game's font")
		turnSecret(h)
		eq(h.TitleContainer.TitleText.font, "Fonts\\GAME.TTF", name .. ": nothing put back over it")
	end
end)

test("the game painting its art again: faded on the next show, or all put back when refused", function()
	login({})
	local f = window()
	WS.Apply(f, SPEC)
	f.NineSlice.alpha = 1
	for _, fn in ipairs(f.hooks.OnShow) do fn(f) end
	eq(f.NineSlice.alpha, 0, "faded again")
	f.NineSlice.alpha = 1
	f.Bg.SetAlpha = function(self, a) if a == 0 then error("refused") end self.alpha = a end
	for _, fn in ipairs(f.hooks.OnShow) do fn(f) end
	eq(f.Bg.alpha, 0.8, "put back")
	eq(f.TopTileStreaks.alpha, 1, "put back")
	eq(f.TitleContainer.TitleText.font, "Fonts\\GAME.TTF", "the game's font")
end)

test("art the game replaced or a window turned secret since the last paint", function()
	login({})
	local f = window()
	WS.Apply(f, SPEC)
	local old = f.Bg
	f.Bg = region(0.6)
	for _, fn in ipairs(f.hooks.OnShow) do fn(f) end
	eq(old.alpha, 0.8, "the old background back to its alpha")
	eq(f.Bg.alpha, 0, "the new one faded")
	f.HasAnySecretAspect = function() return true end
	for _, fn in ipairs(f.hooks.OnShow) do fn(f) end
	eq(f.Bg.alpha, 0.6, "secret now: the game's look")
	eq(f.NineSlice.alpha, 1, "the game's look")
	eq(WS.Apply(f, SPEC), false, "not skinned while secret")
	f.HasAnySecretAspect = function() return false end
	eq(WS.Apply(f, SPEC), true, "plain again: skinned")
	eq(f.Bg.alpha, 0, "faded")
end)

test("a refused hook or decoration leaves the game's look, and a later Apply gets its hook", function()
	login({})
	local f = window()
	local hook = f.HookScript
	f.HookScript = function() error("refused") end
	eq(WS.Apply(f, SPEC), false, "hook refused")
	eq(f.NineSlice.alpha, 1, "the game's look")
	f.HookScript = hook
	eq(WS.Apply(f, SPEC), true, "later: skinned")
	eq(#f.hooks.OnShow, 1, "with its hook")
	local g = window()
	local CF = CreateFrame
	CreateFrame = function() error("refused") end
	eq(WS.Apply(g, SPEC), false, "decoration refused")
	CreateFrame = CF
	eq(g.NineSlice.alpha, 1, "the game's look")
end)

test("the game's own new alpha or title font is kept, not overwritten with the old one", function()
	login({})
	local f = window()
	WS.Apply(f, SPEC)
	f.Bg.alpha = 0.6   -- the game repaints it
	for _, fn in ipairs(f.hooks.OnShow) do fn(f) end
	eq(f.Bg.alpha, 0, "faded again")
	f.Bg.alpha = 0.6
	local t = f.TitleContainer.TitleText
	t.font = "Fonts\\OTHER.TTF"   -- the game sets its title font anew
	turnSecret(f)
	eq(f.Bg.alpha, 0.6, "the game's new alpha kept")
	eq(t.font, "Fonts\\OTHER.TTF", "the game's new font kept")
end)

test("only a frame that says it has no secret aspect may be anchored to; a window not loaded is not", function()
	login({})
	local f = window()
	eq(WS.AnchorSafe(f), true, "")
	f.HasAnySecretAspect = function() return true end
	eq(WS.AnchorSafe(f), false, "secret")
	f.HasAnySecretAspect = function() error("refused") end
	eq(WS.AnchorSafe(f), false, "unreadable")
	f.HasAnySecretAspect = nil
	eq(WS.AnchorSafe(f), false, "cannot tell")
	eq(WS.AnchorSafe(nil), false, "the spells window not loaded")
end)
