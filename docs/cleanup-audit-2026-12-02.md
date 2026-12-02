# Cleanup audit, 2026-12-02

Whole-repo teardown review of HaploBox (branch all-in-one, at 392ecda) before signing off the foundation work. Report only; the fixes marked "fix now" follow in a separate change.

## 1. Executive summary

Examined: every addon file in the TOC (24 Lua files, about 10 000 lines), Bindings.xml, the TOC, tests/ (stubs, helpers, run.py), README.md and docs/ (compliance, design notes, fork integration, roadmap, render_docs.py, images). Not examined: docs/plans/ (disposable plan files), Media/ (fonts, licences).

Tooling: the project's own check is `python tests/run.py` (Lua 5.1 syntax of every TOC file and Bindings.xml, then 430 behaviour tests; all pass). No linter is installed (luacheck, selene and stylua are not on this machine); unused exports were found by a scripted search of every `HB.<name>` definition against all references, then each candidate searched by bare name, including strings (`HB[name]` tables), Bindings.xml and tests.

Hidden-usage channels checked for every candidate: string lookups (`HB[fn]`, the profile redraw list), key bindings (Bindings.xml calls `HaploBox.<name>`), tests, saved variables, slash commands, addon messages, the options window's settings tables, and outside callers (another addon or a player macro calling `HaploBox.<name>`).

Found: 20 exports with no caller anywhere (one a whole function left from the old drag code), 24 functions used only by tests (deliberate test seams), three small duplicated helpers, one larger duplicated system (assembling messages sent in pieces), and two stale doc lines.

## 2. High-confidence safe cleanup

| # | What | Evidence | Action | Triage |
|---|---|---|---|---|
| H1 | `HB.SavePartyPosition` (Party.lua:1120) | Saved the position after the old drag bar; unlock mode replaced that drag. No caller in code, bindings, tests or strings | Delete the function | Fix now |
| H2 | Exported values nobody reads: `HB.AurasObservable`, `HB.SizeRowAuras` (Auras.lua), `HB.CAST_DISARM`, `HB.CAST_BUILD` (Cast.lua), `HB.ValidRole`, `HB.MAX_MSG`, `HB.FRAME_KEYS` (Core.lua), `HB.UpdateCastBar`, `HB.SampleMana` (Indicators.lua), `HB.HandCrown` (Lead.lua), `HB.NodeMinimapScale`, `HB.NodeMapToOffset`, `HB.NodeQueueSize` (Nodes.lua), `HB.SETTINGS` (Options.lua), `HB.ProfileFractions` (ProfileShare.lua), `HB.SHARE_FIELDS`, `HB.SHARE_DEFAULT`, `HB.ReconcileShares` (Share.lua) | Each line only assigns a local to HB; the local stays in use inside its file. No reference by name or string anywhere | Delete the export lines (keep the locals) | Fix now |

Confidence High, risk Low: the locals keep working; only the extra global names go. Before: `rg -w <name>` over the repo (done). After: `python tests/run.py`.

## 3. Medium-confidence cleanup requiring verification

| # | What | Evidence | Action | Triage |
|---|---|---|---|---|
| M1 | `HB.OptionsSelect` (Options.lua:929), an alias of `HB.OpenOptions` | No caller in the repo; it is an old public name, so a player macro might still call `HaploBox.OptionsSelect` | Keep | Won't fix: one line, and a removal could break a macro we cannot see |
| M2 | 24 functions used only by tests (`HB.SettingsWindow`, `HB.ProfileOffer`, `HB.ShareJob`, `HB.NodeMarkers`, ...) | Read-only accessors the tests use to see inside a file | Keep; they are the test seams of a codebase with file-local state | Won't fix: deliberate; the alternative (exposing the locals) is worse |

## 4. Risky cleanup candidates

None found.

## 5. Duplicate or parallel systems to consolidate

| # | What | Survivor and migration | Triage |
|---|---|---|---|
| P1 | Screen size: `screenSize` (Share.lua:61), `screen` (ProfileShare.lua:25), and the same two lines in Auras.lua:267 | One `HB.ScreenSize()` in Core returning width and height or nil; the three call it | Fix now |
| P2 | "Still a team member in my group": `stillTarget` in Share.lua:379 and ProfileShare.lua:107 (the same line), and ProfileShare's `senderOk` (Share's own `senderOk` differs: it asks for the leader) | One `HB.TeamMemberHere(name)` and `HB.FromTeamHere(sender)` in Core; Share's `stillTarget` and ProfileShare's two checks use them; Share's leader check stays | Fix now |
| P3 | Text sent in pieces: Core's `joinText` (whispers), Share.lua's `onPiece` and ProfileShare.lua's `onPiece` each assemble pieces with their own limits and timers; ids from server time are made the same way in Share.lua:412 and ProfileShare.lua:138 | One bounded assembler in Core (limits per message kind, idle and lifetime timers) and one id helper; the three move to it with their tests | New plan: protocol code with replay rules, needs its own tests and review |

## 6. Over-engineered areas to simplify

None found beyond P3. The module registry, style kit, widget kit, unlock mode and profiles each have one owner and are used.

## 7. Stale documentation, tests and configuration

| # | What | Action | Triage |
|---|---|---|---|
| S1 | docs/roadmap.md:47 says the multibox visuals talk happens at profiles; it happened (recorded in the plan's decisions) | Update with the roadmap at sign-off | Fix now |
| S2 | docs/unlocked.png shows the old drag bar and lock; the README no longer links it | Re-render when unlock mode gets its screenshot (render_docs.py) | New plan |

## 8. Phased cleanup plan

1. Now: H1, H2, P1, P2, S1 in one change; run `python tests/run.py`.
2. Next plan: P3 (one assembler for text sent in pieces) and S2 (screenshots).

## 9. Validation checklist

- `python tests/run.py`: syntax of every file and all behaviour tests pass.
- `rg -w` for each removed name returns nothing outside this report.
- In game after /reload: team frame, layout share, profile sending, aura windows open without Lua errors.

## 10. Open questions

- None that block. M1 stays unless the owner confirms no macro uses `/run HaploBox.OptionsSelect`.
