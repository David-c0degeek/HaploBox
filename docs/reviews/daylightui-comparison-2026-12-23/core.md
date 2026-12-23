> Study notes of 2026-12-23, read from source at DaylightUI 3.0.4 (75b146e8) and HaploBox df8bada. Nothing here was run or checked in the game; lines marked UNVERIFIED were inferred. Techniques are described in our own words; DaylightUI is all rights reserved and none of its code, art or layouts is reproduced.

# Core architecture: DaylightUI (THEIRS) vs HaploBox (OURS)

Read-only study, 2026-12-23. THEIRS = D:/repos/DaylightUI v3.0.4 (all rights reserved: nothing below is copied, every technique is restated). OURS = the HaploBox tree.
Paths are relative to each repo root. UNVERIFIED marks inference. Files read in full on their side: Core.lua, DB.lua, Taint.lua, Watchdog.lua, Clashes.lua, Alts.lua, BugReport.lua, Plugins.lua, Special.lua, Locales/Locales.lua, .pkgmeta, CONTRIBUTING.md. Read in part: Profiles.lua (1-335, 770-1010, 1385-1432, 1558-1630), API.lua (1-140, 3120-3300, 4290-4386, function list), API.md (headings, 54-70, 657-720, 2125-2161), Options/Registry.lua (1-130), tests (names and headers), CHANGELOG.md (keyword search only).

## 1. Inventory (THEIRS)

| Feature | Where |
|---|---|
| Namespace, version, chat print | Core.lua:5-18, 113-117 |
| "Missing file after half an update" check: core lists the tables its files must define, each module lists its own; one chat line, module stays off | Core.lua:13-16 (CORE_PARTS), 957-968 (MissingParts), 970-975, 1204-1205; DaylightUI_QoL/Module.lua:17-18 |
| Shared formatters (time, clock, thousands, money, unit name styles, level colour, item level, game-format-to-pattern) | Core.lua:42-352 |
| Guarded call with stack kept, per-message report throttle, session error log | Core.lua:360-483 (SafeCall, SafeReturn, SafeCallAs, NoteError, Errors) |
| One event frame, handler lists, "run last" lane, tolerant registration | Core.lua:494-532 |
| Client-filtered unit events (one frame per event+units key) | Core.lua:538-560 (RegisterUnitEvent) |
| Secret test in one place; readable-table test | Core.lua:564-566 (IsSecret), 584-587 (Readable) |
| Next-frame coalescer; hold-to-repeat driver shown only while held | Core.lua:591-602 (Soon), 610-645 |
| Internal callback bus | Core.lua:649-661 (On, Fire) |
| Claims on the game's hidden-message list, several owners per type | Core.lua:673-767 |
| After-combat queue (runs now when out of combat; keyed replace keeps place) | Core.lua:774-794 |
| After-restrictions queue (combat or any addon restriction except chat) | Core.lua:804-859 |
| Slash command registry with short and full help | Core.lua:863-910 |
| Module registry, enable at login or at once when late, per-module pcall | Core.lua:915-988, 1210 |
| Settings access by scope and dotted path, change fan-out, batch, slider throttle, style repaint coalescing | Core.lua:992-1136 |
| Test mode (sample frames; refused in combat; combat ends it) | Core.lua:1142-1169 |
| Lifecycle: ADDON_LOADED init, PLAYER_LOGIN enable, PLAYER_LOGOUT strip (last) | Core.lua:1173-1216 |
| Peer version check over addon messages | Core.lua:1222-1297 |
| Blocked/forbidden action reporter, once per function | Core.lua:1302-1321 |
| Saved table: defaults merge, strip at logout, dotted path cache | DB.lua:132-187, 1193-1207 |
| Profiles in saved data, per character / per talent set / controller pick, fallback, unsaved stand-in | DB.lua:198, 394-484, 1063-1159 |
| Character key repair (realm missing, name change, GUID match, old keys) | DB.lua:213-388 |
| Migrations: one-time flags per profile + shape upgrades run at every fill + module-registered upgrades | DB.lua:486-1047, 1182-1189; FadeUpgrade.lua |
| Profile CRUD, share string, limits, part-wise import, screen fitting, presets, packs | Profiles.lua:26-333, 354-768, 774-1010, 1013-1500, 1558-1628 |
| Whole-setup preset as data | Special.lua:13-404 |
| Plugin registry, API version gate, caller identification from the stack, refusal rules, plugin CPU timing | Plugins.lua:35-329, 334-346, 562-653 |
| Public API: events, frame lookups, settings read, holds/overrides, added defaults, hooks/wraps | API.lua:127-175, 3120-3278, 4316-4378, 4314; API.md |
| Taint scanner (/dui taint), auto-run when taintLog is on | Taint.lua:13-151 |
| Watchdog: registered invariants checked at calm moments, mended, culprit named | Watchdog.lua:16-116; only user: DaylightUI_Quests/Blizzard.lua:171 |
| Bug report window: version, other addons, one setup line, last errors (own log + BugGrabber) | BugReport.lua:33-229, 355-371 |
| Addon clash box at login: pick one per job, disable the rest per character | Clashes.lua:31-205; list in InstallerPages.lua:79 |
| Alts: ruleset from game rules, reachable characters, forget a character | Alts.lua:20-145 |
| Localisation: English key = fallback, own-locale file only in core toc, others in a load-on-demand addon | Locales/Locales.lua:32-111; DaylightUI.toc (locale lines); DaylightUI_Languages/*.toc |
| Packaging: one repo, core + 14 folders moved out as separate addons | .pkgmeta:8-23; each DaylightUI_*/*.toc has Dependencies: DaylightUI |
| Options declared as data, validated against defaults at login | Options/Registry.lua:1-130 |

## 2. How THEIRS does it

**Load and module split.** The core addon defines a global table. Each DaylightUI_<Name> folder is its own addon with a hard dependency on the core; the packager moves the folders out (.pkgmeta:8-23). A module file calls RegisterModule(name, def) at load (Core.lua:917-928); def carries defaults, options data, OnEnable, OnSettingChanged, OnSettingsChanged, OnStyleChanged, and the list of parts its files must define. Switching a module off = disabling its addon in the AddOns list for this character (Clashes.lua:49-60, Plugins.lua:452-464). A disabled module costs nothing: its files are never compiled. Note: 12 further feature groups (Character, Npc, Book, Inspect, Craft, Lfg, Mail, Social, Guild, Legacy, CombatText, Windows) live inside the core toc and cannot be unloaded this way.

**Enable order.** ADDON_LOADED for the core: DB.Init, palette, language, font (Core.lua:1173-1182). PLAYER_LOGIN: re-pick profile now the talent set is known, migrate, check core parts, enable every module each in its own guarded call, fire Login (Core.lua:1193-1213). A module that registers after login enables at once (Core.lua:926). EnableModule (Core.lua:970-988): parts check, plugin adoption, plugin-added defaults, bind mod.db to the active profile's table with defaults merged, register its options, apply held plugin overrides, call OnEnable(mod, db).

**Event flow.** One hidden frame; RegisterEvent appends to a list and returns false for an event the client lacks (pcall on the frame method, Core.lua:517-532). Every handler runs inside SafeCall so one failure does not stop the rest (Core.lua:498-505). A second list per event runs after all others (used for the logout strip so other logout handlers still see full settings, Core.lua:1216). RegisterUnitEvent makes one frame per (event, unit1, unit2) so the client filters and Lua never sees other units (Core.lua:538-560; 17 call sites).

**Error handling.** SafeCall = xpcall with a handler that appends the stack once per distinct first line (repeat errors skip the stack walk, Core.lua:361-375), then report() counts per first line and passes it to the game's error handler only on occurrence 1, 10, 100, 1000 (Core.lua:381-441). A secret error message is passed through untouched and counted under one shared key (Core.lua:420-425); a secret stack is dropped. A 20-entry session log feeds the bug window (Core.lua:388-414). SafeCallAs prefixes a plugin's name. They do not replace the global error handler. ~983 SafeCall mentions repo-wide. A test forbids new bare pcall that hides an error (tests/test_guards.lua:220).

**Secure frames and taint avoidance.** Rules, enforced by a source scanner with an allow-list (tests/test_guards.lua:40-100, 248, 266): no hooksecurefunc on a game object's method unless listed with a reason; no SetScript on a game global; no opening or defining the game's static popups (own Ask widget instead); never load the game's addons; never touch the objective tracker structurally; remove own entries from game tables by nil, never by writing false (Core.lua:693-696). Diagnostics: Taint.Scan walks _G, every game frame and five named game tables with issecurevariable and lists keys this addon wrote, keys only, never values (Taint.lua:98-126); it skips forbidden frames and frames inside its own (Taint.lua:48-82); it runs by itself 5 s after login only when the taintLog CVar is on (Taint.lua:147-151). Blocked actions are printed once per function, with a stack only when the dev addon is loaded (Core.lua:1302-1321).

**Secret values.** One predicate (Core.lua:564). Helpers return an empty or untouched value for a secret input instead of branching on it (FormatClock :55, MoneyString :99, StyleName :263-264, ItemLevel :314-333, CooldownStart :576). Addon-message payload and channel are checked before use (Core.lua:1285). Tooling: tools/api.lua says whether a game function can return secrets; the test stub wraps every faked API with the secrecy flags read from the game's own API documentation (tests/secret_api.lua:1-45), and source scans fail on a compare of a value from a secret-capable API without a check on the same line (tests/test_secrets.lua:128, 177, 247).

**Combat lockdown and restrictions.** AfterCombat(fn, key) runs fn now when out of combat, else queues; same key replaces the queued function in place (Core.lua:776-794). 258 call sites. AfterRestrictions is the same shape but "restricted" = combat OR any active addon restriction type except Chat; state is tracked from the ADDON_RESTRICTION_STATE_CHANGED payload because, per their comment, the query API answers false inside that event; state is re-read at PLAYER_LOGIN and PLAYER_ENTERING_WORLD so a reload inside a battleground starts correct (Core.lua:804-859). 38 call sites, for client-created aura buttons that refuse addon calls while auras are secret.

**Idle cost and throttling.** Soon(fn) coalesces bursts to the next frame (Core.lua:591-602). Style repaint: at most once a frame, and deferred entirely while an options slider is held (Core.lua:1009-1037, 1068-1072). Per-setting module notice while a slider is held: at most every 0.1 s, last value wins (Core.lua:1048-1065). Batch(fn) collects writes and tells each module once (Core.lua:1091-1102). Dotted paths are split once and cached (DB.lua:159-168). API reporters are gated by "does anyone listen" (API.lua:36-39, 222). A test measures Lua instructions per idle frame against a budget, lists every allowed idle OnUpdate with a reason, and fails on a ticker faster than 0.1 s (tests/test_lag.lua:1-30).

**Settings and defaults.** DUI:Get(scope, path) / DUI:Set(scope, path, value); scope is "general" or a module name; a module that is off returns nil (Core.lua:992-1003). Set writes, promotes an unsaved stand-in profile to a real one, then: general → style repaint; module → OnSettingChanged via AfterCombat keyed per setting (so combat changes apply after the fight, last value); always fires SettingChanged (Core.lua:1104-1136). Defaults are merged into the live profile at load and stripped again at logout so the file holds only changes (DB.lua:132-155, 1193-1207). No value validation in Set; validation is on the options rows.

**Options declaration.** Pure data: page {id, section, scope, defaults, groups}, group = card, item = {type, key, label, desc, min/max, values, hidden(get), disabled(get), reload, get/set/default}. Validate() runs on every page at login and checks each row against the defaults (key exists, type matches, default inside the slider range, default among dropdown values) (Options/Registry.lua:1-130). Rule in CONTRIBUTING.md:94-99: a new setting = default + one row with a description; search finds it.

**Profile storage.** Saved root: profileData[name] = {general, modules, positions, flags}, characters[key] = {profile, specProfiles, padProfile, lastSpec, guid, ...}, plus account-wide odds (DB.lua:189-196, 390). Pick order: controller profile, talent-set profile, character profile, standard, first by name (DB.lua:446-484). A new account runs on an unlisted, unsaved profile dropped at logout until the setup guide or the first real change keeps it (DB.lua:1063-1072, 1151-1159). Switching profile always needs a reload (Profiles.lua:1561-1601); live modules hold a direct reference to their profile table (DB.lua:1074-1077).

**Import/export.** Snapshot = copy, drop per-module "learned" paths (SKIP), strip defaults, add positions, Edit Mode layout text and the screen size (Profiles.lua:89-121). Text = prefix + game codec CBOR → compress → Base64 (C_EncodingUtil), so reading never runs code (Profiles.lua:125-143). Reading has hard limits: text length, unpacked bytes, table depth, node count, no shared tables, walked without recursion (Profiles.lua:148-200). Check() rejects a newer version and non-table parts and drops damaged positions (Profiles.lua:234-253). Build() drops values whose type differs from the default (Profiles.lua:816-827, 886-892). Import can take parts (appearance, each module, positions, layout) and can go into a new profile or the one in use (Profiles.lua:281-333, 1405-1431). Positions are refitted to another screen shape (Profiles.lua:354-768).

**Migration.** Three layers: (a) migrate(sv) at every init: structural moves, deleted debug keys, then per profile ~15 one-time boolean flags each guarding a "keep what the player had when the default changed" function (DB.lua:880-986); (b) fill(p): idempotent shape upgrades run on every profile fill (DB.lua:1029-1046); (c) DB.RegisterUpgrade for modules, run on created/copied/imported profiles (DB.lua:1182-1189, Profiles.lua:885). New profiles must be stamped with every flag by hand in two places (DB.lua:1068, Profiles.lua:867-880). tests/test_release_moves.lua + release_data.lua replay a previous release's saved data and require identical values and positions.

**Plugins.** API version {major, minor} = 1.32 (Plugins.lua:35). A plugin declares what it needs; mismatch = off with one line (Plugins.lua:56-77). Caller identity is read from debugstack: first addon folder that is not theirs (Plugins.lua:117-174). Addons that depend on the core without the title tag, or squat on the DaylightUI_ prefix, are refused (Plugins.lua:213-231). Plugins may add profiles but never replace or delete one (Plugins.lua:181-190; Profiles.lua:954, 1390, 1406). Temporary overrides of settings are remembered in saved data and put back at logout or after a crash (API.lua:3147-3278). Plugins may hook or wrap the addon's own tables only, never frames or game tables (API.md:684-701). /dui plugintime samples the client's addon profiler per plugin plus timed calls (Plugins.lua:562-653).

## 3. OURS

| Area | Where | How it differs |
|---|---|---|
| Namespace + helper kit | Core.lua:11-196 | Secret-safe readers are stronger: Readable/ReadField also reject secret tables (:94-103); Call/Read/PCall wrap missing/erroring/secret game calls (:107-147); Finite/Clamp (:74-85). THEIRS repeats `issecretvalue and issecretvalue(v)` inline in many places. |
| Module registry | Core.lua:1759-1944 | One addon, 100+ files in one toc. HB.NewModule at file load; OnEnable only when the saved switch is on; registrations are **staged** and applied only if OnEnable finished without error (:1785, 1928-1944). Off = no events, comm kinds or slash words, but the file is still compiled and its defaults merged (:1888-1891). Switch needs /reload (:1917-1924). |
| Events | Core.lua:1792-1826, 2125-2142 | One frame; core handlers table + module lists + ordered single-winner claims (RegisterClaim) which THEIRS lacks. No unit-filtered registration anywhere (0 uses of RegisterUnitEvent); Hazards.lua:272 and Pets.lua:233 take UNIT_AURA for all units and filter in Lua. |
| Error handling | Core.lua:201-205 (ReportError), Errors.lua | Every failure goes to the game handler every time; no throttle, no stack added (plain pcall loses it). Errors.lua replaces the global handler (:372-388), captures stack **and locals** at the raise site (:158-163), dedups by kind+message+first stack line (:96-116), keeps 10 sessions / 200 entries, relays place-only reports from followers to the leader (:119-154), re-entrancy guarded. Off by default and stands down when BugGrabber is loaded (:340-343). |
| After combat | Core.lua:1997-2018 | Key first, always queues (caller decides whether in combat), has Cancel, drain is re-entrancy safe. THEIRS runs now when out of combat. No after-restrictions queue; restriction state is read only in Hazards.lua:46-59, 269. |
| Settings | Core.lua:31-62, 2172-2233 | Flat keys in one DEFAULTS table that modules extend; duplicate key asserts (:1889). **Every write is validated** by CheckOption against the declared item (cycle/scale/slider/boolean/string, :2172-2197), also on import. Effects + SettingChanged callback (:2202-2210). No batch, no slider throttle. Defaults are merged into saved data and never stripped (FillDefaults :1463-1476). |
| Saved-data hardening | Core.lua:1478-1563 | SAVED_SHAPES validators drop damaged values at load with one chat line. THEIRS checks types only on import, plus an offline tool (tools/settings_check.lua). |
| Profiles | Profiles.lua:1-150, 340-560, 657-740 | Root table is the Default profile; others under .profiles with a metatable proxy for account keys (:56-65). Choice by pin → Main view → team role → Default (:82-93). **Live switch without reload**: diff values, run each changed setting's effect, fire ProfileChanged (:113-150); waits for combat/unlock mode. Layouts (positions) are separate from profiles and kept per view/role with screen-anchor zones (:372-540). |
| Share | Profiles.lua:743-870; ProfileShare.lua | Own flat text format "HB1:" with escapes, 16 KB / 500-entry caps (:746-748); every value re-validated through the setting's own check. Sent to team toons by chunked addon whispers with accept popup and undo (ProfileShare.lua:1-11, 26-28, 462-581). THEIRS: paste box only, but part-wise import. |
| Team | Team.lua, Core.lua:566-778, 1699-1757 | Protocol table with sender policy per message kind; no equivalent in THEIRS (their only comm is the version ping). |
| Locale | none | English only. |
| Patch safety | docs/code-rules.md:164-227; tests/blizzard/check.py, contracts.json | Every game touch point tagged to a contract and pinned against the client's UI source; patch-day diff. THEIRS has rule scans and a fetched copy of game code for tests but no pinning. |
| CPU probe | Core.lua:2076-2123 | Temporary /hb cpu times dispatcher handlers by event and module, with heap growth. THEIRS times only plugins. |
| toc | HaploBox.toc | 3 account saved variables + 1 per character; one OptionalDeps. |

## 4. Verdict table

| Feature | Verdict | Reason / evidence |
|---|---|---|
| Secret-value helpers | ours better | Typed readers and secret-table check (OURS Core.lua:94-114) vs one predicate + inline checks (THEIRS Core.lua:564, 55, 99, 133). |
| Secret-value test tooling | theirs better | Stub turns values secret from the game's API docs; source scans (THEIRS tests/secret_api.lua, test_secrets.lua:128-247). OURS stubs do not model this (tests/run.py docstring: "taint ... need the game"). UNVERIFIED how far OURS stubs fake secrets. |
| After-combat queue | equal | Same keyed-replace design. Theirs has run-now convenience (Core.lua:777-780); ours has Cancel and a safer drain (Core.lua:2004-2018). |
| After-restrictions queue | missing in ours | THEIRS Core.lua:804-859. OURS reads restrictions only in Hazards.lua. Needed only where we touch client-made aura buttons under restrictions; UNVERIFIED whether Kit.AuraRow does. |
| Unit-filtered events | missing in ours | THEIRS Core.lua:538-560; OURS Hazards.lua:272, Pets.lua:233 filter in Lua. |
| Error report throttle | theirs better | 1/10/100/1000 and stack once (Core.lua:361-441). OURS ReportError fires every time (Core.lua:201-204); Errors.lua runs debugstack + debuglocals on every repeat before the dedup (Errors.lua:158-170). |
| Error capture depth | ours better | Global handler, locals, sessions, team relay (Errors.lua). THEIRS sees only errors inside SafeCall, leans on BugGrabber (BugReport.lua:132-158). |
| Bug report bundle | missing in ours | THEIRS BugReport.lua:82-97, 221-229. Low need: one user. |
| Module isolation on failure | ours better | Staged registrations, nothing left behind (OURS Core.lua:1785, 1934-1941). THEIRS marks enabled before OnEnable and keeps whatever it registered (Core.lua:982-987). |
| Module off = zero cost | theirs better | Separate addon not loaded. OURS compiles all files (72k lines incl. data). But OURS can switch 61 fine-grained parts; THEIRS only 14 addons, the rest by settings. |
| Half-updated install check | missing in ours | THEIRS Core.lua:957-968. Not needed: one user, git checkout, tests load every file. |
| Settings write validation | ours better | OURS Core.lua:2172-2197. THEIRS Set writes anything (Core.lua:1104-1108). |
| Settings change throttle / batch | theirs better | Core.lua:1009-1102. OURS SetOption redraws per call (Core.lua:2226-2233). Matters only for sliders; UNVERIFIED whether ours lag. |
| Saved-file size | theirs better | Strip at logout (DB.lua:1193-1207). OURS writes all defaults. A changed default never reaches an existing value in OURS either way; THEIRS handles that with flags. |
| Damaged saved data | ours better | Load-time shape checks (OURS Core.lua:1522-1563). |
| Profile switch | ours better | Live, no reload (OURS Profiles.lua:141-150). THEIRS always reloads (Profiles.lua:1561-1601). |
| Profile share format safety | equal | Both never execute input and cap size. THEIRS adds depth/node/alias limits needed by CBOR (Profiles.lua:148-176); OURS format is flat so depth cannot explode (Profiles.lua:746-748). |
| Part-wise import, screen fitting of shared positions | theirs better | Profiles.lua:281-333, 354-768. OURS shares whole profiles; layouts already travel as anchor-zone offsets (ProfileShare.lua:7-9). Heavy; not needed for a team on one owner's screens. |
| Team delivery of profiles | missing in theirs | OURS ProfileShare.lua. |
| Migration of saved data | n/a by rule | OURS forbids it before first stable (docs/code-rules.md:23-27). THEIRS carries ~500 lines (DB.lua:486-1026). |
| Taint scanner | missing in ours | THEIRS Taint.lua. Cheap, and Roundoff has open taint boxes. |
| Watchdog | missing in ours | THEIRS Watchdog.lua; one registered check in the whole suite. Heavier than we need. |
| Clash box | missing in ours | THEIRS Clashes.lua. OURS owner retires addons by hand (Roundoff principle 7). Not needed. |
| Touch-point traceability | ours better | OURS docs/code-rules.md:164-227. THEIRS has an allow-list for hooks only (test_guards.lua:248). |
| Idle-cost regression test | theirs better | tests/test_lag.lua. OURS has test_cpu.lua for the temporary probe only. |
| Plugin API | missing in ours | Not wanted (YAGNI). |
| Localisation | missing in ours | Not wanted now. |
| Peer version ping | missing in ours | Not needed: one owner. |
| Options as data | equal | Both declare rows as data. THEIRS validates rows against defaults at login (Registry.lua:69-130); OURS validates values against rows at write (Core.lua:1867-1881). |

## 5. Ideas worth adopting (value against effort)

1. **Unit-filtered event registration.** Behaviour: a module asks for an event for named units and the client filters. Land in Core.lua as `Module:RegisterUnitEvent(event, fn, unit1, unit2)` beside RegisterEvent (one small frame per key, staged like the rest, timed by /hb cpu), then use it in Hazards.lua:272 and Pets.lua:233 (drops two Lua filters). Small, removes work per UNIT_AURA in a crowd. Check the frame method on the Forever UI source first. Feeds 01.10/01.11.
2. **Throttle repeated error reports and skip the stack walk on repeats.** In Errors.lua, look the message up before calling origin(): a repeat only bumps the count; debugstack/debuglocals run for a new message only. Key by kind+message (the message already carries file:line); this removes the first-stack-line part of the key. In Core.lua ReportError, hand the same first line to the game handler at 1, 10, 100, 1000 only. ~20 lines, removes a little. Protects frame rate when a per-event handler breaks in a fight.
3. **Taint list command.** Behaviour: list keys of `_G`, of game frames and of a few game tables whose last writer is HaploBox, keys only. Land as a slash word in Errors.lua (already the "advanced" diagnostics part, off by default); ~60 lines; add a touch-point contract for issecurevariable/EnumerateFrames. Gives 06.4, 10.8 and 01.5 a measurement instead of "play and watch". KISS: no auto-run, no allow-table until a false positive shows.
4. **Run-now form of AfterCombat.** Many OURS call sites pair `InCombatLockdown()` with HB.AfterCombat (19 files use the queue, 35 files test lockdown). A second entry point "run now or after combat" in Core.lua would remove those branches. Would remove code; do it only as a sweep in 10.6, not now. UNVERIFIED how many pairs are plain enough to fold.
5. **Idle budget test.** A behaviour test that logs in with every part on, advances frames with no events, and fails when a shown frame has an OnUpdate not on a short allowed list (OURS has 9 files with OnUpdate). Land in tests/ (new test file using stubs.lua). Medium effort: needs the stub to enumerate frames and scripts. Skip the instruction-count budget: lupa cannot count instructions cheaply. UNVERIFIED stub support.
6. **After-restrictions queue.** Only if a real error shows a client-made aura button refusing a call outside combat (battleground, boss). Then: generalise Hazards.lua:46-59 into Core.lua and key it like AfterCombat. Do not build ahead.
7. **Strip defaults at logout.** Would shrink saved files and let a changed default reach untouched settings. Conflicts with the live-switch diff and SAVED_SHAPES only slightly, but adds a logout step and a class of bugs (THEIRS needed a "last" event lane for it, Core.lua:1216). Their way is heavier than we need; skip.

Not worth adopting: module addons (61 switches would need as many toc files, and the game junction setup), plugin API and stack-based caller identification, clash box, watchdog, bug window, version ping, CBOR share strings (our flat format is validated key by key), part-wise import and screen fitting, the one-time-flag migration scheme, load-on-demand languages.

## 6. Keep (OURS better or unique)

- Staged module start: a failed OnEnable leaves no handler, comm kind or slash word (Core.lua:1785-1805, 1928-1944).
- Value validation on every write and import (Core.lua:2172-2197; Profiles.lua:879-890).
- Load-time shape checks of saved data (Core.lua:1478-1563).
- Live profile switch with per-setting effects (Profiles.lua:121-150), and layouts separate from profiles.
- Typed secret-safe readers (Core.lua:70-114, 144-147).
- Error catcher with locals, sessions and follower relay (Errors.lua).
- Ordered single-winner event claims (Core.lua:1814-1826).
- Message protocol with sender policy, send queue and lanes (Core.lua:338-534, 1699-1757, 1946-1991).
- Touch-point contracts and patch-day pin check (docs/code-rules.md:164-227).
- No migration code and no compatibility paths (docs/code-rules.md:19-27).
- Per-handler CPU and heap probe by module (Core.lua:2076-2123), though temporary (Roundoff 10.3).

## 7. Their known problems (do not inherit)

- **Realm in the character key.** The client began returning an empty realm; every character looked reset (CHANGELOG.md:1122, 1136). Fix needed ~180 lines of key repair by saved realm, class and GUID (DB.lua:213-388). OURS keys by HB.Norm(name) and HB.CharKey(); UNVERIFIED how ours behaves with an empty realm (Core.lua:218-252 reads the normalized realm with a fallback).
- **Same first name shared one entry** (CHANGELOG.md:1997; DB.lua:292-307).
- **Defaults vs saved settings lost after setup or profile update** (CHANGELOG.md:2416): the cost of merge-at-load/strip-at-logout with replaceable profile tables; Repoint exists for it (DB.lua:1079-1081, Profiles.lua:1389-1397).
- **Flag sprawl.** Each changed default adds a flag in three places (DB.lua:916-979, 1068; Profiles.lua:867-880). Forgetting one flips a setting for new or copied profiles.
- **Blocked actions**: ~30 changelog fixes (CHANGELOG.md:47-3250 search "blocked"), e.g. bags after a bank visit (:1487, :2841), world map after their windows (:342, :509), layout save loop on install (:3241). Their guards encode the causes (tests/test_guards.lua:40-100). The bank/bag one matches OURS roadmap R029 (01.3-01.5).
- **Open, unexplained: all nameplates vanish until reload** (CONTRIBUTING.md:103-118). A tainted copy of nameplate CVars is suspected and reported in the bug line (BugReport.lua:58-78). Lesson: writing certain CVars from addon code leaves a tainted cached value until reload; OURS HB.HoldCVar (Core.lua:1047) writes CVars. UNVERIFIED whether any CVar we hold is in the client's cached registry.
- **Hooks on game objects** broke protected calls on this client; rule now forbids them outside an allow-list (CONTRIBUTING.md:59-61). OURS has hooksecurefunc in 24 files, each tagged to a contract; keep that discipline.
- **Taint tool errors of its own** (CHANGELOG.md:3048: secret frame names; fixed by Taint.lua:87-96). If we build idea 3, treat debug names as possibly secret from the start.
- **Core cannot be modular where it matters**: twelve window suites are compiled into the core toc; only the settings switch them. 340k lines for one feature set is the price of presets, plugins, motion and nine languages.
- Their SafeCall hides errors from an external handler except at 1/10/100/1000; an error outside SafeCall is invisible to /dui bug without BugGrabber (BugReport.lua:113-116).

## 8. Their tests for this area

Runner: LuaJIT, tests/run.lua, each file in its own process, 340 files; tests/stub.lua is the fake client; tools/fetch_blizzard.py pulls the game's UI code; CI runs on pull requests (.github/workflows/test.yml).

| File | Tests | What it checks |
|---|---|---|
| tests/test_core.lua | 37 | Print, events with payload, callback order, AfterCombat (now, queued order, key replace, error isolation), report throttle 1/10/100/1000, secret error and secret stack, slash help, name styles, version ping, missing-file module, /dui taint (4 cases), money/time formatters, game pattern |
| tests/test_db.lua | 35 | Fresh defaults, saved values kept, module enable at/after login, duplicate names, failing OnEnable isolated, dotted paths, slider-held throttle, combat-deferred setting, saved table replaced, logout strip and its order, one test per migration |
| tests/test_profiles.lua | 68 | Export/import round trip, bad text reasons, wrong-type and damaged-position drop, default merge migration, unsaved stand-in life cycle, per-character / dual spec / controller picks, rename/delete fallbacks, part-wise import and export, character key repair (3) |
| tests/test_plugins.lua | 21 | toc-derived fields, title tag and category, version gate, error names the plugin, refusal by name/folder, caller from stack, profiles protected from plugins |
| tests/test_plugin_quarantine.lua | 10 | Plugin options cannot land on core pages |
| tests/test_watchdog.lua | 11 | Quiet when well, culprit named once, mend, repeat threshold, never in combat |
| tests/test_bugreport.lua | 23 | Addon list, no names leaked, error log size/order/stack-once, BugGrabber merge |
| tests/test_clashes.lua | 12 | Rows, picks disable the right side, keep-both memory, waits for setup |
| tests/test_special.lua | 7 | Preset holds nothing personal, stays on screen at other sizes |
| tests/test_secrets.lua | 13 | Stub secrecy from API docs; source scans for unguarded compares |
| tests/test_guards.lua | 12 | Banned patterns with allow-list; Lua 5.1 ambiguous syntax; no new bare pcall; hook allow-list; parts lists; toc versions; media present |
| tests/test_hygiene.lua | 20 | No debug leftovers, no accidental globals, tests load every shipped file, strings go through L |
| tests/test_lag.lua | 8 | Idle OnUpdate list, instruction budget, ticker floor |
| tests/test_hostile_*.lua + hostile.lua | 4 files | Every event, timer and setting exercised inside a 40-player match, in combat and in a boss fight; any error fails |
| tests/test_panel_taint.lua | UNVERIFIED count | Game panel manager vs their windows |
| tests/test_release_moves.lua | UNVERIFIED count | A previous release's saved data gives the same values today |
| tools/settings_check.lua | tool | Saved file vs defaults: wrong types, stale keys, unknown modules |

OURS for comparison (tests/, lupa Lua 5.1): test_core_review 32, test_modules 24, test_profiles 30, test_profileshare 54, test_errors 38, test_settings 10, test_protocol 35, test_cold_load 2, test_saved_fixtures 2, test_dependencies 4; 2281 in all per Roundoff-Plan.md:69.

## 9. Roundoff boxes this area touches

| Box | Touches | Could their approach close it? |
|---|---|---|
| 01.3-01.5 (bank taint, blocked bag use) | taint path | Partly. A taint list (idea 3) would show BankPanel/bag globals written by HaploBox right after a bank visit, turning "likely cause" into a reading. Their changelog had the same symptom twice (CHANGELOG.md:1487, 2841); how they fixed it is in the Bags module, outside this area. |
| 01.10, 01.11 (busy-city cost) | event dispatch | Partly. Unit-filtered registration (idea 1) removes all-unit UNIT_AURA delivery for Hazards and Pets. Whether those are the costly ones needs the owner's /hb cpu lines first. |
| 05.5 (error window check) | Errors.lua | No. Ours is the richer design; idea 2 only hardens it. If built before the owner's check, the check covers it. |
| 05.6 (buff watch send), 06.5 (profile sending) | ProfileShare.lua | No. They have no team delivery. |
| 06.1, 06.4, 10.8 (no blocked action with every part on) | taint, lockdown | Partly. The taint list gives a pass/fail reading after a session; their guard list (tests/test_guards.lua:40-100) is a checklist of causes to compare our hooks against. Still needs the owner's play. |
| 10.3 (remove /hb cpu and probes) | Core.lua:2076-2123 | No. Note: an idle-budget test (idea 5) would be the lasting replacement for the cost question; decide before deleting the probe. |
| 10.5 (touch-point check) | new game calls | Ideas 1 and 3 add touch points (frame RegisterUnitEvent, issecurevariable, EnumerateFrames) that need contracts and pins. |
| 10.6 (cleanup audit) | AfterCombat call sites | Idea 4 (run-now form) is a candidate finding for the audit. |
| 07 (abandoned, D005) | settings throttle, look options | Their slider throttle/batch belongs here; stays dropped. |
