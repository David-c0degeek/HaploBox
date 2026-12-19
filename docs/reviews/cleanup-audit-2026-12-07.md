# Cleanup audit, 2026-12-07 (Frames plan gate)

Whole-repo teardown review of the HaploBox addon (all shipped Lua, Bindings.xml, the TOC, Media, README and docs/code-rules.md) and its tests, after the Frames work (unit frames, cast bars, raid frame, action bars, bars between toons, fonts). Report only; fixes are routed below. Previous whole-repo audit: docs/reviews/cleanup-audit-2026-12-05.md (Inventory plan gate, Desk included).

## 1. Executive summary

Examined: every shipped Lua file (44 with tests in the lint), the TOC, Bindings.xml, Media and Sounds, README, docs/code-rules.md, tests/stubs.lua and the test files' use of it. Not examined: desk/ (covered by the 2026-12-05 whole-repo audit; `git log` and `git diff` of desk/ from the Inventory sign-off 231ce7b to HEAD are empty), docs/plans/ (disposable), concept/.

Tools: `python tests/run.py` (luacheck: 44 files, 0 warnings, so no unused locals, globals or arguments; the HB.Test hook check; 1155/1155 behaviour tests). No package dependencies, so no dependency or licence scanner applies; the shipped fonts carry their OFL texts in Media/Fonts.

Searches by hand (whole repo, shipped and tests, string-built names included):
- Each of the 206 `HB.*` definitions against callers outside tests: every one has a shipped caller; the four with one textual hit are called by name from Profiles.lua's REDRAW list (PlaceAuraOverviews, PlaceLeadButton, ApplyPartyPosition) or from Bindings.xml (ToggleView).
- Every `Kit.*` and `Style.*` helper named in code-rules exists and has a caller outside its file; every code-rules helper row names a function that exists.
- Every Media and font file is referenced by Style.lua or a part.
- No TODO, FIXME, XXX or HACK in shipped code; no plan labels in shipped code, tests or commit messages.
- Every part's title is covered by a README row (CastProbe excepted, see F5).

Five findings: three small fixes now, one for a new plan, one scheduled removal.

## 2. High-confidence safe cleanup

**F1. Parts re-make the per-character saved table** (legacy defensive code).
- Where: ClickCast.lua:81 (`list`), ClickBind.lua:342 (the hint's OnShow).
- Evidence: Core.lua:1244 makes HaploBoxCharDB at ADDON_LOADED, before any part starts (Core's fixed start order). Both lines run only from part code after that (a list read, a frame's OnShow). Loadout.lua's copy was removed in the subject 08 close-out for the same reason.
- Ruled out: load-time use (neither runs at file load), saved-variable migration (none kept before the first stable release), tests (they log in through ADDON_LOADED).
- Confidence High, risk Low. Action: use HaploBoxCharDB directly. Verify: `python tests/run.py`.
- Triage: **fix now**.

**F2. Unused test stub `IsPetAttackAction`** (dead code).
- Where: tests/stubs.lua:666.
- Evidence: no shipped file and no test calls it (rg over the repo); the pet bar reads its state through GetPetActionInfo.
- Confidence High, risk Low. Action: delete. Verify: `python tests/run.py`.
- Triage: **fix now**.

## 3. Medium-confidence cleanup requiring verification

None.

## 4. Risky cleanup candidates

**F5. CastProbe.lua** (temporary diagnostic part, `/hb castprobe`).
- Kept on purpose: the channel-in-combat sample is still owed, and the in-combat channel path waits on it.
- Triage: **won't fix now**. It is removed, with its TOC line, once that sample is in.

## 5. Duplicate/parallel systems to consolidate

**F4. Two ways to redraw after a profile switch** (parallel logic, redundant calls).
- Where: Profiles.lua:229-243 (`REDRAW`, a list of HB function names called by name after a switch) and the `ProfileChanged` callback that 14 parts register (Party.lua:1611, UnitFrames.lua:607, ActionBars.lua:651, CastBars.lua:132 and others).
- Evidence: Party is redrawn twice on every switch: REDRAW calls HB.LayoutPartyFrame and HB.ApplyPartyPosition, then Party's own ProfileChanged callback calls HB.LayoutPartyFrame again. Profiles.lua has to know other parts' function names. Every part added in the Frames work uses the callback only.
- Survivor: the `ProfileChanged` callback. Migration: Auras, QuestTracker, Lead, Cast and Nodes register ProfileChanged for their entries (Party drops the duplicate), then REDRAW goes. HB.Notify("StyleChanged") stays.
- Confidence High that they overlap; risk Medium (the redraw order changes, and pcall reporting per entry moves to the callback runner).
- Triage: **new plan** (refactor backlog row in docs/roadmap.md).

## 6. Over-engineered areas to simplify

None found. The Frames parts share UnitKit (one cast driver, one bar, one portrait), Kit.HideBlizzard/ParkBlizzard, HB.Unlock and the per-part ProfileChanged callback.

## 7. Stale documentation/tests/configuration

**F3. TOC Notes describe only the first features.**
- Where: HaploBox.toc:3 (shown in the game's addon list).
- Evidence: it lists the team frame, alerts, whispers, roles, invites, quests and loot only. It leaves out unit frames, cast bars, action bars, bags, item search, meters, click-casting, dispels and the rest README lists.
- Action: one broad line. Verify: `python tests/run.py` (TOC test).
- Triage: **fix now**.

## 8. Phased cleanup plan

1. Now (this checkpoint): F1, F2, F3.
2. Refactor backlog (next plan): F4.
3. After the channel sample: F5.

## 9. Validation checklist

- `python tests/run.py`: lint 0 warnings, all behaviour tests pass.
- `rg -n "HaploBoxCharDB = type" -g "*.lua"`: no hits after F1.
- `rg -n IsPetAttackAction`: no hits after F2.

## 10. Open questions

None for the owner: F4 waits its turn under the backlog-first rule.
