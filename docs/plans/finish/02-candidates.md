# 02 - The Places In Our Code To Check

## Goal
Each candidate of report §4 gets one of three outcomes, with its evidence in the log:

- **fixed**: a contract violation, a failing reproduction or a reading from the client showed a fault, and the change removed it;
- **no change**: the check showed no fault. That the contract would allow another way, that another way is cleaner, or that DaylightUI does it differently is not a fault;
- **pending**: the check could not decide; the box stays open and says what is still needed and from whom.

## Integration analysis
- **Existing:** every game touch point has a contract tag and a pin (docs/code-rules.md, tests/blizzard). The candidates sit in ActionBars, Minimap, Options, Quests, Vendor, QuestTracker, Guide, Whispers, InteractGlow, Bags, ItemOwners, Skins, WorldMap, Unlock, Party and Dispels.
- **Preserve:** Roundoff's fixes for the bank taint (01.4, 01.12) and their tests; reversible parking in UnitKit; the skins' contract tags.
- **Reuse:** HB.ReportError for S8; Kit.ParkBlizzard for anything that must be hidden; HB.AfterCombat; the reading of 01.1.
- **Order:** checks first (02.1 to 02.9), then the owner's readings (02.10 to 02.14), then changes only where one of them showed a fault.
- **Risk:** these are daily-used paths. Each change is one commit with its own test, so one can be taken back alone.

## Boxes

Checks from the source and the harness:

- [ ] **02.1** (agent) S8, Skins.lua:393-398 (ours): a test with a failing adapter shows the next one does not run. That is the reproduction; then each adapter runs through the shared error report. Test: the next one runs, the error is reported once.
- [ ] **02.2** (agent) S1, ActionBars.lua:312: read the client's contract for the range-check switch and what their changelog records about addon calls to it. Fixed only if the contract or a reproduction shows our call pattern unsafe (then: no call, range read on a slow timer only while a target exists, a test that the switch is never called and the range colour still changes). Else no change.
- [ ] **02.3** (agent) S3, Vendor.lua:150-161: from the client's trainer contract, a test that offers a line for a new profession, a pet trainer's line and a line whose cost cannot be read. Each one that Train all buys is a reproduction and gets its guard; each one it already leaves alone is no change.
- [ ] **02.4** (agent) S7, Bags.lua:105, 115, 116: show the fault first: the contract path on which the game reads the template fields from a protected call, and a test or reading that our paint leaves them addon-written. Without both, no change. With both: replaced, not dropped: cooldown through the game's cooldown helper, readable and occupied state still shown; a test that the fields stay unwritten and that cooldown, lock and empty state paint as before.
- [ ] **02.5** (agent) S7b, ItemOwners.lua:68: a test that counts tooltip draws on the item post-call. A double draw is the reproduction; the second Show then goes only if the owner lines still size the tooltip from a bag slot, a chat link and a comparison. No double draw: no change.
- [ ] **02.6** (agent) S4, QuestTracker.lua:42-62: read the tracker manager's contract. Fixed only if it shows that hiding the managed frame or the re-hide hook writes state the game later reads in a protected path, or 02.11 names it. Else no change, with the contract lines recorded.
- [ ] **02.7** (agent) S2, Minimap.lua:141, Options.lua:1297, Quests.lua:315: read the panel manager's contract for what an addon call writes. Fixed only for a call that 02.10 names or that the contract shows marking state a protected path reads. Else no change.
- [ ] **02.8** (agent) S9, Unlock.lua:103-119: established is only that the flag is never cleared. Read the client's contract for what a user-placed frame gets at login. Fixed only if the contract or 02.12 shows the client placing our frame against our saved place; then the flag is cleared on every way a drag ends (stop, hide while held, a layout change in between; Unlock.lua:47, 90, 116) with a test for each. Else no change.
- [ ] **02.9** (agent) Pre-mortem before the first change to S2, S4 or S7 that a check has justified; its predictions go to pre-mortem.md with their boxes. Not run if none of the three is changed.

Readings and checks in the game (each needs 01.1 shipped; I check first which checkout the game loads and at which commit):

- [ ] **02.10** (product-owner) S2, S5, S5b. After a fresh `/reload`, out of combat, do one action, type the reading command, send its lines, then `/reload` before the next: (a) the HaploBox game-menu button under the minimap, open and close (Minimap.lua:137-142); (b) in the game's own settings, the HaploBox category's "Open HaploBox settings" button (Options.lua:1294-1298); (c) on a follower with "accept shared quests" on: the leader shares an eligible quest, the follower takes it and its quest window closes (Quests.lua:308-315, 443-454), with the reading typed on that follower; (d) as leader: a click on the name in a current forwarded whisper, which opens the reply draft; nothing needs sending (Whispers.lua:171-177); (e) a right-click on a tracker row, which opens the quest log (QuestTracker.lua:85-93); (f) a guide step that sets a waypoint (not a quest in the log) while the world map is open (Guide.lua:644-646). A reading counts only for the path that was really taken: an action that could not be done as written is recorded as pending, never as clean.
- [ ] **02.11** (product-owner) S4, S10. After a fresh `/reload`: open and use each skinned window once (character, spellbook, talents, professions, mail, vendor, auction, social, quest and gossip, world map), then the reading command; send the lines. Once more after a quest was accepted and the tracker changed.
- [ ] **02.12** (product-owner) S9. Drag a HaploBox window by its title outside unlock mode, `/reload`: is it where you left it? Then once after a full game restart.
- [ ] **02.13** (product-owner) S6. With Interact glow on, type the line I give and send what it prints; and after a long session with the glow on (a flight, a loading screen, a spell drag): are nameplates and speech bubbles still there? Extends Roundoff 05.8.
- [ ] **02.14** (product-owner) S11. Once, when the chance comes: join or leave a raid while in combat. Do the raid tiles and the decurse bar follow?

After the readings:

- [ ] **02.15** (agent) S5, S5b and S10: change only what 02.10 or 02.11 named, by the client's own callbacks or events; the rest is no change. S6 and S11: fixed only on what 02.13 or 02.14 showed.
- [ ] **02.16** (product-owner) After the changes: a dungeon with every part on; the reading command at the end; send its lines and any blocked action. The same play as Roundoff 06.4.
- [ ] **02.17** (agent) Fix what 02.16 finds. Then the pattern list: for each candidate that ended as fixed, a search that must stay empty in shipped files, with its reason. Nothing enters the list without a fault shown here.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
