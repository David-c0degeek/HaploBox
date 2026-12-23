# 08 - Finish: Settings Search Feedback, Layout Identity

Lead: Codex.

## Goal
A search in settings leads to the right row and shows it; unlock mode shows whose layout is being moved. Both are verified first and changed only where a gap shows.

## Integration analysis
- **Existing:** Options.lua expands groups and searches labels, help and section names in traversal order, then jumps by offset (959-1050, 1080-1134); a no-match text exists there and in Errors.lua:239. Unlock.lua shows Main or Follower with the role in its selector (20, 707, 740, 765) and has snap, nudge, undo and preview clean-up; Profiles.lua tells the preview layout apart (413, 515).
- **Preserve:** navigation goes to the real row, so a search click can never change a setting; the rail; whole-layout editing.
- **Reuse:** the rows' own highlight for the destination mark; tests/test_options_window.lua:101-128; tests/test_unlock.lua.
- **Not built:** a second control tree, a sample strip, a first-run page, motion.

## Acceptance and order (Codex)

1. If selected in 07.1: extend tests/test_options_window.lua first. Direct label matches rank ahead of help-only matches, with stable ties. Keep the existing rail and the real control. The destination is marked independently of the mouse, also at the bottom where scrolling clamps. Synthetic team and profile links reach the intended section without marking an unrelated row.
2. Main: search, jump, move the pointer away, switch page, search again, try a query with no match, clear. Navigation changes no setting and leaves no stale mark on a reused row. Follower: result and page read together, and the target is found without relying on the pointer.
3. Layout identity: verify first. Main: switch to a follower layout, nudge, undo, return. Follower: tank, healer and damage labels fit, and only the intended layout changes. Check Escape and reopening. Change only on a demonstrated gap, extending tests/test_unlock.lua if touched.

## Boxes
- [ ] **08.1** (agent) Selected by the owner on 2026-12-23 (D008): tests first, then ranking and the destination mark as in item 1.
- [ ] **08.2** (agent) The checks of item 2 that the harness can drive, as tests: no setting changes from navigation, no stale mark, the no-match text and clearing; a rejected profile import shows its error (Options.lua:631, 771).
- [ ] **08.3** (product-owner) Unlock mode on Main and on a follower: is it clear at a glance which layout you are moving? Do the role labels fit? If yes, nothing changes.
- [ ] **08.4** (agent) Only on a gap from 08.3: the smallest change, with a test.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
