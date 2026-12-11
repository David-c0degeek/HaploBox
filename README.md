# HaploBox

**Run five characters like one.** HaploBox is a World of Warcraft addon for multiboxers. You see your whole team at a glance, you hear the moment someone falls behind, and the chores between pulls (invites, quest sharing, loot) happen on their own.

![The HaploBox team frame: health, power, XP, bags, gold, focus and follow status for every character](docs/team-frame.png)

Built for **WoW Forever** (interface 16001).

---

## Why HaploBox?

Multiboxing goes wrong in small, silent ways. A follower snags on a fence post. The mage has no focus target. The warlock is out of range and nobody notices until the pull goes bad. HaploBox puts that information where you are already looking.

| | |
|---|---|
| **See the team** | One compact frame: health, power, XP, free bag slots, gold, focus target and follow status for every character. |
| **Hear problems** | A follower that stops following triggers a raid warning on the leader's screen. |
| **Never miss a whisper** | Character whispers to any follower show up on the leader, and you can answer from there. |
| **Skip the busywork** | Invites, quest sharing, free-for-all loot and role checks are handled automatically. |
| **Stay safe** | Only your own team can steer your characters, and forwarded whispers stay between the follower and the leader. HaploBox changes its secure frames only out of combat and avoids known taint paths. |

---

## The team frame

Each row is one character:

- **Level and name**, the name in its class colour.
- **Health bar** with a percentage, or `dead` / `offline`.
- **Power bar** in the right colour for mana, rage or energy.
- **XP bar** in purple with the percentage on it, and rested XP as a blue extension. Hidden at max level.
- **Free bag slots** (bottom left). Amber at 5 or fewer, red when the bags are full.
- **Ammo left** (after the bag slots), only for a character with a bow, gun or crossbow: the count of the ammo in its ammo slot, all stacks in the bags included. Amber at the low mark (200 unless you pick 100, 400 or 1000 in Settings > Group & loot), red at 0. Changes in ammo alone reach the leader at most every 5 seconds; running out shows at once. Not yet checked in the game.
- **Trade fill (mage and warlock):** open a trade with a team member and it fills itself (setting **Fill the trade as soon as it opens**); a small panel by the trade window shows what went in, and each click on **Give** adds one more stack by hand: water for mana users (not mages) and food for everyone but mages, 20 each unless you set another amount per class under **Amounts to give** (none, 20, 40 or 60; none also stops the hand clicks for that kind; these amounts and **keep this much** are this character's own, the same in every profile, so a window swap never changes them) (the mage keeps 20 water and 20 food of its own; setting **keep this much**: none, 10, 20 or 40), one healthstone for everyone but warlocks, minus what is already offered, in the best rank the member can use. Once the member has all that, another click on **Give** still adds one more stack of water or food (the kind with less in the trade first). When only the mage's own reserve is left, the panel says so, and a second click on **Give** gives from the reserve anyway, in that trade only; filling the trade by itself never touches the reserve. **Conjure** buttons make more (the best rank for that member's level); while the trade fills itself, what you conjure for a need it had nothing for goes in as soon as it lands in your bags, until you accept, click **Give** or the trade closes. You still accept the trade yourself. Out of combat only; a full cursor, a changed trade or bags that are still moving stop a click with the reason. Settings: the **Water, food and healthstones** page.
- **Hazard warnings:** a sound when you stand in something harmful (fire, poison clouds and the like). The game plays the sound itself, so it works in combat; HaploBox registers the sounds out of combat and again after each fight, zone change or group change. The leader also hears a second sound when a team follower in the party stands in one (it cannot say who; not in a raid). Tune the list: `/hb hazards` shows what is registered here, `/hb hazards seen` lists what hit you in the last minute, `/hb hazards add <spell id>`, `ignore <spell id>`, `remove <spell id>`. The hazard sounds must be a file path or `file:<id>` (the game does not take a sound kit here). Settings: the **Hazard warnings** page.
- **Conjured water, food and healthstones** (after the ammo): what each character carries in its bags of the mage's water and food and the warlock's healthstones. For a member who needs it (water: mana users except mages; food: everyone but mages) amber below 5 and red at 0. Counts that change in a fight are sent when it ends. On a narrow frame only the low ones show; the full counts are in the member's tooltip and `/hb supplies`. Settings > Team frame, part **Water, food and healthstones**.
- **Pets** (by the health text, on the normal and simple rows): a face for each hunter's pet, green happy, yellow content (time to feed it) and red unhappy; a red pet icon for a hunter or warlock with no pet or a dead one. A warlock who sacrificed the demon for its buff counts as not missing it. Not on Mini Heal tiles. Each character reads its own pet and sends the state with its stats. Settings > Team frame, part **Pets**. Not yet checked in the game.
- **Buffs** (bottom middle) cast by your group, with the time left on each icon. Only buffs of a minute or longer, so procs, stances and food stay out. A buff with 2 minutes or less turns red. When there is no room, `+2` shows how many more there are.
- **Gold** (bottom right), kept short: `128g`, `52g 13s`, `85s 20c`.
- **Focus** (crosshair, top right): the target that character has on focus. A dash means no focus.
- **Status box** (right side): who that character is following.

The **TEAM** line at the bottom adds it all up: free bag slots and the gold of the whole team. When a character has not reported yet (not logged in, or not in the team list), its row shows a dash and the total says `3 of 5`.

On the leader, two team buttons appear below Blizzard's death, resurrection and corpse-recovery popup. They work even when the HaploBox team frame is hidden:

- **Release team** releases dead characters to the graveyard; living characters and ghosts are skipped.
- **Rezz team** accepts an available resurrection or reclaims a ghost's corpse when it is in range and the recovery timer has expired. It does not cast a resurrection spell or accept spirit-healer penalties. If a character is not ready, click again when it is.

Install the updated addon on every character. Followers accept these commands only from their stored team leader.

Click a row to target that character. `[@mouseover]` macros work on the rows, so your healer can heal straight from the frame. Characters out of range fade.

The health bars can show more, all read from the game itself and each with its own setting under **Team frame**:

- **Incoming heals:** a lighter part of the health bar shows heals on their way. Where the game reports them, its numbers are used; when it hides them, nothing extra is shown. On clients without them (WoW Forever), the team's own healers running HaploBox announce their heals instead (not yet checked in the game). That covers single-target heals with a cast time (Lesser Heal, Heal, Greater Heal, Flash Heal, Healing Touch, Regrowth, Healing Wave, Lesser Healing Wave, Holy Light, Flash of Light), sized from the spell's own description for the rank being cast (the middle of its "X to Y" range, without bonus healing or talents; English descriptions only). WoW Forever does not let addons read the combat log, so landed heals are never measured. Group heals, instant heals and heal-over-time spells are not shown. With someone outside the team in the group each team member is told by addon whisper, never the outsider; in a raid nobody. **Tell the team about my heals** turns it off on a healer.
- **Casts:** a thin yellow bar along the bottom of the health bar fills while a character casts; a green one empties while it channels. It disappears when the cast ends, fails or is interrupted.
- **Heals over time:** small icons at the bottom left of the health bar show HoTs from your group with their seconds left: Renew, Rejuvenation, Regrowth, Lifebloom, Wild Growth and Riptide, or the spells you list under **Heal-over-time spells**.
- **Required buffs:** list the buffs everyone should have under **Buffs everyone should have** (for example `Power Word: Fortitude, Arcane Intellect`). A row then names the missing ones in red, or shows `buffs ?` when the game does not tell.
- **Buff and debuff windows:** two optional windows (the buff window on by default, the debuff window off) list every member's buffs or debuffs with timers, debuffs bordered by their dispel type. **Buffs and debuffs windows show on** picks where: every character (the default), the Main view, or the leader only (the character that leads now, in either view). Drag one by its title to move it, any time, or move them in unlock mode (see below); they keep their place. Clicks pass through the icons.

When the game restricts aura data, or a member is offline, these show `unknown` (or `offline`) instead of old or guessed values. HaploBox reads up to 40 auras per member; if there are more, a buff it did not reach shows as `buffs ?`, not as missing, and the window marks the list with `?`. They are additions: Blizzard's own frames are not changed.

**Mini Heal view (the healer frame):** by default the frame follows your team role and view: with the view by role, the Main view (see **Main view and Follower view** under Profiles) gets the main view; in the Follower view the healer gets Mini Heal (also while leading), a dps follower the simple view (below), everyone else the main view. A switch between the Main and Follower view picks it again (**Team frame > View**: by role, main, Mini Heal or simple; `/hb frame role|main|mini|simple`, or a key binding you set under Keybindings > AddOns > HaploBox; no key is assigned for you). Each member becomes one big health tile (180×46 unless you resize it; tiles grow up to 900×200 in unlock mode, much bigger than main rows, and their name and health text grow with them): the health bar fills it in the class colour, with no name (**Mini Heal: names on the tiles** brings them back), and the missing health as a number ("-1200"; blank at full health; percent when you turn that off). Incoming heals, casts, HoTs and the colours of effects you can remove still show. A red edge marks a member with aggro, team members' pets get their own tiles after the members, at the end of the row or under the column, with the pet's name, in the game's group order, fading with their owner's range (click to target them, right click for the menu, click-casting works on them; the game shows them while the pet is out, also in combat; pets of players outside the team get none), and **Mini Heal: members in a row** lays the tiles side by side. Each of these has its own switch. They are the same rows, so clicking and `[@mouseover]` work the same. Rows in both views are registered for click-casting addons such as Clique. The view is one setting for this WoW account, the same in every profile, and is never sent to the team or carried in a profile string; the tile size belongs to the profile. `/hb frame main` switches back. Switching in combat happens when combat ends.

**Simple view (the dps followers):** small rows (140×24 unless you resize them) with the name and the health bar in the class colour and the missing health; incoming heals, a thin cast line and the aggro edge stay on the bar, HoT icons and buff text do not. Left click targets (to buff), right click opens the game's menu (trade, whisper, inspect), and click-casting bindings work on them. By role, a follower whose team role is dps gets it in the Follower view (the Main view gets the main view), and with **Show** on auto the frame then shows on that follower too; a follower tank or a toon without a role keeps the old rule (frame on the leader and healer only). Any toon can pick it with `/hb frame simple`. Its size is kept apart from the other views.

**Layouts:** where frames sit and how big they are belongs to the view, not to a profile. Each toon keeps one layout for the Main view and one for the Follower view per role (tank, healer, damage); every profile uses the same ones, so switching the view (see **Main view and Follower view** under Profiles) moves the frames to the other layout. In unlock mode, **Layout** in the banner picks which one you see and edit: from the Main view you can set up each role's Follower view layout (the team frame shows that view while you do). **Send layouts to the team** (Settings > Profiles, or `/hb layout send`) sends all four to the team members in the group; each one asks before taking them, positions fitted to its window, and **Undo received layouts** (`/hb layout undo`) puts back what they replaced (a layout moved since stays). The team frame's **Scale** and the decurse bar's square size and column setting belong to the layout too. A layout used on another screen size or UI scale keeps each frame at the same distance from its nearest screen anchor (the left edge, the centre or the right edge, and the bottom, the middle or the top, whichever it lies nearest to), so a bar placed beside the centred action bars stays beside them on a smaller window; sizes stay. A layout text or undo record that cannot be read is refused.

**Rows in combat:** in a party, the rows come from the game's own secure group header, which keeps each row on its character even when someone joins or leaves in combat (not yet confirmed in the game; see issue #2). Only your accepted team gets a row there; anyone else in the group does not. In a raid, or with **Advanced > Secure team rows** turned off, HaploBox uses its older rows: WoW does not let addons rebind those in combat, so a row that now points at a different character turns dim and shows `?` until combat ends. Do not click it until then.

### Status box

| Box | Meaning |
|---|---|
| Gold, crown, **LEADER** | This is the leader. |
| Green, crown, **> LEAD** | Following the leader. |
| Teal, cross, **> HEAL** | Following the healer. |
| Teal, link, **> NAME** | Following another character. |
| Red, broken link, **BROKEN** | Not following anyone. |
| Amber, pause, **> NAME** | Still following, but someone further up the chain has stopped. |
| Grey, **AWAY** | In the team, but not in your group. |

### The follow chain

Plenty of multiboxers let only the healer follow the leader and have everyone else follow the healer. Then one keypress on the healer stops (or restarts) the whole team. HaploBox understands this setup. When you stop the healer, the healer turns red and everyone behind it turns amber, so you can see that the team is waiting and who to restart.

![Before and after stopping the healer: the healer shows BROKEN, the rest show paused](docs/follow-chain.png)

### Move and resize: unlock mode

Every HaploBox frame on screen (the team frame, the **Lead** button, the unit frames, cast bars and action bars, the minimap, your buffs and debuffs, the XP and reputation bars, the flight bar, the bag bar, the team buff and debuff windows, the decurse bar, the meter windows, and the bag, bank, **Cheapest items**, **Item search** and **Copy chat** windows) moves in one place: type `/hb unlock`, press the **Unlock mode** key binding, or click **Move frames (unlock mode)** on the **Look** page of the settings. A faint grid appears, with a box over each frame (also over frames that are hidden right now) and a banner at the top. Drag a box to move its frame; it snaps to the grid and lines up with the other frames' edges and the middle of the screen (switch **Snap** off in the banner to place it freely, and **Grid** to hide the lines). While you drag, faint lines run along the frame's edges and a red line shows where it will line up. Click a box and use the arrow keys to nudge it one step (Shift: ten); hold the key to keep it moving, a little faster after two seconds. Drag the team frame's or a meter window's corner to resize it; meter windows linked above or below take the same width, and those linked side by side the same number of rows. Right-click a box to put that frame back where it starts; **Reset all** puts every frame back. In the Main view a frame starts at the standard Main layout (bar 7 as three columns beside the main bars, bars 5 and 6 at the right, the minimap at the top right, the meters at the right, the decurse bar at the bottom left with 80-pixel squares), fitted to the window: each frame keeps its distance to the screen edge or centre it lies nearest to. A Main layout you already have stays as it is until you reset it. **Undo** in the banner (or Ctrl+Z with a box selected) takes back the last change, one step at a time: a drop, one arrow key press with its repeats, a resize, a right-click, **Reset all** or an unlink. The steps last until unlock mode closes. **Done** or Esc closes it, and so does combat, because the game does not let protected frames move then: a drag or resize that is still going is undone. Positions are kept after `/reload`. The bag, bank, **Cheapest items**, **Item search** and **Copy chat** windows also move without unlock mode: drag them by the title, an edge or the footer, and they stay where you drop them; Esc closes them. The team buff and debuff windows and the meter windows move without it too: drag them by the title. A profile switch that a teammate's message or a role change brings waits while unlock mode is open and comes when it closes (a profile you pick yourself switches at once).

The slim strip above the team frame keeps the gear and the **Send team** button: the gear opens quick settings for the frame (what it shows, scale) with a link to the full settings, and **Send team** makes the current group the team and sends it to every character, like `/hb team`. Right-clicking the **TEAM** line or typing `/hb quick` opens the quick settings too. Changes made in combat apply when combat ends.


By default the frame shows on the leader, and on the team's healer as the healer frame (Mini Heal, see below). Any other character can show it too: `/hb frame show` on that character; `/hb frame hide` hides it anywhere. While it shows, Blizzard's own party frames (also the raid-style party frames) are hidden and come back when it hides; **Hide Blizzard's party and raid frames while the team frame shows them** turns that off. This happens out of combat and not while Edit Mode is open, so a change then waits.

**In a raid (Raid frames):** the team frame shows the whole raid, as the raid frames of unit frame addons do: one named tile per member (90×36 unless you resize it in unlock mode), five to a column in group order, up to eight columns. Clicking, click-casting, `[@mouseover]`, dispel colours, incoming heals, HoTs and aggro work on every tile; members who join in combat get a tile at once (all 40 are made before combat). Raid tiles have no info strip and no buff line. Blizzard's raid frames are hidden while it shows and come back without a reload when you leave the raid or switch **Raid frames** off; Blizzard's raid manager (markers, ready check, leader tools) always stays. **Raid frames** off: only the team's rows in a raid, as before. Not yet checked in the game.

---

## Decurse: remove curses, poisons, diseases and magic

Team rows get a thin edge in the game's own colour when a member has an effect this character can remove: magic, curse, poison or disease, depending on your class and the spells you know (a mage curses; a priest magic and disease; a druid curses and poison; a paladin, a shaman: poison and disease, a paladin with Cleanse also magic). It also works in combat.

Characters that know a cure also get the **decurse bar**: one square per team member, no names, with an edge in that member's class colour (hover one to see who and which cure). The square size is a setting (16 to 128 pixels, kept in the view's layout, so the Follower view can have big ones). Like Decursive, a click stops the cast in progress first (a setting; a pet's cure leaves your own cast alone), and each mouse button is set to one cure before combat: left click casts your first cure, right click the second, then Shift and Ctrl with left and right. Hover a button to see which. The square fills with the colour of the button that removes the effect, as in Decursive (red: left click, blue: right click, orange: Shift + left, purple: Shift + right, white: the Ctrl ones; the tooltip lists them in those colours; a client without colour curves shows the game's colour of the effect instead), and shows the time left; you pick the cure with the button you press; HaploBox never picks a cure for you, because the game hides which effect a unit has from addons in combat. The buttons follow the team by name, also when someone joins, leaves or swaps places in combat; while that happens in a fight, the colour on that button waits until combat ends so it never belongs to someone else. Move the bar in unlock mode; **Combat** in the settings turns the row colours, the bar or its column layout on and off. A warlock gets the bar while the Felhunter is out: Devour Magic removes magic (the bar comes and goes with the pet, after combat when it changes in a fight).

## Bags: one bag window, one bank window

Switch it on in **Settings > Parts on or off > Bag window** (it is off at first, so it does not fight another bag addon; switch that one off first), then `/reload`. WoW Forever only.

- **Bag window:** every bag in one grid (bags, then the reagent bag, then the keyring when the game shows it), free slots in the normal bags and gold below. It opens and closes with the game's own keys and buttons, and at vendors, the mailbox and the bank. **Open the bags at a trade** (on) opens it with a trade window too, and closes it with the trade unless it was open before.
- **Bank window:** every tab of the character's bank, then the shared account bank, in one scrolling grid, shown while you are at the bank. Right-click an item in your bags to put it in the bank, right-click an item in the bank to take it out. The bank's bag slots show above the grid: click or drag to put a bag in or take it out; a locked slot is not bought yet. **Buy slot** (with its cost below, red when you can not pay it) asks the game's own question to buy the next one. **Blizzard bank** brings back the game's own bank window for the visit.
- **Every other character:** the menu at the top shows any character that recorded its items (the Item data part), offline: their bags, or their bank and the account bank with **Bank**. Those slots only show what was seen and when; a click does nothing.
- **Search** row: slots whose item name does not hold the text fade. **Bags** (bottom right) shows your equipped bags: click or drag to swap one, hover one to see its slots. Hover the gold for every character's gold. Empty slots of the reagent bag, keyring and special bags are tinted, items in an equipment set get an "S", weapons and armour show their item level; switch each off on the **Bag window** page.
- **Bag bar:** the game's bag bar is put away and HaploBox's takes its place in the bottom right corner: the backpack (a click opens your bags), your equipped bags (click or drag to swap one) and the keyring when the game offers it (a click opens it, or puts the key you hold on it). It stays hidden until you need it: the bag bar button beside the minimap or `/hb bagbar` shows and hides it. Move it in unlock mode. **Bag bar in place of the game's** (**Bag window** page) off gives the game's bar back.
- **Sort** (bottom right) uses the game's own sort: the bags at once; at the bank, **Sort** for the character's bank and **Sort A** for the account bank (asking first while the game's "confirm bank clean up" choice is on). Not in combat.
- Slots per row, and **Bag layout** on the **Bag window** page: one grid, each bag and bank tab on its own rows, or **Categories** (Quest, Equipment, Consumables, Trade goods, Recipes, Bags, Keys, Other, Junk, then one empty slot per bag with its free count). Drag either window by its top edge or any empty part of it to move it (or move them in unlock mode). Drag an item onto another slot to move it, or click to pick up and click to place.

The item slots are the game's own item buttons, so using, moving, splitting and selling items work as in the game's bags, also in combat.

## Meters: damage, healing, deaths and threat

Up to three small meter windows (**Meter windows** on the **Meters** page, none to 3; default one). **Meters show on** picks where: the Main view (the default), the leader only (the character that leads now, in either view; they move with the lead) or every character. Each shows damage, healing, deaths or threat: click a window's title to switch (Shift-click goes back), right-click for this fight or all fights. The numbers come from the game's own damage meter, so they match what the game counts. **Clear** on a window's title (out of combat) empties every fight; by default the meters also clear themselves 5 minutes after a fight or a login when no new fight starts (**Clear the meters 5 minutes after a fight**). Both clear the game's own damage meter too, since it is the same data. In combat the game hides those numbers and names from addons; HaploBox hands them straight to the window, which still shows them, in the game's own order (largest first). The damage window also says who died. Threat is read on the team tank's target (else yours); the tank's row is marked `*`. On the leader, a team member who is not the tank and pulls aggro from the tank's target gets a warning in chat and a sound (**Warn when a team member pulls aggro from the tank**), once per mob and at most every 5 seconds per member; it needs a team tank in the party, and works with no meter window open. Drag a window by its title to move it (any time; a window in a unit takes the unit with it), or move it in unlock mode, and drag a window's corner there to resize it: wider or narrower, and more or fewer rows (3 to 20); each profile keeps its own sizes. A window stays on the screen, so one at the screen's edge is moved inward first to grow wider. Unlock mode shows all three windows, also those switched off (their title says "(off)"), so each can be placed before it is switched on. Windows click together (with **Snap** on): drop one so an edge touches another window's edge and they become one unit that moves together (drag any of them); a docked window stays on its neighbour's edge when that one is resized. Its **Unlink** button (top right of its box) takes it off the unit where it stands.

## Unit frames: player, pet, target, target of target, focus

With the **Unit frames** part on (**Settings > Parts on or off**, then `/reload`), HaploBox draws its own player, pet, target, target of target and focus frames in the HaploBox look. The player and target frames have the unit's portrait on the outer side, a two-pixel border, a green health bar with the name (class colour for players, the game's reaction colour otherwise) and the health as "6663 100%", and a power bar (a player's in the class colour, otherwise the power's own colour) with the level (and an elite or rare mark) and power percent on the left and the power on the right. The target of target and focus frames are smaller: portrait, name and health. Names are shown as the game shows them: on WoW Forever a character's first and last name ("Haplina Darkheart"); a name the game hides in combat shows as it gives it and comes back whole when combat ends. The team frame keeps its short names. The leader gets a crown, a raid icon shows on the health bar, and the player frame marks combat and resting. Left click targets, right click opens the unit's menu, and click-casting works on them. Move them in unlock mode.

Auras: under the player frame your buffs and debuffs show (**Your auras under the player frame**); under the target frame its debuffs and then its buffs (**Target: only my debuffs** keeps yours); under the focus frame its debuffs. The game draws the icons, the time left as text, stacks and dispel colours, so they keep working in combat. Rows wrap to more lines, so every aura shows. Each has its own switch, and one icon size for all (a new size takes a `/reload`).

Class resources: a rogue's (and a cat druid's) combo points as a bar in place of the game's, and a druid's mana while a form shows energy or rage, in one window above the player frame (**Combo points**, **Druid mana in forms**). The game's combo points sit on its own target frame, so with HaploBox's target frame on and **Combo points** off there are none.

Look: **Bar colours** Dark (default) or Bright; **Shadows round frames** (a soft dark shadow round each frame and the class resource bars); **Text shadow** (under names, numbers and aura timers). They take effect at once.

Each frame has its own switch under **Settings > Unit frames**. While one is on, the game's frame it replaces is hidden (out of combat, and not while Edit Mode is open); switch it off and `/reload` to get the game's back. The windows of your buffs and debuffs in place of the game's buff frames are the **Buffs** part (see **Your buffs and debuffs**). The target of target frame needs the target frame: the game's own target of target is a part of its target frame and goes with it, so with the target frame on and the target of target off there is none. The pet frame (your pet or demon, above the player frame while you have one) needs the player frame the same way: the game's pet frame goes with its player frame. The game's focus target goes with its focus frame; HaploBox has no focus target frame. Not yet checked in the game.

## Cast bars: you, your target, your focus

With the **Cast bars** part on (**Settings > Parts on or off**, then `/reload`), HaploBox draws its own cast bars for you, your target and your focus: the spell's icon and name, the time left, a bar that fills for a cast and drains for a channel (green), grey for a cast that cannot be interrupted, and a red "Interrupted" or "Failed" for a moment when a cast ends early. When a hit pushes a cast or channel back, the bar moves with it. While the game hides a cast's or channel's timing (another unit's, in combat) the bar runs on the game's own timer, with the name but no time left. The team rows' slim cast bars work the same way. Each bar has its own switch on the part's page (**Settings > Cast bars (player, target, focus)**); move them in unlock mode. With HaploBox's target frame on, the target's cast bar sits right under it and the target's auras move below the bar, until you give the bar a place of its own in unlock mode (right-click its box there to put it back under the frame). While one is on, the game's cast bar for that unit is hidden (the player's cast bar, and the cast bar on the game's target or focus frame; out of combat, not while Edit Mode is open); switch it off and `/reload` to get the game's back. Not yet checked in the game.

## Action bars

With the **Action bars** part on (**Settings > Parts on or off**, then `/reload`), HaploBox draws its own action bars, as Bartender4 does. They show the game's own action slots, so nothing is copied or moved: the main bar shows slots 1-12 and pages like the game's (stances, forms, a druid's prowl, a rogue's stealth, Shift-scroll paging, vehicles, override bars and temporary forms; while you possess a creature its controls stay the game's own), and the bottom left, bottom right, right, left and bars 5-7 show the same pages as the game's bars of those names. The keys you bound to the game's buttons press HaploBox's buttons instead; a key change takes effect at once, or after combat. The game's quick keybind mode works on HaploBox's bars: type `/kb` (not in combat), hover a button and press a key or mouse button (Esc clears it); the key goes to the game's button of the same place, so HaploBox's button takes it. While the mode is open a click on a button casts nothing. Each button shows its action's icon, count, cooldown and key (and a macro's name, as the game's do), red when out of range and grey when it cannot be used. Self-cast works as on the game's bars: with the game's **Auto Self Cast** on, a heal, HoT or buff with no friendly target (none, or an enemy) lands on you; the self-cast, focus-cast and mouseover-cast settings and keys work too. Drag an action off a button with Shift held (never in combat), or turn **Lock buttons** off. The stance bar shows your stances, forms, auras or aspects as the game's does; the pet bar shows while you have a pet (not in a vehicle), with autocast shown, and a right click toggles autocast. On the pet bar Shift-click also picks an action up, as on the game's pet bar. Every bar hides in pet battles, where your main bar keys work the battle as usual, and the stance bar also while the game swaps your bars (possession, vehicles, override bars). Each bar has its own switch under **Settings > Action bars** (main, bottom left, bottom right, bar 7 (three buttons a row), stance and pet on by default), and right under it how many buttons it shows, how many go in a row (1 makes a column) and the button size (per profile, as in Bartender4; a button left out gives its key back to the game's own button, which casts the same action); move them in unlock mode (their places belong to the window's layout, as for the other frames). Every game action, stance and pet bar is put away while the part runs (out of combat, not while Edit Mode is open), also one whose HaploBox bar is off (switch that one on to reach its actions); the game's main and vehicle bars only while HaploBox's main bar is on. **Hide the game's action bars** off brings them all back. By default the main bar sits at the bottom centre, right above the XP and reputation bars when that part is on, the other bars stacked above it. The other bars hide in vehicles and override bars, as in Bartender4, while the main bar shows the vehicle's actions; a vehicle exit button (also to cut a flight short; in the game's small button frame, shown checked once an early landing is asked) stands in for the game's while its main bar is put away, and the game's micro menu stays on screen in a skinned vehicle. Possession controls stay the game's. Not yet checked in the game.

## Minimap

With the **Minimap** part on (**Settings > Parts on or off**, then `/reload`), HaploBox shows the game's own minimap square, in a HaploBox frame: the clock at its top left (local or server time and 24-hour as the game's clock settings say; a click opens the game's alarm and stopwatch), the zone name at its top centre in the game's zone colours, your coordinates at its bottom centre (as the world map counts them; blank in most instances) and the game's mail icon in its bottom right corner. A row under the map shows your free and total bag slots, your money (gold, silver and copper; **Coins shown under the minimap** picks gold and silver, or gold only), your most worn item's durability (yellow under 50%, red under 25%), the frame rate and your latency (its tooltip shows home and world), spread across the row; the frame rate and latency keep room for three digits so the row does not move as they change, and the row takes more lines only when the map is made too small; a click on bags or gold opens your bags, on durability your character. The game's tracking, calendar and addon buttons sit outside its left edge. A strip down its right side holds the system buttons (character, professions, spellbook, talents, quest log, guild, group finder, collections, the bag bar (with the Bag window part), game menu and the rest the game offers) in one column, smaller on a smaller map and in a second column on the smallest; each clicks the game's own button for you (`/click`), so it works as the game's does (the game menu button opens the game menu itself, out of combat; Esc opens it in combat), and the game's micro menu is put away while they are on (in a vehicle it still shows where the game puts it). The clock, the zone name, the coordinates, each item of the row under the map, the system buttons and each single button have a switch (**Settings > Minimap**; help and shop are off by default). Move it and resize it (the map a square, 120 to 360; 250 by default, where the row and the buttons fit in one line and one column) in unlock mode. Minimap button addons are told the map is square, so their buttons sit along its edges, and the team's gathering pins use its corners too. The game's own minimap frame is put away while the part is on (out of combat, not while Edit Mode is open; the round mask the game puts back is replaced at once); switch the part off and `/reload` to get the game's back. With the **Your buffs and debuffs** part on, HaploBox shows your buffs beside the map (below). Leatrix Plus's **Enhance minimap** moves the map back into the game's frame: turn it off.

**Gatherer map** (off by default; **Settings > Minimap**): on a character in the Follower view, the minimap fills the middle of the screen (60%, 80% or all of the screen height), see-through (faint, half or strong) and click-through, at the lowest layer, so a gatherer sees the game's herb and ore tracking around it while playing. **Always**, or **with its key** (a key binding shows and hides it). The Main view always keeps the normal minimap: a character switched to the Main view gets it back at once, or right after combat. HaploBox's gathering markers show on it only where that character has them (the reports go to the leader). Not yet checked in the game.

## Minimap button bag

With the **Minimap button bag** part on (**Settings > Parts on or off**, then `/reload`), other addons' minimap buttons go behind one button: with HaploBox's minimap it sits under the tracking, calendar and addon buttons beside the map, else beside the game's minimap. A left click opens the bag, showing every collected button (**Button bag: buttons per row** under **Settings > Minimap button bag**); another click closes it. Each button still does what its addon does. Buttons registered with LibDBIcon are taken first, then the minimap's other named buttons with a click; the game's own minimap buttons and the pins and arrows other addons draw on the map (quest, gathering and note pins) stay where they are. A button its addon moves back onto the map, or shows later, returns to the bag; buttons are moved only out of combat. Switch the part off and `/reload` to get them back on the map. Use it instead of MinimapButtonBag, not with it.

## World map

With the **World map** part on (**Settings > Parts on or off**, then `/reload`; settings under **Settings > World map**, each off by default): **Coordinates on the world map** shows yours and, over the map, the mouse's under the map; **World map does not fade while you move**; **Drag the world map by its title** (its place is kept per layout; switched off, the game's place comes back the next time the map opens); **World map size** makes the small map 60% to 90% (the full-screen map stays the game's). In combat the map is moved and sized only when the game allows it, else right after combat. Leatrix Maps has the same options: switch its own off first, so only one of the two acts on the map. Not yet checked in the game.

## XP and reputation bars

With the **XP and reputation bars** part on (**Settings > Parts on or off**, then `/reload`), two thin HaploBox bars take the place of the game's status bars, centred at the very bottom of the screen (HaploBox's action bars sit above them): your experience, with rested experience as a lighter band (hidden at the level cap or with experience turned off), and, switched off by default, the faction you watch (tick **Show as experience bar** in the game's reputation window), in its standing's colour, on top of the XP bar (hidden when you watch none). Each shows a short text (level, percent and rested; faction and standing) and its numbers when you hover it. The XP bar, the reputation bar and the text each have a switch (**Settings > XP and reputation bars**). Move them in unlock mode, where a hidden bar shows so you can place it. The game's own status bars are put away while the part is on (out of combat, not while Edit Mode is open); switch the part off and `/reload` to get them back.

## Chat

With the **Chat** part on (**Settings > Parts on or off**, then `/reload`), the game's chat windows take HaploBox's look: a HaploBox background behind each window (over the same area as the game's, scroll bar and all) and its chat box in place of the game's textures, as solid as **Chat background opacity** sets (100% down to 40%), the scroll bar and its arrows in HaploBox's colours, and the chat menu, voice, social and minimize buttons put away (the chat menu is still on a right click of a tab). The game's windows keep doing the work, so every channel, whisper, link, filter and the game's chat settings stay as they are; whisper windows the game opens later get the same. Tools: lines never fade; the chat box starts in say (or your last party, raid or guild chat) instead of the last whisper or channel; left and right move in the chat box without Alt; the chat box can sit above the window; a copy button on each window (and `/hb copy`) opens its lines as plain text you can search, select and copy (Ctrl+A, Ctrl+C); and the main window's last 256 lines come back after a `/reload` (lines the game hides and Battle.net names are left out). Each has its own switch (**Settings > Chat**); switched off, the game's look and settings come back. The chat window's place stays the game's (Edit Mode). Not yet checked in the game.

## Interface and camera

With the **Interface and camera** part on (**Settings > Parts on or off**, then `/reload`; settings under **Settings > Interface and camera**), the game's own interface settings are the same on every character: **Edit Mode layout to use** switches to the Edit Mode layout of that name at login and when you change the name (out of combat; empty leaves each character's own; a layout you pick in Edit Mode afterwards stays until the next login). The layout must exist on that character, an account layout on its account; a missing one is named in chat. **Hide the game's red error text** (on) hides "Not enough mana", "Out of range" and the like, while inventory full and quest log full still show; HaploBox's own messages stay. **Silence spoken errors** (on) stops your character saying "Not enough mana", "I can't see my target" and the like; off gives the game's default back. Both need the part switched on. **Tooltips** at the game's place or at the mouse, for tooltips that have no place of their own. **Farthest camera distance** (on) lets the camera zoom out further; off gives the game's default distance. Not yet checked in the game.

## Your buffs and debuffs

With the **Your buffs and debuffs** part on (**Settings > Parts on or off**, then `/reload`), your buffs and debuffs show in two HaploBox windows in place of the game's buff and debuff frames (hidden out of combat, not while Edit Mode is open; switch the part off and `/reload` to get the game's back). With the **Minimap** part on, the buff window sits left of the minimap and its tracking and calendar buttons, filling from its right edge to the left (right of the minimap when the left has no room, and under or over it when neither side has), and follows the minimap when it moves or resizes; the debuff window sits under the buff window. Without the minimap they start at the screen's top right. Move either in unlock mode and it stays there (right-click its box to put it back); a window on the right half of the screen fills from its right edge, one on the left half from its left edge. Right-click a buff to cancel it, also in combat, as on the game's buff frame. Each icon has a thin HaploBox edge; on a debuff the game colours that edge by its dispel type. The game draws the icons, the time left, stacks and dispel colours, so they keep working in combat. **Buff icon size** (a new size takes a `/reload`) and **Buff text shadow** (under the time and stacks) are under **Settings > Your buffs and debuffs**.

## Click-casting on the team frame

Bind a mouse button, with Shift, Ctrl or Alt if you like, to a spell or a macro on HaploBox's own frames: the team rows (main and healer view), the pet tiles and the unit frames. One click is one cast: a spell goes to that row's member; a macro follows its own targeting (for example `[@mouseover]`). You start with no bindings, so a left click still targets; the bindings are kept per character.

- **The easy way, from the spellbook:** open the spellbook and click **HaploBox click-cast** beside it (or `/hb bind`, or **Bind from the spellbook** in the settings). Hover a spell and click it with the mouse button and keys that should cast it: right-click Flash Heal binds right click, Shift+left-click Renew binds Shift+left click. Each spell shows its bindings (`S-L`, `C-R`, `4`...); the same click again removes one. A panel beside the spellbook explains it, lists your bindings and has **Done**; its **Target** tile works the same way: Shift+left-click it and Shift+left click on a row targets that member. The **Menu** tile does the same for the member's menu (trade, whisper, inspect): with Renew on plain right click, Shift+right-click **Menu** and Shift+right click opens the menu. By slash: `/hb click add 2 shift- menu`. Close the spellbook or click **Done** to stop; it stops in combat. Passive and unlearned spells are skipped. Bind a plain left click only if you want it to cast instead of target.
- **Target and menu:** a plain left click targets and a plain right click opens the member's menu, until you bind those clicks to something else. Target works on any button and keys (`/hb click add 1 shift- target`; it acts on the row under the mouse; still to be checked in the game). The menu works the same way: bind **Menu** to any button and keys (`/hb click add 2 shift- menu`, or the Menu tile beside the spellbook), so Renew can sit on plain right click and the menu on Shift+right click. A binding in the game's own Options > Click Casting on the same click wins (the game runs it first); `/hb click list` marks those. HaploBox never changes the game's click bindings.
- `/hb click add 2 spell Renew` (right click casts Renew), `/hb click add 1 shift- spell Flash Heal`, `/hb click add 3 ctrl-alt- macro /cast [@mouseover] Renew`
- Or in the settings, **Click-casting on HaploBox frames** page: pick the mouse button, modifiers, spell or macro, type the name or text and click **Add**; pick a binding and click **Remove**.
- `/hb click list`, `/hb click remove 2`, `/hb click clear`
- Changes made in combat are saved at once and take effect when combat ends.
- While you have at least one binding, HaploBox's frames are taken away from Clique (or another click-casting addon) so two addons never bind the same click; clear the list and they go back.
- Blizzard's unit frames (player, pet, target, target of target, focus, party and raid frames) get the same bindings while Clique is not loaded (**Combat > Click-casting also on Blizzard's unit frames**, on by default). Their own left click (target) and right click (menu) stay unless you bind those clicks; clear the list or turn the setting off and each frame gets back what it had. With Clique loaded, Clique keeps Blizzard's frames.
- Blizzard's own click bindings (Options > Click Casting) run before any addon's. HaploBox never changes them; it tells you when one of them covers a button you bound, and `/hb click list` marks those.

## Never lose a follower

When a follower stops following, the leader gets a raid warning and a sound. Only the leader sees it, and nothing is posted in group chat.

![Raid warning on the leader's screen: Nyra stopped following!](docs/leader-alert.png)

Followers also send their cast errors (out of range, no line of sight, out of mana, target not in front) to the leader's chat, so you know why the mage is not casting. And when a follower's bags fill up, its ammo runs low or out, or it runs low on (below 5) or out of conjured water or food while a mage is in the team, or a hunter's pet drops to content or unhappy, or a pet dies or is gone, the leader gets a message (once each; a refill to 5 or more re-arms it; the first count heard never warns). When a fight starts the leader is also reminded once of each member in the group still without a pet, and again only after that member had a pet in between.

---

## Never miss a whisper

Someone whispers your warlock while you play the druid. HaploBox puts the whisper in the leader's chat, with the name of the character that got it. This covers character whispers; Battle.net whispers are not forwarded.

```
[Haplina Darkheart] Bob whispers: are you selling that cloth?
```

Answer in one of two ways:

- `/hb r sure, 2g a stack` sends the reply through the character that got the last whisper.
- Or whisper that character directly (`/w Haplina Darkheart sure, 2g a stack`). For 5 minutes after Bob's last whisper, it passes your whispers on to Bob. Replying does not extend that time; after it, use `/hb r`.

You get a confirmation: `reply passed to Haplina Darkheart for Bob`. The game does not confirm that a whisper arrived. When the game reports within a second that Bob is offline, you get `Haplina Darkheart could not whisper Bob` instead; a missing warning does not prove the whisper arrived. Whispers between your own characters are never forwarded, and GM whispers are marked `<GM>`.

Forwarded whispers and replies go privately between the follower and the leader, never to the rest of the group. A forwarded whisper, reply or result that arrives over the group channel is dropped. Turn off **Pass the leader's replies on** on a character, and it relays neither `/hb r` replies nor direct whispers.

---

## Automation

- **Invites:** followers accept group invites from the leader.
- **Quests:** a quest an NPC offers is accepted for you when QuestieDB knows it does not start for the whole group (escorts and unknown quests stay open, with a line in chat saying why). A quest that hands you an item when you take it (a note to deliver, say) is accepted too when QuestieDB does not know its flags; it is not shared, and chat says the followers may need to accept it from the NPC. Hold Shift to skip; switch it off with **Accept quests from NPCs** on the **Quests** page; it also works while Zygor is loaded (if Zygor's own auto accept is on too, both act on the same offer). A finished quest is handed in at the NPC for you (**Hand in finished quests at NPCs**), but only when it gives one reward or none and costs no money: when you can choose a reward, the reward window waits for you to pick. Shift skips it; it also works while Zygor is loaded. When the leader accepts a quest, it is shared with the group and the followers accept it. Followers accept shared quests only from the leader, not from other toons or players in the group. Both the share and the accept take only quests that the installed QuestieDB addon knows do not start for the whole group: an escort or another group-start quest, and any quest QuestieDB has no quest flags for (or without QuestieDB), is not shared and is left for you to accept, with a line in chat saying why. `/hb share` and the game's own share button still share any quest. A failed share plays a sound and tells you why. Each follower tells the leader which quests it took, so the leader sees one line per quest ("Kernobee: taken by ..."), also for escort quests the game offers to the group without a share. Before an escort (a quest the game starts for the whole group), the leader's chat shows whether each follower is on the same step: ready, needs the quest before it, already has it or did it, too far, or unknown; it asks when the leader opens the escort's offer, or with `/hb escort <questID>` (the **Escort readiness** part). Each toon also tells the leader its quests and their progress (the **Team quest state** part), for the leader's quest views. Prefer every character to share the quests it picks up itself? Set **Share quests I accept** to `always` in the settings, on the **Quests** page; a quest another player shared is never shared back.
- **Guides** (off by default; switch the **Guides** part on): with the QuestieDB addon installed, HaploBox works out your next quest steps: quests you can take from two levels under yours to three over, the quests in your log to do, and the finished ones to hand in. Steps on your map come first, nearest first; other maps follow. Givers standing close together make one step, and so do quests handed in at the same NPC. When the current step changes, the game's arrow points at it: the quest itself once it is in your log, else a map pin at the giver. If you pick another target yourself (another quest, or a pin of your own), the guide leaves it alone. While Zygor is loaded the guide does not touch the arrow and says so once. With **Guide waits for the team** (on by default), the leader's guide keeps its steps in a queue and moves on only when every team toon in the group has done the current step or can never take it (another race or class, too high a level, the other quest of a pair taken); the tracker names the toons it waits for. Every toon needs the Guides part on to answer; a toon that does not answer counts as not done. A quest that starts for the whole group is marked "(escort)". The quest tracker shows the current step at the top, with a **Skip** button, and the next three steps; a skipped quest stays skipped for that character, and `/hb guide unskip` brings every skipped step back. The guide never accepts or hands in anything itself.
- **Someone outside the team in the party:** only the loot changes (below). Keys, macros, the Lead button and passing the party lead work as usual; stats and incoming heals go to each team member by addon whisper instead of the party channel.
- **Loot:** when the group changes, the leader sets free-for-all loot if everyone in the group is on the team. If someone from outside the team is in the group, free for all becomes group loot. HaploBox also waits while a member's name still shows as Unknown. With someone outside the team in the group, every team toon sends its level, XP, gold and bag space to each team member by addon whisper instead of to the whole group. A loot method you pick yourself, in Blizzard's menu or with `/hb ffa`, is never overwritten: it stays until you leave the group or a new group of only your team forms. `/hb ffa` with outsiders in the group works, with a warning. HaploBox reads the method back and tells you if the change did not take. WoW Forever has no `/ffa` command. With auto loot (the game's setting, or its key held with the setting off), every item is taken at once as soon as the loot is ready (setting **Faster auto loot**). **Confirm bind-on-pickup loot and rolls** (off by default) answers the game's "will bind to you" question for the item or roll you just clicked or auto looted yourself, never for one you did not ask for; hold Shift to see the question. The questions when selling or mailing an item stay the game's.
- **Roles:** each character sets its own party role (tank, healer or damage) and its group finder roles from its team role, answers role polls and answers group finder role checks.
- **Abandoning quests:** when the leader abandons a quest, a popup asks whether the followers should abandon it too. **Yes** asks every follower to abandon it; **No** leaves the followers alone. A follower abandons only a quest it has, only when its own leader asks, and only with **Abandon a quest when the leader asks** on. The leader's chat lists who abandoned it and who did not have it. Both settings are on the **Quests** page in the settings.
- **Quest objectives on tooltips:** with QuestieDB installed, a mob, an object or an item one of your quests needs shows the quest and your progress in its tooltip (a mob that drops a quest item too); quests the game's own tooltip already lists are not repeated (the **Quest objectives on tooltips** part).
- **Quest pins on the minimap and world map:** with QuestieDB installed, the mobs, objects, item drops and places your quests need show on the minimap until that objective is done, and a complete quest shows where it is turned in; the givers of quests you can take show too (your level, race and class, and the quests you have done and started; a quest that also needs a profession, reputation or a seasonal event is left out); which quests to take follows Questie's choices: up to the game's grey (default), all lower ones too, some levels under yours, or a level range (grey quests then show with a grey mark), with switches for quests that can be done again and for PvP, dungeon and raid quests (left out only when the game names the kind); givers only friendly to the other faction (and objects of a faction hostile to yours) are left out, a quest that starts from an item shows at whoever drops it, and one giver's spawns close together show once (at most 30 places a quest); an objective's spawns close together show once too; as in Questie, each kind has its own picture (a skull for a kill, a bag for loot, a cog for an object, a speech bubble for a talk, a mark for an area, and blue givers and turn-ins for quests that can be done again); objectives, turn-ins and givers each have a switch. A HaploBox button on the world map, as Questie's, turns the world map pins on and off (left click) and opens a quick menu of the pin kinds, town services and the minimap and world map switches (right click). On the minimap, as in Questie, pins from the maps beside yours show too when they are within 500 yards, pins beyond the edge float on it, pins move smoothly with you, fade from 200 yards to nothing 100 yards later and fade a little right over you (each with a switch and, as Questie's sliders, where the fades start and how deep the near one goes); quest and town pins have their own sizes on the minimap and on the world map. Hovering a pin shows, as in Questie, every pin next to it: givers and turn-ins under who stands there, with each quest's level, name and kind, objectives under their quest, and town services; holding Shift adds, under each giver's or turn-in's quest, its objective text, the instance of a dungeon or raid quest, its reputation rewards, the next quests in its chain and its breadcrumbs that you may take (not its experience or money: QuestieDB has neither). Town services show too, as Questie's townsfolk, each with its own switch: innkeepers, flight masters, mailboxes and meeting stones (on), and bankers, auctioneers, repairs, stable masters, battlemasters, spirit healers, your class trainers, profession trainers, weapon masters, riding trainers and, for a Mage, portal trainers (off), and vendors of food, drink, pet food (what your pet eats), ammo, reagents (any reagent, not only your class's), poisons, trade goods, bags and potions (off; food, drink, pet food and ammo for what your level can use, as in Questie, worked out from QuestieDB's items and the game's own item data); only NPCs friendly to you, and no mailbox of the other faction's towns; mailboxes, meeting stones, trainers, weapon masters and poison vendors on an English game client only; on a full minimap (100 pins) the pins on the minimap itself come before the ones floating on its edge, and quest pins before town services. On the leader a pin also lists the toons that still need its objective ("Elya 5/10", "?" when not known), and an objective the leader finished stays, dimmed, while a toon still needs it (the **Quest pins on the minimap and world map** part, settings under Quests & travel). **Also on the world map** puts the same pins on the world map, as Questie does: on the zone's own map, the maps beside it that show the same place, and, smaller, the continent and world maps (**Also on continent and world maps**, on); it is off until it has been checked in the game in combat.
- **Quest tracker:** HaploBox's own tracker shows the watched quests, their objectives and each follower's progress on them (`Elya 5/10`, `done`, `-` for a follower without the quest, `?` while unknown), on the leader in the Main view or a toon alone; **Quest tracker shows on** can instead pick the leader only (the character that leads now, in either view) or every character. Where HaploBox's tracker does not show, Blizzard's stays hidden too; for Blizzard's tracker there, switch off both HaploBox's tracker and "Hide Blizzard's quest tracker". It scrolls when long. Drag its Quests header to move it (unlock mode moves it too). The x on the header, or `/hb tracker`, switches it off; `/hb tracker` brings it back. Left click super-tracks a quest, right click opens it in the quest log (out of combat). Blizzard's tracker stays hidden while HaploBox's shows; with HaploBox's off, the setting "Hide Blizzard's quest tracker" decides.
- **Flights:** when the leader takes a flight, each follower flies to the same place as soon as it opens its own flight map (within 2 minutes). Followers that do not know that flight path get a message instead. **Flight timer bar** (on; **Settings > Flights**): on a flight you took from a flight master, a bar shows where you are going and the time left, with a mark on the bar for each stop on the way and, below it, the next stop and the time to it. The game gives no flight times: the time is the one measured the last time any character on the account flew that exact route, else the one InFlight's users measured for that start and end, else an estimate (shown with a ~) from the length of the flight path. `tools/flight_data.py` builds both tables: every flight leg's length from the game's own flight path data, and InFlight's measured times; a route with neither counts up. WoW Forever's Frequent Flier perk (20% faster flights) is taken into account. A time is measured only when the flight ends by itself (not when cut short or after dying on the way). Move the bar in unlock mode. Not yet checked in the game.
- **Optional:** followers leave the group when the leader leaves.
- **Vendor, summon and trainer** (a part of its own, off by default; **Settings > Vendor, summon and trainer**): opening a vendor sells your grey items that have a price (one at a time, stopping when you close the vendor or the game refuses one; item IDs on **Grey items never sold** stay) and repairs everything, from guild funds first when the guild allows it and has the money; hold Shift as the vendor opens to do neither. A chat line says what was sold and repaired. **Accept summons** (off by default) accepts a summon from anyone as soon as you are out of combat and able to teleport. Trainers get a **Train all** button that learns every skill you can afford. Each has its own switch. Not yet checked in the game.
- **Training** (on by default): `/hb training` lists the class spells this character can learn now with their cost (an earlier rank known, any talent they need learned), those of the next two levels, and the recipes its profession trainers last listed as available, with the trainer and when it was seen (the game lists a trainer's offer only while its window is open, so recipe lists come from your last visits). On a level up a chat line says how many class spells you can learn and what they cost (the **Training** page). A **Training** tab beside the spellbook (under the Spell Macros tab) opens the same list in a page over the spell pages: what you can train now with its cost, spells that need a talent or an earlier rank, the next two levels, recipes from trainers you have seen, and the total. Hover a spell for its tooltip, Shift-click to link it; picking one of the spellbook's own tabs, or closing the spellbook, closes the page; opening the Spell Macros page swaps it for that one. Switch the tab off in the same settings section. On the leader, `/hb training` also lists each toon in the group ("Elya: 3 spells, 2 recipes, 1g 20s", or unknown until it reports), and a team member's tooltip shows the same line; each toon sends its counts with its other stats. Class spell data: What's Training (see Credits).

HaploBox has its own settings window: type `/hb options`, or click **Open HaploBox settings** under **Options > AddOns > HaploBox**. Drag it by its title, close it with Esc. On the left, **General** lists the pages for HaploBox as a whole: Team & roles, Profiles, Look, Group & loot, Sounds, Parts on or off and Advanced. **Parts** lists one page per part with a dot after its name: accent while the part is on, grey while it is off, amber while a switch waits for `/reload`. A part's page has its **On** switch first, with a line under it that says what the part does (**Parts on or off** shows the same line under each switch), then its settings. **Reload UI** at the bottom of the window applies waiting switches. A part that is off shows only its switch; switch it on and `/reload` to change its settings. The search box at the top finds a setting by its name, its help text or its page; click a result to open its page. `/hb options <page>` opens a page directly, for example `/hb options frame` (the team frame) or `/hb options loot`. Settings are saved per WoW account (in a multibox setup, each character has its own) and are never sent to the team; a grey note says when a setting only does something on the leader or on followers. **Make this character the leader** is kept apart, because it sends the team to the group.

## Look

HaploBox's frames use one style: the Fira Sans font, a teal accent for headers, highlights and names, and flat dark backgrounds with a one-pixel edge. Under **Settings > Look** you can switch the font to Liberation Sans (built to match Arial's letter widths, at full width; the game itself has only the narrow Arial Narrow), Atkinson Hyperlegible (made for low vision), one of the game's own fonts (Arial Narrow, Morpheus, Skurri) or the game's standard font, and the accent to each character's class colour. Changes show at once.

With the **Tooltip look** part on (the default), the game's tooltips get the same look: a dark flat background, a thin edge, HaploBox's font and player names in their class colour; the close X of a linked item's tooltip takes the HaploBox look too (the game's button underneath still does the closing). It only changes how tooltips look; switch it off on its page or under **Settings > Parts on or off** to get the game's tooltips back after `/reload`.

With the **Window look** part on (off by default), game windows get a HaploBox background, edge and title font, in groups, each with its own switch (off by default; a switch takes effect at /reload). **Quest windows**: the quest and gossip dialogs, a quest opened from the quest log and the Legacy window; the quest log beside the world map keeps the game's look (it is part of the map window), and the parchment the quest text sits on stays. Nothing about the windows moves or works differently. A window the game changed in a way HaploBox does not recognise keeps the game's look. A window the game protects is skinned only out of combat, and one whose game addon loads in combat is skinned when the fight ends. While another addon that skins the same windows is loaded (EllesmereUI's Blizzard skin), that group keeps the game's look and HaploBox says so once in chat.

## Profiles: one look per role

A profile holds every HaploBox setting and the sounds. Frame positions and sizes are in the layouts (see **Layouts** above), and a few things belong to the toon itself (the parts switched on or off, the team frame view, trade amounts). Your settings so far are the profile **Default**. The first time, HaploBox also makes a profile per role: **Leader**, **Tank**, **Healer** and **Damage**, each a copy of Default and given to its role, so nothing looks different until you change one.

Open **Settings > Profiles** (or `/hb options profiles`):

- **Profile by role**: pick a profile for the leader, the tanks, the healers and the damage dealers. Every character of the team uses the profile of its role. A small follower window can show little while the healer gets a bigger frame.
- **Main view and Follower view**: each character is in one of two views, and only you switch it. The **Main view** uses the leader profile and the Main view's layout, with the meters, the quest tracker and the leader's team frame view. The **Follower view** uses its role's profile and layout. Switch with the **Main view / Follower view** button on the team frame's header, in the minimap's buttons, on this page, with `/hb view` or with a key binding you set. The view is saved per character and kept over a reload; nothing switches it by itself, not a lead change, not a window size and not a HaploBox Desk swap. The first time, a character that leads or plays alone starts in the Main view, the others in the Follower view. In combat the switch happens when combat ends (a second press cancels it); a switch in unlock mode closes unlock mode first.
- **Leading as tank, healer or damage**: the Main view uses the leading profile of the character's role (for example the leader's layout plus the healer frame for a healer); **same as Leader** uses the leader profile. The Follower view uses the role profiles, so set them up as small follower layouts.
- **Profile on this character**: give one character its own profile; **automatic** goes back to its role's.
- **New copy**, **Rename**, **Reset** and **Delete** change the profile in use. **Copy settings from** copies another profile into it. Reset, Delete and Copy ask for a second click.
- **Send to the team** (any toon): every toon is its own game account, so a profile made on the healer is only on the healer. Pick a profile under **Profile to send** (or all profiles; never Default) and it goes, with the roles that use it, to each team member in the group. Each one gets a popup naming the sender and what is new or replaced; **Accept** takes it all, and **Undo received** (or `/hb profile undo`) puts back what it replaced. Turn receiving off on the **Profile sharing** part's page.
- **Export** puts the profile in a string to copy; **Import as new** makes a new profile from a pasted string. Only known settings come in; anything else is left out.

A character switches profile when you switch its view or its role changes, never in combat (it switches when combat ends); taking or giving up the lead does not switch it. Some things are the same in every profile: the parts switched on or off, spell macros, the profile picks and roles, the Main or Follower view and the team frame view.

## Modules: switch off what you do not use

HaploBox is built from parts you can switch off one by one: each part's page in the settings has an **On** switch, and **Settings > Parts on or off** lists them all. A change takes effect after `/reload`. A part that is off does nothing at all: it registers no events, takes no addon messages, adds no `/hb` word, makes no frames or buttons and its page in the settings shows only its switch. The rest keeps working; saved settings of a part that is off are kept for when you switch it back on.

| Part | What it does | Default |
|---|---|---|
| Whispers | followers forward whispers to the leader; `/hb r` answers | on |
| Leader alerts | follow alerts, followers' cast errors, full bags, low ammo, a team member's level-up (on every team client) | on |
| Flights | followers fly where the leader flew; a flight timer bar | on |
| Free-for-all loot | free for all for the team, group loot with outsiders; `/hb ffa`; faster auto loot takes everything at once | on |
| Team death controls | Release team and Rezz team buttons on the leader | on |
| Team frame | the team frame, Mini Heal, buff and debuff windows, quick settings | on |
| Unit frames | HaploBox's own player, pet, target, target of target and focus frames in place of the game's (see below) | off |
| Minimap | the game's minimap square in a HaploBox frame with clock, zone, coordinates, an info row (bags, gold, durability, fps, latency) and system buttons (see below) | off |
| Minimap button bag | other addons' minimap buttons behind one button beside the minimap (see below) | off |
| XP and reputation bars | your experience and watched faction as thin bars placed anywhere (see below) | off |
| Chat | the game's chat windows in HaploBox's look, with copy, no fade and other tools (see below) | off |
| Vendor, summon and trainer | sell grey items and repair at vendors, accept summons, a Train all button | off |
| Training | class spells to train now and at the next levels, recipes your profession trainers offered, a level-up line, each toon's counts and cost on the leader | on |
| World map | coordinates, no fade, drag and size on the game's world map (see below) | off |
| Interface and camera | one Edit Mode layout by name on every character, red error text hidden, tooltips at the mouse, farthest camera (see below) | off |
| Your buffs and debuffs | your buff and debuff windows in place of the game's, beside the minimap (see below) | off |
| Cast bars | HaploBox's own cast bars for you, your target and your focus in place of the game's (see below) | off |
| Action bars | HaploBox's own action bars on the game's action slots, with your key bindings (see below) | off |
| Quests | share, accept and abandon quests with the team; followers tell the leader which quests they took (one line per quest, escort quests too); `/hb share` | on |
| NPC gossip | a vendor's goods, a flight master's flight map, the bank or a trainer's list open without the gossip when that is the only option of its kind and the NPC has no quests (hold Shift for the gossip; a switch for each) | on |
| Quest tracker | HaploBox's quest tracker with the team's progress, in place of Blizzard's; `/hb tracker` | on |
| Leader handover and follow/assist keys | the Lead button, `/hb lead`, `/hb controls`, the Follow and Assist key bindings | on |
| Assisted casting | the HaploBoxAssist, HaploBoxHelp and HaploBoxHealTank buttons; `/hb cast` | on |
| Dispels | team rows coloured by the harmful effects you can remove, and the decurse bar | on |
| Click-casting | spells and macros on mouse buttons on the team rows and pet tiles | on |
| Item data | each character records its own bags and keyring, bank tabs and the shared account bank (when the bank opens), mail, owned auctions, equipped items, gold and currencies, for the bag window, item tooltips, the item search and HaploBox Desk (WoW Forever only). The format is in [docs/item-data.md](docs/item-data.md) | on |
| Item data from the team | team members grouped with you exchange their characters' item data (by addon whisper, only between team members), so the bag window's character menu shows every team character, not only this account's | on |
| Item owners on tooltips | an item's tooltip lists who of your characters and team has it, and where (bags, bank, equipped, mail, auctions, the account bank), from Item data (WoW Forever) | on |
| Item search | `/hb find [text]` (or **Find** on the bag window): find an item by name on every known character, with who has how many | on |
| Bag window | one window for the bags and keyring, one for the bank and account bank, and any other character's items offline (WoW Forever; replaces another bag addon) | off |
| Delete cheapest item | `/hb cheapest` (or its key): a window with the free bag slots and the cheapest stacks in the bags by vendor value, each with a **Delete** button; it also opens by itself when the bags are full while looting, and when a trade offers more items than there are free slots. Only a click on **Delete** deletes, and only the stack the row shows (the Hearthstone, quest items, soulbound items, anything above Uncommon and equipment set items are never listed) | off |
| Water, food and healthstones | conjured supplies per member on the team frame, low-stock warning for the leader | on |
| Pets | hunter pet happiness and missing pets on the team frame; the leader's pet messages and the reminder at a pull | on |
| Hazard warnings | a sound when you, or (leader) a team follower, stand in something harmful | on |
| Meters | damage, healing, deaths and threat windows; the leader's aggro warning | on |
| Spell macros from the spellbook | the Spell Macros tab; `/hb macros` (modes that click the casting buttons need Assisted casting) | on |
| Gathering nodes | followers' herbs and ore on the leader's minimap; `/hb nodes` | off |
| Incoming heals from the team | the team's own heals on the health bars | on |
| Bars, keys and macros between toons | `/hb loadout` (or the button on its settings page): a window that exports this toon's action bars, key bindings and macros as one line of text and imports one, with a switch per bar, the keys and each macro pool; every import keeps a backup and **Undo last import** (or `/hb loadout undo`) puts it back. **Send** sends the same to one team member in the group, who is asked in a popup first (and can turn that off). Spells the toon does not know are reported, not placed | off |
| Profile sharing | send profiles and frame layouts to the team's other accounts, with a popup and undo; `/hb profile send`, `/hb layout send` | on |
| Tooltip look | the game's tooltips in HaploBox's style | on |
| Window look | game windows in HaploBox's style, by group (quest windows today), each group on its own switch | off |

Team, leader, roles, follow state, invites, role checks, sounds, the look of HaploBox's own frames and the settings window are the core and are always on.

---

## HaploBox Desk: the desktop half

HaploBox Desk (the `desk` folder, formerly WoWWindowKit) is a small Windows app that
arranges your WoW windows: one large main window and the others beside it, a key per
account to bring it to the main slot, and focus that follows the mouse over game
windows. It never sends keys or clicks to a game. It is built separately from the
addon (.NET 10) and installs into its own folder, not the AddOns folder. See
[desk/README.md](desk/README.md) to build and install it.
Desk also shows your HaploBox team (leader, members and roles) by reading the
addon's saved settings, which WoW writes at logout and `/reload`, and can place each
window by role: the leader in the main window, the healer in a slot you pick.

## Quick start

1. **Install** HaploBox on every account (see [Install](#install)).
2. **Group up** with your team.
3. On the **leader**, open the settings (`/hb options`) and click **Make this character the leader** under Team & roles. The current group becomes your team and is sent to every character. (Or type `/hb team`.)
4. Each follower shows a popup: **Haplo wants to lead your team**. Click **Accept** on each one (one click if you mirror clicks to all windows). A character only takes a team from the leader it already knows, so nobody else in your group can take over your characters. (Or type `/hb accept`, or use the key binding.) The first offer stays until you answer it: an offer from someone else meanwhile is ignored with a chat line (unless the first one left the group). When several HaploBox questions come at once, they show one after another.
5. On each character, pick its role in the same panel: **tank**, **healer** or **dps**. The toon with the healer role is the one followers can follow. (Or type `/hb role healer`.)

Group members who are not on the team yet are named in a confirmation popup first. Add only your own characters: team members are trusted with team messages. If the group changes before you click, nothing is added and you press the button again.

**Team members** on the same page lists the team in order: each character in its class colour, the leader, its role and whether it is here, offline or not in the group. Every character sees it. On the leader, ^ and v change the order (the team frame follows it), **Remove** takes a character out (click twice; that character is not told and keeps its old team until it gets a new one), and **In the group, not in the team** lists group members with **Add** (click twice, only your own characters). Nothing goes out until **Send**, which sends the list only to the characters on it: in a party of only your team over the party channel, in a raid or with someone else in the party as a whisper to each of them, so you can be a team inside a raid. A list longer than one addon message (255 bytes, about 15 to 20 characters) cannot be sent; HaploBox says so before sending anything.

That's all. The leader alert, the team frame and the automation now know who is who. Swapped a character? Group the new team and click **Make this character the leader** (or **Send team** on the frame, or `/hb team`) again; followers that already know the leader take it without a popup. Changed the leader? Each follower accepts the popup once.

> Using the `multibox-team-setup` skill? It writes the team for you, along with macros, keybindings and settings, so you can skip steps 3 to 5.

---

## Commands

`/hb` and `/haplobox` both work. Type `/hb` alone for help in game.

**Team**

| Command | What it does |
|---|---|
| `/hb team` | On the leader, in a party: make this group the team and send it to every character. |
| `/hb team show` | List the team, the leader and the roles. |
| `/hb role tank\|healer\|dps` | Set your role (also in the options panel). It is sent to the group. |
| `/hb leader [name]` | Set the leader by hand (no name: your target). |
| `/hb accept` | Accept the team that a new leader sent. |
| `/hb status` | Show the leader, your role and the loot method. |

**Team frame**

| Command | What it does |
|---|---|
| `/hb frame auto\|show\|hide` | Show the frame on this character: `auto` = on the leader, and with the view by role also on the healer and on a dps follower. |
| `/hb view` | Switch this character between the Main view and the Follower view (its profile and layout); in combat when combat ends. |
| `/hb frame main\|mini\|simple\|role` | The view: main, Mini Heal, Simple, or by role (Main view: main; Follower view: healer Mini Heal, dps follower Simple, else main). |
| `/hb unlock` (or `/hb move`) | Unlock mode: move and resize HaploBox frames (again to close). |
| `/hb frame colors` | Turn class colours on or off. |
| `/hb frame xp\|gold\|bags\|ammo\|buffs` | Show or hide level and XP, gold, free bag slots, ammo, or buffs. |
| `/hb frame scale 0.8` | Scale the whole frame (0.5 to 2). |
| `/hb frame solo` | Also show the frame when you are not in a group. |
| `/hb frame reset` | Put the frame back to its starting position and size. |

**Everything else**

| Command | What it does |
|---|---|
| `/hb r <text>` | Leader: reply to the last forwarded whisper (also `/hb reply`). |
| `/hb lead` | Take over as leader; the team keeps its order and roles. |
| `/hb controls` | What the Follow leader, Assist leader and Follow healer keys do now. |
| `/hb cast [on\|off]` | Assisted casting: `/click HaploBoxAssist <spell>` and `/click HaploBoxHelp <spell>` cast for the leader. |
| `/hb macros` | Open the spellbook on the Spell Macros page (again: close the page): drag a spell macro to the action bar. |
| `/hb bind` | Click-casting: bind spells from the spellbook. |
| `/hb click list\|add\|remove <n>\|clear` | Click-casting bindings by slash (see Click-casting above). |
| `/hb nodes [clear]` | Gathering nodes the followers found (part off by default). |
| `/hb ffa` | Set free-for-all loot (group leader only). Warns when someone outside the team is in the group. |
| `/hb share` | Share every quest in your log with the group. |
| `/hb tracker` | Switch HaploBox's quest tracker off or on. |
| `/hb escort <questID>` | Leader: ask the team whether each toon is on the same step for an escort quest (Escort readiness part). |
| `/hb supplies` | Every team member's conjured water, food and healthstones. |
| `/hb hazards [seen\|add\|ignore\|remove <spell id>]` | Hazard warnings: what is registered here; tune the list. |
| `/hb sound <event> <value\|off>` | Change a sound. |
| `/hb test alert` / `/hb test <event>` | Try the leader alert or a sound. |
| `/hb who` | Show how the game names you and your target. |
| `/hb profile [name\|auto]` | Show the profile in use and why. A name picks that profile for this character; `auto` goes back to its role's. `send [name]` sends one profile (or all) to the team; `undo` undoes the last profiles received. |
| `/hb loadout [undo]` | Open the window to export, import or send to a team member action bars, key bindings and macros; `undo` puts back what the last import replaced (part off by default). |
| `/kb` (or `/hb kb`) | The game's quick keybind mode, for HaploBox's action bars too (action bars part; not in combat). |
| `/hb layout send\|undo` | Send the frame layouts (the Main view's and each role's Follower view's) to the team, or undo the last ones received. |
| `/hb copy` | Open the chat window's lines as plain text to copy (Chat part). |
| `/hb bagbar` | Show or hide the bag bar (Bag window part). |
| `/hb options [page]` (or `/hb config`) | Open the settings window, optionally at a page: team, profiles, look, group, sounds, modules, advanced, or a part such as frame (the team frame), loot, quests, whispers. |
| `/hb quick` | Open the team frame quick settings. |
| `/hb debug` | Toggle debug output. |

---

## Key bindings

Prefer keys to typing? Bind them under **Esc > Options > Keybindings > AddOns > HaploBox**. If you send key presses to all characters at once, one press sets up the whole team.

| Binding | What it does |
|---|---|
| Make this toon the leader and send the team | Same as the options button or `/hb team`. |
| Accept the team offered by a new leader | Same as **Accept** in the popup or `/hb accept`. |
| Make my target the leader | Same as `/hb leader` with the leader targeted. |
| My role: tank / healer / dps | Same as the role buttons or `/hb role`. |
| Unlock mode: move HaploBox frames | Same as `/hb unlock`: opens unlock mode, or closes it. |
| Take over as leader (keep the team) | Same as the Lead button or `/hb lead`: this character leads, the team keeps its order and roles. |
| Team frame: switch Main / Mini Heal view | Switches this character's team frame between the main view and Mini Heal. |
| Follow the leader | A follower follows the leader (`/hb controls` says what the keys do now). |
| Assist the leader | A follower targets the leader's target. |
| Follow the healer (the healer follows the leader) | Follows the team's healer; on the healer it follows the leader. |
| Show or hide the cheapest items | Same as `/hb cheapest` (Delete cheapest item part). |
| Gatherer map: show or hide (not in the Main view) | With the Minimap part on and **Gatherer map** set to "with its key": the big see-through minimap on a character in the Follower view. |
| Main view / Follower view | Same as `/hb view` and the button on the team frame's header. |

---

## Make it sound right

Every sound can be changed or switched off in the options panel or with `/hb sound`.

| Event | When it plays |
|---|---|
| `leaderAlert` | Leader: a follower stopped following. |
| `followOn` / `followOff` | This character started or stopped following. |
| `shareError` | A quest share failed. |
| `inviteAccept` | An invite from the leader was accepted. |
| `whisperIn` | Leader: a forwarded whisper came in. |
| `bagsFull` | Leader: a character's bags are full (off by default). |
| `ammoLow` | Leader: a character's ammo is low or out (off by default). |
| `suppliesLow` | Leader: a character's conjured water or food is low or out (off by default). |
| `petAlert` | Leader: a pet is hungry, unhappy, dead or missing, and the reminder at a pull (off by default). |
| `hazardSelf` | You stand in something harmful. Played by the game: a file path or `file:<id>` only. |
| `hazardFollower` | Leader: a team follower in the party stands in something harmful. File path or `file:<id>` only. |
| `aggroPulled` | Leader: a team member who is not the tank pulled aggro from the tank's target. |
| `mountOn` / `mountOff` | Passenger mount on or off (off by default). |

A sound value can be:

- a SOUNDKIT name, such as `RAID_WARNING` or `READY_CHECK`;
- a sound kit id, such as `8959`;
- `file:<fileID>`;
- a file path such as `Interface\AddOns\HaploBox\Sounds\stop.ogg`. Put your own `.ogg` or `.mp3` files in the `Sounds` folder.

Example: `/hb sound leaderAlert READY_CHECK`.

---

## Install

Copy the `HaploBox` folder into `World of Warcraft\_forever_\Interface\AddOns\` on every computer you play from, then restart the game.

For development, link the folder to this repository instead:

```
mklink /J "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\HaploBox" "D:\Repos\HaploBox"
```

`/reload` picks up Lua changes. New files (textures, sounds) need a game restart.

To check changes outside the game, run `python tests/run.py` (needs `pip install lupa` and [luacheck 1.2.0](https://github.com/lunarmodules/luacheck/releases/tag/v1.2.0)). It lints every Lua file with luacheck (settings in `.luacheckrc`; any warning fails), compiles them under Lua 5.1 and runs the behaviour tests in `tests/` against stubbed WoW APIs. luacheck is found through the `LUACHECK` variable, then `PATH`, then `%LOCALAPPDATA%/Programs/luacheck/luacheck.exe` on Windows; on other systems put it on `PATH` or point `LUACHECK` at it. `HAPLOBOX_SKIP_LINT=1` skips the lint stage and says so. It also fails on a Blizzard touch point (a hook, park or lookup of the game's UI) without a contract tag. After a game patch, `python tests/blizzard/check.py --ui <Forever UI source>` lists what the patch changed in the game code HaploBox relies on, with the lines of ours that depend on it. The rules for changes, the touch points and the patch-day steps are in [docs/code-rules.md](docs/code-rules.md).

---

## Under the hood

- **Communication:** every character talks over a hidden addon channel (`HaploBox`) in party or raid. Nothing appears in chat. Messages wait in a short queue so that a whole team logging in at once stays under the game's limit for addon messages.
- **Trust:** a character takes a team only from the leader it already has, or after `/hb accept`. Invites, flights and reply relays come only from that leader, and follow, focus, stats and error reports count only from team members.
- **Each character reports itself:** follow state, follow target, focus, level, XP, gold, bag space, ammo, conjured supplies and pet state are sent when they change (stats at most once a second, ammo alone at most every 5 seconds, supplies alone not during a fight), and again when someone joins or logs in. The game only gives these numbers for your own character, so every character needs HaploBox, ideally the same version.
- **Whispers:** a follower forwards a whisper to the leader as a private addon whisper, not to the group. Long whispers are split into parts and joined again on the leader. If the game hides a whisper's text from addons, the leader still sees who whispered.
- **Secret values:** newer clients can hide health values from addons. HaploBox only passes them to status bars and text, never to its own calculations, so it keeps working where other frames throw errors.
- **Combat:** the rows are secure unit buttons. WoW does not allow them to be moved, resized or rebuilt in combat, so those changes wait until combat ends.
- **Settings:** stored per account in `HaploBoxDB`. The team (leader, roles, order) is stored in `HaploBoxTeam`. Click-casting bindings and the main chat window's last lines (kept across `/reload`) are per character in `HaploBoxCharDB`. Where each character's items, gold and currencies are (the Item data part) is kept per account in `HaploBoxItems` (format in docs/item-data.md).
- **Modules:** each part is a module in its own file, declared with `HB.NewModule(id, { title, default, defaults, options, OnEnable })`. A module registers its events, addon message kinds, `/hb` words and core callbacks in `OnEnable`, which runs once while the addon loads (ADDON_LOADED, before PLAYER_LOGIN) and only when the module is on. If `OnEnable` fails, none of those registrations take effect; frames or hooks it made before the error stay, so a module registers first and makes frames last. `options` lists its settings by section; the settings window shows them only while the module runs. `HB.IsModuleOn(id)` is the saved choice for the next load, `HB.GetModule(id).enabled` whether it runs now.

**Taking over as leader:** on the toon that should lead, click its **Lead** button, press **Take over as leader** (a key binding you set) or type `/hb lead` (also from a macro). The Lead button shows on every team member that is not the leader, in a party (also with someone outside the team in it); unlock mode moves it, and its setting on the **Leader handover and follow/assist keys** page hides it. A mouse click reaches the game even when a window tool such as HaploBox Desk keeps the F keys, so after a window swap one click is enough, also in combat. The team keeps its order and roles; every toon with the same team switches to the new leader at once, and their Follow, Assist and cast buttons follow when combat ends. The toon holding the game's party lead (the crown) passes it to the new leader too, so the loot setting follows. In combat the game does not allow that, so it happens when combat ends; if the game still refuses, it asks you to promote the new leader by hand. Nothing changes by itself when a leader dies or disconnects. The HaploBox leader can differ from the party leader, whose row has a small crown.

**Follow and assist keys:** bind **Follow the leader**, **Assist the leader** and **Follow the healer** under Keybindings > AddOns > HaploBox (no keys are assigned). They use the leader's name, not a party slot. Follow the healer follows the one team member with the healer role; with none or several it does nothing, and the healer itself follows the leader. On the leader, Follow the leader and Assist the leader do nothing, and Follow the healer follows the healer (if the healer also follows the leader, they follow each other). All three do nothing solo and in a raid; someone outside the team in the party changes nothing (only team members count, also for the healer role). If the group changes in combat, they update when combat ends and a line under the team frame says so. `/hb controls` shows what each key does now. Not yet checked in the game. `/click HaploBoxAssistLeader` also works inside your own macro, without any character names, for spells that must not toggle off or for melee: `/click HaploBoxAssistLeader` then `/cast !Shoot`, or then `/startattack`. Unlike HaploBoxAssist this changes your own target to the leader's; when it does nothing (solo, in a raid, or the leader has no target), the next line uses your current target.

**Gathering nodes from the followers (off by default; not yet checked in the game):** switch it on on its **Gathering nodes** page in the settings and `/reload`; while it is off there are no Gathering settings and no `/hb nodes`. When it is on: when you hover the mouse over a herb or ore node on a follower's minimap or in the world, or gather one there, that follower sends it to the leader by addon whisper. WoW Forever hides the minimap tooltip's text from addons, so there only world hovers and gathers count; a world hover is marked where the follower stood, an approximate position, and its tooltip says so. The leader's minimap then shows a small herb or ore marker; its tooltip says who saw it and how long ago, and that it may be gone. A gather removes the marker, and markers expire after 10 minutes (Settings > Gathering nodes: 5 to 30). HaploBox only reads the game's own tooltip while your cursor is on it, and never text the game marks secret: it never moves the cursor, scans the minimap or reads the screen. Only English node names are known at first; names you gather yourself are learned. **Unknown icons (opt-in, off by default):** with Settings > Gathering nodes > "Also send minimap icons whose name the game hides" on, a follower that hovers such an icon on its minimap sends only the spot; the leader sees a "?" marker there (a herb, ore, a chest... go and look). The hidden name is never read, so any minimap icon whose name the game hides counts, not only nodes. To keep it quiet: one "?" per follower every 15 seconds, close ones merge, at most 3 show, each lasts 2 minutes, and a "?" disappears when the leader gets within 25 yards. A named sighting or a gather nearby replaces or removes the "?". Followers can turn sharing off, and the leader can hide herbs, ore, "?" or all markers. `/hb nodes` shows the count, `/hb nodes clear` removes them.

**Assist-or-cast macros (not yet checked in the game; do not rely on them yet):** make your own macros that click one of two HaploBox buttons with the spell name after it, using `_` for spaces: `/click HaploBoxAssist Frostbolt` for damage, `/click HaploBoxHelp Flash_Heal` for heals, HoTs and buffs (add `#showtooltip Frostbolt` if you like). There is nothing to register; any spell works, at its highest rank unless you name one (`Frostbolt(Rank_1)`). HaploBox never edits macros. Turn it on once per follower with `/hb cast on` (or its page in the settings, **Assisted casting**); it stays on after logging in. While this toon is a follower in a party with the leader (someone outside the team in it changes nothing), HaploBoxAssist casts at the leader's target and casts nothing when the leader has no living enemy targeted (your own target never changes), and HaploBoxHelp casts on the leader, or on yourself with Shift. Nothing uses mouseover. Solo, in a raid, on the leader or while it is off they cast like the plain spell (HaploBoxHelp still on yourself with Shift). When the leader is not a living friendly unit (or HaploBoxHelp is not assisting), it follows the game's **Auto Self Cast** setting: on, it casts on a living friendly target, else on yourself; off, on your target as a plain cast. Changing that setting in combat takes effect when combat ends. Someone outside the team in the party changes nothing. If the group changes in combat, HaploBoxAssist does nothing until combat ends. `/hb cast` shows the state and examples.

**Spell Macros.** Press **P** and click the **HaploBox Spell Macros** tab on the right edge of the spellbook: the picker opens as a page over the spell pages, and closes when you pick one of the spellbook's own tabs or close the spellbook. You can also open the spellbook on that page with `/hb macros` or **Open Spell Macros** on the **Spell macros from the spellbook** page in the settings. Pick **Assist leader**, **Cast at focus**, **Assist focus**, **Heal tank**, or **Heal leader**, then drag a learned spell to an action bar slot out of combat. Each spell and mode uses one character macro. Dragging it again reuses the saved macro, including edits made in `/macro`, as long as it keeps its generated name. Leader modes use the assisted casting setting described above. **Cast at focus** works for friendly or enemy spells. **Assist focus** casts at a living enemy your focus is targeting. **Heal tank** casts on the one member of your accepted HaploBox party marked Tank, even if you are the leader. Hold Shift to cast on yourself. With a missing, ambiguous or dead tank it casts as a normal cast, following the game's Auto Self Cast setting like **Heal leader**. It aims at the tank by name, so group changes in combat, such as a level-up, do not stop it. Role and group changes pick a new tank after combat. Spell macros that use HaploBox secure buttons still need a live WoW Forever party test.

**Policy and plans:** [docs/compliance.md](docs/compliance.md) lists what each automation does, the owner's decisions about it, and the policy questions still open; it does not claim Blizzard approval. [docs/design-notes.md](docs/design-notes.md) has the designs for secure group headers (#2) and leader handover and role controls (#4), both now built but not yet checked in the game, and for shared gathering nodes (#5) and assist-or-cast spell macros (#8).

---

## Credits

- **JCDR**: the visual concepts for the team frame (layout, status box, focus display), plus brainstorming and many of the ideas behind HaploBox.
- **InFlight** by TotalPackage, Deranjata and LudiusMaximus (MIT License, Copyright (c) 2009-2024 TotalPackage, 2022 Deranjata, 2025-2026 LudiusMaximus; full text in `Licenses/InFlight-LICENSE.txt`): the flight times its users measured, in `FlightData.lua`, and the Frequent Flier speed factor.
- **Water Dispenser** by Gogo1951 (MIT License, Copyright (c) 2026-present Gogo1951; full text in `Licenses/Water-Dispenser-LICENSE.txt`): the conjured water, food and healthstone tables and the default amounts per class.
- **What's Training** by Sveng (MIT License, Copyright (c) 2019; full text in `Licenses/WhatsTraining-LICENSE.txt`): the WoW Forever class trainer spell tables (level, cost, required ranks, faction and race), in `Training/`.
- Fira Sans (Medium and Bold), © The Mozilla Foundation and Telefonica S.A., under the SIL Open Font License 1.1 (`Media/Fonts/FiraSans-OFL.txt`).
- Liberation Sans 2.1.5 (Regular and Bold), © Google Corporation and Red Hat, Inc., under the SIL Open Font License 1.1 (`Media/Fonts/LiberationSans-OFL.txt`).
- Atkinson Hyperlegible 1.006 (Regular and Bold), © Braille Institute of America, Inc., under the SIL Open Font License 1.1 (`Media/Fonts/AtkinsonHyperlegible-OFL.txt`).
