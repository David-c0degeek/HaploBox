# 04 - Chat Look And Tools

## Goal
The chat in the HaploBox look (EllesmereUI chat style, ideas only) with the game's chat frames kept as the data plane; copyable and searchable history; no fade, no sticky channels, hidden chat buttons, editbox placement; every feature its own switch.

## Integration analysis
TBD at 00.8 (existing code, behaviour to preserve, reuse, integration point, references compared).

## Boxes
- [ ] **04.1** (agent) Pre-mortem on owning the chat look (taint, whispers, links, secret values in chat); PM-* records.
- [ ] **04.2** (agent) Chat look: background, tabs, edit box, scroll, hidden buttons; no FCF_* hooks and no window selection from Lua; tests.
- [ ] **04.3** (agent) Tools: copy window with search, history kept across /reload, no fade, no sticky channels, arrow keys, editbox on top or below; tests.
- [ ] **04.4** (product-owner) In game: chat reads and sends in every channel and whispers, links and copy work, in and out of combat; part off and /reload gives the game's chat look back.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
