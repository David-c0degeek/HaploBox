-- Buff families by spell ID, what this character can cast, and the team's report of it.

local function family(key)
	for _, f in ipairs(HB.BuffFamilies) do if f.key == key then return f end end
	error("no family " .. key)
end

test("a family counts every rank, the group version, the exclusive members and any blessing", function()
	login({}, standardTeam("Haplo"))
	eq(HB.BuffFamily(1459).key, "intellect", "Arcane Intellect rank 1")
	eq(HB.BuffFamily(10157).key, "intellect", "rank 5")
	eq(HB.BuffFamily(23028).key, "intellect", "Arcane Brilliance")
	eq(HB.BuffFamily(21564).key, "fortitude", "Prayer of Fortitude")
	eq(HB.BuffFamily(10220).key, "mageArmor", "Ice Armor counts for the mage armours")
	eq(HB.BuffFamily(168).key, "mageArmor", "Frost Armor too")
	eq(HB.BuffFamily(25898).key, "blessing", "Greater Blessing of Kings")
	eq(HB.BuffFamily(19838).key, "blessing", "Blessing of Might")
	eq(HB.BuffFamily(1299447).key, "aspect", "this server's Aspect of the Beast rank")
	eq(HB.BuffFamily(133), nil, "Fireball: none")
	eq(HB.BuffFamily(nil), nil, "no ID")
	W.secrets = { [10157] = true }
	eq(HB.BuffFamily(10157), nil, "a secret ID: none")
	W.secrets = nil
end)

test("each family's trainer ranks are all in the family", function()
	login({}, standardTeam("Haplo"))
	-- every trainer spell that requires a family's spell, followed to its end, stays in that family
	local nextOf = {}
	for _, class in ipairs({ "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
		for _, spells in pairs(HB.Training.Spells(class, "Alliance", 1) or {}) do
			for _, s in ipairs(spells) do
				for _, r in ipairs(s.requiredIds or {}) do
					nextOf[r] = nextOf[r] or {}
					table.insert(nextOf[r], s.id)
				end
			end
		end
		for _, spells in pairs(HB.Training.Spells(class, "Horde", 2) or {}) do
			for _, s in ipairs(spells) do
				for _, r in ipairs(s.requiredIds or {}) do
					nextOf[r] = nextOf[r] or {}
					table.insert(nextOf[r], s.id)
				end
			end
		end
	end
	local checked = 0
	for _, f in ipairs(HB.BuffFamilies) do
		for _, line in ipairs(f.lines) do
			local todo = { line[1] }
			while #todo > 0 do
				local id = table.remove(todo)
				for _, n in ipairs(nextOf[id] or {}) do
					checked = checked + 1
					eq(HB.BuffFamily(n) and HB.BuffFamily(n).key, f.key, f.key .. ": trainer spell " .. n .. " after " .. id)
					todo[#todo + 1] = n
				end
			end
		end
	end
	eq(checked > 40, true, "the trainer data was read")
end)

test("the spell cast for a family: the highest known rank of the first line known", function()
	login({}, standardTeam("Haplo"))
	W.known = { [1459] = true, [1460] = true }
	eq(HB.BuffCast(family("intellect")), 1460, "rank 2")
	W.known = { [168] = true, [7300] = true, [7302] = true }
	eq(HB.BuffCast(family("mageArmor")), 7302, "Ice Armor before Frost Armor")
	W.known[22782] = true
	eq(HB.BuffCast(family("mageArmor")), 22782, "Mage Armor first, any rank known")
	W.known = { [19740] = true, [20217] = true }
	eq(HB.BuffCast(family("blessing")), 20217, "Kings first")
	eq(HB.BuffCast(family("fortitude")), nil, "not a priest")
	W.known = nil
end)

test("what each toon can cast of its class goes to the team as bits; 0 is a report of none, out-of-range bits are dropped", function()
	login({}, standardTeam("Haplo"))
	party("Elya", "Nyra")
	W.known = { [1459] = true, [6117] = true, [1243] = true }   -- Fortitude: another class's, not looked up
	fire("SPELLS_CHANGED")
	advance(2)
	local sent = sentMatching("^S|")
	local want = family("intellect").bit + family("mageArmor").bit
	assert(#sent > 0 and sent[#sent].msg:find("|" .. want .. "|[^|]*$"), "my casts in my stats: " .. tostring(sent[#sent] and sent[#sent].msg))
	W.known = {}
	fire("SPELLS_CHANGED")
	advance(2)
	sent = sentMatching("^S|")
	assert(sent[#sent].msg:find("|0|[^|]*$"), "none: 0, not empty: " .. sent[#sent].msg)
	W.known = nil
	local function statsOf(name) return HB.stats[HB.Norm(name)] end
	addon("Elya", "S|" .. ("|"):rep(16) .. "5")
	eq(statsOf("Elya").buffs, 5, "Elya's bits")
	addon("Elya", "S|" .. ("|"):rep(16) .. "0")
	eq(statsOf("Elya").buffs, 0, "none")
	addon("Elya", "S|" .. ("|"):rep(16))
	eq(statsOf("Elya").buffs, nil, "no report")
	addon("Elya", "S|" .. ("|"):rep(16) .. tostring(2 ^ #HB.BuffFamilies))
	eq(statsOf("Elya").buffs, nil, "a bit beyond the families")
end)

test("the aura reader keeps each buff's spell ID; a secret ID is not known, the rest of the read stays", function()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	W.auras = { party1 = { HELPFUL = { { name = "Arcane Intellect", icon = 1, duration = 0, expirationTime = 0, spellId = 10157 } } } }
	local list = HB.ReadAuras("party1", "HELPFUL")
	eq(list[1].spellId, 10157, "kept")
	eq(HB.BuffFamily(list[1].spellId).key, "intellect", "its family")
	W.secrets = { [10157] = true }
	list = HB.ReadAuras("party1", "HELPFUL")
	eq(list[1].name, "Arcane Intellect", "the rest of the read kept")
	eq(list[1].spellId, nil, "a secret ID: not known")
	W.auras, W.secrets = nil, nil
end)
