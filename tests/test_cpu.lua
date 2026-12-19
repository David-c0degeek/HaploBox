-- The temporary /hb cpu: the dispatcher's event handlers timed by event and part for a while,
-- then the costliest printed beside the add-on profiler's figure.

local function printedLine(pattern)
	for _, l in ipairs(W.printed) do
		l = l:gsub("^|c%x+HaploBox|r ", "")
		if l:find(pattern) then return l end
	end
end

test("/hb cpu times each event handler by event and part, then prints the costliest", function()
	W.clockMs = 0
	debugprofilestop = function() return W.clockMs end
	C_AddOnProfiler = { GetAddOnMetric = function(name, metric) if name == "HaploBox" and metric == 1 then return 0.5 end end }
	Enum.AddOnProfilerMetric = { RecentAverageTime = 1 }
	HB.NewModule("probe", { home = "advanced", OnEnable = function(m)
		m:RegisterEvent("BAG_UPDATE", function()
			W.clockMs = W.clockMs + 4
			W.made = {}
			for i = 1, 2000 do W.made[i] = { i } end
		end)
		m:RegisterEvent("PLAYER_TARGET_CHANGED", function() W.clockMs = W.clockMs + 1 end)
	end })
	login({}, standardTeam())
	fire("BAG_UPDATE", 0)
	W.printed = {}
	SlashCmdList.HAPLOBOX("cpu 10")
	assert(printedLine("cpu: timing the dispatcher's event handlers for 10 s"), "started")
	SlashCmdList.HAPLOBOX("cpu")
	assert(printedLine("cpu: already timing"), "one at a time")
	for _ = 1, 3 do fire("BAG_UPDATE", 0) end
	fire("PLAYER_TARGET_CHANGED")
	advance(10)
	eq(printedLine("^cpu: dispatcher events"), "cpu: dispatcher events 1.30 ms a second over 10 s", "the events' time a second; the one before the start not counted")
	eq(printedLine("^cpu: all"), "cpu: all of HaploBox (rolling) 0.50 ms a frame at 60 fps, 30.00 ms a second", "the profiler's figure beside it")
	local top = printedLine("^  ")
	assert(top and top:find("^  BAG_UPDATE probe: 3 calls, 12.0 ms, %d+ KB heap growth$"), "costliest first, by event and part: " .. tostring(top))
	assert(tonumber(top:match("(%d+) KB heap growth$")) > 0, "the memory it made")
	assert(printedLine("^  PLAYER_TARGET_CHANGED probe: 1 calls, 1.0 ms"), "the next one")
	W.printed = {}
	fire("BAG_UPDATE", 0)
	advance(10)
	eq(#W.printed, 0, "timing ends with the report")
	SlashCmdList.HAPLOBOX("cpu 1")
	assert(printedLine("for 5 s"), "at least 5 seconds")
end)
