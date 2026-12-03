-- Hazard spells for Hazards.lua: harmful effects players get from standing in
-- something avoidable. Built for HaploBox from public game data; tune it in game with
-- /hb hazards seen | add | ignore.
-- [scope][spellID] = { stack = true when more stacks should warn again }
-- scope 0: everywhere; any other number: that instance (GetInstanceInfo's instance ID).
HaploBox.HazardData = {
	[0] = {},
}
