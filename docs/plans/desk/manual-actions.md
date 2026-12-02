# Manual actions (Desk plan)

| Box ID | Owner | Action | Source subject | Status | Deferral rationale |
|---|---|---|---|---|---|
| 01.5 | product-owner | Install HaploBox Desk, play a session with it instead of WoWWindowKit, confirm layouts, hotkeys, mouse focus and restore on exit | 01 | DONE | Owner 2026-12-02: "works well!" |
| 01.7 | product-owner | Confirm archiving github.com/David-c0degeek/WoWWindowKit | 01 | DONE | Owner 2026-12-02: "Archive it now"; archived |
| 02.1 | product-owner | Show how the game reports window size: run the probe or swap toons with Desk and watch the profile messages | 02 | DONE | Owner 2026-12-02: profile switches on each swap (screenshots) |
| 03.4 | product-owner | Check Desk shows the right names and roles for all five toons | 03 | DONE | Owner 2026-12-02: screenshot, names, roles and leader right |
| 04.1 | product-owner | Brainstorm window slots per role | 04 | DONE | Owner 2026-12-02: by role; plain swap; minimal follower windows |
| 04.5 | product-owner | Play with layouts per role and confirm | 04 | DONE | Owner 2026-12-02: "approved, all good" |
| G.1 | product-owner | Play the branch in game with Desk and confirm no regression | gate | DONE | Owner 2026-12-02 played with Desk all evening (role layouts "approved, all good"); addon code unchanged in this plan apart from README text and one test |
| G.2 | agent (needs the owner to close Desk) | Run desk/smoke-test.ps1 and the four desktop test groups with Desk and WoWWindowKit closed | 01 | DONE | 2026-12-02, Desk and WoW closed: full desk/test.ps1 298 checks, 0 groups skipped; smoke-test.ps1 passed after two script fixes (see subject 03 log) |
| G.3 | agent (needs an unlocked desktop with Desk closed) | Re-run desk/smoke-test.ps1 with the no-game seeded settings | 03 | DONE | 2026-12-02 18:54 UTC, Desk closed, desktop unlocked: smoke-test.ps1 passed with the no-game seed; full desk/test.ps1 317 checks, 0 groups skipped |
