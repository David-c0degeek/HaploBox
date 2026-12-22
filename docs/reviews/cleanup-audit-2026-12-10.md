# Cleanup audit, 2026-12-10 (questing work)

Whole-repo teardown review of the HaploBox addon after the questing work (quest automation, team quests and escorts, quest tracker, map pins and tooltips, training, quest windows, guides). Report only; the fixes are a separate change. Previous whole-repo audit: docs/reviews/cleanup-audit-2026-12-09.md (base 3606bee); its items are closed or stay as triaged there.

## 1. Executive summary

Examined: every shipped Lua file in HaploBox.toc (70 with the XML and TOC; Training/ data files by their users only), Bindings.xml, README.md, docs/code-rules.md, tests/ (stubs and seams). Files changed since 3606bee were read in full or by full diff; the rest were skimmed. Four read-only passes split the files by size; claude checked every claim acted on against the code. FlightData.lua is generated: header and users only.

Not examined: desk/ (no change since the 2026-12-05 audit), docs/plans/ (disposable), Media.

Tools: `python tests/run.py` (luacheck over the TOC files, 0 warnings; HB.Test seam check; bindings; behaviour tests, 1647/1647 at 8702c1f). No Python linter runs on tests/run.py or tools/ (ruff is the standard one): unchanged gap, reported in 2026-12-09.

Searches (whole repo, string-built names, Bindings.xml, slash words, comm kinds, callbacks, saved keys): every `HB.*` export and module-table member against callers outside its file; every settings default against reads; every comm kind against a sender and a handler; names removed since 3606bee against leftovers.

Result: 34 findings. 30 fixed now (one change after this report), 3 into the refactor backlog as 2 items (R025, R026), 2 won't fix (P1-9, P2-2). Over-engineering: none found.

## Triage

| Finding | Triage | Note |
|---|---|---|
| P1-1 stale `win` in the S message comment | fix now | |
| P1-2 quest tracker called by name beside TeamChanged | fix now | QuestTracker registers TeamChanged |
| P1-3 code-rules: TeamChanged row, PixelsChanged clause | fix now | |
| P1-4 Style.Accent, UI.Answer, Style.Pixel, Style.Lines with no outside caller | fix now | local; tests through HB.Test |
| P1-5 two local `readable` copies | fix now | HB.Readable |
| P1-6 Cheapest reads bag sizes by hand | fix now | HB.ContainerSlots |
| P1-7 "is this quest in my log" six times | new plan: R026 | one QuestTargets helper |
| P1-8 Escorts' NPC check without the secret guard | fix now | one shared NPC check |
| P1-9 the escort probe | won't fix now | removed with 02.5/02.6 |
| P1-10 README lacks `/hb escort` | fix now | |
| P2-1 QuestTracker reads titles itself | fix now | QuestTargets.Title |
| P2-2 "(#n)" labels | won't fix | GitHub issue numbers (2026-12-03 audit); not plan labels |
| P2-3 "window" wording after the Main/Follower view change | fix now | |
| P2-4 Unlock.Undo, snap, grid used only by tests outside Unlock | fix now | Undo and grid local (Undo through HB.Test); snap stays: Meters.lua:653 reads it (found in review) |
| P2-5 Core calls OnStatsChanged and UpdateCastButtons by name beside callbacks | new plan: R025 | with P4-3 |
| P2-6 three readers of a TeamQuests report | new plan: R026 | |
| P2-7 Guide/Quests inLog, quest level twice | new plan: R026 | |
| P2-8 Unlock.Window comment; Chat registers ProfileChanged twice | fix now | |
| P2-9 code-rules rows behind | fix now | |
| P3-1 README and test titles: taking the lead switches profile | fix now | |
| P3-2 README: layouts by thirds; the older-HaploBox sentence | fix now | |
| P3-3 stale Interface comment | fix now | |
| P3-4 Interface's SettingChanged filter | fix now | |
| P3-5 Nodes header, blank line, forward declaration | fix now | |
| P3-6 five hand-written pcall reads | fix now | HB.Call, HB.Str, HB.Readable, HB.ReadField |
| P3-7 code-rules lacks MainViewChanged; Party comment | fix now | |
| P3-8 blank lines left by removed helpers | fix now | |
| P4-1 test kept for the removed closeLootWhenFull | fix now | |
| P4-2 Loot's hook called by name beside TeamChanged | fix now | Loot registers TeamChanged |
| P4-3 LayoutPartyFrame hooked as a team-changed signal | new plan: R025 | Meters, Hazards, Supplies, Dispels |
| P4-4 README names settings pages that do not exist | fix now | |
| P4-5 QuestDB reads prerequisites twice | fix now | |
| P4-6 sound throttle reset from outside | fix now | HB.PlaySound(key, force) |
| P4-7 TOC Notes out of date | fix now | |

## 2-10. Findings

The four passes follow, as written (sections 2-7 by part; the phased plan is the triage above: one fix change, then R025 and R026; validation: `python tests/run.py` after the fix change, and the per-finding verification lines).

### part 1

Scope: Core, Loadout, UnitKit, Quests, Widgets, Items, Team, ClickBind, Style, Cheapest, DataBars, CastBars, Whispers, Escorts, MinimapMath, Gossip, HazardData. Changed files since 3606bee read via full diff; Escorts and MinimapMath read in full; the rest skimmed. Report only; nothing edited.

Searches (whole repo, Syndicator/LegacyTracker never opened): every `HB.X`, `HB.Kit.X`, `HB.UI.X`, `HB.Style.X`, `HB.MinimapMath.X` export against callers outside its file (qualified name, local aliases, `HB["X"]` and quoted names, Bindings.xml, TOC); module defaults vs reads (`HB.db.k`, `HB.db[def.key]`); every comm kind in POLICY vs RegisterComm/TeamAsk/Core handlers (all have a receiver and sender); TODO/temporary/verify/compat words; slash words vs README table. Previous M1 exports (StopClickBind, PendingTeamText, Loadout, TEAL, UpdateCastBars) are now local or on HB.Test.

## Findings

**P1-1 Stale `win` field in the S message table** (stale comment)
- Core.lua:1465 lists `...|pet|win|tspells|trecipes|tcost`; STAT_FIELDS (Core.lua:728) has no `win` since the window-size stat was removed (sendArea/onArea gone). `rg "\|win\b|s\.win|\"win\""` finds only this line.
- High; risk none. Action: drop `win|`. Verify: `python tests/run.py`. Triage: **fix now**.

**P1-2 Core calls the quest tracker by hook next to the TeamChanged callback** (parallel logic)
- Core.lua:635 `if HB.UpdateQuestTracker then HB.UpdateQuestTracker() end` then :636 `HB.Notify("TeamChanged")`. QuestTracker.lua:219 sets `HB.UpdateQuestTracker = update -- Core: the leader changed`, the exact news TeamChanged carries (Auras.lua:376, Meters.lua:806 already register it). Other users: only tests/test_questtracker.lua:125.
- Survivor: TeamChanged. QuestTracker registers it in OnEnable; the test calls a `HB.Test` seam. Ruled out: Bindings, settings closures, string names.
- High; risk Low (QuestTracker.lua sets the hook at load, so it also fires while the part is off; the callback fixes that). Verify: `python tests/run.py` (test_questtracker.lua). Triage: **fix now**.

**P1-3 code-rules lacks the TeamChanged callback** (doc drift)
- Shared by Core.lua:636, Auras.lua:376, Meters.lua:806 (and QuestTracker after P1-2); docs/code-rules.md has no row. Also its Style row says PixelsChanged is "for layouts that use `HB.Style.Pixel`": no shipped file outside Style.lua calls Pixel (UnitFrames.lua:237 uses `S.Thick`, :612 PixelsChanged).
- High. Action: add a TeamChanged row; reword the PixelsChanged clause. Verify: read-through. Triage: **fix now**.

**P1-4 Style and UI exports with no caller outside their file** (rule "Local by default")
- `HB.Style.Accent` Style.lua:77: used only at Style.lua:88; no test. High.
- `HB.UI.Answer` Widgets.lua:523: shipped callers only Widgets.lua:447/450; also tests/stubs.lua:1317 (`clickPopup`), test_bags.lua:382/389, test_profileshare.lua:443/555. Test-only export. High.
- `HB.Style.Pixel` Style.lua:102 and `HB.Style.Lines` Style.lua:113: used inside Style.lua plus test_style/test_buffs/test_unit_frames only; both are named in the code-rules Style row. Medium (documented kit API; owner may want it public).
- Ruled out: Bindings.xml, `HB["..."]`/quoted names, settings tables, macro entry list in code-rules, saved keys.
- Action: Accent local; Answer local + `HB.Test.Answer` (stubs.lua clickPopup uses it); Pixel/Lines local + `HB.Test` seams and code-rules row trimmed, unless the owner keeps them as kit API. Verify: `python tests/run.py` (test_style, test_bags, test_profileshare, test_buffs, test_unit_frames). Triage: **fix now** (Accent, Answer); Pixel/Lines **fix now** if owner agrees, else won't fix (documented API).

**P1-5 Two copies of a "readable" helper beside HB.Readable** (duplicate)
- Items.lua:15 and Cheapest.lua:41, both `local function readable(v) return v ~= nil and not HB.secret(v) end`. Every use pairs it with a type check (Items.lua:131, 273, 286, 338, 353; Cheapest.lua:50, 60-61, 69-76), which `HB.Readable(v, type)` (Core.lua:91) does in one call.
- Survivor: `HB.Readable`. High; risk Low (a nil stays unreadable; `readable(x) and x == false` becomes `HB.Readable(x, "boolean") == false`). Verify: `python tests/run.py` (test_items*, test_cheapest.lua). Triage: **fix now**.

**P1-6 Cheapest reads bag sizes by hand** (duplicate helper)
- Cheapest.lua:90-94 `pcall(numSlots, bag)` + `HB.Finite`; `HB.ContainerSlots(bag)` (Items.lua, loads before Cheapest in the TOC, code-rules row) does the same with secret and type checks.
- Medium (keyring branch irrelevant for bags 0-4). Verify: `python tests/run.py` (test_cheapest.lua). Triage: **fix now**.

**P1-7 "Is this quest in my log" written six times** (duplicate logic)
- `pcall(C_QuestLog.GetLogIndexForQuestID, id)` + index > 0: Quests.lua:411 and :511-514 (`inLog`), Guide.lua:241-245 (`inLog`, same job), Guide.lua:276, Escorts.lua:28, QuestPins.lua:591. Secret handling differs (Guide uses HB.Readable; Quests and Escorts do not).
- Survivor: one `HB.QuestTargets.LogIndex(id)` in QuestTargets.lua (index, 0/false when not in the log, nil when unreadable) plus a code-rules row. Medium; risk Low-Medium (tri-state callers in Escorts/Guide). Verify: `python tests/run.py` (test_quests, test_escorts, test_guide, test_questpins). Triage: **new plan** (small backlog item; Quests.lua:511 goes with P1-9).

**P1-8 Escorts repeats the NPC check without the secret guard** (parallel logic)
- Escorts.lua:110 `UnitExists("questnpc") and not UnitIsPlayer("questnpc")` and :111 raw `GetQuestID()`; Quests.lua:253-257 `fromNpc` and :269 `openQuestID` do both secret-safe on the same QUEST_DETAIL.
- Survivor: one shared secret-safe helper (Core or QuestTargets) used by both files. Medium; risk Low. Verify: `python tests/run.py` (test_escorts, test_quests). Triage: **fix now**.

**P1-9 Temporary escort probe still shipped** (abandoned-diagnostic code)
- Quests.lua:495-589 ("Temporary:"), kind C (Core.lua:1481, POLICY), slash `escortprobe`, three events, tests test_automation.lua:400-490. docs/plans/archive/questing/02-team-quests.md:37 lists what to remove; manual action 02.5 is OPEN.
- High that it is temporary. Triage: **won't fix now** (tracked; remove with the 02.5/02.6 decision, with P1-7's Quests inLog).

**P1-10 README commands table lacks `/hb escort`** (doc drift)
- Escorts.lua:124 registers `escort`; README.md:224 mentions it only in the parts text; the Commands table has no row. High; risk none. Triage: **fix now**.

## Not reported
Exports with outside callers (all HB.Kit, HB.UI, HB.MinimapMath members); HB.ToggleLoadout (macro entry); HB.ToggleView/ToggleCheapest (Bindings.xml); module defaults (all read, cbX and gossip keys through tables); HazardData's unused `stack` field (data contract read by Hazards.lua:127, tested). Out of scope but seen: Nodes.lua:2 header still says it holds the zoom table, now in MinimapMath.lua.


### part 2

Scope: Party, QuestPins, Unlock, UnitFrames, Dispels, Guide, Chat, Auras, Cast, TeamQuests, QuestTracker, Buffs, QuestTips, TownServices, WindowSkin, Alerts, QuestWindows, Bindings.xml. Read in full: Guide, TeamQuests, QuestTips, TownServices, WindowSkin, QuestWindows, QuestPins, QuestTracker; the 3606bee..HEAD diff of the rest. Report only; tests not run.

Searches (repo-wide: *.lua, *.xml, TOC, tests/, docs, README): every `HB.*` definition and every member of `HB.Unlock`, `HB.WindowSkin`, `HB.TownServices`, `HB.TeamQuests`, `HB.Guide` against callers in other files; every settings default in these files against reads (all read); Bindings.xml calls and `BINDING_NAME_*` (all exist); comm kinds E, U, V (each has a sender and a handler); `Notify`/`RegisterCallback` names; slash words tracker, guide, copy, cast (all in README). Previous M1 exports (ReadAuras, RefreshAuraOverviews, DispelPlan, RefreshPartyFrame, EditLayout, ResetAll) are now local with HB.Test seams. No TODO/FIXME/XXX/HACK. No new compatibility code.

## Findings

**P2-1 QuestTracker reads a quest title its own way** (duplicate). QuestTracker.lua:190 `HB.Call(C_QuestLog.GetTitleForQuestID, id) or ("quest " .. id)`; `HB.QuestTargets.Title` (QuestTargets.lua:457-459) does the same and also drops a secret or empty title through `HB.Str`. Evidence: rg `GetTitleForQuestID` finds only these two. Confidence High, risk Low. Action: call `HB.QuestTargets.Title(id)`. Verify: `python tests/run.py` (test_questtracker.lua). Triage: fix now.

**P2-2 Plan labels in shipped files** (stale). Party.lua:24 and :1023 "(#2)", Auras.lua:1 "(#12)", Cast.lua:1 "(#8)". code-rules "Before every review request" item 4 forbids them; rg `#2\b|#8\b|#12\b` in docs/roadmap.md finds nothing they refer to. The same pattern is in Indicators.lua:2-3, Lead.lua:1 and 26, and Nodes.lua:1, which are outside this part. Confidence High, risk None (comments). Action: drop the "(#n)". Verify: `rg -n "\(#[0-9]+\)" --glob "*.lua"` is empty. Triage: fix now.

**P2-3 "Window" wording left after the Main/Follower view rename** (stale UI text). 823fb3c switched the views by a button, "never by window size". Still old: the player-facing help texts at Dispels.lua:36 ("Kept in this window's layout") and :42 ("so small windows can have big ones"), and Party.lua:57 ("this window's layout"); also the comments at Party.lua:222 and :1648 ("and the window"). Unlock's LAYOUT_TEXT already says "Main view" / "Follower view". Confidence High, risk Low. Action: say "this view's layout" or "the Main view and each Follower view". Verify: `python tests/run.py` (test_options_window.lua, test_settings.lua). Triage: fix now.

**P2-4 Unlock exports that only tests use** (test-only export). `HB.Unlock.Undo` (Unlock.lua:553) is called inside Unlock.lua (:481, :665) and from tests (test_layouts, test_meters, test_raid, test_unlock). `HB.Unlock.snap` and `HB.Unlock.grid` (Unlock.lua:21) are banner state; only test_meters and test_unlock write them. Ruled out: Bindings.xml, `HB["..."]`, the code-rules macro entry points, and the loose `.Undo` hit in Loadout.lua, which is its own `Loadout.Undo`. Confidence Medium, risk Low. Action: make them local, with `HB.Test.UnlockUndo` and `HB.Test.UnlockSnap(on)`. Verify: `python tests/run.py` (the four test files). Triage: fix now.

**P2-5 Core calls part hooks by name beside a callback that carries the same news** (parallel to callbacks; the follow-up to R018 in the 2026-12-09 report).
- Core.lua:1011-1012 sends `notify("StatsChanged")`, then calls `HB.OnStatsChanged` (Party.lua:820).
- Core.lua:630 and :635 call `HB.UpdateCastButtons` (Cast.lua:220) and `HB.UpdateQuestTracker` (QuestTracker.lua:219) right before `HB.Notify("TeamChanged")` (:636), which Auras and Meters already listen to.

Rg finds no other shipped caller of these three. Confidence Medium. Risk Medium: Cast's 0.2 s delay must stay, and tests spy the names (test_profiles.lua:239, 571; test_frame.lua:19; test_ammo.lua:181; test_questtracker.lua:125). Action: each part registers StatsChanged or TeamChanged in OnEnable. The exports go, and tests use `HB.Test` seams. `HB.OnFollowStateChanged` and `HB.OnFocusChanged` have no callback yet, so leave them. Verify: `python tests/run.py`. Triage: new plan (refactor backlog, with R018/M8).

**P2-6 Three readers of a TeamQuests report** (parallel logic).
- QuestPins.lua:199-209 `need` decides done as "recentTurnIns or complete", gives "?" when partial, and gives per-objective have/need.
- QuestTracker.lua:87-98 `teamPart` uses the same done/partial rules and joins every objective.
- Guide.lua:353-365 `reported` serialises the same fields.

The format lives in TeamQuests.lua. Survivor: a `HB.TeamQuests` reader, for example `State(name, questID)` that returns done/unknown/objectives. Confidence Medium, risk Low (test_questpins, test_questtracker, test_guide). Triage: new plan (merge when the files are next touched).

**P2-7 Small questing copies** (duplicate).
- Guide.lua:241-245 `inLog` matches Quests.lua:511-514 line for line. QuestTargets.lua:20 already keeps an `inLog` set.
- Guide.lua:56-59 `questLevel` and QuestPins.lua:295-296 both read `QuestDB.Basics(id).questLevel > 0`, each with its own fallback.

Survivor: `HB.QuestTargets.InLog(id)` and a `QuestTargets` quest level. Confidence High that they repeat, value low. Verify: `python tests/run.py` (test_guide, test_quests, test_questpins). Triage: fix now if 8702c1f's helper sweep is reopened; otherwise merge when touched.

**P2-8 Unlock.Window comment out of date** (stale comment). Unlock.lua:109 lists "the bag, bank, cheapest items and item search windows". Since this audit's base, the chat copy (Chat.lua:314) and loadout windows also use it (rg `Unlock.Window(`). Each caller also registers its own `ProfileChanged` -> `PlaceWindow`: Chat.lua:419, Cheapest.lua:301, ItemOwners.lua:199, Loadout.lua:900, Bags.lua:1057-1058. Chat.lua registers ProfileChanged twice (:419 and :429). Confidence High (comment). Action: fix the comment and join Chat's two handlers. Triage: fix now (comment, Chat). Won't fix for moving the re-place into Window: Unlock is not a module, so it cannot register callbacks; code-rules documents the per-caller line.

**P2-9 docs/code-rules.md rows behind the code** (doc drift).
- The `HB.TeamQuests.Get` row says "Used by the quest tracker"; QuestPins.lua:200 and Guide.lua:354 use it too.
- The `CornerElement` row leaves out QuestTracker.lua:254.

Shared but missing (rg `-l`):
- `HB.RowHooks` (Party, Auras, Lead, Indicators, Pets, Dispels).
- `HB.ShownRows()` (Auras, Heals, Lead, Pets).
- `HB.Guide.Steps/Waiting/Skip` and `GuideChanged` (QuestTracker); TownServices, with one user, has a row.
- The callbacks `TeamChanged` and `MainViewChanged` (Auras, Meters, ActionBars, Party, QuestTracker).

Confidence High, risk None. Triage: fix now.

## Not reported
- Settings defaults: all read.
- Bindings.xml: matches README.
- WindowSkin, TownServices, TeamQuests, QuestTips, QuestWindows: no dead or duplicate code found. TeamQuests' `whole()` repeats QuestDB.lua:35, but the bounds differ (>= 0 against > 0).
- Previously triaged items (M3, M7, R1) are not repeated.


### part 3

Scope: FlightData, Profiles, ActionBars, Nodes, ClickCast, Lead, QuestTargets, ItemSync, Flights, Heals, Pets, ItemOwners, Vendor, Tooltips, Interface, TeamAsk, Indicators. Read in full or by full diff since 3606bee: the 15 changed files; skimmed FlightData (generated; header and users only) and ItemSync. Report only.

Clean (searched, nothing to report): every `HB.*`, `HB.Profiles.*` and `HB.QuestTargets.*` export has a shipped caller in another file (word search over all *.lua, *.xml, TOC, tests; aliases `local P = HB.Profiles` / `local T = HB.QuestTargets` followed), except `HB.PrintRoleControls` (R1, macro API, kept) and `HB.ClearNodeMarkers` (called from Nodes' settings table, which the rule allows). Every `HB.Test.*` seam in these files is read by a test. Comm kinds N, I, P, X, H and TeamAsk's J/V each have a sender and handler. Main-window removal orphans (`mainWindowWidth`, `MainWindowChanged`, `TakeArea`, `OnStats`, `MyArea`, `IsMainWindow`, V whisper): none left in code. QuestTargets record fields are all read (QuestPins, QuestTips, Guide). "(#4)", "(#5)", "(#11)" are GitHub issue numbers (won't fix, 2026-12-03 audit).

## P3-1 README and test titles still say taking the lead switches profile
- Category: stale docs/tests. Where: README.md:256, README.md:262; tests/test_profiles.lua:46, :362 (titles); Core.lua:627 comment "leader or role changed".
- Evidence: Profiles.lua `wanted()` (~l.81-93) no longer checks `HB.IAmLeader()`: pick, then Main view, then role. Options.lua:543 already says "Main view as tank". README:262 "when it takes or gives up the lead"; README:256 "A healer that leads can use its own leading profile".
- Confidence High. Risk Low (text).
- Action: README: the lead:<role> profiles apply in the Main view; a profile changes on a view switch or a role change. Rename the two test titles; Core comment "role changed".
- Verify: `python tests/run.py` (test_profiles.lua); `rg -n -i "leads|leading profile" README.md`.
- Triage: fix now.

## P3-2 README says layouts fit by thirds; code uses quarters
- Category: stale docs. Where: README.md:69 ("by the third of the screen it sits in").
- Evidence: Profiles.lua `nearest()` uses `extent / 4` and `extent * 3 / 4`; its comment says "by quarters". The same README paragraph still says layouts and undo records "from an older HaploBox" are refused/dropped: version story the 2026-12-09 M6 fix removed from code (ProfileShare.lua has only the `HBL2` prefix now).
- Confidence High (thirds); Medium (older-HaploBox sentence).
- Action: "the anchor it lies nearest to"; replace the older-HaploBox sentence with "an unreadable layout text or undo record is refused".
- Verify: read-through against Profiles.lua and ProfileShare.lua.
- Triage: fix now.

## P3-3 Stale comment left by the setting-hook removal
- Category: stale comment. Where: Interface.lua:116 `-- a setting changed, also by a profile switch`.
- Evidence: the diff since 3606bee removed `HB.UpdateInterface = update` under it; it now sits over `applyErrors()` at start-up.
- Confidence High. Risk none.
- Action: delete it.
- Verify: `python tests/run.py` (test_interface.lua).
- Triage: fix now.

## P3-4 Interface's SettingChanged filter repeats update()'s own dispatch
- Category: duplicate logic. Where: Interface.lua:105-107 against :97-102.
- Evidence: the callback checks the same four keys that `update(key)` dispatches on; `update` ignores any other key.
- Confidence High. Risk Low (no ProfileChanged handler here, so `switching` needs no filter).
- Action: survivor `update`: `self:RegisterCallback("SettingChanged", update)`.
- Verify: `python tests/run.py` (test_interface.lua).
- Triage: fix now.

## P3-5 Nodes.lua: header and leftovers from the move to MinimapMath
- Category: stale comment, leftover code. Where: Nodes.lua:2-3; :56-57; :251 with :279.
- Evidence: the header says the zoom table and position maths are "verify" items here; both moved to MinimapMath.lua, whose :4 says it again. Double blank line where the zoom tables were. `local unknownHover` is forward-declared at :251 and assigned at :279, but its only call is at :313, so the forward declaration is unneeded (`rg -n unknownHover Nodes.lua`).
- Confidence High. Risk none.
- Action: the header keeps only the tooltip-text verify item and points to MinimapMath.lua for the maths. Remove the blank line. Make it `local function unknownHover()`.
- Verify: `python tests/run.py` (test_nodes.lua).
- Triage: fix now.

## P3-6 Hand-written pcall plus secret/type checks that HB.Call/HB.Str/HB.Readable do
- Category: parallel to a shared helper. The recent Pets and Indicators edits already moved to `HB.Call`.
- Where:
  - Heals.lua:77-78 -> `HB.Str(HB.Call(get, spellID))`
  - Lead.lua:252-253 -> `HB.Call(UnitGroupRolesAssigned, u)`, then its type check
  - Interface.lua:49-50 -> `HB.Readable(HB.Call(C_EditMode.GetLayouts), "table")`
  - ClickCast.lua:187-188 -> `HB.Call(isLoaded, "Clique") == true`
  - Vendor.lua:38-39 -> `HB.ReadField(HB.Call(...), "itemID", "number")` (this adds a secret check)
- Ruled out: Pets.lua:54 and :83 must tell a nil answer from an error (`HB.PCall` would fit, but the change gains little). Vendor.lua:30 reads several fields.
- Confidence Medium (same results; each uses only the first return value). Risk Low.
- Action: replace in place.
- Verify: `python tests/run.py` (test_heals, test_lead, test_interface, test_clickcast, test_vendor).
- Triage: fix now (five lines). Otherwise add to R022.

## P3-7 code-rules lacks the MainViewChanged callback; one stale caller comment
- Category: code-rules drift. Where: docs/code-rules.md:89 (view row); Party.lua:1648 `-- and the window`.
- Evidence: Profiles.lua:196 sends `MainViewChanged`. ActionBars, Auras, Meters, QuestTracker and Party register it. The view row names `IsMainView` and `ToggleMainView` but not the callback (other rows name `ProfileChanged` and `DataBarsPlaced`). Party's "the window" refers to the removed main-window detection.
- Confidence High. Risk none.
- Action: add "news: `MainViewChanged(main)` callback, after profile and layout are in place" to the row. Drop "and the window".
- Verify: read-through.
- Triage: fix now.

## P3-8 Blank lines left where helpers were removed
- Category: leftover. Where: Indicators.lua:10-11; Pets.lua:38-39 and :116-117; QuestTargets.lua:26-27; Nodes.lua:376-377 and :613-614; Indicators.lua:82 (a blank line before `end`).
- Evidence: `rg -n -U "\n\n\n"`. Most are the spots where `safeCall`/`safe` were removed in this round.
- Confidence High. Value Low.
- Action: one blank line each.
- Verify: `python tests/run.py`.
- Triage: fix now with P3-5.

## Not reported (checked)
- ActionBars' new tooltip (`showTooltip`) has no other copy in the repo (`rg GameTooltip_SetDefaultAnchor|SetAction(`).
- Flights now uses `HB.Style.Text` and `HB.Unlock.CornerElement`, and Vendor uses `HB.IdSet`. The 2026-12-09 M4 and M7 items are closed for these files.
- No TODO, FIXME, compatibility or legacy code ("legacy" in Flights.lua is the game's Legacy talent tree).


### part 4

Scope: Options, Bags, Meters, Supplies, Minimap, QuestDB, ProfileShare, Training, SpellMacros, Loot, Hazards, MapButtons, SpellbookPages, WorldMap, TrainingTab, Death, HaploBox.toc, QuestPins.xml. All changed since 3606bee: diffs read in full; QuestDB, Training, TrainingTab and SpellbookPages read whole. Searches cover all *.lua, *.xml, the TOC, Bindings.xml and tests/ (rg).

Checked and clean: every `HB.*` and module-table export in scope has a shipped caller in another file, except `HB.Training.Spells` (plan 05 sweep: kept, tests replace it; not re-reported). Names removed since 3606bee have no leftovers outside tests/plans: RefreshBagWindows, RevalidateTrade, UpdateBagBar, UpdateWorldMap, MainWindowChanged, IsMainWindow, MainWindowReason, WIDTHS, spellMacrosPos, HaploBoxSpellbookTab, STATICPOPUP_NUMDIALOGS, InterfaceOptions_AddCategory. The exception is closeLootWhenFull (P4-1). Comm kinds D and G have senders. Every default key is read, the meterKind/Seg keys by built names. The QuestPins.xml template and mixin are both used. The TOC lists every root and Training/ Lua file. No TODO, FIXME or HACK.

## P4-1 Test kept for a removed setting
- Category: legacy/compat test. Where: tests/test_loot.lua:256-261 (the "full bags" header, `lootStubs` with its `CloseLoot` and `ERR_INV_FULL` stubs), :277 (`W.fullOn`), :326-337 (test "full bags never close the loot window, also with an old saved switch for it", `login({ closeLootWhenFull = true })`).
- Evidence: the closeLootWhenFull feature left Loot.lua (diff 3606bee: default, option, onUIError and UI_ERROR_MESSAGE are gone). `rg -F closeLootWhenFull` finds only test_loot.lua:328. docs/code-rules.md bans tests kept for older saved data.
- Confidence High. Risk Low.
- Action: delete the test, the `W.fullOn` line and the stubs only it uses. Keep `fastStubs`' other setup.
- Verify: `python tests/run.py` (test_loot.lua). `rg -n "closeLootWhenFull|fullOn" tests` finds nothing.
- Triage: fix now.

## P4-2 Core calls Loot's hook by name beside TeamChanged
- Category: parallel logic. Where: Loot.lua:313 `HB.ScheduleLootCheck = scheduleLootCheck`; Core.lua:632 inside `refreshTeam`, which ends with `HB.Notify("TeamChanged")` (Core.lua:636).
- Evidence: `rg -w ScheduleLootCheck` finds only these 2 lines. R018 moved setting hooks to callbacks; this team hook still uses a name. The check is delayed 1 s, so call order does not matter.
- Ruled out: Bindings.xml, `HB["..."]`, slash words and tests (no hits).
- Confidence Medium. Risk Low.
- Action: in Loot's OnEnable, `self:RegisterCallback("TeamChanged", function() scheduleLootCheck(1) end)`. Remove the export and the Core line.
- Verify: `python tests/run.py` (test_loot.lua, test_teamlist.lua).
- Triage: fix now.

## P4-3 HB.LayoutPartyFrame hooked as a "team changed" signal
- Category: parallel system. Where: Meters.lua:834 (comment "team, role or leader changes"; Meters.lua:806 also registers TeamChanged), Hazards.lua:275, Supplies.lua:699. Out of scope, same pattern: Dispels.lua:549.
- Evidence: Core.lua:626-636 `refreshTeam` calls `HB.LayoutPartyFrame()` and then notifies `TeamChanged`. The hook also fires on every team frame layout: setting, profile or view change and Party's own GROUP_ROSTER_UPDATE (Party.lua:1628-1648). All three parts register GROUP_ROSTER_UPDATE themselves. This ties the parts to Party.lua's function name.
- Confidence Medium. Party lays out on PLAYER_ENTERING_WORLD and member name updates too: check that no part relies on those.
- Risk Medium.
- Action: replace each hook with `self:RegisterCallback("TeamChanged", ...)`. Meters: one TeamChanged handler that runs `teamChanged()` and `update()`.
- Verify: `python tests/run.py` (test_meters.lua, test_hazards.lua, test_supplies.lua, test_trade.lua). `rg -n 'hooksecurefunc\(HB, "LayoutPartyFrame"' ` leaves only Party.lua.
- Triage: new plan (refactor backlog; include Dispels).

## P4-4 README names settings pages that do not exist
- Category: stale docs (2026-12-09 H4 again, for newer text).
- Where:
  - README.md:118 and :120 say "Settings > Bags"; the page is "Bag window" (Bags.lua:24, and Bags.lua:956 already says so).
  - README.md:126 says "Settings > Combat"; the page is "Meters (damage, healing, deaths, threat)" (Meters.lua:17).
  - README.md:35 sends the trade fill to "Settings > Group & loot"; the page is "Water, food and healthstones" (Supplies.lua:44).
  - README.md:236 says "Settings > Vendor & trainer"; the page is "Training" (Training.lua:10).
- Evidence: Options.lua:91 `isCorePage` makes a page only of a section with its own items. bags, combat and vendor have none (Options.lua:46, 59, 60), so they are headings on part pages (Options.lua:122-133).
- Confidence High. Risk Low.
- Action: name the part pages.
- Verify: read-through against `HB.Test.SettingPages()` titles.
- Triage: fix now.

## P4-5 QuestDB reads the prerequisite fields twice
- Category: duplicate logic. Where: QuestDB.lua:113 (`Q.Prerequisites`) and :359 (`Q.Gates` reads the same preQuestGroup/preQuestSingle); :90 `Q.StartsForGroup` writes out `pcall(reader.Get, ...)` where the local `field()` (:69) does the same.
- Evidence: same fields, same `idList` calls, same nil-on-malformed rule.
- Confidence High. Risk Low. Value low.
- Action: Gates takes all/any from `Q.Prerequisites(questID)`; StartsForGroup uses `field`.
- Verify: `python tests/run.py` (test_questdb.lua, test_escorts.lua, test_quests.lua).
- Triage: fix now.

## P4-6 Sound throttle reset from outside
- Category: over-reach / duplicate. Where: Options.lua:782 and Core.lua:1979 set `HB.lastSound = {}` before `HB.PlaySound(key)`, so a test click skips the 0.5 s throttle (Core.lua:262-265).
- Evidence: `rg lastSound` finds the throttle and these two resets, plus tests/test_feedback.lua:72. The throttle table is public state only so that callers can clear it.
- Confidence Medium. Risk Low.
- Action: `HB.PlaySound(key, force)` skips the throttle. The two callers pass `true`. `lastSound` becomes local, and the test resets it through a seam or uses `force`.
- Verify: `python tests/run.py` (test_feedback.lua, test_settings.lua).
- Triage: fix now.

## P4-7 TOC Notes is out of date
- Category: stale metadata. Where: HaploBox.toc:3.
- Evidence: the Notes list the frames, bags, meters and automation. They leave out the quest helper, guide, pins and tracker, training, the minimap and chat, all added by the TOC lines from 3606bee on.
- Confidence High. Risk none.
- Action: a shorter, kind-level line, for example "...frames, bars, bags, minimap, chat, quests and team automation".
- Verify: `python tests/run.py` (toc parse).
- Triage: fix now.

## Not reported (verified)
- `HB.UpdateMinimap` (Minimap.lua:603): Bags.lua:952 and MapButtons.lua call it. Shared, and in code-rules.
- `HB.RefreshHazards`: Core.lua:1913 `HB.SetSound` calls it. Cross-file.
- Options.lua:806 ALIASES: `/hb options frame` is in README:238 and Options.lua:1223.


## Open questions

- None for the owner. P1-4's `HB.Style.Pixel` and `Lines` were named in code-rules as kit API but have no caller outside Style.lua; they become local by the "local by default" rule, and come back as exports when a part needs them.
