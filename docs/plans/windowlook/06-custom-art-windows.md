# 06 - Custom-Art Windows

## Goal
Per the owner's answer (00.9): AchievementFrame, CalendarFrame, GuildBankFrame, CommunitiesGuildLogFrame, the vanilla group finder (LFGParentFrame), TaxiFrame, GuildControlUI and GameMenuFrame either get their own art list each or stay as the game draws them.

## Integration analysis
Seeds (research §1, §2.5): each window has its own named art; Minimap.lua toggles the game menu; Gossip opens the flight master's window (its map canvas is left alone).

## Boxes
- [ ] **06.1** (agent) The windows the owner chose, each with its own spec, contracts and tests; the rest recorded as left.
- [ ] **06.2** (product-owner) In game: each chosen window looks right and works.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
