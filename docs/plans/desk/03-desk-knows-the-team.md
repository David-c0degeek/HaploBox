# 03 - Desk knows the team

## Goal
Desk reads the team from HaploBox's saved settings (team names, roles, leader, which account each toon is on), so its controls, tray and layouts can say "Haplo (leader)" instead of "WoW 3", and later place windows by role.

## Integration analysis

Found (2026-12-02): HaploBoxTeam = { leader, order = {names}, roles = {[name]=role}, leaderEpoch, leaderEpochName } in each WTF\Account\<account>\SavedVariables\HaploBox.lua; the owner's five accounts (#1, #3-#6) hold the same leader and order, but #1 and #3 lack the dps roles and #4 has one: Core.lua applyTeam keeps a stored role when the team message has none, so accounts learn roles at different times. Authoritative: none by write time (a stale account can /reload last); agreement of all readable accounts, or the owner's chosen account. Desk has no proof of which account a window is: the owner's slot-to-toon map is the only association, display-only here; subject 04 may route only on TeamView.Verified plus that map. WoW writes SavedVariables at logout and /reload only, so Desk re-reads by length and write time on the existing 1 s timer (every fifth tick). A hand-written data reader is enough: WoW writes only literals and tables. No addon change is needed (03.3): HaploBoxTeam already carries team, roles and leader, without new chat traffic. Reused: the tray timer, Controls grid and Settings save; new: SavedVariablesReader, TeamSource (no existing reader to extend).

## Boxes
- [x] **03.1** (agent) A read-only reader for HaploBox saved settings in Desk: plain Lua tables only, size and depth limits, no code run, a bad file keeps the last good read; tests with real-shaped files, including five accounts that disagree and a stale file.
- [x] **03.2** (agent) Desk shows team names and roles in its controls and tray, matched to its accounts. A match Desk cannot prove shows as unconfirmed and is never used to place windows; the owner confirms or corrects it in Settings. Disagreeing snapshots are shown, not silently merged. Tests for mismatch and stale reads.
- [x] **03.3** (agent) The addon saves what Desk needs (team, roles, leader) where Desk can read it, without new chat traffic; a /reload makes it fresh; docs say when Desk sees changes.
- [ ] **03.4** (product-owner) Owner checks Desk shows the right names and roles for all five toons.

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-02 · slice 1 · 03.1-03.3 · plan agreed with codex (#15 challenge, #16 agreed: newest write is never authority; Verified only when all known accounts read now and agree, or the owner's chosen account; cap while reading; no paths or contents in logs; no character-folder guessing). SavedVariablesReader + TeamSource; Controls get a team line, a Team account list and a Toon column/list per slot (tray tooltip is limited to 63 characters, so the team shows in Controls). Real files: the first rule (exact role sets) called the owner's five accounts disputed because three lack dps roles; changed to "a missing role is unknown, two roles for one toon is a conflict", and the agreed team takes the known roles. desk/test.ps1 -Groups team (with HAPLOBOX_DESK_WTF on the owner's WTF): 21 checks, "Team: 5 toons, leader Haplina Wildheart (every account agrees)". Full desk/test.ps1: SUCCESS: 285 checks passed; 4 test groups skipped..
- 2026-12-02 · slice 2 · 03.1, 03.2 · codex #17: agreement is checked against everything earlier accounts said (two older accounts with different roles for a toon the newest lacks now disagree); a file that held a team and loses it, or a team without leader or members, blocks Verified (also as the chosen account); a failed pass over the account folder leaves no verified team (TrayApp shows TeamSource.View in finally). team group 26 checks incl. real files agree; full desk/test.ps1: SUCCESS: 298 checks passed; 0 test groups skipped..
