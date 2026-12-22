# Cleanup audit, 2026-12-04 (HaploBox addon, branch all-in-one)

Read-only teardown review of D:/repos/HaploBox-dev at 5c8416e ("Close out the combat features after the owner's in-game checks"). Nothing in the repository was changed except this report. The report recommends; it does not delete. The working tree had two uncommitted plan files (docs/plans/archive/combat/manual-actions.md, pre-mortem.md); they are out of scope.

Earlier reports were read first: docs/reviews/cleanup-audit-2026-12-03.md (its Outcome and triage) and docs/reviews/code-review-2026-12-04.md. Items triaged there are not reported again. Deferred to a new plan: P3, P4/P5, P6/O2. Won't fix: M3, M4, R1-R3, P7, P10, S9, S10. Where a finding here touches one of those, it says so and only adds what is new.


## Outcome (2026-12-04)

Triaged with the owner and reviewed with Codex.

**Done:** H1, H2 and S3 (dead export, stubs and a no-op test step removed); M1 (the decurse bar stays shown in unlock mode through a redraw, with a test); M2 (the 14 single-file functions are local; the owner has no `/run` macros that call them); M3 (Meters' `partyWithMe` built on `HB.PartyUnits`); P1 for Core.lua:1176 (`teamMembersInRaid` uses `groupUnits`); P3 for Meters (`HB.Unlock.RectOf` is the one rectangle helper); P4 (`HB.Profiles.CheckLayout` is the one check for saved meter corners and docks; a NaN corner is refused, with a test); S1, S2 (README and fork-integration wording); R1 (owner: remove; the layout-share message, `dropLegacy` and their tests are gone); R2 (owner: every toon has loaded a later build; the Hazards sound migration is gone, the sound test now checks the defaults).

**Also done:** luacheck 1.2.0 runs as the first stage of `python tests/run.py` (settings in `.luacheckrc`); its 18 first warnings are fixed (one was M1). The code rules and the review checklist are in docs/code-rules.md; AGENTS.md and CLAUDE.md point to them.

**New plan (refactor backlog R008 to R010 in docs/roadmap.md):** P1's Core.lua:632 and Cast.lua:196 with the deferred P3 of 2026-12-03; P2; P5; O2.

**Owner decision pending:** S4 (test seams).

**Won't fix:** O1 (harmless guards; removed when a file is touched anyway; M2 already removed the same-file ones); S5 (the older Desk audit's history, as S9 before).

**Saved-data contract for P4:** meter corners and docks are written only by Meters itself, always as numbers, and Lua SavedVariables keep the number type. The toon's own saved corners are checked for finite numbers only (no size limit, since a screen can be wider than 10000 UI units) and are still moved onto the screen for display without rewriting the saved value. Imports and profile copies keep the 10000 limit.

## 1. Executive summary

**Examined:**
- What changed since ec50992 (`git diff ec50992..HEAD --stat`: 79 files, +5639/-1568). The big changes: Share.lua (layout share) removed; Core.lua +428 lines (team list editing, after-combat queue, raid window size); Meters.lua +334 (resize and docking in unlock mode); Profiles.lua +227; Unlock.lua +185 (undo); Options.lua +152.
- For the usage checks, the whole addon: all 31 Lua files in HaploBox.toc, HaploBox.toc, Bindings.xml, README.md, docs/design-notes.md, docs/compliance.md, docs/fork-integration.md, docs/roadmap.md, docs/render_docs.py, tests/ (run.py, stubs.lua, helpers.lua, 41 test files).

**Not examined:** desk/ (audited separately), Licenses/, docs/plans/ (except as an exclusion in the plan-label search), Media/, Sounds/, concept/ (references only). No vendored libraries exist. Syndicator and LegacyTracker source was not opened.

**Tooling:** `where luac` and `where lua`: not installed. Nothing was installed or fetched. `python tests/run.py` passes: Lua 5.1 syntax of every TOC file, the key binding check, and 736 of 736 behaviour tests. Dead code was found by scripted search over the file contents:
- every `HB.<name>` definition (single and multi-assignment), counted by whole word in each addon file, in tests, Bindings.xml, README and docs;
- every file-level `local` and `local function`, counted for reads (not only writes) in its own file;
- every settings key in Core's DEFAULTS and in each module's `defaults` (97 keys), including string-built keys (`"meterKind" .. i` and the like);
- every sound event (15), slash word (14 module words, 21 core words), and addon message kind (18 in POLICY);
- every global function a test stub defines, against addon code and tests;
- each candidate was then read in context.

**Hidden-usage channels checked for every removal candidate:** the string-keyed REDRAW list (Profiles.lua:221-224, the only `HB[...]` lookup); `_G[...]` lookups (all Blizzard frame names and BINDING_NAME strings); Bindings.xml (and run.py's check of it); README and docs macro text (`/run`, `/click`); SLASH words; addon message kinds; SavedVariables keys (DEFAULTS, the Profiles LAYOUT validators, ProfileShare CORNERS); `hooksecurefunc` targets; Options rows built from module `options` tables (`run =`, `build =` closures); tests.

**Clean (checked, nothing to report):**
- Every one of the 97 settings keys is read. Every one of the 15 sound events is played. Every message kind in POLICY has a handler and a sender; the layout share's U and A kinds are gone.
- Every slash word is in the README commands table.
- No TODO, FIXME, XXX or HACK in shipped code.
- Plan labels: none in shipped Lua, TOC, Bindings.xml, README, tests or the shipped docs. (Search hits for "Slice" are the game's `NineSlice` tooltip field, not plan words.) Only the older audit report for Desk quotes "PM-2"; see S5.

**Headline:** the code is in good shape, and the 2026-12-04 code review closed most duplication. What is left is small:
- one export whose only caller left with Share.lua (`HB.PartyFrameScale`);
- one write-only local in Dispels that hides a small unlock-mode bug;
- 14 exports used only in their own file (the code review's X2 rule, not applied to these);
- dead test stubs;
- a few hand-written party loops and geometry helpers that the new helpers could replace, mostly in the new Meters code;
- one README paragraph that does not list the decurse bar and meter windows in unlock mode.

**Counts:** 2 high-confidence, 3 medium, 2 risky (keep), 5 duplicate/parallel, 2 over-engineered, 5 stale docs/tests.

---

## 2. High-confidence safe cleanup

### H1. HB.PartyFrameScale has no caller since the layout share was removed
- **Category:** dead code (export)
- **Where:** Party.lua:1434 `function HB.PartyFrameScale() return container and container:GetScale() or HB.db.partyScale or 1 end`
- **Evidence:** at ec50992 its only caller was Share.lua:74 (`local p, s = db.partyPos, HB.PartyFrameScale()`). Share.lua was deleted in 69b8ef0. Today a whole-word search finds only the definition: no addon file, no test, no Bindings.xml, no README or docs line, not in the REDRAW list.
- **Confidence:** High. **Risk:** Low.
- **Hidden-usage channels ruled out:** REDRAW strings, `_G`, Bindings.xml, tests, README and docs (no `/run` macro), Options tables, message kinds, saved keys (it is not a key).
- **Recommended action:** delete the line.
- **Verification:** `git -C D:/repos/HaploBox-dev grep -n -w PartyFrameScale` returns only Party.lua:1434 before, nothing after; `python tests/run.py` 736/736.
- **Triage:** fix now.

### H2. Test stubs for game APIs the addon no longer calls
- **Category:** dead code (tests)
- **Where:** tests/stubs.lua:694-697 `StaticPopupDialogs` and `StaticPopup_Show`; tests/stubs.lua:161-163 `CombatLogGetCurrentEventInfo` (and its comment "W.clog holds the current event's values"); tests/stubs.lua:113-137 `RegisterUnitWatch`, `UnregisterUnitWatch`, `unitWatchTick`, `watchedUnit`; tests/test_healer.lua:313 `unitWatchTick()`.
- **Evidence:**
  - `StaticPopup_Show`: the addon's own questions use `HB.UI.Ask` since f44f9fe (stubs.lua:699 says so). No addon file calls `StaticPopup_Show` or reads `StaticPopupDialogs`. Keep `StaticPopup_Hide` and `StaticPopup_Visible`: Core.lua:1437-1438 and Death.lua:21-31 call them.
  - `CombatLogGetCurrentEventInfo`: no addon file calls it (heals are sized from the spell text since cd26e9a; the design rule S-5 forbids the combat log). No test sets `W.clog`.
  - `RegisterUnitWatch`: the last addon call went in 133d35f. No addon file calls it, so `W.watched` stays empty and `unitWatchTick()` in test_healer.lua:313 does nothing.
- **Confidence:** High. **Risk:** None for the addon (test files are not in the TOC).
- **Hidden-usage channels ruled out:** these are stub globals; the only callers could be addon files or tests, and a search of both finds none (besides test_healer.lua:313).
- **Recommended action:** delete the stubs listed and the no-op line in test_healer.lua:313. If a later feature calls one of these APIs, its stub comes back with its test.
- **Verification:** `git -C D:/repos/HaploBox-dev grep -n -w -E "StaticPopup_Show|StaticPopupDialogs|CombatLogGetCurrentEventInfo|RegisterUnitWatch|UnregisterUnitWatch|unitWatchTick|watchedUnit"` returns nothing after the change (docs/plans excluded); `python tests/run.py` 736/736.
- **Triage:** fix now.

---

## 3. Medium-confidence cleanup requiring verification

### M1. Dispels writes `previewing` but never reads it (unlock mode can lose the decurse bar)
- **Category:** dead local hiding a latent bug
- **Where:** Dispels.lua:433 `local previewing = false`, written at Dispels.lua:446; `applyBar` at Dispels.lua:405-419.
- **Evidence:** the other unlock elements read their flag when they redraw: Auras.lua:365, Lead.lua:460, Meters.lua:469, Party.lua:1322. Dispels only sets it. `preview(true)` shows the bar (`bar:SetShown(on or barOn)`), but any later `update()` while unlock mode is open (roster change, ProfileChanged, the `LayoutPartyFrame` hook at Dispels.lua:466) runs `applyBar`, and with the decurse bar switched off it hides the bar (Dispels.lua:417). Its box in unlock mode then stands over nothing. No test covers the decurse bar in unlock mode (`Mover("decurse")` is not used in tests).
- **Confidence:** Medium (code reading; not seen in game). **Risk:** Low.
- **Hidden-usage channels ruled out:** a file-local; nothing outside can read it.
- **Recommended action:** read the flag in `applyBar`: when the bar is off, show it while `previewing` and hide it otherwise (out of combat, as now). Add a test in tests/test_unlock.lua or tests/test_dispels.lua: decurse bar off, unlock open, fire GROUP_ROSTER_UPDATE, the bar stays shown; close unlock, it hides. Do not just delete the local: that keeps the bug.
- **Verification:** the new test; `python tests/run.py`.
- **Triage:** fix now (small, with a test).

### M2. Fourteen exports are used only in their own file
- **Category:** dead export lines (same rule as code review X2)
- **Where:** Core.lua:402 `HB.IsFFA` (used at 2082), Core.lua:894 `HB.DeclineTeam` (1759), Core.lua:1743 `HB.ShowTeamOffer` (870, 1748), Core.lua:1763 `HB.HideTeamOffer` (852, 886); Whispers.lua:129 `HB.Reply` (152-153); Party.lua:251 `HB.FormatMoney` (677, 869); Indicators.lua:106 `HB.ManaRuleSupported` (132); Auras.lua:101 `HB.HotNames` (159); Lead.lua:397 `HB.OnRoleControlsPending` (314, 337); Cast.lua:290 `HB.SetAssistCast` (306); ClickCast.lua:443 `HB.BuildClickEditor` (30); ClickBind.lua:307 `HB.ToggleClickBind` (320, 355); Supplies.lua:457 `HB.TradeGive` (541); Options.lua:1109 `HB.OpenUnlockFromSettings` (35).
- **Evidence:** each name appears only in its own file and in no test, binding, README or docs line. All existed at ec50992 and 26ff5c5, so the code review's X2 pass (c9b5bc1) missed them. Several are reached through a same-file guard (`if HB.ShowTeamOffer then`) only because they are defined further down the file.
- **Confidence:** Medium. A player's own `/run HaploBox.X()` macro could call one; none is documented.
- **Risk:** Low.
- **Hidden-usage channels ruled out:** REDRAW list (none of them is in it), `_G`, Bindings.xml, tests (zero uses), README and docs (no `/run` macro names them), Options rows (`run =` and `build =` closures are in the same file), slash words (registered with the function value, which a local keeps).
- **Recommended action:** make each a `local function` (a forward declaration where it is called above its definition) and drop the now-pointless `if HB.X then` guards around them. Keep `HB.OptionsSelect` (won't fix, earlier M4).
- **Verification:** `git -C D:/repos/HaploBox-dev grep -n -w -E "IsFFA|DeclineTeam|ShowTeamOffer|HideTeamOffer|FormatMoney|ManaRuleSupported|HotNames|OnRoleControlsPending|SetAssistCast|BuildClickEditor|ToggleClickBind|TradeGive|OpenUnlockFromSettings" -- "*.lua"` shows no `HB.` prefix after; `HB.Reply` checked the same way; `python tests/run.py` 736/736.
- **Triage:** fix now (one change, no behaviour change).

### M3. Meters keeps its own `groupUnits` with a different meaning
- **Category:** duplicate helper / confusing name
- **Where:** Meters.lua:95-101 `local function groupUnits()` (player first, then party1-4; never raid units), used at Meters.lua:105, 197, 494. Core.lua:459-469 `HB.GroupUnits` means "party1-4, or raid1-N in a raid, without the player in a party".
- **Evidence:** the same name with two meanings invites a wrong swap later. The body repeats `HB.PartyUnits` (Core.lua:437-445) by hand.
- **Confidence:** High that it duplicates; Medium on the exact replacement (Meters wants the player first).
- **Risk:** Low.
- **Hidden-usage channels ruled out:** a file-local.
- **Recommended action:** rename it (for example `partyWithMe`) and build it from `HB.PartyUnits()`: `{ "player", unpack(...) }` when in a party and not in a raid.
- **Verification:** `python tests/run.py` (test_meters covers threat and the aggro warning).
- **Triage:** fix now.

---

## 4. Risky cleanup candidates (keep for now)

### R1. Compatibility paths for the removed layout share
- **Category:** legacy code, time-boxed
- **Where:** Core.lua:2070-2071 (`/hb frame share` and `/hb frame undo` print "layout sharing is gone"); Profiles.lua:295-307 `dropLegacy` (removes `uiBackup`, `shareNewest`, `shareLastId` at every load); tests/test_modules.lua:231-242 (an old `layoutshare = false` switch is harmless; the two words print the message).
- **Evidence:** main (a032990, the v0.9.0 line the game loads) still ships Share.lua. Players' saved settings there hold these keys, and their macros may use `/hb frame share`. So these paths matter on the first load after all-in-one is merged.
- **Confidence:** High that they are legacy. **Risk:** Medium if removed early (stale saved data stays; old macros print nothing useful).
- **Hidden-usage channels ruled out:** saved variables (the very reason to keep them), slash words.
- **Recommended action:** keep. Remove in the first release after the merge, once every toon has loaded it once. Add a roadmap backlog line so the removal is not forgotten.
- **Triage:** won't fix now (needed for the merge); new plan item at release.

### R2. Hazards sound migration from file paths to file IDs
- **Category:** legacy migration
- **Where:** Hazards.lua:270-285 `OLD_DEFAULTS`, `migrateSounds` (runs at enable and on every ProfileChanged).
- **Evidence:** added in 50fbd9c (2026-12-03). Hazards.lua is not on main (`git cat-file -e main:Hazards.lua` fails). Only toons that ran the all-in-one branch between the first Hazards commit and 50fbd9c can hold the old paths, that is, only the owner's own toons.
- **Confidence:** Medium (depends on which toons loaded that build). **Risk:** Low: without it, an old path plays no sound, and the Sounds page can fix it.
- **Hidden-usage channels ruled out:** saved variables (`sounds.hazardSelf`, `sounds.hazardFollower`) are the only channel.
- **Recommended action:** ask the owner whether every toon has loaded a build after 50fbd9c. If yes, delete the 16 lines; if not sure, keep until the merge to main.
- **Triage:** owner decision; fix now if the owner says yes.

---

## 5. Duplicate or parallel systems

### P1. Party and raid loops written by hand next to HB.PartyUnits and HB.GroupUnits
- **Category:** duplicate helper
- **Where:**
  - Core.lua:1176-1185 `teamMembersInRaid` loops `raid1..N` by hand; `groupUnits()` (Core.lua:459) does the same loop two hundred lines up.
  - Core.lua:632 `SetTeamFromGroup` lists `{ "player", "party1", ..., "party4" }`.
  - Cast.lua:196 `teamTank` lists the same five tokens.
  - Hazards.lua:105-109 `followerUnits` loops `party1..4`.
  - Pets.lua:216-221 loops `raid1..N` or `party1..4` (the same as `HB.GroupUnits` plus the player).
  - Meters.lua:95-101 (see M3).
- **Evidence:** c8ae659 moved Party, Cast's leader lookup and Lead to the shared helpers; these copies stayed. The 2026-12-03 P3 (deferred, new plan) already lists Hazards, Meters and Pets. New here: Core.lua:632, Core.lua:1176, Cast.lua:196.
- **Confidence:** High. **Risk:** Low for Core and Hazards; Medium for Cast.lua:196 (secure Heal tank path; token order matters).
- **Survivor and migration:** `HB.PartyUnits` / `HB.GroupUnits`. Do Core.lua:1176 now (same file, same semantics: `UnitExists` filter, raid only). Add Core.lua:632 and Cast.lua:196 to the P3 plan's list; move Cast last, with its tests.
- **Verification:** `git -C D:/repos/HaploBox-dev grep -n -E '"party" \.\.|"raid" \.\.|"party1"' -- "*.lua"` shrinks to Core's helpers, HeaderName (P3) and Heals' resolve (P3); `python tests/run.py`.
- **Triage:** fix now for Core.lua:1176; the rest new plan (P3).

### P2. Three "team members in my group" helpers in Core
- **Category:** parallel helpers
- **Where:** Core.lua:447-456 `teamMembersInGroup` (party only, raw names; also `HB.TeamMembersInGroup`, used by Heals.lua:212, 254), Core.lua:472-480 `HB.TeamMembersHere` (party or raid, normalised names; Core.lua:1452, Quests.lua:131), Core.lua:1176-1185 `teamMembersInRaid` (raid only, raw names).
- **Evidence:** code review D1 asked for "one team-members helper with scope and online options". Today there are three, with different scopes and different name forms (raw for whispers, normalised for comparisons).
- **Confidence:** Medium (merging needs care with the name form). **Risk:** Low-medium (who gets stats, window sizes and heal whispers).
- **Survivor and migration:** one `HB.TeamMembers(scope)` with scope `"party"`, `"raid"` or `"any"`, returning raw names; callers that compare use `HB.Norm`. Move callers one at a time with their tests.
- **Triage:** new plan (fold into P3, "group helpers").

### P3. A frame's rectangle in UIParent units is computed five times
- **Category:** duplicate geometry helper
- **Where:** Unlock.lua:40-46 `rectOf`; Meters.lua:552-558 `topLeft`; Meters.lua:682-686 (resize start); ClickBind.lua:243; Party.lua:1448 `toOwn`.
- **Evidence:** each computes `frame:GetEffectiveScale() / UIParent:GetEffectiveScale()` and multiplies `GetLeft`/`GetTop`. The two Meters copies are new since ec50992.
- **Confidence:** High. **Risk:** Low.
- **Survivor and migration:** export Unlock's `rectOf` (for example `HB.Unlock.RectOf(frame)`, returning left, bottom, width, height) and use it in Meters (top = bottom + height). Leave Party's `toOwn` (the opposite direction) and ClickBind (one-off spellbook placement) unless touched.
- **Verification:** `python tests/run.py` (test_unlock and test_meters cover moves, resize and docking).
- **Triage:** fix now for the Meters copies; the rest opportunistic.

### P4. Saved meter docks and corners are validated twice
- **Category:** parallel validation
- **Where:** Profiles.lua:394-409 (`meterDock(i)`, `corner`), used for import and profile copies; Meters.lua:266-269 `savedCorner` and Meters.lua:300-307 `rawDock`, used when drawing.
- **Evidence:** both check "to is a whole number 1-3, not itself, the side is known, off is a number within 10 000". They must stay in step by hand. `savedCorner` checks only `tonumber`, so it accepts NaN or huge values that `corner` in Profiles refuses.
- **Confidence:** Medium. **Risk:** Low (saved values normally come from Meters itself).
- **Survivor and migration:** Profiles' validators. Export one checker (for example `HB.Profiles.CheckLayout(key, value)`, built from the LAYOUT table) and call it from `savedCorner` and `rawDock`; Meters keeps only its loop check in `dockOf`.
- **Verification:** a test with `meterPos1 = { 0/0, 100 }` places the window at its default; `python tests/run.py`.
- **Triage:** fix now (small) or with P5.

### P5. Finite-number and clamp checks written six ways
- **Category:** duplicate helper
- **Where:** Core.lua:146-150 `HB.ScreenSize`, Core.lua:1907 (partyScale in `CheckOption`), Party.lua:212-215 `dim`, Auras.lua:251-257 `clampPos`, Profiles.lua:373-375 `finite`, Meters.lua:262 `clamp` and Meters.lua:305.
- **Evidence:** each checks `v == v` and `math.huge` by hand, then clamps or refuses. They differ on purpose in what they do with a bad value (default, nil or clamp), but the "is it a usable number" test is the same.
- **Confidence:** Medium that one helper pays. **Risk:** Low.
- **Survivor and migration:** `HB.Finite(v)` and `HB.Clamp(v, lo, hi)` in Core's helpers; each caller keeps its own fallback.
- **Triage:** new plan (small helpers pass), or opportunistic when a file is touched.

**Checked, no action:** the unlock preview flag per element (Party, Auras, Lead, Dispels, Meters) is each element's own state, not a copy. `HB.AfterCombat` has two users (team and profile offers); the remaining per-module deferrals stay as triaged in P7 (won't fix). `HB.GroupStatus` is called several times per stats send (Core.lua:1143-1170), but stats go at most once a second, so caching it is not worth it.

---

## 6. Over-engineered areas

### O1. Always-true guards before calling a function that always exists
- **Where:** guards `if HB.X then HB.X() end` where X is defined in Core, Options (not modules, always loaded) or the same file: Core.lua:684, 798, 802, 852, 870, 886, 1034, 1387, 1949, 1973, 2087, 2091; Profiles.lua:235, 330, 335, 340, 485; Party.lua:1004; Lead.lua:314, 337; ClickCast.lua:399; Pets.lua:113; Options.lua:1190.
- **Evidence:** every TOC file loads before any event fires (tests load all of them too, tests/run.py:25). Guards before module functions (`LayoutPartyFrame`, `ScheduleLootCheck`, `BumpLeaderEpoch`, `RefreshNodePins`...) are needed and are not listed.
- **Confidence:** Medium. **Risk:** Low, but each guard also protects against a future load-order change.
- **Recommended action:** no sweep. M2 removes the same-file ones; drop others when the line is touched.
- **Triage:** won't fix as a sweep (harmless; low value).

### O2. Core.lua grows again (1671 to 2099 lines)
- **Where:** Core.lua:696-924 "the team list (settings)": `HB.TeamMemberState`, `HB.TeamUnsent`, `HB.EditTeam`, `HB.PendingTeamText` and the send logic for the settings page; Core.lua:1172-1260 raid window size (`V`).
- **Evidence:** the team list section is used only by Options.lua's team page and tests. It is well written, but Core now holds 14 sections.
- **Confidence:** Low that splitting pays now. **Risk:** Medium (Core locals are shared).
- **Recommended action:** when the next plan touches team setup, move the team list editing into its own core file (loaded after Core), as was done for Profiles.
- **Triage:** new plan (only with other team work).

Not over-engineered (checked): `HB.AfterCombat` with `CancelAfterCombat` (small, ordered, error-isolated, two users); the question queue in Widgets.lua (`UI.Ask`, needed since two offers can arrive together); meter docking and undo in unlock mode (owner-requested features with tests).

---

## 7. Stale documentation, tests and configuration

### S1. README unlock-mode paragraph lists too few frames
- **Where:** README.md:94: "Every HaploBox frame on screen (the team frame, the **Lead** button and the buff and debuff windows)"; "Drag the team frame's corner to resize it."
- **Evidence:** unlock mode also registers the decurse bar (Dispels.lua:475) and the three meter windows (Meters.lua:749). Meter windows resize by their corner too (README.md:111 says so in the meters part).
- **Action:** list the decurse bar and meter windows; say "the team frame's and the meter windows' corners".
- **Triage:** fix now.

### S2. fork-integration.md still names layout sharing
- **Where:** docs/fork-integration.md:191 "Layout sharing (#14) leaves key bindings out on purpose."
- **Evidence:** the layout share was removed in 69b8ef0. Profile sharing also leaves key bindings out (click bindings live per character in HaploBoxCharDB, outside profiles).
- **Action:** "Profile sharing leaves key bindings out on purpose."
- **Triage:** fix now.

### S3. A test step that does nothing
- **Where:** tests/test_healer.lua:313 `unitWatchTick()`.
- **Evidence:** see H2: no frame is watched since 133d35f, so the call has no effect; the test still checks what it says through the header.
- **Action:** remove with H2.
- **Triage:** fix now (with H2).

### S4. New test seams do not follow the 2026-12-03 naming rule
- **Where:** `HB.ClampAuraPos` (Auras.lua:258), `HB.TeamListView` (Options.lua:340), `HB.Unlock.CanUndo` (Unlock.lua:464), `HB.Unlock.Guides` (Unlock.lua:221), `HB.UI.Asking` (Widgets.lua:415).
- **Evidence:** the earlier M3 (won't fix) kept existing seams but asked new ones to go under one table such as `HB.Test`. These five were added after that and are used only by tests. `HB.Test` does not exist.
- **Action:** decide whether the rule stands (question 2). If yes, move these five; if no, drop the rule from the earlier report's triage.
- **Triage:** owner decision; won't fix as a sweep.

### S5. Plan labels in an older audit report
- **Where:** docs/reviews/cleanup-audit-2026-12-02-desk.md:220 and 284 ("PM-2").
- **Evidence:** the only plan labels in shipped files. It is a historical report about desk/, covered by the earlier S9 (where audit reports belong).
- **Triage:** won't fix (S9); no other plan labels found.

Checked, no drift: README modules table (Profile sharing listed), commands table (every registered word), key bindings table, sounds table; design-notes (no layout share, `pendingLayout` still exists at Party.lua:110); compliance.md (the window-size whisper is listed at line 77); roadmap.md (R001 text already says the layout share's assembler is gone; R005 DONE).

---

## 8. Phased cleanup plan

1. **Now, no behaviour change (one change):** H1, H2 + S3, M2, M3, P1 (Core.lua:1176 only), P3 (the Meters copies). Run `python tests/run.py`.
2. **Now, docs only:** S1, S2.
3. **Now, small fix with a test:** M1 (decurse bar in unlock mode); P4 (one validator for meter docks and corners).
4. **Owner decision:** R2 (drop the Hazards migration?), S4 (keep the test-seam rule?).
5. **Next plan "group helpers" (the deferred P3):** P1 rest (Core.lua:632, Cast.lua:196, Hazards, Pets), P2 (one team-members helper), P5 (finite and clamp helpers).
6. **At the release after the merge to main:** R1 (remove the layout-share compatibility paths).
7. **Later, with team work:** O2 (team list editing out of Core).

---

## 9. Validation checklist

- `python tests/run.py`: Lua 5.1 syntax of every TOC file, key bindings, behaviour tests (baseline 736/736 at 5c8416e).
- For each removed name: `git -C D:/repos/HaploBox-dev grep -n -w <name> -- . ":!docs"` returns nothing.
- After M2: no `HB.` definition of the fourteen names; `/hb r`, `/hb bind`, `/hb cast on`, the trade Give button, "Move frames (unlock mode)" and the Click-casting settings page still work (tests cover `/hb` words in test_dependencies).
- After M1: the new test; in game, switch the decurse bar off, open unlock mode, invite someone: the decurse box keeps its bar.
- After P3/P4: in game, resize and dock meter windows in unlock mode, `/reload`, they keep their place.
- After S1/S2: read README "Move and resize" against `HB.Unlock.Register` calls (`git grep -n "Unlock.Register("`).
- In game after `/reload` (each toon): no Lua errors with `/hb debug` on.

---

## 10. Open questions

1. R2: have all toons loaded a build after 50fbd9c, so the Hazards sound migration can go?
2. S4: should new test-only seams go under one table (`HB.Test`), or is the rule dropped?
3. R1: when all-in-one is merged to main, should the "layout sharing is gone" message and `dropLegacy` stay for one release, or longer?
4. M2: does the owner have personal `/run HaploBox.<name>` macros that use any of the fourteen exports?
