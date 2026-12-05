# Cleanup audit, 2026-12-05 (all-in-one at b7b4052)

Whole-repo teardown review before the Inventory plan's gate: the addon (TOC files, Bindings.xml, tests) and desk/ (src, tests, scripts, docs). Report-only; triage at the end. Plans and the dated audit and review files are history and were not audited.

## Method

- `python tests/run.py` passes: luacheck 0 warnings, syntax, bindings, test-hook guard, 918/918 behaviour tests.
- Scripted search over every tracked text file: every `HB.X` and alias export (`P.`, `U.`, `UI.`) as qualified and bare name; all 97 settings keys with their reads; the ACCOUNT, LAYOUT and CORNERS keys; the 15 sound events; the 20 message kinds against their handlers; slash words against the README; Notify events against RegisterCallback; the REDRAW list, hooksecurefunc targets and Bindings.xml; all 42 `HB.Test` seams against the tests; option rows against defaults; same-named local helpers across files; identifiers named in docs against the code; Desk settings against the JSON files, Native declarations, and members used only by tests.
- Hidden-usage channels checked for every finding: REDRAW, `_G`, Bindings.xml, README `/click` and `/run` text, slash words, message kinds, SavedVariables keys, hooksecurefunc, Options rows, `HB.Test`; for desk/, reflection, designer files (none) and the self-test groups.
- Already fixed the same day and not repeated: HB.ItemInfo, HB.SpellName, HB.ModulesWaitReload. Kept on purpose: Cheapest queueRedraw and ItemOwners redrawSoon; the one-line CC() and readable() locals.

## Findings

| ID | Confidence | Where | Finding | Recommendation |
|---|---|---|---|---|
| H1 | High | Profiles.lua:548 | `HB.Notify("LayoutPreviewChanged")` has no listener (since c0c7e2c) | Remove |
| H2 | High | Bags.lua newWindow, Cheapest.lua build, ItemOwners.lua build | The same window frame is built three times (frame, border, title, close button, scroll area, OnShow placing, UISpecialFrames, unlock element); only the bag windows can be dragged outside unlock mode | One window builder in Unlock.lua; decide drag for all |
| H3 | High | Core.lua HB.FormatMoney; Party.lua local FormatMoney | Two money formatters, the local with the export's name | One HB.FormatMoney(copper, compact) |
| H4 | High | Profiles.lua:2-3 | Comment says an older HaploBox still reads the saved settings, against P017 | Reword |
| H5 | High | README.md:407 | Names WoWWindowKit instead of HaploBox Desk | Reword |
| H6 | High | docs/design-notes.md:463 | Pets "shown by RegisterUnitWatch"; pets come from a pet header with RegisterStateDriver since 133d35f | Update |
| M1 | Medium | Auras/Party fromGroup; Pets/Supplies myClass (class also read bare in Dispels, Items, Style); Lead/Nodes now and ProfileShare inline | Small helpers copied across files | HB.FromGroup, HB.MyClass, HB.ServerTime in Core |
| M2 | Medium | Meters.lua:354-355; Dispels.lua:303 | Number checks by hand after R009 (the NaN check misses infinity) | HB.Clamp |
| M3 | Medium | concept/focus.png, concept/party.png | Not referenced anywhere | Owner decision |
| M4 | Medium | tests/fixtures/savedvariables/follower-older.lua, tests/test_saved_fixtures.lua:45-47 | Pins an older saved state no toon has now (P017) | Owner decision |
| L1 | Low | Core.lua:1827-1830, README:295, tests | `/hb frame unlock` and `/hb frame lock` repeat `/hb unlock` | Owner decision |
| L2 | Low | Hazards.lua:32-33 | Fallback for HazardData, which always loads first | Simplify |
| L3 | Low | desk/docs/implementation.md:141, :164 | Names BeginRestart(n), now ClientRestart.Begin | Fix the name |
| L4 | Low | desk/tests/fixtures/settings.json:130-132, SelfTest.cs:222-226 | Three keys of the removed WoWWindowKit move kept in the fixture | See triage |

Kept by design: Clique interop (`ClickCastFrames` is the shared standard); Desk test seams read by tests. Open question: the TOC also lists Classic Era (11508) and retail (120105) and the README says HaploBox loads there, while the roadmap says WoW Forever only.

Nothing found: dead exports, unread settings or saved keys, unhandled message kinds, undocumented slash words, broken REDRAW, hook or binding targets, tests that test nothing, compatibility code in the addon (apart from L1 and M4), plan labels outside history docs, unused Desk settings or Native declarations.

## Triage

- Fixes approved by the owner on 2026-12-05 and done (roadmap R013): H1, H3 (changes the gold text in the bag and delete windows), H4, H5, H6, M1 (Nodes' clock fallback changes from uptime to the clock), M2, L2, L3.
- New refactor-backlog item: H2 (roadmap R012), done before the next plan's features (P018).
- Won't fix: L4, because the owner's real Desk settings file still holds those three keys (checked 2026-12-05), so the fixture stays true to it and keeps proving that unknown keys load; Clique interop.
- Owner decision: M3, M4, L1, and Classic Era / retail support. Decided 2026-12-05: M3 archived to concept/archive, M4 deleted, L1 removed, Classic Era and retail removed for now (roadmap P020).
