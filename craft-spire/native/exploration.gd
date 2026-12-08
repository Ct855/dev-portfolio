extends RefCounted

const Cards = preload("res://native/cards.gd")
const Catalog = preload("res://native/card_catalog.gd")
const Materials = preload("res://native/material_slots.gd")
const ChapterMap = preload("res://native/chapter_map.gd")
const Relics = preload("res://native/relics.gd")
const MIN_DECK := 5
const ORDINARY_REWARDS := Catalog.BASICS + Catalog.WORKSHOP
const QUESTION_FIGHT_CHANCE := .20
const QUESTION_SHOP_CHANCE := .10
const POTIONS := {
	"acid": ["强酸", "对选中的敌人造成 15 伤害。"],
	"iron_skin": ["铁皮", "获得 20 格挡。"],
	"kindling": ["火种", "台面现有的材料材值 +2。"],
	"still_water": ["静水", "抽 3 张牌。"],
}
const EVENT_BOOK := {
	"forge": ["旧锻炉", "炉门半掩，余火照出炉底的宝物。", [["reach","伸手取物 · 失去 8 生命"],["leave","走开"]]],
	"trader": ["流浪匠人", "她摊开三张牌，愿用其中一张换走你的一张。", [["swap","交换牌"],["leave","拒绝"]]],
	"vat": ["熔渣池", "渣面已经凝固，下面似乎还埋着未完成的招式。", [["jump","跳进去 · 洗乱牌组，下场开局多抽三张强力牌"],["leave","走开"]]],
	"warehouse": ["废弃货栈", "角落的木箱还挂着无人认领的封条。", [["pay","付 50 金 · 获得 3 份随机材料"],["pry","撬开 · 30% 得宝物，70% 失去 10 生命"],["leave","离开"]]],
	"bounty": ["悬赏告示", "赏单许诺一件稀有宝物，末尾按着血印。", [["accept","接下 · 生命上限 −5，下场精英保底稀有宝物"],["leave","不接"]]],
	"dice": ["赌徒的骰子", "他把两枚灼黑的骰子推到你面前。", [["bet30","押 30 金 · 50%% 赢得 %d 金"],["bet60","押 60 金 · 40%% 赢得 %d 金"],["leave","走开"]]],
	"idol": ["锈蚀神像", "神像脸上的锈痕顺着祭台淌下。", [["card","献祭一张牌 · 获得 %d 金"],["blood","献血 · 失去 10 生命，得铁片或火药"],["leave","走开"]]],
	"mine": ["崩塌的矿道", "塌陷处后面透出更高一层矿灯的光。", [["shortcut","走近路 · 失去 15 生命，跳过 %d 层"],["leave","绕路"]]],
	"spirit": ["炉灵", "炉灵愿交出一件传说宝物，条件由你选。", [["blood","交出 20 生命"],["gold","交出全部金币"],["epic","交出一张史诗牌"],["leave","走开"]]],
	"letter": ["工匠的遗书", "信纸夹着一张稀有招式，最后一行是一条誓约。", [["read","读完 · 获得一张稀有牌，本局封闭熔装"],["leave","把信放回"]]],
	"twin": ["双生熔炉", "两座炉膛共用同一条烟道，造物会在出口相接。", [["combine","选择两道配方 · 合成一张造物"],["leave","走开"]]],
	"grave": ["无名墓", "墓边散落着一圈烧黑的金币。", [["dig","挖开 · 获得 %d 金，下场敌人生命 +20%%"],["bury","填上土 · 生命上限 +5"]]],
}

var state: Dictionary
signal relic_acquired(id: String)


func setup_exploration() -> void:
	if not state.has("map"):
		state["map"] = ChapterMap.roll_map(state.get("map_seed", -1), state.get("chapter", 1))
		state["map_version"] = ChapterMap.MAP_VERSION
	state.merge({"gold": 0, "relics": [], "shops_visited": 0, "shop": [], "events_seen": [],
		"event": {}, "chest": {}, "relic_reward": [], "reward_gold": 0, "potions": [],
		"chapter_relics": [], "chapter_relic_offers": [],
		"upcoming": {}, "result_text": "", "advance": 1, "melt_equipment_blocked": false})


func node_for(id: String) -> Dictionary:
	return ChapterMap.find(state.map, id)


func last_floor() -> int:
	return state.map.size() - 1


func has_final_camp() -> bool:
	return state.map[0][0].get("spaced_rooms", false)


func can_visit(id: String) -> bool:
	if state.get("screen") != "map":
		return false
	var node := node_for(id)
	if node.is_empty() or node.floor != state.floor:
		return false
	if node.type == "shop" and state.shops_visited >= ChapterMap.SHOP_LIMIT:
		return false
	if state.path.is_empty():
		return state.floor == 0
	return map_connected(node_for(state.path.back()), node)


func map_connected(from: Dictionary, next: Dictionary) -> bool:
	if next.floor == from.floor + 1 and state.get("map_version", 1) >= ChapterMap.MAP_VERSION and from.has("next_ids"):
		return from.next_ids.has(next.id)
	return ChapterMap.connected(from, next)


func next_floor(advance: int = 1) -> void:
	state.floor = mini(state.floor + advance, last_floor())
	state.fight = {}
	state.reward = []
	state.screen = "map"


func gold_reward(amount: int) -> int:
	var percent := 100 - 30 * int(has_relic("greed")) + 50 * int(has_relic("envy"))
	@warning_ignore("integer_division")
	return maxi(0, amount) * percent / 100


func gain_gold(amount: int) -> int:
	var gained := gold_reward(amount)
	state.gold += gained
	return gained


func spend_gold(amount: int) -> bool:
	if amount < 0 or state.gold < amount:
		return false
	state.gold -= amount
	return true


func gain_material(id: String, amount: int) -> int:
	if not Cards.is_recipe_material(id):
		return 0
	return Materials.gain(state.material_slots, id, amount, material_stack_limit())


func material_stack_limit() -> int:
	return 12 if has_relic("slag_collection") else Materials.STACK_LIMIT


func has_relic(id: String) -> bool:
	return state.get("relics", []).has(id) or state.get("chapter_relics", []).has(id)


func roll_relics(count: int, tiers: Array) -> Array:
	var owned: Array = state.relics
	var has_attack: bool = state.deck.any(func(card: Dictionary) -> bool: return Cards.data(card).kind == "attack")
	var pool := Relics.candidates(owned, tiers, has_attack)
	pool.shuffle()
	return pool.slice(0, count)


func add_relic(id: String) -> bool:
	if not Relics.compatible(id, state.relics):
		return false
	state.relics.append(id)
	match id:
		"old_weight": state.material_slots.append({"material":"", "count":0})
		"whetstone_shard": state["whetstone_pending"] = true
		"self_melt_seal": change_max_hp(-15)
	relic_acquired.emit(id)
	return true


func whetstone_preview(index: int) -> Dictionary:
	if not state.get("whetstone_pending", false) or not valid_deck_index(index):
		return {}
	var card: Dictionary = state.deck[index].duplicate()
	if state.screen == "battle" or Cards.data(card).kind != "attack":
		return {}
	card["relic_damage"] = card.get("relic_damage", 0) + 2
	return card


func apply_whetstone(index: int) -> bool:
	var sharpened := whetstone_preview(index)
	if sharpened.is_empty():
		return false
	state.deck[index] = sharpened
	state.erase("whetstone_pending")
	return true


func change_max_hp(amount: int) -> void:
	state.max_hp = maxi(1, state.max_hp + amount)
	state.hp = mini(state.hp, state.max_hp)


func valid_deck_index(index: int) -> bool:
	return index >= 0 and index < state.deck.size()


func gain_card(card: Dictionary) -> int:
	var count := 1 + int(has_relic("lust"))
	for i in count:
		var copy := card.duplicate(true)
		copy.erase("duid")
		if i > 0 and has_relic("lust") and Cards.supports_upgrade(copy.get("id", "")):
			copy["upgraded"] = true
		state.deck.append(copy)
	return count


func gained_card_name(card: Dictionary, count: int) -> String:
	var title: String = Cards.data(card).name
	return "%s ×%d" % [title, count] if count > 1 else title


func random_cards(count: int, weights: Dictionary, minimum_attacks: int = 0) -> Array:
	var pools := {"basic":Catalog.BASICS.duplicate(), "workshop":Catalog.WORKSHOP.duplicate(),
		"rare":Catalog.RARE.duplicate(), "epic":Catalog.EPIC.duplicate()}
	if weights.has("ordinary"):
		pools["ordinary"] = ORDINARY_REWARDS.duplicate()
	var active := weights.duplicate()
	for pool: Array in pools.values():
		pool.shuffle()
	var cards: Array = []
	for i in count:
		if active.is_empty():
			break
		var tier := ChapterMap.weighted_kind(active)
		var id: String = pools[tier].pop_back()
		cards.append({"id": id, "tier": tier})
		if pools[tier].is_empty():
			active.erase(tier)
	var attack_count := cards.filter(func(card: Dictionary) -> bool: return Catalog.BOOK[card.id].kind == "attack").size()
	if attack_count < minimum_attacks:
		fill_attack_options(cards, pools, weights, minimum_attacks - attack_count)
	return cards


func fill_attack_options(cards: Array, pools: Dictionary, weights: Dictionary, missing: int) -> void:
	var attacks := {}
	var choices := {}
	for tier: String in weights:
		var pool: Array = pools[tier].filter(func(id: String) -> bool: return Catalog.BOOK[id].kind == "attack")
		if not pool.is_empty():
			attacks[tier] = pool
			choices[tier] = weights[tier]
	for i in cards.size():
		if missing <= 0 or choices.is_empty():
			break
		if Catalog.BOOK[cards[i].id].kind == "attack":
			continue
		var tier := ChapterMap.weighted_kind(choices)
		var id: String = attacks[tier].pop_back()
		cards[i] = {"id": id, "tier": tier}
		missing -= 1
		if attacks[tier].is_empty():
			choices.erase(tier)


func open_shop() -> void:
	state.shops_visited += 1
	state.screen = "shop"
	var prices := {"basic":40, "workshop":55, "rare":75, "epic":120}
	var stock: Array = []
	var weights := {"basic":45,"workshop":40,"rare":13,"epic":2}
	if state.floor >= 6:
		weights = {"basic":20,"workshop":45,"rare":28,"epic":7}
	for card: Dictionary in random_cards(2, weights, 1):
		var price: int = prices[card.tier]
		if Catalog.BOOK[card.id].kind == "attack":
			price = roundi(price * .9)
		stock.append({"kind":"card","id":card.id,"price":price,"sold":false})
	var relic := roll_relics(1, ["common","uncommon","rare"])
	if relic.is_empty():
		stock.append({"kind":"relic","id":"","price":0,"sold":true})
	else:
		var tier: String = Relics.ITEMS[relic[0]].tier
		stock.append({"kind":"relic","id":relic[0],"price":{"common":80,"uncommon":120,"rare":180}[tier],"sold":false})
	stock.append({"kind":"materials","loot":Materials.roll(Catalog.MATERIALS,3,1,1),"price":25,"sold":false})
	stock.append({"kind":"removal","price":75,"sold":false} if randf() < .5 else
		{"kind":"potion","id":POTIONS.keys().pick_random(),"price":35,"sold":false})
	state.shop = stock


func shop_blocker(index: int) -> String:
	if state.screen != "shop" or index < 0 or index >= state.shop.size():
		return "货架不可用"
	var item: Dictionary = state.shop[index]
	if item.sold:
		return "已售"
	if item.price > state.gold:
		return "金币不足"
	match item.kind:
		"relic":
			if not Relics.compatible(item.id, state.relics): return "宝物互斥或已满"
		"removal":
			if state.deck.size() <= MIN_DECK: return "至少保留 5 张牌"
		"materials":
			if not fits_materials(item.loot): return "材料格放不下整包"
	return ""


func fits_materials(loot: Array) -> bool:
	var slots: Array = state.material_slots.duplicate(true)
	for drop: Dictionary in loot:
		if not Cards.is_recipe_material(drop.id) or Materials.gain(slots, drop.id, drop.amount, material_stack_limit()) < drop.amount:
			return false
	return true


func buy(index: int, deck_index: int = -1) -> bool:
	if not shop_blocker(index).is_empty():
		return false
	var item: Dictionary = state.shop[index]
	if item.kind == "removal" and not valid_deck_index(deck_index):
		return false
	if not spend_gold(item.price):
		return false
	match item.kind:
		"card": gain_card({"id":item.id})
		"relic": add_relic(item.id)
		"removal": state.deck.remove_at(deck_index)
		"potion": state.potions.append(item.id)
		"materials":
			for drop: Dictionary in item.loot:
				gain_material(drop.id, drop.amount)
	item.sold = true
	return true


func leave_shop() -> void:
	if state.screen == "shop":
		state.shop = []
		next_floor()


func reveal_question(room: Dictionary) -> void:
	if room.type != "event" or not room.get("spaced_rooms", false):
		return
	var roll := randf()
	var kind := "event"
	if roll < QUESTION_FIGHT_CHANCE:
		kind = "fight"
	elif roll < QUESTION_FIGHT_CHANCE + QUESTION_SHOP_CHANCE and room.floor < last_floor() - 2:
		var previous := node_for(state.path.back())
		if state.shops_visited < ChapterMap.SHOP_LIMIT and previous.get("type", "") not in ChapterMap.SPACED_TYPES:
			var exits: Array = room.get("next_ids", []).filter(func(id: String) -> bool:
				return node_for(id).type not in ChapterMap.SPACED_TYPES)
			if not room.has("next_ids") or not exits.is_empty():
				kind = "shop"
				if room.has("next_ids"):
					room.next_ids = exits
	if kind != "event":
		room.merge(ChapterMap.make_node(room.floor, room.lane, kind, null, state.get("chapter", 1)), true)


func open_event() -> void:
	var pool := EVENT_BOOK.keys().filter(func(id: String) -> bool: return not state.events_seen.has(id))
	if shortcut_advance() <= 1:
		pool.erase("mine")
	if pool.has("bounty") and not has_upcoming_elite():
		pool.erase("bounty")
	if pool.is_empty():
		event_finish("这一带已无值得驻足的地方。")
		return
	var id: String = pool.pick_random()
	state.events_seen.append(id)
	state.screen = "event"
	var event := {"id":id}
	match id:
		"forge": event["relics"] = roll_relics(1, ["common","uncommon","rare"])
		"trader": event["cards"] = random_cards(3, {"workshop":60,"rare":35,"epic":5})
		"vat": event["cards"] = random_cards(3, {"rare":70,"epic":30})
		"warehouse":
			event["roll"] = randf()
			event["relics"] = roll_relics(1, ["common","uncommon","rare"])
			event["loot"] = Materials.roll(Catalog.MATERIALS, 3, 1, 1)
		"dice": event["roll"] = randf()
		"idol": event["loot"] = Materials.roll(["iron","powder"], 1, 1, 1)
		"spirit": event["relics"] = roll_relics(1, ["legendary"])
		"letter": event["cards"] = random_cards(1, {"rare":100})
	state.event = event


func shortcut_advance() -> int:
	var limit := last_floor() - int(has_final_camp())
	return mini(3, limit - state.floor)


func has_upcoming_elite() -> bool:
	for floor in range(state.floor + 1, last_floor()):
		for node: Dictionary in state.map[floor]:
			if node.type == "elite":
				return true
	return false


func event_blocker(action: String) -> String:
	if state.screen != "event":
		return "事件已结束"
	var event: Dictionary = state.event
	var definition: Array = EVENT_BOOK[event.id]
	if not definition[2].any(func(option: Array) -> bool: return option[0] == action):
		return "没有这个选项"
	if action == "leave":
		return ""
	match event.id:
		"forge", "spirit":
			if event.relics.is_empty():
				return "没有可获得的宝物"
			if action == "blood" and state.hp <= 20:
				return "生命需高于 20"
			if action == "reach" and state.hp <= 8:
				return "生命需高于 8"
			if action == "gold" and state.gold == 0:
				return "需要至少 1 金币"
			if action == "epic" and (state.deck.size() <= MIN_DECK or not state.deck.any(
					func(card: Dictionary) -> bool: return card.id in Catalog.EPIC)):
				return "需要一张可献出的史诗牌"
		"warehouse":
			if action == "pay" and state.gold < 50:
				return "金币不足"
			if action == "pay" and not fits_materials(event.loot):
				return "材料格放不下整包"
			if action == "pry" and event.relics.is_empty():
				return "没有可获得的宝物"
		"bounty":
			if state.upcoming.get("bounty", false):
				return "已有一张未结算的悬赏"
			if not has_upcoming_elite():
				return "后续地图没有精英"
			if state.relics.size() >= Relics.LIMIT:
				return "宝物已满"
			if Relics.candidates(state.relics, ["rare"], true).is_empty():
				return "没有可领取的稀有宝物"
			if state.max_hp <= 5:
				return "生命上限需高于 5"
		"dice":
			if state.gold < (30 if action == "bet30" else 60):
				return "金币不足"
		"idol":
			if action == "card" and state.deck.size() <= MIN_DECK:
				return "至少保留 5 张牌"
			if action == "blood" and state.hp <= 10:
				return "生命需高于 10"
			if action == "blood" and not fits_materials(event.loot):
				return "材料格已满"
		"mine":
			if shortcut_advance() <= 1:
				return "前方没有可跳过的楼层"
			if state.hp <= 15:
				return "生命需高于 15"
		"twin":
			if state.upcoming.has("combined"):
				return "已有一张待带入战斗的产物"
			if twin_choices().size() == 0:
				return "材料和牌组凑不出两道配方"
	return ""


func choose_event(action: String, first: int = -1, second: int = -1) -> bool:
	if not event_blocker(action).is_empty():
		return false
	if action == "leave":
		event_finish("你继续向上攀登。")
		return true
	var event: Dictionary = state.event
	var result := ""
	var advance := 1
	match event.id:
		"forge":
			state.hp -= 8
			result = "失去 8 生命，取出%s。" % claim_event_relic(event)
		"trader":
			if first < 0 or first >= event.cards.size() or not valid_deck_index(second):
				return false
			var old: Dictionary = state.deck.pop_at(second)
			var card := {"id":event.cards[first].id}
			var count := gain_card(card)
			result = "用%s换得%s。" % [Cards.data(old).name, gained_card_name(card, count)]
		"vat":
			state.deck.shuffle()
			state.upcoming["bonus_cards"] = event.cards
			result = "牌组已洗牌。%s将在下一场战斗开局加入手牌，仅限该场使用。" % card_names(event.cards)
		"warehouse":
			if action == "pay":
				spend_gold(50)
				result = "支付 50 金币，获得%s。" % collect_materials(event.loot)
			elif event.roll < .3:
				result = "撬开的货箱中藏着%s。" % claim_event_relic(event)
			else:
				state.hp = maxi(0, state.hp - 10)
				result = "铁钉划伤了你的手，失去 10 生命。"
		"bounty":
			change_max_hp(-5)
			state.upcoming["bounty"] = true
			result = "生命上限降低 5，下一场精英战的宝物候选中至少有一件稀有宝物。"
		"dice":
			var small := action == "bet30"
			var stake := 30 if small else 60
			var won: int = (60 if small else 150) if event.roll < (.5 if small else .4) else 0
			spend_gold(stake)
			result = "押出 %d 金币，赢回 %d 金币。" % [stake, gain_gold(won)]
		"idol":
			if action == "card":
				if not valid_deck_index(first):
					return false
				var given: Dictionary = state.deck.pop_at(first)
				result = "献出%s，获得 %d 金币。" % [Cards.data(given).name, gain_gold(20)]
			else:
				state.hp -= 10
				result = "失去 10 生命，获得%s。" % collect_materials(event.loot)
		"mine":
			state.hp -= 15
			advance = shortcut_advance()
			result = "失去 15 生命，绕过 %d 层，直接前往第 %d 层。" % [advance - 1, state.floor + advance + 1]
		"spirit":
			match action:
				"blood": state.hp -= 20
				"gold": spend_gold(state.gold)
				"epic":
					if not valid_deck_index(first) or not state.deck[first].id in Catalog.EPIC:
						return false
					state.deck.remove_at(first)
			result = "炉灵交给你%s。" % claim_event_relic(event)
		"letter":
			var card := {"id":event.cards[0].id}
			var count := gain_card(card)
			state.melt_equipment_blocked = true
			result = "获得%s。本局无法使用熔装。" % gained_card_name(card, count)
		"twin":
			if first < 0 or first >= Cards.RECIPES.size() or not twin_choices(first).has(second):
				return false
			var card := combine_recipes(first, second)
			result = "%s将在下一场战斗开局加入手牌，打出需 %d 精力。" % [card.name, card.cost]
		"grave":
			if action == "dig":
				var gained := gain_gold(50)
				state.upcoming["enemy_bonus"] = .2
				result = "获得 %d 金币。下一场战斗所有敌人的初始生命增加 20%%。" % gained
			else:
				change_max_hp(5)
				result = "生命上限提高 5。"
	event_finish(result, advance)
	return true


func event_finish(result: String, advance: int = 1) -> void:
	state.result_text = result
	state.advance = advance
	state.screen = "lost" if state.hp <= 0 else "event_result"


func claim_event_relic(event: Dictionary) -> String:
	var id: String = event.relics[0]
	return Relics.ITEMS[id].name if add_relic(id) else "空盒"


func collect_materials(loot: Array) -> String:
	var summary: Array[String] = []
	for drop: Dictionary in loot:
		if not Cards.is_recipe_material(drop.id):
			continue
		var gained := gain_material(drop.id, drop.amount)
		summary.append("%s ×%d%s" % [Cards.BOOK[drop.id].name, gained,
			"（溢出 %d）" % (drop.amount - gained) if gained < drop.amount else ""])
	return "、".join(summary)


func card_names(cards: Array) -> String:
	var names: Array[String] = []
	for card: Dictionary in cards:
		names.append(Cards.data(card).name)
	return "、".join(names)


func twin_choices(first: int = -1) -> Array:
	var owned := {}
	for slot: Dictionary in state.material_slots:
		if slot.count:
			owned[slot.material] = owned.get(slot.material, 0) + slot.count
	for card: Dictionary in state.deck:
		owned[card.id] = owned.get(card.id, 0) + 1
	if first < 0:
		var available := recipe_choices(owned)
		return available.filter(func(index: int) -> bool:
			return not viable_twin_partners(owned, index, available).is_empty())
	return viable_twin_partners(owned, first, recipe_choices(owned))


func recipe_choices(owned: Dictionary) -> Array:
	var available: Array = []
	for index in Cards.RECIPES.size():
		if not recipe_remainder(owned, index).is_empty():
			available.append(index)
	return available


func recipe_remainder(owned: Dictionary, index: int) -> Dictionary:
	var remaining := owned.duplicate()
	for id: String in Cards.RECIPES[index].cells.values():
		if remaining.get(id, 0) <= 0:
			return {}
		remaining[id] -= 1
	return remaining


func viable_twin_partners(owned: Dictionary, first: int, available: Array) -> Array:
	var remaining := recipe_remainder(owned, first)
	if remaining.is_empty():
		return []
	return available.filter(func(index: int) -> bool: return not recipe_remainder(remaining, index).is_empty())


func record_recipe(id: String, name: String) -> void:
	var crafted: Dictionary = state.get_or_add("crafted_recipes", {})
	crafted.get_or_add(id, {"name": name})


func twin_moves(first: int, second: int) -> Array:
	var needed := {}
	for index: int in [first, second]:
		for id: String in Cards.RECIPES[index].cells.values():
			if Cards.BOOK[id].kind != "material":
				needed[id] = needed.get(id, 0) + 1
	var moves: Array = []
	for card: Dictionary in state.deck:
		if needed.get(card.id, 0) > 0:
			moves.append(card)
			needed[card.id] -= 1
	return moves


func combine_recipes(first: int, second: int) -> Dictionary:
	var parts: Array = []
	var moves := twin_moves(first, second)
	for index: int in [first, second]:
		var recipe: Dictionary = Cards.RECIPES[index]
		var tags: Array = []
		for id: String in recipe.cells.values():
			for tag: String in Cards.BOOK[id].tags:
				if not tags.has(tag):
					tags.append(tag)
			if Cards.BOOK[id].kind == "material":
				var slot: int = state.material_slots.find_custom(func(entry: Dictionary) -> bool: return entry.material == id)
				Materials.take(state.material_slots, slot, 1)
		var part := Cards.product(recipe.name, recipe.stats)
		part.tags = tags
		part["named"] = true
		parts.append(part)
	var damage: int = parts[0].get("damage", 0) * parts[0].get("hits", 1) + parts[1].get("damage", 0) * parts[1].get("hits", 1)
	var card := Cards.product("%s·%s" % [parts[0].name, parts[1].name],
		{"damage":damage, "block":Cards.block_gain(parts[0]) + Cards.block_gain(parts[1]), "parts":parts,
			"choice":parts[0].get("choice", parts[1].get("choice", "")), "art_pair":[parts[0].name, parts[1].name],
			"cost":Cards.fusion_play_cost(moves)})
	var tags: Array = parts[0].tags.duplicate()
	for tag: String in parts[1].tags:
		if not tags.has(tag):
			tags.append(tag)
	card.tags = tags
	state.upcoming["combined"] = {"card":card, "reserved":moves.map(func(move: Dictionary) -> String: return move.id)}
	record_recipe(Cards.RECIPES[first].id, Cards.RECIPES[first].name)
	record_recipe(Cards.RECIPES[second].id, Cards.RECIPES[second].name)
	return card


func open_chest() -> void:
	state.screen = "chest"
	var roll := randf()
	var chest := {"gold":randi_range(50, 75)}
	if roll < .2:
		var relics := roll_relics(1, ["common"])
		if not relics.is_empty():
			chest["relics"] = relics
	elif roll < .5:
		chest["cards"] = random_cards(1, {"basic":25,"workshop":55,"rare":18,"epic":2})
	if not chest.has("cards") and not chest.has("relics"):
		chest["loot"] = Materials.roll(Catalog.MATERIALS, 1, 1, 1)
	state.chest = chest


func claim_chest() -> bool:
	if state.screen != "chest":
		return false
	var chest: Dictionary = state.chest
	var result := "获得 %d 金币" % gain_gold(chest.gold)
	if chest.has("relics"):
		result += "和%s" % claim_event_relic(chest)
	elif chest.has("cards"):
		var card: Dictionary = chest.cards[0]
		var count := gain_card(card)
		result += "和%s" % gained_card_name(card, count)
	else:
		result += "和%s" % collect_materials(chest.loot)
	event_finish(result + "。")
	return true


func continue_exploration() -> void:
	if state.screen == "event_result":
		state.event = {}
		state.chest = {}
		next_floor(state.advance)
