-- Meter probe: shows what the damage meter and threat give, secrets included, and
-- never turns a secret into text in chat.

local function setup(db)
	W.secrets = { [987654321] = true, ["Elya-secret"] = true, [77.5] = true }
	C_DamageMeter = {
		IsDamageMeterAvailable = function() return true, nil end,
		GetCombatSessionFromType = function(kind, t)
			if t == 9 then return { combatSources = {}, totalAmount = 0 } end
			if t == 2 then return "nope" end
			return { totalAmount = 987654321, combatSources = {
				{ name = "Elya-secret", totalAmount = 987654321, amountPerSecond = 1234, classFilename = "PRIEST", isLocalPlayer = false },
				{ name = "Haplo", totalAmount = 500, amountPerSecond = 50, classFilename = "WARRIOR", isLocalPlayer = true },
			} }
		end,
	}
	UnitDetailedThreatSituation = function(u)
		if u == "player" then return true, 3, 100, 100, 5000 end
		if u == "party1" then return false, 1, 77.5, 80, 4000 end
	end
	W.me = "Haplo"
	party("Elya")
	login(db or {}, standardTeam("Haplo"))
end

local function printed(needle)
	for _, l in ipairs(W.printed) do if l:find(needle, 1, true) then return true end end
	return false
end

test("print says secret for secret values and shows plain ones", function()
	setup()
	SlashCmdList.HAPLOBOX("meterprobe print")
	eq(printed("damage meter available: true"), true, "available")
	eq(printed("damage: 2 sources, total secret (secret)"), true, "secret total")
	eq(printed("secret secret (1234/s) PRIEST name-secret total-secret"), true, "secret row")
	eq(printed("Haplo 500 (50/s) WARRIOR me"), true, "plain row")
	eq(printed("healing: no session (nope)"), true, "no session")
	eq(printed("deaths: empty (0 sources)"), true, "empty")
	eq(printed("threat player: tanking true status 3 100% value 5000"), true, "plain threat")
	eq(printed("threat party1: tanking false status 1 secret% value 4000 pct-secret"), true, "secret threat")
	for _, l in ipairs(W.printed) do eq(l:find("987654321", 1, true), nil, "no secret in chat") end
end)

test("the frame shows the values themselves", function()
	setup()
	SlashCmdList.HAPLOBOX("meterprobe")
	local found = false
	for _, r in ipairs(HB.MeterProbeRows()) do
		if r.fmt:find("name-secret", 1, true) then found = true end
	end
	eq(found, true, "row built")
	eq(HaploBoxMeterProbe.shown ~= false, true, "frame shown")
	local function shown(needle)
		for _, fs in ipairs(HB.MeterProbeLines()) do
			if fs.shown ~= false and type(fs.text) == "string" and fs.text:find(needle, 1, true) then return true end
		end
		return false
	end
	eq(shown("damage meter available: true, reason: nil"), true, "availability line, booleans and nil shown")
	eq(shown("threat player: tanking true status 3 100% value 5000"), true, "threat line")
	eq(shown("display error"), false, "no display errors")
	SlashCmdList.HAPLOBOX("meterprobe")
	eq(HaploBoxMeterProbe.shown, false, "toggled off")
end)

test("sources that cannot be inspected and a missing API are told apart", function()
	setup()
	C_DamageMeter.GetCombatSessionFromType = function(_, t) if t == 0 then return { combatSources = 5 } end error("x") end
	SlashCmdList.HAPLOBOX("meterprobe print")
	eq(printed("damage: sources cannot be inspected"), true, "not a table")
	eq(printed("healing: cannot read the session"), true, "call failed")
	C_DamageMeter = nil
	W.printed = {}
	SlashCmdList.HAPLOBOX("meterprobe print")
	eq(printed("damage meter: unavailable (no C_DamageMeter)"), true, "no API")
end)

test("module off: no command", function()
	setup({ modules = { meterprobe = false } })
	W.printed = {}
	SlashCmdList.HAPLOBOX("meterprobe print")
	eq(printed("damage meter"), false, "nothing")
end)

test("a session field that throws ends only that meter's lines", function()
	setup()
	C_DamageMeter.GetCombatSessionFromType = function(_, t)
		if t == 0 then return setmetatable({}, { __index = function() error("guarded") end }) end
		return { combatSources = {}, totalAmount = 0 }
	end
	SlashCmdList.HAPLOBOX("meterprobe print")
	eq(printed("damage: cannot be inspected (a field could not be read)"), true, "damage guarded")
	eq(printed("healing: empty (0 sources)"), true, "healing still read")
	eq(printed("threat player:"), true, "threat still read")
	eq(printed("in combat:"), true, "the rest still read")
end)

test("a secret threat status is shown as secret, not as nothing", function()
	setup()
	W.secrets[42] = true
	UnitDetailedThreatSituation = function(u) if u == "player" then return nil, 42, nil, nil, nil end end
	SlashCmdList.HAPLOBOX("meterprobe print")
	eq(printed("threat player: tanking nil status secret"), true, "redacted, not absent")
end)

test("a secret false reaches the frame unchanged", function()
	setup()
	SlashCmdList.HAPLOBOX("meterprobe")   -- shown: the lines exist
	local got = {}
	for _, fs in ipairs(HB.MeterProbeLines()) do
		fs.SetFormattedText = function(self, fmt, ...)
			if fmt:find("^threat party1") then got = { ... } end
			self.text = fmt
		end
	end
	W.secrets[false] = true
	SlashCmdList.HAPLOBOX("meterprobe")   -- hide
	SlashCmdList.HAPLOBOX("meterprobe")   -- show and paint again
	W.secrets[false] = nil
	eq(got[1], false, "the secret false itself, not a word")
	W.printed = {}
	W.secrets[false] = true
	SlashCmdList.HAPLOBOX("meterprobe print")
	W.secrets[false] = nil
	eq(printed("threat party1: tanking secret"), true, "chat still redacted")
end)
