-- What runs while nothing happens: after a login with every part on, in a party, the
-- frames that still run a script every frame and the tickers faster than a second, per
-- file. Each is listed below with its reason; anything new fails until it is listed.

local FLOOR = 1   -- seconds: a ticker at least this slow is not counted

-- file -> { per-frame scripts on visible frames, tickers under the floor, why they run }
local EXPECTED = {
	["Death.lua"] = { 1, 0, "polls the shown popups ten times a second for the release and corpse dialogs, which give no event when a popup slot is reused" },
	["Minimap.lua"] = { 1, 0, "clock, coordinates, frame rate and latency twice a second; the player's position gives no event" },
	["Nodes.lua"] = { 2, 1, "the compass bar turns with the camera, which gives no event; the tooltip's own per-frame hook runs only while a tooltip shows (the stub's is always shown); the arrow's ticker runs while its switch is on so a new target needs no event" },
	["Party.lua"] = { 0, 1, "range and health of the rows twice a second while the team frame shows: range gives no event" },
	["UnitFrames.lua"] = { 0, 1, "the target of target has no events of its own" },
}
-- Lua instructions of one frame in which each of them runs once. 1267 when written.
local CEILING = 1600

local function fileOf(fn) return debug.getinfo(fn, "S").source:match("^@(.+%.lua)$") or "?" end

-- { file = { updates = n, tickers = n } } and the functions themselves
local function idle()
	local modules = {}
	for _, m in ipairs(HB.modules) do modules[m.id] = true end
	party("Elya", "Nyra")
	login({ modules = modules }, standardTeam("Haplo"))
	local per, run = {}, {}
	local function add(fn, kind, frame)
		local f = fileOf(fn)
		per[f] = per[f] or { updates = 0, tickers = 0 }
		per[f][kind] = per[f][kind] + 1
		run[#run + 1] = { fn = fn, frame = frame }
	end
	for _, frame in ipairs(W.frames) do
		if frame:IsVisible() then
			local own = frame.scripts and frame.scripts.OnUpdate
			if own then add(own, "updates", frame) end
			for _, fn in ipairs(frame.hooks and frame.hooks.OnUpdate or {}) do add(fn, "updates", frame) end
		end
	end
	for _, t in ipairs(W.tickers) do
		if not t.cancelled and t.every < FLOOR then add(t.fn, "tickers") end
	end
	return per, run
end

test("only the listed frames run a script every frame and only the listed tickers are faster than a second", function()
	local per = idle()
	local seen = {}
	for f, c in pairs(per) do seen[#seen + 1] = f .. ": " .. c.updates .. " per frame, " .. c.tickers .. " tickers" end
	local want = {}
	for f, e in pairs(EXPECTED) do
		assert(#e[3] > 0, f .. " has its reason")
		want[#want + 1] = f .. ": " .. e[1] .. " per frame, " .. e[2] .. " tickers"
	end
	table.sort(seen) table.sort(want)
	eq(table.concat(seen, "; "), table.concat(want, "; "), "what runs while idle")
end)

test("an idle frame stays under its instruction ceiling", function()
	local _, run = idle()
	local n = 0
	debug.sethook(function() n = n + 1 end, "", 1)
	local ok, err = pcall(function()
		for _, r in ipairs(run) do
			if r.frame then r.fn(r.frame, 0.016) else r.fn() end
		end
	end)
	debug.sethook()
	assert(ok, err)
	assert(n > 0, "something was counted")
	assert(n <= CEILING, n .. " instructions in an idle frame, over the ceiling of " .. CEILING)
end)
