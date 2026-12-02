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

- [ ] **00.1** (agent) Read repo instructions and authoritative project docs —
      including any vision, ADR, roadmap, planning, and lessons docs; list
      applicable constraints, clean-room/provenance rules, existing conventions,
      and the intended architectural direction so later subjects can flag drift.
- [ ] **00.2** (agent) Inventory language, framework, runtime, package manager,
      CI, existing commands, and repo structure; identify the implementation
      surfaces this plan will touch and map where each belongs in the current
      architecture and what similar functionality already exists (prior-art
      map), so implementation subjects reuse or extend before adding new code.
      Record each stack's target versions from evidence (manifests, lockfiles,
      CI, toolchain and runtime files), with the file that shows each: a range
      stays a range, a version nothing proves is `unknown — searched: <files>`,
      and conflicting evidence is recorded with both sides, never resolved
      silently.
- [ ] **00.3** (agent) Run baseline build/test/lint commands and confirm or
      correct the plan's §2 Verification-commands table, or record exact
      blockers and the command output needed to reproduce them.
- [ ] **00.4** (agent) Research current best practices for the detected
      language/framework/runtime/testing stack at the versions 00.2 found,
      using official or primary sources in this order: the language, framework,
      runtime and tooling docs for the target version; the platform or host
      references; the project's own conventions; then reputable publications
      and maintainer notes. Use community sources only for pitfalls the official
      docs miss, and label them. Record each source's version, revision or date,
      and say when it does not match the target; never apply a pattern the
      target version cannot run. Record only findings that affect this plan.
- [ ] **00.5** (agent) Research APIs, libraries, providers, or standards this
      plan depends on, with the same source order; record links, versions, and
      date-sensitive notes. When web access or the needed docs are unavailable,
      or the user limited research, say so once, use local docs, keep each claim
      that rests on memory alone unverified with the check that would settle
      it, and never write "verified" for a source that was not read.
- [ ] **00.6** (agent) Discover existing capabilities before building any. Run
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
- [ ] **00.7** (agent) Set up only approved local tooling/config needed before
      coding — approved means confirmed by the user or already allowed by
      project config; the `adopt` classification from 00.6 is a recommendation,
      not approval. Installing anything that adds credentials, network-reachable
      services (e.g. MCP servers), or repo-config permission grants needs a
      human-owned box mirrored into `docs/plans/desk/manual-actions.md`. Record
      install/config/provenance; never commit secrets; keep security-sensitive
      permissions out of repo config unless narrowly justified.
- [ ] **00.8** (agent) Bake adopted findings into the plan: update the §2
      Verification-commands table, §6 cross-cutting principles, §7 gates,
      subject boxes, §4 decisions, and
      `docs/plans/desk/lessons.md` as needed. Inventory the doc surfaces this plan
      will touch — user- and developer-facing alike (full scope in §6.16) — so
      later subjects update them in
      the same checkpoint as the change (§6.16). Research that changes no plan
      artefact is not complete; either bake in the finding or record why it was
      rejected/deferred. End with an implementation-readiness summary.
- [ ] **00.9** (agent) Targeted pre-mortem for subject 01 (single-instance lease across the rename in both launch orders, settings carry-over from a portable install outside the repo, the old tracking-restore marker, run location outside the AddOns junction, rollback to the old app) recorded in docs/plans/desk/pre-mortem.md with Plan refs on 01 boxes; §6.23 switched back on.

## Readiness notes for this plan

- Desk is C#/.NET 10 WinForms (WoWWindowKit). 00.2 records its target framework, nullable setting, warnings-as-errors, test entry points (SelfTest.cs, SwapTests.cs, test.ps1, smoke-test.ps1) and where its settings, logs and restore marker live.
- 00.5 checks the display APIs on Forever (GetPhysicalScreenSize, GetScreenWidth/Height, DISPLAY_SIZE_CHANGED, UI_SCALE_CHANGED, the gxWindowedResolution and gxMaximize CVars) against the forever UI source, and how WoW writes SavedVariables (when, file layout) for Desk to read.
- 00.6 looks for existing tools: git subtree availability, a Lua table reader for .NET (or a small own one), and prior art for reading WTF SavedVariables.
- 00.8 copies the Forever API standard (S-1..S-8) into docs/design-notes.md.

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded
- [ ] Verdict is `CLOSE`

## Progress log
