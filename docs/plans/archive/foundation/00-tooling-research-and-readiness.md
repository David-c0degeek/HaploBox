# 00 — Tooling Research And Readiness

## Goal
Research the project stack, current best practices, official documentation,
assistant skills, MCPs, and local tooling before implementation starts. Convert
the findings into concrete plan rules, gates, enabled tools, and references so
later subjects can execute with the right context already in place.

## Boxes
> Subject 00 is required unless explicitly waived in the plan's §4 Decision log.
> No implementation subject starts until this subject is `DONE`, `ABANDONED`,
> or waived by decision. A failing Build/Test baseline from 00.3 blocks
> implementation subjects unless a §4 Decision-log row accepts it.

- [x] **00.1** (agent) Read repo instructions and authoritative project docs —
      including any vision, ADR, roadmap, planning, and lessons docs; list
      applicable constraints, clean-room/provenance rules, existing conventions,
      and the intended architectural direction so later subjects can flag drift.
- [x] **00.2** (agent) Inventory language, framework, runtime, package manager,
      CI, existing commands, and repo structure; identify the implementation
      surfaces this plan will touch and map where each belongs in the current
      architecture and what similar functionality already exists (prior-art
      map), so implementation subjects reuse or extend before adding new code.
      Record each stack's target versions from evidence (manifests, lockfiles,
      CI, toolchain and runtime files), with the file that shows each: a range
      stays a range, a version nothing proves is `unknown — searched: <files>`,
      and conflicting evidence is recorded with both sides, never resolved
      silently.
- [x] **00.3** (agent) Run baseline build/test/lint commands and confirm or
      correct the plan's §2 Verification-commands table, or record exact
      blockers and the command output needed to reproduce them.
- [x] **00.4** (agent) Research current best practices for the detected
      language/framework/runtime/testing stack at the versions 00.2 found,
      using official or primary sources in this order: the language, framework,
      runtime and tooling docs for the target version; the platform or host
      references; the project's own conventions; then reputable publications
      and maintainer notes. Use community sources only for pitfalls the official
      docs miss, and label them. Record each source's version, revision or date,
      and say when it does not match the target; never apply a pattern the
      target version cannot run. Record only findings that affect this plan.
- [x] **00.5** (agent) Research APIs, libraries, providers, or standards this
      plan depends on, with the same source order; record links, versions, and
      date-sensitive notes. When web access or the needed docs are unavailable,
      or the user limited research, say so once, use local docs, keep each claim
      that rests on memory alone unverified with the check that would settle
      it, and never write "verified" for a source that was not read.
- [x] **00.6** (agent) Discover existing capabilities before building any. Run
      all five rungs, widest last: (1) skills, tools, and MCP servers already
      loaded this session; (2) installed-but-unloaded skill directories — user,
      project, and plugin-bundled; (3) the plugin/marketplace registry this
      machine already trusts; (4) the live MCP inventory (the running list, not
      the config file — a server can be configured and dead); (5) a web search,
      **on every run**, and on the *concrete name* whenever the plan touches a
      named product, format, service, or API (`<name> MCP server`, `<name>
      skill`, official docs) — never the generic category, which is what makes
      a real hit look absent. Classify each candidate `adopt`, `defer`, or
      `reject` with rationale, trust notes, source URL, permissions,
      install/config command, and setup cost. Record the result even when
      nothing is found; stopping at rung 1 is the default failure, not a
      finding.
- [x] **00.7** (agent) Set up only approved local tooling/config needed before
      coding — approved means confirmed by the user or already allowed by
      project config; the `adopt` classification from 00.6 is a recommendation,
      not approval. Installing anything that adds credentials, network-reachable
      services (e.g. MCP servers), or repo-config permission grants needs a
      human-owned box mirrored into `docs/plans/archive/foundation/manual-actions.md`. Record
      install/config/provenance; never commit secrets; keep security-sensitive
      permissions out of repo config unless narrowly justified.
- [x] **00.8** (agent) Bake adopted findings into the plan: update the §2
      Verification-commands table, §6 cross-cutting principles, §7 gates,
      subject boxes, §4 decisions, and
      `docs/plans/archive/foundation/lessons.md` as needed. Inventory the doc surfaces this plan
      will touch — user- and developer-facing alike (full scope in §6.16) — so
      later subjects update them in
      the same checkpoint as the change (§6.16). Research that changes no plan
      artefact is not complete; either bake in the finding or record why it was
      rejected/deferred. End with an implementation-readiness summary.

## Findings

### 00.1 Repo instructions and direction
- No CLAUDE.md/AGENTS.md in the repo; the owner's global rules apply (verify with the project's tests; pair with Codex; plan-agnostic commits).
- docs/compliance.md ground rules bind every subject: no input broadcasting or key forwarding (HaploBox and WoWWindowKit), no bypass of client restrictions (no simulated hover, sweeps, memory/pixel reading, no in-combat rewriting of protected actions), unclear mechanisms stay off until the owner decides. Mixed-group privacy: outsiders change only loot; team-only data goes by addon whisper to team members (compliance.md "Privacy in mixed groups").
- docs/design-notes.md records the secure-header team rows (#2), handover (#4), nodes (#5), assist-or-cast (#8) designs; in-game checks still open for several. The module refactor must keep these behaviours.
- docs/fork-integration.md: JCDR fork review; not an input for this plan beyond "not taken" items.
- Direction: docs/roadmap.md (program file) and the plan's §6.18-24.

### 00.2 Technology profile and prior-art map

| Item | Value | Evidence |
|---|---|---|
| Language | Lua 5.1 (WoW client dialect) | tests/run.py docstring; lupa lua51 |
| Host | WoW Forever client 1.60.1.71139 (product wowf), Mainline UI architecture with Midnight addon restrictions | C:/Program Files (x86)/World of Warcraft/.build.info; warcraft.wiki.gg Patch_1.60.1/API_changes/notes |
| Interface | TOC declares 16001, 11508, 120105 (Forever, Classic Era, retail); the plan targets 16001 only. Conflict recorded, see D008 | HaploBox.toc:1; Foundation-Plan §6.21 |
| Libraries | none embedded | D:/repos/HaploBox-refs/index/libraries.md |
| SavedVariables | HaploBoxDB, HaploBoxTeam (account) | HaploBox.toc:5; Core.lua:1294-1295 |
| Build/test | python tests/run.py: Lua 5.1 compile of TOC files, Bindings.xml checks, behaviour tests with stubs (tests/stubs.lua, helpers.lua) | tests/run.py |
| Lint | none configured (luacheck not installed) | `luacheck --version`: command not found |
| CI | none | no .github/ |
| Blizzard UI source | Gethe/wow-ui-source branch forever at 1.60.1 (71139), matches the installed client; cloned read-only to D:/repos/HaploBox-refs/clones/wow-ui-source-forever | git log -1: d9c22e3 2026-11-25 |

Prior-art map (where each subject lands, what exists):
- 01 modules: Core.lua (2092 lines) holds shared code and several features; CHAT_MSG_ADDON if-chain at Core.lua:1664; file-scope frames in Death.lua:39, Lead.lua:143, Heals.lua:307, Nodes.lua:636; HB.NODES_ON toggles a module by hand.
- 02 style kit: styling is per file today (Party.lua bars and class colours :189, Indicators.lua, Auras.lua windows); Media/ holds 6 TGA icons, no fonts or bar textures.
- 03 options window: Options.lua SECTIONS (item kinds toggle/cycle/scale/text/action, who labels), HB.SetOption, quick popup, Blizzard Settings canvas category (Options.lua:476-485).
- 04 unlock mode: Party.lua handle/lock/resize (:766) and out-of-combat layout (:957); teamLocked option; Lead button Shift-drag.
- 05 profiles/share: Share.lua (allowlist of display settings and positions, accept/undo, checked whispers, Share.lua:244 group/leader checks).

### 00.3 Baseline
- `python tests/run.py` on all-in-one at 2f38ded: all TOC files compile, bindings ok, 281 of 281 behaviour tests passed (2026-12-02). Codex reproduced the same result independently.
- §2 Verification table confirmed; Lint stays n/a (luacheck deferred, see 00.6).

### 00.4-00.5 Forever API standard (sources: warcraft.wiki.gg Patch_12.0.0/API_changes/notes and Patch_1.60.1/API_changes/notes, read 2026-12-02; Blizzard UI source forever branch 1.60.1)

| ID | Area | Rule | Tier | Why | Source |
|---|---|---|---|---|---|
| S-1 | correctness | Never compare, do arithmetic on, tonumber or SetTexture a secret value; test with `issecretvalue` and show "unknown" instead | Mandatory | Lua error or blocked call | 12.0.0 notes Oct 1, Oct 27, Nov 4 |
| S-2 | correctness | Anchor HaploBox frames to UIParent or other HaploBox frames, never to Blizzard frames that can carry secret anchors or aspects (FrameStrata is a secret aspect on Forever) | Mandatory | Secret anchors propagate; position APIs become inaccessible to tainted code | 12.0.0 Oct 1; 1.60.1 Oct 8 |
| S-3 | correctness | Every comm path tolerates a refused addon send: `C_ChatInfo.AreOutgoingAddonChatMessagesRestricted` reports the restriction and `SendAddonMessage` can return `AddOnMessageLockdown` (11). Replay or reissue only where the path's existing or explicitly designed semantics allow it, after rechecking sender/receiver context and expiry; one-shot messages are dropped, not replayed. The exact Forever trigger matrix (encounter, instance type) is an in-game question; only the Midnight notes describe it | Mandatory | Silent loss, or stale one-shot actions replayed into a changed group | forever UI source Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua:11, :516; ChatConstantsDocumentation.lua:165; 12.0.0 notes Oct 1/Oct 11 (Midnight) |
| S-4 | correctness | Never store secret values in SavedVariables (they serialize to nil); profile export carries only plain settings | Mandatory | Data loss in profiles | 12.0.0 Nov 4/Nov 11 |
| S-5 | correctness | No combat log events; use the sanctioned APIs (C_DamageMeter, aura containers) | Mandatory | API absent | 12.0.0 Oct 1 |
| S-6 | correctness | Add tooltip content with TooltipDataProcessor.AddTooltipPostCall (addon calls go to separate insecure pre/post-call lists) and style with hooksecurefunc; never replace GameTooltip methods | Mandatory | Taint and broken tooltips | forever UI source Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua:15-26, :199; 12.0.0 notes Dec 10 (summary) |
| S-7 | quality | Check Blizzard behaviour in the forever UI source before relying on it (Settings, EditMode, GameTooltip, SharedXML) | Recommended | Memory and retail docs drift from Forever | wow-ui-source forever 1.60.1 |
| S-8 | correctness | Forever reskinned player, target, pet, ToT, focus frames and the minimap header in 1.60.1; skins that anchor to them adjust | Context-dependent (later plans) | Broken anchors | 1.60.1 Oct 16 |

### 00.6 Capability discovery
Rungs run: (1) loaded skills/tools: c0degeek wow-addon-repair (client-source API checks; adopt as a helper when an API is in doubt), weakaura-repair (reject: no WeakAuras), pair-programming (in use); MCP jcodemunch (adopt for symbol lookups in Core.lua during 01), tui-mcp and Claude Docs (reject: not relevant). (2) installed skill dirs: c0degeek, caveman, watermarks-remover, anthropic-skills; nothing WoW-specific beyond the above. (3) trusted plugin registry: same plugins; nothing to add. (4) live MCP list: jcodemunch, tui-mcp, Claude Docs connected; Figma, Sentry, Exa, Gmail, Calendar, Drive need auth and are irrelevant. (5) web search 2026-12-02 on the concrete names:

| Candidate | Class | Rationale / trust / licence | Setup |
|---|---|---|---|
| Gethe/wow-ui-source (forever branch) | adopt | Blizzard's shipped UI code mirrored per build; read-only reference; matches the client build | done: shallow clone in HaploBox-refs/clones |
| Hated WoW MCP (npm hated-wow-mcp 0.6.1) | defer | Third-party npm MCP with API data, UI source, linting; network service and supply-chain trust review needed; the UI source clone covers most of it | owner approval, manual-actions |
| wow-dev-mcp, wow-api-mcp | reject | Small/early; wiki fetches the web-fetch agent already covers | — |
| jburlison/wowaddonapiagents, falkicon/mechanic skills | reject | Retail-focused community skills; no Forever coverage; trust unknown | — |
| luacheck | defer | Useful lint (LibEditMode ships a .luacheckrc), but not installed; tests/run.py already compiles; install needs luarocks | optional owner action |
| LibSerialize (MIT) + LibDeflate (zlib) | adopt for 05 | Standard import/export string pipeline; permissive licences (Clique/libs copies) | embed in 05 |
| LibSharedMedia-3.0 (LGPL v2.1) | defer to 02.1 | Shares fonts/textures with other addons; HaploBox replaces most addons, so maybe unneeded (KISS) | decide in 02.1 |
| LibEditMode (custom permissive, attribution limits) | defer to 04.1 | Puts frames into Blizzard Edit Mode; Forever has Edit Mode (layouts per input mode, 1.60.1); compare with an own unlock mode like EllesmereUI's | decide in 04.1 |
| Ace3 (AceAddon/AceDB/AceConfig/AceGUI) | reject | The own registry and options window are the point of 01/03; Ace adds weight against KISS | — |

### 00.7 Setup
Only the read-only UI source clone was set up (public repo, no credentials, outside the addon repo). No installs, no repo config, no MCP servers. Hated WoW MCP and luacheck are owner decisions (manual-actions.md).

### 00.8 Baked into the plan
- §2 inputs: wow-ui-source forever clone row. §6.25: Forever API standard S-1..S-8 binds every subject. D008 (TOC interface lines unchanged in this plan), D009 (library choices). Boxes 02.1, 04.1, 05.2 name their library decisions; 02.4 cites S-6; 04.2 cites S-2; 05.2 cites S-4 and S-3.
- Doc surfaces this plan touches: README.md (Commands, Key bindings, Under the hood, Install, new Modules/Options/Unlock/Profiles sections), docs/compliance.md (feature inventory and privacy rows when share or comms change), docs/design-notes.md (module structure), docs/roadmap.md (close-out), HaploBox.toc Notes, docs/render_docs.py screenshots (team-frame.png, unlocked.png) when looks change.

### Implementation-readiness summary
- Baseline: green (281/281, compile and bindings ok).
- Adopted: Blizzard forever UI source as reference; jcodemunch for symbol lookups; wow-addon-repair skill on demand; LibSerialize + LibDeflate for 05.
- Deferred: Hated WoW MCP and luacheck (owner), LibSharedMedia (02.1), LibEditMode (04.1). Rejected: Ace3, other community MCPs/skills.
- Commands: `python tests/run.py` (from the worktree root) after every change.
- Risks: PM-1..3 for 01; Forever secrets/anchors (S-1, S-2) for 02 and 04; refused addon sends (S-3) for 05, with replay only where the message's semantics allow it; in-game checks are the only proof of taint-free UI.

## Hindsight checkpoint
> Run after all boxes in this subject are complete and before marking
> the subject `DONE` in §5. Use the embedded prompt in "Appendix: Captain
> Hindsight Prompt". Record the review result here. An interim run after
> a large or risky box is allowed and recorded the same way; it does not
> replace the closing run.
>
> Required output sections: Keep; Fix before closing; Record; Risk;
> Verdict (`CLOSE` or `DO NOT CLOSE`). If the verdict is `DO NOT CLOSE`,
> leave the subject open, add/reopen boxes or update decisions/lessons,
> and rerun this checkpoint after the fixes.

Captain Hindsight (2026-12-02, after 00.1-00.8):
1. Keep: evidence-based profile (client build from .build.info matches the forever UI source commit); the API standard is small and each rule names a source; library choices are deferred to the subjects that need them instead of decided early.
2. Fix before closing: S-3 first demanded replay on every comm path, which conflicts with the behaviour-preserving queue in 01 and could replay stale one-shot messages (navigator codex:9); reworded to tolerate-always, replay-only-where-designed, with the Forever API docs cited. S-6 first cited only a summarised wiki line; now checked in the forever source (TooltipDataHandler.lua:15-26, :199) and reworded. Nothing else open.
3. Record: lesson on the forever UI source branch (lessons.md); D008, D009 in §4.
4. Risk: the 12.0.0 notes describe Midnight; Forever adopts its restrictions per the 1.60.1 notes, but individual rules may differ on Forever; S-7 makes subjects check the forever source. Taint and secret behaviour are only proven in game.
5. Verdict: CLOSE.

- [x] Captain Hindsight review recorded
- [x] Verdict is `CLOSE`

## Progress log
> One line per slice. Date · slice number (per-subject, starting at 1) · box IDs touched · what
> shipped · how verified · checkpoint commit/push status. Append a
> `docs/plans/archive/foundation/lessons.md` line here too whenever the slice taught something.
- 2026-12-02 · slice 1 · 00.1-00.8 · readiness research, Forever API standard, capability discovery, plan updates (D008, D009, §6.25, boxes 02.1/02.4/04.1/04.2/05.2, manual-actions 00.7a/b) · `python tests/run.py` 281/281; forever UI source cloned and checked · navigator AGREE codex:10; checkpoint warning: pushed
