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
- [x] **01.1** (agent) Takeover probe (probe unit, not shipped): a temporary command that tries each candidate method on one window per opening kind:
  - Toggle function: the clock, the add-on list and the character window. Methods: the Toggle hook plus hiding the game frame, parking under a hidden parent, an override binding to our toggle.
  - Game event: the gossip window (GOSSIP_SHOW through the game's CustomGossipFrameManager) and the quest dialog (QUEST_DETAIL, the frame's own events). Methods: hiding on show, parking, unregistering the frame's events.
  - Interaction manager: the merchant (`RegisterPlayerInteraction`). Methods: registering our own frame for the type, hiding on show, parking.
  After each try it prints the panel slots (`GetUIPanel` left, center, doublewide), the frame states and the micro button state. Removed before 01.3.
- [x] **01.2** (product-owner) Run the probe in game, with the taint log on (`/console taintLog 1`); paste the output and Logs/taint.log (manual-actions.md 01.2). Out of combat and in combat for the Toggle kind; at an NPC with gossip, a quest giver and a vendor for the other two. Result per kind: a method that leaves no panel slot taken, no game frame shown and no taint, or "none". A kind with "none" keeps its windows as the game's (D003).
- [ ] **01.3** (agent) The Own windows part (PM-1 to PM-4), each takeover kind shipped with its first window (D007):
  - [x] a switch per window; the plain-frame takeover (the clock); the "game window" button and Shift; Esc; tests/test_cold_load.lua (OwnWindows.lua, with 01.5);
  - [x] the UI-panel takeover (HideUIPanel from OnShow, out of combat only; the stock window in combat, and when the panel stays shown), with the add-on list (01.6);
  - each entry path other than our key bindings (micro buttons, minimap clock, game menu buttons) proven in game before a window relies on it, with the stock window as the outcome where a path cannot be redirected (01.7);
  - the override key bindings (set out of combat) move to 02.1 with the character window, the event takeover to 07.2 and the interaction-manager takeover to 07.3, whose helper ends the game's interaction when our window hides, with a test, verified in game (07.5) before that window is switched on;
  - the Window look spec or page entries of each window retired by plan §6.29 with that window.
- [x] **01.4** (agent) Tree list in Widgets.lua: a scrolled list with header rows that expand and collapse, rows reused as it scrolls, and wheel and scroll-bar scrolling (no keyboard scrolling: D008); tests.
- [x] **01.5** (agent) Clock window (TimeManager): clock options, alarm and stopwatch toggle, through the same CVars (the alarm keeps working); the minimap clock opens ours. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [x] **01.6** (agent) Add-on list window: enable or disable per character or for all, load on demand, the "load out of date" box, reload, and dependencies; the game menu's Add-ons button opens ours. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **01.7** (product-owner) In game, for the clock (the minimap clock cold after a /reload, the game's clock path, Shift-click, the Game window button; an alarm set two minutes ahead in the game's clock fires with the warning sound and its message while ours is closed, and ours turns it off) and the add-on list (the game menu's AddOns button opens ours out of combat and the game's in combat; a change shows "reload" and Okay reads Reload UI and reloads; Cancel and Esc drop changes; Shift and the Game window button give the game's list from the saved state; opening it again from the game menu while ours has unsaved changes keeps them; note whether the game menu stays open beside ours), each entry point out of combat and in combat (our key bindings, the minimap clock, the game menu's Add-ons button, any other the window has), against the outcome 01.3 records for it (D006): a proven redirect opens ours alone, with no game window and no panel slot taken; a path left to the game opens the game's window as it does today. A game panel opened next sits where it should. Esc closes ours in one press. No HaploBox blocked action, and no new taint log entry (manual-actions.md 01.7).

## Probe result (01.2)
The owner ran the probe three times on 2026-12-12, one method per UI session, out of combat and in combat at a training dummy, with `taintLog` 1 (checked: `GetCVar("taintLog")` gave "1"). Read from the probe's saved log.

| Method | Out of combat | In combat |
|---|---|---|
| none (baseline) | The character window takes the left slot and lights the micro button; the add-on list takes center; the clock takes no slot (plain Show); gossip, quest and merchant take left, the merchant replacing gossip | The character window opens as usual |
| hide (Hide from OnShow) | Hidden, but the slot stays taken (character, add-on list, quest, gossip): the next press of the key closes the unseen window | The same |
| hidepanel (HideUIPanel from OnShow) | Hidden and the slot freed for every window reached (character, add-on list, clock, quest, gossip); the add-on list falls back to the game menu, as the game does. The merchant was not reached (the vendor's gossip closed first) | Does nothing: the character window, the add-on list and the clock stay shown, the slot taken, the micro button lit |
| park (under a hidden parent) | Unseen, but the slot stays taken (merchant, trainer, gossip, add-on list); OnShow does not run | Not run (the method is armed out of combat only, and no in-combat opening was tried under it) |
| unregister (the frame's events) | Quest giver and gossip NPC: no window, no slot | Not needed: set once, out of combat |
| register (merchant to our frame) | A vendor's gossip closes and our frame opens, no slot. Selling by right-click works, and still works after Esc closed our frame: the game's merchant interaction stays open until we end it | — |
| binding (override of the character key) | Our frame toggles; the micro button stays unlit. Only the key was redirected: the micro button and other entry points were not tried | Our frame toggles |

No HaploBox ADDON_ACTION_BLOCKED or ADDON_ACTION_FORBIDDEN was observed in any run, and Logs/taint.log was unchanged. A vendor that greets with gossip never reached its merchant window under hide and hidepanel, since the gossip window was closed first. Result per kind: D006.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
- 2026-12-12, 1, 01.1: TakeoverProbe.lua (/hb takeprobe <method>: none, hide, hidepanel, park, unregister, register, binding; off; report; clear), its tests, contract takeover-probe; every line also kept in the saved data (takeProbeLog) to read after a logout. Waits for the owner's run (01.2).
- 2026-12-12, 2, 01.1 and 01.2: the owner's three runs recorded (Probe result above, D006); the probe removed as planned (module, tests, TOC line, contract, the read globals and pins only it used, the IsVisible stub only its test used); `python tests/run.py` and the patch check green.
- 2026-12-12, 3, 01.3 (first part) and 01.5: OwnWindows.lua (part "ownwindows", off in code; owClock switch; HB.OwnWindows.Register and Toggle; plain-frame takeover from the game frame's OnShow, hooked at enable for a module loaded before login; one of the two windows shown at a time; placed again on a layout change; Game window button and Shift; Esc and saved place through HB.Unlock.Window) and OwnClock.lua (local and realm time, 24-hour, local time, stopwatch, alarm on, a firing alarm turned off, all through the game's TimeManager functions; alarm time and message shown, set in the game's window). Parity from Blizzard_TimeManager.lua: everything built except the alarm's hour, minute, AM/PM and message (no public setter; game window only, README). The minimap clock now opens through HB.OwnWindows.Toggle, which loads the game's module with its own loader (the old path called TimeManager_Toggle bare, which does nothing on a cold client). The clock's Window look spec retired (§6.29). tests/test_own_windows.lua (11 tests); `python tests/run.py` green, 1764/1764.
- 2026-12-12, 4, 01.3 (UI-panel takeover), 01.4 and 01.6: OwnWindows.lua gains takeover kinds ("plain", "panel"): a UI panel is closed from its OnShow with HideUIPanel out of combat and ours shown (a game opening never closes ours); in combat, or when the panel stays shown, the game's stays and ours closes (def.handedOver); def.start runs once when a window is first on, def.redirected after a redirect. Widgets.lua UI.TreeList (virtual rows over UI.ScrollArea, folding headers, fold state in a caller's table). OwnAddons.lua, parity from Blizzard_AddOnList/AddonList.lua: character choice, search, tree (Category, Group, secure add-ons under Uncategorized, the game's sort), tri-state box, icon, title colour, status, Load, reload mark, right-click menu (with dependencies, group or category on or off, default), tooltip (version, notes, dependencies, blocked actions counted from ADDON_ACTION_BLOCKED, CPU and memory with the profiler on), Enable all, Disable all, load out-of-date, the CPU line, Okay or Reload UI, Cancel; the performance warning's alert mark. Nothing left "game window only". Pending changes are owned by one editor (D009): applied live and logged; Okay saves once, every other close resets; a redirect replays the log after the game's list reset it; a hand-over to the game's list cancels ours first. The AddonList Window look spec retired (§6.29), and the tick-box skin kind with it (its last user), with its test, contract lines and README text. A category action covers every add-on under it; the reload rule follows this character's state whatever characters are shown; HaploBox's own entry to a panel window goes through the game's opener. tests/test_own_addons.lua (15 tests, the game's pending and saved state and its list's OnHide modelled); `python tests/run.py` green, 1781/1781; check.py clean.
