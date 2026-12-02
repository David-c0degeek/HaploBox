# 03 - Desk knows the team

## Goal
Desk reads the team from HaploBox's saved settings (team names, roles, leader, which account each toon is on), so its controls, tray and layouts can say "Haplo (leader)" instead of "WoW 3", and later place windows by role.

## Integration analysis

TBD before 03.1. Known: the team roster is the account-wide SavedVariable HaploBoxTeam (HaploBox.toc:6; Core.lua:120,140,453-474), one file per WTF account, so the five accounts hold five snapshots that can differ; per-character settings (role picks, profiles) are in HaploBoxDB. Record which file and fields are authoritative for each account and how Desk shows a disagreement or an ambiguous read. A process id, window title or login order alone does not prove which WTF account a window belongs to: an unproven association never routes windows until the owner maps it or confirms the evidence. Also: when WoW writes SavedVariables (logout and /reload only), and whether a hand-written Lua table reader is enough (no code execution, size limits).

## Boxes
- [ ] **03.1** (agent) A read-only reader for HaploBox saved settings in Desk: plain Lua tables only, size and depth limits, no code run, a bad file keeps the last good read; tests with real-shaped files, including five accounts that disagree and a stale file.
- [ ] **03.2** (agent) Desk shows team names and roles in its controls and tray, matched to its accounts. A match Desk cannot prove shows as unconfirmed and is never used to place windows; the owner confirms or corrects it in Settings. Disagreeing snapshots are shown, not silently merged. Tests for mismatch and stale reads.
- [ ] **03.3** (agent) The addon saves what Desk needs (team, roles, leader) where Desk can read it, without new chat traffic; a /reload makes it fresh; docs say when Desk sees changes.
- [ ] **03.4** (product-owner) Owner checks Desk shows the right names and roles for all five toons.

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
