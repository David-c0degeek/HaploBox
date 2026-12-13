# 05 - Collections: mounts, pets, toys

## Goal
HaploBox's own collections window with mounts, pets and toys. Heirlooms and appearances come in subject 10; until then their tabs open the game's window.

## Integration analysis
- **Kits:** the model viewer (04.1), the secure layer (03.1, toys), the tree list or a grid.
- **Protection:** CollectionsJournal is protected (Window look 00.10). Ours is not, as long as no secure child sits in it (PM-2).
- **HaploBox parts:** the search at the start (2026-12-13) found Loadout.lua (C_MountJournal.Pickup and GetMountInfoByID, C_PetJournal.PickupPet for its action entries) and WindowLook.lua's CollectionsJournal spec; nothing else reads the journals. Reused: OwnWindows kind "keys" (D013, the character window's), UI.TreeList for the list, HB.Kit.Model (gained SetCreature for a creature display), HB.Kit.Solid, UI.Button, HB.Readable. New: OwnCollections.lua, one window with a page per collection.
- **Opening paths (Camelot):** ToggleCollectionsJournal(tab) from the TOGGLECOLLECTIONS* bindings, the micro button and the wardrobe; SetCollectionsJournalShown uses ShowUIPanel. CollectionsJournal_OnShow and OnHide run UpdateMicroButtons and the micro button alerts, so the window is a "keys" window (D016).
- **Risks:** PM-2 (toys in combat), PM-3, PM-4.

## Boxes
- [x] **05.1** (agent) Collections window shell with tabs; the heirlooms and appearances tabs open the game's window until subject 10. Changed by D016: ours opens only from the collections keys; the game's window (the micro button) has every page, so ours has no heirloom or appearance tabs.
- [x] **05.2** (agent) Mounts tab: list, filters, search, favourites, summon, model. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **05.3** (agent) Pets tab: list, filters, search, summon, rename, favourites, cage, model. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **05.4** (agent) Toys tab: grid, filters, use through the secure layer (type toy); paging out of combat only. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **05.5** (agent) Window look: changed by D016. The CollectionsJournal spec stays whole, since the game's journal (the micro button) still shows every page; record in the Window look notes that it stays, as CharacterFrame's does.
- [ ] **05.6** (product-owner) In game: our keys open ours, the micro button the game's (D016). Mounts, pets and toys work. Combat behaves as recorded. No taint (manual-actions.md 05.6).

## Parity list: mounts (Mainline Blizzard_MountCollection.lua as Camelot loads it)
- Built: the list in the game's order (GetNumDisplayedMounts, GetDisplayedMountInfo) with name, icon, the three states (usable, collected but unusable red, not collected faded), NEW and the gift icon, favourite star, faction mark and steady flight label; the first mount picked when none is; a click picks, a modified click links (the spell name into an open macro frame), a drag picks up a collected one; the tooltip (SetMountBySpellID); the detail (name, icon, source, description) and the model (the mount's display, else the first of its displays); ERR_NO_RIDING_SKILL with no mounts; the count of collected mounts not hidden on the character; Mount, Dismount and Unwrap with its tooltip and usability error; the repaints on the mount events; ClearRecentFanfares on close.
- Built (part 2): the search (SetSearch; ours applies its text while the page shows and hands the game's box text back when it hides), the filter menu (collected, not collected, unusable, the valid types, the sources with check and uncheck all) and its reset while the filters are not the default (none of it with onlyShowCollectedItemsInJournal on, which sets the defaults), the right-click menu of a collected mount (Mount, Dismount or Unwrap; favourite or unfavourite by the mount's current displayed index).
- Game window only: the random favourite button (hidden on Camelot, BLIZZARD_COLLECTIONS_MOUNT_JOURNAL_SHOW_FAVORITES false), the skyriding flyout and the mount equipment slot (runtime gates; to be confirmed against Forever at 05.6), the Show player switch (the character scene with a mount actor), the unwrap animation.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
- 2026-12-13, 1, 05.1 and 05.2 (part): the collections window as a "keys" window (D016): the collections key opens the page ours showed last and closes it, the mount journal key opens mounts; the game's journal (micro button) closes ours and takes the keys back. A key press still bound to ours while the game's window shows now does nothing for every "keys" window (the character window's test changed with it). The mounts page: list, detail, model, count, Mount, Dismount and Unwrap (parity list above). Verified: tests/test_own_collections.lua (18 tests), the full suite, check.py.
- 2026-12-13, 2, 05.2 done: the mounts search, filter menu with reset, and right-click menu (parity list above); HaploBox's menu rows can be disabled. The 05.6 owner check reworded for D016. Verified: tests/test_own_collections.lua (28 tests), the widgets test for a disabled row, the full suite, check.py.
