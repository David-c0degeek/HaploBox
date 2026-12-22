# Cleanup audit, 2026-12-03 (HaploBox addon, branch all-in-one)

Read-only teardown review of D:/repos/HaploBox-dev at ec50992 ("Give the Lead button and the team frame's Lead team button the HaploBox button look"). Nothing in the repository was changed. This report recommends; it does not delete. Note: the working tree already held uncommitted changes from the running pair session (Supplies.lua, .gitignore, docs/compliance.md, docs/plans/archive/combat/*); the audit read the working tree as it was, so Supplies.lua and compliance.md line numbers include those edits.

## Outcome (2026-12-03)

Triaged with the owner's "go" and reviewed with Codex.

**Done:**
- H1, H2: the nine unused exports and the two unused locals were removed (458c7f0).
- P1: `HB.ShortName` replaces the hand-written name shortening everywhere except Heals.lua, which compares names. The helper keeps its old return values; the three call sites that need a single result wrap it in parentheses: the two `SetText` calls in Auras and Meters, and Party's name helper, which returns it (458c7f0).
- P2: one class lookup, `HB.ClassOf(name, unit)` in Core, used by the team frame, Pets and Supplies. It reads the class from the row's unit when the caller has one, otherwise from the player or the group member of that name. It accepts only a readable, all-uppercase class file and falls back to the saved class cache. The cache now fills whatever the class-colour setting is. Tests: with class colours off and an empty cache, the leader's water warning fires; a missing demon shows the warlock icon; a class seen before stays known while the member is away or unreadable (458c7f0).
- P8: Core creates `HaploBoxCharDB` only when it is missing or not a table. A reload keeps the same table and all its fields (tested) (458c7f0).
- M1: meter title clicks and `/hb cast` save through `HB.SetOption`, so an open settings page follows and there is exactly one redraw. The "takes effect when combat ends" message is kept (tested) (458c7f0).
- M2: `unlock` and `move` are reserved core words (458c7f0).
- S1, S6: the `/hb` help is built from the sound list and repeats no line (tested); the core comments are corrected (458c7f0).
- S2 to S5: the README key bindings, modules and commands tables and the settings line are complete.
- S8: plan labels in the shipped docs are replaced with plain words.
- P9: Release team, Rezz team and the Spell Macros window use the HaploBox button look; a kit button now dims and brightens when it is disabled and enabled (3053583).

**Left for later:**
- New plan or owner decision: P3 (one "unit for this name" helper), P4 and P5 (one sharing system, one assembler), P6 and O2 (one registry for settings flags and slash words).
- S7: done. The owner deleted docs/unlocked.png; its render step in docs/render_docs.py is removed.

**Won't fix, as triaged above:** M3, M4, R1 to R3, P7, P10, S9, S10.

## 1. Executive summary

**Examined:** every Lua file in HaploBox.toc (31 files, about 13 000 lines), HaploBox.toc, Bindings.xml, tests/ (run.py, stubs.lua, helpers.lua, 38 test files), README.md, docs/compliance.md, docs/design-notes.md, docs/fork-integration.md, docs/roadmap.md, docs/render_docs.py, the two earlier audit reports in docs/, and the docs images (references only).

**Not examined:** desk/ (separate .NET app, subtree), Licenses/, Media/, Sounds/, concept/ (only their references), docs/plans/ (searched for plan-ID leaks only by exclusion; their content is disposable by design), .pair-programming/ (session state, not shipped).

**Map of the system (for reference):**
- Load order: Core, Profiles, Style, Widgets, Unlock, then the feature files, then Options last (HaploBox.toc).
- Module registry: Core.lua:1170-1299. 22 modules declared with `HB.NewModule` (alerts, cast, clickcast, death, dispels, flights, hazards, heals, layoutshare, lead, loot, meters, nodes (off by default), pets, profileshare, quests, questtracker, spellmacros, supplies, teamframe, tooltips, whispers). ClickBind, Indicators, Auras, Unlock, Style, Widgets, Profiles and HazardData are helpers, not modules.
- Slash: Core handles 17 words itself (Core.lua:1578-1671); modules register 15 more (click, bind, tracker, r, reply, supplies, cast, macros, lead, controls, share, nodes, hazards, ffa).
- Addon messages: prefix "HaploBox"; 19 kinds in `POLICY` (Core.lua:1161-1167). Core owns M R F T S; modules own the other 14. Every kind has exactly one handler.
- SavedVariables: HaploBoxDB, HaploBoxTeam (account), HaploBoxCharDB (per character, click-casting only).
- Settings: 87 keys plus 15 sound events, all in `HB.DEFAULTS` after load (dumped with the project's own Lua 5.1 loader). Every key is read somewhere; no dead setting found.
- Global API: `_G.HaploBox`; Bindings.xml calls MakeMeLeader, AcceptTeam, SetLeaderName, UnitIdent, TakeLead, Unlock.Toggle, ToggleView, SetMyRole, plus three CLICK bindings.

**Tooling:** `python tests/run.py` passes: syntax of every TOC file and Bindings.xml, then 623 of 623 behaviour tests. luacheck is not installed (`luacheck --version`: command not found); nothing was installed. Dead code was found by scripted search: every `HB.<name>` definition counted against all code, tests, Bindings.xml and README by whole word; every file-local `local function` / `local X =` counted within its file; every settings key counted across files; every candidate then searched by bare name over the whole repository (including docs).

**Hidden-usage channels checked for every removal candidate:** string-keyed calls (`HB[fn]` in Profiles.lua:102-113 REDRAW list, the only `HB[...]` lookup; `_G[...]` lookups, all Blizzard frame names); Bindings.xml and run.py's binding check; macro text in README (`/click`, `/run`); addon message kinds; SavedVariables keys (Profiles.lua:20-24 ACCOUNT list, FillDefaults); Options rows built from module `options` tables; tests; outside callers through the `HaploBox` global.

**Headline:** the codebase is in good shape. Since the 2026-12-02 audit removed 20 unused exports, the same pattern came back: 9 new export-only lines in the Combat work. The bigger opportunities are duplication: names are shortened by hand in about 30 places although `HB.ShortName` exists; class lookup lives in the team frame, and two other modules quietly depend on it (a latent bug); two parallel sharing systems (layout share and profile share) each carry their own assembler, ids, backups and newest-maps. Docs drift is small but real (help text, key bindings table, modules table).

**Counts:** 2 high-confidence cleanups (11 symbols), 4 medium, 3 risky (keep), 10 duplicate/parallel systems, 2 over-engineered areas, 10 stale docs/tests/config items.

---

## 2. High-confidence safe cleanup

### H1. Nine HB exports with no caller anywhere
- **Category:** dead code (export lines only)
- **Where:** Dispels.lua:69 `HB.DispelCures`, Dispels.lua:399 `HB.DecurseBarFrame`, Dispels.lua:400 `HB.DecurseButtons`; ClickCast.lua:136 `HB.OpenUnitMenu`, ClickCast.lua:210 `HB.ClickCastConflicts`, ClickCast.lua:257 `HB.UpdateClickCast`; Supplies.lua:48 `HB.SupplyItems`, Supplies.lua:62 `HB.SupplyNeeds`; Meters.lua:348 `HB.CheckAggro`.
- **Evidence:** each line only copies a local (`CURES`, `bar`, `kids`, `openMenu`, `conflicts`, `apply`, `KINDS`, `needs`, `checkAggro`) onto HB. Whole-word search over the repository finds only the definition: no code, no test, no Bindings.xml, no README or docs line, not in the REDRAW string list. All were added 2026-12-02/03 (commits 14006a1, f3b3826, d47c8ad, d46c29a, ec6557d) on the unreleased all-in-one branch, so no player macro can know them yet. The locals stay in use inside their files.
- **Confidence:** High. **Risk:** Low.
- **Hidden-usage channels ruled out:** HB[...] strings, _G, Bindings.xml, tests, README/docs, Options tables, addon messages, SavedVariables (none are data keys), outside callers (names never documented, branch unreleased).
- **Recommended action:** delete the nine export lines; keep the locals. Same rule as last audit's H2: export only what another file, a binding or a test uses.
- **Verification:** before and after, `rg -n -w "DispelCures|DecurseBarFrame|DecurseButtons|OpenUnitMenu|ClickCastConflicts|UpdateClickCast|SupplyItems|SupplyNeeds|CheckAggro" D:/repos/HaploBox-dev --glob '!docs/**'` returns only the definitions (before) and nothing (after); `python tests/run.py` 623/623.
- **Triage:** fix now (small, safe).

### H2. Two unused file-level locals
- **Category:** dead code
- **Where:** Meters.lua:63 `local SESSION = { current = 1, overall = 0 }`; Options.lua:984 `local T = HB.THEME or {}` inside `createQuick`.
- **Evidence:** each name occurs once in its file (the declaration). `SESSION` was replaced by `sessionType` (Meters.lua:70), which reads the client enum through `enumValue` with the same fallbacks. `T` is left over from hand theming; the quick settings use `HB.Style.Border` now.
- **Confidence:** High. **Risk:** None (file-local; Lua locals cannot be reached from outside).
- **Hidden-usage channels ruled out:** locals are invisible to other files, strings, bindings and tests.
- **Recommended action:** delete both lines.
- **Verification:** `rg -n -w SESSION D:/repos/HaploBox-dev/Meters.lua`, `rg -n "\bT\b" D:/repos/HaploBox-dev/Options.lua`; `python tests/run.py`.
- **Triage:** fix now.

---

## 3. Medium-confidence cleanup requiring verification

### M1. Meter title clicks write settings around HB.SetOption
- **Category:** parallel path (settings write)
- **Where:** Meters.lua:240 `HB.db["meterKind" .. i] = ...` (in `cycleKind`), Meters.lua:248 `HB.db["meterSeg" .. i] = ...` (in `HB.MeterTitleClick`). Similar: Cast.lua:294 and 298 (`HB.SetAssistCast` writes `HB.db.castAssist` directly).
- **Evidence:** Core.lua:1448-1452 says every change to a saved setting goes through `HB.SetOption`, which also runs `OptionEffects` and `RefreshSettingsViews`. These writes skip both, so an open settings page keeps showing the old "Meter window 1 shows" choice until it is reopened. meterKind/meterSeg/castAssist are real settings rows (Meters.lua:28-33, Cast.lua options).
- **Confidence:** Medium (visible effect needs the settings window open while clicking a meter title). **Risk:** Low.
- **Hidden-usage channels ruled out:** not data shared over messages; profiles store the same key either way.
- **Recommended action:** call `HB.SetOption("meterKind" .. i, v)` / `HB.SetOption("meterSeg" .. i, v)` / `HB.SetOption("castAssist", on)`; drop the explicit `HB.UpdateMeters()` there because OptionEffects already calls it for `^meter` keys (Core.lua:1513) and UpdateCastButtons for castAssist (Core.lua:1507).
- **Verification:** add a test in tests/test_meters.lua: open the settings page, click a meter title, assert the dropdown value changed; `python tests/run.py`.
- **Triage:** fix now (small).

### M2. CORE_WORDS does not list "unlock" and "move"
- **Category:** latent bug / registry drift
- **Where:** Core.lua:1188-1190 (CORE_WORDS) vs Core.lua:1661 (`elseif cmd == "unlock" or cmd == "move"`).
- **Evidence:** the dispatcher checks module words first (Core.lua:1581). CORE_WORDS exists so a module cannot take a core word (assert in `RegisterSlash`, Core.lua:1235), but two core words are missing, so a module registering "unlock" or "move" would silently shadow the core command instead of failing at load.
- **Confidence:** Medium-high. **Risk:** Low (no module registers those words today).
- **Hidden-usage channels ruled out:** no module registers them (rg RegisterSlash list above).
- **Recommended action:** add "unlock move" to the CORE_WORDS string. Better long term: see O2 (one slash registry).
- **Verification:** `rg -n 'RegisterSlash\("(unlock|move)"' D:/repos/HaploBox-dev`; `python tests/run.py` (test_dependencies runs every /hb word).
- **Triage:** fix now.

### M3. Test-only exports keep growing (29 today)
- **Category:** tests pinning implementation detail
- **Where:** HB.TeamHeaderActive (Party.lua:1329), UpdateRowAuras, AuraOverview (Auras.lua:186, 386), ShareJob (Share.lua:468), ProfileTransfer, ProfileOffer (ProfileShare.lua:159, 349), RoleControlsPending (Lead.lua:313), CastStateText, CastPending (Cast.lua:230, 288), DispelPending (Dispels.lua:401), ClickCastPending (ClickCast.lua:258), ClickBindActive, ClickBindEntryShown (ClickBind.lua:310-311), TradeState (Supplies.lua:555), PaintMeters (Meters.lua:235), NodeCleanName, NodeMarkers, NodePinsShown, NodePinTooltip (Nodes.lua:280-700), HealSizeFromText (Heals.lua:76), FindSetting, SettingControls, SearchSettings, ShowSettingsSearch, SettingsWindow, SettingsPage, SettingsSideRows, SettingsResults, QuickSettingsFrame (Options.lua).
- **Evidence:** no caller in addon code; used only by tests (NodeMarkers 37 uses, SettingControls 17). The 2026-12-02 audit accepted 24 such seams; there are now 29, mixed into the public `HaploBox` table with no marker.
- **Confidence:** Medium. **Risk:** Low.
- **Hidden-usage channels ruled out:** not in Bindings, README, strings.
- **Recommended action:** keep them (they are the only window into file-local state), but put new ones under one table, e.g. `HB.Test.NodeMarkers`, so the public API and the seams are told apart. Not worth moving existing ones on its own.
- **Verification:** n/a until a change; then `python tests/run.py`.
- **Triage:** won't fix now (deliberate test seams); adopt the naming rule for new seams.

### M4. HB.OptionsSelect alias (carried over)
- **Category:** possibly dead public alias
- **Where:** Options.lua:942.
- **Evidence:** no caller in the repository; an old public name a `/run HaploBox.OptionsSelect()` macro may use.
- **Confidence:** Medium. **Risk:** Low to remove, but unknown macros.
- **Recommended action:** keep, as decided on 2026-12-02 (M1 there).
- **Triage:** won't fix (one line; a macro we cannot see may use it).

---

## 4. Risky cleanup candidates (keep)

### R1. Binding and macro entry points look "unused" in code
- **Where:** Core.lua:1526 `HB.ToggleView`, `HB.MakeMeLeader`, `HB.AcceptTeam`, `HB.SetLeaderName`, `HB.TakeLead`, `HB.SetMyRole`, `HB.Unlock.Toggle`, `HB.ShareUI`, `HB.ToggleSpellMacros`, and the secure buttons HaploBoxAssist, HaploBoxHelp, HaploBoxHealTank, HaploBoxAssistLeader, HaploBoxFollowLeader, HaploBoxFollowHealer.
- **Evidence:** `HB.ToggleView` has no code caller, only Bindings.xml:26 and tests; the secure buttons are reached only by `/click` macros and CLICK bindings (Bindings.xml:16-21), which no Lua search can see.
- **Action:** never remove on a lack of local references. run.py's binding check (tests/run.py `bindings()`) already guards the Bindings.xml names.
- **Triage:** won't fix (public API).

### R2. SavedVariables keys are never pruned
- **Where:** Core.lua:1028-1039 (`HB.FillDefaults` only adds), Profiles.lua:20-24 (ACCOUNT list).
- **Evidence:** no orphan key was found in today's code (all 87 setting keys and all 21 extra db keys are read). But any future rename or removal leaves the old key in every player's HaploBoxDB and in every profile table.
- **Action:** do not "clean" saved data in passing; a rename needs a migration step and the profile-share and layout-share allowlists (Share.lua:30-38) checked too.
- **Triage:** won't fix (no orphan today); rule for later changes.

### R3. The layout-share allowlist is a versioned wire format
- **Where:** Share.lua:25 (`VERSION = 1`), Share.lua:30-38 (`FIELDS`).
- **Evidence:** both sides of the team must agree on these keys; followers on an older HaploBox read v1.
- **Action:** do not add, remove or rename fields as cleanup; any change is a v2 message (roadmap R005).
- **Triage:** won't fix as cleanup; see P5.

---

## 5. Duplicate or parallel systems

### P1. Names shortened by hand in about 30 places although HB.ShortName exists
- **Category:** duplicate helper
- **Where:** `:gsub("%-.*$", "")` at Lead.lua:136, 151, 175, 187; Share.lua:266, 334, 377, 438; ProfileShare.lua:107, 149, 231, 246, 269, 286; Quests.lua:173; Nodes.lua:624; Meters.lua:134, 178; Auras.lua:329; Heals.lua:191; Party.lua:186. The helper: Core.lua:296-299 `HB.ShortName`, used correctly in Alerts, Whispers, Pets, Supplies, Loot, Meters:341.
- **Evidence:** same expression; ShortName also guards nil and secret values (`str(name) or "?"`).
- **Confidence:** High. **Risk:** Low. Caveats: Heals.lua:191 compares names (keep the raw gsub or a `Norm`-based compare there; ShortName's "?" for nil is harmless since `ident` is already a string); Party.lua:186 `displayName` is the team frame's own rule (prefix stripping first), keep it calling ShortName for the fallback.
- **Survivor and migration:** `HB.ShortName`. Replace each print-site expression; one change, no behaviour change for string inputs.
- **Verification:** `rg -n 'gsub\("%-\.\*\$"' D:/repos/HaploBox-dev --glob '*.lua' --glob '!tests/**'` returns only Core.lua:297 (and Heals.lua:191 if kept); `python tests/run.py`.
- **Triage:** fix now.

### P2. Class lookup and class colour live in the team frame; two modules depend on it silently
- **Category:** duplicate helper with hidden coupling (latent bug)
- **Where:** Party.lua:269-277 `classFileFor` (the only writer of `HB.db.classCache`), Party.lua:279-287 `classColor` (C_ClassColor, CUSTOM_CLASS_COLORS, RAID_CLASS_COLORS); Style.lua:49-53 `S.ClassColor` (RAID_CLASS_COLORS only, secret-safe); identical `classOf(name)` readers in Pets.lua:126-129 and Supplies.lua:81-84.
- **Evidence:** the cache is filled only from `updateColors` (Party.lua:292), and only when `HB.db.teamClassColors` is on and the teamframe module runs. With class colours off (or the team frame module off) on a fresh install, `classOf` returns nil, so the leader's low water/food warning returns early (Supplies.lua:155-156, `if not class ... return`) and the pets row cannot pick a class icon (Pets.lua:160). Two colour functions also give different results for the same class when CUSTOM_CLASS_COLORS is set.
- **Confidence:** Medium-high (code reading; not reproduced in a test). **Risk:** Low to fix.
- **Survivor and migration:** one `HB.ClassOf(name)` in Core (reads UnitClass for a group unit, caches in `classCache`, returns the cached value otherwise) used by Party, Pets and Supplies; one `HB.Style.ClassColor` extended with the C_ClassColor and CUSTOM_CLASS_COLORS fallbacks, used by Party instead of its own `classColor`. `classCache` stays an ACCOUNT key (Profiles.lua:22), so no saved-data change.
- **Verification:** new test in tests/test_supplies.lua: `teamClassColors = false`, empty classCache, a mage in the team, a member's water falls 5 -> 3: the warning prints. Then `python tests/run.py`.
- **Triage:** fix now (small, with the regression test).

### P3. "Which party unit has this name" is written six ways
- **Category:** duplicate helper
- **Where:** Core.lua:418-428 `inGroup` (boolean, party or raid), Core.lua:96-111 `HB.HeaderName`, Party.lua:152-168 `unitForName` (party or raid), Cast.lua:154-160 `partyToken`, Lead.lua:110-124 `crownToken` (returns nil when two fit), Heals.lua:184-200 `resolve` (bare names, nil when two fit), plus party loops in Core.lua:405-415, Hazards.lua:102-111, Meters.lua:94, Pets.lua:224, Lead.lua:210.
- **Evidence:** each loops party1..4 (some raid1..N) and compares `HB.Norm(HB.UnitIdent(u))`. They differ in raid support and in what happens when two members match.
- **Confidence:** Medium. **Risk:** Medium (secure code in Cast and Lead depends on the exact token).
- **Survivor and migration:** `HB.UnitForName(name, opts)` in Core returning the token (or nil when ambiguous), with `opts.raid` and `opts.bare`; `inGroup` becomes `UnitForName(name, {raid=true}) ~= nil`. Move callers one file at a time, Cast and Lead last, with their tests.
- **Verification:** `python tests/run.py` after each file; in game, Heal tank and Lead handover with a level-up in combat.
- **Triage:** new plan.

### P4. Text sent in pieces: three assemblers, three id makers (carried over, roadmap R001)
- **Category:** duplicate system
- **Where:** Share.lua:302-325 `onPiece`, ProfileShare.lua:291-318 `onPiece` (the same shape: parse, prune, evict oldest, assemble), Core.lua:989-1001 `joinText`; ids from server time at Share.lua:406, ProfileShare.lua:134 (identical) and Lead.lua:37.
- **Evidence:** unchanged since the 2026-12-02 audit (P3 there); roadmap.md:64 R001 is OPEN.
- **Confidence:** High that it is duplicated; Medium that merging is worth it now. **Risk:** Medium (protocol, replay rules).
- **Survivor and migration:** one bounded assembler in Core with per-kind limits (pieces, idle, lifetime) and one `HB.NewMessageId(lastKey)`; Share and ProfileShare move to it with their tests; wire format unchanged.
- **Triage:** new plan (already R001). Note P5 first: if layout share folds into profile share, one assembler disappears on its own.

### P5. Layout share and profile share are two sharing systems
- **Category:** parallel systems
- **Where:** Share.lua (module layoutshare; kinds U and A; `uiBackup`, `shareNewest`, `shareLastId`; versioned allowlist) and ProfileShare.lua (module profileshare; kind G; `profileBackup`, `profileShareNewest`, `profileShareLastId`).
- **Evidence:** both send settings from one toon to team members by addon whisper in pieces, offer an undo, track the newest id per sender and wait out combat. README.md:189 already says the leader's layout share writes into the profile each follower uses. The layout allowlist (Share.lua:30-38) has fallen behind the team frame: it lacks teamShowAmmo, teamShowSupplies, teamShowPets, the simple view size (teamSimpleW/H) and the Mini Heal switches (teamMini*), so a "shared layout" no longer covers what the frame shows.
- **Confidence:** Medium. **Risk:** Medium-high (wire protocol, older followers).
- **Survivor and migration:** ProfileShare. "Share this layout" becomes "send the team-frame part of my profile" through the G path. Keep receiving U/A for one release so older leaders still work, stop sending them, then remove Share.lua's sender, assembler and `shareNewest`/`shareLastId`/`uiBackup` (leave the saved keys alone, see R2).
- **Triage:** new plan; owner decision (it changes what the leader's button does).

### P6. Hand-kept lists of team-frame setting keys
- **Category:** parallel lists (drift risk)
- **Where:** Core.lua:1463-1470 `FRAME_KEYS`, Options.lua:112-116 `QUICK`, Share.lua:30-38 `FIELDS`, Party.lua:223-235 and 1438-1439 (size keys and reset), and Core.lua:1453-1461 `CHOICES` next to each item's own `choices` (roadmap R003, OPEN).
- **Evidence:** a new team-frame setting has to be added in up to four places; Share's list already lags (P5). Module "cycle" items (meterKind, decurseSize, tradeReserve, meterWindows) are not validated by `CheckOption` at all because only Core's CHOICES is checked.
- **Confidence:** Medium. **Risk:** Low-medium.
- **Survivor and migration:** flags on the teamframe module's option items (`relayout = true`, `quick = true`) and `CheckOption` reading the item's `choices` (R003). FRAME_KEYS and QUICK are then built from the items.
- **Triage:** new plan (fold into R003).

### P7. Out-of-combat deferral written per module
- **Category:** repeated pattern
- **Where:** a `pending`/`waiting` flag plus a PLAYER_REGEN_ENABLED handler in Dispels.lua:206/392/422, ClickCast.lua:250/436, Cast.lua:237, Lead.lua:285/446, Profiles.lua:195 (via Core.lua:1365), ProfileShare.lua:240/266/353, Share.lua:288/473, QuestTracker.lua:31/59, Core.lua:1340-1366 (team offer), Party.lua:1536/1570, Supplies.lua:564, Meters.lua:410.
- **Evidence:** about 12 copies of "if InCombatLockdown() then pending = true return end" and a regen handler that re-runs. Each re-runs a different thing (latest state, revalidation, a popup), and each is tested.
- **Confidence:** High that it repeats; Low that merging pays. **Risk:** Medium (ordering between handlers matters, see Core.lua:1364 "a profile switch that waited comes first").
- **Survivor:** if ever, `HB.AfterCombat(key, fn)` in Core (one entry per key, run in registration order).
- **Triage:** won't fix now: the shape is short, consistent and readable; a shared queue would hide the ordering that Core.lua:1364 relies on. Revisit if the copies start to differ by accident.

### P8. HaploBoxCharDB is initialised in two feature files
- **Category:** duplicate init
- **Where:** ClickCast.lua:69 and ClickBind.lua:342 (`HaploBoxCharDB = type(HaploBoxCharDB) == "table" and HaploBoxCharDB or {}`); Core's ADDON_LOADED (Core.lua:1041-1055) initialises HaploBoxDB and HaploBoxTeam but not HaploBoxCharDB.
- **Confidence:** High. **Risk:** Low.
- **Survivor and migration:** one line in Core's ADDON_LOADED; the two files read it.
- **Verification:** tests set `HaploBoxCharDB = nil` before login (test_clickcast.lua:35, test_clickbind.lua:35), which Core then covers; `python tests/run.py`.
- **Triage:** fix now.

### P9. Buttons and windows in the Blizzard look next to HB.UI
- **Category:** frame theming by hand / mixed widgets
- **Where:** Death.lua:88 (Release team / Rezz team, `UIPanelButtonTemplate`), SpellMacros.lua:196 and 221 (window buttons, `UIPanelButtonTemplate`, `UIPanelCloseButton`). HB.UI.Button exists (Widgets.lua:41) and the latest commit moved the Lead buttons to it.
- **Confidence:** Medium. **Risk:** Low (non-secure buttons). The spellbook tab (SpellMacros.lua:322) sits in Blizzard's spellbook and should keep the Blizzard look.
- **Survivor:** HB.UI.Button.
- **Triage:** new plan or fix now at the owner's word (a look decision, like the Lead button).

### P10. Throttles (checked, no action)
- PlaySound per event (Core.lua:157-160), Nodes "why" messages (Nodes.lua:258), follow query (Core.lua:1005), reply window (Whispers.lua:63), Hazards (Hazards.lua:36, passed to the game) each throttle a different thing for a different reason. The send queue (Core.lua:177-260) is the one addon-message limiter and everything uses it.
- **Triage:** won't fix (not duplicates).

---

## 6. Over-engineered areas

### O1. Two sharing protocols for overlapping data
See P5. The layout share carries its own versioned allowlist, checksum, assembler, newest-id map, backup and undo, all of which profile share also has. **Triage:** new plan (P5).

### O2. Core's slash dispatch is a hand-written chain beside the module registry
- **Where:** Core.lua:1550-1671 (`help()` and the if-chain), Core.lua:1188-1190 (CORE_WORDS), Core.lua:1233-1242 (the registry modules use).
- **Evidence:** core words are listed three times (CORE_WORDS, the chain, the help text), which is how M2 and S1 happened. GitHub issue #16 "Use one registry for slash command dispatch and help" is open for exactly this.
- **Action:** register the core words through the same registry (a core pseudo-module), so help is built from one list and CORE_WORDS goes away.
- **Triage:** new plan (#16).

Not over-engineered (checked): the module staging (Core.lua:1192-1299), Profiles' proxy for account keys (Profiles.lua:45-55), the send queue, unlock mode and the widget kit each have one owner and are used.

---

## 7. Stale documentation, tests and configuration

### S1. /hb help text drifted
- **Where:** Core.lua:1558 (sound events list lacks hazardSelf, hazardFollower, aggroPulled, all in DEFAULTS.sounds Core.lua:40-42); Core.lua:1564 duplicates 1561 ("/hb frame main | mini"); Core.lua:1569 lists pages "team, frame, follow, group, quests, whispers, sounds, advanced" while the window has team, profiles, look, group, sounds, modules, advanced and one page per part (Options.lua:23-69, ALIASES Options.lua:598; README.md:293 is right); Core.lua:1648-1649 fallback usage omits main|mini|simple|role, share, undo, lock.
- **Action:** build the sound list from `DEFAULTS.sounds` (sorted), delete 1564, copy the page list from README, complete the fallback line.
- **Verification:** `/hb` in tests (test_dependencies runs /hb words); `python tests/run.py`.
- **Triage:** fix now.

### S2. README key bindings table misses five bindings
- **Where:** README.md:299-309 vs Bindings.xml and Core.lua:1434-1446. Missing: "Take over as leader (keep the team)", "Team frame: switch Main / Mini Heal view", "Follow the leader", "Assist the leader", "Follow the healer" (the last three are described only in Under the hood, README.md ~373).
- **Triage:** fix now.

### S3. README modules table misses Profile sharing
- **Where:** README.md:191-217 lists 21 parts; the code has 22. Missing `profileshare` "Profile sharing" (ProfileShare.lua:11-13, default on).
- **Triage:** fix now.

### S4. README commands table is incomplete
- **Where:** README.md:251-295. Not in the table: `/hb frame share`, `/hb frame undo` (only in prose, README.md:70), `/hb cast`, `/hb macros`, `/hb lead`, `/hb controls`, `/hb click`, `/hb bind`, `/hb nodes` (prose only), and the aliases `/hb config`, `/hb move`, `/hb reply`.
- **Triage:** fix now (rows only).

### S5. README "Settings" line omits the per-character store
- **Where:** README.md:368 says settings are stored per account in HaploBoxDB and the team in HaploBoxTeam; HaploBox.toc:7 also declares HaploBoxCharDB, which holds click-casting bindings per character (ClickCast.lua:5, 69-81).
- **Triage:** fix now.

### S6. Core.lua comments describe code that moved into modules
- **Where:** Core.lua:1-5 says Core holds "the automations (invites, quests, loot, roles, flights, quest tracker)"; quests, loot, flights and the quest tracker are modules now (Quests.lua, Loot.lua, Flights.lua, QuestTracker.lua). Core.lua:267 "for Quests.lua" and 284 "for Share.lua": HB.SendGroup and HB.Whisper are used by eight files. Core.lua:310 heading "loot" holds `HB.GroupStatus`, the group trust check used by Cast, Lead, Loot and others.
- **Triage:** fix now.

### S7. docs/unlocked.png and its render step show the removed drag bar (roadmap R002)
- **Where:** docs/unlocked.png; docs/render_docs.py:241-247 ("3. unlocked: drag bar, lock button, resize corner").
- **Evidence:** README no longer links the image (only the old audit and roadmap mention it); unlock mode replaced the drag bar. The owner has a fresh "concept/UI - unlocked.webp" (untracked, in the main checkout).
- **Action:** delete the image and the render block, or re-render for unlock mode and link it from README.md "Move and resize: unlock mode".
- **Verification:** `rg -n unlocked.png D:/repos/HaploBox-dev --glob '!docs/plans/**'`.
- **Triage:** fix now (delete) unless the owner wants the screenshot; otherwise R002 as planned.

### S8. Plan IDs in shipped docs
- **Where:** docs/compliance.md:86 (a plan decision number); docs/design-notes.md:169, 177, 329, 335, 415, 416 and docs/fork-integration.md:123, 129, 133 (pre-mortem risk numbers); docs/roadmap.md:33 (a plan word for a work step).
- **Evidence:** these are plan decision and pre-mortem labels; a reader without docs/plans cannot resolve them. No plan IDs were found in Lua, the TOC, Bindings.xml, README or tests. The "(#2)", "(#4)" ... references in Lua headers, tests and README are GitHub issue numbers on origin (David-c0degeek/HaploBox), not plan IDs: keep. docs/roadmap.md's R001-R007 and P005-P012 are the roadmap's own backlog and decision ids, which that file defines: keep.
- **Action:** replace with plain words ("owner decision 2026-12-03", "risk: ...").
- **Verification:** `rg -n -e '\bD[0-9]{3}\b' -e 'PM-[0-9]' -e '[Ss]lice' D:/repos/HaploBox-dev --glob '!docs/plans/**' --glob '!desk/**' --glob '!.pair-programming/**' --glob '!docs/cleanup-audit*'`.
- **Triage:** fix now.

### S9. The previous audit report is shipped and partly stale
- **Where:** docs/reviews/cleanup-audit-2026-12-02.md (and the Desk one).
- **Evidence:** its fix-now items are done (e.g. `HB.SavePartyPosition`, `HB.SHARE_FIELDS` no longer exist); its line numbers have moved (OptionsSelect is Options.lua:942, not 929); its open items live on as roadmap R001/R002.
- **Triage:** won't fix by default (history the roadmap links to); question for the owner whether audits belong in docs/ or docs/plans/.

### S10. Tests (checked)
- The 623 tests mostly assert behaviour (state of rows, messages sent, prints). The seams in M3 pin internal tables (NodeMarkers, SettingControls), accepted as deliberate. tests/helpers.lua `login()` sets `profilesSeeded = true` for tests "written before the starter profiles per role": a compatibility shim, harmless. No stale or skipped test found; run.py's binding check covers Bindings.xml.
- **Triage:** won't fix.

---

## 8. Phased cleanup plan

1. **Now, one small change (no behaviour change):** H1, H2, P1, P8, S1, S6, M2. Run `python tests/run.py`.
2. **Now, docs only:** S2, S3, S4, S5, S8, and S7 (delete, unless the owner wants a new screenshot).
3. **Now, small behaviour fixes with a test each:** M1 (settings writes through SetOption), P2 (one class lookup, the supplies warning with class colours off).
4. **Next plan, "one registry":** O2 / issue #16 (core slash words in the registry, help from one list), P6 / R003 (option flags and choices as the one source).
5. **Next plan, "sharing":** P5 (layout share into profile share), then P4 / R001 (one assembler, one id helper) if anything is left.
6. **Later, opportunistic:** P3 (UnitForName), P9 (button look, owner's call), M3 naming rule for new seams.

---

## 9. Validation checklist

- `python tests/run.py`: Lua 5.1 syntax of every TOC file, every key binding compiles and calls an existing function, all behaviour tests pass (baseline 623/623 at ec50992).
- For each removed name: `rg -n -w <name> D:/repos/HaploBox-dev --glob '!docs/**'` returns nothing.
- After P1: `rg -n 'gsub\("%-\.\*\$"' D:/repos/HaploBox-dev --glob '*.lua' --glob '!tests/**'` returns only Core.lua (and Heals.lua:191 if kept).
- After P2: a new test with `teamClassColors = false` shows the supplies warning; Pets shows the class icon for a missing pet.
- After S1: `/hb` lists every sound event in DEFAULTS.sounds and no duplicate line.
- In game after `/reload` (each toon): team frame, meters (click a title with the settings open), decurse bar, click-casting, supplies text, Release/Rezz buttons, /hb help, no Lua errors with debug on.

---

## 10. Open questions

1. P5: should "Share this layout" become a profile send (one sharing system), or stay a separate lighter feature? This decides whether P4 is worth doing.
2. P9: should Release team / Rezz team and the Spell Macros window take the HaploBox button look, like the Lead button did?
3. S7: delete docs/unlocked.png, or render a new unlock-mode screenshot (the owner has concept/UI - unlocked.webp)?
4. S9: keep audit reports in docs/, or move them under docs/plans/ with the other disposable files?
5. GitHub issues #2, #4, #5, #6, #8 to #14 are all still OPEN on origin although the README and code say they are built (some "not yet checked in the game"). Close the built ones, or keep them open until the in-game checks?
