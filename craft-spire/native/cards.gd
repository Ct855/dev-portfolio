extends RefCounted

const Catalog = preload("res://native/card_catalog.gd")
const STARTER := Catalog.STARTER
const BOOK := Catalog.BOOK
const RECIPES := Catalog.RECIPES
const TYPES := {"attack": "攻击", "defense": "防御", "skill": "技巧", "ability": "能力", "material": "材料"}
const CROSS := [[1, 3, 4, 5, 7], [0, 2, 4, 6, 8]]

static var recipe_index: Dictionary = {}


static func data(instance: Dictionary) -> Dictionary:
	var card: Dictionary = read_product(instance.result) if instance.has("result") else BOOK[instance.id].duplicate()
	var upgrade: Dictionary = card.get("upgrade", {})
	card.erase("upgrade")
	# Products already in a saved fight can carry the former first-hit upgrade.
	if card.has("first_hit_bonus"):
		card["damage"] = card.get("damage", 0) + card.first_hit_bonus
		card.erase("first_hit_bonus")
	card["cost"] = card.get("cost", 1)
	if instance.has("tags_override"):
		card.tags = instance.tags_override
	if instance.get("upgraded", false) and card.get("upgradable", true):
		card.name += "＋"
		if not upgrade.is_empty():
			card.merge(upgrade, true)
		elif card.kind == "attack":
			card["damage"] = card.get("damage", 0) + 3
		elif card.kind == "defense":
			card.block = card.get("block", 0) + 3
		elif card.kind in ["skill", "ability"]:
			upgrade_skill(card, instance.get("id", ""))
		else:
			card.value = card.get("value", 0) + 1
	if instance.has("relic_damage"):
		card["damage"] = card.get("damage", 0) + instance.relic_damage
	if instance.has("material_value_bonus"):
		card["value"] += instance.material_value_bonus
	if instance.get("temporary", false):
		card["cost"] = 0
	return card


static func read_product(result: Dictionary) -> Dictionary:
	var card := result.duplicate()
	if card.get("named", false) and (card.has("splash") or card.has("extra_area")):
		var id: String = card.get("recipe_id", "")
		var recipe_index_at := RECIPES.find_custom(func(recipe: Dictionary) -> bool:
			return recipe.id == id if not id.is_empty() else recipe.name == card.name)
		var stats: Dictionary = RECIPES[recipe_index_at].stats if recipe_index_at >= 0 else {}
		for effect: String in ["splash", "extra_area"]:
			if not stats.has(effect):
				card.erase(effect)
	if card.has("parts"):
		card["parts"] = card.parts.map(func(part: Dictionary) -> Dictionary: return read_product(part))
	return card


static func has_recipe(id: String) -> bool:
	for recipe: Dictionary in RECIPES:
		if recipe.cells.values().has(id):
			return true
	return false


static func is_recipe_material(id: String) -> bool:
	return id in Catalog.MATERIALS and has_recipe(id)


static func supports_upgrade(id: String) -> bool:
	return BOOK.has(id) and BOOK[id].get("upgradable", true)


static func can_upgrade(instance: Dictionary) -> bool:
	return not instance.get("upgraded", false) and supports_upgrade(instance.get("id", ""))


static func upgrade_skill(card: Dictionary, id: String) -> void:
	match id:
		"search", "core", "reclaim":
			card["draw"] = card.get("draw", 0) + 1
		"kindle":
			card["burn"] = card.get("burn", 0) + 1
		"plague":
			card["poison_blast"] = card.get("poison_blast", 0) + 1
		"disturb":
			card["cost"] = 2
		"stasis":
			card["cost"] = 2
		"protect":
			card["draw"] = card.get("draw", 0) + 1
			card["first_draw_per_turn"] = true
		_:
			for effect: String in ["draw", "burn", "poison_blast"]:
				if card.has(effect):
					card[effect] += 1
					return
			card.cost = maxi(0, card.cost - 1)


static func primary(kind: String) -> String:
	match kind:
		"defense": return "block"
		"material": return "value"
		"skill", "ability": return "power"
		_: return "damage"


static func is_attack(card: Dictionary) -> bool:
	if card.has("parts"):
		return card.parts.any(func(part: Dictionary) -> bool: return is_attack(part))
	return card.get("damage", 0) > 0 or card.get("poison_blast", 0) > 0


static func contribution(card: Dictionary) -> int:
	if card.kind == "material":
		return card.value * 2
	match card.kind:
		"attack":
			return card.get("damage", 0) * card.get("hits", 1)
		"defense":
			return block_gain(card)
		_:
			return 3 * card.get("cost", 0)


static func cell(index: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(index % 3, index / 3)


static func shape(indices: Array) -> String:
	var cells: Array = indices.map(cell)
	match cells.size():
		2:
			var gap: Vector2i = (cells[0] - cells[1]).abs()
			return "二连" if maxi(gap.x, gap.y) == 1 else ""
		3:
			if cells[0] + cells[2] == cells[1] * 2:
				return "三格直线"
		5:
			if indices == CROSS[0]:
				return "十字"
			if indices == CROSS[1]:
				return "斜十字"
	if cells.size() in [3, 4]:
		var x: Array = cells.map(func(p: Vector2i) -> int: return p.x)
		var y: Array = cells.map(func(p: Vector2i) -> int: return p.y)
		if x.max() - x.min() == 1 and y.max() - y.min() == 1:
			return "L 形" if cells.size() == 3 else "2 × 2"
	return ""


static func signature(entries: Dictionary, base: int, turn: int = 0, mirror: bool = false, diagonal: bool = false) -> String:
	var parts: Array[String] = []
	for index: int in entries:
		var offset := cell(index) - cell(base)
		if mirror:
			offset.x = -offset.x
		for i in turn:
			offset = Vector2i(-offset.y, offset.x)
		if diagonal:
			offset = Vector2i(offset.x - offset.y, offset.x + offset.y)
		parts.append("%d,%d:%s" % [offset.x, offset.y, entries[index]])
	parts.sort()
	return "|".join(parts)


static func build_recipe_index() -> void:
	for recipe: Dictionary in RECIPES:
		var bases: Array = recipe.cells.keys() if recipe.stats.get("any_base", false) else [recipe.base]
		if recipe.shape == "二连":
			var end: String = recipe.cells[1]
			recipe_index["二连:%s>%s" % [recipe.cells[0], end]] = recipe
			continue
		for base: int in bases:
			for turn in 4:
				for mirror: bool in [false, true]:
					var pattern := signature(recipe.cells, base, turn, mirror)
					recipe_index[recipe.shape + ":" + pattern] = recipe
					if recipe.shape == "三格直线":
						var diagonal := signature(recipe.cells, base, turn, mirror, true)
						recipe_index[recipe.shape + ":" + diagonal] = recipe


static func named_recipe(entries: Dictionary, base: int, form: String) -> Dictionary:
	if recipe_index.is_empty():
		build_recipe_index()
	if form == "二连":
		var other: int = entries.keys()[1] if entries.keys()[0] == base else entries.keys()[0]
		return recipe_index.get("二连:%s>%s" % [entries[base], entries[other]], {})
	return recipe_index.get(form + ":" + signature(entries, base), {})


static func product(name: String, stats: Dictionary) -> Dictionary:
	var damage: int = stats.get("damage", 0)
	var block: int = stats.get("block", 0) + (2 if stats.get("sturdy", false) else 0)
	var kind := "skill"
	if damage > block:
		kind = "attack"
	elif block > damage:
		kind = "defense"
	var card := {"name": name, "kind": kind, "art": 17, "cost": 0, "tags": [], "product": true}
	card.merge(stats, true)
	return card


static func fusion_play_cost(ingredients: Array) -> int:
	var total := 0
	var moves := 0
	for instance: Dictionary in ingredients:
		var card := data(instance)
		if card.kind != "material":
			total += card.cost
			moves += 1
	if moves == 0:
		return 0
	return maxi(1, ceili(float(total) / moves))


static func craft(ingredients: Dictionary, base_index: int, form: String) -> Dictionary:
	if form.is_empty() or not ingredients.has(base_index):
		return {}
	var indices := ingredients.keys()
	indices.sort()
	if indices.front() < 0 or indices.back() >= 9 or shape(indices) != form:
		return {}
	var ids := {}
	for index: int in ingredients:
		ids[index] = ingredients[index].id
	var recipe := named_recipe(ids, base_index, form)
	if recipe.is_empty():
		return {}
	var card := product(recipe.name, recipe.stats)
	if card.kind == "attack" and card.get("damage", 0) > 0:
		var status_keys := ["burn", "poison", "area_poison", "weak", "vulnerable", "attack_down", "chain_status"]
		var status_total := 0
		for key: String in status_keys:
			status_total += int(card.get(key, 0))
		if status_total > 0:
			# Shift attribute attacks toward control: 35% less damage, 50% more status.
			card.damage = maxi(1, card.damage - ceili(card.damage * .35))
			for key: String in status_keys:
				if int(card.get(key, 0)) > 0:
					card[key] = ceili(card[key] * 1.5)
	card["cost"] = fusion_play_cost(ingredients.values())
	var main := primary(card.kind)
	if card.has(main):
		var upgrades := 0
		for instance: Dictionary in ingredients.values():
			if instance.get("upgraded", false) and supports_upgrade(instance.id):
				upgrades += 1
		card[main] += 3 * mini(2, upgrades)
	card["named"] = true
	card["recipe_id"] = recipe.id
	return card


static func options(board: Array, base: int) -> Array:
	var groups: Array = []
	if base < 0 or base >= board.size() or board[base].card == null or board[base].slag:
		return groups
	var occupied: Array = []
	for i in board.size():
		if board[i].card != null and not board[i].slag:
			occupied.append(i)
	add_options(board, base, occupied, 0, [], groups)
	groups.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.indices.size() != b.indices.size():
			return a.indices.size() > b.indices.size()
		for i in a.indices.size():
			if a.indices[i] != b.indices[i]:
				return a.indices[i] < b.indices[i]
		return false)
	return groups


static func add_options(board: Array, base: int, occupied: Array, start: int, indices: Array, groups: Array) -> void:
	if indices.size() >= 2 and indices.has(base):
		var form := shape(indices)
		if not form.is_empty() and (indices.size() < 5 or base == 4):
			var ingredients := {}
			for index: int in indices:
				ingredients[index] = board[index].card
			var card := craft(ingredients, base, form)
			if not card.is_empty():
				groups.append({"indices": indices, "shape": form, "card": card})
	if indices.size() < 5:
		for i in range(start, occupied.size()):
			add_options(board, base, occupied, i + 1, indices + [occupied[i]], groups)


static func block_gain(card: Dictionary) -> int:
	return card.get("block", 0) + (2 if card.get("sturdy", false) else 0)


static func block_reduction_percent(card: Dictionary) -> int:
	if card.has("armor_percent"):
		return card.armor_percent
	# Older fights can still contain fused cards with the previous block-removal fields.
	return 100 if card.get("strip", false) else mini(90, int(card.get("armor", 0)) * 10)


static func describe(card: Dictionary, fused: bool = false) -> String:
	if card.kind == "material":
		return "合成素材 · 贡献 %d" % contribution(card)
	if card.has("parts"):
		return "%s / %s" % [describe(card.parts[0], fused), describe(card.parts[1], fused)]
	var parts: Array[String] = []
	var block_reduction := block_reduction_percent(card)
	if block_reduction > 0:
		var scope := "全体 " if card.get("area", false) else ""
		parts.append("%s削减 %d%% 格挡" % [scope, block_reduction])
	var damage: int = card.get("damage", 0) + (card.get("fused_bonus", 0) if fused else 0)
	if damage:
		parts.append("%d 伤害" % damage if card.get("hits", 1) == 1 else "%d 伤害 ×%d" % [damage, card.hits])
		if card.get("area", false):
			parts[-1] = "全体 " + parts[-1]
	if block_gain(card):
		parts.append("%d 格挡%s" % [block_gain(card), "（稳固）" if card.get("sturdy", false) else ""])
	if card.get("rest_energy", 0):
		parts.append("结束回合")
		parts.append("下回合 +%d 精力、多抽 %d 张" % [card.rest_energy, card.rest_draw])
	for entry: Array in [["draw", "抽 %d 张"], ["burn", "灼烧 %d"], ["weak", "虚弱 %d"], ["poison", "中毒 %d"], ["vulnerable", "易伤 %d"],
			["splash", "溅射 %d"], ["counter", "反击 %d"], ["retain_block", "保留格挡 %d"],
			["retain_hand", "回合结束保留 %d 张"], ["charge", "下回合首击 +%d"], ["next_attack_bonus", "下次攻击每段 +%d 伤"], ["reduce", "首次受伤 −%d"],
			["next_paid_product_energy", "本回合打出下张付费造物后返还 %d 精力"],
			["fuse_discount", "本回合打出下张付费造物后返还 %d 精力"],
			["next_fuse_discount", "下回合打出首张付费造物后返还 %d 精力"], ["vulnerable_bonus", "目标易伤时 +%d 伤"],
			["board_oil", "台面有油时灼烧 +%d"], ["poison_blast", "中毒层数 ×%d 伤"], ["fused_bonus", "本回合熔铸后 +%d 伤"],
			["oil", "挂油 %d"], ["paralyze", "麻痹 %d"], ["all_paralyze", "全体麻痹 %d"], ["area_poison", "全体中毒 %d"],
			["extra_area", "全体额外伤害 %d"], ["self_loss", "失去 %d 生命"], ["hand_bonus", "本场手牌上限 +%d"],
			["attack_bonus", "本回合下一击 +%d"], ["attack_down", "目标下回合攻击 −%d"], ["next_draw_down", "下回合少抽 %d"],
			["ignore_block", "无视 %d 格挡"], ["miss", "目标下回合 %d%% 概率打空"], ["delayed_blast", "下回合全体受伤 %d"],
			["evade", "回避 %d 次攻击"], ["hit_oil", "受击时挂油 %d"], ["hit_poison", "攻击者中毒 %d"],
			["hit_burn", "攻击者灼烧 %d"], ["hit_attack_down", "攻击者下次攻击 −%d"], ["hit_weak", "攻击者虚弱 %d"],
			["hit_shock", "受击放电 %d"], ["block_lock", "禁止获得格挡 %d 回合"], ["execute_bonus", "精英/首领进入阈值 +%d 伤"]]:
		if card.get(entry[0], 0) and not (entry[0] == "fused_bonus" and fused):
			var scope := ""
			if card.get("area_status", false) and entry[0] in ["burn", "weak", "poison", "vulnerable", "oil", "paralyze", "attack_down", "miss", "block_lock"]:
				scope = "全体 "
			parts.append(scope + entry[1] % card[entry[0]])
	if card.get("chain_status", 0):
		parts.append("攻击后全体连锁 %d 层" % card.chain_status)
	if card.get("barbs", 0):
		parts.append("本场每段自动用牌伤害追加 %d 伤，可叠加并触发连锁" % card.barbs)
	if card.get("overdraw_strength", 0):
		parts.append("力量 +%d 持续 %d 回合" % [card.overdraw_strength, card.overdraw_turns])
		parts.append("随后虚弱 %d 回合" % card.overdraw_weak)
	if card.get("poison_bonus", 0):
		var poison_text := "每层中毒 +%d 伤" % card.poison_bonus
		if card.get("poison_bonus_cap", 0):
			poison_text += "（最多 +%d）" % card.poison_bonus_cap
		parts.append(poison_text)
	if card.get("poison_hit", false):
		var poison_text := "主目标按实际伤害的 1/3 施毒（向上取整"
		if card.get("poison_cap", 0):
			poison_text += "，最多 %d 层" % card.poison_cap
		parts.append(poison_text + "）")
	for flag: Array in [["pierce", "贯穿"], ["execute", "低于 30% 时伤害翻倍"], ["oiled", "命中挂油"], ["fuel", "点燃带油目标"],
			["greasy", "命中灼烧目标时伤害 ×1.5，否则挂油"], ["oil_burn_double", "目标有油时，本次灼烧翻倍并消耗油"],
			["poison_ward", "受击时使攻击者虚弱 1"], ["backpack", "本场战斗回合结束保留手牌"],
			["clear_poison", "命中后清除目标中毒"], ["poison_double", "目标中毒层数 ×2"], ["protect", "保护熔合台"], ["delay", "延迟敌人意图"],
			["double_next_turn", "下回合首张攻击伤害翻倍"],
			["echo", "下一张牌触发两次"], ["stasis", "敌人本回合不行动"], ["exhaust", "消耗"],
			["no_attack", "本回合不能攻击"], ["no_draw", "本回合不能抽取或换牌"], ["halve_hit", "首次受伤减半"],
			["retain_half", "保留一半格挡"], ["reflect", "本回合反弹首次来袭攻击"], ["death_ward", "免一次致命伤"],
			["execute_kill", "普通敌人低于 30% 时处决；精英和首领低于 15% 时处决"], ["invisible", "本回合隐形"],
		["first_draw_per_turn", "本实例每回合首次结算时抽牌"],
			["foresee", "查看目标下一步意图"], ["charge_on_hit", "本回合每受击 3 次放电 6"], ["chain", "跳向另一敌人"],
			["always_ignite", "直接点燃"], ["charge_area", "放电波及全体"]]:
		if card.get(flag[0], false):
			parts.append(flag[1])
	if card.get("choice", "") == "copy":
		parts.append("复制一张手牌，本回合 0 费")
	elif card.get("choice", "") == "reclaim":
		parts.append("从弃牌堆取回一张")
	if not card.get("upgradable", true):
		parts.append("不可强化")
	return " · ".join(parts)
