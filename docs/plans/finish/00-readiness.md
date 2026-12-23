# 00 - Readiness

## Goal
The plan's place beside Roundoff is settled and the inputs are confirmed. No stack research: D004. The menu (09) is not part of readiness: it can be answered at any time and blocks nothing.

## Boxes
- [x] **00.1** (product-owner) Finish beside Roundoff: may it start now, and in what order with Roundoff's open checks? docs/roadmap.md says Roundoff is the only open plan; your answer changes that row. **Answer 2026-12-23: start now; Roundoff's checks first, Finish's readings slotted into the same sessions (D006).**
- [x] **00.2** (product-owner) Where does the styling pass live? Roundoff 08 has it today: 08.2 (you mark the list), 08.3 (I build), 08.4 (you check). **Answer 2026-12-23: move it (D007).**
  - **Yes, move it:** 08.2 becomes 07.1 and 08.4 becomes 11.1 and 11.3 here; Roundoff 08 closes as moved, with one cross-link each way. 08.3 is built as 06.2, 06.4, 07.2 to 07.6, 08.1 and 08.4, each only as far as you selected it.
  - **No, it stays in Roundoff:** nothing is asked twice and nothing is built twice. Roundoff 08.2 and 08.4 stay the only mark and the only check, under Roundoff's scope and sign-off. Subjects 06 to 08 and 11 here are then the detail of Roundoff 08.3: their agent boxes are worked and logged here, Roundoff 08's log points to them, and 07.1, 11.1 and 11.3 are not asked but read from Roundoff's answers.
- [x] **00.3** (agent) Verification commands confirmed: `python tests/run.py` passed on 2026-12-23, 2318 of 2318, lint 0 warnings.
- [x] **00.4** (agent) Capability check: no existing skill or tool does the taint reading or the idle census for this client; both are small own code (01). Source: the report's tests.md and core.md.
- [x] **00.5** (agent) Record the answers of 00.1 and 00.2 in §4, the tracker, docs/roadmap.md and Roundoff (the cross-link), the same day.

## Hindsight checkpoint
- [x] Sweep of the touched files: dead code, duplicates, stale comments
- [x] Captain Hindsight review recorded, verdict `CLOSE`

### Captain Hindsight, 2026-12-23
- **Sweep:** the subject touched plan and roadmap texts only (no code, test or tool); read again for stale lines: none.
- **Keep:** both answers are recorded where each is looked for: the decision rows D006 and D007, the tracker, docs/roadmap.md (rows 14 and 15 and its log), Roundoff 08 (its boxes 08.2 to 08.4 moved here with the cross-link; the close-out review of its own 08.1, the list, is still open in the Roundoff plan and is not closed by this one) and the owner's list. 00.4's claim (no existing tool for the taint reading or the idle census) held: both were built as small own code in 01.
- **Fix before closing:** none.
- **Record:** nothing new; the lesson of this subject (ask every open question with its meaning, the choices and a recommendation) is in lessons.md.
- **Risk:** none of its own. The order of D006 (Roundoff's checks first) depends on the owner's sessions, which the owner's list states.
- **Verification:** 00.3's command was run again after the last code change of today: `python tests/run.py`, lint 0 warnings, 2380 of 2380. No plan IDs in today's commit subjects or in code (searched).
- **Verdict:** CLOSE.

## Progress log
- 2026-12-23, slice 1: 00.3, 00.4. Plan written; proposed until 00.1.
- 2026-12-23, slice 2: 00.1, 00.2, 00.5. The owner answered every open question in one sitting; recorded in D006 to D009, the tracker, docs/roadmap.md, Roundoff 08 (closed as moved, cross-linked) and styling-list.md.
- 2026-12-23, slice 3: hindsight checkpoint: sweep and review recorded, CLOSE.
