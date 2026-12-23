# 09 - The Owner's Menu

## Goal
A record of what the owner decided about the features DaylightUI has and HaploBox lacks (report §7). Not a second scope vote and not a list to build. A row without an answer stays unselected: it is not a refusal, it stalls nothing, and it can be answered at any time until the plan's gate. At the gate the rows still unanswered are recorded as unselected and 09.1 closes; that needs no deferral from the owner.

## Integration analysis
None is built here. A yes goes to the box that already exists for it, or, where none exists, to a new subject with its own analysis. Own nameplates would start with a pre-mortem: DaylightUI's have an open fault (plates vanish until a reload) whose cause its author has not found.

## Boxes
- [x] **09.1** (product-owner) Yes, no or later per row, whenever you like. **Answered 2026-12-23 (D009).**

| Feature | Size, as a guess for our own core | A yes goes to | Answer |
|---|---|---|---|
| Proc glow and attack flash on action buttons | small | 06.5, if the action buttons are restyled (a yes on B10). If B10 is a no, subject 06 stays abandoned: a yes here then needs its own decision row and a new small subject for glow on today's buttons | yes, 2026-12-23 |
| Weapon enchants (poisons, stones, oils) in the buff window | small | 05.8 | yes, 2026-12-23 |
| Own nameplates (health, cast, auras of mine, threat colour) | large; the biggest gap in "all-in-one" and the riskiest | a new subject, after a pre-mortem | not now, 2026-12-23: "seperate decision after finish" |
| Swing timers | small; melee and hunters | a new subject | not now, 2026-12-23: a separate decision after this plan |
| Fade rules for frames and bars (combat, mouseover, target) | medium; quieter follower windows | a new subject | not now, 2026-12-23: a separate decision after this plan |
| Threat percent on the target | small | a new subject | yes, 2026-12-23: subject 12 |
| A sample raid for placing and judging frames | small; helps subject 11 | a new subject | yes, 2026-12-23: subject 12 |
- [x] **09.2** (agent) Each answer recorded here with its date. A yes with an existing box: a decision row, and that box opens. A yes without one: a decision row, a subject file and a tracker row.

## Hindsight checkpoint
- [x] Sweep of the touched files: dead code, duplicates, stale comments
- [x] Captain Hindsight review recorded, verdict `CLOSE`

### Captain Hindsight, 2026-12-23
- **Sweep:** the subject touched plan texts only; read again for stale lines: none.
- **Keep:** every row has its answer and date; each yes went where the table said: 06.5 (open, waits with subject 06), 05.8 (done), subject 12 (12.1 and 12.2 done, the owner's look open). Each of the three built extras has a switch, as D009 says. Their defaults differ and are each subject's own: weapon enchants are on inside the buff window's part, which is itself off by default (Buffs.lua, buffsEnchants); the two of subject 12 are off.
- **Fix before closing:** one, done in this slice: the three rows answered "not now, a separate decision after this plan" (own nameplates, swing timers, fade rules) had no box that carries them out of this plan, which is removed at its end. 10.6 now names them: they go to docs/roadmap.md as open questions for the owner.
- **Record:** no new decision. No new lesson.
- **Risk:** proc glow (06.5) waits on subject 06, which waits on 02.2's outcome; if 06 is abandoned, the table's own rule applies (a decision row and a small subject).
- **Verification:** records only; the three built extras were verified in their own subjects (05, 12).
- **Verdict:** CLOSE.

## Progress log
- 2026-12-23, slice 1: 09.1, 09.2. Four yes (06.5 and 05.8 opened; subject 12 created for threat percent and the sample raid), three "not now".
- 2026-12-23, slice 2: hindsight checkpoint: sweep and review recorded; 10.6 now carries the three "not now" rows to the roadmap. CLOSE.
