## Chips × Mult scoring for every word in a round, including bonus squares,
## Lexicon effects and Exam (boss) modifiers. Port of the Unity ScoreManager.
##
## Word score = round(chips × mult × cell-word multiplier)
##   chips: per-letter chips (after DL/TL and letter effects) + flat chip bonuses
##   mult:  starts at 1.0; Lexicons add (+) or multiply (×) in a fixed order; last of
##          all, ink: ×2 for each sealed blot the word touches, ×0.5 if it touches a
##          blot that can still spread (smudged)
class_name Scorer
extends RefCounted


class WordScore:
	extends RefCounted
	var word: Word
	var text: String = ""
	var chips: int = 0
	var mult: float = 1.0
	var score: int = 0
	var letter_chips: Array[int] = []   ## per-letter base chips, for display
	var bonuses: Array[String] = []     ## "Isogram +2×", one per bonus, for text
	## The same bonuses for drawing: {"kind", "label", "value"}. kind is "dl", "tl", "dw",
	## "tw" (bonus squares), "chips", "mult" (added Mult), "xmult" (multiplied Mult),
	## "seal" or "smudge" (ink).
	var parts: Array[Dictionary] = []
	var effects: Array[String] = []     ## Lexicon ids that fired
	var smudged: bool = false           ## touches a blot that can still spread
	var seals: int = 0                  ## sealed blots it touches

	func bonus(kind: String, label: String, value: String) -> void:
		bonuses.append("%s %s" % [label, value])
		parts.append({"kind": kind, "label": label, "value": value})

	func add_effect(id: String) -> void:
		if not effects.has(id):
			effects.append(id)


class Result:
	extends RefCounted
	var total: int = 0
	var words: Array[WordScore] = []


## Scores `words` (board words plus any earlier-play words that were later extended).
## `board_words` are the words currently on the board; crossings are measured against them.
## `bingo` is true when a single play this round used GameData.BINGO_TILES+ tiles (Pangram).
## `ink` is {"blots": Array[Dictionary], "cell_blot": {cell: blot index}} (see Board.blots).
static func score_words(words: Array[Word], board_words: Array[Word], board: Board,
		run: RunState, boss: int, bingo: bool, ink: Dictionary = {}) -> Result:
	var result := Result.new()
	if words.is_empty():
		return result

	var lex := run.lexicons
	var cross_cells := _crossing_cells(board_words)
	var rarest := _rarest_letter(words, board) if lex.has("hapax") else ""
	var featured := run.featured_letter if lex.has("glossary") else ""
	var neologism_stack := run.total_words_scored if lex.has("neologism") else 0
	var lexeme_bonus := 0.0
	if lex.has("lexeme"):
		lexeme_bonus = minf((words.size() - 1) * 0.3, 2.0)
	var chiasmus := lex.has("chiasmus") and _has_both_orientations(words)
	var pangram := lex.has("pangram") and bingo
	var couplet_lengths := {}
	if lex.has("couplet"):
		var counts := {}
		for w: Word in words:
			counts[w.text.length()] = int(counts.get(w.text.length(), 0)) + 1
		for length: int in counts:
			if int(counts[length]) >= 2:
				couplet_lengths[length] = true
	var anagram_seen := {}

	var ink_blots: Array = ink.get("blots", [])
	var cell_blot: Dictionary = ink.get("cell_blot", {})
	var sealing := boss != GameData.Boss.INDELIBLE
	var sealed_total := 0
	if sealing:
		for b: Dictionary in ink_blots:
			if bool(b["sealed"]):
				sealed_total += 1
	var seal_mult := GameData.INK_BLOTTER_MULT if lex.has("blotter") else GameData.INK_SEAL_MULT

	for w: Word in words:
		var ws := WordScore.new()
		ws.word = w
		ws.text = w.text
		var n := w.text.length()

		# ── Step 1: chips ────────────────────────────────────────────────────
		var chips := 0
		var cell_word_mult := 1
		for c: Vector2i in w.cells:
			var tile := board.get_tile(c)
			if tile == null:
				continue
			var base := run.chips_for(tile.letter)
			ws.letter_chips.append(base)
			var tc := base
			var up := tile.letter.to_upper()
			var mod := board.modifier_at(c)
			if mod == GameData.Cell.DOUBLE_LETTER:
				tc *= 2
				ws.bonus("dl", "DL '%s'" % up, "×2")
			elif mod == GameData.Cell.TRIPLE_LETTER:
				tc *= 3
				ws.bonus("tl", "TL '%s'" % up, "×3")
			elif mod == GameData.Cell.DOUBLE_WORD:
				cell_word_mult *= 2
			elif mod == GameData.Cell.TRIPLE_WORD:
				cell_word_mult *= 3

			if lex.has("confluence") and boss != GameData.Boss.NO_INTERSECTIONS and cross_cells.has(c):
				tc *= 2
				ws.bonus("chips", "Intersect '%s'" % up, "×2")
				ws.add_effect("confluence")
			if rarest != "" and tile.letter == rarest:
				tc *= 4
				ws.bonus("chips", "Hapax '%s'" % up, "×4")
				ws.add_effect("hapax")
			if featured != "" and tile.letter == featured:
				tc *= 2
				ws.bonus("chips", "Glossary '%s'" % up, "×2")
				ws.add_effect("glossary")
			if boss == GameData.Boss.VOWELS_WORTH_ZERO and GameData.is_vowel(tile.letter):
				tc = 0
			chips += tc

		if cell_word_mult > 1:
			ws.bonus("tw" if cell_word_mult % 3 == 0 else "dw", "Word square", "×%d" % cell_word_mult)

		var crossings := _crossing_count(w, board_words)

		if lex.has("verbosity"):
			chips += 5 * n
			ws.bonus("chips", "Verbosity", "+%d" % (5 * n))
			ws.add_effect("verbosity")
		if lex.has("acrostic") and not w.cells.is_empty():
			if board.is_open_edge(w.cells[0]) or board.is_open_edge(w.cells[w.cells.size() - 1]):
				chips += 25
				ws.bonus("chips", "Acrostic", "+25")
				ws.add_effect("acrostic")
		if pangram:
			chips += 50
			ws.bonus("chips", "Pangram", "+50")
			ws.add_effect("pangram")
		if lex.has("sesquipedalian") and n >= 9:
			chips += 25
			ws.bonus("chips", "Sesquipedalian", "+25")
			ws.add_effect("sesquipedalian")
		if chiasmus:
			chips += 20
			ws.bonus("chips", "Chiasmus", "+20")
			ws.add_effect("chiasmus")
		if lex.has("appendage") and n <= 3 and crossings > 0:
			chips += 30
			ws.bonus("chips", "Appendage", "+30")
			ws.add_effect("appendage")
		if couplet_lengths.has(n):
			chips += 25
			ws.bonus("chips", "Couplet", "+25")
			ws.add_effect("couplet")
		if lex.has("compendium"):
			var comp := 10 * lex.size()
			chips += comp
			ws.bonus("chips", "Compendium", "+%d" % comp)
			ws.add_effect("compendium")
		if lex.has("redaction") and sealed_total > 0:
			var red := GameData.INK_REDACTION_CHIPS * sealed_total
			chips += red
			ws.bonus("chips", "Redaction", "+%d" % red)
			ws.add_effect("redaction")

		ws.chips = chips

		# ── Step 2: multiplier ───────────────────────────────────────────────
		var mult := 1.0
		if lex.has("polysyllabic"):
			if n >= 5:
				mult += 0.5
				ws.bonus("mult", "5+ letters", "+0.5×")
			if n >= 7:
				mult += 1.0
				ws.bonus("mult", "7+ letters", "+1.0×")
			if n >= 10:
				mult += 2.0
				ws.bonus("mult", "10+ letters", "+2.0×")
			if n >= 5:
				ws.add_effect("polysyllabic")
		if lex.has("rare_letter"):
			for ch in w.text:
				if GameData.is_rare(ch):
					mult += 0.5
					ws.bonus("mult", "Rare '%s'" % ch.to_upper(), "+0.5×")
					ws.add_effect("rare_letter")
		if neologism_stack > 0:
			var neo := minf(neologism_stack * 0.1, 3.0)
			mult += neo
			ws.bonus("mult", "Neologism", "+%.1f×%s" % [neo, " (max)" if neo >= 3.0 else ""])
			ws.add_effect("neologism")
		if lex.has("portmanteau") and crossings >= 2:
			mult *= 2.0
			ws.bonus("xmult", "Portmanteau", "×2")
			ws.add_effect("portmanteau")
		if lex.has("loanword"):
			for i in n:
				if w.text[i] == "q" and (i + 1 >= n or w.text[i + 1] != "u"):
					mult += 3.0
					ws.bonus("mult", "Loanword Q", "+3×")
					ws.add_effect("loanword")
		if lex.has("palindrome") and _is_palindrome(w.text):
			mult *= 5.0
			ws.bonus("xmult", "Palindrome", "×5")
			ws.add_effect("palindrome")
		if lex.has("oxymoron") and w.text.contains("q") and _has_vowel(w.text):
			mult += 2.0
			ws.bonus("mult", "Oxymoron", "+2×")
			ws.add_effect("oxymoron")
		if lex.has("anagram"):
			var sorted_key := _sorted_letters(w.text)
			if anagram_seen.has(sorted_key):
				mult *= 2.0
				ws.bonus("xmult", "Anagram", "×2")
				ws.add_effect("anagram")
			anagram_seen[sorted_key] = true
		if lex.has("epigram"):
			if n == 3:
				mult += 2.0
				ws.bonus("mult", "Epigram 3L", "+2×")
				ws.add_effect("epigram")
			elif n == 4:
				mult += 1.5
				ws.bonus("mult", "Epigram 4L", "+1.5×")
				ws.add_effect("epigram")
		if lex.has("gemination"):
			var pairs := 0
			for i in n - 1:
				if w.text[i] == w.text[i + 1]:
					pairs += 1
			if pairs > 0:
				mult += pairs * 0.8
				ws.bonus("mult", "Gemination ×%d" % pairs, "+%.1f×" % (pairs * 0.8))
				ws.add_effect("gemination")
		var vowel_set := _distinct_vowels(w.text)
		if lex.has("syllabary") and vowel_set >= 3:
			mult += 1.5
			ws.bonus("mult", "Syllabary %dV" % vowel_set, "+1.5×")
			ws.add_effect("syllabary")
		if lex.has("isogram") and _is_isogram(w.text):
			mult += 2.0
			ws.bonus("mult", "Isogram", "+2×")
			ws.add_effect("isogram")
		if lex.has("epanalepsis") and n >= 2 and w.text[0] == w.text[n - 1]:
			mult += 1.5
			ws.bonus("mult", "Epanalepsis", "+1.5×")
			ws.add_effect("epanalepsis")
		if lex.has("litotes") and vowel_set <= 1:
			mult += 2.0
			ws.bonus("mult", "Litotes", "+2×")
			ws.add_effect("litotes")
		if lex.has("polyphony"):
			var max_freq := _max_letter_frequency(w.text)
			if max_freq >= 3:
				var pol := (max_freq - 2) * 0.8
				mult += pol
				ws.bonus("mult", "Polyphony ×%d" % (max_freq - 2), "+%.1f×" % pol)
				ws.add_effect("polyphony")
		if lexeme_bonus > 0.0:
			mult += lexeme_bonus
			ws.bonus("mult", "Lexeme", "+%.1f×" % lexeme_bonus)
			ws.add_effect("lexeme")

		# ── Step 3: ink ──────────────────────────────────────────────────────
		for i: int in _touched_blots(w, cell_blot):
			if sealing and bool((ink_blots[i] as Dictionary)["sealed"]):
				ws.seals += 1
			else:
				ws.smudged = true
		if ws.seals > 0:
			var factor := pow(seal_mult, ws.seals)
			mult *= factor
			if ws.seals == 1:
				ws.bonus("seal", "Sealed blot", "×%s" % fmt_factor(factor))
			else:
				ws.bonus("seal", "%d sealed blots" % ws.seals, "×%s" % fmt_factor(factor))
			if lex.has("blotter"):
				ws.add_effect("blotter")
		if ws.smudged:
			mult *= GameData.INK_SMUDGE_MULT
			ws.bonus("smudge", "Smudged by ink", "×%s" % fmt_factor(GameData.INK_SMUDGE_MULT))

		ws.mult = mult * cell_word_mult
		ws.score = roundi(chips * mult * cell_word_mult)
		result.total += ws.score
		result.words.append(ws)

	return result


# ── Helpers ───────────────────────────────────────────────────────────────────
## Indexes of the blots that touch (share an edge with) any of the word's tiles.
static func _touched_blots(word: Word, cell_blot: Dictionary) -> Array[int]:
	var found: Array[int] = []
	if cell_blot.is_empty():
		return found
	for c: Vector2i in word.cells:
		for d: Vector2i in Board.DIRS:
			var n: Vector2i = c + d
			if cell_blot.has(n):
				var i: int = cell_blot[n]
				if not found.has(i):
					found.append(i)
	return found


## "2" for 2.0, "0.5" for 0.5.
static func fmt_factor(x: float) -> String:
	return str(int(x)) if is_equal_approx(x, roundf(x)) else "%.1f" % x


## Cells covered by both a horizontal and a vertical word.
static func _crossing_cells(board_words: Array[Word]) -> Dictionary:
	var h := {}
	var crossing := {}
	for w: Word in board_words:
		if w.horizontal:
			for c: Vector2i in w.cells:
				h[c] = true
	for w: Word in board_words:
		if not w.horizontal:
			for c: Vector2i in w.cells:
				if h.has(c):
					crossing[c] = true
	return crossing


## How many board words of the other orientation share a tile with `word`.
static func _crossing_count(word: Word, board_words: Array[Word]) -> int:
	var count := 0
	for other: Word in board_words:
		if other.horizontal != word.horizontal and word.shares_cell_with(other):
			count += 1
	return count


## Lowest-weight (rarest) letter among the scored words' tiles.
static func _rarest_letter(words: Array[Word], board: Board) -> String:
	var rarest := ""
	var lowest := INF
	for w: Word in words:
		for c: Vector2i in w.cells:
			var tile := board.get_tile(c)
			if tile == null:
				continue
			var weight := GameData.letter_weight(tile.letter)
			if weight < lowest:
				lowest = weight
				rarest = tile.letter
	return rarest


static func _has_both_orientations(words: Array[Word]) -> bool:
	var has_h := false
	var has_v := false
	for w: Word in words:
		if w.horizontal:
			has_h = true
		else:
			has_v = true
	return has_h and has_v


static func _is_palindrome(s: String) -> bool:
	var n := s.length()
	for i in (n >> 1):
		if s[i] != s[n - 1 - i]:
			return false
	return true


static func _has_vowel(s: String) -> bool:
	for ch in s:
		if GameData.is_vowel(ch):
			return true
	return false


static func _distinct_vowels(s: String) -> int:
	var seen := {}
	for ch in s:
		if GameData.is_vowel(ch):
			seen[ch] = true
	return seen.size()


static func _is_isogram(s: String) -> bool:
	var seen := {}
	for ch in s:
		if seen.has(ch):
			return false
		seen[ch] = true
	return true


static func _max_letter_frequency(s: String) -> int:
	var freq := {}
	var best := 0
	for ch in s:
		freq[ch] = int(freq.get(ch, 0)) + 1
		best = maxi(best, int(freq[ch]))
	return best


static func _sorted_letters(s: String) -> String:
	var letters := PackedStringArray()
	for ch in s:
		letters.append(ch)
	letters.sort()
	return "".join(letters)
