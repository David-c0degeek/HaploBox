# 00 - Tooling Research And Readiness

## Goal
Research what this plan needs before implementation: the refactor targets (exact call sites and test-only exports today), every compatibility path in the addon and Desk, the Desk test and lint tooling, and the Forever APIs for containers, bank tabs, keyring, mail, auctions, equipped items, gold, currencies, item tooltips, deleting items and looting. Compare Bagnon/BagBrother, EllesmereUIBags, DeleteCheapestItem and Faster Loot (licence-clean; Syndicator source never opened). Turn findings into rules, gates and boxes.

## Boxes
- [x] **00.1** (agent) Read repo instructions and authoritative docs (roadmap, code-rules, design-notes S-1..S-8, compliance, audits, family index files); record each reference addon's licence and what may be read; locate concept/itemlocationss.webp.
- [x] **00.2** (agent) Prior-art map: where each subject belongs in the addon and desk/; list every test-only export with its callers (01), every hand-written group loop and number check (02), both assemblers (03), SetOption checks and the team-list code in Core (04); record target versions (Interface 16001, .NET version, nullable setting).
- [x] **00.3** (agent) Run the baseline (`python tests/run.py`, `desk/test.ps1`) and confirm the §2 Verification-commands table, including the Desk lint command.
- [x] **00.4** (agent) Compatibility sweep (D003): list every migration, old-format reader, "older builds" tolerance and kept-for-one-release path in the addon and desk/, with what a toon or Desk install loses when each goes; seeds 05 and 06. Separate retired formats and mixed-version peer handling (removed) from valid current data and normal partial startup input such as a missing table on first login (kept). Capturing sanitized copies of the owner's real current files as test fixtures is the first box of 05 (05.0) and 06 (06.5), before any removal there.
- [x] **00.5** (agent) Verify each API the feature subjects rely on exists on Forever, from the forever UI source and working Forever addons: C_Container, bank tabs (CharacterBankTab_1..9), keyring (bag -1), mail inbox, owned auctions, equipped items, money, currencies, tooltip data and hooks, item deletion (cursor flow and its protection), loot (auto loot, LootSlot); mark each verified (source) or unverified with the in-game check that settles it.
- [x] **00.6** (agent) Compare the bag addons (Bagnon/BagBrother, EllesmereUIBags ideas only) and the item-location features the roadmap names; DeleteCheapestItem and Faster Loot by their licences; record the approach per feature subject.
- [x] **00.7** (agent) Capability discovery (five rungs, web search on the concrete names); record adopt/defer/reject; set up only approved tooling.
- [x] **00.8** (agent) Bake findings into the plan (boxes, gates, decisions, in-game check boxes, Integration analysis seeds); doc surfaces to touch; decide which subjects run a pre-mortem (at least 06, 09, 11, 14); readiness summary.

## Findings
Full notes with file:line evidence in `research.md`.
- **Baseline (00.3):** addon 738/738 with luacheck clean; Desk 319 checks. Desk has no linter: `dotnet format --verify-no-changes` finds 13 whitespace issues; 06.0 adds it (and the .NET analyzers) to desk/test.ps1.
- **Prior art (00.2):** 37 test-only exports plus two with no caller at all (HB.OptionsSelect, HB.Profiles.ACCOUNT); 8 hand loops and 3 team-member helpers; 8 number-check variants; 2 assemblers (ProfileShare's is the stronger model); CHOICES copied from items; team-list section Core.lua:696-922.
- **Compatibility (00.4):** the Hazards migration and layout-share leftovers are already gone (2da09f6). Left: W, Y, K accepted on the group channel; older-build comments and test titles; the whole Desk migration and WOB. Kept as current data: stats parser, reserved-name check, first-login defaults, Desk's own marker, the defaults copy on first start.
- **APIs (00.5):** all verified on the forever source except GetAuctionItemInfo (absent; use C_AuctionHouse.GetOwnedAuctions). Bag index: keyring -1, reagent bag 5, bank tabs 6-14. ContainerFrameItemButtonTemplate is not secure. DeleteCursorItem is restricted.
- **Comparison (00.6):** every reference is ideas only (all rights reserved) or AGPL (FasterLoot): all features are written fresh.
- **Capabilities (00.7):** third-party WoW skills and MCP servers rejected (untrusted, retail); nothing set up.
- **Baked in (00.8):** boxes updated in 01, 05, 06, 10, 11, 13, 15, 16; live checks placed in 10.2, 11.2 and 15.2; pre-mortems before 06, 09, 11, 14 and 15.

## Readiness summary
Baseline green (addon 738/738, Desk 319). Nothing adopted. Commands: `python tests/run.py`, `desk/test.ps1` (format check added in 06.0). No blockers. Live checks sit in 10.2, 11.2 and 15.2.

## Hindsight checkpoint
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Captain Hindsight, 2026-12-04:
- Keep: file:line research for every refactor target and API; the keep/remove split in the compatibility sweep; licences settled before any feature design.
- Fix before closing: none open. The sweep found that two items the owner was asked about (Hazards migration, layout-share leftovers) were already removed in 2da09f6; subject 05 now says so.
- Record: lesson below (check the tree before asking the owner about a leftover).
- Risk: in-game facts still open (reagent bag slot, keyring, guild bank, item use from a non-secure template in combat, DeleteCursorItem outside a click) sit in 10.2, 11.2 and 15.2; feature subjects 10-16 stay coarse until their own Integration analysis.
- Verdict: CLOSE (after the navigator's AGREE).

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-04 · slice 1 · plan skeleton, roadmap bookkeeping (backlog pulled, P017, P018) · reviewed by Codex (round 1 REVISE: lessons target, D003 wording; fixed).
- 2026-12-04 · slice 2 · 00.1-00.8 · baseline (addon 738/738, Desk 319), research.md, boxes updated in 01, 05, 06, 10, 11, 13, 15, 16.
