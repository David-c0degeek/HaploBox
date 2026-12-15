-- The rare probe (Rares part): the vignettes and rare units the client gives near the toon.

local function start()
	party("Elya", "Nyra")
	login({ modules = { rares = true } }, standardTeam("Haplo"))
	W.map = { id = 1429, x = 0.5, y = 0.25, w = 3000, h = 2000 }
end

local function probe()
	W.printed = {}
	SlashCmdList.HAPLOBOX("rares probe")
	local out = {}
	for _, m in ipairs(W.printed) do out[#out + 1] = (m:gsub("^|c%x+HaploBox|r ", "")) end
	return out
end

-- a stand-in for a secret value: reading, printing or joining it fails, as in the game
-- (the game also fails comparisons and truth tests, which a Lua table cannot stand in for)
local function secretValue()
	local v = setmetatable({}, {
		__index = function() error("secret indexed") end,
		__tostring = function() error("secret printed") end,
		__concat = function() error("secret joined") end,
		__len = function() error("secret counted") end,
	})
	W.secrets = W.secrets or {}
	W.secrets[v] = true
	return v
end

local function line(out, prefix)
	for _, l in ipairs(out) do if l:find(prefix, 1, true) then return l end end
end

test("the rare probe: every vignette field, secret ones marked, the position on the player's map", function()
	start()
	local secretName = secretValue()
	W.vignetteOrder = { "V1", "V2" }
	W.vignettes = {
		V1 = { info = { vignetteGUID = "V1", objectGUID = "Creature-0-1-2-3-61-x", name = "Mor'Ladim", isDead = false,
			onWorldMap = true, zoneInfiniteAOI = false, onMinimap = true, isUnique = false, inFogOfWar = false,
			atlasName = "VignetteKill", hasTooltip = true, vignetteID = 7, type = 0, rewardQuestID = 0,
			mapPin = { x = 1 }, objectiveType = 2 }, pos = { x = 0.4, y = 0.6 } },
		V2 = { info = { vignetteGUID = "V2", name = secretName, atlasName = "VignetteLoot" } },
	}
	local out = probe()
	eq(out[1], "rare probe at map 1429 0.500,0.250", "where")
	local v1 = line(out, "vignette 1:")
	assert(v1:find("name=Mor'Ladim", 1, true) and v1:find("zoneInfiniteAOI=false", 1, true)
		and v1:find("objectiveType=2", 1, true) and v1:find("mapPin=present", 1, true)
		and v1:find("tooltipWidgetSet=-", 1, true) and v1:find("position=0.4,0.6", 1, true), v1)
	local v2 = line(out, "vignette 2:")
	assert(v2:find("name=secret", 1, true) and v2:find("position=-", 1, true), v2)
	eq(out[#out], "2 vignettes, 0 rare units", "the count")
	W.secrets, W.vignettes, W.vignetteOrder = nil, nil, nil
end)

test("the rare probe: a secret result kept as secret; a secret list; no vignette API", function()
	start()
	local secretInfo, secretList, secretGUID = secretValue(), secretValue(), secretValue()
	W.vignetteOrder = { "V1", secretGUID, "V3", "V4" }
	W.vignettes = { V1 = { info = secretInfo },
		V3 = { info = { name = "Chest" }, pos = { x = secretValue(), y = 0.5 } },
		V4 = { info = { name = "Chest" }, pos = secretValue() } }
	local out = probe()
	assert(line(out, "vignette 1:"):find("info secret", 1, true), "a secret info table")
	eq(line(out, "vignette 2:"), "vignette 2: guid secret", "a secret GUID, not passed back")
	assert(line(out, "vignette 3:"):find("position=secret,0.5", 1, true), "a secret coordinate")
	assert(line(out, "vignette 4:"):find("position=secret", 1, true), "a secret position")
	W.vignettesSecret = secretList
	eq(line(probe(), "vignettes:"), "vignettes: secret", "a secret list")
	W.vignettesSecret = nil
	local saved = C_VignetteInfo
	C_VignetteInfo = { GetVignettes = function() error("boom") end }
	eq(line(probe(), "vignettes:"), "vignettes: error", "a failed call")
	C_VignetteInfo = nil
	eq(line(probe(), "vignettes:"), "vignettes: unavailable", "no API")
	C_VignetteInfo = saved
	W.secrets, W.vignettes, W.vignetteOrder = nil, nil, nil
end)

test("the rare probe: rare units on nameplates and the target; a normal one left out; a secret classification listed", function()
	start()
	local secretClass = secretValue()
	W.units = W.units or {}
	W.units.nameplate3, W.units.nameplate4, W.units.target = "Mor'Ladim", "Young Wolf", secretValue()
	W.classification = { nameplate3 = "rareelite", nameplate4 = "normal", target = secretClass }
	W.levels = { nameplate3 = 35 }
	local out = probe()
	local np = line(out, "unit nameplate3:")
	assert(np and np:find("classification=rareelite level=35", 1, true), tostring(np))
	eq(line(out, "unit nameplate4:"), nil, "a normal mob left out")
	local tl = line(out, "unit target:")
	assert(tl:find("name=secret classification=secret level=10 guid=secret", 1, true), tl)
	eq(out[#out], "0 vignettes, 2 rare units", "the count")
	W.secrets, W.classification, W.levels = nil, nil, nil
end)
