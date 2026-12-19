-- Incoming heals and cast bars on the rows.

local function rowFor(unit)
	for i = 1, 10 do
		local r = _G["HaploBoxPartyRow" .. i]
		if r and r.unit == unit then return r end
	end
	error("no row for " .. unit)
end

local function setup()
	party("Elya", "Nyra")
	login({}, standardTeam("Haplo"))
	return rowFor("party1")
end

-- ---------------------------------------------------------------- incoming heals
test("incoming heals: a bar from the end of the health fill, as wide as the health bar, clipped", function()
	local r = setup()
	W.incoming = { party1 = 30 }
	fire("UNIT_HEAL_PREDICTION", "party1")
	eq(r.incoming.shown, true, "shown")
	eq(r.incoming.value, 30, "the incoming amount, not health + incoming")
	eq(r.incoming.max, 100, "against the maximum health")
	local fill = r.health:GetStatusBarTexture()
	eq(r.incoming.points.TOPLEFT[2], fill, "starts at the fill's end")
	eq(r.incoming.points.TOPLEFT[3], "TOPRIGHT", "its right edge")
	local holder = r.incoming:GetParent()
	eq(holder.clipsChildren, true, "past full health is cut off")
	eq(r.health.back:GetParent(), holder, "the health background sits under the incoming bar")
	eq(r.incoming:GetFrameLevel() < r.health:GetFrameLevel(), true, "under the health bar and its text")
	r.health:SetSize(150, 20)
	for _, fn in ipairs(r.health.hooks.OnSizeChanged) do fn(r.health, 150, 20) end
	eq(r.incoming.width, 150, "as wide as the health bar")
end)

test("secret incoming heals and maximum health go to the bar as they are", function()
	local r = setup()
	W.incoming = { party1 = 31 }
	W.secrets = { [31] = true, [100] = true }
	fire("UNIT_HEAL_PREDICTION", "party1")
	eq(r.incoming.shown, true, "a secret amount still shows")
	eq(r.incoming.value, 31, "passed on, not read")
	eq(r.incoming.max, 100, "secret maximum passed on")
	W.secrets = nil
	W.incoming.party1 = nil
	fire("UNIT_HEAL_PREDICTION", "party1")
	eq(r.incoming.shown, false, "no number: nothing")
	W.incoming.party1 = 30
	local api = UnitGetIncomingHeals
	UnitGetIncomingHeals = nil
	fire("UNIT_HEAL_PREDICTION", "party1")
	eq(r.incoming.shown, false, "client without the API")
	UnitGetIncomingHeals = api
end)

test("restricted alive or online state shows no prediction", function()
	local r = setup()
	W.incoming = { party1 = 30 }
	local dead, online = UnitIsDeadOrGhost, UnitIsConnected
	local hidden = {}
	W.secrets = { [hidden] = true }
	UnitIsDeadOrGhost = function() return hidden end
	fire("UNIT_HEAL_PREDICTION", "party1")
	eq(r.incoming.shown, false, "restricted dead state")
	UnitIsDeadOrGhost = dead
	UnitIsConnected = function() return hidden end
	fire("UNIT_HEAL_PREDICTION", "party1")
	eq(r.incoming.shown, false, "restricted online state")
	UnitIsConnected = online
	W.secrets = nil
end)

test("a member removed from the team stops its cast bar", function()
	setup()
	local nyra = rowFor("party2")
	local now = W.now * 1000
	W.casts = { party2 = { "Heal", now, now + 3000 } }
	fire("UNIT_SPELLCAST_START", "party2")
	-- Nyra leaves the team and the group: her row goes
	HaploBoxTeam.order = { "Haplo", "Elya" }
	HaploBoxTeam.roles.Nyra = nil
	W.units.party2 = nil
	HB.LayoutPartyFrame()
	eq(nyra.shown, false, "row hidden")
	eq(nyra.cast.scripts.OnUpdate, nil, "cast updates stopped on removal")
	eq(nyra.cast.shown, false, "cast hidden")
	W.casts = nil
end)

test("predictions clear on death, and the setting turns them off", function()
	local r = setup()
	W.incoming = { party1 = 30 }
	fire("UNIT_HEAL_PREDICTION", "party1")
	local dead = UnitIsDeadOrGhost
	UnitIsDeadOrGhost = function(u) return u == "party1" end
	fire("UNIT_HEALTH", "party1")
	eq(r.incoming.shown, false, "dead")
	UnitIsDeadOrGhost = dead
	HB.SetOption("teamHealPrediction", false)
	fire("UNIT_HEAL_PREDICTION", "party1")
	eq(r.incoming.shown, false, "off")
end)

-- ---------------------------------------------------------------- cast bar
test("a cast fills the bar and disappears when it ends", function()
	local r = setup()
	local now = W.now * 1000
	W.casts = { party1 = { "Frostbolt", now, now + 2000 } }
	fire("UNIT_SPELLCAST_START", "party1")
	eq(r.cast.shown, true, "shown")
	advance(1)
	r.cast.scripts.OnUpdate(r.cast)
	assert(math.abs(r.cast.value - 0.5) < 0.01, "half way: " .. tostring(r.cast.value))
	W.casts.party1 = nil
	fire("UNIT_SPELLCAST_STOP", "party1")
	eq(r.cast.shown, false, "stopped")
	eq(r.cast.scripts.OnUpdate, nil, "no more updates")
end)

test("a channel drains, and an interrupted or expired cast leaves nothing behind", function()
	local r = setup()
	local now = W.now * 1000
	W.channels = { party1 = { "Arcane Missiles", now, now + 4000 } }
	fire("UNIT_SPELLCAST_CHANNEL_START", "party1")
	advance(1)
	r.cast.scripts.OnUpdate(r.cast)
	assert(math.abs(r.cast.value - 0.75) < 0.01, "drains: " .. tostring(r.cast.value))
	W.channels.party1 = nil
	fire("UNIT_SPELLCAST_INTERRUPTED", "party1")
	eq(r.cast.shown, false, "interrupted")
	W.casts = { party1 = { "Heal", now, now + 2500 } }
	fire("UNIT_SPELLCAST_START", "party1")
	advance(5)  -- no STOP event arrives
	r.cast.scripts.OnUpdate(r.cast)
	eq(r.cast.shown, false, "past its end")
end)

test("secret cast timing with no duration from the game shows no bar", function()
	local r = setup()
	W.casts = { party1 = { "Frostbolt", 1234567, 1236567 } }
	W.secrets = { [1236567] = true }
	fire("UNIT_SPELLCAST_START", "party1")
	eq(r.cast.shown, false, "unknown timing stays unknown")
end)

-- ---------------------------------------------------------------- stale rows
test("a stale row in combat drops every indicator at once", function()
	local r = setup()
	local now = W.now * 1000
	W.incoming = { party1 = 30 }
	W.casts = { party1 = { "Frostbolt", now, now + 2000 } }
	fire("UNIT_HEAL_PREDICTION", "party1")
	fire("UNIT_SPELLCAST_START", "party1")
	W.combat = true
	W.units.party1 = "Mallory"  -- someone else took the token in combat
	fire("GROUP_ROSTER_UPDATE")
	eq(r.stale, true, "row is stale")
	eq(r.incoming.shown, false, "prediction gone")
	eq(r.cast.shown, false, "cast gone")
	eq(r.cast.scripts.OnUpdate, nil, "cast updates stopped")
	fire("UNIT_HEAL_PREDICTION", "party1")
	eq(r.incoming.shown, false, "no updates for a stale row")
	W.combat = false
end)
