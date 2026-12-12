# 04 - Character window: gear, inspect, socketing

## Goal
The character window's gear tab (gear slots, model, stats, titles, gear sets), the inspect window and item socketing. All three are built on two kits: a model viewer and an item slot button.

## Integration analysis
- **Item slot button:** Bags.lua has item buttons with taint rules for item use. The slot kit (04.2) is taken from them, not written again.
- **Model viewer:** HB.Kit.Portrait shows a 3D unit portrait. The model kit (04.1) is new, for a full ModelScene with rotate and zoom.
- **Gear use:** right-click on gear is `UseInventoryItem`, reached only through a secure button (type item). It sits on the secure layer from 03.1, or is left out by decision (PM-2).
- **Inspect:** `NotifyInspect` and `INSPECT_READY` are shared with other addons; ours answers only its own request.
- **Load on demand:** Blizzard_InspectUI and Blizzard_ItemSocketingUI load later, so their hooks are set on ADDON_LOADED.
- **Risks:** PM-2, PM-3 (item level overlays from other addons), PM-4.

## Boxes
- [x] **04.1** (agent) Model viewer kit: a ModelScene with the player (or a unit), rotate and zoom, reset; tests for setup and refusal.
- [ ] **04.2** (agent) Item slot kit from Bags' item buttons: icon, quality, count, cooldown, lock, broken tint, tooltip, modified click, cursor pick-up and drop.
- [ ] **04.3** (agent) Gear tab: 19 slots, the model, the stats list (from the game's own stat functions), titles, gear sets (create, edit with an icon picker, assign a spec, equip), the gear flyout. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **04.4** (agent) Inspect window: gear, model, spec, item level, the PvP and guild pages. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **04.5** (agent) Item socketing window: sockets, gems by cursor, apply, and the game's confirm popups. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **04.6** (product-owner) In game: the gear tab, inspect and socketing work as the game's did. Equip, swap, gear sets and titles work. Combat behaves as recorded. No taint (manual-actions.md 04.6).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
- 2026-12-12, 1, 04.1: HB.Kit.Model(parent) in UnitKit.lua. The player is drawn as Forever's Camelot character sheet draws it: a ModelScene from PanningModelSceneMixinTemplate set up by ModelSceneUtil.SetUpCharacterSheetScene (its camera, shapeshift forms), the arrows through AdjustCameraYaw and StopCameraYaw. Another unit is drawn as Forever's inspect window draws it: a PlayerModel with SetUnit (the character sheet's scene ID is local to ModelSceneUtil and its actor follows the player's race), turned by the arrows or a drag (SetFacing) and zoomed by the wheel (SetPortraitZoom); ModelWithControlsTemplate is mainline-only, so no template. Reset sets the view up again; UNIT_MODEL_CHANGED for the shown unit redraws it; a missing or refused unit shows nothing and answers false. CharacterModelSceneMixin is not used: it equips the cursor's item on a click or drop (drop-to-equip belongs to the gear tab, 04.3). Contract model-kit. Review round 1: hiding, resetting or switching ends a turn in progress (the scene's camera yaw, an arrow held, a drag), and a failed character sheet setup is a refusal like any other. tests/test_model_kit.lua 9 tests (both paths, refusal, failed setup and retry, turning, zoom, reset, stopping on hide, reset and switch, model change, no equip).
