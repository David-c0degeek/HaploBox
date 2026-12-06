-- The owner's saved files, as the game wrote them (fixtures/savedvariables/README.md),
-- load with nothing lost: every value saved before login is still there after it.
-- Login may add defaults for settings the file does not hold yet.

local function copy(t)
	if type(t) ~= "table" then return t end
	local c = {}
	for k, v in pairs(t) do c[k] = copy(v) end
	return c
end

-- the saved values that are gone or changed after login
local function lost(before, after, path, out)
	if type(before) == "table" and type(after) == "table" then
		for k, v in pairs(before) do lost(v, after[k], path .. "." .. tostring(k), out) end
	elseif before ~= after then
		out[#out + 1] = path .. ": " .. tostring(before) .. " -> " .. tostring(after)
	end
	return out
end

local function loads(name, me, charFile)
	W.me = me
	HaploBoxDB, HaploBoxTeam, HaploBoxCharDB = nil, nil, nil
	assert(loadstring(FIXTURES[name]))()
	if charFile then assert(loadstring(FIXTURES[charFile]))() end
	local before = copy({ db = HaploBoxDB, team = HaploBoxTeam, char = HaploBoxCharDB })
	login(HaploBoxDB, HaploBoxTeam)
	local out = {}
	for _, l in ipairs(lost(before, { db = HaploBoxDB, team = HaploBoxTeam, char = HaploBoxCharDB }, "", {})) do
		-- parts on or off are the toon's own now: a switch a profile still held goes
		if not l:match("^%.db%.profiles%.[^.]+%.modules%.") then out[#out + 1] = l end
	end
	table.sort(out)
	eq(table.concat(out, "; "), "", name .. ": nothing lost")
end

test("the leader's saved file loads with nothing lost", function()
	loads("leader", "Toon One")
	eq(HB.IsLeaderName("Toon One"), true, "still the leader")
	eq(HB.RoleOf("Toon Two"), "healer", "roles kept")
end)

test("a follower's saved files load with nothing lost", function()
	loads("follower", "Toon Two", "follower-character")
	eq(#HaploBoxCharDB.clickBindings, 5, "click bindings kept")
end)
