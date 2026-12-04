# 07 - One Way To Assign Windows

## Goal
Windows are assigned in the Controls window and the tray menu only; the Settings window's "Account assignment" rows are gone (R2, D004).

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- SettingsForm BindLayout loop, SaveAndApply selections, the WindowChoice record, the label and grid row (audit R2, M3).

## Boxes
- [ ] **07.1** (agent) Settings assignment rows and their save path removed; README matches.
- [ ] **07.2** (product-owner) Assign and forget a window from Controls and tray.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
