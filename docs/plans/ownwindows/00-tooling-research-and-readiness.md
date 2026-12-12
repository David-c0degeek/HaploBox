# 00 - Tooling Research And Readiness

## Goal
Research what replacing the game's windows needs before any code: what each window does on Forever, the game functions and events behind it, what the game protects or restricts, what depends on it, and what HaploBox and the owner's other addons hang on it. Then a pre-mortem, and the owner's confirmation of the order.

## Boxes
- [x] **00.1** (agent) Read repo instructions and authoritative docs (roadmap P030, code-rules, design-notes S-1..S-8, compliance).
- [x] **00.2** (agent) Prior-art map: HaploBox parts that touch each window, and the kits HaploBox already has (HB.Unlock.Window, Widgets, Bags' item buttons, HB.Kit.ParkBlizzard, the secure buttons in Cast, Lead and Supplies) (research §2).
- [x] **00.3** (agent) Baseline `python tests/run.py`: 1753/1753, lint 162 files 0 warnings, touch points ok, at f1e80a0 (docs-only change on 9b2380f); §2 Verification-commands table confirmed.
- [x] **00.4** (agent) Window inventory on the Forever UI source, one row per window with size and verdict (research §1).
- [x] **00.5** (agent) Risks from the source: opening paths, the panel manager, protected and restricted actions, globals game code reads, Esc (research §2).
- [x] **00.6** (agent) Reference comparison: which addons replace (not skin) game windows, and their licences; ideas only unless the licence permits (research §3).
- [x] **00.7** (agent) Capability discovery: a named web search for maintained libraries or addons that replace character, spellbook or collections windows with a permissive licence; adopt, defer or reject (research §3: retail-style-spellbook, MIT, an adopt candidate for 03; no general library).
- [x] **00.8** (agent) Bake the owner's answers (00.9) into the plan: decisions, subject order, boxes (D002 confirmed, D004; subject 09).
- [x] **00.9** (product-owner) Confirm the window order (§3) and the keep-skinned list (D002) in manual-actions.md 00.9.
- [x] **00.10** (product-owner) In game: `/dump C_SocialUI.IsSystemEnabled()` (which friends window Forever shows): true, so SocialUIFrame (D004).
- [x] **00.11** (agent) Pre-mortem recorded in pre-mortem.md (PM-1 to PM-5, verdict PROCEED WITH GUARDRAILS), each risk with Plan refs.

## Hindsight checkpoint
- [x] Sweep: subject 00 changed docs only (research, pre-mortem, plan, subject files, roadmap); no code to sweep.
- [x] Captain Hindsight review recorded (2026-12-12):
  - Keep: research per window family with Forever file:line evidence; licences read from the publishers' own records and pinned to a revision; the owner's answers in D002 and D004.
  - Fix before closing: none left (review rounds added the skin retirement rule §6.29, one probe window per opening kind, the square portrait in 02.1, the TaxiFrame name, and the MIT-only reuse scope).
  - Record: lesson L1 below.
  - Risk: PM-1 and PM-2 are untested until the 01.2 probe; the retail-style-spellbook author has not verified combat casting in the client. PM calibration: none observable yet (no code).
  - Verdict: CLOSE.
- [x] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 1, 00.1, 00.2, 00.4, 00.5, 00.11: research.md from six read-only searches of the Forever UI source (one per window family); pre-mortem.md written; plan drafted.
- 2026-12-12, 3, 00.8, 00.9, 00.10: owner confirmed the order and the keep-skinned list; SocialUIFrame is Forever's friends window; subject 00 closed.
- 2026-12-12, 2, 00.3, 00.6, 00.7: baseline 1753/1753, lint 0 at f1e80a0; reference addons and licences in research §3 (web search, GitHub search, gh licence API); adopt candidate for the spellbook.
