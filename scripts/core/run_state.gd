## Everything about the current run: chapter/blind progress, Drafts (lives), gold,
## Lexicons, hand size, open board radius and per-run letter upgrades.
## Port of the Unity RunManager.
class_name RunState
extends RefCounted

var mode: Dictionary = {}
var edition: int = 0

var max_antes: int = 6
var max_lexicons: int = 5
var max_lives: int = 3
var infinite: bool = false

var ante: int = 1                 ## "Chapter"
var blind: int = 0                ## 0 Exercise, 1 Test, 2 Exam (boss)
var lives: int = 3                ## "Drafts"
var gold: int = 0
var score: int = 0                ## score banked toward the current blind
var hand_size: int = 10
var radius: int = 6
var exams_cleared: int = 0

var lexicons: Array[String] = []
var letter_bonus: Dictionary = {}  ## letter -> extra chips (shop upgrades + Etymology research)
var bonus_redraws: int = 0
var boost_pct: int = 0             ## "Head Start": % of next target pre-scored
var featured_letter: String = "e"  ## The Glossary
var is_starter_pick: bool = false
var target_override: int = 0       ## the tutorial's fixed target (0 = use the blind table)

# Stats (end screen, challenges, Neologism)
var total_words_scored: int = 0
var highest_word_score: int = 0
var best_word: String = ""
var longest_word_length: int = 0
var max_lexicons_held: int = 0
var _scored_words: Dictionary = {}


## Returns a copy of `base_mode` with Scholar Edition penalties applied.
static func apply_edition(base_mode: Dictionary, p_edition: int) -> Dictionary:
	var m := base_mode.duplicate(true)
	if p_edition >= 1:
		m["score_multiplier"] = float(m["score_multiplier"]) * 0.85
	if p_edition >= 2:
		m["lives"] = mini(int(m["lives"]), 2)
	if p_edition >= 3:
		m["gold"] = maxi(int(m["gold"]) - 2, -2)
	return m


func start(p_mode: Dictionary, p_edition: int, gold_bonus: int, hand_bonus: int, research: Dictionary) -> void:
	edition = p_edition
	mode = apply_edition(p_mode, p_edition)
	infinite = bool(mode["infinite"])
	max_antes = int(mode["antes"])
	max_lexicons = int(mode["lexicon_slots"])
	max_lives = int(mode["lives"])
	lives = max_lives
	gold = int(mode["gold"]) + gold_bonus
	hand_size = mini(int(mode["hand_size"]) + hand_bonus, GameData.MAX_HAND_SIZE)
	radius = int(mode["radius"])
	is_starter_pick = bool(mode["starter_lexicon"]) and not bool(mode["no_upgrades"])

	ante = 1
	blind = 0
	score = 0
	exams_cleared = 0
	bonus_redraws = 0
	boost_pct = 0
	lexicons.clear()
	letter_bonus = research.duplicate()
	total_words_scored = 0
	highest_word_score = 0
	best_word = ""
	longest_word_length = 0
	max_lexicons_held = 0
	_scored_words.clear()
	roll_featured_letter()

	var starting := str(mode.get("starting_lexicon", ""))
	if starting != "":
		add_lexicon(starting)
		is_starter_pick = false


# ── Letters ───────────────────────────────────────────────────────────────────
func chips_for(letter: String) -> int:
	return GameData.letter_base_chips(letter) + int(letter_bonus.get(letter, 0))


func upgrade_letter(letter: String, amount: int) -> void:
	letter_bonus[letter] = int(letter_bonus.get(letter, 0)) + amount


func roll_featured_letter() -> void:
	var i := randi_range(0, GameData.ALPHABET.length() - 1)
	featured_letter = GameData.ALPHABET[i]


# ── Blinds ────────────────────────────────────────────────────────────────────
func is_boss() -> bool:
	return blind == 2


func stage_name() -> String:
	return GameData.stage_name(blind)


## Blind data for the current chapter. Chapters past the authored table (Infinite mode)
## keep scaling from the last authored chapter.
func blind_data() -> Dictionary:
	var table_size := GameData.BLINDS.size()
	if ante <= table_size:
		return GameData.BLINDS[ante - 1][blind]
	var last: Dictionary = GameData.BLINDS[table_size - 1][blind]
	var over := ante - table_size
	var boss_mod: int = GameData.Boss.NONE
	if blind == 2:
		boss_mod = GameData.BOSS_ROTATION[(over - 1) % GameData.BOSS_ROTATION.size()]
	return {
		"target": roundi(float(last["target"]) * pow(GameData.INFINITE_TARGET_GROWTH, over)),
		"gold": int(last["gold"]) + over,
		"boss": boss_mod,
	}


func current_target() -> int:
	if target_override > 0:
		return target_override
	var raw := float(blind_data()["target"])
	var mult := float(mode.get("score_multiplier", 1.0))
	if mult <= 0.0:
		mult = 1.0
	return maxi(1, roundi(raw / mult))


func current_gold_reward() -> int:
	return int(blind_data()["gold"])


func boss_modifier() -> int:
	if not is_boss():
		return GameData.Boss.NONE
	return int(blind_data()["boss"])


func chapter_label() -> String:
	if infinite:
		return "Chapter %d  ·  %s" % [ante, stage_name()]
	return "Chapter %d / %d  ·  %s" % [ante, max_antes, stage_name()]


## Moves to the next blind (or chapter). Returns false when the run has been won.
func advance_blind() -> bool:
	score = 0
	blind += 1
	if blind > 2:
		blind = 0
		ante += 1
		if not infinite and ante > max_antes:
			return false
	roll_featured_letter()
	return true


## Called after an Exam is cleared: one more tile in hand, and the open board grows at
## the mode's thresholds.
func on_exam_cleared() -> Dictionary:
	exams_cleared += 1
	hand_size = mini(hand_size + 1, GameData.MAX_HAND_SIZE)
	var prev_radius := radius
	var expand_at: Array = mode.get("board_expand_at", [1, 2])
	if radius < Board.CENTER.x and expand_at.has(exams_cleared):
		radius += 1
	return {
		"board_expanded": radius > prev_radius,
		"prev_radius": prev_radius,
		"new_radius": radius,
		"prev_size": prev_radius * 2 + 1,
		"new_size": radius * 2 + 1,
		"hand_size": hand_size,
	}


# ── Ink ───────────────────────────────────────────────────────────────────────
## Blots of ink at the start of this round: 2 / 3 / 3 for Exercise / Test / Exam, one
## more every two chapters, and fewer on boards smaller than 13×13.
func ink_blots() -> int:
	var n: int = GameData.INK_BASE_BLOTS[blind] + floori((ante - 1) / 2.0)
	var side := radius * 2 + 1
	if side < 13:
		n = maxi(1, roundi(n * side * side / 169.0))
	return mini(n, 8)


## Cells each blot creeps per spread: 1, or 2 from Chapter 4.
func ink_speed() -> int:
	return 1 if ante < 4 else 2


## Plays between spreads: every other play, or every play under the Flood Exam.
func ink_interval() -> int:
	return 1 if boss_modifier() == GameData.Boss.FLOOD else GameData.INK_SPREAD_EVERY


# ── Lives & gold ──────────────────────────────────────────────────────────────
func lose_life() -> void:
	lives = maxi(0, lives - 1)


func earn_gold(amount: int) -> void:
	gold += amount


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	return true


# ── Lexicons ──────────────────────────────────────────────────────────────────
func has_lexicon(id: String) -> bool:
	return lexicons.has(id)


func can_add_lexicon() -> bool:
	return lexicons.size() < max_lexicons


func add_lexicon(id: String) -> bool:
	if not can_add_lexicon() or lexicons.has(id) or GameData.lexicon(id).is_empty():
		return false
	lexicons.append(id)
	max_lexicons_held = maxi(max_lexicons_held, lexicons.size())
	return true


static func sell_value(id: String) -> int:
	var cost := int(GameData.lexicon(id).get("cost", 2))
	return maxi(1, floori(cost / 2.0))


func sell_lexicon(id: String) -> void:
	if not lexicons.has(id):
		return
	lexicons.erase(id)
	earn_gold(sell_value(id))


# ── Stats ─────────────────────────────────────────────────────────────────────
func register_scored_word(text: String, word_score: int) -> void:
	if not _scored_words.has(text):
		_scored_words[text] = true
		total_words_scored += 1
	if word_score > highest_word_score:
		highest_word_score = word_score
		best_word = text
	longest_word_length = maxi(longest_word_length, text.length())
	max_lexicons_held = maxi(max_lexicons_held, lexicons.size())
