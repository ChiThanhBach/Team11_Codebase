# Morale Officer (Godot 4 prototype)

Digital version of the Morale Officer prototype: title screen, interactive
How to Play guide, and a card table with animated cards, dice and meters.

## Run it
1. Install Godot 4.3 or newer (standard version, not .NET): https://godotengine.org/download
2. Open Godot, click Import, and select this folder's `project.godot`.
3. Press F5 (Play).

## Controls
- Mouse: click lie cards and Joker cards, then "Send them out".
- Keyboard: 0-3 pick a lie size, J toggles a Joker, Space/Enter confirms.
- "How to Play" is available from the title screen and during a game.

## Files
- `main.gd`    screen manager (title, game, guide overlay)
- `title.gd`   title screen
- `game.gd`    the card table and round flow
- `guide.gd`   interactive tutorial (9 pages with hands-on demos)
- `rules.gd`   all numbers, missions, squads, fake news, and rule functions (edit here to tune)
- `card.gd`    interactive card (hover, select, flip, shake)
- `dice.gd`    animated d6
- `meter.gd`   pip meter for Morale / Credibility / VP
- `style.gd`   colors, fonts, button styles
- `tutorial.gd` the guided tutorial overlay (spotlight, hints, final card)
- `roll_panel.gd` the roll tally (target, filling bar, stamps, effect chips)
- `speech_bubble.gd` the lie the soldiers hear, as a bubble with boost chips
- `truth_note.gd` the CLASSIFIED file that unseals when you pick a lie
- `glyph.gd`   small drawn icons (dice, shield, star, arrow...) used on squad cards and chips
- `stats.gd`   records every round of a run; saves which endings you have found
- `end_screen.gd` end-of-game stats screen with the ending you earned
- `soldier.gd` the three soldier faces that react to your briefing
- `sfx.gd`     all sound effects, generated in code (no audio files)
- `music.gd`   adaptive background music, also generated in code
- `icon_button.gd` military-style icon buttons (sound megaphone, camp-tent pause button)
- `pause_menu.gd` pause overlay: Resume, How to Play, Main Menu (Esc toggles)

## Squads
Every mission has a squad (set by the `"squad"` field on each mission in `rules.gd`).
Squad quirks are plain numbers in the `SQUADS` table, so they are easy to tune:
- Veterans: roll +1, your lies boost -1, caught costs +1 Credibility, honest win +1 extra Credibility
- Rookies: your lies boost +1, a failed mission costs +1 Morale
- Zealots: ignore your Credibility cap, being caught costs +1 Morale
- Cynics: your lies are halved, fake news gives no bonus, being caught costs 1 less Credibility

## Stats screen
When a run ends you see your result, the ending you earned, and a field record: lies told, caught, unnoticed,
honest wins, Credibility lost, fake news used, lie sizes, the squad that hurt you most, and a round-by-round table.

## Endings (6)
Decided by `Rules.pick_ending()` in `rules.gd`:
- The Honest Commander: win with 2 or fewer lies.
- The Beloved Liar: win with more lies and Credibility 4 or higher at the end.
- A Hollow Victory: win with more lies and Credibility below 4.
- The Exposed Fraud: Credibility hit 0.
- The Straight Talker: lose on points but told 2 or fewer lies.
- The Lost Gamble: lose on points after lying a lot.
Found endings are remembered between sessions (`user://progress.cfg`).

## Soldiers
Three faces on the left of the table react to your briefing (cheer, doubt, calm) and to the result
(cheer, sad, angry). Their idle mood follows Morale. Edit the lines in `REACTION_LINES` in `rules.gd`.

## Sound
All sounds are synthesized at startup (card flips, dice, success/fail, exposure, fake news, win/lose).
A low drone grows as Credibility drops. Press **M** or click the megaphone icon to mute; the choice is saved.

## Reading the table
The old text log is gone. The right-hand panel is **The Roll**: the target, a bar that fills as dice, Morale,
lie boost, fake news and squad bonus are added, then MISSION SUCCESS/FAILED, EXPOSED/BELIEVED stamps and
small effect chips. Squad cards show icons (trigger -> effect, green helps, red hurts); hover for the words.

## Morale and exposure (current rules)
- Morale starts at 2 (max 6), is added to every roll, rises 1 when a mission succeeds and falls 1 when it fails
  (Rookies lose 2). Being caught no longer costs Morale, except against Zealots.
- A lie is exposed: always if the mission fails or is Risk 3; on Risk 2 only on a d6 of 1-3; on Risk 1 only if the
  mission fails. Exposure costs Credibility equal to the lie size (squad modified).
- Tune these in `rules.gd`: `START_MORALE`, `WIN_MORALE`, `CATCH_ROLL`.

## Morale chip
The gold "+ star N" chip beside the dice is your current Morale, the fixed part of the roll. It updates at the start of each round.

## Music
A four-bar minor-key march built from five layers that loop together (pad, bass, drums, brass melody, and a slightly
out-of-tune copy of the melody). It is generated in a background thread at startup (about 1-2 seconds), so there are no
audio files. How it reacts:
- Round 1 is just pad and a quiet bass; the marching drums come in from round 2 and build each round.
- The brass melody gets louder as Morale rises.
- As Credibility drops, the out-of-tune melody creeps in and the whole march sags slightly flat.
- A believed lie swells the brass; an exposed lie cuts the music for a beat.
- Each of the six endings has its own mix. The title screen is quiet pad and soft brass.
Press **N** or click the note icon to turn music off (the megaphone icon / **M** still mutes everything).
Tune the notes in `MELODY` and `CHORDS`, and the mixing in `_set_state()` in `music.gd`.

## Resume and New Run
Choosing Main Menu from the pause screen keeps your run alive. The title screen then shows **Resume** (back into the
same round, same cards and meters) and **New Run** (asks "Abandon this run?" first). Once a run has ended, or if you
have not started one, the title shows **Play**. A run lasts while the app is open; it is not saved to disk.

## Tutorial
The title screen's **How to Play** starts a guided practice game: two real rounds (Supply convoy at Risk 1, then
Retake the hill at Risk 3) on the real table. `tutorial.gd` dims everything except the thing being explained, shows one
short hint next to it, and only allows the action the hint asks for. It teaches the mission card, squads, picking a lie,
the speech bubble, Morale and the roll, the Roll panel, being caught on Risk 3, Jokers and Credibility. It never touches
your run or your saved endings. The full 9-page guide is still reachable from the pause menu. The steps are listed in
`_define_steps()` in `tutorial.gd`. How to Play pulses on the title screen until the tutorial has been played or skipped once.

## Gamepad
Xbox layout: D-pad or left stick Left/Right = pick a lie, X = Joker, A = send / next round, Start = pause, B = resume,
Y = mute all, Back = music. In menus, D-pad Up/Down moves the focus ring and A presses the focused button; in the tutorial
A continues and B skips; in the guide RB/LB turn pages and B closes. The mapping lives in `_pad_button()` in `game.gd`,
and `main.gd` guarantees the `ui_*` actions have gamepad buttons.
