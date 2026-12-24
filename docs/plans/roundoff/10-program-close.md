# 10 - Program Close

## Goal
A clean tree, a clean plan table, and main up to date.

## Boxes
- [ ] **10.1** (agent) Close-out reviews for the carried subjects whose old checkpoint never closed: Questing 02, 08, 10, 11, 12; World 01 to 04; Extras 01 to 05; Guides 01, 02, 04, 05. World 02 is closed. A subject rebuilt here is covered by its review here.
- [ ] **10.2** (agent) Calibrate the pre-mortem predictions still Pending in the archive (Questing 42, World 17, Guides 7) against what the checks showed. 32 of the 66 are left; the calibration tables name the box each waits for.
- [ ] **10.3** (agent) No temporary tool left: the bag click probe, `/hb cpu`, `/hb recorder probe`, `/hb rares probe`, with their tests and README lines.
- [x] **10.4** (product-owner) Close Desk and leave the desktop idle and unlocked for the full `desk/test.ps1` run.
- [ ] **10.5** (agent) Run it, and the touch-point check against the current client source.
- [ ] **10.6** (agent) Whole-repo cleanup audit; every finding fixed, or closed with a reason. Inputs since 2026-12-23: `python tools/unread.py` (declared names nothing but the tests read; candidates to judge) and the per-file numbers in tests/raw-pcall.json. Since 2026-12-24: comments that name another addon as the model for our code (the comment rule forbids it): a search for addon names finds 17 files beside ActionBars.lua, which was cleaned; the quest files that really read another addon's database are no finding, the others are to judge (WorldMap.lua, Core.lua, Options.lua, CastBars.lua, MapButtons.lua, TownServices.lua and tests).
- [x] **10.7** (product-owner) The settings study is deleted; the 2026-12-18 codebase review is kept in docs/reviews/.
- [ ] **10.8** (product-owner) Play the branch with every part on: no regression, no blocked action.
- [ ] **10.9** (agent) Lasting decisions and lessons to the roadmap; plan row and backlog closed; the two parked pair sessions of 2026-12-17 abandoned.
- [ ] **10.10** (product-owner) Merge all-in-one to main.
- [ ] **10.11** (product-owner) Sign off the plan and the program.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-22, 1: 10.7. Owner: "delete the study, commit the review as a record". The review's local temp paths are shortened to `<scratch>`, because the repository is public.
- 2026-12-23, 2: 10.1 and 10.2 in part. World 02 closed. The other carried subjects each still have an open in-game check, so they stay open. 29 predictions are settled from tests and the owner's checks (28 prevented, 1 confirmed: the jumping minimap pins); PM-18 to PM-23 of the Questing plan already had their rows. 31 are Inconclusive, with PM-23 32, and wait for a check, an update, guild traffic or an unflagged escort. An accepted box counts only for what the owner said about it.
- 2026-12-23, 3: 10.4, and a first run for 10.5. The first full `desk/test.ps1` run failed on "Stationary pointer does not undo a keyboard swap", about one run in four. The test waited a fixed 80 ms while the swap was still settling, and Desk rightly held hover focus off. The test waits for the swap to settle instead; then `desk/test.ps1` passed (342 checks, no group skipped), and 15 of 15 repeats. The touch-point check against client source 1.60.1.71619, the installed build, found no change; re-pinned. 10.5 stays open for the final run on the finished code.
- 2026-12-24, ahead of the close on the owner's word ("do whatever you can do without me"): the comments input of 10.6. Searched every "--" comment in shipped and test Lua (Libs and tests/blizzard left out) for about 45 addon names: 53 lines in 19 files. Reworded 30 lines in 9 files that named an addon as the model for our code (CastBars.lua, Dispels.lua, QuestPins.lua, QuestTargets.lua, QuestDB.lua, TownServices.lua, WorldMap.lua, tests/test_questpins.lua, tests/test_townservices.lua); two of them now name the data they describe (QuestieDB's numbering). Kept, each for a reason the comment rule allows: coexistence the code implements (Clique and ClickCastFrames in ClickCast.lua, UnitKit.lua and their test; Zygor in Guide.lua; LibDBIcon in MapButtons.lua, Minimap.lua and their test), data read at runtime or shipped with required attribution (every QuestieDB mention; InFlight in Flights.lua and FlightData.lua), and the dated source of HazardData.lua. Lua outside comments compared with HEAD file by file: identical. The box stays open: the audit itself is not done.
- 2026-12-24, ahead of the close: the unread-names input of 10.6. `python tools/unread.py`: 22 candidates in 114 files. Judged: 21 are read in ways the tool does not see: the six meter settings and their six defaults by a built key ("meterKind" .. i, "meterSeg" .. i; Meters.lua:124-125, 248, 255); HB.ToggleView, HB.ToggleGatherMap and HB.Streamer.ToggleTeam from Bindings.xml (26, 44, 53); the two OnLoad methods of the map pin mixins, called by the game's pin template (Nodes.lua:802, QuestPins.lua:785); three initializeFrame callbacks handed to the game's aura container in an options table (Dispels.lua:224, UnitKit.lua:366, 395); a metatable's __newindex (Profiles.lua:58). One is called by tests only: WalkGraph.lua W.Way, the search's own entry, which the walk graph's tests exercise and W.Travel's doc comment names; kept. No code change.
- 2026-12-24: for 10.3, one of the four temporary tools is gone: /hb cpu (Roundoff 01.11). Left: the bag click probe (the owner's word asked, G2), /hb recorder probe (02.4), /hb rares probe (03.2).
