# Lessons (Screen info plan run notes)

Append as they happen. Durable ones move to the roadmap's Program lessons at the gate.

- 2026-12-07 (00): Describe a game prompt from the client source before asking the owner about it. The loot question called Leatrix's sell and mail confirmations "bind-on-pickup" prompts; the client source shows they end a trade window and a refund (GameDialogDefs.lua:2213-2219, :2802-2812), so the owner's first answer was given on a wrong description and had to be asked again.
- 2026-12-07: The secure "click" action passes a click on only to a button without access constraints (SecureTemplates.lua:557-563); the game's micro buttons have them on Forever, so a "click" proxy does nothing. A "/click <name>" macro reaches them. Check a secure delegation path in game before building a part on it.
- 2026-12-07: Another addon that moves the same game frame (Leatrix Plus's Enhance minimap re-anchors `Minimap`) undoes a takeover silently; ask the owner to turn the overlap off before the game check.
