# 05 - Remove Every Compatibility Path

## Goal
No code stays for older builds, older saved data or toons on a different version (D003). The Hazards sound migration and the layout-share leftovers already went in 2da09f6. Left (research.md): W, Y and K still accepted on the group channel, and comments and test titles written for older builds. Current-data handling listed under Keep in research.md stays.

## Integration analysis
TBD before the first box (00.8 seeds it). Known so far:
- 00.4 lists every path and what is lost.
- Roadmap P007 rollback clause superseded by P017.

## Boxes
- [ ] **05.0** (agent) Before any edit: capture sanitized fixtures of the owner's current HaploBox saved files (research.md, Fixtures) with source path, date and build recorded; a test loads them as they are today. Find out which build really wrote each file (the game loads main; merges are the owner's), and if that format differs from all-in-one, cover it too. Provenance paths are redacted, and the fixture content is checked for private values (names, realms, whispers, notes) before it is committed.
- [ ] **05.1** (agent) The fixtures from 05.0 (owner's current saved data) load with no loss after the change; W, Y and K whisper-only, test_protocol's old-peer case removed, older-build comments and test titles reworded; orphan search repo-wide.
- [ ] **05.2** (agent) docs/code-rules.md: no compatibility code before the first stable release.
- [ ] **05.3** (product-owner) After /reload on every toon: no Lua errors, settings as expected.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
