-- Owner feedback fixes: no false "bags are full", sounds that can be tested.

C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end
C_Container.GetContainerNumFreeSlots = function(bag)
	W.bagReads = (W.bagReads or 0) + 1
	if bag == 0 then return W.free or 0, 0 end
	return 0, 0
end

local function full()
	for _, l in ipairs(W.printed) do if l:find("bags are full", 1, true) then return true end end
	return false
end

local function start()
	W.free = 10
	W.me = "Haplo"
	party("Elya")
	login({}, standardTeam("Haplo"))
	fire("BAG_UPDATE")
	advance(2)
	W.printed = {}
end

test("bags reading 0 for a moment are not full", function()
	start()
	W.free = 0
	fire("BAG_UPDATE")
	advance(1)
	W.free = 10
	fire("BAG_UPDATE")
	advance(3)
	eq(full(), false, "a blip says nothing")
end)

test("bags that stay full for 2 seconds are full", function()
	start()
	W.free = 0
	fire("BAG_UPDATE")
	advance(4)
	eq(full(), true, "told")
end)

test("0 free during a loading screen never counts", function()
	start()
	fire("PLAYER_LEAVING_WORLD")
	W.bagReads = 0
	W.free = 0
	fire("BAG_UPDATE")
	advance(10)
	eq(full(), false, "loading")
	eq(W.bagReads, 0, "no bag reads during the loading screen")
	W.free = 10
	fire("PLAYER_ENTERING_WORLD")
	advance(5)
	eq(full(), false, "after loading")
	eq(W.bagReads > 0, true, "read again after entering the world")
	W.free = 0
	fire("BAG_UPDATE")
	advance(4)
	eq(full(), true, "normal again: full bags are told")
end)

test("the old hazard sound paths move to file IDs; Test on an off sound says so", function()
	W.me = "Haplo"
	party("Elya")
	login({ sounds = { hazardSelf = "Sound\\Interface\\RaidWarning.ogg", hazardFollower = "Sound\\Interface\\AlarmClockWarning3.ogg" } }, standardTeam("Haplo"))
	eq(HB.db.sounds.hazardSelf, "file:567458", "mine")
	eq(HB.db.sounds.hazardFollower, "file:567399", "follower")
	W.sounds = {}
	HB.lastSound = {}
	HB.PlaySound("hazardSelf")
	eq(W.sounds[1], 567458, "plays the file ID")
end)
