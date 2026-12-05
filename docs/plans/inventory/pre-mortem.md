# Pre-mortem records (Inventory plan)

## Subject 06: removing Desk's WoWWindowKit migration layer (box 06.4, 2026-12-04)

Failed future: after the removal, Desk either refuses to start on the owner's existing settings.json, or a crash leaves Windows' active window tracking on and the next start no longer repairs it, because the tracking record code that lived beside the legacy code went with it.

Evidence read: LegacyApp.cs, LegacyChooser.cs, Program.Main, TrayApp constructor, WindowTracking.cs, AppSettings.Load/JsonOptions, SelfTest groups legacy and tracking-marker, the owner's install folder and D:/repos/WoWWindowKit/dist.

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | Desk stops starting for the owner: settings.json still holds MigratedFrom, LegacyMarker and LegacyMarkerStamp after the properties are deleted. | Removing the properties makes those JSON keys unknown; a stricter reader would throw at startup. | [evidence: AppSettings.JsonOptions has no UnmappedMemberHandling, so System.Text.Json skips unknown keys] [evidence: the owner's settings.json has MigratedFrom set] | Before merge, only if a test loads a file with those keys | The settings fixture (it holds the three keys) must still load after the removal; the fixtures check compares every kept value and lists the three removed keys as the only difference; Save writes them no more. | 06.2; self-test group fixtures | Mitigated: the fixtures group checks the three keys are in the file, loads it, and compares every other key value for value and after a save (passes) |
| PM-2 | High | After a crash or kill, Windows' active window tracking stays on: the next start no longer reads Desk's own window-tracking.restore. | The record's file name constant (LegacyApp.MarkerName) and the TrayApp branch that chose between a blocked and a normal WindowTracking are inside the code being removed; deleting them whole loses the normal path or renames the file. | [evidence: TrayApp ownMarker = Path.Combine(BaseDirectory, LegacyApp.MarkerName); WindowTracking repairs from the marker in its constructor] [inference: a mechanical delete of LegacyApp breaks this] | Before merge: the tracking-marker self-test group, window-free | Move the name into WindowTracking first (same file name, window-tracking.restore), TrayApp always builds new WindowTracking(ownMarker); tracking-marker group passes unchanged before and after. | 06.2 first step; self-test group tracking-marker | Prevented: WindowTracking.MarkerName keeps the file name, TrayApp always builds new WindowTracking(ownMarker); tracking-marker group unchanged and passing |
| PM-3 | Medium | A fresh install starts with no settings, or asks a WoWWindowKit question, or exits. | The default-settings copy exists only inside LegacyApp.Begin's "start fresh" branch. | [evidence: Program.Main first-start block calls LegacyApp.Begin; Begin copies settings.default.json only for Choice.StartFresh] | Before production: smoke-test (packaged app starts with fresh settings) | A plain first-start step in Program copies settings.default.json and keeps the startup note about the 2560 x 1440 layouts; a new self-test check covers it (no settings.json -> the defaults, nothing asked); smoke-test still passes. | 06.2; new self-test check; smoke-test | Mitigated: AppSettings.CreateFromDefaults with settings-group checks (copies the defaults; bad or missing defaults throw and write nothing); smoke-test passes |

### Assumptions

- No old WoWWindowKit tracking record waits anywhere: D:/repos/WoWWindowKit/dist has no window-tracking.restore and the owner's settings say LegacyMarker null, so nothing is lost by dropping the apply/discard path. Checked 2026-12-04.
- WoWWindowKit no longer runs on this machine, so dropping the lease cannot let both apps fight over the windows. The owner removes the old app (manual step if it is still installed).
- Every WoW client title is "WoW n" or a class name, not "WOB n" (owner decision D004).

### Verdict

PROCEED WITH GUARDRAILS: the removal is sound; PM-1 to PM-3 travel with 06.2 as listed.

## Subject 09: splitting WindowManager (box 09.1, 2026-12-04)

Failed future: after the split, a swap hands focus straight back to the old main window, or a queued activation from before a cancelled swap still runs, because an order or a lock changed while the code moved between classes, and only the owner's live play shows it.

Evidence read: WindowManager.cs (all), implementation.md "Current architecture" (threads, lock table), SelfTest groups swaps, hover, live-tracking, activation, restart. On this desktop with Desk closed the full suite passes (296 checks), so it is the before-and-after guard.

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-4 | High | Hover focus gives focus back to the old main right after a swap. | StartSwap's order (pointer anchor under focusLock, published settling, tracking hold, activation request, moves, settling with targets) changes when it calls into the new hover and layout parts. | [evidence: the comments in StartSwap on why each hold comes first] [inference] | Before merge: swaps, hover and live-tracking groups | Keep the order call for call; side-by-side read in the review; full suite before and after. | 09.1 | Mitigated: StartSwap keeps its order call for call (anchor, settling, hold, activation, moves, settling with targets); the full suite, swaps, hover and live-tracking included, gives the same 296 checks before and after |
| PM-5 | Medium | Two objects guard the same state with different locks, or a lock-free read moves inside a lock. | Fields and their locks split across classes; LayoutSettling (reads rectangles, compare-exchange) confused with the lock-free settling check under trackingLock. | [evidence: implementation.md lock table] [inference] | Silent; review only | Each lock lives in one class with every field it guards; the trackingLock check uses only the lock-free Published read. | 09.1; implementation.md | Mitigated: trackingLock and focusLock live in HoverFocus with every field they guard; the check under trackingLock uses only Swaps.Published; implementation.md names the new owners |
| PM-6 | Medium | A test sets a seam that nothing reads any more. | Seams renamed or moved; a leftover field with the old name keeps compiling. | [inference] | Before merge: build | No forwarding or leftover members on the manager, so every old name fails to compile; the full suite runs. | 09.1 | Prevented: the manager keeps no member with an old name, so a stale test seam fails to compile |

### Verdict

PROCEED WITH GUARDRAILS.

## Subject 17: layout per window type (box 17.3, 2026-12-04)

Failed future: after a Desk swap the team frame jumps to a default place or keeps the big-window spot in a small window, or an Undo in unlock mode writes a position into the layout of another window type, and the owner's carefully placed frames are lost again.

Evidence read: Profiles.lua (ACCOUNT proxy, LAYOUT, Wanted, mainChanged), ProfileShare.lua (fractions, batch, popup, undo), Unlock.lua (raw/step.db undo), 26 HB.db layout reads across Party, Lead, Dispels, Meters, Auras.

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-7 | High | A frame still reads or writes its position in the profile, so it ignores the layout set or its moves are lost on the next swap. | One of the 26 call sites (or a test seam) keeps HB.db.<layout key>. | [evidence: git grep count 26] [inference] | Before merge: grep + tests | A repo-wide grep for HB.db.<layout key> must be empty outside Profiles' own checks; tests move a frame, swap window type, and swap back. | 17.3 | Prevented: every reader and writer moved to HB.layout; repo grep for HB.db.<layout key> outside tests is empty; tests swap the window and the frame follows its layout |
| PM-8 | High | Undo in unlock mode after switching the edited set writes into the other set. | Unlock's step holds HB.db identity and rawget(HB.db); the preview switch changes HB.layout under it. | [evidence: Unlock.lua begin/changed/raw] | Before merge: test | Steps hold the layout table they were taken on; undo writes into that table; a test switches sets between move and undo. | 17.3 | Prevented: Unlock steps hold the layout table; a step of another layout is dropped, never written; test switches the edited layout between a resize and Undo |
| PM-9 | Medium | The window type flips (Desk swap) without a profile change and the frames are not redrawn, or redraw runs in combat on secure frames. | Redraw today hangs on the profile switch only. | [evidence: Profiles use()/redraw] [inference] | Before merge: test | A layout-set change redraws through the same REDRAW path, deferred to combat end like a profile switch. | 17.3 | Mitigated: a layout change redraws through the profile switch's redraw path; in combat HB.layout changes and the frames move when combat ends (test); in unlock mode the layout being edited stays until it closes (test) |
| PM-10 | High | A layout made or received in one window lands wrong in another (different UIParent size or UI scale), e.g. a healer layout edited in the big window or accepted there. | Positions are stored in raw UIParent units of the window that wrote them; Party passes offsets straight to SetPoint; partyScale lives in the profile. | [evidence: HB.ScreenSize, Party applyPosition, ProfileShare toFractions] (Codex) | Before merge: test with unequal UIParent sizes | Each set records the UIParent size it was written in (screen = { w, h }) and holds partyScale itself; when a set is used under another size it is fitted once (fractions, team frame in its own scale) and re-stamped; sending carries fractions; tests: edit in a 1600x900 UI, use in a 640x360 UI, and accept in big then use in small. | 17.3 | Mitigated: sets are stamped with their UIParent size and fitted when used on another (window type change, preview, UI scale or display change); the team frame position is stored in UIParent units (applied in its own scale), so partyScale no longer enters fitting; sending carries fractions; undo compares fraction strings (tests: 1600x900 to 640x360, UI scale change, refit is not an edit) |

### Verdict

PROCEED WITH GUARDRAILS.

## Subject 11: bag and bank window (box 11.1, 2026-12-05)

Failed future: with the Bag window on, the owner cannot use a potion from it in combat, or a right-click at the bank does nothing, or an alt's offline slot uses the item in this character's bag, and the game's own bags are gone so there is no way back without switching the part off.

Evidence read: Forever Mainline ContainerFrame.lua (ContainerFrameItemButtonMixin, ContainerFrameItemButton_OnClick, UpdateItems, ToggleAllBags), Mainline BankFrameTemplates.lua (BankPanelItemButtonMixin), Camelot BankFrame.lua and BankFrame.xml (CamelotBankItemButtonTemplate); BagBrother uiOverrides.lua and containerItem.lua (ideas only).

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-11 | High | Using an item from the window is blocked or taints (in combat above all). | The bag number set as a plain field, or HaploBox calling an item action itself, makes the game see addon-touched arguments. | [evidence: ContainerFrameItemButtonMixin:SetBagID stores the bag as an attribute "to prevent bagID from tainting"] [evidence: research 00.5, SecretArguments AllowedWhenUntainted] | In production (owner, in combat) | Live bag slots are the game's template with SetBagID and SetID only; HaploBox never calls UseContainerItem or PickupContainerItem; buttons made out of combat. | 11.1, 11.2 | Pending |
| PM-12 | High | The game's bag or bank state and the window disagree: bags reopen invisibly, a deposit click does nothing. | Blizzard frames hidden with Hide, or the window tracking its own toggles instead of the game's. | [evidence: ContainerFrameItemButton_OnClick reads BankFrame:IsShown() and GetActiveBankType()] [evidence: ToggleAllBags decides from IsBagOpen] | Before merge (tests), then owner | Follow IsBagOpen after every bag function and frame show or hide; the window's close calls CloseAllBags or the bank close; BankFrame stays shown under a tiny frame; bank slots are the game's bank template (withdrawal is its own call). | 11.1 tests, 11.2 | Pending |
| PM-13 | Medium | HaploBox and Bagnon both take the bags over. | The part on by default while Bagnon is still installed. | [inference] | Before merge (test) | Off by default; off means no hooks and no reparenting (test); the owner switches it on after Bagnon is off. | 11.1, 11.2 | Pending |
| PM-14 | High | An offline slot acts on this character's item in the same bag and slot. | Reusing the live item template for offline data. | [inference] | Before merge (test) | Offline slots are plain buttons with no click; a test checks they are not the template and have no OnClick. | 11.1 tests | Pending |

### Verdict

PROCEED WITH GUARDRAILS.

## Subject 15: delete the cheapest item (box 15.1, 2026-12-05)

Failed future: the owner clicks Delete on the cheapest row and a different, valuable item is gone, because the bags changed between drawing the row and the click (loot arrived, a stack moved or merged, an item was used), and the click deleted whatever sat in that bag and slot.

Evidence read: Forever Blizzard_StaticPopup_Game GameDialogDefs.lua (DELETE_ITEM, DELETE_GOOD_ITEM call DeleteCursorItem after the game's own question), Classic EventImplementation.lua (DELETE_ITEM_CONFIRM shows those questions only for an item dropped on the world), Core.lua bagSpace, Loot.lua onUIError, Supplies.lua trade handling; the DeleteCheapestItem family notes (behaviour only).

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-15 | Critical | A different item than the row shows is deleted. | The click acts on the row's bag and slot without checking that the slot still holds the same item and count, or deletes whatever the cursor holds. | [evidence: DeleteCursorItem deletes the cursor item with no question of its own; the game's questions come only from DELETE_ITEM_CONFIRM for a world drop] [inference: BAG_UPDATE can land between redraw and click] | Silent (the item is gone) | At the click: the cursor is empty; the slot still holds the row's item id, count and link and is not locked; the item passes every filter again; after the pick-up the cursor holds an item with the row's id; else nothing is deleted, the cursor is cleared and the window redraws. Tests for each changed case. | 15.1 tests | Mitigated: deleteRow checks cursor, slot (id, count, link, lock, filters), the cursor after the pick-up and after the delete; tests for other count, other item, locked, busy cursor, other item on the cursor |
| PM-16 | High | An item that must never be offered is listed and deleted (the Hearthstone, a quest item, a soulbound item, an item above Uncommon, an equipment set item). | A filter that reads an unknown or secret value as allowed. | [inference] | Before merge (tests) | Filters fail closed: an unreadable quality, binding, quest flag or set flag leaves the item out; the same filter runs at list time and at the click. | 15.1 tests | Prevented: listable() fails closed on unreadable quality, binding, lock, quest info, set flag or a missing API; tests for each |
| PM-17 | High | An item is deleted without a click on Delete, or the cursor keeps the item after a refused delete and a later action drops or deletes it. | A delete path reachable from an event (loot, trade, bag update), or a check after the pick-up that returns without clearing the cursor. | [inference] | Before merge (tests) | DeleteCursorItem is called from one place, the Delete button's click; events only show, hide or redraw (test: loot and trade events never delete); every refusal after the pick-up calls ClearCursor (test). | 15.1 tests | Prevented: one caller (the row's Delete OnClick); loot and trade tests count zero deletes; a refused or erroring DeleteCursorItem clears the cursor and never reports a delete |

### Verdict

PROCEED WITH GUARDRAILS.
