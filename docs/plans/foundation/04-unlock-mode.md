# 04 — Unlock mode

## Goal
One unlock mode for every HaploBox element (concept "UI - unlocked.webp"): show movers, drag, snap to grid and to other elements, nudge, reset; positions saved per element in the active profile. Modules register their elements with save/load/reset callbacks. Blocked in combat.

## Integration analysis
Existing: three saved HUD positions, each with its own drag code and format: the team frame (partyPos, top-left corner in the frame's own scale; a drag bar with Lock, Send team and gear; row and TEAM-line drag; a resize corner writing teamW/teamRowH or the Mini Heal sizes; the teamLocked setting), the Lead button (leadPos centre, Shift-drag) and the buff/debuff windows (auraPos screen fractions, title drag gated by teamLocked). Layout sharing sends partyPos and auraPos, so the formats stay. The settings and Spell Macros windows are transient dialogs and keep their title drag (codex #58). Blizzard Edit Mode: Forever has it, but addon frames need LibEditMode (third party, hooks Edit Mode, taint-prone): rejected for an own unlock mode, as EllesmereUI does (ideas only). Owner decisions 2026-12-02: unlock mode is the only way to move HaploBox HUD frames; only HaploBox frames now (Blizzard frames come with the subjects that replace them); the team frame keeps a slim strip with Send team and the gear (no drag, no Lock). Contract: HB.Unlock.Register(id, { title, frame, place(left, top) in UIParent units, reset, preview(on), resize = { start, drag, stop, cancel } }); modules register when they start. Combat: refuses to open; combat start closes and cancels a running drag (no place) or resize (sizes back, layout after combat) (codex #58).

## Boxes
- [x] **04.1** (agent) Integration analysis and the element registration contract; decide Blizzard Edit Mode integration (LibEditMode or own code, Forever Edit Mode in the forever UI source) vs an own unlock mode (D009).
- [x] **04.2** (agent) Unlock mode with movers, grid, snapping, nudge and reset, styled with the kit; HaploBox frames anchor only to UIParent or HaploBox frames (S-2); combat-safe (refuses in combat, finishes on PLAYER_REGEN_ENABLED); tests.
- [x] **04.3** (agent) Team frame, lead button and other existing movable HaploBox frames registered; their old move code removed without behaviour loss; tests.
- [x] **04.4** (agent) README unlock mode section; /hb unlock and a key binding.
- [x] **04.5** (product-owner) In game: move, snap and reset every element; positions survive /reload.

## Hindsight checkpoint

Captain Hindsight, 2026-12-02:
- Keep: one registration contract with each element keeping its own saved format (layout sharing untouched); drop-only commits; one snap search for drops and guides; combat refusal plus gesture cancel and release guards.
- Fix before closing: none. Owner asks (hold repeat, guides, speed-up) shipped with tests and were checked in game.
- Record: owner decisions in the Integration analysis (unlock only, HaploBox frames only, strip keeps Send team); lesson: WoW sends one OnKeyDown per press, so a held key needs its own repeat timer; docs/unlocked.png is stale and unlinked (re-render when unlock mode gets a screenshot).
- Risk: guide lines and snapping are checked on the owner's resolution only; Blizzard frames are not covered until the subjects that replace them register movers.
- Verdict: CLOSE.
> Run after all boxes are complete, before marking the subject DONE in §5, with the plan's Captain Hindsight prompt. Sections: Keep; Fix before closing; Record; Risk; Verdict.

- [x] Captain Hindsight review recorded
- [x] Verdict is `CLOSE`

## Progress log
> One line per slice: date · slice number · box IDs · what shipped · how verified · checkpoint commit/push status.
- 2026-12-02 · slice 1 · 04.1-04.4 · Unlock.lua (grid, movers, snap to grid/frames/centre, nudge, right-click reset, Reset all, banner with Grid/Snap/Done, Esc, combat close with gesture cancel), team frame/Lead/aura windows registered with their own formats, old drags and teamLocked removed, strip keeps Send team + gear, /hb unlock, /hb frame unlock|lock, key binding, Look page action, README · 383/383; mutations (drag cancel, resize cancel, snap to frames, combat close) each fail tests · docs/unlocked.png shows the old bar: no longer linked from the README, re-render with docs/render_docs.py when unlock mode gets a screenshot · AGREE codex #63 · pushed 4287b94
- 2026-12-02 · slice 2 · 04.5 feedback · Owner: all works; asked for held arrow keys to keep moving and Edit Mode style guide lines. Held key repeats after 0.35 s every 0.04 s (Shift read each step, at most 5 steps per frame, ends on key up, drag, selection change, close; none in combat); while dragging, faint edge lines and red lines where the drop lines up, from the same snap search as the drop (shared edge, not the corner); none under lockdown · 388/388 · AGREE codex #65 · pushed dd292b4
- 2026-12-02 · slice 3 · 04.5 feedback · Owner: hold works, guides good, no Lua errors; asked held arrows to speed up slightly after 2 s: repeats move 3 after 2 s held (Shift stays 10), a new press starts slow · AGREE codex #67 · pushed 2db0e6f
- 2026-12-02 · slice 4 · 04.5 · Owner in game after 2db0e6f: "good" (move, snap, guides, nudge with hold and speed-up, reset, positions after /reload, Send team, no Lua errors) · subject closed
