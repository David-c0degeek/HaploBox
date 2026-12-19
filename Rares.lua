-- Rare NPCs, treasures and events near the toon. For now only a probe that lists what
-- the client gives: the vignettes near the toon with each field, and the rare units it
-- sees, marking every value the game keeps secret.
local HB = HaploBox

local M = HB.NewModule("rares", {
	home = "screen",
	title = "Rares",
	help = "Rare NPCs, treasures and events near you. For now only a probe: /hb rares probe.",
	default = false,
})

-- every VignetteInfo field, in the order the game documents them
local FIELDS = { "vignetteGUID", "objectGUID", "name", "isDead", "onWorldMap", "zoneInfiniteAOI", "onMinimap",
	"isUnique", "inFogOfWar", "atlasName", "hasTooltip", "vignetteID", "type", "rewardQuestID", "tooltipWidgetSet",
	"iconWidgetSet", "addPaddingAboveTooltipWidgets", "mapPin", "objectiveType" }
local RARE = { rare = true, rareelite = true, worldboss = true }

-- blizzard: secret-values
local function isSecret(v)
	local secretTable = rawget(_G, "issecrettable")
	return HB.secret(v) or (type(v) == "table" and secretTable ~= nil and secretTable(v) == true)
end

-- A probed value as text. ok is false when the call failed and has no value. A secret
-- value is labelled before anything compares or indexes it, since the game raises an
-- error for that.
local function label(ok, v)
	if not ok then return "error" end
	if isSecret(v) then return "secret" end
	if v == nil then return "-" end
	if type(v) == "table" then return "present" end
	return tostring(v)
end

-- pcall(fn, ...) with its first result kept as it is, secret too; a missing function fails
local function probe(fn, ...)
	if type(fn) ~= "function" then return false end
	local ok, v = pcall(fn, ...)
	return ok, v
end

-- blizzard: rare-probe
local function vignetteLines(out, map)
	local api = rawget(_G, "C_VignetteInfo")
	if not (api and type(api.GetVignettes) == "function") then
		out[#out + 1] = "vignettes: unavailable"
		return 0
	end
	local ok, list = probe(api.GetVignettes)
	if not ok or isSecret(list) or type(list) ~= "table" then
		out[#out + 1] = "vignettes: " .. label(ok, list)
		return 0
	end
	for i, guid in ipairs(list) do
		local parts = { "vignette " .. i .. ":" }
		if isSecret(guid) then
			parts[#parts + 1] = "guid secret"   -- secret GUIDs are not passed back to the game
		else
			local infoOK, info = probe(api.GetVignetteInfo, guid)
			if not infoOK or isSecret(info) or type(info) ~= "table" then
				parts[#parts + 1] = "info " .. label(infoOK, info)
			else
				for _, k in ipairs(FIELDS) do parts[#parts + 1] = k .. "=" .. label(true, info[k]) end
			end
			local posOK, pos = false, nil
			if map then posOK, pos = probe(api.GetVignettePosition, guid, map) end
			if not posOK or isSecret(pos) or type(pos) ~= "table" then
				parts[#parts + 1] = "position=" .. (map and label(posOK, pos) or "-")
			else
				parts[#parts + 1] = "position=" .. label(true, pos.x) .. "," .. label(true, pos.y)
			end
		end
		out[#out + 1] = table.concat(parts, " ")
	end
	return #list
end

-- blizzard: rare-probe
local function unitLines(out)
	local tokens = { "target", "mouseover", "focus" }
	for i = 1, 40 do tokens[#tokens + 1] = "nameplate" .. i end
	local n = 0
	for _, u in ipairs(tokens) do
		local ok, exists = probe(UnitExists, u)
		if ok and (isSecret(exists) or exists) then
			local classOK, class = probe(UnitClassification, u)
			if not classOK or isSecret(class) or RARE[class] then
				n = n + 1
				out[#out + 1] = string.format("unit %s: name=%s classification=%s level=%s guid=%s", u,
					label(probe(UnitName, u)), label(classOK, class), label(probe(UnitLevel, u)), label(probe(UnitGUID, u)))
			end
		end
	end
	return n
end

local function probeLines()
	local out = {}
	local map, x, y = HB.MinimapMath.PlayerMapPosition()
	out[1] = map and string.format("rare probe at map %d %.3f,%.3f", map, x, y) or "rare probe: no map position"
	local vignettes = vignetteLines(out, map)
	local units = unitLines(out)
	out[#out + 1] = vignettes .. " vignettes, " .. units .. " rare units"
	return out
end

function M:OnEnable()
	self:RegisterSlash("rares", function(rest)
		if (rest or ""):lower() ~= "probe" then
			HB.print("/hb rares probe lists the vignettes and rare units the client gives here")
			return
		end
		for _, line in ipairs(probeLines()) do HB.print(line) end
	end, "probe - list the vignettes and rare units the client gives here (temporary)")
end
