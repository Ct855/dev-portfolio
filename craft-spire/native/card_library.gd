extends RefCounted

const Cards = preload("res://native/cards.gd")
const Catalog = preload("res://native/card_catalog.gd")
const SAVE_PATH := "user://card_library.cfg"
const STARTING := {"bstrike": true, "bguard": true, "slash": true}
const GROUPS := ["全部", "基础与奖励", "工坊", "稀有", "史诗", "能力", "材料", "合成"]
const RENAMED_PRODUCTS := {
	"烈焰打击": "滑腻打击",
	"油腻打击": "滑腻打击",
	"爆裂斩": "烈火打击",
	"火焰打击": "烈火打击",
	"火刃": "油腻劈砍",
	"火斩": "油腻重斩",
	"火焰连击": "油腻连击",
	"毒火刃": "油腻毒刃",
	"烈焰长枪": "油腻长枪",
	"烈焰横扫": "油腻横扫",
}

var owned: Dictionary = STARTING.duplicate()
var made: Dictionary = {}
var seen_enemies: Dictionary = {}
var seen_relics: Dictionary = {}


func load_progress(path: String = SAVE_PATH) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	var cards: Variant = file.get_value("library", "cards", {})
	var products: Variant = file.get_value("library", "products", {})
	var enemies: Variant = file.get_value("library", "enemies", {})
	var relics: Variant = file.get_value("library", "relics", {})
	if cards is Dictionary:
		for id: String in cards:
			if Cards.BOOK.has(id):
				owned[id] = cards[id]
	if products is Dictionary:
		made.clear()
		for product_name: String in products:
			discover_product_name(product_name)
	if enemies is Dictionary:
		seen_enemies = enemies.duplicate()
	if relics is Dictionary:
		seen_relics = relics.duplicate()


func save_progress(path: String = SAVE_PATH) -> void:
	var file := ConfigFile.new()
	file.set_value("library", "cards", owned)
	file.set_value("library", "products", made)
	file.set_value("library", "enemies", seen_enemies)
	file.set_value("library", "relics", seen_relics)
	if file.save(path + ".tmp") == OK:
		DirAccess.rename_absolute(path + ".tmp", path)


func discover_run(state: Dictionary) -> bool:
	var previous := owned.size() + made.size() + seen_enemies.size() + seen_relics.size()
	var crafted: Dictionary = state.get("crafted_recipes", {})
	for key: String in crafted:
		var recipe: Dictionary = crafted[key]
		if not recipe.has("cells"):
			discover_product_name(recipe.name)
	for instance: Dictionary in state.get("deck", []):
		if Cards.BOOK.has(instance.id):
			owned[instance.id] = true
	for slot: Dictionary in state.get("material_slots", []):
		if slot.count > 0:
			owned[slot.material] = true
	var fight: Dictionary = state.get("fight", {})
	for instance: Dictionary in fight.get("hand", []):
		if instance.has("result"):
			discover_product(instance.result)
	for record: Dictionary in fight.get("cooling", []):
		discover_product(record.card.result)
	for enemy: Dictionary in fight.get("enemies", []):
		if enemy.has("id"):
			seen_enemies[enemy.id] = true
	for id: String in relic_ids(state):
		seen_relics[id] = true
	var combined: Dictionary = state.get("upcoming", {}).get("combined", {})
	if not combined.is_empty():
		discover_product(combined.card)
	return owned.size() + made.size() + seen_enemies.size() + seen_relics.size() != previous


func relic_ids(state: Dictionary) -> Array:
	var ids: Array = []
	for key: String in ["relics", "chapter_relics", "relic_reward", "chapter_relic_offers"]:
		for id: String in state.get(key, []):
			ids.append(id)
	for item: Dictionary in state.get("shop", []):
		if item.get("kind", "") == "relic" and not String(item.get("id", "")).is_empty():
			ids.append(item.id)
	for holder: String in ["event", "chest"]:
		var room: Dictionary = state.get(holder, {})
		for id: String in room.get("relics", []):
			ids.append(id)
	return ids


func discover_product(product: Dictionary) -> void:
	var parts: Array = product.get("parts", [product])
	for part: Dictionary in parts:
		if part.get("named", false):
			discover_product_name(part.name)


func discover_product_name(product_name: String) -> void:
	made[RENAMED_PRODUCTS.get(product_name, product_name)] = true


func recipe_entries() -> Array:
	return Cards.RECIPES.filter(func(recipe: Dictionary) -> bool: return made.has(recipe.name))


func entries() -> Array:
	var rows: Array = []
	for id: String in Cards.BOOK:
		var instance := {"id": id}
		var data := Cards.data(instance)
		rows.append({"key": id, "name": data.name, "instance": instance, "card": data,
			"group": group_for(id), "unlocked": owned.has(id)})
	for recipe: Dictionary in Cards.RECIPES:
		var ingredients := {}
		for index: int in recipe.cells:
			ingredients[index] = {"id": recipe.cells[index]}
		var card := Cards.craft(ingredients, recipe.base, recipe.shape)
		rows.append({"key": recipe.name, "name": card.name, "instance": {"result": card}, "card": card,
			"group": "合成", "shape": recipe.shape, "unlocked": made.has(recipe.name)})
	return rows


func group_for(id: String) -> String:
	if Cards.BOOK[id].kind == "ability":
		return "能力"
	if Cards.BOOK[id].kind == "material":
		return "材料"
	if id in Catalog.EPIC:
		return "史诗"
	if id in Catalog.RARE:
		return "稀有"
	if id in Catalog.WORKSHOP:
		return "工坊"
	return "基础与奖励"
