-- Profiles: named sets of settings and positions, picked per character or by role.

local P
local function said(pat)
	for _, line in ipairs(W.printed or {}) do
		if tostring(line):find(pat) then return true end
	end
	return false
end
local function start(db, team)
	login(db or {}, team or standardTeam("Haplo"))
	P = HB.Profiles
end

test("the saved settings are the profile Default: a first run keeps every value", function()
	start({ teamW = 300, styleAccent = "class", partyPos = { "TOPLEFT", "BOTTOMLEFT", 10, 20 }, modules = { tooltips = false } })
	eq(HB.db, HaploBoxDB, "the settings stay where they were")
	eq(P.Active(), "Default", "Default")
	eq(HB.layout.teamW, 300, "size")
	eq(HB.db.styleAccent, "class", "accent")
	eq(HB.layout.partyPos[3], 10, "position")
	eq(HB.GetModule("tooltips").enabled, false, "part switch")
end)

test("a new profile is a separate copy; the saved settings stay in place", function()
	start({ teamHotNames = "30", teamW = 300 })
	eq(P.New("Healer"), "Healer", "made")
	eq(P.Pick("Healer"), "Healer", "picked")
	eq(P.Active(), "Healer", "in use")
	assert(said("profile .*Healer"), "said so")
	eq(HB.db.teamHotNames, "30", "copied")
	HB.SetOption("styleAccent", "class")
	HB.SetOption("teamHotNames", "48")
	eq(HaploBoxDB.teamHotNames, "30", "Default untouched")
	eq(HaploBoxDB.styleAccent, "teal", "Default untouched")
	eq(HB.layout.teamW, 300, "the window's layout, whatever the profile")
	HB.layout.teamW = 500
	P.Pick(nil)
	eq(P.Active(), "Default", "automatic again")
	eq(HB.db.teamHotNames, "30", "Default's own")
	eq(HB.layout.teamW, 500, "the layout stays with the window")
	P.Pick("Healer")
	eq(HB.db.teamHotNames, "48", "Healer's own")
end)

test("which profile: own pick, then leader (leading or main window), then the team role", function()
	W.screenW = 1280
	party("Elya", "Nyra")
	start({ mainWindowWidth = 1600 })
	P.New("Lead") P.New("Tank") P.New("Heal")
	P.Assign("tank", "Tank")
	eq(P.Active(), "Default", "leading, and no leader profile yet")
	eq(select(2, P.Active()), "leader", "why")
	P.Assign("leader", "Lead")
	eq(P.Active(), "Lead", "the leader profile")
	HB.SetLeaderName("Elya")
	eq(P.Active(), "Tank", "no longer leading: the tank's")
	W.screenW = 2560
	fire("DISPLAY_SIZE_CHANGED")
	eq(P.Active(), "Lead", "the main window uses the leader profile")
	eq(select(2, P.Active()), "main window", "why")
	P.SetMainWindowWidth(0)
	eq(P.Active(), "Tank", "main window check off")
	eq(P.SetMainWindowWidth(1000), nil, "only the listed widths")
	P.Pick("Heal")
	eq(P.Active(), "Heal", "own pick first")
	eq(select(2, P.Active()), "picked", "why")
	P.Pick(nil)
	eq(P.Active(), "Tank", "back to the role")
	eq(P.Assign("boss", "Heal"), nil, "unknown role")
	eq(P.Pick("Nope"), nil, "unknown profile")
end)

test("in combat the switch waits for the end of combat", function()
	start()
	P.New("B")
	W.combat = true
	P.Pick("B")
	eq(P.Active(), "Default", "not in combat")
	eq(P.Waiting(), true, "waiting")
	eq(P.New("C"), nil, "no changes in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(P.Active(), "B", "after combat")
	eq(P.Waiting(), false, "done")
end)

test("parts on or off are the toon's own: the same in every profile, a switch never asks for a reload", function()
	local key = HB.Norm(HB.UnitIdent("player"))
	start({ modules = { tooltips = false }, profiles = { Lean = { modules = { tooltips = true } } }, profilePin = { [key] = "Lean" } })
	eq(P.Active(), "Lean", "picked at load")
	eq(HB.GetModule("tooltips").enabled, false, "the toon's switch, not one left in a profile")
	eq(rawget(HaploBoxDB.profiles.Lean, "modules"), nil, "a profile holds none")
	HB.SetModuleOn("lead", false)
	P.Pick(nil)
	eq(P.Active(), "Default", "switched")
	eq(HB.IsModuleOn("lead"), false, "the switch made in the other profile holds here too")
	W.printed = {}
	P.Pick("Lean")
	assert(not said("/reload"), "a profile switch never asks for a reload")
end)

test("account things are the same in every profile and never in a profile", function()
	start({ profileShareLastId = 7, spellMacros = { Haplo = {} } })
	P.New("B")
	P.Pick("B")
	eq(HB.db.profileShareLastId, 7, "read from the account")
	HB.db.profileShareLastId = 9
	eq(HaploBoxDB.profileShareLastId, 9, "written to the account")
	eq(rawget(HB.db, "profileShareLastId"), nil, "not in the profile")
	eq(HB.db.spellMacros, HaploBoxDB.spellMacros, "spell macros too")
	assert(not P.Export():find("profileShareLastId"), "not exported")
end)

test("the team frame view belongs to the account: no profile carries, copies or resets it", function()
	start({ profiles = { Old = { teamFrameView = "main", teamView = "main" } } })
	eq(HB.db.teamFrameView, "role", "the default, by role")
	HB.SetOption("teamFrameView", "simple")
	P.Pick("Old")
	eq(HB.db.teamFrameView, "simple", "a profile switch keeps it; a value saved inside a profile is never read")
	eq(rawget(HB.db, "teamFrameView"), nil, "not in the profile")
	P.New("B")
	P.Pick("B")
	eq(HB.db.teamFrameView, "simple", "a new profile too")
	assert(not P.Export():find("teamFrameView"), "not exported")
	eq(P.Content("B").teamFrameView, nil, "not in a profile's content (sharing)")
	eq(P.Clean({ teamFrameView = "mini" }).teamFrameView, nil, "a checked copy leaves it out")
	P.Put("B", { teamFrameView = "mini", teamHotNames = "30" })
	eq(HB.db.teamFrameView, "simple", "put content never writes it")
	eq(HB.db.teamHotNames, "30", "the rest of the content is put in")
	P.Put("D", { teamFrameView = "mini", teamHotNames = "25" })
	eq(HaploBoxDB.profiles.D.teamFrameView, nil, "a new profile from put content never stores it")
	P.Pick("D")
	eq(HB.db.teamFrameView, "simple", "and reads this account's value")
	P.Pick("B")
	eq(P.Import("HB1:teamFrameView=s:mini", "C"), "C", "imported")
	P.Pick("C")
	eq(HB.db.teamFrameView, "simple", "an import never writes it")
	eq(P.CopyFrom("Default"), "C", "copied")
	eq(HB.db.teamFrameView, "simple", "a copy never writes it")
	P.Reset()
	eq(HB.db.teamFrameView, "simple", "a reset keeps it")
	eq(HaploBoxDB.teamFrameView, "simple", "saved once, for the account")
end)

test("rename, delete, reset and copy keep picks and roles pointing right", function()
	start({ teamHotNames = "30" })
	P.New("A")
	P.Assign("tank", "A")
	P.Pick("A")
	eq(P.Rename("A", "Tanky"), "Tanky", "renamed")
	eq(P.Active(), "Tanky", "still in use")
	eq(P.For("tank"), "Tanky", "role follows")
	eq(P.Picked(), "Tanky", "pick follows")
	eq(P.Rename("Default", "X"), nil, "Default keeps its name")
	eq(P.New("default"), nil, "taken")
	eq(P.New("tanky"), nil, "taken, any case")
	eq(P.New("Auto"), nil, "auto is the slash word for automatic")
	eq(P.New("list"), nil, "list too")
	eq(select(2, P.Import("HB1:teamW=n:1", "AUTO")), "that name is taken", "also on import")
	eq(P.New("  "), nil, "empty")
	eq(P.New(("x"):rep(33)), nil, "too long")
	HB.SetOption("teamHotNames", "40")
	HB.SetOption("styleAccent", "class")
	eq(P.CopyFrom("Tanky"), nil, "not from itself")
	eq(P.CopyFrom("Default"), "Tanky", "copied")
	eq(HB.db.teamHotNames, "30", "from Default")
	eq(HB.db.styleAccent, "teal", "all of it")
	HB.SetOption("teamHotNames", "40")
	P.Reset()
	eq(HB.db.teamHotNames, "", "reset")
	eq(HB.db.styleFont, "fira", "defaults back")
	eq(P.Delete("Default"), nil, "Default stays")
	eq(P.Delete("Tanky"), "Tanky", "deleted")
	eq(P.Active(), "Default", "back to Default")
	eq(P.For("tank"), nil, "role cleared")
	eq(HaploBoxDB.teamHotNames, "30", "Default untouched by all of it")
end)

test("a profile string carries the profile and nothing else", function()
	start({
		teamW = 310, styleAccent = "class", partyPos = { "TOPLEFT", "BOTTOMLEFT", 12.5, -40 },
		teamBuffsPos = { 400, 500 }, sounds = { followOn = false, whisperIn = 1234 },
		modules = { nodes = false }, teamHotNames = "Renew; Earth Shield", profileShareLastId = 3,
	})
	local s = P.Export()
	assert(s:match("^HB1:"), "marked")
	assert(not s:find("[|%s]"), "no pipes or spaces: " .. s)
	assert(not s:find("profileShareLastId"), "no account things")
	eq(P.Import(s, "Copy"), "Copy", "imported")
	P.Pick("Copy")
	eq(HB.layout.teamW, 310, "size")
	eq(HB.db.styleAccent, "class", "accent")
	eq(HB.layout.partyPos[3], 12.5, "x")
	eq(HB.layout.partyPos[4], -40, "y")
	eq(HB.layout.teamBuffsPos[1], 400, "aura window")
	eq(HB.db.sounds.followOn, false, "sound off")
	eq(HB.db.sounds.whisperIn, 1234, "sound id")
	assert(not s:find("modules"), "no part switches: they are the toon's own")
	eq(HB.db.teamHotNames, "Renew; Earth Shield", "text")
	eq(P.Export(), s, "the same string again")
end)

test("a bad profile string is refused; bad values in it are left out", function()
	start()
	eq(select(2, P.Import("hello", "X")), "not a HaploBox profile string", "not ours")
	eq(select(2, P.Import(("x"):rep(20000), "X")), "too long", "too long")
	eq(select(2, P.Import("HB1:" .. ("a=b:1;"):rep(600), "X")), "too long", "too many entries")
	eq(select(2, P.Import("HB1:teamW=q:1", "X")), "damaged", "unknown type")
	eq(select(2, P.Import("HB1:teamW=n:abc", "X")), "damaged", "not a number")
	eq(select(2, P.Import("HB1:a.b.c.d=b:1", "X")), "damaged", "too deep")
	eq(select(2, P.Import("HB1:teamClassColors=b:yes", "X")), "damaged", "a yes/no is 1 or 0")
	eq(select(2, P.Import("HB1:teamW=n:1", "Default")), "that name is taken", "name")
	eq(P.Import("HB1:teamW=n:1e999;styleAccent=s:pink;teamShowGold=s:yes;autoFFA=b:1;profileShareLastId=n:99;"
		.. "profilePin.x=s:y;partyPos.1=s:NOWHERE;teamRowH=n:40;teamHotNames=s:40;sounds.followOn=s:a%7Cb", "X"), "X", "imported")
	local t = HaploBoxDB.profiles.X
	eq(t.teamW, nil, "infinite size left out")
	eq(t.styleAccent, nil, "unknown choice left out")
	eq(t.teamShowGold, nil, "wrong type left out")
	eq(t.autoFFA, true, "good value kept")
	eq(t.profileShareLastId, nil, "account thing left out")
	eq(t.profilePin, nil, "picks left out")
	eq(t.partyPos, nil, "positions left out")
	eq(t.teamRowH, nil, "frame sizes left out: they belong to the layouts")
	eq(t.teamHotNames, "40", "good value kept")
	eq(t.sounds.followOn, "ab", "no pipes in text")
	eq(HaploBoxDB.profileShareLastId, nil, "account untouched")
end)

test("a switch does what each changed setting does when set by hand, and only for changed ones", function()
	local told = {}
	HB.NewModule("probe", { OnEnable = function(m)
		m:RegisterCallback("SettingChanged", function(key, value, switching)
			told[#told + 1] = key .. "=" .. tostring(value) .. (switching and " switching" or "")
		end)
	end })
	start({ teamSendHeals = true, nodeShare = true, castAssist = true, modules = { nodes = true } })
	P.New("Quiet")
	HaploBoxDB.profiles.Quiet.teamSendHeals = false
	HaploBoxDB.profiles.Quiet.nodeShare = false
	local calls = {}
	local function spy(name) HB[name] = function() calls[name] = (calls[name] or 0) + 1 end end
	spy("UpdateCastButtons") spy("ApplyRoles")
	P.Pick("Quiet")
	table.sort(told)
	eq(table.concat(told, ", "), "nodeShare=false switching, teamSendHeals=false switching", "the parts are told each changed setting once")
	eq(calls.ApplyRoles, nil, "unchanged setting: nothing")
	eq(calls.UpdateCastButtons, 1, "the redraw only")
end)

test("a switch that changes a team frame setting lays the frame out once", function()
	start({ teamShowXP = true })
	P.New("NoXP")
	HaploBoxDB.profiles.NoXP.teamShowXP = false
	local layouts, real = 0, HB.LayoutPartyFrame
	HB.LayoutPartyFrame = function(...) layouts = layouts + 1 return real(...) end
	P.Pick("NoXP")
	eq(HB.db.teamShowXP, false, "switched")
	eq(layouts, 1, "laid out once, by the redraw after the switch")
	HB.SetOption("teamShowXP", true)
	eq(layouts, 2, "set by hand: laid out at once")
end)

test("a switch that changes the accent applies the look once; set by hand, at once", function()
	start({ styleAccent = "teal" })
	P.New("Class")
	HaploBoxDB.profiles.Class.styleAccent = "class"
	local applies, real = 0, HB.Style.Apply
	HB.Style.Apply = function(...) applies = applies + 1 return real(...) end
	P.Pick("Class")
	eq(applies, 1, "once, by the redraw after the switch")
	HB.SetOption("styleAccent", "teal")
	eq(applies, 2, "set by hand")
	HB.Style.Apply = real
end)

test("a changed setting reaches only the parts that run", function()
	local calls = { on = 0, off = 0 }
	for id in pairs(calls) do
		HB.NewModule("probe" .. id, { OnEnable = function(m)
			m:RegisterCallback("SettingChanged", function() calls[id] = calls[id] + 1 end)
		end })
	end
	start({ nodeShare = true, modules = { probeoff = false } })
	HB.SetOption("nodeShare", false)
	eq(calls.on, 1, "a part that runs is asked")
	eq(calls.off, 0, "a part that is off is not asked")
end)

test("copying into or resetting the profile in use keeps the parts as they are", function()
	start({ modules = { tooltips = false } })
	P.New("B")
	P.CopyFrom("B")
	eq(HB.IsModuleOn("tooltips"), false, "copy: the toon's switch stays")
	P.Reset()
	eq(HB.IsModuleOn("tooltips"), false, "reset: still")
	assert(not said("/reload"), "no reload notice")
end)

local function choose(key, value)
	local d = HB.Test.SettingControls[key][1]
	d.scripts.OnClick(d)
	local menu = HB.UI.OpenMenu()
	assert(menu, key .. ": the list opens")
	for _, row in ipairs(menu.rows) do
		if row:IsShown() and row.value == value then row.scripts.OnClick(row) return end
	end
	error(key .. ": no " .. tostring(value) .. " in the list")
end
local function click(key) local b = HB.Test.SettingControls[key][1] b.scripts.OnClick(b) end

test("the Profiles page makes, picks, assigns, deletes and shares profiles", function()
	start()
	HB.OpenOptions("profiles")
	local C = HB.Test.SettingControls
	C["profile:name"][1]:SetText("Healer")
	click("profile:new")
	assert(HaploBoxDB.profiles.Healer, "made")
	choose("profile:pick", "Healer")
	eq(P.Active(), "Healer", "picked from the list")
	choose("profile:role:tank", "Healer")
	eq(P.For("tank"), "Healer", "assigned to the tank role")
	choose("profile:width", 0)
	eq(P.MainWindowWidth(), 0, "main window check off")
	click("profile:delete")
	eq(P.Active(), "Healer", "the first click only asks")
	click("profile:delete")
	eq(P.Active(), "Default", "deleted")
	eq(HaploBoxDB.profiles.Healer, nil, "gone")
	click("profile:export")
	local box = C["profile:string"][1]
	assert(box:GetText():match("^HB1:"), "exported into the box")
	C["profile:name"][1]:SetText("Copy")
	click("profile:import")
	assert(HaploBoxDB.profiles.Copy, "imported")
	box:SetText("junk")
	C["profile:name"][1]:SetText("Other")
	click("profile:import")
	assert(C["profile:message"][1]:GetText():find("not a HaploBox profile string"), "the reason shows")
	HB.SetOption("teamHotNames", "40")
	choose("profile:copyfrom", "Copy")
	click("profile:copy")
	click("profile:copy")
	eq(HB.db.teamHotNames, "", "copied into the one in use")
	choose("profile:pick", "auto")
	eq(P.Picked(), nil, "automatic again")
end)

test("a second click on Delete does nothing to a profile that came into use after the first", function()
	start()
	P.New("A") P.New("B")
	P.Pick("A")
	HB.OpenOptions("profiles")
	click("profile:delete")
	P.Pick("B")
	click("profile:delete")
	eq(P.Active(), "B", "still B")
	assert(HaploBoxDB.profiles.B and HaploBoxDB.profiles.A, "both kept; it asks again")
	click("profile:delete")
	eq(HaploBoxDB.profiles.B, nil, "a second click for B deletes B")
	assert(HaploBoxDB.profiles.A, "A kept")
end)

test("a character that leads uses the leading profile of its role, else the leader profile", function()
	W.screenW = 1280
	party("Elya", "Nyra")
	start({ mainWindowWidth = 1600 })  -- Haplo leads and is the tank
	P.New("Lead") P.New("LeadHeal") P.New("Heal")
	P.Assign("leader", "Lead")
	P.Assign("healer", "Heal")
	P.Assign("lead:healer", "LeadHeal")
	eq(P.Active(), "Lead", "a leading tank with no leading-tank profile: the leader profile")
	P.Assign("lead:tank", "Default")
	eq(P.Active(), "Default", "Default can be picked on purpose")
	P.Assign("lead:tank", nil)
	eq(P.Active(), "Lead", "not set: the leader profile again")
	HB.SetMyRole("healer")
	eq(P.Active(), "LeadHeal", "a leading healer: its own")
	HB.SetLeaderName("Elya")
	eq(P.Active(), "Heal", "not leading: the healer profile")
	W.screenW = 2560
	fire("DISPLAY_SIZE_CHANGED")
	eq(P.Active(), "LeadHeal", "the main window counts as leading")
	P.New("same")
	HB.OpenOptions("profiles")
	choose("profile:role:lead:healer", "same")
	eq(P.For("lead:healer"), "same", "a profile named same is a profile")
	choose("profile:role:lead:healer", false)
	eq(P.For("lead:healer"), nil, "same as Leader from the page")
	eq(P.Active(), "Lead", "so the leader profile")
end)

test("the first time, each role gets its own profile, a copy of Default", function()
	start({ teamW = 300, profilesSeeded = false })
	for _, n in ipairs({ "Leader", "Tank", "Healer", "Damage" }) do assert(HaploBoxDB.profiles[n], n) end
	eq(P.For("leader"), "Leader", "leader")
	eq(P.For("tank"), "Tank", "tank")
	eq(P.For("healer"), "Healer", "healer")
	eq(P.For("dps"), "Damage", "damage")
	eq(P.Active(), "Leader", "Haplo leads")
	eq(HB.layout.teamW, 300, "looks the same as before")
	P.Delete("Tank")
	reloadUI()
	eq(HaploBoxDB.profiles.Tank, nil, "only the first time")
end)

test("a profile already there by another case is kept and used for its role", function()
	start({ profilesSeeded = false, profiles = { healer = { teamW = 280 } }, profileFor = { tank = "healer" } })
	eq(HaploBoxDB.profiles.Healer, nil, "no second one")
	eq(P.For("healer"), "healer", "the one there")
	eq(P.For("tank"), "healer", "an assigned role is kept")
end)

test("/hb profile picks a profile whose name starts with a command word", function()
	start()
	HaploBoxDB.profiles = { ["undo Later"] = {}, ["send Mail"] = {}, Healer = {} }
	SlashCmdList.HAPLOBOX("profile undo later")
	eq(P.Active(), "undo Later", "picked, not undone")
	SlashCmdList.HAPLOBOX("profile send mail")
	eq(P.Active(), "send Mail", "picked, not sent")
	W.printed = {}
	SlashCmdList.HAPLOBOX("profile undo something")
	eq(P.Active(), "send Mail", "nothing")
	SlashCmdList.HAPLOBOX("profile auto")
	eq(P.Picked(), nil, "automatic")
end)

test("a window swap: growing to the main slot switches to the leader profile, after combat if needed; shrinking switches back", function()
	W.screenW = 680
	party("Elya", "Nyra")
	start({ mainWindowWidth = 1600 })
	HB.SetLeaderName("Elya")
	P.New("Lead") P.New("Heal")
	P.Assign("leader", "Lead")
	P.Assign("tank", "Heal")
	eq(P.Active(), "Heal", "a small companion window: the role's profile")
	W.combat = true
	W.screenW = 1880
	fire("DISPLAY_SIZE_CHANGED")
	eq(P.Active(), "Heal", "never in combat")
	assert(P.Waiting(), "waits for the end of combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(P.Active(), "Lead", "after combat: the main window's profile")
	eq(select(2, P.Active()), "main window", "why")
	W.screenW = 680
	fire("DISPLAY_SIZE_CHANGED")
	eq(P.Active(), "Heal", "swapped back to a companion slot: the role's profile again")
end)

-- ---------------------------------------------------------------- the biggest window
-- a team member's stats with only its window area (the 13th field)
local function reports(name, area) addon(name, "S|" .. ("|"):rep(12) .. tostring(area)) end

test("the biggest window: by default the team's biggest game window by area is the main window", function()
	W.screenW, W.screenH = 1920, 1080
	party("Elya", "Nyra")
	start()
	HB.SetLeaderName("Elya")
	P.New("Lead") P.New("Tank")
	P.Assign("leader", "Lead")
	P.Assign("tank", "Tank")
	eq(P.MainWindowWidth(), "biggest", "the default")
	eq(HB.Test.MainWindowState(), "waiting", "nobody reported yet: not the main window")
	eq(P.Active(), "Tank", "the role's profile meanwhile")
	reports("Elya", 1280 * 720)
	eq(HB.Test.MainWindowState(), "waiting", "one still missing")
	reports("Nyra", 1280 * 720)
	eq(HB.Test.MainWindowState(), "main", "bigger than both")
	eq(P.Active(), "Lead", "the leader profile")
	-- an ultrawide but short window is smaller by area than 1920x1080
	reports("Nyra", 2560 * 400)
	eq(HB.Test.MainWindowState(), "main", "area, not width")
	reports("Nyra", 1920 * 1080)
	eq(HB.Test.MainWindowState(), "tie", "as big: no main window")
	eq(P.Active(), "Tank", "back to the role's")
	W.combat = true
	reports("Nyra", 2560 * 1440)
	eq(HB.Test.MainWindowState(), "not", "another is bigger")
	reports("Nyra", 100)
	eq(P.Active(), "Tank", "never switches in combat")
	W.combat = false
	fire("PLAYER_REGEN_ENABLED")
	eq(P.Active(), "Lead", "after combat")
end)

test("the biggest window: alone it is the main window; a team-only raid compares like a party", function()
	W.screenW, W.screenH = 1280, 720
	start()
	eq(HB.Test.MainWindowState(), "alone", "no group: the only window, whatever its size")
	assert(P.IsMainWindow(), "main")
	W.units = { raid1 = "Haplo", raid2 = "Elya", raid3 = "Nyra" }
	W.raid = true
	fire("GROUP_ROSTER_UPDATE")
	eq(HB.Test.MainWindowState(), "waiting", "a raid: the team's sizes are awaited")
	reports("Elya", 100) reports("Nyra", 100)
	eq(HB.Test.MainWindowState(), "main", "biggest in the raid team")
end)

test("the biggest window in a raid with others: sizes go by whisper to the team only", function()
	W.screenW, W.screenH = 1920, 1080
	W.units = { raid1 = "Haplo", raid2 = "Elya", raid3 = "Nyra", raid4 = "Mallory" }
	W.raid = true
	start()
	W.sent = {}
	fire("DISPLAY_SIZE_CHANGED")
	advance(3)
	local to = {}
	for _, m in ipairs(sentMatching("^V|")) do to[m.target] = m.msg end
	eq(to.Elya, "V|" .. 1920 * 1080, "to Elya")
	eq(to.Nyra, "V|" .. 1920 * 1080, "to Nyra")
	eq(to.Mallory, nil, "never to the outsider")
	eq(#sentMatching("^S|"), 0, "the stats keep their leader-only route (Haplo leads)")
	eq(HB.Test.MainWindowState(), "waiting", "nothing heard yet")
	addon("Elya", "V|100", "WHISPER")
	addon("Mallory", "V|99999999", "WHISPER")
	addon("Nyra", "V|99999999", "RAID")
	eq(HB.Test.MainWindowState(), "waiting", "the outsider and a group-channel V count for nothing")
	addon("Nyra", "V|200", "WHISPER")
	eq(HB.Test.MainWindowState(), "main", "biggest")
	addon("Nyra", "V|", "WHISPER")
	eq(HB.Test.MainWindowState(), "waiting", "an empty V: Nyra's size is unknown again")
	addon("Nyra", "V|200", "WHISPER")
	-- a member who joins asks with F|? and gets my size
	W.sent = {}
	addon("Nyra", "F|?")
	advance(3)
	eq(#sentMatching("^V|"), 2, "answered with my size")
	-- back to a party: an old raid whisper does nothing
	W.raid = false
	W.units = { party1 = "Elya", party2 = "Nyra" }
	fire("GROUP_ROSTER_UPDATE")
	addon("Nyra", "V|99999999", "WHISPER")
	eq(HB.Test.MainWindowState(), "main", "V is for raids only")
end)

test("the biggest window in a raid: malformed V is dropped, an explicit unknown counts also while names are unreadable", function()
	W.screenW, W.screenH = 1920, 1080
	W.units = { raid1 = "Haplo", raid2 = "Elya", raid3 = "Nyra", raid4 = "Mallory" }
	W.raid = true
	start()
	addon("Elya", "V|100", "WHISPER") addon("Nyra", "V|100", "WHISPER")
	eq(HB.Test.MainWindowState(), "main", "biggest")
	for _, bad in ipairs({ "V|unreadable", "V|100|5", "V|0", "V|-5", "V|1.5" }) do addon("Nyra", bad, "WHISPER") end
	eq(HB.Test.MainWindowState(), "main", "malformed sizes change nothing")
	W.units.raid4 = "Unknown"
	fire("UNIT_NAME_UPDATE", "raid4")
	addon("Nyra", "V|", "WHISPER")   -- Nyra's size became unknown during the gap
	W.units.raid4 = "Mallory"
	fire("UNIT_NAME_UPDATE", "raid4")
	eq(HB.Test.MainWindowState(), "waiting", "the old size is gone")
end)

test("the biggest window in a raid: a teammate replaced at the same size of group asks again", function()
	W.screenW, W.screenH = 1920, 1080
	W.units = { raid1 = "Haplo", raid2 = "Elya", raid3 = "Mallory" }
	W.raid = true
	start()
	addon("Elya", "V|100", "WHISPER")
	eq(HB.Test.MainWindowState(), "main", "biggest")
	W.sent = {}
	W.units.raid2 = "Nyra"   -- Elya out, Nyra in: still three
	fire("GROUP_ROSTER_UPDATE")
	advance(10)
	eq(#sentMatching("^F|%?"), 1, "asked again")
	eq(#sentMatching("^V|"), 1, "and sent my size to Nyra")
	eq(HB.Test.MainWindowState(), "waiting", "Nyra's size is not known yet")
	addon("Nyra", "V|100", "WHISPER")
	eq(HB.Test.MainWindowState(), "main", "known")
	-- the outsider leaves: a team-only raid, the sizes travel in the stats now
	W.sent = {}
	W.units.raid3 = nil
	fire("GROUP_ROSTER_UPDATE")
	advance(10)
	eq(#sentMatching("^F|%?"), 1, "the route changed: asked again")
	eq(#sentMatching("^S|"), 1, "my stats to the raid carry the size")
end)

test("the biggest window in a raid: a teammate named late is asked for its size", function()
	W.screenW, W.screenH = 1920, 1080
	W.units = { raid1 = "Haplo", raid2 = "Unknown", raid3 = "Mallory" }
	W.raid = true
	start()
	advance(10)
	W.sent = {}
	W.units.raid2 = "Elya"
	fire("UNIT_NAME_UPDATE", "raid2")
	advance(10)
	eq(#sentMatching("^F|%?"), 1, "asked again")
	eq(#sentMatching("^V|"), 1, "my size to Elya")
	eq(HB.Test.MainWindowState(), "waiting", "Elya's size next")
	addon("Elya", "V|100", "WHISPER")
	eq(HB.Test.MainWindowState(), "main", "known")
end)

test("the biggest window: a short unreadable moment keeps the main window, a long one does not", function()
	W.screenW, W.screenH = 1920, 1080
	party("Elya", "Nyra")
	start()
	reports("Elya", 100) reports("Nyra", 100)
	assert(P.IsMainWindow(), "main")
	W.units.party2 = "Unknown"
	fire("UNIT_NAME_UPDATE", "party2")
	eq(P.MainWindowReason(), "kept", "kept for a moment")
	assert(P.IsMainWindow(), "still main")
	advance(31)
	eq(P.MainWindowReason(), "unknown", "after 30 seconds: unknown")
	assert(not P.IsMainWindow(), "not main any more")
	W.units.party2 = "Nyra"
	fire("UNIT_NAME_UPDATE", "party2")
	assert(P.IsMainWindow(), "readable again: main")
	W.units.party2 = "Unknown"
	fire("UNIT_NAME_UPDATE", "party2")
	P.SetMainWindowWidth(0)
	P.SetMainWindowWidth("biggest")
	eq(P.MainWindowReason(), "unknown", "a new setting keeps nothing")
end)

test("the biggest window: a member who leaves or goes offline is forgotten until it reports again", function()
	W.screenW, W.screenH = 1920, 1080
	party("Elya", "Nyra")
	start()
	reports("Elya", 100)
	reports("Nyra", 2560 * 1440)
	eq(HB.Test.MainWindowState(), "not", "Nyra is bigger")
	party("Elya")
	fire("GROUP_ROSTER_UPDATE")
	eq(HB.Test.MainWindowState(), "main", "Nyra left")
	party("Elya", "Nyra")
	fire("GROUP_ROSTER_UPDATE")
	eq(HB.Test.MainWindowState(), "waiting", "back, size unknown until it reports")
	reports("Nyra", 100)
	eq(HB.Test.MainWindowState(), "main", "reported smaller")
	local online = UnitIsConnected
	UnitIsConnected = function(u) return W.units[u] ~= "Nyra" end
	reports("Nyra", 2560 * 1440)
	fire("UNIT_CONNECTION", "party2", false)
	eq(HB.Test.MainWindowState(), "main", "an offline member's late size is not taken")
	UnitIsConnected = online
end)

test("the biggest window: a name the game does not know for a moment keeps the sizes", function()
	W.screenW, W.screenH = 1920, 1080
	party("Elya", "Nyra")
	start()
	reports("Elya", 100) reports("Nyra", 100)
	eq(HB.Test.MainWindowState(), "main", "biggest")
	W.units.party2 = "Unknown"
	fire("UNIT_NAME_UPDATE", "party2")
	eq(HB.Test.MainWindowState(), "unknown", "unsure roster: no comparison")
	reports("Elya", 200)   -- the readable teammate reports during the gap
	W.units.party2 = "Nyra"
	fire("UNIT_NAME_UPDATE", "party2")
	eq(HB.Test.MainWindowState(), "main", "the same members: the sizes still count, no resend needed")
	party("Elya", "Mallory")
	fire("GROUP_ROSTER_UPDATE")
	eq(HB.Test.MainWindowState(), "main", "Nyra left; Mallory is not on the team")
end)

test("the biggest window: an offline member's size is dropped also while another name is unknown", function()
	W.screenW, W.screenH = 1920, 1080
	party("Elya", "Nyra")
	start()
	reports("Elya", 100) reports("Nyra", 100)
	eq(HB.Test.MainWindowState(), "main", "biggest")
	W.units.party1 = "Unknown"
	fire("UNIT_NAME_UPDATE", "party1")
	local online = UnitIsConnected
	UnitIsConnected = function(u) return u ~= "party2" end
	fire("UNIT_CONNECTION", "party2", false)
	reports("Nyra", 2560 * 1440)   -- a late report from the offline member
	UnitIsConnected = online
	fire("UNIT_CONNECTION", "party2", true)
	W.units.party1 = "Elya"
	fire("UNIT_NAME_UPDATE", "party1")
	eq(HB.Test.MainWindowState(), "waiting", "Nyra's size is unknown until a fresh report")
	reports("Nyra", 100)
	eq(HB.Test.MainWindowState(), "main", "fresh report")
end)

test("a fixed width saved as text still counts", function()
	W.screenW = 1920
	party("Elya", "Nyra")
	start({ mainWindowWidth = "1600" })
	eq(P.MainWindowWidth(), 1600, "read as a number")
	eq(HB.Test.MainWindowState(), "width", "wide enough")
end)

test("the biggest window: each toon sends its area; old stats leave it unknown", function()
	W.screenW, W.screenH = 1600, 900
	party("Elya", "Nyra")
	start()
	addon("Elya", "F|?")
	advance(1.5)
	local s = sentMatching("^S|")
	eq(s[#s].msg:match("^S|" .. ("[^|]*|"):rep(12) .. "(%d+)"), tostring(1600 * 900), "the area, thirteenth")
	addon("Elya", "S|10|1|2|0|100|5|20||||||")   -- twelve fields: the area left out
	eq(HB.stats.elya and HB.stats.elya.lvl, 10, "old fields kept")
	eq(HB.stats.elya.win, nil, "no area")
	addon("Elya", "S|10|1|2|0|100|5|20|||||||3.5")
	eq(HB.stats.elya.win, nil, "not whole: unknown")
end)

test("a fixed width replaces the comparison", function()
	W.screenW = 1920
	party("Elya", "Nyra")
	start()
	reports("Elya", 1) reports("Nyra", 2560 * 1440)
	eq(P.IsMainWindow(), false, "biggest: Nyra")
	eq(P.SetMainWindowWidth(1600), 1600, "a width")
	eq(HB.Test.MainWindowState(), "width", "1920 is wide enough")
	eq(P.SetMainWindowWidth("biggest"), "biggest", "back")
	eq(HaploBoxDB.mainWindowWidth, nil, "the default is stored as nothing")
end)

test("a switch with the same settings redraws each part once, through its own ProfileChanged", function()
	start({ modules = { questtracker = false } })
	P.New("Same")
	local calls = {}
	for _, name in ipairs({ "LayoutPartyFrame", "UpdateLeadButton", "UpdateCastButtons" }) do
		local real = HB[name]
		HB[name] = function(...) calls[name] = (calls[name] or 0) + 1 return real(...) end
	end
	P.Pick("Same")
	eq(calls.LayoutPartyFrame, 1, "the team frame is laid out once")
	eq(calls.UpdateLeadButton, 1, "lead button")
	eq(calls.UpdateCastButtons, 1, "assist buttons")
end)
