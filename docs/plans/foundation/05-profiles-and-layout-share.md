# 05 — Profiles and layout share

## Goal
Named profiles holding all HaploBox settings and positions, with copy, reset and import/export strings. The existing leader layout share is extended to layout fields of a profile: the leader sends an explicit allowlist projection (layout and look fields only, as Share.lua's allowlist does today), never personal settings; followers accept or not, with undo. The first profile is created from the current settings so nothing changes for the owner.

## Integration analysis
- Existing: settings are flat in HaploBoxDB (account-wide), HB.db points at it with every default merged (Core ADDON_LOADED); HaploBoxTeam holds leader, order and roles. Share.lua sends a fixed allowlist (positions as screen fractions, sizes, show flags, hot and buff names) with accept, undo (uiBackup) and per-sender ids (shareNewest, shareLastId).
- Preserve: every feature keeps reading HB.db; module start order (settings, then modules, then options); the share wire (v1) byte for byte; rollback to v0.9.0 reads the flat values.
- Chosen: Profiles.lua (core, after Core.lua). HaploBoxDB itself is the profile Default; other profiles are tables in HaploBoxDB.profiles; HB.db points at the profile in use. Account things (share ids, class cache, spell macros, learned node names, profile picks and role assignments, main window width) stay in HaploBoxDB and every profile reads and writes them there (a metatable on non-Default profiles). The profile is chosen in ADDON_LOADED before Style.Apply and the modules; later switches redraw everything and say when parts need a reload.
- Reused: SetOption's checks moved into HB.CheckOption (used by the profile schema); module switches stay profile values; Share's apply, snapshot and undo unchanged (they write HB.db, so the profile in use).
- Not duplicated: no second settings store per feature; no library for strings (D014).
- Owner decisions: D012 (profiles by role with own pick; leader profile when leading or in the main window; share sends today's set, confirmed 2026-12-02), D013 (minimap wish, next plan).

## Boxes
- [x] **05.1** (agent) Brainstorm with the owner first: multibox layouts per role (minimal follower UI with no clutter such as quest display; a larger, easy-to-click party frame for healers; leader view), and whether profiles are assigned per role or per toon. Record the outcome in §4. Then integration analysis and data model (HaploBoxDB.profiles, active profile per character). First-profile compatibility decision recorded in §4: existing flat values stay intact (kept as, or copied into, the default profile), with rollback to v0.9.0 still reading them.
- [x] **05.2** (agent) Profiles: create, copy, rename, delete, reset, switch; import/export string (LibSerialize + LibDeflate, D009; plain values only, no secrets, S-4); tests including the first-run conversion keeps every value. Layout share tolerates a refused send (S-3): it tells the leader and lets them send again; no automatic replay.
- [ ] **05.3** (agent) Layout share sends an allowlist projection of the profile (layout/look fields and positions) with accept and undo; legacy wire contract kept for older peers, or a separately versioned path with an explicit fallback; mixed-party privacy as today. Tests: personal and unsupported settings are neither sent nor applied; undo restores the previous profile state; an old peer still gets today's share.
- [x] **05.4** (agent) README profiles section.
- [ ] **05.5** (product-owner) In game: switch profiles, share from the leader to the 4 followers, undo.

## Hindsight checkpoint
> Run after all boxes are complete, before marking the subject DONE in §5, with the plan's Captain Hindsight prompt. Sections: Keep; Fix before closing; Record; Risk; Verdict.

- [ ] Captain Hindsight review recorded
- [ ] Verdict is `CLOSE`

## Progress log
> One line per slice: date · slice number · box IDs · what shipped · how verified · checkpoint commit/push status.
- 2026-12-02 · slice 1 · 05.1, 05.2 (core) · Owner brainstorm recorded (D012, D013); plan agreed (codex #70). Profiles.lua: Default = saved settings, profiles table, account keys shared, choice pick > leader/main window > role > Default, switch out of combat only (waits), redraw and reload notice, new/rename/delete/reset/copy, assign, main window width, HB1 strings with schema checks and limits; /hb profile; HB.CheckOption from SetOption; Share skips a combat-queued share when the profile changed. Review fixes (codex #71): combat end runs the waiting switch from Core before the parts (no own PLAYER_REGEN_ENABLED), changed settings run HB.OptionEffects (split from SetOption) on switch, copy and reset, with the reload notice; b: values must be 0 or 1. Tests: 11 profile tests + 3 share tests; 403/403; mutations (share capture, account proxy, start at load, type check) each fail a test · AGREE codex #72 · pushed a5d1233
- 2026-12-02 · slice 2 · 05.2 (page), 05.3, 05.4 · Settings > Profiles: in use and why, this window's size, own pick, main window width, profile per role, new copy / rename / reset / delete (reset and delete ask twice), copy from (asks twice), export and import string, result line. 05.3: the share keeps today's v1 set (owner, D012) and writes the active profile; undo per profile; tested in slice 1. README "Profiles: one look per role" and /hb profile. Review fixes (codex #73): the confirm buttons remember what they act on (profile in use, copy source) and ask again when it changed, and disarm on hide; auto and list are reserved names. Tests: page test, second click after a switch, reserved names; page order; 405/405 · AGREE codex #74 · pushed de9337d
- 2026-12-02 · slice 3 · 05.2 · Owner: healer profile assigned to the healer works; asked about leading from tank or healer, chose leading profiles per role (D015): lead:tank, lead:healer, lead:dps ("same as Leader" when not set), used while leading or in the main window; assignments store Default explicitly. Test; README · 406/406 · pending review
