# 04 - Window slots per role

## Goal
Team layouts that place each toon's window by role (leader main, healer where the owner wants it, others in companion slots), together with the addon layouts each slot size needs, so a follower window looks right at its size and the main window looks right at its size.

## Integration analysis

Carried from subject 03 review (codex #18): before anything routes windows, a preflight must check TeamView.Verified, a normalized roster without duplicate names, usable roles and a leader who is a member, and unique confirmed account-to-toon mappings; otherwise nothing moves.

TBD before 04.1: Desk profiles and slots today (settings.default.json: 5-man, 10-man), the addon's positions saved as screen fractions, profiles by role and the leader/main rule (Profiles.lua), EllesmereUI layout sets (ideas only), and what a swap does to a window that changes role on screen.

## Boxes
- [ ] **04.1** (product-owner) Brainstorm with the owner: which role goes in which slot, what happens on a swap (the healer stays put or moves), and what each slot size shows.
- [ ] **04.2** (agent) Desk places windows by role from 03's team data, with the owner's rules from 04.1; account hotkeys and swaps keep working; tests.
- [ ] **04.3** (agent) The addon picks a layout per window size (main or follower slot) on top of the profile by role; switching follows 02's detection; tests.
- [ ] **04.4** (agent) Docs for team layouts in README and desk/README.md.
- [ ] **04.5** (product-owner) Owner plays with layouts per role and confirms.

## Hindsight checkpoint
- [ ] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
