# 05 - Controls

## Goal
Controls too (D002): one WindowSkin primitive per control kind, each all or nothing with its own put-back: tabs (PanelTabButtonTemplate, TabSystem, LargeSideTabButtonTemplate, MinimalTab), buttons (UIPanelButton), scroll bars (MinimalScrollBar, UIPanelScrollBar), drop-downs (WowStyle1), the portrait (kept, in the HaploBox style where possible: D002), and fading a parent's unnamed regions (the character window).

## Integration analysis
Seeds (research §2.4): tabs follow selection through hooksecurefunc on the window's SetTab or TabSystem:SetTab, never SetScript; buttons keep their own Normal and Pushed logic; state in our weak table. EllesmereUI's primitive per control kind is the idea (no code). Tests in tests/test_window_skin.lua per primitive.

## Boxes
- [x] **05.1** (agent) Tab and button primitives with tests and contracts.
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
- 2026-12-11, 3, 05.1 (panel tabs; TabSystem and side tabs wait for the windows that use them): spec.tabs (PanelTabButtonTemplate, a list path means each tab): every piece faded under our flat tab, the selected one with its own fill and an accent edge; selection read from the game's Left piece (hidden only while selected) by an OnUpdate on our own decoration that recolours only on a change, skipping a protected tab in combat; no hook on shared code (PM-3). Tests: test_window_skin +2 (select, deselect, selected-to-unavailable with the tab staying disabled, no repaint without a change, hover, put back; a tab missing a piece whole); mutation: repainting every update fails the no-change check. The stub frame index now ignores non-string keys.
- 2026-12-11, 4, 05.1/05.2 (owner results: red buttons, pooled buttons, hover): the button kind also takes the red three-slice template (Left, Center, Right); hover is read from the mouse by an OnUpdate on our own decoration (the game's pool clears a button's OnEnter/OnLeave, which dropped hooked hover), so no control script is hooked any more; spec.pools: a frame pool's active members skinned as buttons, read in one guarded walk, a member acquired while the window shows painted on the next quarter-second tick, members already ours untouched, nothing painted from a failed walk, a locked window waits. Tests: test_window_skin +4 (hover with scripts cleared and unreadable, three-slice and one missing its centre, pool member while open with no repaint of the others, failed walks and combat). Clone and pins moved to 1.60.1.71346 (the owner's client).
