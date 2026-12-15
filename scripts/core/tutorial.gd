## The scripted practice round shown to new players (and replayable from the menu).
##
## One fixed round on the 13×13 board: a set hand, two ink blots in set places, the
## Verbosity Lexicon and a low target. A coach walks through it step by step:
##   placing a word on the star → chips × Mult → how the ink creeps → sealing a blot
##   (×2) → a spread and smudging (×½) → Lexicons → ending the round → scoring.
##
## Steps that ask for a play show "ghost" letters on the board. Only those squares accept
## tiles, and only with the right letter, so the round always plays out the same way.
## Game asks this class what's allowed; the TutorialCoach overlay shows the current step.
class_name Tutorial
extends RefCounted

const TARGET := 100   ## PLANE alone falls short; sealing the blot with TEA gets over it
const LEXICON := "verbosity"
## The starting hand, left to right. PLANE and TEA come from it; the rest is filler.
const HAND := "eplsatoner"
## One way in, through (8, 6): a tile there seals it.
const SEAL_BLOT := Vector2i(8, 5)
## Left open. After the second play it creeps one square, onto OPEN_BLOT_NEXT.
const OPEN_BLOT := Vector2i(12, 10)
const OPEN_BLOT_NEXT := Vector2i(11, 10)

## Each step:
##   title, text          what the coach says
##   ready_title/_text    said instead once the ghost tiles are all in place
##   anchors              parts of the screen to spotlight (see GameScreen.tutorial_anchor)
##   ready_anchors        spotlighted as well once the ghost tiles are in place
##   cells                board squares to spotlight
##   ghost                {square: letter} tiles to place this step
##   wait                 what moves the tutorial on: "next" (the coach's NEXT button),
##                        "play" (PLAY WORD), "end_round" (END ROUND) or "finish" (scoring)
##   at                   optional fixed bubble position, as a fraction of the screen
## "{target}" in a text stands for TARGET.
const STEPS := [
	{"id": "welcome", "wait": "next",
		"title": "Practice round",
		"text": "Spell words to reach each round's target score."},
	{"id": "target", "wait": "next", "anchors": ["score"],
		"title": "The target",
		"text": "Score {target} to pass this round. The bar fills as you place tiles; you can see your plays and reshuffles on the left-hand bar."},
	{"id": "first_word", "wait": "play", "anchors": ["hand"],
		"cells": [Vector2i(6, 8), Vector2i(7, 8), Vector2i(8, 8), Vector2i(9, 8), Vector2i(10, 8)],
		"ghost": {Vector2i(6, 8): "p", Vector2i(7, 8): "l", Vector2i(8, 8): "a", Vector2i(9, 8): "n",
			Vector2i(10, 8): "e"},
		"title": "Your first word",
		"text": "Drag P L A N E onto the outlined squares. The first word always covers the star.",
		"ready_anchors": ["play", "rows"],
		"ready_title": "Play it",
		"ready_text": "Each word scores blue chips × red Mult. The star doubles the score of any word on it. Press PLAY WORD."},
	{"id": "ink", "wait": "next",
		"cells": [SEAL_BLOT, Vector2i(8, 6), OPEN_BLOT, OPEN_BLOT_NEXT],
		"title": "Ink",
		"text": "Ink blots creep toward the center every other play. The dashed squares show where they go next."},
	{"id": "countdown", "wait": "next", "anchors": ["ink"],
		"title": "The countdown",
		"text": "The drops count down to the next spread. NEXT PLAY means the ink moves after your next word."},
	{"id": "seal", "wait": "play", "anchors": ["hand"],
		"cells": [SEAL_BLOT, Vector2i(8, 6), Vector2i(8, 7)],
		"ghost": {Vector2i(8, 6): "t", Vector2i(8, 7): "e"},
		"title": "Seal it",
		"text": "This blot has one way in. Block it: place T and E above the A to spell TEA.",
		"ready_anchors": ["play", "rows", "ink"],
		"ready_title": "Sealed",
		"ready_text": "Walled in, the blot is sealed. Words touching a sealed blot score ×2 Mult. Press PLAY WORD."},
	{"id": "spread", "wait": "next", "cells": [OPEN_BLOT, OPEN_BLOT_NEXT],
		"title": "It spread",
		"text": "The other blot crept a square. Words touching open ink are smudged: ×½ Mult. Seal it or avoid it."},
	{"id": "lexicons", "wait": "next", "anchors": ["lexicons"],
		"title": "Lexicons",
		"text": "Lexicons are bonuses you collect in a run. Verbosity adds +5 chips per letter. Lexicons light up when activated during scoring."},
	{"id": "end", "wait": "end_round", "anchors": ["end", "score"],
		"title": "Score the round",
		"text": "You're past the target with plays to spare. Press END ROUND to score every word on the board."},
	{"id": "scoring", "wait": "finish", "at": Vector2(0.4, 0.58),
		"title": "Scoring",
		"text": "Each word's bonuses are tagged under it, like Sealed ×2 on TEA. Press FINISH when you're done."},
]

var step: int = 0


func current() -> Dictionary:
	return STEPS[clampi(step, 0, STEPS.size() - 1)]


func count() -> int:
	return STEPS.size()


func wait() -> String:
	return str(current().get("wait", "next"))


func advance() -> void:
	step = mini(step + 1, STEPS.size() - 1)


## Info steps block the game until NEXT is pressed.
func blocks_input() -> bool:
	return wait() == "next"


## {square: letter} still to be placed this step.
func ghost() -> Dictionary:
	return current().get("ghost", {})


## The fixed round: replaces the random ink and hand that Game just dealt.
func setup_round(board: Board, hand: Hand) -> void:
	board.clear_ink()
	board.set_ink(SEAL_BLOT)
	board.set_ink(OPEN_BLOT)
	hand.tiles.clear()
	for ch in HAND:
		hand.tiles.append(Tile.new(ch))
	# Take the same letters out of the bag so the tile count stays honest.
	for t: Tile in hand.tiles:
		for i in hand.bag.size():
			if hand.bag[i].letter == t.letter:
				hand.bag.remove_at(i)
				break


## Tiles can only go on this step's ghost squares, and only with the right letter.
func can_place(p: Vector2i, tile: Tile) -> bool:
	var g := ghost()
	return g.has(p) and str(g[p]) == tile.letter


## True when every ghost square holds its letter from this play.
func is_ready(board: Board) -> bool:
	var g := ghost()
	if g.is_empty() or board.turn_cells.size() != g.size():
		return false
	for p: Vector2i in g:
		var t := board.get_tile(p)
		if t == null or t.letter != str(g[p]) or not board.is_turn_cell(p):
			return false
	return true


func can_submit(board: Board) -> bool:
	return wait() == "play" and is_ready(board)


## Letters the player still has to place this step (one entry per tile).
func letters_needed(board: Board) -> Array[String]:
	var out: Array[String] = []
	var g := ghost()
	for p: Vector2i in g:
		var t := board.get_tile(p)
		if t == null or t.letter != str(g[p]):
			out.append(str(g[p]))
	return out
