# 07 - Action Bars

## Goal
HaploBox action bars on the game's secure action buttons: the same action slots and key bindings as Blizzard's bars (nothing copied or moved), paging (stance, stealth, forms), stance and pet bars, cooldowns, counts, range and usable colours, keybind text; per-profile layout (how many bars, buttons per row, size, which bars show on followers) placed in unlock mode; Blizzard's bars hidden while the part is on.

## Integration analysis
- Owner, 2026-12-05: behaviour follows Bartender4 ("used ... for ages ... no need to reinvent the wheel"). Bartender4 is "All rights reserved": ideas only, no code.
- Existing: no action bar, binding or action slot code. Reuse: HB.Unlock (one element per bar), Profiles layout keys (per profile, per window), Kit.HideBlizzard (D004) for Blizzard's bars, Style (borders, fonts), HB.AfterCombat for deferred binding and attribute work, the module/settings registry.
- Behaviour to copy from Bartender4: bars 1-10 on Blizzard's action slots (bar 1 paged; bars 2-10 fixed pages; the six extra bars on Blizzard's pages 6, 5, 3, 4, 13, 14, 15), keys taken from Blizzard's binding names and re-set as override click bindings on UPDATE_BINDINGS, the page driver (possess/override first, bonus bars, prowl), stance and pet bars from Blizzard's own button templates, button lock with Shift to drag, Blizzard's bars reparented to a hidden frame.
- Do not duplicate: one button builder for every action bar, one binding owner routine, one display updater keyed by slot.
- Integration point: a new switchable module ActionBars.lua (default off), files added to the TOC after UnitKit.
- Fit: Frames plan D004, D006 (no libraries: no LibActionButton).
- Risks: pre-mortem.md subject 07, PM-1..PM-5.

## Boxes
- [x] **07.0** (agent) Pre-mortem on owning the action bars (taint, paging, bindings, slots); PM-* records. (pre-mortem.md, subject 07: PM-1..PM-5, proceed with guardrails)
- [x] **07.1** (agent) Test stubs (bindings, action slots, C_ActionBar, cursor). Bar builder on `ActionBarButtonTemplate`/`SecureActionButtonTemplate` with paging by a state driver (vehicle, override, possess, bonus bars 1-4 to pages 7-10, `[form:N]` clauses); main bar plus the six extra bars on Blizzard's action pages (6, 5, 3, 4, 13, 14, 15); keys as override bindings on one owner frame, read from Blizzard's binding names (`ACTIONBUTTON`, `MULTIACTIONBAR1-7`), set out of combat.
- [ ] **07.2** (agent) Stance and pet bars (secure `type="pet"`; stance through the path 07.0 settles); cooldown, count, range and usable display from C_ActionBar (secret-safe, never reading a button's action in combat); keybind text.
- [ ] **07.3** (product-owner) In game with Blizzard's bars still shown: HaploBox bars show the same actions, page with forms and stealth, and key bindings press the HaploBox buttons; no blocked-action message.
- [ ] **07.4** (agent) Blizzard's bars (MainActionBar, MultiBar*, StanceBar, PetActionBar) hidden while on (D004); options and unlock placement; per-profile layout.
- [ ] **07.5** (product-owner) In a dungeon: bars, paging, pet and stance bars work in combat; switching the part off and /reload brings Blizzard's back.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.

- 2026-12-06, slice 1, 07.0 07.1: ActionBars.lua (part off by default): main bar (IDs 1-12, useparent-actionpage, page driver with vehicle, override and temporary-form states, each read in the snippet from its own game index, then bar:2-6, druid prowl page 8, bonusbar 1-4 to pages 7-10) and the seven extra bars on pages 6, 5, 3, 4, 13, 14, 15 (ID 0, absolute slots); keys as override clicks from the game's binding names, again on UPDATE_BINDINGS and after combat; display taken forward from 07.2 (icon, count, cooldown object, range and usable tint, check, key text; hidden values never tested); drag out of combat with Shift or unlocked; per-bar switches and unlock elements taken forward from 07.4. Stubs: action slots, bindings, override bindings, macro-condition driver, the client's slot rule, ActionButtonTemplate children. 14 tests (review round 1 added: template-owned bar field kept clear, count passed on untested, preview bars take no keys and a combat close hides them after combat, possession has no page of its own and paging goes on under it; round 2: buttons keep the template's 45 size scaled to the 36 tile); mutation checks on paging ID, vehicle order, druid-only prowl, combat deferral, binding release, secret guard and drag lock all fail the suite. python tests/run.py: 1054/1054, lint 0 warnings.
