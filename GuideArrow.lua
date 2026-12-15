-- The guide arrow (setting part "guidearrow"): HaploBox's own arrow to the place of the
-- guide's current step. It turns with the player's position and facing, says the distance
-- in yards and whom or where (the NPC or object, else the zone), and shows a check on arrival. While it is on, the guide leaves
-- the game's waypoint alone unless "Also use the game's waypoint" is on (Guide.lua point).
local HB = HaploBox

local M = HB.NewModule("guidearrow", {
	title = "Guide arrow",
	help = "A movable arrow to the guide's current step: direction, distance and a check when you are there. Needs the Guides part.",
	default = false,
	defaults = {
		guideArrowGameWaypoint = false,
	},
	options = {
		quests = {
			{ "guideArrowGameWaypoint", "toggle", "Also use the game's waypoint",
				help = "With the guide arrow on, the guide also sets the game's waypoint (its map pin and on-screen marker) at the current step, as it does without the arrow." },
		},
	},
})

local SIZE, ARRIVED = 40, 10          -- the arrow's size; yards that count as there
local GREEN, YELLOW, RED, GREY = { 0.3, 0.9, 0.3 }, { 1, 0.82, 0 }, { 1, 0.3, 0.25 }, { 0.6, 0.6, 0.6 }
local arrow, ticker

-- the place from the player: yards, then the direction in radians counter-clockwise from
-- where the player faces (nil while the facing is not known); "far" on another continent;
-- nil when either position is not known
local function toward(place)
	local map, x, y = HB.Kit.PlayerMapPosition()
	if not map then return nil end
	local c1, px, py = HB.MinimapMath.WorldPos(map, x, y)
	local c2, tx, ty = HB.MinimapMath.WorldPos(place.map, place.x, place.y)
	if not (c1 and c2) then return nil end
	if c1 ~= c2 then return "far" end
	local north, west = tx - px, ty - py
	local yards = math.sqrt(north * north + west * west)
	local facing = HB.Finite(HB.Call(GetPlayerFacing))
	if not facing then return yards end
	local turn = (math.atan2(west, north) - facing) % (2 * math.pi)   -- the shortest turn, -pi..pi
	if turn > math.pi then turn = turn - 2 * math.pi end
	return yards, turn
end

-- green straight ahead, yellow to the side, red behind
local function colourOf(turn)
	local a = math.abs(turn)
	if a <= math.rad(30) then return GREEN end
	if a <= math.rad(90) then return YELLOW end
	return RED
end

-- blizzard: guide-arrow-frame
local function update()
	local s = HB.Guide.Steps()[1]
	local place = s and s.place
	if not place then return end
	arrow.where:SetText(place.id and HB.QuestDB.Name(place.kind, place.id) or HB.Guide.MapName(place.map))
	local yards, turn = toward(place)
	local icon = arrow.icon
	if yards == "far" then
		icon:Hide()
		arrow.distance:SetText("another continent")
		arrow.distance:SetTextColor(unpack(GREY))
		return
	end
	if not yards then
		icon:Hide()
		arrow.distance:SetText("?")
		arrow.distance:SetTextColor(unpack(GREY))
		return
	end
	arrow.distance:SetText(math.floor(yards + 0.5) .. " yd")
	if yards <= ARRIVED then
		icon:SetAtlas("common-icon-checkmark")
		icon:SetRotation(0)
		icon:SetVertexColor(unpack(GREEN))
		icon:Show()
		arrow.distance:SetTextColor(unpack(GREEN))
		return
	end
	if not turn then   -- no facing: no direction rather than an old one
		icon:Hide()
		arrow.distance:SetTextColor(unpack(GREY))
		return
	end
	local colour = colourOf(turn)
	icon:SetAtlas("Navigation-Tracked-Arrow")
	icon:SetRotation(turn)
	icon:SetVertexColor(unpack(colour))
	icon:Show()
	arrow.distance:SetTextColor(unpack(colour))
end

local function stopTicker()
	if ticker then ticker:Cancel() end
	ticker = nil
end

-- shown while the part is on and the current step has a place; ticks only while shown
local function refresh()
	if not arrow then return end
	local s = M.enabled and HB.Guide.Steps()[1]
	if not (s and s.place) then
		arrow:Hide()
		stopTicker()
		return
	end
	if not arrow:IsShown() then
		arrow:Show()
		HB.Unlock.PlaceWindow(arrow)
	end
	if not ticker then ticker = C_Timer.NewTicker(0.1, update) end
	update()
end

local function build()
	arrow = CreateFrame("Frame", "HaploBoxGuideArrow", UIParent)
	arrow:SetSize(110, SIZE + 34)
	arrow:SetFrameStrata("MEDIUM")
	arrow:SetClampedToScreen(true)
	arrow:EnableMouse(true)
	arrow.posKey, arrow.defaultPoint = "guideArrowPos", { "TOP", 0, -120 }
	arrow.icon = arrow:CreateTexture(nil, "ARTWORK")
	arrow.icon:SetSize(SIZE, SIZE)
	arrow.icon:SetPoint("TOP", 0, 0)
	arrow.distance = HB.Style.Text(arrow, 12)
	arrow.distance:SetPoint("TOP", arrow.icon, "BOTTOM", 0, -2)
	arrow.where = HB.Style.Text(arrow, 10)
	arrow.where:SetPoint("TOP", arrow.distance, "BOTTOM", 0, -2)
	arrow.where:SetTextColor(unpack(GREY))
	arrow:Hide()
	arrow:HookScript("OnHide", stopTicker)
	HB.Unlock.Register("guidearrow", HB.Unlock.CornerElement("Guide arrow", arrow.posKey, function() return arrow end))
	HB.Unlock.DragBy(arrow, arrow, "guidearrow")
end

function HB.Test.GuideArrow() return arrow, ticker end

function M:OnEnable()
	if not HB.IsModuleOn("guides") then
		HB.print("the guide arrow needs the Guides part")
		return
	end
	if not arrow then build() end
	self:RegisterCallback("GuideChanged", refresh)
	self:RegisterCallback("ProfileChanged", function() if arrow and arrow:IsShown() then HB.Unlock.PlaceWindow(arrow) end end)
	refresh()
end
