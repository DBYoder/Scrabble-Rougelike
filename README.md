# Crossword Roguelike (Godot 4)

A roguelike word game: build crosswords on a growing board while blots of ink creep in
from the edges, wall the ink in with your words, stack **Lexicon** effects for big
*chips × mult* scores and pass each Chapter's Exercise, Test and Exam.

![Game screen](docs/screenshot_game.png)

This is a GDScript rebuild of the original Unity project. It keeps its assets (letter
tiles, board cells, the lo-fi soundtrack, the wood "clack" sound effects and the Collins
Scrabble Words list) and its run structure, then adds the ink and a bigger hand and board
(see [Differences from the Unity version](#differences-from-the-unity-version)).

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

* the ink rules on hand-built boards: where ink spreads, when a blot seals, and the ×2 / ×½ scoring (plus Blotter, Redaction and Indelible ink)
* every menu page
* a full Standard run to victory: starter pick, word plays, ink spreading as previewed, scoring, shop, Lexicon picks, Exams, hand and board growth
* a lost run
* a round with all 30 Lexicons active
* a round in every mode
* the ink's timing: a spread after every other play, after every play under Flood, and Ellipsis skipping the first one
* the first-launch offer: shown once on a fresh save, and SKIP remembers it
* the tutorial:
  * it refuses tiles off the outline, an early PLAY or END, and reshuffles
  * TEA seals the blot, and the other blot spreads where the board showed
  * the round passes, the wrap-up opens, and nothing is added to your run stats

```bash
godot --headless --path . res://tests/smoke_test.tscn
```

It prints `SMOKE TEST PASSED` and exits 0, or lists the failures and exits 1. Any GDScript
error appears in the log as `SCRIPT ERROR`. It uses its own save file, so your progress is untouched.

`tests/screenshots.tscn` saves a PNG of each screen. It needs a display, so on a server
run it under `xvfb-run`. Set `SHOT_DIR` to choose the output folder.

![Scoring screen](docs/screenshot_scoring.png)

## How to play

The first time you start the game it offers a **tutorial**: a two-minute practice round with
a fixed hand and board.
* A coach bubble walks you through it.
* Outlined squares and glowing hand tiles show what to place: the first word, then a word that seals a blot.
* It covers the target, ink and its countdown, sealing, spreading, Lexicons and scoring.
* Press NEXT (or Enter) to move on. SKIP TUTORIAL or the pause menu leaves at any point.
* Replay it any time from **TUTORIAL** on the main menu.

![Tutorial: sealing a blot](docs/screenshot_tutorial.png)

* Each **Chapter** has three rounds: an **Exercise**, a **Test** and an **Exam**. Reach the target score to move on.
* Drag tiles from your hand onto the board, or click a tile and then a square.
  * One play's tiles must sit in a single row or column with no gaps.
  * The first word must cover the centre star.
  * Later plays must connect to the words already on the board.
* **PLAY WORD** locks a play in. Every new word must be in the dictionary, and you get 5 plays per round.
* You hold **10 tiles**, plus one more for every Exam you clear (up to 14).
* **RESHUFFLE** swaps any tiles in your hand for new ones from the bag (3 per round).
* **Ink.** Every round starts with blots of ink on the board (2 or 3, more in later chapters).
  * Every other play, each blot creeps toward the centre. It always moves onto the open square nearest the middle: one square per spread, or two from Chapter 4.
  * The squares it will take next show a dashed stain. The stain darkens when the spread comes after your next play, and the Ink panel counts down to it.
  * Tiles block ink, and you can't place tiles on it. Ink that covers a bonus square ruins it.
  * A blot with nowhere left to go is **sealed** and gets a wax seal.
  * Words touching a sealed blot score **×2**. Words touching a blot that can still spread are **smudged** and score **×½**.
  * The board and the score preview always show the ink as it will be after you play the tiles you've placed.
* **END ROUND** (or running out of plays) scores every word on the board as **chips × mult**.
  * DL/TL squares multiply a letter's chips.
  * DW/TW squares multiply the whole word.
  * Then the ink factors apply.
* Missing a target costs a **Draft** (a life) and you replay the round. Lose them all and the run ends.
* Passing a round earns gold.
  * Spend it in the **Bookshop** on Lexicons (up to 5) and supplies.
  * Then take a free Lexicon.
* Every **Exam** has a twist: no short words, worthless vowels, a Flood (ink spreads after every play), Indelible ink (it can't be sealed) and more. Clearing an Exam adds a tile to your hand and, for the first two, grows the board from 13×13 to 15×15 to 17×17.
* Runs earn **Folios**. Spend them in **The Index** on:
  * permanent upgrades
  * Etymology (letter research)
* Winning discovers new Lexicon tiers, unlocks **Scholars** (alternate modes) and their harder **Editions**.

**Controls:** Enter = play word, Esc = recall tiles / cancel reshuffle, right-click a
blue tile = recall it, drag tiles within the hand to reorder them.

**Reading the screen.** The HUD uses colour and icons instead of sentences. Hover over anything
for the full explanation.
* Blue numbers and tags are **chips**; red ones are **Mult**.
* Every Lexicon shows its effect as a tag (`+5` per letter, `+2×` no repeated letters).
  * A Lexicon lights up while it's adding to the score preview.
* Tiles count your plays left; dots count your reshuffles.
* The Ink panel shows sealed blots (wax seal, ×2) and open ones (drop, ×½).
  * Drops count down to the next spread.
  * "NEXT PLAY" appears when the ink spreads after your next play.
* "This round" lists each word on one line: chips × Mult = score.
  * A seal or drop beside a word shows the ink touching it.
* Pages in the top bar are your Drafts. Gold dots are the round in the Chapter (Exercise, Test, Exam).

## Project layout

```
project.godot              Engine config. Autoloads: WordList, Meta, GameAudio, Game
scenes/main.tscn           The single scene. Its script builds the UI in code
tests/                     Headless smoke test and screenshot tool
scripts/
  data/game_data.gd        All tunable data: letters, Lexicons, blinds, modes, shop, Index
  core/                    Pure rules (no UI): Board, Hand, Tile, Word, RunState, Scorer, Shop,
                           Tutorial (the practice round's script, fixed hand and ink)
  autoload/
    game.gd                Round/run state machine (port of GameManager)
    meta.gd                Saved progression + settings  (user://meta_progress.json)
    word_list.gd           Dictionary lookup (binary search over data/wordlist.txt)
    game_audio.gd          Shuffled, cross-faded music and pooled SFX
  ui/
    ui_kit.gd              Palette, Theme and widget helpers
    main.gd                Screen switching, modals, toasts
    widgets/               BoardView, HandView, TileView, LexiconCard, RunTopBar,
                           Glyph (drawn icons), Pips (icon counters) and
                           TutorialCoach (spotlight overlay and coach bubble)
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

**The ink is new**, and so are its Lexicons (Blotter, Redaction, Ellipsis) and Exams
(Flood, Indelible ink). It was added after the port to give each round a board that
fights back.

**Bigger hand and board.**
* The hand starts at 10 tiles (Unity: 7) and grows by one per Exam, not per round.
* The board starts at 13×13 and grows to 17×17 (Unity: 9×9 to 13×13), with a new bonus-square layout.
* The bag holds about 140 tiles, and the early targets are higher to match.
* These numbers are a first guess and need playtesting.

The other changes from the port are:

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
