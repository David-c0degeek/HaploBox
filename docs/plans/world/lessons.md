# Lessons (World plan run notes)

Append as they happen. Durable ones move to the roadmap's Program lessons at the gate.

- 2026-12-15 (00.8, review): an owner's conditional yes ("yes if an addon can do it and it's legal in game") is a condition to check per part, not a blanket approval: the box records a technical check (forever UI source) and a policy check (docs/compliance.md) before code, and the owner's live check after it; an unclear policy status waits for the owner.
- 2026-12-15 (02.6, cold-load test): code another part calls must not live in a part's own file: a switched-off part's file makes no frames, hooks or scripts at load, so a builder there fails for its callers or breaks that rule. The arrow builder and painter moved to Widgets.lua (HB.UI).
