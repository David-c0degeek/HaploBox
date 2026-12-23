> Study notes of 2026-12-23, read from source at DaylightUI 3.0.4 (75b146e8) and HaploBox df8bada. Nothing here was run or checked in the game; lines marked UNVERIFIED were inferred. Techniques are described in our own words; DaylightUI is all rights reserved and none of its code, art or layouts is reproduced.

# Positioning and window mechanics: DaylightUI 3.0.4 vs HaploBox

Read-only study, 2026-12-23. THEIRS = D:/repos/DaylightUI (all rights reserved: nothing below is copied; techniques are described in my own words, citations are file:line and identifiers only). OURS = the HaploBox tree. Client contracts checked in D:/repos/HaploBox-refs/clones/wow-ui-source-forever where stated. Anything not checked in code is marked UNVERIFIED. Nothing was run; no game session.

Files read in full: Movers.lua 1-1500 and 2142-2429 (1500-2142 by outline), EditMode.lua, EditModeBase.lua, GameMovers.lua, Pixel.lua, Clashes.lua, GameMenu.lua, FadeUpgrade.lua, Windows/Frame.lua, Room.lua, Follow.lua, Swap.lua, Keys.lua, Side.lua, Feel.lua, Cast.lua, Taint.lua, CONTRIBUTING.md; Fade.lua by outline plus 26-110, 181-228, 350-530, 653-806; Windows/Parts.lua by outline only (content widgets, outside this area); Tour.lua only its mover lines. OURS: Unlock.lua, Interface.lua in full; Style.lua 100-165 and 360-389; Profiles.lua 180-300 and 396-530; UnitKit.lua 570-680; Widgets.lua and Skins.lua by outline plus the window parts.

## 1. Inventory: what THEIRS does

### Unlock mode and movers (Movers.lua, 2429 lines)
- One registry for every movable frame: Movers.Register(frame, key, label, default, opts) (Movers.lua:111). Options cover a proxy (a frame the game places), a follow frame, an own-scale callback, a default corner, a minimum handle size, an "active" test, a detach callback, a bottom-edge flag and a controller-hide flag (Movers.lua:88-110).
- Saved position = two numbers: the frame centre as an offset from the screen centre, in UIParent units (Movers.lua:1-3, 199-204, 683-711). Optionally also the offset of a chosen anchor point (at, ax, ay) so a growing frame grows away from a corner (Movers.lua:253-273, 689-694, 788-815).
- Defaults: a per-module anchor table or function, or a fixed table of centre offsets (Movers.lua:16-22, 294-322, 356-397).
- Handles: one overlay frame per mover, made lazily on first unlock (Movers.lua:1131-1235, 2229-2241). Drag moves the handle; the real frame is re-anchored under it every frame (Movers.lua:960-981, 1163-1202).
- Snap to grid (16 units, lines through the screen centre) (Movers.lua:11, 713-737) and a magnet to other frames' edges and centres, the screen centre and the play-area edges, range 8, Shift disables it (Movers.lua:817-916). Flush contact beats alignment on a tie, then the nearer frame wins (Movers.lua:821-846). Guide lines show the snap; the drop glides onto it (Movers.lua:918-957, 1002-1027).
- Grid drawing with a pooled texture list, relaid only when dirty (Movers.lua:1237-1296); other editors can hold the grid open (Movers.HoldGrid, 1298-1303).
- Per-frame editor window on a plain click: four nudge buttons, typed X/Y, anchor-point picker, group picker, lock switch, bring forward / send back, a list of handles hidden underneath, an Options button that jumps to the frame's settings page (Movers.lua:1307-1368, 1562-1841). Arrow keys nudge one physical pixel, Shift a grid step, hold to repeat (Movers.lua:756-769, 1476-1547, 1733-1752).
- Mouse wheel over a handle scales that one frame, 0.5-2 in 0.05 steps, on top of a master scale (Movers.lua:211-251, 491-502, 1203-1215).
- Groups: frames that move together by the same delta while keeping their own saved spots (Movers.lua:572-711). Locks: a frame that cannot be dragged, nudged or reset (Movers.lua:585-594, 1426-1430).
- Alt-click cycles through stacked handles (Movers.lua:1447-1474). Area checkboxes hide whole families of handles; saved account-wide (Movers.lua:2142-2275).
- Right-click resets one frame (position, scale, anchor); /dui reset resets all, plus a hook list for things placed outside the registry (Movers.lua:1029-1075).
- A top bar with Lock, snap toggles, Areas, Hide (folds to a tab), module buttons and a "finish setup" warning; draggable, spot saved account-wide (Movers.lua:1843-2140).
- Suspend: a frame attached to another keeps its saved spot but is not placed; its handle can pull it free (Movers.lua:182-197).
- Bottom room: a bar along the screen bottom reports its height; never-moved frames start above it and glide when it changes (Movers.lua:145-180).
- Controller lift: never-moved frames that overlap the game's controller bars start higher, transitively (Movers.lua:399-489).
- Play area for ultrawide screens: a centred 21:9 or 16:9 region; defaults count from its edges, drops are clamped into it, the outside is shaded while unlocked, with a one-time "bring frames in" question (Movers.lua:27-82, 719-729, 2277-2315, 2395-2422).
- Followers: frames with no handle that still take the master scale (Movers.FollowScale, 504-523).
- Slash commands unlock, lock, reset (Movers.lua:2424-2429). Tour.lua only opens and closes unlock mode for one tour step (Tour.lua:648-658).

### Edit Mode coexistence (EditMode.lua, EditModeBase.lua)
- Keeps one Edit Mode layout per addon profile, found by name (EditMode.lua:18-24, 74-113).
- Modules register "parts": a fill function that writes their systems into a layout table and an optional check that says whether the saved layout is stale (EditMode.Add, 26-32).
- Install (add layout in the slot the game itself would use, activate it), Replace, Rename, Delete, Export/import via the game's share-string converters (EditMode.lua:266-333, 370-480).
- New layouts start from a bundled share string, validated for plausibility, else from the Modern preset (EditMode.lua:207-243; EditModeBase.lua:8).
- Write-then-ask-for-reload (EditMode.Save, 603-614); AutoSave only when our layout is active, stale, and nothing was written this session (616-623); SaveAtExit writes at PLAYER_LOGOUT (625-635).
- WriteSetting: single Edit Mode settings (for example minimap options) written into the active saved layout with a 0.5 s debounce, no layout switch and no reload (EditMode.lua:505-580).
- Login logic: one-time checks on the first layouts event, never on later loading screens (EditMode.lua:145-153, 637-709).

### Game frames moved without Edit Mode (GameMovers.lua)
- Proxy handles for the game's pop-ups: loot rolls, alerts, top-centre widgets, capture bars, error text, ticket status, Battle.net toasts (GameMovers.lua:30-52).
- Edit Mode systems (loot window, loss-of-control alert, mirror timers) get a handle too, but their position is written into the Edit Mode layout when unlock mode ends and applied by a reload (GameMovers.lua:409-538).
- Scale reaches pop-up pieces that are not children of the container (GameMovers.lua:353-383).
- "Homes": another module can name a different default anchor for a game frame it covers (GameMovers.lua:56-67, 399-405).

### Scale and pixels (Pixel.lua)
- One physical pixel in a frame's units (Pixel.Unit, 47-54), n pixels (Px), snap to whole pixels with an epsilon (Snap, 69-80), DPI-aware icon size (Art, 60-67).
- The addon owns the UI scale: saved account-wide, re-applied whenever the client changes it (Pixel.lua:82-197).
- Repaint is skipped when neither pixel size nor scale changed (Pixel.lua:106-122).

### Fade engine (Fade.lua, 2476 lines; FadeUpgrade.lua)
- One engine for every fading area. Modes: never, out of combat, always (until mouseover), in combat, float (hidden until something changes). Per-area faded alpha, resting opacity, mouseover, show with target (optionally enemies only), delay (Fade.lua:1-25, 44, 193-217, 350-427).
- Fade groups (shared settings, come back together), hushes (campfire, flight path), open-world-only, a show-everything key, hold/peek while the options page is open, login intro ripple and outline reveal (Fade.lua:113-170, 258-281, 1118-1205, 1322-1650).
- Whole-frame fading through a frame buffer so overlapping layers do not show through (Fade.lua:429-592).
- FadeUpgrade.lua: eight numbered migration steps from older fade settings (FadeUpgrade.lua:31-173).

### Window kit (Windows/)
- Frame.lua: Win.New (shell, header, portrait, tabs, header icons, page host) (527-555), pages built once and filled on show (906-955), drag by header with saved top-centre spot (785-855), resize grip with per-page saved sizes (603-783), Ctrl+wheel scale (585-601), Escape through a stand-in (538-546), draggable tab order (368-490).
- Feel.lua: one OnUpdate driver for open/close/slide/size/stagger tweens, running only while something moves (38-105, 263-332).
- Room.lua: open windows never overlap; older ones slide aside and return (76-123).
- Follow.lua: replace a game window by parking it under a hidden or a tiny see-through holder and polling its shown state (1-29, 167-178, 403-459); Win.HideGame (187-192); Win.GameClose (216-257).
- Swap.lua: per-window choice between their window and the game's, with a link on the game's window and an icon on theirs (59-151).
- Keys.lua: per-window key handler that propagates everything it does not claim, off in combat (24-78).
- Cast.lua: one secure button floated over the hovered row of a non-secure window, hidden at combat start (101-200).
- Side.lua: a panel hung on a window's right edge that Room accounts for (21-77).
- Parts.lua: content widgets (stack, rows, tiles, virtual table, footer). Outside this area; outline only.

### Other
- GameMenu.lua: adds entries to the Escape menu via the shared template's AddButton, re-added on OnShow/OnEvent (GameMenu.lua:88-135).
- Clashes.lua: not frame collisions. It is a login dialog that lists other addons doing the same job as a module and disables the losers (Clashes.lua:1-10, 31-75, 168-205).
- Taint.lua: /dui taint lists game globals, frame fields and a few game tables whose last writer is this addon (Taint.lua:98-126).

## 2. How THEIRS does it

### Event flow
- Registration places the frame at once through Movers.Apply, which wraps all anchoring and scaling in DUI.AfterCombat with a per-key replace slot (Movers.lua:356-397; Core.lua:776-794). A later call with the same key replaces the queued one, so a burst of changes costs one placement after combat.
- A style change (scale, font, screen) fires one callback that re-applies every mover (Movers.lua:2384-2393).
- Unlock: handles are created or re-placed per key (Recheck), fade in with one tween; combat start force-ends any drag as a drop, then locks (Movers.lua:2335-2382).
- Game pop-ups: placed again on PLAYER_ENTERING_WORLD, EDIT_MODE_LAYOUTS_UPDATED, PLAYER_SPECIALIZATION_CHANGED, the frame's OnShow and Edit Mode's OnHide, coalesced to one next-frame pass (GameMovers.lua:385-397, 593-611; Core.lua:591-602).

### Secure frames and taint avoidance
- Never StartMoving a real frame. The handle is what the mouse moves; the frame follows by plain SetPoint (Movers.lua:960-981). This came from a shipped bug where the player frame vanished on drag (CHANGELOG.md:265, 425; tests/test_movers.lua:1394-1398).
- SetUserPlaced(false) after every drag so the client's layout cache never restores a position (Movers.lua:1195; Windows/Frame.lua:801).
- No SetPoint hook on game frames. A moved pop-up is simply put back after the game may have moved it, and skipped when it already stands there (GameMovers.lua:1-8, 261-276, 325).
- Managed-container frames are reparented to UIParent so the game's column layout skips them; the original parent and points are remembered for reset (GameMovers.lua:243-259, 297-304).
- Edit Mode systems are never moved by code. Their spot goes into the layout and a reload applies it (GameMovers.lua:409-415). Writes to a layout are treated as tainting Edit Mode until reload, so each write asks for one and at most one automatic write happens per session (EditMode.lua:7-10, 155-164, 498-499, 620-622).
- Never HideUIPanel/ShowUIPanel on a game window from addon code. Their finding: the panel manager's delegate records which window holds each screen slot under the caller's taint, and the next secure ShowUIPanel reads those fields first and runs tainted (Follow.lua:180-192; tests/test_panel_taint.lua:3-16). Client source is consistent with this: ShowUIPanel/HideUIPanel dispatch through FramePositionDelegate:SetAttribute (UIParentPanelManager.lua:871-936) and RepairUIPanelState exists at :156. Not reproduced in game by me.
- Never write UIPanelLayout attributes; instead resize the parked frame so the game's side-by-side layout leaves room (Follow.lua:71-98).
- Replacing a game window: reparent it under a hidden frame so all the game's own open/close code still runs; poll IsShown every frame because a hidden parent suppresses OnShow/OnHide (Follow.lua:1-5, 403-436). Windows that test IsVisible or end a session in OnHide go under a 0.001-scale, alpha-0 holder instead (Follow.lua:17-21, 40-50). Parked windows are handed back to the game at combat start (Follow.Unpark, 319-327).
- Closing the game's window behind theirs is done by floating a secure button over their X that clicks the game's own close button (Follow.lua:208-257).
- Escape: a hidden 1x1 named stand-in per window sits in UISpecialFrames; its OnHide calls the window's close. The real window is never in that list, so a protected window is never hidden by the game's loop (Motion.lua:357-383; Windows/Frame.lua:538-546).
- Game menu: use the shared template's AddButton, not the game menu's own, so the added button is not in the list the menu walks on close (GameMenu.lua:88-97; CHANGELOG.md:47).
- Rule in CONTRIBUTING.md:59-61: no hooksecurefunc on a game object's method; tests/test_guards.lua:248 enforces an allow-list.

### Secret values
- A single secret test, DUI.IsSecret (Core.lua:564), guards the code. Before a game frame's current place is compared with the wanted one, the read is tested; when the client hides it, the code treats the frame as unplaced and writes the place regardless (GameMovers.lua:261-276).
- Fade tracks its own alpha in Lua and never reads GetAlpha back (Fade.lua:9-11). Mouse-over on secure frames falls back to cursor-in-rect, and to "not over" if the edges are secret (Fade.lua:69-85). Target checks treat a secret answer as no (Fade.lua:219-228).
- Feel and Room refuse to animate from secret coordinates (Feel.lua:128-131; Room.lua:21).

### Combat lockdown
- Everything protected goes through DUI.AfterCombat(fn, key). Unlock refuses in combat and locks on PLAYER_REGEN_DISABLED (Movers.lua:2336-2338, 2369-2382).
- Win.Held: a protected window in combat cannot move or resize; Room lays the others around it and retries after combat (Windows/Frame.lua:571-578; Room.lua:83-102).
- Fade changes alpha only, so it works in combat; frame-buffer toggling waits for combat end (Fade.lua:5-6, 433-436, 504).
- Keys: propagation cannot change in combat, so the keyboard is switched off for the fight rather than swallowing keys (Keys.lua:41-54).

### Idle cost and throttling
- Fade: a 0.1 s ticker decides goals; a per-frame driver runs only while an area is moving (Fade.lua:32, 672-676, 804). Areas set to "never" return before any mouse or frame read (Fade.lua:356-359). Settings are cached per area and invalidated by a generation counter (Fade.lua:181-191). Resting faded areas are repainted once a second, not per tick (Fade.lua:737-742).
- Feel: the driver's OnUpdate is removed when the job list is empty (Feel.lua:79).
- Follow: an OnUpdate runs every frame for as long as any game window is followed, forever after the first registration (Follow.lua:438-441, 457). This is a standing per-frame cost by design.
- Grid textures are pooled (Movers.lua:1237-1247). Preset layouts are read from the manager's own table instead of deep-copied on every query (EditMode.lua:120-128).
- Pixel: scale and display events repaint only when pixel size or scale really changed (Pixel.lua:106-122, 154-159).
- tests/test_lag.lua counts per-frame work at idle and caps the fade ticker's cost.

### Settings, defaults, options
- Positions: per profile, positions[key] = {x, y[, at, ax, ay]} (Movers.lua:206-209). Per-frame scale, anchor, group, lock: tables under the General settings (Movers.lua:216-220, 262-266, 577-592). Hidden areas, unlock-bar spot, play area and UI scale: account-wide root (Movers.lua:42, 2181-2185; Pixel.lua:95-98).
- Invalid saved positions (non-finite, wrong shape) are ignored and the default is used (Movers.lua:199-204).
- Window spots: per profile db.spot as top-centre, pixel snapped (Windows/Frame.lua:821-855); sizes in db.sizes per page (717-783).
- Options are declared as rows in each module's Options.lua with defaults in Defaults.lua (CONTRIBUTING.md:80-87). Fade supplies a shared row builder, Fade.Items, so every area's fade card is identical (Fade.lua:1762-1856). Movers.OPTIONS maps a mover key to its settings page for the editor's Options button (Movers.lua:1311-1355).

## 3. OURS: the equivalent in HaploBox

- Unlock mode: Unlock.lua (808 lines). Elements register with HB.Unlock.Register(id, el) and own their saved format through el.place/reset/apply/keys (Unlock.lua:25-38). Most use the shared corner helper: HB.layout[posKey] = {left, top} in UIParent units, placed by PlaceWindow as TOPLEFT against the screen's BOTTOMLEFT (Unlock.lua:43-84). About 30 modules register this way (grep: ActionBars.lua:812, Auras.lua:738, Bags.lua:854/1103, Buffs.lua:184, CastBars.lua:171, DataBars.lua:235, Dispels.lua:611, Meters.lua:846, Minimap.lua:618, Party.lua:1751, UnitFrames.lua:633, and others).
- Movers are overlay buttons; the mover is what StartMoving acts on, and the element's place() then moves the real frame (Unlock.lua:477-516). So OURS already has the "never StartMoving the real frame" property in unlock mode. Outside unlock mode, DragBy does call StartMoving on the real frame (Unlock.lua:103-119) and does not call SetUserPlaced(false).
- Snap: grid 8 from the screen centre plus edge/centre snap to other movers within 8 units, one switch for both (Unlock.lua:15, 300-328). Guides while dragging (Unlock.lua:333-379). No Shift override, no glide.
- Nudge: arrow keys 1 unit, Shift 10, hold to repeat, faster after 2 s (Unlock.lua:415-424, 529-564). Units are UIParent units, not physical pixels.
- Undo: one step per action, Ctrl+Z, also for resize and Reset all (Unlock.lua:227-288, 603-622). THEIRS has none.
- Layouts: several named layouts (main, tank, healer, dps) editable from the banner, with a preview (Unlock.lua:20, 726-741; Profiles.lua:398-412, 515-521). THEIRS has one layout per profile.
- Screen-size change: every saved corner keeps its distance to the nearest of nine screen anchors and is translated when the screen size changes (Profiles.lua:415-443, 471-512).
- Resize grip in unlock mode for windows with a sizeKey (Unlock.lua:130-160, 426-459). No per-frame scale by wheel (box 07.4 was abandoned).
- Windows: HB.Unlock.Window gives border, title, close, saved corner, drag, Escape, unlock element (Unlock.lua:165-189). The real window name goes into UISpecialFrames (Unlock.lua:184; also Widgets.lua:155, 574; Options.lua:1149, 1364).
- Combat: unlock refuses in combat and closes at PLAYER_REGEN_DISABLED; a drop or resize released after combat started commits nothing (Unlock.lua:506, 453, 744-746, 799-807).
- Pixels: S.Pixel(frame), S.Thick(frame, n) with a 1440-line reference and an alpha fallback when one pixel is too thick, S.Unsnapped, and a re-pixel pass on scale/display events deferred out of combat (Style.lua:112-159, 370-389). No snap of saved positions to whole pixels.
- UI scale: not owned. OURS reacts to the client's scale (Profiles.lua:270-275, 500-512).
- Edit Mode: Interface.lua only activates an existing layout by name once per login, via C_EditMode.SetActiveLayout, out of combat (Interface.lua:45-59, 104-113). It never writes a layout.
- Game frames: OURS replaces the game's unit frames, cast bars and bars with its own and hides the originals by reparenting under a hidden frame, out of combat and never while Edit Mode is open (UnitKit.lua:574-680). Positions of our replacements are ordinary unlock elements, so no Edit Mode write and no reload is needed. Game pop-ups (loot rolls, alerts, error text) are not movable in OURS.
- World map: optional drag and saved spot, re-placed after the game's own placement by post-hooks (WorldMap.lua:81-147).
- Game windows: Skins.lua restyles them in place (K.Panel and friends, Skins.lua:363-405). OURS does not replace game windows, so it needs no Follow/Swap/Cast machinery.
- Fade: OURS has no fade engine. No out-of-combat, mouseover or target fade for bars or frames (grep for fade found only chat "never fade", map fade CVar, quest-pin distance fade and skin art fading).
- Window stacking: none. Windows use fixed strata (Unlock.lua:169); styling-list.md A9 already notes that windows open on different layers.
- Panel-manager calls from addon code exist in OURS: Minimap.lua:141 (HideUIPanel/ShowUIPanel on GameMenuFrame from a PostClick), Options.lua:1297 (HideUIPanel(SettingsPanel)), Quests.lua:315 (HideUIPanel(QuestFrame)). See section 5, idea 1.

## 4. Verdict table

| Feature | Verdict | Reason and evidence |
|---|---|---|
| Registering a movable frame | Equal, different trade | THEIRS centralises format and placement (Movers.lua:111, 356); OURS lets each element own its format, with one shared corner helper (Unlock.lua:33, 66). OURS is smaller and enough for one addon. |
| Saved position format | Theirs better for scale changes, ours better for screen-size changes | Centre offsets survive a UI-scale change without code (Movers.lua:1-3). OURS needs moveCorners but handles a different window size and keeps edge-hugging frames at their edge (Profiles.lua:415-443). OURS serves multibox windows of different sizes; keep ours. |
| Anchor point that stays put | Missing in ours | Movers.lua:253-273, 788-815. OURS fixes TOPLEFT (Unlock.lua:52). Only matters for frames that grow up or left. |
| Drag mechanics in unlock mode | Equal | Both move an overlay, not the frame (Movers.lua:960-981; Unlock.lua:492-516). |
| Drag outside unlock mode | Theirs better | THEIRS clears user-placed after StartMoving (Windows/Frame.lua:801); OURS DragBy does not (Unlock.lua:103-119). |
| Grid snap | Equal | 16 vs 8 units, both from centre (Movers.lua:713-717; Unlock.lua:327). |
| Frame magnet | Theirs slightly better | Flush-beats-aligned tie-break, Shift to skip, glide to the line, separate switch (Movers.lua:821-861, 1002-1027). OURS: nearest wins, one switch (Unlock.lua:300-328). |
| Pixel-exact positions | Theirs better | Positions snapped to physical pixels on save; nudge is one physical pixel (Movers.lua:686-687, 756-768; CHANGELOG.md:2070). OURS saves raw UI units. |
| Undo | Missing in theirs | Unlock.lua:227-288, 603-622. |
| Several layouts, previewed and edited in place | Missing in theirs | Unlock.lua:726-741; Profiles.lua:398-412. |
| Per-frame editor (typed X/Y, lock, group, layer) | Missing in ours, heavier than we need | Movers.lua:1562-1841, about 700 lines with the bar. Owner abandoned look options (07, D005). |
| Per-frame scale by wheel | Missing in ours | Movers.lua:211-251. Box 07.4 abandoned; do not build. |
| Hiding handle families / reaching stacked handles | Missing in ours | Movers.lua:1447-1474, 2142-2275. OURS has about 40 movers; could matter, no report yet. |
| Combat handling of unlock | Equal | Movers.lua:2369-2382; Unlock.lua:799-807. OURS additionally discards a release that lands after combat started (Unlock.lua:506). THEIRS saves it as a drop. |
| Invalid saved data | Equal | Movers.Valid (Movers.lua:199-204); OURS validates on import (Profiles.lua:281-290). |
| UI scale ownership | Missing in ours, not needed | Pixel.lua:82-197 exists because centre offsets shift when the client changes scale. OURS refits corners instead. |
| Pixel-perfect borders | Ours better | S.Thick keeps line weight across resolutions and thins by alpha (Style.lua:149-159); THEIRS has unit/px/snap only (Pixel.lua:47-80). THEIRS has the holder-scale guard OURS lacks (Pixel.lua:23-45); OURS has a 0.001-scale holder too (Bags.lua:1153), so the same border bug is possible. UNVERIFIED whether any bordered frame lives under it. |
| Edit Mode: own layout written by the addon | Missing in ours, by design | EditMode.lua is 709 lines of reload prompts and session guards because they leave the game's bars in place. OURS replaces those frames, so none of it is needed. |
| Edit Mode: activating a layout | Ours simpler; one of their guards is worth copying | OURS acts on the first layouts event only (Interface.lua:108-113). THEIRS learnt the active layout can read wrong on loading screens (EditMode.lua:145-153, 689-701); OURS's first-event-only rule already avoids that. |
| Moving the game's pop-ups | Missing in ours | GameMovers.lua:30-52, 278-329. |
| Closing game windows from addon code | Theirs better | Win.HideGame (Follow.lua:180-192) vs three HideUIPanel/ShowUIPanel calls in OURS (Minimap.lua:141, Options.lua:1297, Quests.lua:315). |
| Replacing game windows | Missing in ours, by design | Follow/Swap/Cast are about 800 lines and a per-frame poll. OURS skins in place. |
| Escape closes windows | Theirs more robust | Stand-in frame (Motion.lua:357-383) keeps the real, possibly protected window out of the game's hide loop (UIParentPanelManager.lua:1106-1116). OURS inserts the real window (Unlock.lua:184). |
| Windows never overlap | Missing in ours | Room.lua:76-123. |
| Window open/close animation | Missing in ours, not wanted | Feel.lua. Owner preference is simple. |
| Fade rules (combat, mouseover, target) | Missing in ours | Fade.lua. Large; see idea 6. |
| Idle cost of positioning | Ours better | OURS has no per-frame work when locked. THEIRS polls every frame in Follow (Follow.lua:438-441) and ticks Fade 10 times a second. |
| Taint self-check | Theirs has a tool; ours has a static check | /dui taint (Taint.lua:98-126) finds taint at run time. OURS pins touch points statically (docs/code-rules.md:185-227) and has no run-time scan. |
| Tests for this area | Theirs broader, ours adequate | THEIRS 80+37+12+23+12 tests for movers, game movers, play area, pixel, panel taint. OURS 26 in test_unlock.lua plus test_layouts.lua 15. |

## 5. Ideas worth adopting, ranked by value against effort

1. **Stop calling the panel manager on game windows from addon code.** Behaviour: close a game window with a plain Hide (refuse when it is protected and in combat), and do not open one with ShowUIPanel from an insecure handler. Lands in Minimap.lua:141, Options.lua:1297, Quests.lua:315; one small helper in UnitKit.lua next to the other game-frame helpers. Removes no code; changes three lines and adds about six. Value: this is the same class of fault as Roundoff 01.4 (bags opened from addon code leaving taint for the bank). Effort: small. Caveat: the Minimap game-menu button needs a different route to open the menu (a secure click or the game's own micro button), since a plain Show skips the panel layout; check GameMenuFrame's panel attributes first. UNVERIFIED in game.
2. **A run-time taint scan command.** Behaviour: walk globals and named game frames with issecurevariable and list the ones whose last writer is HaploBox, reading keys only. Lands in Errors.lua as a slash command (about 60 lines). Value: turns "blocked action in a dungeon" (06.4, 01.5) from waiting for a report into a check the owner can run after a session. Effort: small. Keep it a debug command; remove with the other probes when 01 closes if unused.
3. **Clear user-placed after a drag outside unlock mode.** One line in endDrag (Unlock.lua:88-98) and the hide path (113-118). Prevents the client's layout cache from fighting our saved corner. Effort: trivial. UNVERIFIED that OURS has shown the symptom.
4. **Snap saved corners to whole physical pixels.** Behaviour: round left/top to a pixel multiple before saving, using S.Pixel(UIParent). Lands in Unlock.lua commit (383-386) or CornerElement.place (71). About five lines. Value: two frames given the same X really line up, and one-pixel borders of adjacent frames meet (their fix at CHANGELOG.md:2070). Relevant to 08 (styling pass) and to "an edge looks thicker on one side" (styling-list.md:75).
5. **Shift while dragging skips the snap.** Two lines in snapped() (Unlock.lua:300-301). Cheap comfort; only if the owner asks.
6. **A minimal fade rule, only if the owner asks for one.** Their useful core is small: track our own alpha (never read GetAlpha), decide on a 0.1 s ticker, animate with an OnUpdate that exists only while something moves, alpha only so it is combat-safe, and treat secret mouse-over answers as "not over". That core is about 150 lines. Their full engine (groups, hushes, float, intro reveal, frame buffers, migration) is 2600 lines and is far heavier than we need; the frame-buffer part is tied to their unresolved vanishing-nameplate report (section 7). Would land in a new small file and UnitKit.lua. Not in the Roundoff plan; do not start it.
7. **Escape stand-in for protected windows only.** If a HaploBox window that holds secure buttons (bags, loadout) ever fails to close on Escape in combat, the fix is a hidden named 1x1 frame in UISpecialFrames whose OnHide closes the window. About 15 lines in Unlock.Window (Unlock.lua:184). Do not build before a report: for unprotected windows ours is simpler and works.
8. **Moving game pop-ups (loot rolls, alerts, error text).** Technique: a proxy unlock element that only records a spot, and a next-frame "put it back if it is not already there" on the frame's OnShow and on world entry, no SetPoint hook, reparent a managed frame to UIParent first. About 120 lines for three frames in a new small module. Only if the owner wants those moved.
9. **Holder-scale guard for pixel size.** If any bordered frame is ever parented under the 0.001-scale holder in Bags.lua:1153, S.Pixel would return a border hundreds of pixels thick once the frame returns. Guard: when effective scale is below 0.05, divide out the holder's scale. Four lines in Style.lua:117-128. Only if that holder gets bordered children.

Say plainly: their mover editor, groups, locks, play area, controller lift, Room, Feel, Follow, Swap, Cast and the Edit Mode writer are all heavier than HaploBox needs. Adopting any of them would add code, not remove it. None of the ideas above removes code; ideas 1, 3 and 4 are the only ones worth doing now.

## 6. What HaploBox does better or has that they lack (keep)

- Undo in unlock mode, including resize and Reset all (Unlock.lua:227-288).
- Several layouts per role and view, switchable and editable from the unlock banner (Unlock.lua:726-741).
- Corners that keep their distance to the nearest screen anchor across window sizes (Profiles.lua:415-443). THEIRS only handles a narrower play area.
- No reload, ever, to move anything: OURS owns the frames it moves, so there is no Edit Mode writer, no reload prompt and no once-per-session write guard.
- Zero idle cost when locked: no ticker, no poll.
- A release after combat started commits nothing (Unlock.lua:506, 453); THEIRS saves the interrupted drag as a drop (Movers.lua:2372-2378).
- Edit Mode awareness when hiding game frames: wait for combat end and Edit Mode exit (UnitKit.lua:639-671).
- Border thickness that scales with resolution and thins by alpha (Style.lua:149-159).
- Static touch-point pinning against the client source on patch day (docs/code-rules.md:185-227). THEIRS relies on a hook allow-list test and a run-time scan.
- Docking of meter windows as units with Unlink (Meters.lua:300-400, 732-734). THEIRS has groups but no docking.

## 7. Their known problems in this area (do not inherit)

- Handing a real frame to StartMoving made the player frame vanish until reload; fixed twice (CHANGELOG.md:265, 425; Movers.lua:960-964).
- Frame-buffer fading (SetIsFrameBuffer with flattened layers) was pulled as a test fix for vanishing nameplates, then restored; the cause is still listed as unknown (CHANGELOG.md:1367, 1137; CONTRIBUTING.md:99-117). A buffered frame also keeps its own opacity when UIParent fades, and can vanish while dragged (Fade.lua:440-442, 469-470). Avoid frame buffers.
- An Edit Mode write loop that froze a player's game when a part never agreed with what the game stored; hence one write per session (EditMode.lua:155-160).
- Reload prompts on every dungeon, boat or zeppelin because the active layout reads wrong during loading screens (CHANGELOG.md:1454; EditMode.lua:145-153).
- Login switching a player's own layout back to theirs (CHANGELOG.md:1661); controller UI swapping the layout (CHANGELOG.md:1117); a full layout list blocking setup at every login (CHANGELOG.md:860).
- Frames sliding off the bottom when the client changed UI scale, which forced them to own the scale (CHANGELOG.md:1655; Pixel.lua:82-87). A consequence of centre-offset positions.
- Scale and display events firing with no real change caused a quarter-second repaint hitch (Pixel.lua:106-109; CHANGELOG.md:1307).
- HideUIPanel from addon code tainted the panel manager: world map and profession window blocked afterwards (CHANGELOG.md:342, 1281; Follow.lua:180-186). Writing UIPanelLayout attributes did the same (Follow.lua:71-78).
- Showing a parked game window from addon code ran its OnShow tainted and broke Guild Control for the session (Follow.lua:270-274).
- Game menu AddButton from addon code tainted the menu's close path with the controller UI on (GameMenu.lua:88-92; CHANGELOG.md:47).
- A SetPoint hook on loot-roll frames broke the game's protected layout call ("attempt to call a nil value") (GameMovers.lua:4-7).
- Hiding a secure button inside its own OnDragStop stopped the client drawing WorldFrame children (nameplates, bubbles) (Cast.lua:130-134; CHANGELOG.md:1010).
- Alpha animation groups on an ancestor left 3D models transparent; Translation animations move in whole pixels (Feel.lua:5-7). They step everything by hand instead.
- Borders laid out under the tiny-scale holder came back hundreds of pixels thick (Pixel.lua:23-27); fit-to-text buttons and tabs came back screen-wide (Follow.lua:114-121).
- The minimap must never be hidden to fade it: it came back blank (Fade.lua:1212-1218).
- Two frames showing the same X sat pixels apart until positions were pixel-snapped (CHANGELOG.md:2070).
- FadeUpgrade.lua carries eight migration steps for released settings. OURS has no released settings and keeps no migrations (owner rule).

## 8. Their tests for this area

Runner: tests/run.lua on LuaJIT against tests/stub.lua (a fake client) plus fetched game UI source; CI on pull requests only (.github/workflows/test.yml).

| File | Tests | What it checks |
|---|---|---|
| tests/test_movers.lua (1452 lines) | 80 | Default and saved placement, grid snap, magnet maths, editor nudge and typed X/Y, hold-to-repeat, proxies and follow frames, groups, locks, stacked-handle cycling, controller lift, the vanished-player-frame regression (1394-1398). |
| tests/test_gamemovers.lua (734) | 37 | Pop-ups held at the moved spot, no write when already there, toast container sizing, loot window via Edit Mode layout, scale reaching non-child pieces, controller roll window. |
| tests/test_playarea.lua (294) | 12 | Play-area widths on a 32:9 screen, defaults from its edges, clamped moves. |
| tests/test_pixel.lua (237) | 23 | Pixel unit and snap, UI-scale ownership, no repaint when nothing changed (213-216). |
| tests/test_panel_taint.lua (413) | 12 | No code path reaches ShowUIPanel/HideUIPanel on a game window; closing with their X still closes the game's window; a source scan for the remaining windows (381-385). |
| tests/test_gamemenu.lua (249) | 8 | Menu entries, label fit, the controller-taint regression (182-190). |
| tests/test_fade.lua (2271) | 97 | Modes, groups, hushes, whole-frame ownership, intro. Not read in detail. |
| tests/test_feel.lua (173) | 10 | Driver starts and stops, open/close/size. Not read in detail. |
| tests/test_windows.lua (1868) | 67 | Pages, Follow park/lend/unpark, aside holder, Room sliding, casters, Escape stand-in in combat (1229), keys in combat (784-807). |
| tests/test_guards.lua | 12 | Static rules: hook allow-list (248), no SetScript on game globals (266), followers leave Escape to the game window (507). |
| tests/test_lag.lua | 8 | No new per-frame work at idle; fade ticker budget (98-214). |
| tests/test_clashes.lua | 12 | Addon-conflict dialog. |
| tests/test_tour.lua | 17 | Tour steps; the unlock step among them. |
| EditMode.lua | no file of its own | Exercised from test_installer, test_profiles, test_actionbars and others (grep for "EditMode\."). Coverage depth UNVERIFIED. |

OURS for comparison: tests/test_unlock.lua 26 tests (combat refusal and cancel, snap, nudge, hold, guides, undo, resize, layout switch waiting), tests/test_layouts.lua 15, tests/test_style.lua 13, tests/test_widgets.lua 15, tests/test_skins.lua 35, tests/test_interface.lua 14.

## 9. Open Roundoff boxes this area touches

| Box | What | Could their approach close it? |
|---|---|---|
| 06.4 (owner) dungeon with every part on, no blocked action | Taint from our code | Idea 1 removes three known panel-manager calls of the kind that produced their blocked world map; idea 2 gives a check to run after the dungeon. Lowers the risk; the box itself stays an owner check. |
| 01.5 / 01.6 bag right-click after a bank visit; remove the probe | Same taint class as 01.4 | Idea 2 (taint scan) would show whether BankPanel fields carry our mark without waiting days. Their Win.HideGame rule confirms the direction 01.4 took. |
| 01.13 (owner) Buy slot, no blocked action | Secure click routing | Their pattern of a secure button that clicks the game's own button (Follow.lua:216-257) matches what 01.12 already did with the game's template. Nothing to add. |
| 01.1 / 01.2 popup button missing its left edge | Pixel edges | Possibly related: their finding that separately pixel-snapped textures on a half-pixel can lose one side (Parts.lua:1098-1102 comment), and their position snap (idea 4). OURS has S.Unsnapped (Style.lua:143-147). Whether the popup edge uses it is UNVERIFIED; worth checking in Skins/Popups.lua when 01.1 is answered. |
| 01.9 (owner) borders right after a Desk swap in combat | Re-pixel in combat | OURS already defers (Style.lua:374-386). Their no-op filter on scale events (Pixel.lua:106-122) is an optimisation only; no fix to take. |
| 01.10 / 01.11 cost in a busy city | Idle cost | Nothing from this area: OURS has no positioning work at idle. Their generation-counter cache for settings read on a ticker (Fade.lua:181-191) is a pattern to remember if 01.10 points at a ticker. |
| 05.7 (owner) small enemy window sized in unlock mode | Resize grip | Already built in OURS (Unlock.lua:130-160). Their per-page sizes add nothing. |
| 06.5 (owner) unlock with the decurse bar off; meter places after reload | Unlock preview, saved places | OURS's preview() covers it (Unlock.lua:75-80). Their "active" test hides handles of unused frames instead, the opposite choice. No change. |
| 06.6 (owner) copy chat window above settings, drag, unlock, place after reload | Window strata and drag | Idea 3 (clear user-placed) guards "keeps its place after reload" for dragged windows. Their Room would address overlap but is too heavy; styling-list A9 covers layers. |
| 06.1 (owner) skinned windows in and out of combat | Skins | Their Follow/Swap replace windows instead of skinning; not applicable. Their note that a window loading in combat must be handled after combat matches Skins.lua:392-395. |
| 08.2-08.4 styling pass | Shared style | Idea 4 (pixel-snapped corners) belongs in 08.3 "shared style first" if the owner marks uneven edges. styling-list.md A9 (layers) could use their one-strata-above rule for overlays (Swap.lua:26-37) if needed. |
| 07.4 wheel scaling (abandoned, D005) | Per-frame scale | Their implementation exists (Movers.lua:211-251) but the box is abandoned. Do not build. |

No open box asks for a fade engine, a mover editor, a play area, Edit Mode writing or game-window replacement.
