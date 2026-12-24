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
- [x] **08.1** (agent) Selected by the owner on 2026-12-23 (D008): tests first, then ranking and the destination mark as in item 1.
- [x] **08.2** (agent) The checks of item 2 that the harness can drive, as tests: no setting changes from navigation, no stale mark, the no-match text and clearing; a rejected profile import shows its error (Options.lua:631, 771).
- [x] **08.3** (product-owner) **Answered 2026-12-24: "Title is clear." (said twice). The owner uses the Main view on every character, so a follower in the Follower view was not looked at.** **In part 2026-12-24: the owner's "yes" to naming the layout in the banner's title; built the same day ("Moving: Main view"). The look at it is asked again.** **In part 2026-12-24: not clear: "Where is the label im supposed to read?" The owner did not find the layout control in unlock mode at all.** Unlock mode on Main and on a follower: is it clear at a glance which layout you are moving? Do the role labels fit? If yes, nothing changes.
- [x] **08.4** (agent) **Done 2026-12-24: the gap was that the owner did not find which layout was being moved; the banner's title names it ("Moving: Main view") and follows the drop-down, with a test (progress log).** Only on a gap from 08.3: the smallest change, with a test.

## Hindsight checkpoint
- [x] Sweep of the touched files: dead code, duplicates, stale comments
- [x] Captain Hindsight review recorded, verdict `CLOSE`

### Captain Hindsight, 2026-12-24 (before the owner's look)
- **Sweep** (Options.lua's search, targets and mark; tests/test_options_window.lua; tests/test_profiles.lua's import case): no dead code and no duplicate. One fault found and fixed in this slice: the mark of a search result kept the accent it was painted in. A search for "Accent colour" marks that row; picking the other accent recoloured the sidebar's open row and left the mark in the old colour. The mark's two colours are now set in one function, called where the mark is placed and by the window's refresh for the open page (test first: "the mark's fill in the new accent").
- **Keep:** navigation goes to the real row and presses nothing; one mark per page, cleared by every other way in; the ranking as two lists in page order; the destination recorded where each row is built, so a row that moves takes its target with it.
- **Fix before closing:** nothing more in code. The owner's look at unlock mode (08.3) is open; 08.4 is built only on a gap from it.
- **Record:** no new decision, no new lesson. No prediction of pre-mortem.md belongs to this subject.
- **Risk:** the search and the mark have been seen in the tests only; 11.1 is where the owner sees them.
- **Verification:** python tests/run.py after the last change of this slice: see the progress log. No plan ID or decision ID in the subject's shipped files or commit subjects (searched).
- **Verdict:** DO NOT CLOSE. Smallest action: the owner's answer to 08.3.

### After the owner's answer, 2026-12-24
- **What came in:** 08.3: first "Where is the label im supposed to read?", then "yes" to naming the layout in the banner's title, then, after the build, "Title is clear."
- **Sweep of what 08.4 added** (Unlock.lua's showLayout and its test): the fixed title it replaced is gone; no second place sets the title; nothing else changed.
- **Fix before closing:** nothing.
- **Risk:** the title was looked at in the Main view only (the owner's set-up on every character). The search and its mark are still seen in tests only; 11.1 is where the owner sees them.
- **Verification:** python tests/run.py on this code (unchanged since): exit 0, lint 217 files 0 warnings, 2428 of 2428 behaviour tests.
- **Verdict:** CLOSE.

## Progress log
- 2026-12-23, slice 1: 08.1. Tests first (tests/test_options_window.lua, four new, all failed before). Ranking: the settings whose label holds the query come first, then those that only mention it (section, help, page), each in page order. Mark: every place a result can lead to records its rows (top and height) on its page: the common rows, the part switches, the sound rows, three places on the team page and five on the profiles page, whose search labels now name their place. A result's rows get one mark per page in the look of the sidebar's open page (accent fill and a bar at the left); it does not depend on the mouse, shows the rows when the page cannot scroll further, moves with the next result and is cleared by a new search, the sidebar and reopening. The page's refreshers run before the scroll, so the team page clamps against its real height. Navigation presses nothing (leader, profiles and the export box checked). Full run: lint 0 warnings, 2369 of 2369.
- 2026-12-23, slice 2: 08.2. Tests: every result of a broad search opened in turn leaves every saved setting, the sounds, the leader and the profile list as they were; a search with no match says "Nothing found", shows no row and no page, and clearing it returns to the last page unmarked; a rejected profile import shows its reason in the error colour, makes no profile, and the next action that works clears it (tests/test_profiles.lua, extended). One gap shown and fixed: a result row clicked under the pointer kept its highlight when the list came back, since only OnLeave cleared it; it now clears on hide too, as the kit's buttons do (test failed first: 0.12 where 0 was expected). Full run: lint 0 warnings, 2372 of 2372 behaviour tests passed.
- 2026-12-24, slice 3: the hindsight checkpoint, as far as it goes before the owner's look. Sweep: one fault fixed (the search mark kept the old accent after an accent change; test first, and the mutation without the repaint fails it). Review recorded: DO NOT CLOSE until 08.3. Checks after the last change: python tests/run.py exit 0, lint 217 files 0 warnings, 2421 of 2421 behaviour tests passed.
- 2026-12-24: the owner's answer to 08.3: "I think my question will answer your question... Where is the label im supposed to read?" So the layout control in unlock mode's banner is not found at a glance; 08.3 stays open and a clearer statement of the layout being moved is to be proposed to the owner before it is built.
- 2026-12-24, slice: on the owner's "yes" (Your-Checks.md N5) unlock mode's banner title names the layout being moved, "Moving: " and the layout's name as the drop-down shows it; one function sets title and drop-down together at the three places the drop-down was set; the fixed title "HaploBox unlock mode" is gone. Test first in tests/test_layouts.lua (the title on opening and after picking another layout); mutation: a fixed name fails. README names it. Not seen in the game; 08.3 stays open for the owner's look.
- 2026-12-24: 08.3 answered in Your-Checks.md (N8): "Title is clear." The owner added: "i think i use main view on all now. and setup the way i want it. (DO NOT CHANGE, i like it this way)". Recorded as a standing wish: the placed layout on this PC is not to be changed. 08.4 is the banner title built earlier today. Close-out verdict CLOSE (above).
