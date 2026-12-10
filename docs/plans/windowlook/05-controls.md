# 05 - Controls

## Goal
If the owner wants more than the window shell (00.9): one WindowSkin primitive per control kind, each all or nothing with its own put-back: tabs (PanelTabButtonTemplate, TabSystem, LargeSideTabButtonTemplate, MinimalTab), buttons (UIPanelButton), scroll bars (MinimalScrollBar, UIPanelScrollBar), drop-downs (WowStyle1), the portrait (kept or hidden per the owner), and fading a parent's unnamed regions (the character window).

## Integration analysis
Seeds (research §2.4): tabs follow selection through hooksecurefunc on the window's SetTab or TabSystem:SetTab, never SetScript; buttons keep their own Normal and Pushed logic; state in our weak table. EllesmereUI's primitive per control kind is the idea (no code). Tests in tests/test_window_skin.lua per primitive.

## Boxes
- [ ] **05.1** (agent) Tab and button primitives with tests and contracts.
- [ ] **05.2** (agent) Scroll bar, drop-down, portrait and unnamed-region primitives with tests and contracts.
- [ ] **05.3** (agent) The windows of subjects 02-04 use them; README and code-rules updated.
- [ ] **05.4** (product-owner) In game: tabs switch and show the selected one, buttons press, scroll bars and drop-downs work, in and out of combat; no new blocked action or taint compared with the same attempt unskinned (a refusal the game gives anyway is expected).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
