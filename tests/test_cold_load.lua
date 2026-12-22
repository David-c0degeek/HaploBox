-- A part switched off does nothing at load: with every other part on, the file of
-- the part that is off creates no frame, installs no hook or script, registers no
-- event, adds no team frame row hook or row event, and the part makes no registry
-- call (events, callbacks, message kinds, /hb words).

-- The addon file a call comes from: the nearest file of a part on the stack (a frame
-- a part makes through a shared helper counts for the part), else the nearest addon file.
local function caller(partFiles)
	local first
	for level = 3, 40 do
		local info = debug.getinfo(level, "S")
		if not info then break end
		local file = info.source:match("^@(.+%.lua)$")
		if file and ADDON_SOURCE[file] then
			if partFiles[file] then return file end
			first = first or file
		end
	end
	return first
end

local KINDS = { "frames", "hooks", "scripts", "events", "rows" }
local FRAME_CALLS = { HookScript = "hooks", SetScript = "scripts", RegisterEvent = "events", RegisterUnitEvent = "events" }
local REGISTRY = { "RegisterEvent", "RegisterCallback", "RegisterComm", "RegisterSlash" }

-- Loads every file again, as /reload does, on WoW Forever with every part on except
-- offId, and returns what each file did ({ [file] = { frames = n, ... } }), the file
-- of each part, and the registry calls per part.
local function coldLoad(offId)
	local did, fileOf, partFiles, registry, starting = {}, {}, {}, {}, nil
	-- calls are counted per file, except those made while another part of that file starts
	local function count(f, kind)
		if not f or (starting and starting ~= offId and fileOf[starting] == f and fileOf[offId] == f) then return end
		did[f] = did[f] or {}
		did[f][kind] = (did[f][kind] or 0) + 1
	end
	local function note(kind) count(caller(partFiles), kind) end
	local function defined(fn) return debug.getinfo(fn, "S").source:match("^@(.+%.lua)$") end

	local create, hook = CreateFrame, hooksecurefunc
	local meta = getmetatable(UIParent)
	local index = meta.__index
	CreateFrame = function(...) note("frames") return create(...) end
	hooksecurefunc = function(...) note("hooks") return hook(...) end
	meta.__index = function(t, k)
		local v = index(t, k)
		local kind = FRAME_CALLS[k]
		if kind and type(v) == "function" then return function(...) note(kind) return v(...) end end
		return v
	end

	WOW_PROJECT_CAMELOT, WOW_PROJECT_ID = 5, 5
	Enum.BagIndex = { Keyring = -1, Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5 }
	Enum.BankType = { Character = 0, Account = 2 }
	clearEvents()
	W.timers = {}
	for _, name in ipairs(ADDON_FILES) do
		reloadAddonFile(name)
		if name == "Core.lua" then
			local newModule, wrapped = HaploBox.NewModule, false
			HaploBox.NewModule = function(id, def)
				fileOf[id] = debug.getinfo(2, "S").source:match("^@(.+)$")
				partFiles[fileOf[id]] = true
				local m = newModule(id, def)
				local Module = getmetatable(m)
				if not wrapped then   -- the registry methods every part shares
					wrapped = true
					for _, k in ipairs(REGISTRY) do
						local fn = Module[k]
						Module[k] = function(self, ...)
							registry[self.id] = (registry[self.id] or 0) + 1
							return fn(self, ...)
						end
					end
				end
				-- OnEnable is set on the part after it is declared: mark the part while it starts
				setmetatable(m, { __index = Module.__index, __newindex = function(t, k, v)
					if k == "OnEnable" then
						rawset(t, k, function(...)
							starting = id
							local r = { pcall(v, ...) }
							starting = nil
							if not r[1] then error(r[2], 0) end
							return unpack(r, 2)
						end)
					else rawset(t, k, v) end
				end })
				return m
			end
		elseif name == "Party.lua" then
			local addRowEvent = HaploBox.AddRowEvent
			HaploBox.AddRowEvent = function(...) note("rows") return addRowEvent(...) end
		end
	end
	HB = HaploBox
	local modules = {}
	for _, m in ipairs(HB.modules) do modules[m.id] = m.id ~= offId end
	party("Elya", "Nyra")
	login({ modules = modules }, standardTeam("Haplo"))
	for _, list in pairs(HB.RowHooks or {}) do
		for _, fn in ipairs(list) do count(defined(fn), "rows") end
	end
	for _, fn in ipairs(HB.Kit.Created) do count(defined(fn), "rows") end
	CreateFrame, hooksecurefunc, meta.__index = create, hook, index
	return did, fileOf, registry
end

local function summary(d)
	local out = {}
	for _, k in ipairs(KINDS) do out[#out + 1] = k .. " " .. ((d or {})[k] or 0) end
	return table.concat(out, ", ")
end

local ids = {}
for _, m in ipairs(HaploBox.modules) do ids[#ids + 1] = m.id end

for _, id in ipairs(ids) do
	test(id .. " switched off: its file and its registry calls do nothing at load", function()
		local did, fileOf, registry = coldLoad(id)
		local file = assert(fileOf[id], "the file of " .. id)
		local expect = {}
		for _, k in ipairs(KINDS) do expect[k] = 0 end
		eq(summary(did[file]), summary(expect), file)
		eq(registry[id] or 0, 0, "registry calls")
		for _, m in ipairs(HB.modules) do
			eq(m.enabled, m.id ~= id, m.id .. (m.id == id and " is off" or " started"))
		end
	end)
end

test("the check sees what a part that is on does", function()
	local did, _, registry = coldLoad("none")
	assert(((did["Party.lua"] or {}).frames or 0) > 0, "the team frame's frames are counted for its file")
	assert(((did["Party.lua"] or {}).scripts or 0) > 0, "and its scripts")
	assert(((did["Indicators.lua"] or {}).rows or 0) > 0, "row hooks count for the file that wrote them")
	assert(((did["ClickCast.lua"] or {}).rows or 0) > 0, "unit button hooks count for the file that wrote them")
	assert((registry.quests or 0) > 0, "registry calls count for their part")
end)

test("a reload runs each file by its path in the TOC, so files of one name in two folders stay apart", function()
	local seen = {}
	for _, name in ipairs(ADDON_FILES) do
		assert(not seen[name], name .. " listed twice")
		seen[name] = true
		assert(ADDON_SOURCE[name], name .. " has its source")
	end
	assert(seen["Skins/Professions.lua"], "a file in a folder is named with its folder")
end)
