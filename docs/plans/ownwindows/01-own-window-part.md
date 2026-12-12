# 01 - Own window part and takeover

## Goal
One "Own windows" part that every own window uses. It provides:
- a switch per window;
- one way to take over each kind of opening (a Toggle function, a game event, the interaction manager), proven in game first;
- a "game window" button, and Shift while opening, for the game's own window;
- Esc, our key bindings, and the window's place.

The add-on list and the clock are its first two windows: both are small, and neither has a restricted action.

## Integration analysis
- **Window shell:** HB.Unlock.Window already gives border, title, close, saved corner, drag, Esc (UISpecialFrames) and the unlock element. Extend it with a tab strip; no second shell.
- **Widgets:** Widgets.lua has buttons, toggles, dropdowns, input boxes and scroll areas. The tree list is added there (01.4), not in the part.
- **Takeover:** Bags parks the game's bag frames (HB.Kit.ParkBlizzard) and hooks the game's Toggle functions. That works for plain frames; UIPanels go through the panel manager (PM-1), so the probe decides.
- **Window look:** a game frame's spec, or its page entries, go by the retirement rule (plan §6.29). Before that, switching the own window off gives the skinned game window; after it, the stock one.
- **Modularity:** a part like every other (HB.NewModule), with a switch per window; off in code, on on the owner's PC.
- **Risks:** PM-1 (takeover), PM-2 (combat), PM-3 (lost features), PM-4 (parity), PM-5 (old paths).

## Boxes
- [ ] **01.1** (agent) Takeover probe (probe unit, not shipped): a temporary command that tries each candidate method on one window per opening kind:
  - Toggle function: the clock, the add-on list and the character window. Methods: the Toggle hook plus hiding the game frame, parking under a hidden parent, an override binding to our toggle.
  - Game event: the gossip window (GOSSIP_SHOW through the game's CustomGossipFrameManager) and the quest dialog (QUEST_DETAIL, the frame's own events). Methods: hiding on show, parking, unregistering the frame's events.
  - Interaction manager: the merchant (`RegisterPlayerInteraction`). Methods: registering our own frame for the type, hiding on show, parking.
  After each try it prints the panel slots (`GetUIPanel` left, center, doublewide), the frame states and the micro button state. Removed before 01.3.
- [ ] **01.2** (product-owner) Run the probe in game, with the taint log on (`/console taintLog 1`); paste the output and Logs/taint.log (manual-actions.md 01.2). Out of combat and in combat for the Toggle kind; at an NPC with gossip, a quest giver and a vendor for the other two. Result per kind: a method that leaves no panel slot taken, no game frame shown and no taint, or "none". A kind with "none" keeps its windows as the game's (D003).
- [ ] **01.3** (agent) The Own windows part (PM-1 to PM-4):
  - a switch per window;
  - one takeover helper per opening kind, using the method 01.2 proved, with tests per kind that the game's window never shows;
  - the "game window" button and Shift;
  - our key bindings, as override bindings set out of combat;
  - Esc;
  - the Window look spec or page entries retired by plan §6.29;
  - tests/test_cold_load.lua: a window that is off makes no frame, hook or event.
- [ ] **01.4** (agent) Tree list in Widgets.lua: a scrolled list with header rows that expand and collapse, rows reused as it scrolls, and keyboard and wheel scrolling; tests.
- [ ] **01.5** (agent) Clock window (TimeManager): clock options, alarm and stopwatch toggle, through the same CVars (the alarm keeps working); the minimap clock opens ours. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **01.6** (agent) Add-on list window: enable or disable per character or for all, load on demand, the "load out of date" box, reload, and dependencies; the game menu's Add-ons button opens ours. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **01.7** (product-owner) In game: the clock and the add-on list open as ours from every entry point (key, button, game menu, minimap clock). The game's window never shows, and a game panel opened next sits where it should. Esc closes ours in one press. The windows work in combat. No new taint (manual-actions.md 01.7).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
- 2026-12-12, 1, 01.1: TakeoverProbe.lua (/hb takeprobe <method>: none, hide, hidepanel, park, unregister, register, binding; off; report; clear), its tests, contract takeover-probe; every line also kept in the saved data (takeProbeLog) to read after a logout. Waits for the owner's run (01.2).
