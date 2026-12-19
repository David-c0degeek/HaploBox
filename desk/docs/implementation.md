# Implementation

## Current architecture

This file is the current state. Update it when the architecture changes. The dated
decision log, the pre-mortem and the verification notes are in [history.md](history.md),
newest first; some of its entries were later reversed, and this file wins over them.

Parts: `WindowManager` owns the accounts, discovery, layout and rollback, drift
observation, own slots and assignment, and the published `InputState`. Three
parts it holds own their state: `SwapScheduler` (`manager.Swaps`: queued and
active swaps, the published settling state), `HoverFocus` (`manager.Hover`: the
Windows tracking gate, hover decisions and activation) and `ClientRestart`
(`manager.Restart`: the restart reservation). They reach each other only through
the manager.

Threads:

- **UI thread** (`TrayApp`, forms, `WindowManager` mutation). Owns `Accounts`,
  settings, the forgotten set, the process cache, drift observation, the swap
  scheduler (25 ms timer, `Swaps.Process`) and the 1 s discovery timer. All
  placement and style writes happen here.
- **Hook thread** (`HookThread`). Both low-level hooks. Callbacks never do file
  I/O and never wait for a game. The keyboard callback reads the published
  `InputState` snapshot and posts swaps and toggles to the UI thread. The mouse
  callback calls `Hover.PointerMoved` (the synchronous Windows tracking
  gate, which must act before Windows handles the move) and wakes the focus worker.
- **Focus worker** (`FocusWorker`). Hover decisions (`Hover.MouseTick`) and every
  production window activation. UI-thread activations (keyboard swap, Make main,
  showing controls or Settings) are queued to it in a single latest-wins slot
  and revalidated when they run (`Hover.ActivateQueued`: not paused, not editing, still
  managed, and no swap cancelled since: every cancellation goes through `Swaps.Cancel`,
  which calls `Hover.DropQueued`). A game that blocks activation for seconds delays only later
  activations and hover decisions, never input delivery or the UI thread.

Locks and what they guard:

| Lock | Holders | Guards | Rule |
| --- | --- | --- | --- |
| `HoverFocus.trackingLock` | hook thread (`PointerMoved`), UI thread (`Hold`, from a starting swap) | `trackingOn`, `trackingHeldAt` | Held only for those fields plus one SystemParametersInfo call. Window and rectangle reads (`Swaps.LayoutSettling`) happen before it; inside, a published swap is detected by the lock-free `Swaps.Published` (`settling != null`). |
| `HoverFocus.focusLock` | focus worker (`MouseTick`), UI thread (`AnchorForSwap`, from a starting swap) | hover bookkeeping (`mouseAtSwap`, `lastHover`, `hoverSince`, `retryFocusAfter`) | No activation inside it. |
| `Native.activationGate` | focus worker (and test threads) | the attach / activate / detach sequence | The whole sequence stays serialized; detach is in `finally`. The UI thread never takes it. |
| `WindowTracking.gate` | hook thread (`Set`), UI / exit paths (`Dispose`) | `on`, `dirty`, `failed` | System calls only; no file I/O on the hook thread. |
| `Program.logGate` | UI and focus threads | `app.log` writes and rotation | Never taken from a hook callback. |

Publication: the UI thread republishes the immutable `InputState` after every
change to accounts, settings, pause or editing. Off-UI code reads that snapshot
and a few volatile fields (`SwapScheduler.settling` and `swapWaiting`, `HoverFocus.trackingOn`
and `focusRefused`) and never touches UI-owned collections.

Windows tracking recovery: `WindowTracking` reads and records the original
values in `window-tracking.restore` on the UI thread at startup, before any hook
can enable tracking. If the read, the marker write, or the repair of a marker
left by an earlier run fails, tracking stays unavailable for the run and the app
activates hovered windows itself. Every SystemParametersInfo result is checked.
A failure on the hook thread rolls back to the originals, stops further changes,
and is reported to the UI thread for logging. The marker is deleted only once
the originals are known to be in place; otherwise it stays for the next start.

Single instance: a `Local\` mutex (`Program.InstanceMutexName`) and a hidden
window (`Program.ControlWindowName`). Later launches send `WM_COPYDATA` with a
`ControlCommand` and an optional profile name; the running instance switches to
any existing profile and warns about unknown names.

Client restart: one UI-owned reservation (`ClientRestart`, `manager.Restart`) holds the old
client's process handle, blocks conflicting layout and assignment actions, and is
serviced by `Rescan` on the 1 s discovery timer. Only the restarted client's window
is written to (WM_CLOSE, then `PlaceAccount` for its replacement).

Desk has its own single-instance names (`Local\HaploBoxDesk.D35C0B0E`, `HaploBoxDesk.Control.D35C0B0E`). First start without settings.json copies settings.default.json (`AppSettings.CreateFromDefaults`); nothing is written when the defaults do not load. The move from WoWWindowKit (1.0.12: a lease on the old mutex, carry-over of the old settings and its tracking record) was removed on 2026-12-04, once no old install was left.

Shutdown order (`TrayApp.ExitThreadCore`): stop the swap timer, remove the hooks,
stop the focus worker, restore Windows tracking, close the editor and controls,
stop discovery, restore every managed window, then dispose the tray, timers and
the IPC window.

## The HaploBox team

`TeamSource` reads `HaploBoxTeam` from every account's `SavedVariables\HaploBox.lua`
through `SavedVariablesReader`, a data-only reader for what WoW writes (strings,
numbers, booleans, nil, tables; at most 2 MB, read with a bounded buffer; depth 32;
200,000 values). It never evaluates Lua. The tray's 1-second timer refreshes it every
fifth tick (the WoW folder is taken from any running client, assigned or not, since
Settings can be open before the first assignment); a file is parsed again only when its length or write time changes, and a
failed read is retried on the next refresh instead of being cached.

Accounts can hold different snapshots. `TeamView.Verified` is the only team anything
may act on: it needs every known account read now and agreeing (same leader and
order, no toon with two roles; a role one account lacks is unknown, not a conflict,
and the agreed team takes the known roles), or the owner's `TeamAccount` read now.
Each account is checked against everything the accounts before it said, so two older
accounts that give one toon different roles disagree even when the newest has none. A
team without a leader or members is an error, a file that once held a team and loses it
is a problem, and a failed pass over the folder leaves no verified team.
Newer-saved is never treated as more correct. A missing or unreadable file keeps its
last good team for display only. Log lines name the account folder and a reason, never
paths or contents. Which toon plays on a Desk account is the owner's `AccountToons`
map; a window cannot prove its WTF account, so nothing guesses it, and the map is
shown only.

## Windows by role

`WindowManager.SlotFor(account, main)` works from each account's own slot (`Homes`):
the main account takes slot 1, the account that owns slot 1 takes the main account's
own slot, and everyone else stays in its own slot. With no `Homes` (account n owns slot
n) this is exactly the earlier formula, so swaps behave as before; the owner confirmed
that behavior (after F2 then F3, account 2 is back in slot 2 and account 1 is in slot 3).
`RolePlan.Compute` turns a verified team, the owner's `AccountToons`, the layout's slot
count and `HealerSlot` into `Homes` (leader: slot 1; first healer who is not the leader:
`HealerSlot`; others in account order, F2, F3, …), or a reason. A reason moves nothing: `Homes` stay
as last applied and the controls status says why. A new plan is applied only through
`SetHomes` while `Idle` (no swap queued, active or settling; not paused, editing or
restarting), checked from the tray's 1-second timer; only `PlaceByRole` off returns to
account slots. Account hotkeys stay with account numbers. Profile switches and Settings
saves plan first (`RolePlan.For` throws before anything changes) and then set the
layout and `Homes` in one `ApplyLayout` (`SwitchProfile(name, homes)`, `ApplyHomes`);
a failed layout restores the previous `Homes` and profile, so a retry is not mistaken
for "already applied". `ApplyHomes` refuses while a swap is queued, moving or settling
(`Swaps.Settled`) whenever own slots are in use, and Settings saves go through
`ApplySettings`, which checks before replacing `Settings` (whose setter cancels swaps), so a profile switch, tray or launcher
command, or Settings save never starts a second set of moves on top of a swap; account
mode keeps its old behavior. `HealerSlot` is global (simpler than per layout): a layout with
fewer slots is refused by role. A toon without a known role is never inferred to heal.

## Primary API references

- https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setforegroundwindow
- https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-windowfrompoint
- https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-getancestor
- https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwindowpos
- https://learn.microsoft.com/en-us/dotnet/desktop/winforms/controls/notifyicon-component-overview-windows-forms
