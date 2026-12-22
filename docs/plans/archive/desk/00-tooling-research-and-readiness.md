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
      human-owned box mirrored into `docs/plans/archive/desk/manual-actions.md`. Record
      install/config/provenance; never commit secrets; keep security-sensitive
      permissions out of repo config unless narrowly justified.
- [x] **00.8** (agent) Bake adopted findings into the plan: update the §2
      Verification-commands table, §6 cross-cutting principles, §7 gates,
      subject boxes, §4 decisions, and
      `docs/plans/archive/desk/lessons.md` as needed. Inventory the doc surfaces this plan
      will touch — user- and developer-facing alike (full scope in §6.16) — so
      later subjects update them in
      the same checkpoint as the change (§6.16). Research that changes no plan
      artefact is not complete; either bake in the finding or record why it was
      rejected/deferred. End with an implementation-readiness summary.
- [x] **00.9** (agent) Targeted pre-mortem for subject 01 (single-instance lease across the rename in both launch orders, settings carry-over from a portable install outside the repo, the old tracking-restore marker, run location outside the AddOns junction, rollback to the old app) recorded in docs/plans/archive/desk/pre-mortem.md with Plan refs on 01 boxes; §6.23 switched back on.

## Readiness notes for this plan

- Desk is C#/.NET 10 WinForms (WoWWindowKit). 00.2 records its target framework, nullable setting, warnings-as-errors, test entry points (SelfTest.cs, SwapTests.cs, test.ps1, smoke-test.ps1) and where its settings, logs and restore marker live.
- 00.5 checks the display APIs on Forever (GetPhysicalScreenSize, GetScreenWidth/Height, DISPLAY_SIZE_CHANGED, UI_SCALE_CHANGED, the gxWindowedResolution and gxMaximize CVars) against the forever UI source, and how WoW writes SavedVariables (when, file layout) for Desk to read.
- 00.6 looks for existing tools: git subtree availability, a Lua table reader for .NET (or a small own one), and prior art for reading WTF SavedVariables.
- 00.8 copies the Forever API standard (S-1..S-8) into docs/design-notes.md.

## Findings (2026-12-02)

### 00.1 Constraints
docs/compliance.md and Desk's own README: no input broadcasting, no automation, no key or click sent to a client; Desk only arranges windows and moves focus. Program rules in docs/roadmap.md (modular, KISS/DRY, licence-clean, Forever only, pair-programmed). Owner decisions: D001-D003 here; roadmap P001-P009. Direction: Desk is the desktop half of HaploBox; the addon stays the in-game half; they share data only through files (the game gives addons no other channel).

### 00.2 Inventory and prior art
| Stack | Target | Evidence |
|---|---|---|
| Addon | Lua 5.1, Interface 16001 | HaploBox.toc; tests/run.py (lupa) |
| Desk | C# .NET 10, net10.0-windows, WinForms, Nullable enable, ImplicitUsings, version 1.0.12 | src/WoWWindowKit/WoWWindowKit.csproj |
| Desk SDK | 10.0.403 | `dotnet --list-sdks` |
| Desk tests | in-process self-test (`--self-test [groups]`, SelfTest.cs, SwapTests.cs) via test.ps1; smoke-test.ps1 drives the real exe | test.ps1, smoke-test.ps1 |
| Desk publish | build.ps1 (single-file publish to dist/, writes Start 5-man/10-man.cmd, Settings.cmd, Controls.cmd) | build.ps1 |
| Desk install | install-shortcut.ps1 (WoWWindowKit.lnk in Start and Desktop) | install-shortcut.ps1 |

Names to change in 01.2: namespace WoWWindowKit, assembly/exe, InstanceMutexName Local\WoWWindowKit.1C825122 and ControlWindowName (Program.cs), the copy of the mutex name in smoke-test.ps1 (test.ps1 checks they agree), tray/window texts, WoWWindowKit.lnk, generated .cmd files, docs. Settings and the tracking marker live beside the exe (AppSettings.FilePath = AppContext.BaseDirectory/settings.json; WindowTracking marker window-tracking.restore). The owner runs the app from D:/repos/WoWWindowKit/dist (settings.json, settings.json.bak, window-tracking.restore "0 0 30", app.log there; older exes kept as WoWWindowKit.previous-*.exe).
Addon prior art for 02: Profiles.lua:61-68 (mainWindowWidth threshold against GetPhysicalScreenSize), :202 (DISPLAY_SIZE_CHANGED registered), :401 (width saved). For 03: HaploBoxTeam SavedVariable (HaploBox.toc:6; Core.lua:120,140,453-474).

### 00.3 Baseline
- Addon: `python tests/run.py` 430/430 (2026-12-02, c11d0a8).
- Desk: `powershell -NoProfile -ExecutionPolicy Bypass -File test.ps1` in D:/repos/WoWWindowKit: exit 0, "SUCCESS: 233 checks passed; 4 test groups skipped" (the live-session groups skip while the owner's app runs). smoke-test.ps1 refuses while the app runs (by design) and is run only with the owner's app closed.
- §2 Desk rows: Build = `dotnet build desk/src/<project>.csproj -c Release` (inside test.ps1); Test = `desk/test.ps1`; Smoke = `desk/smoke-test.ps1` with the live app closed; Lint = no new build warnings.

### 00.4 Practice notes
Primary sources (read 2026-12-02):
- Mutex constructor, .NET 10: https://learn.microsoft.com/en-us/dotnet/api/system.threading.mutex.-ctor?view=net-10.0 — `initiallyOwned` takes ownership only when this call creates the mutex (`createdNew` true); a "Local\\" name is per session. Basis for the lease in 01.3 (Desk creates or fails on each name; it never assumes ownership of an existing one).
- Single-file deployment, .NET: https://learn.microsoft.com/en-us/dotnet/core/deploying/single-file/overview — `AppContext.BaseDirectory` is the folder of the single-file exe, so settings beside the exe follow the install folder; framework-dependent vs self-contained as in build.ps1.
- git merge-base --is-ancestor: https://git-scm.com/docs/git-merge-base — exit 0 proves 8904051 is an ancestor after the subtree add (01.1 check).
- git subtree: https://manpages.debian.org/testing/git-man/git-subtree.1.en.html (contrib/subtree/git-subtree.adoc) — `git subtree add --prefix=desk <repo> main` without --squash merges the full history; local git version 2.56.0.windows.3.
.NET 10 WinForms: keep PerMonitorV2 DPI and the explicit dark mode already in Program.cs; single-file publish stays framework-dependent by default (build.ps1 -Portable for self-contained). git subtree (bundled with Git for Windows, `git subtree` available) keeps history without submodules; no squash so 8904051 stays an ancestor.

### 00.5 APIs
- GetPhysicalScreenSize is what Blizzard's PixelUtil and installed addons (Details DFPixelUtil, Leatrix Plus, Leatrix Maps, ForeverDungeonJournal) use for pixel-perfect sizing, which points to the client's render size, not the monitor, but no source states it for a windowed client: 02.1 settles it in game. DISPLAY_SIZE_CHANGED and UI_SCALE_CHANGED are the resize events (forever UI source: CompactRaidFrameManager, Wardrobe, ArtifactUI). Probe for 02.1: `/run local w,h=GetPhysicalScreenSize() print(w, h, GetScreenWidth(), GetScreenHeight(), GetCVar("gxWindowedResolution"), GetCVar("gxMaximize"))`.
- SavedVariables are written by the client at logout and /reload only, one file per WTF account (WTF/Account/<ACCOUNT>/SavedVariables/HaploBox.lua) and per character for SavedVariablesPerCharacter; Desk reads them only.

### 00.6 Capability discovery
Rungs: (1) loaded: pair-programming, pre-mortem, captain-hindsight in use; jcodemunch for C# symbol lookups (adopt). (2) installed skill dirs: nothing for WinForms or WTF parsing. (3) plugin registry: nothing to add. (4) live MCP: same as the Foundation plan. (5) web search 2026-12-02 "C# .NET parser WoW SavedVariables Lua table": candidates LsonLib (pure C# Lua data parser, Stack Overflow post, maintenance unknown), EsoData.NET 0.3.1 (nuget.org/packages/EsoData.NET, .NET 10, ESO-focused, read-only), LuaTableToCSharp 1.0.3 (nuget.org/packages/LuaTableToCSharp, little documentation), LuaInterface/NLua (embed a Lua interpreter), and a Python reference parser for WoW SavedVariables (gist.github.com/Meorawr/f039a051afe5744c3843323a6c1cc699) plus luadata (docs.rs/crate/luadata, Rust) for the implicit/explicit integer-key array forms. Classified: LsonLib, LuaTableToCSharp defer (unknown maintenance, third-party code for a ~200-line need); EsoData.NET reject (other game's format); NLua/LuaInterface reject (runs code). Decision for 03: a small own reader for plain Lua tables with limits (reject full Lua engines such as MoonSharp/NLua: they run code, and Desk must never run code from a file).

### 00.7 Setup
Nothing installed. .NET SDK and git subtree already present.

### 00.8 Baked in
§2 Desk verification rows confirmed (above); Forever API standard S-1..S-8 copied into docs/design-notes.md ("Forever API standard") so it outlives plan folders; §6.25 points there. Doc surfaces this plan touches: README.md (Desk section), desk/README.md, docs/roadmap.md, docs/compliance.md, docs/design-notes.md.

### 00.9 Pre-mortem
docs/plans/archive/desk/pre-mortem.md: PM-1 old shortcuts keep starting the old app, PM-2 silent default settings on first start, PM-3 test guards after the rename. Verdict PROCEED WITH GUARDRAILS; guardrails sit in 01.3 (lease, discovery, shortcuts, test guards). §6.23 on.

### Readiness summary
Baselines green (addon 430/430, Desk 233 pass, 4 live groups skipped). Adopted: git subtree, jcodemunch, own Lua table reader (03). Deferred/rejected: Lua engines in Desk. Commands: `python tests/run.py`; `desk/test.ps1`; `desk/smoke-test.ps1` with the live app closed. Risks: PM-1..3; main window detection unproven until 02.1.

## Hindsight checkpoint
- [x] Captain Hindsight review recorded
- [x] Verdict is `CLOSE`

Captain Hindsight, 2026-12-02:
- Keep: baselines run on both halves; the pre-mortem landed before any move; S-1..S-8 now live in docs/design-notes.md.
- Fix before closing: none.
- Record: lesson on shell quoting (below); 02.1's probe command is in 00.5.
- Risk: GetPhysicalScreenSize on a windowed client is still inference until 02.1; smoke-test.ps1 not run (owner's app live).
- Verdict: CLOSE.

## Progress log
- 2026-12-02 · slice 1 · 00.1-00.9 · readiness: inventory, baselines (addon 430/430; Desk 233 pass, 4 skipped live), API notes, capability discovery, pre-mortem PM-1..3, Forever standard copied to design-notes · AGREE codex #5
