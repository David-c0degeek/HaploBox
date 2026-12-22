# 18 - Owner Requests, Second Batch

## Goal
The owner's in-game report of 2026-12-05 (screenshots in the owner's desktop folder, not in the repo): (1) Mini Heal dispel look like Decursive: the tile fills with the dispel colour, only the border stays class colour; (2) a ding is reported to the team in chat; (3) loot gets stuck when a toon's bags are full; (4) the vendor gossip option ("let me browse your goods") is picked by itself; (5) quest sharing says it failed while the team got the quest (escort quests); followers report quests they accept; (6) the decurse bar stops a cast in progress like Decursive; (7) linked meter windows resize together; (8) sending layouts leaves the decurse bar wrong; (9) the damage small window's text reads "-0"; (10) editing layouts from the main window leaves the team frame's text huge.

## Integration analysis
- (10) Party.lua tileText puts the shared font object back on main rows with HB.Style.UseFontObject; the game keeps a size set by SetFont over a SetFontObject to the object the string already has, so main rows kept the tile size after a preview. UseFontObject copies the object's font and keeps the string following the object in S.Apply. The test stub models the game (SetFontObject keeps a string's own font).
- (9) Party.lua updateHealth: in combat the deficit goes through UnitHealthMissing (secret) with SetFormattedText("-%d"), which shows "-0". C_StringUtil.TruncateWhenZero + WrapString (both take secrets) give "" at zero.
- (8) Dispels update() never placed the bar again, so a layout change (window swap, layouts received, preview) left it at the old place: applyBar places it. decurseSize and decurseVertical are size and shape of a frame, so they belong to the layout (LAYOUT keys checked by the setting's own check, read with HB.Option), sent and undone with it.
- (7) Meters.lua resize: resize.start read oldW/oldN from HB.db (leftover of the layout move: an unchanged axis was reset to its default); windows docked above/below share the new width, left/right share the new row count.
- (1) Owner correction: the decurse bar only, never the team rows. The bar already fills inside a class-colour edge; what the owner sees in game needs their detail (asked).
- (6) Decursive's MUF clicks are macros "/stopcasting\n/cast [@unit,help][@unit,harm] spell" (DCR_init.lua:2302-2308). The decurse bar buttons get the unit from their group header, also in combat, so the macro text is set in a secure snippet when the click starts.
- (2), (5) team messages over HB's addon channel; (4) GOSSIP_SHOW; (3) bags full at LOOT_OPENED.

## Boxes
- [x] **18.1** (agent) Visual fixes (10), (9), (8), (7), (1) with tests.
- [x] **18.2** (agent) The decurse bar stops a cast (6), switchable.
- [x] **18.3** (agent) Ding report (2), quest accepted reports (5), vendor gossip (4), each switchable.
- [x] **18.4** (agent) Loot with full bags (3).
- [x] **18.5** (product-owner) In game: each of the ten.

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Sweep (2026-12-05, repo-wide): every HB.* definition checked against all references (string lookups, the REDRAW list, Bindings.xml, tests): none unused, every HB.Test seam has a reader. Identical local function bodies across all files: the item info reader (Bags, Cheapest, ItemOwners) became HB.ItemInfo/ItemLoading/ItemClass (fce93ef); Cheapest queueRedraw and ItemOwners redrawSoon kept (four lines over each window's own state); four spellName copies and Options reloadPending / Profiles partsDiffer predate this plan, recorded as roadmap R011. No plan reference in code, tests or README (git grep); this subject's commit messages are plan-free.

Captain Hindsight, 2026-12-05:
- Keep: every one of the ten is switchable; the font and bar tests were checked to fail with the fixes reverted.
- Fix before closing: none.
- Record: 18.4 was built from a reading of the owner's report and the owner confirmed it (18.5); nothing new.
- Risk: none open.
- Verdict: CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 18.1 · UseFontObject copies the object's font (stub models the game keeping a set size); secret deficit through C_StringUtil.TruncateWhenZero/WrapString; decurse bar placed on every update, decurseSize/decurseVertical in the layout; meter resize reads HB.layout and linked windows share width (above/below) or rows (beside), cancel restores all. Verified: python tests/run.py lint clean, 791/791; the font and bar tests fail with the fixes reverted (checked).
- 2026-12-05 · slice 2 · 18.2 · setting decurseStopCast (on): used bar slots are macros; a SecureHandlerWrapScript OnClick pre-body writes "/stopcasting\n/cast [@unit,help][@unit,harm] cure" from hb-cure-<slot> and the header's unit at the click (pet cure without /stopcasting; no unit or cure: macro cleared); off or no wrap: plain spell. README. Verified: python tests/run.py lint clean, 793/793.
- 2026-12-05 · slice 3 · 18.3 · ding from the stats on every team client (dingAlert, not this toon's own, chat only); followers whisper A|<title> to the leader on QUEST_ACCEPTED (reportQuestAccepts), the leader checks FromTeamHere and prints one line per quest after 2 s; "not shareable" says followers report; new Gossip.lua module picks the one vendor-icon option when the NPC has no quests (Shift skips). README. Verified: python tests/run.py lint clean (33 files), 801/801.
- 2026-12-05 · slice 4 · 18.4 · closeLootWhenFull (on): an auto loot window (LOOT_OPENED autoLoot) that gets ERR_INV_FULL closes 0.3 s later, once, unless it closed or another opened meanwhile; generic chat notice. My reading of the report, checked by the owner in 18.5. README. Verified: python tests/run.py lint clean, 806/806.
- 2026-12-05 · slice 5 · 18.1 (1) · owner detail: a debuffed square turns wholly "class colour". The game's dispel colours (PreserveAsset) look like the mage, warlock, hunter and druid class colours. As Decursive: one session-long Step colour curve by click priority (red left, blue right, orange Shift+left, purple Shift+right, white Ctrl), points rebuilt in update(), passed as customDispelColorCurve to the bar only; a Cooldown with countdown numbers via SetDurationCooldown; tooltip lines in those colours. README. Verified: python tests/run.py lint clean, 808/808.
