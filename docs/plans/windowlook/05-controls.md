# 05 - Controls

## Goal
Controls too (D002): one WindowSkin primitive per control kind, each all or nothing with its own put-back: tabs (PanelTabButtonTemplate, TabSystem, LargeSideTabButtonTemplate, MinimalTab), buttons (UIPanelButton), scroll bars (MinimalScrollBar, UIPanelScrollBar), drop-downs (WowStyle1), the portrait (kept, in the HaploBox style where possible: D002), and fading a parent's unnamed regions (the character window).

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
- 2026-12-11, 1, 05.1 (buttons half; tabs open): WindowSkin spec.buttons (UIPanelButtonTemplate, a key path or a global name) and spec.close (UIPanelCloseButton): each faded and given our flat button (border, accent edge on hover; the close button a thin X of two rotated lines), each all or nothing on its own, put back with the window; a protected control (named or already skinned) holds the whole window in combat under its one after-combat key. The quest group names its buttons and close buttons. Tests: test_window_skin +3, test_window_look +1; mutation: without the control guard the combat test fails. Contract window-look lists the quest dialog buttons. 1690/1690, lint 0.
- 2026-12-11, 2, 05.2 (scroll bars): spec.scrollbars (MinimalScrollBar): the track and its thumb each faded under a flat fill of ours (the thumb grey, accent under the mouse; the arrows keep the game's look); control kinds now one KINDS table in WindowSkin (button, close, track, thumb); a path may start with a global frame name followed by keys. The quest group lists its four quest scroll frames, the gossip greeting and the popup. Tests: test_window_skin +2, test_window_look +1. Contract window-look lists the quest scroll frames.
