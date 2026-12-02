# 05 — Profiles and layout share

## Goal
Named profiles holding all HaploBox settings and positions, with copy, reset and import/export strings. The existing leader layout share is extended to layout fields of a profile: the leader sends an explicit allowlist projection (layout and look fields only, as Share.lua's allowlist does today), never personal settings; followers accept or not, with undo. The first profile is created from the current settings so nothing changes for the owner.

## Integration analysis
TBD before 05.1. Starting points: Share.lua (current layout share with accept, undo and checked whispers; Share.lua:244 group/leader checks); ellesmereui/core.md (profiles, import/export, per-module sync groups, backups); Myslot (Apache-2.0) export format ideas. Keep the PM-3 protocol rules.

## Boxes
- [ ] **05.1** (agent) Brainstorm with the owner first: multibox layouts per role (minimal follower UI with no clutter such as quest display; a larger, easy-to-click party frame for healers; leader view), and whether profiles are assigned per role or per toon. Record the outcome in §4. Then integration analysis and data model (HaploBoxDB.profiles, active profile per character). First-profile compatibility decision recorded in §4: existing flat values stay intact (kept as, or copied into, the default profile), with rollback to v0.9.0 still reading them.
- [ ] **05.2** (agent) Profiles: create, copy, rename, delete, reset, switch; import/export string (LibSerialize + LibDeflate, D009; plain values only, no secrets, S-4); tests including the first-run conversion keeps every value. Layout share tolerates a refused send (S-3): it tells the leader and lets them send again; no automatic replay.
- [ ] **05.3** (agent) Layout share sends an allowlist projection of the profile (layout/look fields and positions) with accept and undo; legacy wire contract kept for older peers, or a separately versioned path with an explicit fallback; mixed-party privacy as today. Tests: personal and unsupported settings are neither sent nor applied; undo restores the previous profile state; an old peer still gets today's share.
- [ ] **05.4** (agent) README profiles section.
- [ ] **05.5** (product-owner) In game: switch profiles, share from the leader to the 4 followers, undo.

## Hindsight checkpoint
> Run after all boxes are complete, before marking the subject DONE in §5, with the plan's Captain Hindsight prompt. Sections: Keep; Fix before closing; Record; Risk; Verdict.

- [ ] Captain Hindsight review recorded
- [ ] Verdict is `CLOSE`

## Progress log
> One line per slice: date · slice number · box IDs · what shipped · how verified · checkpoint commit/push status.
