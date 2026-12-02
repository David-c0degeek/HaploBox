# 01 - WoWWindowKit moves in as HaploBox Desk

## Goal
WoWWindowKit becomes HaploBox Desk in `desk/` of this repository, with its commit history, building and passing its tests from there. The owner switches from the old app to Desk without losing settings, layouts or hotkeys, and the old GitHub repository points here and is archived.

## Integration analysis

TBD before 01.1 (and after the 00.9 pre-mortem): what in WoWWindowKit carries a name (namespace, assembly, exe, mutex, IPC window, tray text, log and settings file names, shortcuts, Settings.cmd/Controls.cmd), what must keep working unchanged (threads, locks, swap queue, tracking repair), where the owner runs it today and from which folder, and how desk/ sits inside the addon folder the game loads (source only there; the exe runs from its install folder). Evidence so far: Program.cs:28,58 (single-instance mutex Local\WoWWindowKit.1C825122, held for the app lifetime); AppSettings.cs:36 (settings beside the exe, AppContext.BaseDirectory).

## Boxes
- [ ] **01.1** (agent) WoWWindowKit's history is in this repository under `desk/` (git subtree, no squash): the old main commit (8904051) is an ancestor and the tree under desk/ equals its tree; it builds and tests there unchanged; root .gitignore keeps bin/obj/dist/artifacts out; build and clean scripts write only inside desk/ or a scratch folder; the game still loads HaploBox clean (checked independently of the Desk build). Desk's source lives in desk/, but the published exe and its portable settings live outside the repo and outside the AddOns junction (install folder chosen in 01.3, documented).
- [ ] **01.2** (agent) Renamed to HaploBox Desk: project, namespace, exe, single-instance names, tray and window texts, docs and scripts; the policy section (no input broadcasting, no automation) kept word for word in meaning.
- [ ] **01.3** (agent) Moving from the old app is safe in both launch orders and on rollback:
      - Single instance: Desk also holds WoWWindowKit's own single-instance mutex (Local\WoWWindowKit.1C825122, initial ownership, for its lifetime) as a compatibility lease, so an old app started after Desk refuses as it does today, and Desk started after the old app refuses and says why. Tests for both orders.
      - Settings: Desk runs from its own install folder (outside the repo and the AddOns junction). When it has no settings.json, it finds the old portable install (the folder the owner names, or the old shortcut's target), validates the old settings.json, and copies it once by writing a temporary file and renaming it; the old file is never changed. Tests: missing, invalid, already-migrated.
      - Tracking marker: Desk repairs from its own window-tracking.restore as today. It reads the old install's marker only while it holds the lease (so the old app is not running), restores Windows' values from it, and only after a successful restore renames it to window-tracking.restore.migrated, so neither app applies a stale marker later; if the restore or the rename fails, the old marker stays as it is and Desk leaves tracking off for that run (as it does today when its marker cannot be handled). Desk never starts tracking while two unresolved markers exist. Tests for success, failed restore and failed rename.
      - Shortcuts: Desk's installer adds HaploBox Desk shortcuts and renames the old WoWWindowKit.lnk to "WoWWindowKit (old).lnk" (not deleted) until the owner accepts Desk in 01.5; the guide says how to repin the taskbar.
      - Legacy launches: while Desk holds the lease, Desk also answers the old control window name, but only for "show controls", "show settings" and "tray"; a legacy "--exit" (or any other command) does not stop Desk, and Desk says so in the tray. Tests.
      - Rollback: the old app still starts from its own folder with its own untouched settings once Desk has exited.
- [ ] **01.4** (agent) Docs: README (repo root) gains a HaploBox Desk section; desk/README.md is Desk's guide; roadmap and compliance mention Desk.
- [ ] **01.5** (product-owner) Owner installs Desk (shortcut), plays a session with it instead of WoWWindowKit and confirms layouts, hotkeys, mouse focus and restore on exit.
- [ ] **01.6** (agent) After 01.5 and once the HaploBox repository with desk/ is pushed and reachable, the old WoWWindowKit repository's README points to HaploBox Desk (one commit there, the only edit to that repository).
- [ ] **01.7** (product-owner) Owner confirms archiving github.com/David-c0degeek/WoWWindowKit, then it is archived (by the owner, or by the agent with gh after that confirmation).

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
