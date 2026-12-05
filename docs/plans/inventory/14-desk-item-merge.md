# 14 - Desk Merges Item Data On Disk

## Goal
Desk merges every account's item data from the SavedVariables files into each account, so a toon sees all accounts' items without being grouped. How and when Desk may write is an owner decision (today Desk reads SavedVariables read-only, P011).

## Integration analysis
- Existing: SavedVariablesReader (data-only parser, 2 MB cap) and TeamSource (account folders, the account root from a running client or WtfFolder), TrayApp's 5-second team refresh, AppSettings.ProcessNames. The addon already reads HaploBoxItems.team (filled by team sync; own characters always win), so Desk fills that and the addon needs no change.
- Reuse: the reader gains top-level value spans (ParseWithSpans) instead of a second parser; account enumeration follows TeamSource; the client check uses the existing process names.
- New: ItemMerge.cs (merge, serializer, guarded write), a setting MergeItemData with a Settings checkbox, the tray watcher.
- Behaviour kept: nothing else in the file changes (byte-identical outside the item data); the team reader is unchanged.
- Risks: PM-18 to PM-20 (pre-mortem.md).

## Boxes
- [x] **14.1** (product-owner) Decide when Desk may write SavedVariables (for example only while no client is running). Decided 2026-12-05: only while no WoW client runs, backup and atomic replace, item data only, read back (D008).
- [x] **14.2** (agent) Pre-mortem; merge with tests; never writes while a client could overwrite the file.
- [ ] **14.3** (product-owner) After a merge and login: each toon sees every account's items (set WtfFolder in settings.json, or start Desk with one client and close all clients; app.log says "item merge: <account> got N characters").

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 14.2 · ItemMerge.cs: newest record per character from every account (own records and team copies), copied into the other accounts' HaploBoxItems.team (from = "Desk"), own characters never, account bank never; only the HaploBoxItems bytes replaced; staged temp, byte-for-byte snapshot compare, client check, File.Replace with backup, read-back, guarded atomic rollback; lossy UTF-8 or another format skipped. SavedVariablesReader.ParseWithSpans. Setting MergeItemData + Settings checkbox; TrayApp merges at start (WtfFolder) and 15 s after the last client closed. Self-test group item-merge (19 checks, including a string that is not UTF-8 through a Lua escape and the merge schedule). desk/README, item-data.md, roadmap P019 (P011 amended). desk/test.ps1: format clean, 0 warnings, 319 checks.
