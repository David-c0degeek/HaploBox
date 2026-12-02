# 00 - Tooling Research And Readiness

## Goal
Research the stack and the Forever APIs this plan needs before implementation: aura containers and dispel filters, secret values on health and auras, secure group headers and click bindings, C_UnitAuras.AddAuraSound, C_DamageMeter, threat APIs, trade and conjure flows. Turn findings into rules, gates and boxes.

## Boxes
- [x] **00.1** (agent) Read repo instructions and authoritative docs (roadmap, design-notes S-1..S-8, compliance, the five family index files); list constraints, licences and the intended direction.
- [x] **00.2** (agent) Inventory the addon (modules, team frame, auras, heals, spell macros, options, unlock, comms) and map where each subject belongs (prior-art map); record target versions (Interface 16001, test harness).
- [x] **00.3** (agent) Run the baseline (`python tests/run.py`) and confirm the §2 Verification-commands table.
- [x] **00.4** (agent) Research Forever best practice for secure frames, secret values and combat lockdown from the forever UI source and working Forever addons (EllesmereUI, Decursive, Details), with versions and dates.
- [x] **00.5** (agent) Verify each API this plan relies on exists on Forever and how it behaves in combat: AuraContainer/SetAuraSlotCandidateFilters, C_UnitAuras.GetAuraDispelTypeColor, C_CurveUtil, StatusBar with secret values, UnitDetailedThreatSituation, C_DamageMeter, C_UnitAuras.AddAuraSound, C_RestrictedActions, trade APIs; mark each verified (source) or unverified with the in-game check that settles it. Threat, aggro and C_DamageMeter must be shown working in combat on the real Forever client (an in-game probe) before subject 06 promises combat data; Blizzard's Midnight secret-value notes are background only.
- [x] **00.6** (agent) Capability discovery (five rungs, web search on the concrete names); record adopt/defer/reject.
- [x] **00.7** (agent) Set up only approved tooling; record none if none.
- [x] **00.8** (agent) Bake findings into the plan (boxes, gates, decisions, in-game check boxes); doc surfaces to touch (README, design-notes, options help); readiness summary. Decide which subjects run a pre-mortem (at least 01 and 03: secure frames).

- [x] **00.9** (agent) Live checks that the source cannot settle are placed beside the features that need them, so readiness does not depend on them: dispel colour per type (01.4), threat and C_DamageMeter values in combat (06.1, a read-only probe command the owner runs in combat, before the meter windows are built), aura sound registered out of combat and heard in combat (05.4). Bindings and trade placement are checked in 03.4 and 04.3.

## Findings

- **Baseline (00.3):** `python tests/run.py` 431 of 431 at 125e29f. Verification table confirmed.
- **Repo (00.1, 00.2):** 23 Lua files in HaploBox.toc. Prior art per subject: dispels and healer frame build on Party.lua (SecureGroupHeaderTemplate rows, secret-safe health at Party.lua:498-560) and Auras.lua (drops secret auras today); click-casting replaces the ClickCastFrames registration in Party.lua; water and food extend the team stock already sent for bags and ammo (Core comms); hazards reuse Core's sound playback; meters reuse Death.lua for deaths. Licences: HaploBox MIT; Water Dispenser MIT (reuse with attribution); Decursive GPLv3, Clique, Details, EllesmereUI all rights reserved (ideas only); GTFO unknown (own data).
- **APIs (00.4, 00.5):** full notes with file:line evidence in `api-research.md` (wow-ui-source-forever d9c22e32, 1.60.1 build 71139, 2026-11-25). Summary:
  - Verified: AuraContainer with includeDispelTypes (Blizzard_CustomAuraContainer.lua:470; Decursive Dcr_DebuffsFrame.lua:1154-1283), also per header child through `auraContainerTemplate` (SecureGroupHeaders.lua:111); GetAuraDispelTypeColor and C_CurveUtil; health, range and threat behaviour (health and range possibly secret, display only; threat mostly not secret); secure header and button templates with modifier attributes; AddAuraSound/RemoveAuraSound (unit token plus exact spell ID, only while unrestricted); C_DamageMeter (secret in combat, display only); C_RestrictedActions (six types, SendAddonMessage can return AddOnMessageLockdown); trade APIs; dispel spell IDs per class (from Decursive's classic table).
  - Unverified until their live checks (00.9): the dispel-type numbers in the colour curve, threat and meter values in real combat, Blizzard's own meter window on Forever, global SetBindingClick (only the restricted form is in the source).
- **Risks that change the plan:** Lua cannot know a unit's debuff types or health in combat, so nothing chooses a target or spell then (D008); Blizzard's own click bindings win over HaploBox row attributes (03.2 reports the conflict); aura sounds go stale after a group change in combat (05.1 re-registers on restriction end); team messages can be blocked for a whole instance (Map/Chat restriction), so the leader hazard alert (05.3) may only work outside instances: 05.3 records what the client allows.
- **Capabilities (00.6):** loaded skills: wow-addon-repair and weakaura-repair (repair tools, not for new features: reject); no MCP server for WoW. Web search on the concrete APIs found warcraft.wiki.gg pages (reference only) and a third-party "wow-api-combat" skill on skills.sh (retail 12.0, untrusted source: reject). Nothing adopted.
- **Setup (00.7):** none needed.
- **Baked in (00.8):** D008 decurse buttons; live checks placed in 01.4, 05.4 and 06.1 (00.9); pre-mortems run before 01 and 03 (secure frames, click routing); docs to touch per subject: README (feature list, slash words), docs/design-notes.md (Forever findings that outlive the plan), Options help text.

## Readiness summary
Baseline green; nothing adopted; commands: `python tests/run.py`; no blockers; the live checks sit in 01.4, 05.4 and 06.1.

## Hindsight checkpoint
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

Captain Hindsight, 2026-12-02:
- Keep: source-pinned API notes with file:line; the line between what Lua can read in combat and what it can only display; live checks placed beside the features that need them.
- Fix before closing: none (review round 1 moved the probe and removed the trade-accept experiment).
- Record: D008; lesson below.
- Risk: colour-curve numbers, threat and meter values in combat are still source-only until 01.4 and 06.1; team messages may be blocked for whole instances (05.3).
- Verdict: CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-02 · slice 1 · 00.1-00.8 · repo, baseline (431/431), API research (api-research.md), capability discovery, D008, live checks placed with their features; owner confirmed decurse buttons like Decursive.
- 2026-12-02 · slice 2 · 00 close · Hindsight CLOSE after Codex AGREE round 2.
