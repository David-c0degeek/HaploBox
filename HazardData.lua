-- Hazard spells for Hazards.lua: harmful effects players get from standing in
-- something avoidable. Built for HaploBox from public game data (Wowhead Classic spell
-- pages, checked 2026-12-03: each leaves an aura with a duration on players in the
-- area, mostly periodic damage; Sand Trap is an instant hit with a lingering hit
-- penalty). Tune it in game with /hb hazards seen | add | ignore.
-- [scope][spellID] = { stack = true when more stacks should warn again }
-- scope 0: everywhere; any other number: that instance (GetInstanceInfo's instance ID).
HaploBox.HazardData = {
	[0] = {
		[17742] = {},   -- Cloud of Disease (Scholomance Diseased Ghoul; also AQ20 Silicate Feeder)
		[25989] = {},   -- Toxin (likely Viscidus, AQ40; instance not confirmed, so everywhere)
	},
	[90] = {            -- Gnomeregan
		[10341] = {},   -- Radiation Cloud (Irradiated Slime)
	},
	[309] = {           -- Zul'Gurub
		[23861] = {},   -- Poison Cloud (High Priest Venoxis)
	},
	[349] = {           -- Maraudon
		[21070] = {},   -- Noxious Cloud (Noxious Slime)
	},
	[409] = {           -- Molten Core
		[19717] = {},   -- Rain of Fire (Gehennas)
	},
	[509] = {           -- Ruins of Ahn'Qiraj
		[25656] = {},   -- Sand Trap (Kurinnaxx)
	},
	[531] = {           -- Temple of Ahn'Qiraj
		[25786] = {},   -- Toxic Vapors (Vem, Lord Kri)
	},
}
