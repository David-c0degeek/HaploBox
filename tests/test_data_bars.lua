-- XP and reputation bars.

local function start(db, opts)
	opts = opts or {}
	W.combat = opts.combat
	db = db or {}
	if db.modules == nil then db.modules = { databars = true } end
	if db.dbRep == nil and opts.rep ~= false then db.dbRep = true end   -- most cases look at both bars
	login(db, standardTeam("Haplo"))
end

local function game(o)
	o = o or {}
	UnitXP = function() return o.xp or 250 end
	UnitXPMax = function() return o.max or 1000 end
	GetXPExhaustion = function() return o.rested end
	GetMaxPlayerLevel = function() return o.cap or 60 end
	W.levels = { player = o.level or 20 }
	C_Reputation = { GetWatchedFactionData = function()
		if not o.faction then return nil end
		if o.exalted then
			return { factionID = 72, name = o.faction, reaction = 8,
				currentReactionThreshold = 42000, nextReactionThreshold = 42000, currentStanding = 42000 }
		end
		return { factionID = 72, name = o.faction, reaction = o.reaction or 5,
			currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = o.standing or 4500 }
	end }
	FACTION_STANDING_LABEL5 = "Friendly"
	-- as Forever's: the manager under UIParent, the two bar containers its children, which
	-- ask their parent to lay out again
	if not StatusTrackingBarManager then
		StatusTrackingBarManager = CreateFrame("Frame", "StatusTrackingBarManager", UIParent)
		StatusTrackingBarManager.CheckForLayoutChange = function(self) self.layouts = (self.layouts or 0) + 1 end
		for _, name in ipairs({ "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }) do
			local c = CreateFrame("Frame", name, StatusTrackingBarManager)
			c.UpdateShownState = function(self) self:GetParent():CheckForLayoutChange() end
			_G[name] = c
		end
	end
end

local function bar(id) return HB.Test.DataBar(id) end

test("switched off (the default): no bars, the game's status bars left alone", function()
	game()
	start({ modules = {} })
	eq(HB.GetModule("databars").enabled, false, "off by default")
	eq(HaploBoxXPBar, nil, "no XP bar")
	eq(HB.Kit.IsParked(StatusTrackingBarManager), false, "the game's bars stay")
end)

test("the XP bar: experience, rested as a band, level and percent; the game's bars put away", function()
	game({ xp = 250, max = 1000, rested = 300, level = 20 })
	start()
	local b = bar("xp")
	eq(b:IsShown(), true, "shown")
	eq(b.value, 250, "experience")
	eq(b.max, 1000, "out of the level's")
	eq(b.rested.value, 550, "rested reaches past it")
	eq(b.text.text, "Level 20  25%  (30% rested)", "its text")
	eq(b.lines[1][2], "250 / 1,000 (25%)", "the tooltip's numbers")
	eq(b.lines[2][2], "750", "to level")
	eq(HB.Kit.IsParked(StatusTrackingBarManager), true, "the game's status bars put away through their manager")
	eq(MainStatusTrackingBarContainer:GetParent(), StatusTrackingBarManager, "the main bar keeps its parent")
	eq(SecondaryStatusTrackingBarContainer:GetParent(), StatusTrackingBarManager, "and the second")
	MainStatusTrackingBarContainer:UpdateShownState()
	eq(StatusTrackingBarManager.layouts, 1, "so its own layout call still reaches the manager")
	game({ xp = 900, max = 1000, level = 20 })
	fire("PLAYER_XP_UPDATE")
	eq(b.value, 900, "follows the game")
	eq(b.rested.value, 900, "no rested: the band ends with the experience")
	eq(b.rested:IsShown() and b.back:GetParent() == b.rested, true, "the bar's track still shown")
	eq(b.text.text, "Level 20  90%", "no rested in the text")
end)

test("the XP bar hides at the level cap and with experience turned off", function()
	game({ level = 60, cap = 60 })
	start()
	eq(bar("xp"):IsShown(), false, "at the cap")
	game({ level = 20 })
	IsXPUserDisabled = function() return true end
	fire("DISABLE_XP_GAIN")
	eq(bar("xp"):IsShown(), false, "experience turned off")
	IsXPUserDisabled = nil
	fire("ENABLE_XP_GAIN")
	eq(bar("xp"):IsShown(), true, "back on")
end)

test("the XP bar follows the game's rules for the level cap, below the expansion's", function()
	game({ level = 30, cap = 60 })
	GameRulesUtil = { IsPlayerAtEffectiveMaxLevel = function() return true end }
	start()
	eq(bar("xp"):IsShown(), false, "the rules' cap")
	eq(HB.AtMaxLevel(), true, "the shared answer")
	GameRulesUtil = nil
	eq(HB.AtMaxLevel(), false, "without the rules: the game's max level")
end)

test("the reputation bar: the watched faction in its standing's colour; none watched, no bar", function()
	game({ faction = "Ironforge", reaction = 5, standing = 4500 })
	start()
	local b = bar("rep")
	eq(b:IsShown(), true, "shown")
	eq(b.value, 1500, "within the standing")
	eq(b.max, 6000, "the standing's span")
	eq(b.text.text, "Ironforge  Friendly", "faction and standing")
	eq(b.lines[1][2], "1,500 / 6,000 (25%)", "the tooltip's numbers")
	eq(b.barColor[1] .. "," .. b.barColor[2], "0,0.6", "green for friendly")
	game({ faction = "Ironforge", exalted = true })
	fire("UPDATE_FACTION")
	eq(b.value .. "/" .. b.max, "1/1", "the last standing: a full bar")
	game({})
	fire("UPDATE_FACTION")
	eq(b:IsShown(), false, "no watched faction: hidden")
end)

test("the look: the theme's XP colours, a darker track of the standing, a spark inside the fill, a mark at each tenth", function()
	game({ xp = 250, max = 1000, rested = 300, faction = "Ironforge", reaction = 5, standing = 4500 })
	start()
	local xp, rep, C = bar("xp"), bar("rep"), HB.Style.COLORS
	eq(table.concat(xp.barColor, ",", 1, 3), table.concat(C.xp, ","), "the theme's XP colour")
	eq(table.concat(xp.rested.barColor, ",", 1, 3), table.concat(C.rested, ","), "and its rested colour")
	eq(table.concat(xp.back.color, ","), table.concat(C.xpBg, ","), "on the theme's XP track")
	eq(xp.hbBorder.bg.color[4], 0, "the border has no fill over the track and the rested band")
	eq(rep.hbBorder.bg.color[4], 0, "nor on the reputation bar")
	local track = rep.back.color
	eq(string.format("%.2f,%.2f,%.2f,%.1f", track[1], track[2], track[3], track[4]), "0.00,0.18,0.03,0.9", "friendly green, darker")
	eq(xp.spark:IsShown() and rep.spark:IsShown(), true, "a spark at each fill's edge")
	eq(#xp.marks, 9, "nine marks")
	eq(xp.marks[3].point[4], 144, "the third at three tenths")
	local w = HB.Style.Thick(xp, 1)
	eq(xp.marks[1].width, w, "as thin as the theme's lines")
	xp.marks[1]:SetWidth(5)
	HB.Notify("PixelsChanged")
	eq(xp.marks[1].width, w, "laid again when the pixels change")
	game({ xp = 0, max = 1000, faction = "Ironforge", exalted = true })
	fire("PLAYER_XP_UPDATE")
	eq(xp.spark:IsShown(), false, "no spark on an empty bar")
	eq(rep.spark:IsShown(), false, "nor on a full one")
end)

test("unlock mode at the level cap: the XP bar's preview has no spark", function()
	game({ xp = 500, max = 1000, level = 59, cap = 60 })
	start()
	eq(bar("xp").spark:IsShown(), true, "level 59: a spark")
	game({ level = 60, cap = 60 })
	fire("PLAYER_LEVEL_UP")
	HB.Unlock.Open()
	eq(bar("xp"):IsShown(), true, "shown to be placed")
	eq(bar("xp").spark:IsShown(), false, "without the old fill's spark")
	HB.Unlock.Close()
end)

test("each bar and the text have their own switch", function()
	game({ faction = "Ironforge" })
	start()
	HB.SetOption("dbXP", false)
	eq(bar("xp"):IsShown(), false, "XP bar off")
	eq(bar("rep"):IsShown(), true, "reputation still on")
	HB.SetOption("dbText", false)
	eq(bar("rep").text:IsShown(), false, "text off")
end)

test("unlock mode: a hidden bar shows to be placed; the place stays in the layout; reset goes back", function()
	game({ level = 60, cap = 60 })
	start()
	local b = bar("xp")
	eq(b:IsShown(), false, "hidden at the cap")
	HB.Unlock.Open()
	eq(b:IsShown(), true, "shown while unlocked")
	local el = HB.Test.UnlockMover("xpbar").el
	el.place(300, 200)
	eq(b.point[1] .. b.point[4] .. "," .. b.point[5], "TOPLEFT300,200", "placed")
	eq(HB.Profiles.InLayout("xpBarPos"), true, "in the layout")
	el.reset()
	eq(b.point[1], "BOTTOM", "back at its default")
	HB.Unlock.Close()
	eq(b:IsShown(), false, "hidden again")
end)

test("by default: the XP bar centred at the screen's very bottom, the reputation bar off, on top of it when on", function()
	game({ faction = "Ironforge" })
	start(nil, { rep = false })
	local xp, rep = bar("xp"), bar("rep")
	eq(xp.point[1] .. xp.point[3] .. xp.point[4] .. "," .. xp.point[5], "BOTTOMBOTTOM0,0", "centred at the very bottom")
	eq(rep:IsShown(), false, "reputation off by default")
	HB.SetOption("dbRep", true)
	eq(rep:IsShown(), true, "switched on")
	eq(rep.point[2] == xp and rep.point[1] .. rep.point[3] == "BOTTOMTOP", true, "on top of the XP bar")
	game({ faction = "Ironforge", level = 60, cap = 60 })
	fire("PLAYER_LEVEL_UP")
	eq(rep.point[2] == UIParent and rep.point[5] == 0, true, "the XP bar gone at the cap: at the very bottom")
end)

test("unlock mode at the level cap: the reputation bar back at the bottom when the XP bar hides again", function()
	game({ faction = "Ironforge", level = 60, cap = 60 })
	start()
	local xp, rep = bar("xp"), bar("rep")
	eq(rep.point[2], UIParent, "at the bottom with the XP bar hidden")
	HB.Unlock.Open()
	eq(xp:IsShown(), true, "the XP bar shown to be placed")
	eq(rep.point[2], xp, "the reputation bar on top of it")
	fire("UPDATE_FACTION")
	eq(rep.point[2], xp, "still on top after a repaint")
	HB.Unlock.Close()
	eq(xp:IsShown(), false, "hidden again")
	eq(rep.point[2] == UIParent and rep.point[5] == 0, true, "the reputation bar back at the very bottom")
end)

test("the action bars' default places start right above the bars at their default place", function()
	game({ faction = "Ironforge" })
	start({ modules = { databars = true, actionbars = true } }, { rep = false })
	local main, second = HaploBoxActionBarmain, HaploBoxActionBarbottomleft
	eq(main.point[1] .. main.point[5], "BOTTOM14", "the main bar right above the XP bar")
	HB.SetOption("dbRep", true)
	eq(main.point[5], 26, "and above the reputation bar on top of it")
	if second then eq(second.point[5] - main.point[5], 40, "the others stacked above as before") end
	game({ faction = "Ironforge", level = 60, cap = 60 })
	fire("PLAYER_LEVEL_UP")
	eq(main.point[5], 14, "XP bar gone at the cap: right above the reputation bar")
	HB.Unlock.Open()
	eq(main.point[5], 26, "unlock mode shows the hidden XP bar: the main bar above both")
	eq(bar("rep").point[2] == bar("xp") and bar("xp").point[5] == 0, true, "the reputation bar on the XP bar at the bottom: 0 to 24")
	eq(main.point[5] >= 24, true, "no overlap with the previews")
	HB.Unlock.Close()
	eq(main.point[5], 14, "closed: back right above the reputation bar")
	HB.Unlock.Open()
	HB.Test.UnlockMover("repbar").el.place(100, 500)
	HB.Unlock.Close()
	eq(main.point[5], 2, "the reputation bar moved away: at the bottom")
end)

test("without the XP and reputation bars part the action bars keep their place", function()
	start({ modules = { actionbars = true } })
	eq(HaploBoxActionBarmain.point[5], 160, "unchanged")
end)
