## Dictionary lookup (autoload "WordList").
## Loads data/wordlist.txt (one lowercase word per line, 279k Collins words) into a
## sorted PackedStringArray and answers lookups with a binary search.
##
## NOTE: .txt files are not Godot resources. The export presets include "data/*.txt"
## so the word list ships with exported builds — keep that filter if you add presets.
extends Node

const PATH := "res://data/wordlist.txt"

var _words := PackedStringArray()


func _ready() -> void:
	load_words()


func load_words() -> void:
	if not FileAccess.file_exists(PATH):
		push_error("[WordList] %s not found — every word will be rejected." % PATH)
		return
	var text := FileAccess.get_file_as_string(PATH)
	_words = text.replace("\r", "").to_lower().split("\n", false)
	_words.sort()
	print("[WordList] Loaded %d words." % _words.size())


func is_valid(word: String) -> bool:
	var w := word.strip_edges().to_lower()
	if w.length() < Board.MIN_WORD_LENGTH or _words.is_empty():
		return false
	var i := _words.bsearch(w)
	return i < _words.size() and _words[i] == w


func count() -> int:
	return _words.size()
