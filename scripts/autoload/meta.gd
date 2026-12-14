## Persistent cross-run progression and settings (autoload "Meta").
## Port of the Unity MetaProgressionManager: Lexicon discovery tiers, Folios,
## Index upgrades, Scholar unlocks, Editions, Etymology research and Challenges.
## Saved as JSON at user://meta_progress.json.
extends Node

signal changed

const SAVE_PATH := "user://meta_progress.json"

var save_path: String = SAVE_PATH

const DEFAULTS := {
	"highest_tier": 1,
	"runs": 0,
	"wins": 0,
	"unique_words": 0,
	"folios": 0,
	"upgrades": [],
	"scholars": [],
	"challenges": [],
	"edition_unlocked": {},
	"edition_selected": {},
	"research": {},
	"longest_word": 0,
	"max_lexicons": 0,
	"tutorial_seen": false,
	"settings": {"music": 0.45, "sfx": 0.75, "fullscreen": false},
}

var data: Dictionary = {}


func _ready() -> void:
	load_data()
	apply_display_settings()


# ── Save / load ───────────────────────────────────────────────────────────────
func load_data() -> void:
	data = DEFAULTS.duplicate(true)
	if not FileAccess.file_exists(save_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if parsed is Dictionary:
		var loaded: Dictionary = parsed
		for key: String in loaded:
			if DEFAULTS.has(key) and typeof(loaded[key]) == typeof(DEFAULTS[key]):
				data[key] = loaded[key]
			elif DEFAULTS.has(key) and typeof(DEFAULTS[key]) == TYPE_INT and typeof(loaded[key]) == TYPE_FLOAT:
				data[key] = int(loaded[key])   # JSON numbers load as floats
		var settings: Dictionary = DEFAULTS["settings"].duplicate()
		settings.merge(data["settings"], true)
		data["settings"] = settings
	else:
		push_warning("[Meta] Save file unreadable — starting fresh.")


func save() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_warning("[Meta] Could not write %s" % save_path)
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	changed.emit()


## Switches to another save file and loads it (tests use this to keep real progress untouched).
func use_save_file(path: String) -> void:
	save_path = path
	load_data()
	changed.emit()


func reset_progress() -> void:
	var settings: Dictionary = data["settings"]
	data = DEFAULTS.duplicate(true)
	data["settings"] = settings
	save()


func _int(key: String) -> int:
	return int(data.get(key, 0))


# ── Settings ──────────────────────────────────────────────────────────────────
func get_setting(key: String, fallback: Variant) -> Variant:
	return data["settings"].get(key, fallback)


func set_setting(key: String, value: Variant) -> void:
	data["settings"][key] = value
	save()


func apply_display_settings() -> void:
	var fullscreen := bool(get_setting("fullscreen", false))
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


# ── Stats ─────────────────────────────────────────────────────────────────────
## True once the player has started the tutorial or turned down the first-launch offer.
func tutorial_seen() -> bool:
	return bool(data.get("tutorial_seen", false))


func set_tutorial_seen() -> void:
	if not tutorial_seen():
		data["tutorial_seen"] = true
		save()


func highest_tier() -> int:
	return _int("highest_tier")


func folios() -> int:
	return _int("folios")


func wins() -> int:
	return _int("wins")


func runs() -> int:
	return _int("runs")


func unique_words() -> int:
	return _int("unique_words")


func is_discovered(lexicon_id: String) -> bool:
	return int(GameData.lexicon(lexicon_id).get("tier", 1)) <= highest_tier()


# ── Index upgrades ────────────────────────────────────────────────────────────
func has_upgrade(key: String) -> bool:
	return (data["upgrades"] as Array).has(key)


func upgrade_cost(key: String) -> int:
	for u: Dictionary in GameData.INDEX_UPGRADES:
		if u["key"] == key:
			return int(u["cost"])
	return -1


func buy_upgrade(key: String) -> bool:
	var cost := upgrade_cost(key)
	if cost < 0 or has_upgrade(key) or folios() < cost:
		return false
	data["folios"] = folios() - cost
	(data["upgrades"] as Array).append(key)
	save()
	return true


func gold_bonus() -> int:
	return 1 if has_upgrade("marginalia") else 0


func hand_bonus() -> int:
	return 1 if has_upgrade("annotatedhand") else 0


func lexicon_slot_bonus() -> int:
	return 1 if has_upgrade("bibliography") else 0


func misc_slot_bonus() -> int:
	return 1 if has_upgrade("errata") else 0


func upgrade_choice_bonus() -> int:
	return 1 if has_upgrade("addendum") else 0


# ── Scholars & editions ───────────────────────────────────────────────────────
func is_mode_unlocked(mode: Dictionary) -> bool:
	var key := str(mode.get("unlock_key", ""))
	return key == "" or (data["scholars"] as Array).has(key)


func unlock_scholar(key: String) -> bool:
	if key == "" or (data["scholars"] as Array).has(key):
		return false
	(data["scholars"] as Array).append(key)
	return true


func max_edition(key: String) -> int:
	return int(data["edition_unlocked"].get(key, 0))


func selected_edition(key: String) -> int:
	return mini(int(data["edition_selected"].get(key, 0)), max_edition(key))


func set_selected_edition(key: String, edition: int) -> void:
	data["edition_selected"][key] = clampi(edition, 0, max_edition(key))
	save()


# ── Etymology (letter research) ───────────────────────────────────────────────
func research_level(letter: String) -> int:
	return int(data["research"].get(letter, 0))


func research_cost(letter: String) -> int:
	return (GameData.letter_base_chips(letter) + research_level(letter) + 1) * 3


func can_research(letter: String) -> bool:
	return research_level(letter) < GameData.MAX_LETTER_RESEARCH and folios() >= research_cost(letter)


func research(letter: String) -> bool:
	if not can_research(letter):
		return false
	data["folios"] = folios() - research_cost(letter)
	data["research"][letter] = research_level(letter) + 1
	save()
	return true


## letter -> bonus chips, used to seed RunState.letter_bonus.
func research_bonuses() -> Dictionary:
	var result := {}
	for letter: String in data["research"]:
		result[letter] = int(data["research"][letter])
	return result


# ── Challenges ────────────────────────────────────────────────────────────────
func is_challenge_complete(key: String) -> bool:
	return (data["challenges"] as Array).has(key)


func challenge_progress(key: String) -> float:
	match key:
		"logophile":
			return clampf(_int("longest_word") / 10.0, 0.0, 1.0)
		"polymath":
			return clampf(_int("max_lexicons") / 5.0, 0.0, 1.0)
		"straightas":
			return 1.0 if is_challenge_complete(key) else 0.0
		"bibliophile":
			return clampf(unique_words() / 500.0, 0.0, 1.0)
	return 0.0


func challenge_label(key: String) -> String:
	match key:
		"logophile":
			return "%d / 10 letters" % mini(_int("longest_word"), 10)
		"polymath":
			return "%d / 5 Lexicons" % mini(_int("max_lexicons"), 5)
		"straightas":
			return "Done" if is_challenge_complete(key) else "Win Standard with all Drafts"
		"bibliophile":
			return "%d / 500 words" % mini(unique_words(), 500)
	return ""


func _complete_challenge(key: String, notes: Array[String]) -> void:
	if is_challenge_complete(key):
		return
	(data["challenges"] as Array).append(key)
	for c: Dictionary in GameData.CHALLENGES:
		if c["key"] == key:
			data["folios"] = folios() + int(c["reward"])
			notes.append("Challenge complete: %s (+%d Folios)" % [c["name"], c["reward"]])


# ── Run end ───────────────────────────────────────────────────────────────────
## Records a finished run and returns {"folios": earned, "notes": [unlock messages]}.
func on_run_completed(won: bool, run: RunState) -> Dictionary:
	var notes: Array[String] = []
	var mode_id := str(run.mode.get("id", ""))
	data["runs"] = runs() + 1
	data["unique_words"] = unique_words() + run.total_words_scored
	data["longest_word"] = maxi(_int("longest_word"), run.longest_word_length)
	data["max_lexicons"] = maxi(_int("max_lexicons"), run.max_lexicons_held)

	var earned := run.exams_cleared + (2 if won else 0) + run.lexicons.size()
	data["folios"] = folios() + earned

	if won:
		data["wins"] = wins() + 1
		if wins() >= 1 and highest_tier() < 2:
			data["highest_tier"] = 2
			notes.append("New Lexicons discovered (Tier 2)!")
		if wins() >= 3 and highest_tier() < 3:
			data["highest_tier"] = 3
			notes.append("New Lexicons discovered (Tier 3)!")

	# Scholar unlocks
	if won and mode_id == "standard" and unlock_scholar("archivist"):
		notes.append("Scholar unlocked: The Archivist")
	if won and mode_id == "quick" and run.lives >= run.max_lives and unlock_scholar("cryptographer"):
		notes.append("Scholar unlocked: The Cryptographer")
	if run.infinite and run.ante >= 4 and unlock_scholar("etymologist"):
		notes.append("Scholar unlocked: The Etymologist")
	if unique_words() >= 250 and unlock_scholar("philologist"):
		notes.append("Scholar unlocked: The Philologist")

	# Editions: winning a Scholar at edition N unlocks edition N+1
	var scholar_key := str(run.mode.get("unlock_key", ""))
	if won and scholar_key != "":
		var next_edition := run.edition + 1
		if next_edition <= 4 and next_edition > max_edition(scholar_key):
			data["edition_unlocked"][scholar_key] = next_edition
			notes.append("%s Edition unlocked for %s" % [GameData.EDITION_NAMES[next_edition], run.mode["name"]])

	# Challenges
	if _int("longest_word") >= 10:
		_complete_challenge("logophile", notes)
	if _int("max_lexicons") >= 5:
		_complete_challenge("polymath", notes)
	if won and mode_id == "standard" and run.lives >= run.max_lives:
		_complete_challenge("straightas", notes)
	if unique_words() >= 500:
		_complete_challenge("bibliophile", notes)

	save()
	return {"folios": earned, "notes": notes}
