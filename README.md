# Crossword Roguelike (Godot 4)

A roguelike word game: build crosswords on a growing board, stack **Lexicon** effects
for big *chips × mult* scores and pass each Chapter's Exercise, Test and Exam.

![Game screen](docs/screenshot_game.png)

This is a GDScript rebuild of the original Unity project. It keeps the same game loop,
rules, numbers and assets: letter tiles, board cells, the lo-fi soundtrack, the wood
"clack" sound effects and the Collins Scrabble Words list.

## Running it

1. Install **Godot 4.4 or newer** (the standard build; .NET is not needed).
2. In the Project Manager choose **Import**, select this folder's `project.godot`, then **Run** (F5).

The first launch imports the art and audio. This takes a few seconds.

### Exporting

`export_presets.cfg` has Windows and Linux presets. The word list is a plain `.txt`
file, which Godot does not pack by default, so both presets list `data/*.txt` under
*Resources → Filters to export non-resource files*. Keep that filter if you add presets.
The presets also leave out `tests/` and pack everything into a single executable.

From the command line (with the 4.4.1 export templates installed):

```bash
godot --headless --path . --export-release "Windows Desktop" build/windows/CrosswordRoguelike.exe
```

The Windows preset has *Application → Modify Resources* turned off, so it exports
without `rcedit`; the .exe then has Godot's default icon. To give it the game's icon,
install rcedit, set its path in *Editor Settings → Export → Windows*, and turn that
option back on.

## Testing

`tests/smoke_test.tscn` boots the real UI headless and plays through the game via the
`Game` API. It covers:

* every menu page
* a full Standard run to victory: starter pick, word plays, scoring, shop, Lexicon picks, Exams and board growth
* a lost run
* a round with all 27 Lexicons active
* a round in every mode

```bash
godot --headless --path . res://tests/smoke_test.tscn
```

It prints `SMOKE TEST PASSED` and exits 0, or lists the failures and exits 1. Any GDScript
error appears in the log as `SCRIPT ERROR`. It uses its own save file, so your progress is untouched.

`tests/screenshots.tscn` saves a PNG of each screen. It needs a display, so on a server
run it under `xvfb-run`. Set `SHOT_DIR` to choose the output folder.

![Scoring screen](docs/screenshot_scoring.png)

## How to play

* Each **Chapter** has three rounds: an **Exercise**, a **Test** and an **Exam**. Reach the target score to move on.
* Drag tiles from your hand onto the board, or click a tile and then a square.
  * One play's tiles must sit in a single row or column with no gaps.
  * The first word must cover the centre star.
  * Later plays must connect to the words already on the board.
* **PLAY WORD** locks a play in. Every new word must be in the dictionary, and you get 5 plays per round.
* **RESHUFFLE** swaps any tiles in your hand for new ones from the bag (3 per round).
* **END ROUND** (or running out of plays) scores every word on the board as **chips × mult**.
  * DL/TL squares multiply a letter's chips.
  * DW/TW squares multiply the whole word.
* Missing a target costs a **Draft** (a life) and you replay the round. Lose them all and the run ends.
* Passing a round earns gold.
  * Spend it in the **Bookshop** on Lexicons (up to 5) and supplies.
  * Then take a free Lexicon.
* Every **Exam** has a twist (no short words, worthless vowels, ...). Clearing one grows the board, from 9×9 to 11×11 to 13×13.
* Runs earn **Folios**. Spend them in **The Index** on:
  * permanent upgrades
  * Etymology (letter research)
* Winning discovers new Lexicon tiers, unlocks **Scholars** (alternate modes) and their harder **Editions**.

**Controls:** Enter = play word, Esc = recall tiles / cancel reshuffle, right-click a
blue tile = recall it, drag tiles within the hand to reorder them.

## Project layout

```
project.godot              Engine config. Autoloads: WordList, Meta, GameAudio, Game
scenes/main.tscn           The single scene. Its script builds the UI in code
tests/                     Headless smoke test and screenshot tool
scripts/
  data/game_data.gd        All tunable data: letters, Lexicons, blinds, modes, shop, Index
  core/                    Pure rules (no UI): Board, Hand, Tile, Word, RunState, Scorer, Shop
  autoload/
    game.gd                Round/run state machine (port of GameManager)
    meta.gd                Saved progression + settings  (user://meta_progress.json)
    word_list.gd           Dictionary lookup (binary search over data/wordlist.txt)
    game_audio.gd          Shuffled, cross-faded music and pooled SFX
  ui/
    ui_kit.gd              Palette, Theme and widget helpers
    main.gd                Screen switching, modals, toasts
    widgets/               BoardView, HandView, TileView, LexiconCard, RunTopBar
    screens/               MainMenu, GameScreen, ScoringScreen, ShopScreen, UpgradeScreen, EndScreen
assets/
  tiles/letters/           tile_A … tile_Z, tile_BLANK
  tiles/cells/             cell_empty, cell_dl, cell_tl, cell_dw, cell_tw
  audio/music/             12 lo-fi tracks
  audio/sfx/               wood_hit_01, wood_hit_05
data/wordlist.txt          279,077 words
```

To rebalance, edit `scripts/data/game_data.gd`. It holds every number the game uses:
* letter chips and draw weights
* Lexicon costs and tiers
* blind targets and gold
* mode settings
* shop and Index prices

## Differences from the Unity version

The rules and numbers are carried over as they were. The changes are:

* **Pangram works.**
  * Unity only gave the +50 chips if your hand was empty *at scoring time*. That almost never happens, because the hand refills after every play.
  * Now it fires when a single play uses 7+ tiles, or your whole hand.
* **The shop sells supplies.**
  * Unity defined the item types but shipped none, so the shop only had Lexicons.
  * The Bookshop now also stocks:
    * Spare Eraser (+1 reshuffle per round)
    * Fresh Draft (restore a life)
    * Head Start (begin the next round with 20% of its target)
    * Etched Letter (+2 chips to one letter)
* **The run ends when you pass the final Exam.**
  * Unity sent you through the shop and a Lexicon pick before showing victory.
  * That last Exam also didn't count toward Folios. Now it does.
* **The UI is drawn by the theme.** The button, panel and result-banner sprites had text baked into the images, so they were replaced by theme styles in the same colours. The unused card/panel sprite packs were dropped.

## Credits

* Music: **HoliznaCC0**. The tracks are released under CC0 (public domain).
* Word list: Collins Scrabble Words, carried over from the original project.
