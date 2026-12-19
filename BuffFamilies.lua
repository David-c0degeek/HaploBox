-- Buffs a team keeps up, by family (label: its name in the settings). A family counts as present on a member when any of
-- its spell IDs is on them: every rank, the group version, and the other members of an
-- exclusive set (one armour, aspect or aura at a time; any blessing). lines are rank
-- lists, lowest rank first, in the order a caster picks them; also are IDs that count
-- but are not cast on one member (group versions, Greater Blessings). self: only the
-- caster gets it. The order of the list is the order of the bits in the team's stats,
-- so it only grows at the end.
local HB = HaploBox

local FAMILIES = {
	{ key = "intellect", label = "Arcane Intellect", class = "MAGE", lines = { { 1459, 1460, 1461, 10156, 10157 } }, also = { 23028 } },
	{ key = "fortitude", label = "Power Word: Fortitude", class = "PRIEST", lines = { { 1243, 1244, 1245, 2791, 10937, 10938 } }, also = { 21562, 21564 } },
	{ key = "spirit", label = "Divine Spirit", class = "PRIEST", lines = { { 14752, 14818, 14819, 27841 } }, also = { 27681 } },
	{ key = "shadowProtection", label = "Shadow Protection", class = "PRIEST", lines = { { 976, 10957, 10958 } }, also = { 27683 } },
	{ key = "wild", label = "Mark of the Wild", class = "DRUID", lines = { { 1126, 5232, 6756, 5234, 8907, 9884, 9885 } }, also = { 21849, 21850 } },
	{ key = "thorns", label = "Thorns", class = "DRUID", lines = { { 467, 782, 1075, 8914, 9756, 9910 } } },
	{ key = "blessing", label = "A blessing", class = "PALADIN", lines = {
		{ 20217 },                                              -- Kings
		{ 19740, 19834, 19835, 19836, 19837, 19838, 25291 },    -- Might
		{ 19742, 19850, 19852, 19853, 19854, 25290 },           -- Wisdom
		{ 1038 },                                               -- Salvation
		{ 19977, 19978, 19979 },                                -- Light
		{ 20911, 20912, 20913, 20914 },                         -- Sanctuary
	}, also = { 25898, 25782, 25916, 25894, 25918, 25895, 25890, 25899 } },
	{ key = "mageArmor", label = "A mage armour", class = "MAGE", self = true, lines = {
		{ 6117, 22782, 22783 },           -- Mage Armor
		{ 7302, 7320, 10219, 10220 },     -- Ice Armor
		{ 168, 7300, 7301 },              -- Frost Armor
	} },
	{ key = "innerFire", label = "Inner Fire", class = "PRIEST", self = true, lines = { { 588, 7128, 602, 1006, 10951, 10952 } } },
	{ key = "demonArmor", label = "A warlock armour", class = "WARLOCK", self = true, lines = {
		{ 706, 1086, 11733, 11734, 11735 },   -- Demon Armor
		{ 687, 696 },                         -- Demon Skin
	} },
	{ key = "lightningShield", label = "Lightning Shield", class = "SHAMAN", self = true, lines = { { 324, 325, 905, 945, 8134, 10431, 10432 } } },
	{ key = "trueshot", label = "Trueshot Aura", class = "HUNTER", self = true, lines = { { 19506, 20905, 20906 } } },
	{ key = "battleShout", label = "Battle Shout", class = "WARRIOR", self = true, lines = { { 6673, 5242, 6192, 11549, 11550, 11551, 25289 } } },
	{ key = "aspect", label = "An aspect", class = "HUNTER", self = true, lines = {
		{ 13165, 14318, 14319, 14320, 14321, 14322, 25296 },   -- Hawk
		{ 13163 },                                             -- Monkey
		{ 20043, 20190 },                                      -- Wild
		{ 13161, 1299445, 1299446, 1299447 },                  -- Beast
		{ 5118 },                                              -- Cheetah
		{ 13159 },                                             -- Pack
	} },
	{ key = "paladinAura", label = "A paladin aura", class = "PALADIN", self = true, lines = {
		{ 465, 10290, 643, 10291, 1032, 10292, 10293 },   -- Devotion
		{ 7294, 10298, 10299, 10300, 10301 },             -- Retribution
		{ 19746 },                                        -- Concentration
		{ 20218 },                                        -- Sanctity
		{ 19876, 19895, 19896 },                          -- Shadow Resistance
		{ 19888, 19897, 19898 },                          -- Frost Resistance
		{ 19891, 19899, 19900 },                          -- Fire Resistance
	} },
}

local byID = {}
for i, family in ipairs(FAMILIES) do
	family.bit = 2 ^ (i - 1)
	for _, line in ipairs(family.lines) do
		for _, id in ipairs(line) do byID[id] = family end
	end
	for _, id in ipairs(family.also or {}) do byID[id] = family end
end

HB.BuffFamilies = FAMILIES

-- the family a buff's spell ID belongs to; nil for any other, a secret or no ID
function HB.BuffFamily(id)
	if HB.secret(id) or id == nil then return nil end
	return byID[id]
end

-- the spell this character casts for a family: the highest known rank of the first line
-- it knows; nil when it knows none or cannot read its spells
function HB.BuffCast(family)
	for _, line in ipairs(family.lines) do
		for i = #line, 1, -1 do
			if HB.SpellKnown(line[i]) then return line[i] end
		end
	end
	return nil
end

-- the families this character can cast, as bits in the list's order (0: none); only its
-- own class's are looked up; nil when its class cannot be read
function HB.BuffCasts()
	local class = HB.MyClass()
	if not class then return nil end
	local bits = 0
	for _, family in ipairs(FAMILIES) do
		if family.class == class and HB.BuffCast(family) then bits = bits + family.bit end
	end
	return bits
end
