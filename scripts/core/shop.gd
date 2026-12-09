## Shop inventory generation and purchases. Port of the Unity ShopManager.
## Items are plain dictionaries: {type, name, desc, cost, lexicon?, letter?, value?}
class_name Shop
extends RefCounted

var items: Array[Dictionary] = []


func generate(run: RunState, lexicon_slots: int, misc_slots: int, tier: int) -> void:
	items.clear()

	# Lexicon entries the player doesn't own yet, from discovered tiers only
	var available: Array[String] = []
	for lex: Dictionary in GameData.LEXICONS:
		var id := str(lex["id"])
		if int(lex["tier"]) <= tier and not run.has_lexicon(id):
			available.append(id)
	available.shuffle()
	for i in mini(lexicon_slots, available.size()):
		var lex := GameData.lexicon(available[i])
		items.append({
			"type": GameData.ShopItem.LEXICON,
			"name": lex["name"],
			"desc": lex["desc"],
			"cost": lex["cost"],
			"lexicon": available[i],
		})

	# Miscellaneous consumables
	var pool: Array[Dictionary] = []
	for m: Dictionary in GameData.SHOP_MISC:
		if int(m["type"]) == GameData.ShopItem.LIFE_RESTORE and run.lives >= run.max_lives:
			continue
		pool.append(m)
	pool.shuffle()
	var used_letters := {}
	for i in mini(misc_slots, pool.size()):
		var item: Dictionary = pool[i].duplicate()
		if int(item["type"]) == GameData.ShopItem.LETTER_UPGRADE:
			var letter := _random_letter(used_letters)
			used_letters[letter] = true
			item["letter"] = letter
			item["name"] = "%s: %s" % [item["name"], letter.to_upper()]
			item["desc"] = str(item["desc"]) % letter.to_upper()
		items.append(item)


func _random_letter(exclude: Dictionary) -> String:
	var letters: Array[String] = []
	for letter: String in GameData.LETTERS:
		if not exclude.has(letter):
			letters.append(letter)
	return letters.pick_random()


## Why an item can't be bought right now, or "" if it can.
func blocked_reason(item: Dictionary, run: RunState) -> String:
	var type := int(item["type"])
	if type == GameData.ShopItem.LEXICON and not run.can_add_lexicon():
		return "FULL"
	if type == GameData.ShopItem.LIFE_RESTORE and run.lives >= run.max_lives:
		return "MAXED"
	if run.gold < int(item["cost"]):
		return "TOO POOR"
	return ""


func purchase(item: Dictionary, run: RunState) -> bool:
	if not items.has(item) or blocked_reason(item, run) != "":
		return false
	if not run.spend_gold(int(item["cost"])):
		return false
	var value := int(item.get("value", 0))
	var type := int(item["type"])
	if type == GameData.ShopItem.LEXICON:
		run.add_lexicon(str(item["lexicon"]))
	elif type == GameData.ShopItem.LETTER_UPGRADE:
		run.upgrade_letter(str(item["letter"]), value)
	elif type == GameData.ShopItem.EXTRA_REDRAW:
		run.bonus_redraws += value
	elif type == GameData.ShopItem.SCORE_BOOST:
		run.boost_pct = mini(run.boost_pct + value, 90)
	elif type == GameData.ShopItem.LIFE_RESTORE:
		run.lives = mini(run.lives + 1, run.max_lives)
	items.erase(item)
	return true
