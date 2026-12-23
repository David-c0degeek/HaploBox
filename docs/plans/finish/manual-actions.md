# Your List

Everything in the Finish plan that needs you, in the order that unblocks the most. Answer by number; a screenshot is fine. Before any check in the game I tell you which checkout and commit the game must be loading.

Answered on 2026-12-23: 00.1 and 00.2 (start now, Roundoff's checks first, the styling pass lives here), 07.1 (part A all nine, part B follows part A, action buttons yes, search yes) and 09.1 (proc glow, weapon enchants, threat percent and a sample raid yes; nameplates, swing timers and fade rules after this plan).

Roundoff's sessions in [its list](../roundoff/manual-actions.md) come first; the checks below are slotted into them where they fit.

## When I ask

- **01.2** Ready once the command is committed (I say when). With the Error catcher part on and out of combat: `/reload`, type `/hb taint`, send every line that starts with "taint:" (about seven). Then visit a bank, close it, type `/hb taint` again and send those lines. The game loads D:\repos\HaploBox-dev through its junction, so `/reload` is enough.
- **03.5** Out of combat, paste this one line in chat and send the three lines it prints (nothing is kept; the two frames it makes are gone at the next `/reload`):
  `/run local a,b=CreateFrame("Frame"),CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate") print("b",b:IsProtected()) print("a",a:IsProtected()) b:SetPoint("CENTER",a) print("a",a:IsProtected())`
- **02.5** Hover an item in your bags that other characters also hold, click an item link in chat, and hover a piece of gear so the comparison shows: is each tooltip whole (the "Inventory" lines inside the frame, nothing cut off)?
- **02.10** Six single actions, each after a fresh `/reload` and out of combat, each followed by the reading command; send the lines per action. (a) The HaploBox game-menu button under the minimap, open and close. (b) In the game's own settings: the HaploBox category, its "Open HaploBox settings" button. (c) On a follower with "accept shared quests" on: share an eligible quest from the leader; the follower takes it and its quest window closes; type the reading on that follower. (d) As leader: click the name in a current forwarded whisper so the reply draft opens; no need to send. If the cursor was in another window's text field when you clicked, say so. (e) Right-click a tracker row so the quest log opens. (f) With the world map open, a guide step that sets a waypoint. If one cannot be done exactly like this, say so: it stays open.
- **02.11** After a fresh `/reload`: open and use each skinned window once, then the reading command. Once more after accepting a quest, with the Quest tracker part on. If the game ever shows "Interface action failed because of an AddOn" or an "action blocked" error, say what you did just before and send the error's text.
- **02.12** Drag a HaploBox window by its title outside unlock mode, `/reload`: is it where you left it? Once more after a full game restart.
- **02.13** With Interact glow on: the line I give, and whether nameplates and speech bubbles are still there after a long session.
- **02.14** When the chance comes: join or leave a raid in combat. Do the raid tiles and the decurse bar follow?
- **02.16** A dungeon with every part on, then the reading command; send its lines and any blocked action.
- **04.7** `/hb cpu` again in the same busy place.
- **05.9** In play: sharp edges after moving a frame, meter numbers in combat, a quest grey stays in the bag, range dims a far team member, a weapon enchant (poison, stone, oil or imbue) shows before your buffs with its time and a right-click cancels it. When a guild with a repair limit is at hand: one repair that costs more than the limit, and the chat lines it gives (does the guild call take the rest from your money itself, or does HaploBox's look half a second later pay it).
- **05.10** On a character with a heal it has learned and casts on a friendly target, out of combat, in a party of just that character and one team member (so the member is "party1"). Walk away from the member until its row in the team frame has just faded and wait a second. There, paste this line with the name of your heal in place of Flash Heal, and send the two lines it prints. Then take one step back toward the member, wait a second until the row is full again, and send the two lines once more.
  `/run local u,s="party1","Flash Heal" print("general",UnitInRange(u)) print("spell",C_Spell.IsSpellInRange(s,u))`
- **06.3** One finished action row, at Main and on a follower, in and out of combat, mouse and keys. What reads wrong?
- **06.6** All bars after roll-out: mouse and key, page change, cooldown and range in combat, stance, pet and vehicle, no blocked action.
- **07.3** Settings, Look page, the row "Control states (sample)", at Main and on a small follower window. Move the mouse on Normal, hold the mouse button down on it, compare with Selected, Disabled and Today (how buttons look now). Is the hover fill visible enough? Does Disabled read as disabled? Yes, or what to change; on a yes every button and skinned control gets these looks and the row goes.
- **07.5** A question, then a look. Question: a follower's tile views (Mini Heal and Simple) show no follow state today. Shall a tile get a small mark only when that team member is paused (the pause glyph) or not following (the broken-link glyph), shown only while the "Follow box" setting is on? Answer for Mini Heal and for Simple each; they may differ. No mark would then mean "no warning", not "confirmed following": a member that is away or unknown is unmarked too. If you also want a link glyph for confirmed following, say so. Recommended: yes to the two warning marks, no link glyph. Look (after any build): at the smallest tile size, long names, health numbers, the aggro edge and heal-over-time icons still read with the mark on.
- **08.3** Unlock mode: is it clear which layout you are moving?
- **11.1** The same views before and after, at Main and at a small follower window.
- **11.3** Look again at what I changed after 11.1.
- **12.3** Threat percent on the target in a fight; the sample raid while placing the raid frames.
- **10.5, 10.7** Final play and sign-off.
