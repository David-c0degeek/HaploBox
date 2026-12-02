# 01 — Module framework

## Goal
A small core that every feature uses once (events, addon comms, saved settings, options, slash words) and a module registry where each module has an on/off switch. Today's features become modules with no behaviour change, settings keys or protocol change. A switched-off module never runs its enable step.

## Integration analysis
Pair-agreed design (PLAN claude:1/rev, DESIGN_AGREED codex:3). To be completed with evidence before 01.1:
- **Existing code found** — Core.lua (2092 lines; sections helpers :131, sending :234, loot :366, team sync :564, events :842, whisper forwarding :1088, flights :1508, death controls :1583, protocol :1620, quest tracker :1714, team offer :1748, bindings :1846, settings :1861, slash :1938); one CHAT_MSG_ADDON if-chain dispatch (Core.lua:1664); Options.lua SECTIONS table and HB.SetOption; file-scope frames in Death.lua:39, Lead.lua:143, Heals.lua:307, Nodes.lua:636; HB.NODES_ON flag; Party.lua events :1187.
- **Behaviour to preserve** — 281 tests; flat HaploBoxDB keys and explicit false values; protocol kinds and the accepted() channel/sender policy; send queue semantics; global secure frame names used by Bindings.xml and macros; ADDON_LOADED/PLAYER_LOGIN timing.
- **Reuse / extend** — the existing send queue, accepted() policy, Options item kinds and HB.SetOption; the CHAT_MSG_ADDON dispatch becomes a kind->handler table.
- **Do not duplicate** — no second event frame per module, no second options system, no second send queue.
- **Integration point + why** — Core.lua owns the registry and the fixed startup order (ADDON_LOADED: db with all module defaults, resolve enabled set, OnEnable in TOC order, build options); modules are files that only declare at file scope.
- **Vision fit** — EllesmereUI's registry/options pattern (ideas only), D003, D004, owner's "fully modular, KISS, DRY".
- **Risks** — PM-1, PM-2, PM-3 (pre-mortem.md).

## Boxes
- [x] **01.1** (agent) Registry, shared event dispatcher, comm-kind and slash registries and the fixed startup order in Core.lua; tests/test_modules.lua proves: cold load with one module off and one on with a login handler (runs once), off module registers no events/comm kinds/slash, kind conflict errors at load (PM-1).
- [ ] **01.2** (agent) Core.lua features moved into module files with pure moves; each moved message kind or /hb word leaves CORE_KINDS/CORE_WORDS and its legacy branch in the same change, and the first moved kind gets a routing test through the registry; (whispers, flights, death controls, group/loot, quests and tracker, follow alerts); protocol and share tests green after each move (PM-3).
- [ ] **01.3** (agent) Existing files wrapped as modules (Party/Indicators/Auras/Heals as teamframe, Cast/SpellMacros, Share, Lead, Quests, Death, Nodes default off replacing HB.NODES_ON); every file-scope frame, event, hook and timer moved into the enable step; secure frame names unchanged (PM-2).
- [ ] **01.4** (agent) Dependency-off tests: teamframe off with follow on, death off, nodes off; no errors on events; secure buttons exist only when their module is on (PM-2).
- [ ] **01.5** (agent) Options built from the registry: settings items live in their module file, plus a Modules section with one on/off toggle per module and a /reload prompt (shown in today's settings page; subject 03 moves it into the new window). Acceptance: a table in the Progress log maps every existing setting and independent switch to its module and option after the refactor (none lost), and lists every feature inside a module that has no switch of its own today; each gets a switch or a recorded decision why not.
- [ ] **01.6** (agent) README "Modules" section and docs/design-notes.md updated for the module structure.
- [ ] **01.7** (product-owner) Play the branch in game on the team (junction to the worktree): follow, invites, loot, quests, heals, macros, team frame unchanged; toggle one module off and on.

## Hindsight checkpoint
> Run after all boxes are complete, before marking the subject DONE in §5, with the plan's Captain Hindsight prompt. Sections: Keep; Fix before closing; Record; Risk; Verdict.

- [ ] Captain Hindsight review recorded
- [ ] Verdict is `CLOSE`

## Progress log
> One line per slice: date · slice number · box IDs · what shipped · how verified · checkpoint commit/push status.
- 2026-12-02 · slice 1 · 01.1 · Core.lua module registry (HB.NewModule, IsModuleOn/SetModuleOn, module events on the shared event frame, comm kinds limited to the protocol table, /hb words with help lines); registrations are staged during OnEnable and applied only if it succeeds; kinds and words the core still handles (CORE_KINDS, CORE_WORDS) are refused until their feature moves; fixed start order in ADDON_LOADED (settings incl. module defaults, modules on, then options). tests/test_modules.lua (6 tests). Routing of a module-owned message kind is first exercised when a kind moves in 01.2 · `python tests/run.py` 287/287; mutations (ignore the on/off choice; apply registrations of a failed module) each fail their tests · docs: n/a until 01.6 (no user-visible change yet) · checkpoint after navigator AGREE
- 2026-12-02 · slice 2 · 01.2 (part: whispers) · whisper forwarding moved from Core.lua to Whispers.lua as module "whispers" (W, Y, K kinds; /hb r and /hb reply; CHAT_MSG_WHISPER; its own CHAT_MSG_SYSTEM handler for "not online"; settings forwardWhispers/relayReplies as module defaults). Core keeps the shared text chunking (splitText/sendText/joinText, now HB.SendText/HB.JoinText) and exposes HB.Str and HB.ShortName. W/Y/K and r/reply left CORE_KINDS/CORE_WORDS with their legacy branches. Module help lines print "/hb <word> <help>". Two routing tests in tests/test_modules.lua (on: W shown and /hb r owned; off: W ignored, nothing forwarded, /hb r free) · `python tests/run.py` 289/289 (test_protocol whisper tests unchanged) · checkpoint after navigator AGREE
- 2026-12-02 · slice 3 · 01.2 (part: flights, death) + 01.3 (part: Death.lua) · flights moved from Core.lua to Flights.lua as module "flights" (P kind, TAXIMAP_OPENED, the TakeTaxiNode hook now set in OnEnable after the registrations, setting followFlights). Team death controls (deathAction, HB.TeamDeathAction, D kind) moved into Death.lua, which became module "death"; its file-scope driver frame is gone: the controls frame and the OnUpdate poller are created at PLAYER_LOGIN through the module. P and D left CORE_KINDS with their branches. Tests: death off (no HaploBoxDeathControls frame, D ignored) and flights off (P ignored with debug on) in tests/test_modules.lua · `python tests/run.py` 291/291 (test_death and test_protocol flight tests unchanged) · checkpoint after navigator AGREE
