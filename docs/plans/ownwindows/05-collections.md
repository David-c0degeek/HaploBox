# 05 - Collections: mounts, pets, toys

## Goal
HaploBox's own collections window with mounts, pets and toys. Heirlooms and appearances come in subject 10; until then their tabs open the game's window.

## Integration analysis
- **Kits:** the model viewer (04.1), the secure layer (03.1, toys), the tree list or a grid.
- **Protection:** CollectionsJournal is protected (Window look 00.10). Ours is not, as long as no secure child sits in it (PM-2).
- **HaploBox parts:** a search for the CollectionsJournal and MountJournal globals and the C_MountJournal, C_PetJournal and C_ToyBox users is done in the Integration analysis when the subject starts.
- **Risks:** PM-2 (toys in combat), PM-3, PM-4.

## Boxes
- [ ] **05.1** (agent) Collections window shell with tabs; the heirlooms and appearances tabs open the game's window until subject 10.
- [ ] **05.2** (agent) Mounts tab: list, filters, search, favourites, summon, model. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **05.3** (agent) Pets tab: list, filters, search, summon, rename, favourites, cage, model. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **05.4** (agent) Toys tab: grid, filters, use through the secure layer (type toy); paging out of combat only. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **05.5** (agent) Window look: the CollectionsJournal spec loses its mounts, pets and toys entries (MountJournal.*, PetJournal.*, ToyBox.*); its shell and the heirloom and appearance entries stay until 10.2 (plan §6.29).
- [ ] **05.6** (product-owner) In game: Shift+P and the micro button open ours. Mounts, pets and toys work. Combat behaves as recorded. No taint (manual-actions.md 05.6).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
