# 07 - Action Bars

## Goal
HaploBox action bars on the game's secure action buttons: the same action slots and key bindings as Blizzard's bars (nothing copied or moved), paging (stance, stealth, forms), stance and pet bars, cooldowns, counts, range and usable colours, keybind text; per-profile layout (how many bars, buttons per row, size, which bars show on followers) placed in unlock mode; Blizzard's bars hidden while the part is on.

## Integration analysis
To be completed before the first box (seeds from 00):
- Unlock.lua, Profiles (per-profile layout), SpellMacros (spellbook reading), Style.

## Boxes
- [ ] **07.0** (agent) Pre-mortem on owning the action bars (taint, paging, bindings, slots); PM-* records.
- [ ] **07.1** (agent) Bar builder on secure action buttons with paging by state driver; main bar plus the extra bars mapped to Blizzard's action slots and binding names.
- [ ] **07.2** (agent) Stance and pet bars; cooldown, count, range and usable display; keybind text.
- [ ] **07.3** (product-owner) In game with Blizzard's bars still shown: HaploBox bars show the same actions, page with forms and stealth, and key bindings press the HaploBox buttons; no blocked-action message.
- [ ] **07.4** (agent) Blizzard's bars hidden while on (00.4 path); options and unlock placement; per-profile layout.
- [ ] **07.5** (product-owner) In a dungeon: bars, paging, pet and stance bars work in combat; switching the part off and /reload brings Blizzard's back.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
