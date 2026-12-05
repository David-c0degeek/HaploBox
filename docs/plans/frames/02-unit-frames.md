# 02 - Player, Target, Target Of Target And Focus Frames

## Goal
HaploBox frames for the player, target, target of target and focus on the kit, in the HaploBox look, placed in unlock mode, with click-casting; Blizzard's frames hidden while the part is on and back after the part is switched off and /reload. Each frame can be switched off on its own.

## Integration analysis
To be completed before the first box (seeds from 00):
- The kit (01), Unlock.Register, ClickCast frame list, profile settings per frame.

## Boxes
- [ ] **02.1** (agent) Player and target frames: health, power, name, level, classification, combat and rest marks, raid target icon; right-click menu as Blizzard's.
- [ ] **02.2** (agent) Target of target and focus frames; Blizzard's four frames hidden while on (00.4 path), never in combat.
- [ ] **02.3** (agent) Options and unlock placement; every frame switchable; cold-load coverage.
- [ ] **02.4** (product-owner) In game: the four frames show the right units in and out of combat, the menus work, click-casting works, no blocked-action message; switching the part off and /reload brings Blizzard's back.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
