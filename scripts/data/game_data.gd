## Static design data for the whole game.
## Ported from the Unity ScriptableObject assets (Letters, Lexicon, Blinds, RunConfigs)
## and the hard-coded tables in MetaProgressionManager / IndexUI.
## Edit values here to rebalance the game.
class_name GameData
extends RefCounted

# ── Enums ─────────────────────────────────────────────────────────────────────
enum State { MAIN_MENU, DRAWING, PLACEMENT, SCORING, SHOP, UPGRADE, GAME_OVER, VICTORY }

enum Boss {
	NONE,
	NO_SHORT_WORDS,      ## Words of 3 letters or fewer don't count toward score
	VOWELS_WORTH_ZERO,   ## Vowels contribute 0 chips
	NO_INTERSECTIONS,    ## Intersection chip-doubling (Confluence) disabled
	DOUBLE_REDRAW_COST,  ## Each reshuffle costs 2 charges instead of 1
	RARE_TILES_LOCKED,   ## Rare letters (Q/Z/X/J) cannot be placed
	FLOOD,               ## The ink spreads after every play
	INDELIBLE,           ## Ink can't be sealed: every word touching ink is smudged
}

enum Cell { NONE, DOUBLE_LETTER, TRIPLE_LETTER, DOUBLE_WORD, TRIPLE_WORD }

enum ShopItem { LEXICON, LETTER_UPGRADE, EXTRA_REDRAW, SCORE_BOOST, LIFE_RESTORE }

# ── Round rules ───────────────────────────────────────────────────────────────
const BASE_REDRAWS := 3
const MAX_WORD_PLAYS := 5
const MAX_HAND_SIZE := 14
const BINGO_TILES := 7          ## Tiles in one play needed for the Pangram bonus
const BAG_COPIES := 14.0        ## Bag holds round(weight × BAG_COPIES) of each letter

# ── Ink ───────────────────────────────────────────────────────────────────────
## Blots of ink start on the board each round. Every other play each blot creeps
## toward the centre; tiles block it. A blot with nowhere left to go is sealed.
const INK_SPREAD_EVERY := 2     ## Plays between spreads (1 under the Flood Exam)
const INK_SEAL_MULT := 2.0      ## Words touching a sealed blot
const INK_BLOTTER_MULT := 3.0   ## ...with the Blotter Lexicon
const INK_SMUDGE_MULT := 0.5    ## Words touching a blot that can still spread
const INK_REDACTION_CHIPS := 15 ## Redaction: chips per sealed blot, on every word
const INK_BASE_BLOTS := [2, 3, 3]  ## Exercise, Test, Exam (more in later chapters)
const STAGE_NAMES := ["Exercise", "Test", "Exam"]

# ── Letters ───────────────────────────────────────────────────────────────────
## chips  = base chip value when the letter appears in a scored word
## weight = relative draw weight (bag holds round(weight * 10) copies, min 1)
const LETTERS := {
	"a": {"chips": 1, "weight": 0.9},
	"b": {"chips": 3, "weight": 0.2},
	"c": {"chips": 3, "weight": 0.2},
	"d": {"chips": 2, "weight": 0.4},
	"e": {"chips": 1, "weight": 1.2},
	"f": {"chips": 4, "weight": 0.2},
	"g": {"chips": 2, "weight": 0.3},
	"h": {"chips": 4, "weight": 0.2},
	"i": {"chips": 1, "weight": 0.9},
	"j": {"chips": 8, "weight": 0.1},
	"k": {"chips": 5, "weight": 0.1},
	"l": {"chips": 1, "weight": 0.4},
	"m": {"chips": 3, "weight": 0.2},
	"n": {"chips": 1, "weight": 0.6},
	"o": {"chips": 1, "weight": 0.8},
	"p": {"chips": 3, "weight": 0.2},
	"q": {"chips": 10, "weight": 0.1},
	"r": {"chips": 1, "weight": 0.6},
	"s": {"chips": 1, "weight": 0.4},
	"t": {"chips": 1, "weight": 0.6},
	"u": {"chips": 1, "weight": 0.4},
	"v": {"chips": 4, "weight": 0.2},
	"w": {"chips": 4, "weight": 0.2},
	"x": {"chips": 8, "weight": 0.1},
	"y": {"chips": 4, "weight": 0.2},
	"z": {"chips": 10, "weight": 0.1},
}

const ALPHABET := "abcdefghijklmnopqrstuvwxyz"
const RARE_LETTERS := "qzxj"
const VOWELS := "aeiou"

# ── Lexicon entries (the game's "jokers") ────────────────────────────────────
## tier = discovery tier: 1 available from the start, 2 after the first win, 3 after three wins.
const LEXICONS := [
	{"id": "hapax", "name": "Hapax Legomenon", "cost": 6, "tier": 2,
		"desc": "The rarest letter among your scored words scores ×4 chips.",
		"tag": ["×4", "chips", "the rarest letter scored"],
		"flavor": "A word that appears only once in all of recorded literature."},
	{"id": "portmanteau", "name": "Portmanteau", "cost": 7, "tier": 2,
		"desc": "Any word that crosses 2+ other words scores ×2 Mult.",
		"tag": ["×2", "xmult", "word crosses 2+ words"],
		"flavor": "Two words crammed into one — like 'brunch' or 'smog'."},
	{"id": "loanword", "name": "Loanword", "cost": 5, "tier": 1,
		"desc": "Each Q not followed by U gives +3 Mult.",
		"tag": ["+3×", "mult", "per Q without a U"],
		"flavor": "Borrowed from another language, Q and all."},
	{"id": "palindrome", "name": "Palindrome", "cost": 8, "tier": 2,
		"desc": "Words that read the same forwards and backwards score ×5 Mult.",
		"tag": ["×5", "xmult", "palindromes"],
		"flavor": "The same forwards as backwards — 'racecar', 'level', 'noon'."},
	{"id": "pangram", "name": "Pangram", "cost": 6, "tier": 1,
		"desc": "Use 7+ tiles (or your whole hand) in a single play this round: every word scores +50 chips.",
		"tag": ["+50", "chips", "all words, after a 7-tile play"],
		"flavor": "The quick brown fox jumps over the lazy dog."},
	{"id": "neologism", "name": "Neologism", "cost": 7, "tier": 2,
		"desc": "Each unique word you've scored this run adds +0.1 Mult (max +3).",
		"tag": ["+0.1×", "mult", "per word this run (max +3×)"],
		"flavor": "New words bubble up. Keep coining."},
	{"id": "anagram", "name": "Anagram", "cost": 5, "tier": 2,
		"desc": "A word that uses the exact same letters as an earlier word this round: ×2 Mult.",
		"tag": ["×2", "xmult", "anagram of an earlier word"],
		"flavor": "The same letters, rearranged. SILENT = LISTEN."},
	{"id": "oxymoron", "name": "Oxymoron", "cost": 4, "tier": 3,
		"desc": "Words with Q and a common vowel in the same word: +2 Mult.",
		"tag": ["+2×", "mult", "a Q and a vowel"],
		"flavor": "A self-contradicting pair — like 'deafening silence'."},
	{"id": "sesquipedalian", "name": "Sesquipedalian", "cost": 5, "tier": 3,
		"desc": "Words of 9+ letters score an additional +25 chips.",
		"tag": ["+25", "chips", "9+ letters"],
		"flavor": "Given to using long words. Ironically, also a long word."},
	{"id": "glossary", "name": "The Glossary", "cost": 6, "tier": 2,
		"desc": "Each blind a random letter is 'featured' — it scores double chips.",
		"tag": ["×2", "chips", "the featured letter"],
		"flavor": "Every round, one letter gets its moment to shine."},
	{"id": "polysyllabic", "name": "Polysyllabic", "cost": 6, "tier": 3,
		"desc": "5+ letters: +0.5×\n7+ letters: +1.0×\n10+ letters: +2.0× (cumulative)",
		"tag": ["+0.5×", "mult", "5+ letters, more at 7 and 10"],
		"flavor": "The longer the word, the more it commands."},
	{"id": "rare_letter", "name": "Rare Letter", "cost": 5, "tier": 2,
		"desc": "Q, Z, X, and J each add +0.5× Mult.",
		"tag": ["+0.5×", "mult", "per Q, Z, X or J"],
		"flavor": "Uncommon letters carry uncommon power."},
	{"id": "confluence", "name": "Confluence", "cost": 7, "tier": 3,
		"desc": "Tiles shared between crossing words score double chips.",
		"tag": ["×2", "chips", "tiles where words cross"],
		"flavor": "Where words meet, power compounds."},
	{"id": "epigram", "name": "Epigram", "cost": 5, "tier": 1,
		"desc": "3-letter words: +2× Mult\n4-letter words: +1.5× Mult",
		"tag": ["+2×", "mult", "3 letters (+1.5× for 4)"],
		"flavor": "Brevity amplified."},
	{"id": "verbosity", "name": "Verbosity", "cost": 5, "tier": 1,
		"desc": "Each word scores +5 chips per letter.",
		"tag": ["+5", "chips", "per letter"],
		"flavor": "Words multiply. So do words about words."},
	{"id": "gemination", "name": "Gemination", "cost": 6, "tier": 1,
		"desc": "Each adjacent repeated letter pair (LL, SS, TT...) adds +0.8× Mult.",
		"tag": ["+0.8×", "mult", "per double letter"],
		"flavor": "The stutter becomes strength."},
	{"id": "syllabary", "name": "Syllabary", "cost": 6, "tier": 1,
		"desc": "Words with 3 or more distinct vowels score +1.5× Mult.",
		"tag": ["+1.5×", "mult", "3+ different vowels"],
		"flavor": "Vowels carry the voice."},
	{"id": "acrostic", "name": "Acrostic", "cost": 6, "tier": 1,
		"desc": "Words starting or ending on the edge of the open board score +25 chips.",
		"tag": ["+25", "chips", "starts or ends on the edge"],
		"flavor": "The margins hold power."},
	{"id": "lexeme", "name": "Lexeme", "cost": 7, "tier": 3,
		"desc": "Each valid word beyond the first adds +0.3× Mult to all words this round (max +2×).",
		"tag": ["+0.3×", "mult", "all words, per extra word"],
		"flavor": "A denser board earns a denser reward."},
	{"id": "isogram", "name": "Isogram", "cost": 5, "tier": 1,
		"desc": "Words with no repeated letters score +2× Mult.",
		"tag": ["+2×", "mult", "no repeated letters"],
		"flavor": "Every letter earns its place."},
	{"id": "epanalepsis", "name": "Epanalepsis", "cost": 5, "tier": 1,
		"desc": "Words that start and end with the same letter score +1.5× Mult.",
		"tag": ["+1.5×", "mult", "same first and last letter"],
		"flavor": "The end echoes the beginning."},
	{"id": "chiasmus", "name": "Chiasmus", "cost": 6, "tier": 1,
		"desc": "If the round has at least one horizontal AND one vertical word, each word scores +20 chips.",
		"tag": ["+20", "chips", "if words run across and down"],
		"flavor": "The crossing is the point."},
	{"id": "appendage", "name": "Appendage", "cost": 5, "tier": 1,
		"desc": "Short words (3 letters or fewer) that cross another word score +30 chips.",
		"tag": ["+30", "chips", "crossing words of 3 or less"],
		"flavor": "A small word in a busy grid is worth twice its letters."},
	{"id": "litotes", "name": "Litotes", "cost": 6, "tier": 2,
		"desc": "Words with at most 1 distinct vowel score +2× Mult.",
		"tag": ["+2×", "mult", "one vowel at most"],
		"flavor": "Not a bad word."},
	{"id": "polyphony", "name": "Polyphony", "cost": 6, "tier": 2,
		"desc": "If any letter appears 3+ times in a word: +(occurrences - 2) × 0.8 Mult.",
		"tag": ["+0.8×", "mult", "per 3rd+ copy of a letter"],
		"flavor": "Repetition earns resonance."},
	{"id": "couplet", "name": "Couplet", "cost": 7, "tier": 3,
		"desc": "When 2+ words of the same length are scored in one round, each scores +25 chips.",
		"tag": ["+25", "chips", "two words the same length"],
		"flavor": "Two words of one measure."},
	{"id": "compendium", "name": "Compendium", "cost": 8, "tier": 3,
		"desc": "Each word scores +10 chips per Lexicon you hold.",
		"tag": ["+10", "chips", "per Lexicon you hold"],
		"flavor": "The more you know, the more every word is worth."},
	{"id": "blotter", "name": "Blotter", "cost": 6, "tier": 1,
		"desc": "Words touching a sealed blot score ×3 Mult instead of ×2.",
		"tag": ["×3", "seal", "sealed ink, instead of ×2"],
		"flavor": "It soaks up whatever the pen lets slip."},
	{"id": "redaction", "name": "Redaction", "cost": 5, "tier": 1,
		"desc": "Each sealed blot adds +15 chips to every word this round.",
		"tag": ["+15", "chips", "all words, per sealed blot"],
		"flavor": "What's blacked out still says something."},
	{"id": "ellipsis", "name": "Ellipsis", "cost": 5, "tier": 1,
		"desc": "The ink skips its first spread each round.",
		"tag": ["SKIP", "ink", "the ink's first spread"],
		"flavor": "A pause... before the stain."},
]

# ── Blinds (Chapters × Exercise/Test/Exam) ────────────────────────────────────
## BLINDS[ante - 1][blind] -> {target, gold, boss, boss_desc}
const BLINDS := [
	[
		{"target": 50, "gold": 3, "boss": Boss.NONE},
		{"target": 90, "gold": 4, "boss": Boss.NONE},
		{"target": 140, "gold": 5, "boss": Boss.NO_SHORT_WORDS},
	],
	[
		{"target": 250, "gold": 4, "boss": Boss.NONE},
		{"target": 380, "gold": 5, "boss": Boss.NONE},
		{"target": 550, "gold": 6, "boss": Boss.VOWELS_WORTH_ZERO},
	],
	[
		{"target": 750, "gold": 5, "boss": Boss.NONE},
		{"target": 1050, "gold": 6, "boss": Boss.NONE},
		{"target": 1400, "gold": 7, "boss": Boss.FLOOD},
	],
	[
		{"target": 1900, "gold": 6, "boss": Boss.NONE},
		{"target": 2700, "gold": 7, "boss": Boss.NONE},
		{"target": 3700, "gold": 8, "boss": Boss.DOUBLE_REDRAW_COST},
	],
	[
		{"target": 4800, "gold": 7, "boss": Boss.NONE},
		{"target": 7200, "gold": 8, "boss": Boss.NONE},
		{"target": 10000, "gold": 9, "boss": Boss.RARE_TILES_LOCKED},
	],
	[
		{"target": 13000, "gold": 8, "boss": Boss.NONE},
		{"target": 19000, "gold": 9, "boss": Boss.NONE},
		{"target": 26000, "gold": 10, "boss": Boss.INDELIBLE},
	],
	[
		{"target": 35000, "gold": 9, "boss": Boss.NONE},
		{"target": 52000, "gold": 10, "boss": Boss.NONE},
		{"target": 70000, "gold": 11, "boss": Boss.VOWELS_WORTH_ZERO},
	],
	[
		{"target": 90000, "gold": 10, "boss": Boss.NONE},
		{"target": 135000, "gold": 11, "boss": Boss.NONE},
		{"target": 180000, "gold": 12, "boss": Boss.NO_INTERSECTIONS},
	],
]

## Infinite mode: targets past the last authored chapter grow by this factor per chapter.
const INFINITE_TARGET_GROWTH := 1.5
## Boss rotation used for chapters past the authored table.
const BOSS_ROTATION := [
	Boss.NO_SHORT_WORDS, Boss.VOWELS_WORTH_ZERO, Boss.FLOOD, Boss.NO_INTERSECTIONS,
	Boss.DOUBLE_REDRAW_COST, Boss.RARE_TILES_LOCKED, Boss.INDELIBLE,
]

const BOSS_INFO := {
	Boss.NONE: {"name": "", "desc": ""},
	Boss.NO_SHORT_WORDS: {"name": "NO SHORT WORDS",
		"desc": "Words of 3 letters or fewer don't count."},
	Boss.VOWELS_WORTH_ZERO: {"name": "VOWELS WORTH ZERO",
		"desc": "Vowels are worth 0 chips."},
	Boss.NO_INTERSECTIONS: {"name": "NO INTERSECTIONS",
		"desc": "Intersection bonuses are disabled."},
	Boss.DOUBLE_REDRAW_COST: {"name": "DOUBLE RESHUFFLE COST",
		"desc": "Each reshuffle costs 2 charges."},
	Boss.RARE_TILES_LOCKED: {"name": "RARE TILES LOCKED",
		"desc": "Rare letters (Q/Z/X/J) cannot be placed."},
	Boss.FLOOD: {"name": "FLOOD",
		"desc": "The ink spreads after every play, not every other play."},
	Boss.INDELIBLE: {"name": "INDELIBLE INK",
		"desc": "Ink can't be sealed: every word touching ink is smudged."},
}

# ── Game modes & Scholar profiles ─────────────────────────────────────────────
## unlock_key empty = always available (shown under NEW RUN); otherwise a Scholar profile.
## score_multiplier divides blind targets (2.0 = half targets).
## board_expand_at = which Exams-cleared counts grow the open board by one ring.
## hand_size grows by one tile with every Exam cleared (up to MAX_HAND_SIZE).
const MODES := [
	{"id": "standard", "name": "Standard",
		"desc": "The full roguelike experience. 6 chapters, full economy, all Lexicon effects.",
		"accent": Color(0.278, 0.435, 0.302),
		"lives": 3, "gold": 0, "hand_size": 10, "radius": 6, "lexicon_slots": 5,
		"antes": 6, "score_multiplier": 1.0, "board_expand_at": [1, 2],
		"no_shop": false, "no_upgrades": false, "infinite": false, "starter_lexicon": true,
		"starting_lexicon": "", "unlock_key": "", "unlock_hint": ""},
	{"id": "quick", "name": "Quick Run",
		"desc": "3 chapters, ~15 minutes. Easier targets, no free Lexicon picks — buy everything from the Shop.",
		"accent": Color(0.42, 0.439, 0.278),
		"lives": 3, "gold": 4, "hand_size": 10, "radius": 6, "lexicon_slots": 5,
		"antes": 3, "score_multiplier": 2.0, "board_expand_at": [1, 2],
		"no_shop": false, "no_upgrades": true, "infinite": false, "starter_lexicon": false,
		"starting_lexicon": "", "unlock_key": "", "unlock_hint": ""},
	{"id": "infinite", "name": "Infinite",
		"desc": "There is no end. Exams escalate forever — how far can you go?",
		"accent": Color(0.557, 0.271, 0.678),
		"lives": 3, "gold": 0, "hand_size": 10, "radius": 6, "lexicon_slots": 5,
		"antes": 0, "score_multiplier": 1.0, "board_expand_at": [1, 2],
		"no_shop": false, "no_upgrades": false, "infinite": true, "starter_lexicon": true,
		"starting_lexicon": "", "unlock_key": "", "unlock_hint": ""},
	{"id": "archivist", "name": "The Archivist",
		"desc": "Begins with extra gold but can hold fewer Lexicons. Master the economy or drown in it.",
		"accent": Color(0.502, 0.4, 0.251),
		"lives": 3, "gold": 2, "hand_size": 10, "radius": 6, "lexicon_slots": 4,
		"antes": 6, "score_multiplier": 1.0, "board_expand_at": [1, 2],
		"no_shop": false, "no_upgrades": false, "infinite": false, "starter_lexicon": true,
		"starting_lexicon": "", "unlock_key": "archivist",
		"unlock_hint": "Win a Standard run to unlock."},
	{"id": "philologist", "name": "The Philologist",
		"desc": "Starts with the Neologism Lexicon already active and a hand of 8 — breadth over depth.",
		"accent": Color(0.278, 0.388, 0.502),
		"lives": 3, "gold": 0, "hand_size": 8, "radius": 6, "lexicon_slots": 5,
		"antes": 6, "score_multiplier": 1.0, "board_expand_at": [1, 2],
		"no_shop": false, "no_upgrades": false, "infinite": false, "starter_lexicon": false,
		"starting_lexicon": "neologism", "unlock_key": "philologist",
		"unlock_hint": "Score 250 unique words across all runs to unlock."},
	{"id": "cryptographer", "name": "The Cryptographer",
		"desc": "Wealthy but inflexible — no free Lexicon picks, ever. Starts with 8 gold; buy everything.",
		"accent": Color(0.251, 0.4, 0.427),
		"lives": 3, "gold": 8, "hand_size": 10, "radius": 6, "lexicon_slots": 5,
		"antes": 6, "score_multiplier": 1.0, "board_expand_at": [1, 2],
		"no_shop": false, "no_upgrades": true, "infinite": false, "starter_lexicon": false,
		"starting_lexicon": "", "unlock_key": "cryptographer",
		"unlock_hint": "Win a Quick Run without losing a Draft to unlock."},
	{"id": "etymologist", "name": "The Etymologist",
		"desc": "Starts on a cramped 9×9 board with a hand of 13. Density is the only strategy.",
		"accent": Color(0.435, 0.251, 0.388),
		"lives": 3, "gold": 0, "hand_size": 13, "radius": 4, "lexicon_slots": 5,
		"antes": 6, "score_multiplier": 1.0, "board_expand_at": [1, 2],
		"no_shop": false, "no_upgrades": false, "infinite": false, "starter_lexicon": true,
		"starting_lexicon": "", "unlock_key": "etymologist",
		"unlock_hint": "Reach Chapter 4 in Infinite mode to unlock."},
]

## Scholar editions: each win at edition N unlocks edition N+1 (max 4).
const EDITION_NAMES := ["Standard", "Revised", "Annotated", "Critical", "Definitive"]
const EDITION_DESCS := [
	"No extra difficulty.",
	"All targets are about 18% higher.",
	"Harder targets; at most 2 Drafts.",
	"Harder targets; at most 2 Drafts; start with 2 less gold.",
	"Every Edition penalty combined. The true test.",
]

# ── Shop ──────────────────────────────────────────────────────────────────────
const SHOP_LEXICON_SLOTS := 2
const SHOP_MISC_SLOTS := 3
## Miscellaneous shop items (the Unity build defined the item types but shipped none).
const SHOP_MISC := [
	{"type": ShopItem.EXTRA_REDRAW, "name": "Spare Eraser", "cost": 5, "value": 1,
		"desc": "+1 Reshuffle every round for the rest of the run."},
	{"type": ShopItem.LIFE_RESTORE, "name": "Fresh Draft", "cost": 6, "value": 1,
		"desc": "Restore 1 Draft (up to your starting maximum)."},
	{"type": ShopItem.SCORE_BOOST, "name": "Head Start", "cost": 4, "value": 20,
		"desc": "Begin the next round with 20% of its target already scored."},
	{"type": ShopItem.LETTER_UPGRADE, "name": "Etched Letter", "cost": 3, "value": 2,
		"desc": "+2 chips to every '%s' tile for the rest of the run."},
	{"type": ShopItem.LETTER_UPGRADE, "name": "Etched Letter", "cost": 3, "value": 2,
		"desc": "+2 chips to every '%s' tile for the rest of the run."},
]

# ── Meta-progression ──────────────────────────────────────────────────────────
const INDEX_UPGRADES := [
	{"key": "marginalia", "name": "Marginalia", "cost": 5,
		"desc": "Start every run with +1 gold."},
	{"key": "bibliography", "name": "Extended Bibliography", "cost": 8,
		"desc": "The shop shows 3 Lexicon slots instead of 2."},
	{"key": "addendum", "name": "Addendum", "cost": 10,
		"desc": "The Upgrade screen offers 4 choices instead of 3."},
	{"key": "annotatedhand", "name": "Annotated Hand", "cost": 12,
		"desc": "Start every run with one extra tile in hand."},
	{"key": "errata", "name": "Errata", "cost": 15,
		"desc": "The shop shows one extra miscellaneous item."},
]

const CHALLENGES := [
	{"key": "logophile", "name": "Logophile", "reward": 5,
		"desc": "Score a word of 10 or more letters."},
	{"key": "polymath", "name": "Polymath", "reward": 8,
		"desc": "Hold 5 different Lexicons in one run."},
	{"key": "straightas", "name": "Straight A's", "reward": 10,
		"desc": "Win a Standard run without losing a Draft."},
	{"key": "bibliophile", "name": "Bibliophile", "reward": 6,
		"desc": "Score 500 unique words across all runs."},
]

const MAX_LETTER_RESEARCH := 2

# ── Lookups ───────────────────────────────────────────────────────────────────
static func letter_base_chips(letter: String) -> int:
	if LETTERS.has(letter):
		return int(LETTERS[letter]["chips"])
	return 0


static func letter_weight(letter: String) -> float:
	if LETTERS.has(letter):
		return float(LETTERS[letter]["weight"])
	return 1.0


static func is_rare(letter: String) -> bool:
	return letter.length() == 1 and RARE_LETTERS.contains(letter.to_lower())


static func is_vowel(letter: String) -> bool:
	return letter.length() == 1 and VOWELS.contains(letter.to_lower())


static func lexicon(id: String) -> Dictionary:
	for entry: Dictionary in LEXICONS:
		if entry["id"] == id:
			return entry
	return {}


static func mode(id: String) -> Dictionary:
	for entry: Dictionary in MODES:
		if entry["id"] == id:
			return entry
	return {}


static func boss_name(boss: int) -> String:
	return str(BOSS_INFO.get(boss, BOSS_INFO[Boss.NONE])["name"])


static func boss_desc(boss: int) -> String:
	return str(BOSS_INFO.get(boss, BOSS_INFO[Boss.NONE])["desc"])


static func stage_name(blind: int) -> String:
	return str(STAGE_NAMES[clampi(blind, 0, 2)])
