-- A game window in the HaploBox look: our own background and edge under it, the game's
-- own art faded and the title in our font, without moving the window, replacing its
-- scripts or writing a field on it (its state stays in a table of ours).
-- Apply is all or nothing: anything it needs that is missing, unreadable or refused leaves
-- the window in the game's look whole.
local HB = HaploBox

local WS = {}
HB.WindowSkin = WS

local skins = setmetatable({}, { __mode = "k" })   -- frame -> { spec, deco, faded = { region = alpha }, title, font, hooked, on }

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

-- Puts back only what still shows our change: art or a title the game set anew since
-- keeps the game's new value.
local function restore(own)
	for region, a in pairs(own.faded) do
		if alphaOf(region) == 0 then pcall(region.SetAlpha, region, a) end
	end
	own.faded = {}
	if own.deco then pcall(own.deco.Hide, own.deco) end
	local title, font = own.title, own.font
	if font then
		local ok, path, size = pcall(title.GetFont, title)
		if ok and path == font.ours and size == font[2] then pcall(title.SetFont, title, font[1], font[2], font[3]) end
	end
	own.title, own.font, own.on = nil, nil, false
end

-- fades every region of art; false (and every one put back) when one refuses
local function fade(own, art)
	for region, a in pairs(art) do
		if not pcall(region.SetAlpha, region, 0) then
			restore(own)
			return false
		end
		own.faded[region] = a
	end
	return true
end

local onShow

-- While combat lasts, a window that says it is protected, or will not say, is not touched:
-- our decoration on it or its art faded then would be refused or taint its secure code.
local function locked(frame)
	if not InCombatLockdown() then return false end
	return HB.Readable(HB.Call(frame.IsProtected, frame), "boolean") ~= false
end

-- may this spec paint now: its owner's spec.allowed (a group switched off, another skin
-- addon) says no, or the window waits for the end of combat (then this asks again)
local function mayPaint(frame, own, retry)
	local allowed = own.spec.allowed
	if allowed and not allowed() then return false end
	if locked(frame) then
		HB.AfterCombat(frame, retry)
		return false
	end
	return true
end

-- Reads everything again (the game may have replaced its art or made the window secret
-- since), then skins; on any refusal the window keeps the game's look.
local function paint(frame, own)
	local spec = own.spec
	local art = {}
	for _, path in ipairs(spec.art) do
		local region = find(frame, path)
		local a = region and alphaOf(region)
		if not a then return false end
		art[region] = a
	end
	for _, path in ipairs(spec.extra or {}) do
		local region = find(frame, path)
		local a = region and alphaOf(region)
		if a then art[region] = a end
	end
	if not WS.AnchorSafe(frame) then return false end
	if not own.hooked then
		if not pcall(frame.HookScript, frame, "OnShow", onShow) then return false end
		own.hooked = true
	end
	if not own.deco then
		local ok, deco = pcall(CreateFrame, "Frame", nil, frame)
		if not ok or type(deco) ~= "table" or not pcall(deco.Hide, deco) then return false end
		own.deco = deco
	end
	local deco = own.deco
	local placed = pcall(function()
		deco:SetAllPoints(frame)
		deco:SetFrameLevel(math.max(0, (frame:GetFrameLevel() or 1) - 1))
		HB.Style.Border(deco, "bg", "border", nil, function() return WS.AnchorSafe(frame) end)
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
	own.on = true
	-- the title: optional, left in the game's font when anything refuses
	local title = spec.title and find(frame, spec.title)
	if title and type(title.GetFont) == "function" then
		local ok, path, size, flags = pcall(title.GetFont, title)
		size = ok and HB.Readable(size, "number")
		local ours = HB.Style.Font("bold")
		if size and not HB.secret(path) and not HB.secret(flags) then
			local called, done = pcall(title.SetFont, title, ours, size, flags)
			if called and done then own.title, own.font = title, { path, size, flags, ours = ours } end
		end
	end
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
-- spec.extra: art faded when it is there
-- spec.title: the title font string, in our font when there and readable
-- spec.allowed: asked before anything is painted, now, on a repaint or after combat;
-- false leaves the window as it is
-- Returns true when the window is in our look. Again on a skinned window: everything
-- read and painted again (new colours after a style change). A protected window in combat
-- is skinned when combat ends (false until then).
function WS.Apply(frame, spec)
	if type(frame) ~= "table" then return false end
	local own = skins[frame]
	if not own then
		own = { faded = {} }
		skins[frame] = own
	end
	own.spec = spec
	if not mayPaint(frame, own, function() WS.Apply(frame, spec) end) then return false end
	HB.CancelAfterCombat(frame)   -- an older queued Apply or Remove of this window is stale now
	if own.on then restore(own) end
	return paint(frame, own)
end

-- Puts a skinned window back in the game's look (its art and title font back, our
-- decoration hidden); a show then paints nothing until the next Apply. A protected window
-- in combat is put back when combat ends; the latest Apply or Remove of a window wins.
function WS.Remove(frame)
	local own = type(frame) == "table" and skins[frame]
	if not own then return end
	if locked(frame) then
		HB.AfterCombat(frame, function() WS.Remove(frame) end)
		return
	end
	HB.CancelAfterCombat(frame)
	if own.on then restore(own) end
end
