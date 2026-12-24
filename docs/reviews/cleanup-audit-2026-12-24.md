# Cleanup audit, 2026-12-24 (all-in-one at 35c3346)

Whole-repo teardown review at the close of the Finish and Roundoff plans: the 112 Lua files the TOC loads. Tests, tools, desk/ and the plans were read only as evidence of use. Every finding below is fixed or closed with a reason.

## Method

- Three read-only passes, each over a third of the files by size, looking for code nothing reads, copies of a shared helper (docs/code-rules.md), leftovers of removed features, and options or arguments nothing uses. Every "unused" claim was searched over all Lua, XML, TOC, tests, README.md and docs/code-rules.md.
- Each finding acted on was read again against the code before the change. Two swaps to a shared helper turned out not to be neutral and were handled on their own (F3, K8).
- `python tests/run.py` after the last change: exit 0, lint 216 files 0 warnings, ruff 0 findings, 2432 of 2432 behaviour tests.
- Not covered: the data tables entry by entry (FlightData.lua, Training/*.lua, ProfessionRecipes.lua), fields only the game reads, and what a macro outside the repo may call.

## Fixed

| ID | Where | Finding |
|---|---|---|
| F1 | Core.lua CORE_WORDS | The slash word of the removed /hb cpu was still reserved |
| F2 | Loot.lua, Core.lua | The LootSlotClicked callback had no sender since HaploBox's own loot window went; its comments named the removed file |
| F3 | Core.lua HB.IsGroupUnit | Answered true for nil, false and a number; a defect of the shared helper found while swapping Lead.lua's copy for it. Fixed with a test that failed first |
| F4 | Widgets.lua UI.Ask | The delay, money and input options had no caller since HaploBox's own windows went; removed with their three tests and their words in docs/code-rules.md |
| F5 | Unlock.lua, Party.lua, QuestDB.lua, Loadout.lua, Training.lua | Fields nothing reads: banner.gridSwitch, p.petTile, Q.HasBit and Q.IsID, a waiting offer's id, a races list no class table sets, area on dungeon entries, group and row on objective entries |
| F6 | Core.lua HB.SendGroupChecked | The key argument was nil at every call |
| F7 | Escorts.lua, TeamQuests.lua, QuestLog.lua | `defaults = {}` does nothing |
| F8 | QuestTracker.lua, GuideWindow.lua, EnemyPlayers.lua | A next-frame flag written by hand (HB.NextFrame) |
| F9 | QuestFacts.lua, ClickCast.lua, ItemOwners.lua, Lead.lua, ProfessionRecords.lua, Style.lua, Training.lua, QuestPins.lua | Copies of HB.QuestDB.HasBit, HB.Trim, HB.IsGroupUnit, HB.Finite, HB.ServerTime, HB.secret, HB.Call, HB.Read and HB.MinimapMath.WorldPos. Stricter in one place: a quest pin's map corner read through WorldPos must also be a finite number, and the map API must be there, or the map places no pins (before: any readable number). The raw pcall counts of Style.lua and QuestPins.lua fall by one each |
| F10 | ClickCast.lua, TrainingTab.lua | A second table of the mouse button names; the levels-ahead count repeated as a literal (now Training's own, HB.Training.SOON) |
| F11 | Party.lua, ClickCast.lua, Supplies.lua, Loadout.lua, Whispers.lua | One-line forwarders and three forwarding closures |
| F12 | Widgets.lua, Bags.lua, Supplies.lua, Whispers.lua | Results no caller uses |
| F13 | Widgets.lua, ClickBind.lua, Party.lua, MinimapMath.lua | Arguments and defaults that never vary |
| F14 | Options.lua | The HB.OpenOptions guard in the file that defines it; the page words config and profile, which nothing in the repo used. Behaviour change for a macro outside it: `/hb options config` is now `/hb options team`, `/hb options profile` is `/hb options profiles` |
| F15 | Core.lua /hb frame | The undocumented words on, off, all and leader, used by nothing in the repo. Behaviour change for a macro outside it: `/hb frame on` and `/hb frame all` are now `/hb frame show`, `/hb frame off` is `/hb frame hide`, `/hb frame leader` is `/hb frame auto` |
| F16 | ClickCast.lua, Dispels.lua | A bare do block; a text map of each choice to itself |
| F17 | Whispers.lua, Lead.lua, Core.lua, Quests.lua, Party.lua | Comments that contradicted the code or described a mixed-version team |

## Closed without a change

| ID | Where | Finding | Reason |
|---|---|---|---|
| K1 | GuideFacts.lua | Observation fields no Lua reads (before, seen, unseen, doneBy, xp, completedAt, drops, startItem, frequency, objective ids, npcs' side, objects' services), about 2.7 MB of 5.6 MB by estimate | Generated data; which observations the guide work reads is decided in the guides subject, with the generator's inputs. Recorded there |
| K2 | GuideArrow.lua guidePaths | Account key for data no longer read or written | A known keeper: the facts build still reads it; removal is already approved for after that build |
| K3 | Profiles.lua P.Reset(name), Pets.lua r.petShown, WalkGraph.lua W.Way, GuideWindow.lua win.lines, Meters.lua w.titleButton | Read by tests only | Handles on objects the tests already hold; moving them adds test seams without removing code |
| K4 | Glow/Effects.lua | Per-effect icon tables are not read; comments name a file not in the repo | Kept as it came, under its licence |
| K5 | Core.lua, Profiles.lua, Unlock.lua, ProfileShare.lua | Existence guards on parts that always load | As triaged on 2026-12-04: not as a sweep |
| K6 | Cast.lua, ClickCast.lua | "Not yet checked in the game" | True, and what the reader needs to know |
| K7 | Guide.lua, QuestFacts.lua, QuestDB.lua clientMap; GuideArrow.lua, WalkGraph.lua yardsBetween; Guide.lua, GuideArrow.lua pause; ItemOwners.lua redrawSoon, Cheapest.lua queueRedraw; the four CC() one-liners; TRADE_SLOTS | Small look-alikes | One to three lines each with no common owner; a shared export would be more surface than the copy. The redraw pair and CC() were kept on purpose on 2026-12-05 |
| K8 | Lead.lua units() | Looks like HB.PartyUnits(true) | Not the same: the shared one leaves the player out when the player unit does not exist, which changes the healer in a test fixture. Kept |
| K9 | Hazards.lua stack branch | No shipped hazard sets stack | The data's own hook, described in HazardData.lua |
| K10 | SpellMacros.lua pickMacro | Returns true, read only for its error | The usual ok-or-error shape |
| K11 | Options.lua ALIASES frame, follow | Short words for a page | frame is in the README and the help; follow has a test |
| K12 | Style.lua S.FONTS and the font choices in Options.lua | Two lists of the font keys | One is the files, the other the order and names shown; a font needs both entries either way |
| K13 | Party.lua, Dispels.lua, Nodes.lua, QuestPins.lua, EnemyPlayers.lua, Training.lua, Supplies.lua, Quests.lua, QuestDB.lua | About 70 weaker candidates one pass dropped itself. As it reported them: guards that cannot trigger (K5's kind), the CC() one-liners (K7), short repeated sequences (a second validMap in Nodes.lua, the make-every-header-child sequence four times, the world map provider plumbing twice, a unit-tooltip block three times, two like sequences in Quests.lua, three like readers in QuestDB.lua), more frame fields only tests read (bar.pack, bar.keyring, menu.sub, compass.shade, page.hint, h.spellID), and one claim it rejected itself | Not acted on and not verified by me one by one: the pass kept its 25 most certain and reported these by group only. They are duplicates and test handles by its description, not unread code, but that rests on its screening, not on a second read. Open to a later pass |
