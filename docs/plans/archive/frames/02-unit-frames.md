# 02 - Player, Target, Target Of Target And Focus Frames

## Goal
HaploBox frames for the player, target, target of target and focus on the kit, in the HaploBox look, placed in unlock mode, with click-casting; Blizzard's frames hidden while the part is on and back after the part is switched off and /reload. Each frame can be switched off on its own.

## Integration analysis
- Existing code: the kit (UnitKit.lua: bars, painters, UnitButton with click-casting), Unlock.PlaceWindow and Unlock.Register for placement, the module registry for events and options, OptionEffects for setting changes, the LAYOUT validator for positions.
- Behaviour to keep: the game's frames untouched while the part is off (default off until the owner's check); click-casting on Blizzard's frames stays as it is.
- Reused: Kit.UnitButton, Kit.Bar, Kit.PaintHealth/PaintPower, S.Border, Unlock.PlaceWindow (corner positions as windows use). New shared helper: Kit.HideBlizzard (D004), for 03, 04, 06 and 07 too.
- Integration point: UnitFrames.lua, one module; the target of target depends on the target frame (Codex challenge #409: the game's target of target is a child of its target frame, so independent fallback is not offered).
- Vision fit: own frames (D001), every frame switchable (§6.18).
## Boxes
- [x] **02.1** (agent) Player and target frames: health, power, name, level, classification, combat and rest marks, raid target icon; right-click menu as Blizzard's.
- [x] **02.2** (agent) Target of target and focus frames; Blizzard's four frames hidden while on (00.4 path), never in combat.
- [x] **02.3** (agent) Options and unlock placement; every frame switchable; cold-load coverage.
- [x] **02.4** (product-owner) In game: the four frames show the right units in and out of combat, the menus work, click-casting works, no blocked-action message; switching the part off and /reload brings Blizzard's back. Owner 2026-12-06: yes to all; switching the part off on the hunter kept asking for a reload, fixed in 04632f4 (parts on or off belong to the toon, owner's choice).

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

## Captain Hindsight (2026-12-06)
**Keep:** player, target, target-of-target and focus frames on the kit; the game's frames hidden with Kit.HideBlizzard as D004 says (out of combat: events unregistered, reparented to a hidden frame, never the Edit Mode Hide), so Edit Mode cannot bring them back; part off and /reload gives them back. Frames that a live switch or state shows and hides again (party and raid containers, the game's action bars) use Kit.ParkBlizzard instead (D009).
**Fix before closing:** none left. The owner's part-off check on the hunter exposed a reload notice that never cleared (a profile switch shortly after login moved the part switch into another profile); fixed in 04632f4, parts on or off now belong to the toon (owner's choice).
**Record:** CH-MISS-1 (below, pre-mortem.md); no pre-mortem ran for this subject.
**Risk:** none beyond the gate's play check.
**Verdict:** CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-05 · slice 1 · 02.1-02.3 · UnitFrames.lua (module unitframes, default off until 02.4), four frames on the kit, per-frame switches, target of target needs the target frame, Kit.HideBlizzard (combat and Edit Mode deferral, both rechecked), unlock elements and corner positions, Options section, OptionEffects · tests/test_unit_frames.lua (16 cases: off, on, repaint, secret health, four target/ToT states, per frame, combat, Edit Mode, combat+Edit Mode, direct kit deferral, unlock preview, click-casting); cold-load covers the new part · python tests/run.py lint 0, 976/976; mutation of the deferral recheck fails the direct kit test · docs: README part row, section and click-casting line; code-rules Kit row · checkpoint pending review
- 2026-12-05 · slice 2 · 02.1-02.3 · owner in game: "the unit frames look very bad", wants the layout of their former unit frames in the HaploBox theme. Rebuilt: portrait (3D, 2D fallback) on the outer side, health bar with name and "value pct", power bar with "level pct" and value (big frames), small ToT/focus with portrait, name and value; leader crown, raid icon, combat/rest; new defaults (player CENTER -300,-180, target 300,-180, ToT 350,-140, focus -300,-60). Kit.PaintValue (game number formatting for hidden values), Kit.Portrait/PaintPortrait; Kit.PaintHealth text optional (team rows unchanged) · tests updated · checkpoint pending review
- 2026-12-05 · slice 3 · 02.1-02.3 · owner in game: progress, but "they sometimes don't load the target" and "still look quite bad": green health, class colour on the power bar, font colour. Target paint: a watched frame is shown by the game after PLAYER_TARGET_CHANGED, so frames now paint (and face) on OnShow. Colours: health green, players' power bar class colour, others the power colour; texts white with a shadow · tests: OnShow paint, colours · checkpoint pending review
- 2026-12-05 · slice 4 · 02.1-02.3 · owner: "much much better", colours still too bright, borders a pixel or two thicker, shadow on/off (Masque Umbra-like feel, ideas only). Dark/Bright bar tone (default Dark), 2 px frame border (S.Border thick), soft outer shadow rings (S.Shadow) round frames, icons and resource bars, text shadow (S.TextShadow); ufBarTone, ufShadow, ufTextShadow apply at once · tests: tone, border width, shadows on/off live; mutation (no frame shadow) fails · checkpoint pending review
- 2026-12-06, 02.4: owner checked in game: yes to all; switching the part off on the hunter kept asking for a reload, fixed in 04632f4 (parts on or off belong to the toon, owner's choice).
- 2026-12-06, close-out: touched-files sweep (no dead export, lint 0 warnings), Captain Hindsight CLOSE; python tests/run.py 1120/1120 at 558944d (no code changed since).
