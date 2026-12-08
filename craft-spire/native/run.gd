extends "res://native/exploration.gd"

const SAVE_VERSION := 12
const HAND_LIMIT := 10
const ENEMIES := {
	"sentry": {"name": "木桩卫兵", "hp": 50, "hint": "架起木盾后的下一步是横扫。"},
	"rust": {"name": "锈甲卫", "hp": 45, "hint": "磨甲回合获得格挡和力量，随后发动重劈。"},
	"thief": {"name": "窃料贼", "hp": 35, "hint": "会偷走库存材料，遁形时获得格挡并回避一次攻击，接着发动伏击。"},
	"slime": {"name": "火油史莱姆", "hp": 30, "hint": "油浴时增强力量，死亡时爆炸。", "immune": true},
	"fire_slime": {"name": "火史莱姆", "hp": 34, "hint": "先喷火攻击，接着给工匠施加灼烧，最后缩壳获得格挡。"},
	"slime_pup_heavy": {"name": "小史莱姆", "hp": 12, "hint": "先停歇，再撞击，最后连续撞两次。"},
	"slime_pup_quick": {"name": "小史莱姆", "hp": 8, "hint": "先轻撞，再停歇，最后猛撞。"},
	"moss": {"name": "苔藓爬虫", "hp": 32, "hint": "攻击附带虚弱。"},
	"elite": {"name": "铸甲匠", "hp": 110, "hint": "铸甲后发动重锤。淬火时回复生命，本场首次淬火会净化。"},
	"naiwa": {"name": "奶蛙", "hp": 150, "hint": "大笑时发出声波。发怒后，本场的声波伤害和防御格挡都会提高。"},
	"molten": {"name": "熔铁守卫", "hp": 62, "hint": "每回合获得 4 格挡。"},
	"overseer": {"name": "铁面监工", "hp": 65, "hint": "存活时队友的攻击 +2。"},
	"miner": {"name": "双锤兵", "hp": 90, "hint": "架锤后发动蓄力重击，所有攻击均为两段。"},
	"slag_crawler": {"name": "熔渣爬虫", "hp": 58, "hint": "甲壳裂缝中翻涌着熔渣，攻击会附着灼烧。"},
	"ash_hound": {"name": "灰烬猎犬", "hp": 44, "hint": "成群猎食，连击后撕咬猎物的斗志。"},
	"iron_leech": {"name": "蚀铁水蛭", "hp": 52, "hint": "锈链上的寄生者，以酸液腐蚀猎物的架势。"},
	"pressure_worker": {"name": "炉压工", "hp": 62, "hint": "背负高压炉罐，持续增压后释放连击。"},
	"forge_priest": {"name": "熔炉祭司", "hp": 125, "hint": "以火焰净化异状，并在祭坛上修复自身。"},
	"pit_foreman": {"name": "深井监工", "hp": 138, "hint": "双锤碾压深井，架锤蓄力后发动重击。"},
	"rewind_clock": {"name": "回溯钟表", "hp": 120, "hint": "钟摆重击后接三连齿轮，随后同时回溯生命并强化。"},
	"boss": {"name": "炉心守卫", "hp": 250, "hint": "熔渣喷口会烧毁标记格里的材料。半血过载，净化炉心或炉心蓄势后发动双炉锤。",
		"boss": true, "base_label": "灼热炉心", "phase_label": "炉心过载"},
	"abyss_core": {"name": "深渊炉心", "hp": 320, "hint": "炉压达到 3 时发动超压喷发，攻击命中可泄压。半血后核心暴露，受到伤害 +50%，但攻势会加剧。",
		"boss": true, "base_label": "深井压炉", "phase_label": "核心暴露"}
}
const ENEMY_ACTIONS := {
	"sentry": [
		{"name": "横扫", "attack": 13},
		{"name": "碎屑", "attack": 5, "weak": 1},
		{"name": "木盾", "attack": 8, "block": 10},
	],
	"rust": [
		{"name": "锈刃", "attack": 10},
		{"name": "磨甲", "attack": 7, "block": 9, "strength": 1},
		{"name": "重劈", "attack": 13},
		{"name": "锈蚀", "attack": 5, "weak": 1},
	],
	"thief": [
		{"name": "短刃", "attack": 7},
		{"name": "撒沙", "attack": 5, "weak": 1},
		{"disrupt": "steal_supply"},
		{"name": "遁形", "block": 8, "dodge": 1},
		{"name": "伏击", "attack": 11},
	],
	"slime": [
		{"name": "撞击", "attack": 9},
		{"name": "油浴", "strength": 2},
		{"name": "油溅", "attack": 6, "weak": 1},
	],
	"fire_slime": [
		{"name": "喷火", "attack": 13},
		{"name": "吐焰", "burn": 5},
		{"name": "缩壳", "block": 12},
	],
	"slime_pup_heavy": [
		{"name": "停歇"},
		{"name": "撞击", "attack": 6},
		{"name": "双撞", "attack": 2, "hits": 2},
	],
	"slime_pup_quick": [
		{"name": "轻撞", "attack": 4},
		{"name": "停歇"},
		{"name": "猛撞", "attack": 10},
	],
	"elite": [
		{"name": "锤击", "attack": 15},
		{"name": "铸甲", "attack": 9, "block": 12, "strength": 1},
		{"name": "重锤", "attack": 24},
		{"name": "淬火", "attack": 8, "heal": 5, "cleanse": true},
	],
	"naiwa": [
		{"name": "大笑声波", "attack": 10},
		{"name": "起势防御", "block": 15, "pose": "brace"},
		{"name": "愤怒强化", "strength": 3, "block_bonus": 2, "pose": "rage"},
	],
	"miner": [
		{"name": "双锤", "attack": 10, "hits": 2},
		{"name": "架锤", "attack": 6, "hits": 2, "block": 10},
		{"name": "蓄力重击", "attack": 13, "hits": 2, "strength": 2},
	],
	"boss": [
		{"name": "炉心冲击", "attack": 17},
		{"name": "熔渣喷口", "attack": 12, "disrupt": "scorch"},
		{"name": "烈焰喷发", "attack": 28, "wide": true},
	],
	"slag_crawler": [
		{"name": "熔渣溅射", "attack": 10, "burn": 2},
		{"name": "裂甲连抓", "attack": 7, "hits": 2},
		{"name": "缩壳", "block": 8},
	],
	"ash_hound": [
		{"name": "灰烬扑咬", "attack": 12},
		{"name": "连环撕咬", "attack": 6, "hits": 2},
		{"name": "威慑低吼", "attack": 8, "weak": 1},
	],
	"iron_leech": [
		{"name": "酸液侵蚀", "attack": 9, "frail": 1},
		{"name": "锈链盘绕", "block": 10},
		{"name": "吸铁猛刺", "attack": 14},
	],
	"pressure_worker": [
		{"name": "炉压增压", "strength": 2},
		{"name": "高压冲锤", "attack": 10},
		{"name": "双阀连击", "attack": 7, "hits": 2},
	],
	"forge_priest": [
		{"name": "祭火灼烧", "attack": 8, "burn": 3},
		{"name": "净化与重铸", "block": 6, "heal": 8, "cleanse": true},
		{"name": "熔炉审判", "attack": 18},
	],
	"pit_foreman": [
		{"name": "双锤碾压", "attack": 9, "hits": 2},
		{"name": "架锤蓄势", "block": 12, "strength": 2},
		{"name": "深井重击", "attack": 22},
	],
	"rewind_clock": [
		{"name": "钟摆重击", "attack": 25},
		{"name": "齿轮三连", "attack": 4, "hits": 3},
		{"name": "回溯", "rewind": true, "strength": 3},
	],
	"abyss_core": [
		{"name": "深井增压", "attack": 25, "strength": 1},
		{"name": "熔渣喷吐", "attack": 4, "hits": 3, "burn": 3},
		{"name": "紧急泄压", "block": 20, "heal": 6, "weak": 1},
	],
}
const BOSS_OVERLOAD := {
	"boss": [
		{"name": "净化炉心", "block": 14, "strength": 1, "cleanse": true},
		{"name": "双炉锤", "attack": 13, "hits": 2},
		{"name": "过载喷发", "attack": 22, "wide": true},
	],
	"abyss_core": [
		{"name": "过压增压", "attack": 25, "strength": 1},
		{"name": "熔核喷射", "attack": 4, "hits": 4, "burn": 3},
		{"name": "连锁重锤", "attack": 11, "hits": 2},
	],
}
const FRAIL_ROUNDS := 2
const LEGACY_ROUTE := [
	[{"id": "gate", "name": "锻炉入口", "text": "木桩卫兵", "enemies": ["sentry"], "type": "fight"}],
	[{"id": "hall", "name": "锈甲长廊", "text": "锈甲卫", "enemies": ["rust"], "type": "fight"}],
	[{"id": "tunnel", "name": "废料通道", "text": "窃料贼", "enemies": ["thief"], "type": "fight"},
	 {"id": "pool", "name": "火油沉池", "text": "苔藓爬虫与火油史莱姆", "enemies": ["moss", "slime"], "scale": 0.7, "type": "fight"}],
	[{"id": "camp", "name": "余烬营地", "text": "休息、删牌或淬炼", "type": "rest"},
	 {"id": "shopfloor", "name": "无人锻坊", "text": "熔炉匠 · 奖励牌自带淬炼", "enemies": ["elite"], "type": "elite"}],
	[{"id": "vent", "name": "熔铁闸门", "text": "熔铁守卫", "enemies": ["molten"], "type": "fight"},
	 {"id": "shaft", "name": "升降井", "text": "铁面监工与双持矿工", "enemies": ["overseer", "miner"], "scale": 0.65, "type": "fight"}],
	[{"id": "core", "name": "炉心王座", "text": "炉心 · 两阶段首领", "enemies": ["boss"], "type": "boss"}]
]
const DISRUPT_NAMES := {"steal": "偷取", "crush": "摧毁", "slag": "填炉渣",
	"area": "粉碎 2×2", "steal_supply": "偷取材料", "scorch": "烧毁标记格材料"}
const ZONES := [[0, 1, 3, 4], [1, 2, 4, 5], [3, 4, 6, 7], [4, 5, 7, 8]]

var events: Array = []

func new_run(seed_value: int = -1) -> void:
	if seed_value < 0:
		seed_value = randi_range(1, 999999999)
	var deck := Cards.STARTER.map(func(id: String) -> Dictionary: return {"id": id})
	state = {"version": SAVE_VERSION, "map_seed": seed_value, "map_version": ChapterMap.MAP_VERSION, "chapter": 1,
		"hp": 70, "max_hp": 70, "deck": deck, "next_id": 1,
		"floor": 0, "path": [], "wins": 0, "fused": 0, "screen": "map", "fight": {}, "reward": [],
		"material_slots": Materials.empty(), "material_reward": [],
		"equipment": [], "self_melt_used": false}
	setup_exploration()
	events.clear()
	for drop: Dictionary in Materials.roll(Catalog.MATERIALS, 3, 2, 2):
		gain_material(drop.id, drop.amount)
	begin_chapter()


func begin_chapter() -> void:
	var candidates := Relics.CHAPTER_ITEMS.keys().filter(func(id: String) -> bool: return not has_relic(id))
	candidates.shuffle()
	state.chapter_relic_offers = candidates.slice(0, 3)
	state.screen = "chapter_relic"


func start_chapter(chapter: int) -> void:
	state.chapter = clampi(chapter, 1, ChapterMap.CHAPTER_COUNT)
	if state.get("map_seed", null) == null:
		state.map_seed = randi_range(1, 999999999)
	state.map = ChapterMap.roll_map(state.map_seed, state.chapter)
	state.map_version = ChapterMap.MAP_VERSION
	state.floor = 0
	state.path = []
	state.shops_visited = 0
	state.shop = []
	state.events_seen = []
	state.event = {}
	state.chest = {}
	state.relic_reward = []
	state.reward_gold = 0
	state.upcoming = {}
	state.result_text = ""
	state.advance = 1
	state.melt_equipment_blocked = false
	state.fight = {}
	state.erase("battle_start_snapshot")
	state.reward = []
	state.material_reward = []
	begin_chapter()


func choose_chapter_relic(id: String) -> bool:
	if state.screen != "chapter_relic" or not state.chapter_relic_offers.has(id) or has_relic(id):
		return false
	state.chapter_relics.append(id)
	state.chapter_relic_offers = []
	match id:
		"greed":
			for card: Dictionary in random_cards(3, {"ordinary":100}):
				gain_card({"id":card.id})
		"sloth":
			gain_card({"id":"lazy_rest"})
	state.screen = "map"
	if not visit("gate"):
		return false
	relic_acquired.emit(id)
	return true


func load_snapshot(snapshot: Dictionary) -> void:
	var source: Dictionary = snapshot
	var restart_battle: bool = snapshot.get("screen") == "battle" and snapshot.get("battle_start_snapshot") is Dictionary
	if restart_battle:
		var battle_start: Dictionary = snapshot.battle_start_snapshot
		source = battle_start.duplicate(true)
		source["battle_start_snapshot"] = battle_start.duplicate(true)
	state = source.duplicate(true)
	state["map_seed"] = state.get("map_seed", null)
	state["map_version"] = state.get("map_version", 1)
	state["chapter"] = state.get("chapter", 1)
	setup_exploration()
	if state.version < 9:
		purge_unused_materials()
	if state.version < 7:
		migrate_route()
	if state.version == 1:
		split_legacy_materials()
	if state.version < 3 and not state.fight.is_empty():
		var f: Dictionary = state.fight
		f.hand.append_array(f.get("cooling", []))
		f.erase("cooling")
	if state.version < 4:
		migrate_material_inventory()
	elif state.version == 4:
		migrate_previous_inventory()
	var had_backpack: bool = state.get("backpack", false)
	state.erase("backpack")
	if had_backpack and state.screen == "battle":
		state.fight["backpack"] = true
	var crafted: Dictionary = state.get("crafted_recipes", {})
	for key: String in crafted.keys():
		if crafted[key].has("cells"):
			crafted.erase(key)
	var f: Dictionary = state.fight
	if not f.is_empty():
		f.erase("melt_uses")
		f.erase("ultimate_used")
		f.get_or_add("next_paid_product_energy", f.get("fuse_discount", 0))
		f.get_or_add("pending_product_energy", f.get("pending_fuse_discount", 0))
		f.erase("fuse_discount")
		f.erase("pending_fuse_discount")
		f.get_or_add("cooling", [])
		if state.screen == "battle":
			update_scorch_marker()
	migrate_revised_relics(state, restart_battle)
	var checkpoint: Variant = state.get("battle_start_snapshot", null)
	if checkpoint is Dictionary and not checkpoint.is_empty():
		migrate_revised_relics(checkpoint, true)
	events.clear()
	state.version = SAVE_VERSION


func migrate_revised_relics(snapshot: Dictionary, battle_start: bool) -> void:
	if snapshot.get("version", SAVE_VERSION) >= SAVE_VERSION:
		return
	var owned: Array = snapshot.get("relics", [])
	if owned.has("whole_core"):
		var slots: Array = snapshot.get_or_add("material_slots", [])
		while slots.size() < Materials.SIZE + int(owned.has("old_weight")):
			slots.append({"material": "", "count": 0})
		snapshot.erase("inventory_notice")
	var fight: Dictionary = snapshot.get("fight", {})
	fight.erase("relic_echo_used")
	fight.erase("relic_echo_pending")
	fight.erase("glove_used")
	if owned.has("time_crucible"):
		snapshot.max_hp += 10
		if battle_start and not fight.is_empty():
			fight["relic_echo_pending"] = true
	snapshot.version = SAVE_VERSION


func purge_unused_materials() -> void:
	state.erase("material_traits")
	for slot: Dictionary in state.get("material_slots", []):
		if not Cards.is_recipe_material(slot.material):
			slot.material = ""
			slot.count = 0
	var used_material := func(card: Dictionary) -> bool: return Cards.is_recipe_material(card.id)
	for pile: String in ["material_deck", "material_reward", "pending_drop"]:
		if state.has(pile):
			state[pile] = state[pile].filter(used_material)
	var known_card := func(card: Dictionary) -> bool: return card.has("result") or Cards.BOOK.has(card.get("id", ""))
	for pile: String in ["deck", "reward"]:
		if state.has(pile):
			state[pile] = state[pile].filter(known_card)
	var fight: Dictionary = state.fight
	fight.erase("battle_melt_taken")
	for pile: String in ["materials", "material_draw", "material_discard"]:
		if fight.has(pile):
			fight[pile] = fight[pile].filter(used_material)
	for pile: String in ["hand", "draw", "discard"]:
		if fight.has(pile):
			fight[pile] = fight[pile].filter(known_card)
	for slot: Dictionary in fight.get("board", []):
		if slot.card != null and not known_card.call(slot.card):
			slot.card = null
	if fight.has("base") and not fight.get("board", []).is_empty():
		refresh_base()


func migrate_route() -> void:
	for index in mini(state.path.size(), LEGACY_ROUTE.size()):
		var id: String = state.path[index]
		var floor := index if index < LEGACY_ROUTE.size() - 1 else last_floor()
		for entry: Dictionary in LEGACY_ROUTE[index]:
			if entry.id == id:
				var node := entry.duplicate(true)
				node.merge({"floor":floor, "lane":1, "arena":id, "legacy":true})
				var row: Array = state.map[floor]
				row[row.find_custom(func(item: Dictionary) -> bool: return item.lane == 1)] = node
				break
	if not state.fight.is_empty():
		state.fight.merge({"arena":state.fight.node, "legacy":true})
	if state.floor >= LEGACY_ROUTE.size() - 1 and state.path.has("core"):
		state.floor = last_floor()


func migrate_previous_inventory() -> void:
	state.merge({"equipment": [], "self_melt_used": false, "material_reward": []})
	if state.screen == "material_drop":
		state.screen = "material_reward"
	for drop: Dictionary in state.get("pending_drop", []):
		state.material_reward.append({"id": drop.id, "received": drop.amount, "amount": drop.amount + drop.get("lost", 0)})
	state.erase("pending_drop")
	var f: Dictionary = state.fight
	if not f.is_empty():
		for record: Dictionary in f.get("cooling", []):
			f.hand.append(record.get("card_instance", record))
		f.erase("cooling")


func split_legacy_materials() -> void:
	state.material_deck = []
	var former_deck: Array = state.deck
	state.deck = []
	for card: Dictionary in former_deck:
		if Cards.data(card).kind == "material":
			state.material_deck.append(card)
		else:
			state.deck.append(card)
	state.merge({"material_reward": [], "supplies": []})
	if not state.fight.is_empty():
		var f: Dictionary = state.fight
		f.merge({"materials": [], "material_draw": [], "material_discard": []})
		for pair: Array in [["hand","materials"], ["draw","material_draw"], ["discard","material_discard"]]:
			var old_pile: Array = f[pair[0]]
			f[pair[0]] = []
			for card: Dictionary in old_pile:
				f[pair[1] if Cards.data(card).kind == "material" else pair[0]].append(card)
	if state.screen == "reward":
		state.reward = state.reward.filter(func(card: Dictionary) -> bool: return Cards.data(card).kind != "material")


func migrate_material_inventory() -> void:
	state.merge({"material_slots": Materials.empty(), "equipment": [],
		"self_melt_used": false, "material_reward": []})
	var stock: Dictionary = {}
	for card: Dictionary in state.get("material_deck", []):
		stock[card.id] = stock.get(card.id, 0) + 1
	var f: Dictionary = state.fight
	if not f.is_empty():
		for pile: String in ["materials", "material_draw", "material_discard"]:
			for card: Dictionary in f.get(pile, []):
				stock[card.id] = maxi(stock.get(card.id, 0), 1)
			f.erase(pile)
		for slot: Dictionary in f.board:
			if slot.card != null and Cards.data(slot.card).kind == "material":
				stock[slot.card.id] = maxi(0, stock.get(slot.card.id, 0) - 1)
	for id: String in stock:
		if stock[id] > 0:
			Materials.gain(state.material_slots, id, stock[id])
	state.erase("material_deck")
	state.erase("supplies")
	for drop: Dictionary in state.material_reward:
		drop["amount"] = drop.get("amount", 1)
	if state.screen == "material_reward":
		receive_material_reward()
	elif state.screen == "supplies":
		var pool := Catalog.MATERIALS.duplicate()
		for id: String in stock:
			pool.erase(id)
		for drop: Dictionary in Materials.roll(pool, maxi(0, 3 - stock.size()), 2, 2):
			Materials.gain(state.material_slots, drop.id, drop.amount)
		state.screen = "map"
		visit("gate")


func visit(id: String) -> bool:
	if not can_visit(id):
		return false
	var room := node_for(id)
	events.clear()
	reveal_question(room)
	state.path.append(id)
	match room.type:
		"rest":
			state.screen = "rest"
			return true
		"shop":
			open_shop()
			return true
		"event":
			open_event()
			return true
		"chest":
			open_chest()
			return true
	var enemies: Array = []
	var scale: float = room.get("scale", 1.0)
	var enemy_bonus: float = state.upcoming.get("enemy_bonus", 0.0)
	state.upcoming.erase("enemy_bonus")
	for enemy_id: String in room.enemies:
		var hp := roundi(ENEMIES[enemy_id].hp * scale * (1.0 + enemy_bonus))
		enemies.append({"id": enemy_id, "index": enemies.size(), "hp": hp, "max_hp": hp,
			"block": 0, "burn": 0, "weak": 0, "chain_status": 0, "clock": 0, "scale": scale})
	var draw: Array = []
	var combined: Dictionary = state.upcoming.get("combined", {})
	var reserved: Array = combined.get("reserved", []).duplicate()
	for card: Dictionary in state.deck:
		if not card.has("duid"):
			card["duid"] = next_uid()
		if reserved.has(card.id):
			reserved.erase(card.id)
			continue
		var instance := card.duplicate()
		instance["uid"] = next_uid()
		draw.append(instance)
	var board: Array = []
	for i in 9:
		board.append({"card": null, "slag": false})
	state.erase("battle_start_snapshot")
	state.fight = {"node": id, "arena":room.arena, "enemies": enemies, "target": 0, "turn": 0, "energy": 3, "block": 0, "weak": 0,
		"counter": 0, "fused": false, "base": -1, "hand": [], "draw": draw, "discard": [],
		"board": board, "log": [], "cooling":[], "draw_once": {}}
	state.screen = "battle"
	shuffle_draw_pile(draw, false)
	battle_start_relics()
	for card: Dictionary in state.upcoming.get("bonus_cards", []):
		state.fight.hand.append({"id":card.id, "uid":next_uid(), "borrowed":true})
	if state.upcoming.has("bonus_cards"):
		line("熔渣池 · 3 张临时招式加入手牌。")
	state.upcoming.erase("bonus_cards")
	if not combined.is_empty():
		state.fight.hand.append({"uid":next_uid(), "result":combined.card})
		state.fused += 2
		line("双生熔炉 · %s已加入手牌，打出需 %d 精力。" % [combined.card.name, combined.card.cost])
	state.upcoming.erase("combined")
	start_turn()
	remember_battle_start()
	return true


func remember_battle_start() -> void:
	state.erase("battle_start_snapshot")
	state["battle_start_snapshot"] = state.duplicate(true)


func restore_battle_start() -> bool:
	var snapshot: Variant = state.get("battle_start_snapshot", null)
	if not snapshot is Dictionary or snapshot.is_empty():
		return false
	state = snapshot.duplicate(true)
	state["battle_start_snapshot"] = snapshot.duplicate(true)
	return true


func battle_start_relics() -> void:
	if has_relic("time_crucible"):
		state.fight["relic_echo_pending"] = true
	if has_relic("bread"):
		var healed := mini(3, state.max_hp - state.hp)
		state.hp += healed
		if healed:
			line("半块面包 · 回复 %d 生命。" % healed)
	if has_relic("smith_thumb"):
		var slots: Array = state.material_slots.filter(func(slot: Dictionary) -> bool: return slot.count > 0)
		if not slots.is_empty():
			var id: String = slots.pick_random().material
			if gain_material(id, 1):
				line("铁匠的拇指 · 补充%s ×1。" % Cards.BOOK[id].name)


func next_uid() -> int:
	var id: int = state.next_id
	state.next_id += 1
	return id


func draw_cards(fight: Dictionary, count: int) -> void:
	if fight.get("no_draw", false):
		return
	var remaining := mini(count, hand_limit() - fight.hand.size())
	while remaining > 0:
		if fight.draw.is_empty():
			if fight.discard.is_empty():
				return
			fight.draw = fight.discard
			fight.discard = []
			shuffle_draw_pile(fight.draw, true)
		var batch := mini(remaining, fight.draw.size())
		var drawn: Array[int] = []
		for i in batch:
			var card: Dictionary = fight.draw.pop_back()
			fight.hand.append(card)
			drawn.append(card.uid)
		events.append({"kind":"draw_hand", "cards":drawn, "hand":fight.hand.duplicate(),
			"draw_count":fight.draw.size(), "discard_count":fight.discard.size()})
		remaining -= batch


func shuffle_draw_pile(cards: Array, from_discard: bool) -> void:
	if cards.is_empty():
		return
	cards.shuffle()
	events.append({"kind": "shuffle", "count": cards.size(), "from_discard": from_discard})
	if from_discard:
		line("已洗牌 · %d 张弃牌洗回抽牌堆。" % cards.size())


func start_turn() -> void:
	var f: Dictionary = state.fight
	f.turn += 1
	if has_relic("wrath"):
		f["strength"] = f.get("strength", 0) + 1
		line("暴怒 · 获得 1 点力量。")
	if f.has("overdraw_effects"):
		f.overdraw_effects = f.overdraw_effects.filter(func(effect: Dictionary) -> bool:
			return effect.weak_until >= f.turn)
	f.block = mini(f.block, f.get("retain_block", 0)) + (3 if has_relic("anvil_heart") else 0)
	f.counter = 0
	f.energy = turn_energy() + f.get("next_rest_energy", 0)
	f.erase("next_rest_energy")
	f.fused = false
	f["retain_block"] = 0
	f["retain_hand"] = 0
	f["turn_products_played"] = 0
	f.erase("whole_core_used")
	f["next_paid_product_energy"] = f.get("pending_product_energy", 0)
	f.erase("pending_product_energy")
	f["draw_once"] = {}
	f["reduce"] = 0
	f["protected"] = false
	f["stasis"] = false
	f["echo_pending"] = false
	f["poison_ward"] = false
	for key: String in ["no_attack", "no_draw", "halve_hit", "reflect", "invisible", "hit_oil",
		"hit_weak", "hit_attack_down", "hit_poison", "hit_burn", "hit_shock", "evade", "attack_bonus",
		"charge_on_hit", "charge_area", "hit_charge"]:
		f.erase(key)
	f["ready_charge"] = f.get("charge", 0)
	f["charge"] = 0
	f["double_first_attack"] = f.get("pending_double_attack", false)
	f.erase("pending_double_attack")
	for enemy: Dictionary in f.enemies:
		if enemy.hp <= 0:
			continue
		var chain: int = int(enemy.get("chain_status", 0))
		if chain > 0:
			enemy["chain_status"] = chain - 1
			if chain == 1:
				enemy.erase("chain_status")
		if enemy.get("block_lock", 0):
			enemy.block_lock = int(enemy.block_lock) - 1
		elif enemy.id == "rust" and f.get("legacy", false):
			enemy.block = [4, 6, 5, 6][enemy.clock % 4]
		elif enemy.id == "molten":
			enemy.block = 4
	update_scorch_marker()
	var gear_draw := 0
	f["gear_power"] = 0
	for gear: Dictionary in state.equipment:
		match gear.kind:
			"attack": f.gear_power += gear.value
			"defense": f.block += gear.value
			"skill": gear_draw += gear.value
	var waiting: Array = []
	for record: Dictionary in f.cooling:
		record.turns = maxi(0, record.turns - 1)
		if record.turns == 0 and f.hand.size() < hand_limit():
			f.hand.append(record.card)
			line("%s冷却完成，已加入手牌。" % Cards.data(record.card).name)
		else:
			waiting.append(record)
	f.cooling = waiting
	var desired_draw: int = 5 + 2 * int(has_relic("greed")) + gear_draw + f.get("next_rest_draw", 0)
	draw_cards(f, maxi(0, desired_draw - int(has_relic("broken_core")) - f.get("next_draw_down", 0)))
	f.erase("next_draw_down")
	f.erase("next_rest_draw")


func turn_energy() -> int:
	return 3 + int(has_relic("broken_core")) + int(has_relic("lust")) + int(has_relic("pride"))


func hand_limit() -> int:
	return HAND_LIMIT + int(state.fight.get("hand_bonus", 0))


func line(text: String) -> void:
	var log: Array = state.fight.log
	log.push_front(text)
	if log.size() > 40:
		log.pop_back()


func richest() -> int:
	var best := -1
	var amount := -1
	var board: Array = state.fight.board
	for i in board.size():
		if board[i].card == null:
			continue
		var value := Cards.contribution(Cards.data(board[i].card))
		if value > amount:
			amount = value
			best = i
	return best


func intent(enemy: Dictionary) -> Dictionary:
	var action := legacy_intent(enemy) if state.fight.get("legacy", false) else battle_intent(enemy)
	if action.get("disrupt", "") == "scorch":
		action["tile"] = state.fight.get("scorch_slot", -1)
	if action.get("block", 0) > 0:
		action.block += int(enemy.get("block_bonus", 0))
	action["hits"] = action.get("hits", int(action.get("attack", 0) > 0))
	action["hit"] = attack_damage(enemy, action)
	return action


# 敌人一次攻击的“攻击伤害”：加伤与减伤都先作用在这里，之后才乘攻击次数。
func attack_damage(enemy: Dictionary, action: Dictionary) -> int:
	var base_damage: int = action.get("attack", 0)
	if base_damage <= 0:
		return 0
	var damage := roundi(base_damage * enemy.scale) + int(enemy.get("strength", 0))
	if damage > 0 and enemy.id != "overseer":
		for ally: Dictionary in state.fight.enemies:
			if ally.id == "overseer" and ally.hp > 0:
				damage += 2
	damage = maxi(0, damage - enemy.get("attack_down", 0))
	if enemy.weak > 0 and not action.get("cleanse", false):
		damage = floori(damage * .75)
	return floori(damage * 1.25) if frail_turns() > 0 else damage


func battle_intent(enemy: Dictionary) -> Dictionary:
	if enemy.id == "abyss_core" and not state.fight.get("legacy", false):
		return abyss_core_intent(enemy)
	var actions: Array = ENEMY_ACTIONS.get(enemy.id, [])
	var clock: int = enemy.clock
	if boss_overloaded(enemy):
		actions = BOSS_OVERLOAD.get(enemy.id, [])
		clock = enemy.get("phase_turn", 0)
	if actions.is_empty():
		return legacy_intent(enemy)
	var action: Dictionary = actions[clock % actions.size()].duplicate()
	if action.get("disrupt", "") == "steal_supply" and not state.material_slots.any(
			func(slot: Dictionary) -> bool: return slot.count > 0):
		return {"name": "空手反击", "attack": 7}
	if action.get("cleanse", false) and enemy.get("cleansed", false) \
			and not ENEMIES[enemy.id].get("repeat_cleanse", false):
		action.erase("cleanse")
		if ENEMIES[enemy.id].get("boss", false):
			action.name = "炉心蓄势" if enemy.id == "boss" else "深渊蓄势"
	return action


func abyss_core_intent(enemy: Dictionary) -> Dictionary:
	var exposed: bool = enemy.get("core_exposed", false) or enemy.hp * 2 <= enemy.max_hp
	if enemy.get("pressure", 0) >= 3:
		return {"name": "超压喷发", "attack": 35 if exposed else 30,
			"wide": true, "reset_pressure": true}
	var actions: Array = BOSS_OVERLOAD.abyss_core if exposed else ENEMY_ACTIONS.abyss_core
	var clock: int = enemy.get("phase_turn", 0) if exposed else enemy.clock
	return actions[clock % actions.size()].duplicate()


func boss_overloaded(enemy: Dictionary) -> bool:
	if not ENEMIES[enemy.id].get("boss", false) or state.fight.get("legacy", false):
		return false
	if enemy.id == "abyss_core":
		return enemy.get("core_exposed", false) or enemy.hp * 2 <= enemy.max_hp
	return enemy.has("phase_turn") or enemy.hp * 2 <= enemy.max_hp


func frail_turns() -> int:
	var f: Dictionary = state.fight
	return maxi(0, int(f.get("frail_until", -1)) - f.turn + 1)


func update_scorch_marker() -> void:
	var f: Dictionary = state.fight
	if not f.get("legacy", false):
		for enemy: Dictionary in f.enemies:
			if ENEMIES[enemy.id].get("boss", false) and enemy.hp > 0 and battle_intent(enemy).get("disrupt", "") == "scorch":
				if not f.has("scorch_slot"):
					f["scorch_slot"] = randi_range(0, 8)
				return
	f.erase("scorch_slot")


func legacy_intent(enemy: Dictionary) -> Dictionary:
	var clock: int = enemy.clock
	var action: Dictionary
	match enemy.id:
		"sentry": action = [{"attack": 15}, {"attack": 9, "block": 8}, {"attack": 17}][clock % 3]
		"rust": action = {"attack": [12, 8, 15, 8][clock % 4]}
		"thief":
			var tile := richest()
			action = {"disrupt": "steal", "tile": tile} if tile >= 0 else {"attack": 11}
		"slime": action = {"attack": 9}
		"moss": action = {"attack": 7, "weak": 1}
		"elite":
			action = {"attack": 8, "disrupt": "crush", "tile": richest()} if clock % 3 == 2 else {"attack": [13, 16][clock % 3]}
		"molten": action = {"attack": [14, 10, 14][clock % 3]}
		"overseer": action = {"attack": 14}
		"miner": action = {"attack": 6, "hits": 2}
		"boss":
			if enemy.hp * 2 > enemy.max_hp:
				action = [{"attack": 8, "disrupt": "slag"}, {"attack": 10, "block": 7}, {"attack": 13}][clock % 3]
			elif clock % 2 == 0:
				action = {"attack": 7, "hits": 2}
			else:
				@warning_ignore("integer_division")
				action = {"attack": 10, "disrupt": "area", "tiles": ZONES[(clock / 2) % ZONES.size()]}
		_: action = {}
	return action


func intent_interruption(enemy: Dictionary) -> String:
	if state.fight.get("self_bonus", 0):
		return "hidden"
	if state.fight.get("stasis", false):
		return "stasis"
	if enemy.get("delay", false):
		return "delay"
	if enemy.get("paralyze", 0):
		return "paralyze"
	return ""


func intent_text(enemy: Dictionary) -> String:
	match intent_interruption(enemy):
		"hidden": return "意图隐藏"
		"paralyze": return "麻痹 · 跳过行动"
		"stasis", "delay": return "行动暂停"
	var action := intent(enemy)
	var parts: Array[String] = []
	if action.has("name"):
		parts.append(action.name)
	if action.get("attack", 0):
		var hits: int = action.get("hits", 1)
		var amount := "%d ×%d" % [action.hit, hits] if hits > 1 else str(action.hit)
		parts.append(("范围攻击 %s" if action.get("wide", false) else "攻击 %s") % amount)
	for field: Array in [["block", "格挡"], ["heal", "回复"], ["dodge", "回避"], ["weak", "虚弱"], ["burn", "灼烧"]]:
		if action.has(field[0]):
			parts.append("%s %d" % [field[1], action[field[0]]])
	if action.has("disrupt"):
		parts.append(DISRUPT_NAMES[action.disrupt])
	if action.get("strength", 0):
		parts.append("力量 +%d" % action.strength)
	if action.get("block_bonus", 0):
		parts.append("本场防御 +%d" % action.block_bonus)
	if action.get("cleanse", false):
		parts.append("净化")
	if action.get("rewind", false):
		parts.append("回溯")
	if action.get("reset_pressure", false):
		parts.append("炉压归零")
	if enemy.id == "abyss_core" and not state.fight.get("legacy", false):
		parts.append("炉压 %d/3" % enemy.get("pressure", 0))
		if enemy.get("core_exposed", false):
			parts.append("受到伤害 +50%")
	if action.get("frail", 0):
		parts.append("破绽 %d 回合" % FRAIL_ROUNDS)
	if action.get("slow", 0):
		parts.append("下回合少抽 %d 张" % action.slow)
	return "待机" if parts.is_empty() else "  ·  ".join(parts)


func hurt_player(amount: int, pierce: bool = false) -> int:
	var absorbed := 0 if pierce else mini(state.fight.block, amount)
	state.fight.block -= absorbed
	var damage := amount - absorbed
	if damage > 0 and state.fight.get("halve_hit", false):
		damage = floori(damage * .5)
		state.fight.erase("halve_hit")
	if damage > 0 and state.fight.get("reduce", 0) > 0:
		damage = maxi(0, damage - state.fight.reduce)
		state.fight.reduce = 0
	if damage > 0 and has_relic("rag_glove"):
		damage -= 1
		line("专家手套 · 伤害减免 1。")
	if damage > 0 and has_relic("wrath"):
		damage += 1
	if damage >= state.hp and state.fight.get("death_ward", false):
		state.fight.erase("death_ward")
		damage = maxi(0, state.hp - 1)
	state.hp = maxi(0, state.hp - damage)
	return damage


func hurt_enemy(enemy: Dictionary, amount: int, pierce: bool = false) -> int:
	if enemy.hp <= 0 or amount <= 0:
		return 0
	if enemy.get("core_exposed", false):
		amount = ceili(amount * 1.5)
	var ignore: int = enemy.get("ignore_block_hit", 0)
	enemy.erase("ignore_block_hit")
	var absorbed := 0 if pierce else mini(maxi(0, enemy.block - ignore), amount)
	enemy.block -= absorbed
	var damage := mini(enemy.hp, amount - absorbed)
	enemy.hp -= damage
	if enemy.hp > 0 and enemy.id == "abyss_core" and not state.fight.get("legacy", false) \
			and not enemy.get("core_exposed", false) and enemy.hp * 2 <= enemy.max_hp:
		enemy["core_exposed"] = true
		enemy["phase_turn"] = 0
		enemy["pressure"] = 0
		enemy["block"] = 0
		enemy["strength"] = int(enemy.get("strength", 0)) + 2
		line("深渊炉心核心暴露！受到伤害 +50%，炉压重置。")
		events.append({"kind": "core_exposed", "enemy": enemy.index, "hp": enemy.hp, "block": enemy.block})
	elif enemy.hp > 0 and boss_overloaded(enemy) and not enemy.has("phase_turn"):
		enemy["phase_turn"] = 0
		state.fight.erase("scorch_slot")
	if enemy.hp == 0:
		events.append({"kind": "fall", "enemy": enemy.index})
		line("%s倒下。" % ENEMIES[enemy.id].name)
		if enemy.id == "slime":
			var base_explosion := 8 if state.fight.get("legacy", false) else 6
			var explosion := player_hit(roundi(base_explosion * enemy.scale), {"kind": "blast", "enemy": enemy.index})
			line("火油史莱姆爆炸，你失去 %d 生命。" % explosion)
		if has_relic("dead_knuckle") and not state.fight.get("knuckle_used", false) and state.hp > 0:
			state.fight["knuckle_used"] = true
			draw_cards(state.fight, 1)
			line("亡者的指节 · 首次击杀抽 1 张。")
		if state.fight.target == enemy.index:
			state.fight.target = state.fight.enemies.find_custom(func(other: Dictionary) -> bool: return other.hp > 0)
	return damage


func player_hit(power: int, event: Dictionary, pierce: bool = false) -> int:
	var hp: int = state.hp
	var block: int = state.fight.block
	var damage := hurt_player(power, pierce)
	event.merge({"damage": hp - state.hp, "blocked": block - state.fight.block,
		"hp": state.hp, "block": state.fight.block})
	events.append(event)
	return damage


func enemy_hit(enemy: Dictionary, power: int, pierce: bool, event: Dictionary, direct_attack: bool = false) -> int:
	var block: int = enemy.block
	events.append(event)
	var damage := hurt_enemy(enemy, power, pierce)
	event.merge({"enemy": enemy.index, "damage": damage, "blocked": block - enemy.block,
		"hp": enemy.hp, "block": enemy.block})
	if damage <= 0 or state.hp <= 0:
		return damage
	if direct_attack and event.kind != "barbs" and enemy.id == "abyss_core" \
			and not state.fight.get("legacy", false) and enemy.get("pressure", 0) > 0:
		enemy["pressure"] = enemy.pressure - 1
	if direct_attack:
		trigger_chain(enemy, event.get("card", {}), str(event.get("id", "")))
	if event.kind == "barbs":
		if direct_attack:
			apply_equipment_poison(enemy)
	elif direct_attack and event.kind != "barbs" and enemy.hp > 0 and state.hp > 0:
		var barbs: int = state.fight.get("barbs", 0)
		if barbs > 0:
			# Only damage dealt by an automatically played card can trigger barbs.
			enemy_hit(enemy, barbs, false, {"kind": "barbs", "card": event.get("card", {}),
				"id": event.get("id", "")}, true)
	return damage


func finish() -> bool:
	if state.screen != "battle":
		return false
	var f: Dictionary = state.fight
	var defeated: bool = state.hp <= 0
	if not defeated and f.enemies.any(func(enemy: Dictionary) -> bool: return enemy.hp > 0):
		return false
	clear_self_melt()
	state.erase("battle_start_snapshot")
	f.erase("backpack")
	if defeated:
		state.screen = "lost"
		return true
	state.wins += 1
	var room := node_for(f.node)
	state.reward = reward_cards(room.type)
	state.relic_reward = []
	match room.type:
		"elite":
			state.reward_gold = randi_range(60, 90)
			state.material_reward = Materials.roll(Catalog.MATERIALS, 3, 2, 3)
			roll_reward_relics(["common","uncommon","rare"], state.upcoming.get("bounty", false))
			state.upcoming.erase("bounty")
		"boss":
			state.reward_gold = 150
			state.material_reward = Materials.roll(Catalog.MATERIALS, 4, 3, 3)
			roll_reward_relics(["uncommon","rare","legendary"])
		_:
			state.reward_gold = randi_range(35, 50)
			state.material_reward = Materials.roll(Catalog.MATERIALS, 2, 1, 2)
	if has_relic("salt_bag"):
		state.material_reward.append_array(Materials.roll(Catalog.MATERIALS, 1, 1, 1))
	state.reward_gold = gain_gold(state.reward_gold)
	state.screen = "reward"
	return true


func roll_reward_relics(tiers: Array, guarantee_rare: bool = false) -> void:
	var choices := roll_relics(3, tiers)
	if guarantee_rare and not choices.is_empty() and not choices.any(func(id: String) -> bool: return Relics.ITEMS[id].tier == "rare"):
		var rare := roll_relics(1, ["rare"])
		if not rare.is_empty():
			choices[0] = rare[0]
			choices.shuffle()
	state.relic_reward = choices


func reward_cards(room_type: String) -> Array:
	var elite := room_type == "elite"
	var count := (4 if elite else 3) + int(has_relic("artisan_ledger"))
	var weights := {"ordinary": 75, "rare": 25}
	var minimum_attacks := 1
	if elite:
		weights = {"rare": 80, "epic": 20}
		minimum_attacks = 2
	elif room_type == "boss":
		weights = {"rare": 50, "epic": 50}
		minimum_attacks = 0
	return random_cards(count, weights, minimum_attacks).map(func(card: Dictionary) -> Dictionary:
		return {"id": card.id, "upgraded": elite and Cards.supports_upgrade(card.id)})


func select_target(index: int) -> bool:
	if state.screen != "battle" or index < 0 or index >= state.fight.enemies.size():
		return false
	if state.fight.enemies[index].hp <= 0:
		return false
	state.fight.target = index
	return true


func play_choices(uid: int) -> Array:
	var f: Dictionary = state.fight
	var pos := card_position(f.hand, uid)
	if pos < 0:
		return []
	match Cards.data(f.hand[pos]).get("choice", ""):
		"copy": return f.hand.filter(func(card: Dictionary) -> bool:
			return card.uid != uid and copy_target_valid(card))
		"reclaim": return f.discard.duplicate()
	return []


func copy_target_valid(instance: Dictionary) -> bool:
	if instance.get("temporary", false):
		return false
	var card := Cards.data(instance)
	if card.get("choice", "") == "copy":
		return false
	for part: Dictionary in card.get("parts", []):
		if part.get("choice", "") == "copy":
			return false
	return true


func card_position(pile: Array, uid: int) -> int:
	return pile.find_custom(func(card: Dictionary) -> bool: return card.uid == uid)


func play(uid: int, target: int, chosen: int = -1) -> bool:
	if state.screen != "battle":
		return false
	var f: Dictionary = state.fight
	var index := card_position(f.hand, uid)
	if index < 0:
		return false
	var instance: Dictionary = f.hand[index]
	var card := Cards.data(instance)
	if not can_play(card):
		return false
	var options := play_choices(uid)
	var requires_choice: bool = card.get("choice", "") == "copy" or not options.is_empty()
	if (requires_choice or chosen != -1) and card_position(options, chosen) == -1:
		return false
	if not select_target(target):
		return false
	events.clear()
	var enemy: Dictionary = f.enemies[target]
	f.energy -= card.cost
	f.hand.remove_at(index)
	var is_product: bool = card.get("product", false)
	var product_refund := 0
	if is_product and card.cost > 0:
		product_refund = f.get("next_paid_product_energy", 0)
		f.erase("next_paid_product_energy")
	var attack_bonus := 0
	var attack_multiplier := 1
	if Cards.is_attack(card):
		attack_bonus = f.get("next_attack_bonus", 0)
		attack_multiplier = 2 if f.get("double_first_attack", false) else 1
		f.erase("next_attack_bonus")
		f.erase("double_first_attack")
	var echo: bool = f.get("echo_pending", false)
	f["echo_pending"] = false
	var relic_echo: bool = f.get("relic_echo_pending", false)
	f.erase("relic_echo_pending")
	if relic_echo:
		line("时间的坩埚 · 本场首张牌额外触发一次。")
	for repeat in 1 + int(echo) + int(relic_echo):
		for part: Dictionary in card.get("parts", [card]):
			if state.hp <= 0:
				break
			if enemy.hp <= 0 and f.target >= 0 and card.has("parts"):
				enemy = f.enemies[f.target]
			resolve_card(part, instance, enemy, chosen, attack_bonus, attack_multiplier)
	if not instance.has("result") and not instance.get("temporary", false) and not card.get("exhaust", false):
		f.discard.append(instance)
	line("打出 %s。" % card.name)
	if is_product and state.hp > 0:
		record_product_play(card.cost, product_refund)
	if not finish() and f.erase("rest_pending"):
		end_turn([], true)
	return true


func record_product_play(cost: int, refund: int) -> void:
	var f: Dictionary = state.fight
	f["products_played"] = f.get("products_played", 0) + 1
	f["turn_products_played"] = f.get("turn_products_played", 0) + 1
	if f.turn_products_played == Relics.DOUBLE_CRUCIBLE_PLAYS and has_relic("double_crucible"):
		f.block += 5
		events.append({"kind":"guard", "ward":{"gain":5, "hp":state.hp, "block":f.block}})
		line("双联坩埚 · 获得 5 格挡。")
	if cost > 0 and has_relic("whole_core") and not f.get("whole_core_used", false):
		f["whole_core_used"] = true
		f.energy += 1
		line("完整的炉心 · 返还 1 精力。")
	if refund > 0:
		f.energy += refund
		line("造物返还 %d 精力。" % refund)
	if f.products_played == Relics.HUNGRY_FORGE_PLAYS and has_relic("hungry_forge"):
		f.energy += 2
		line("贪食的炉口 · 获得 2 精力。")


func relic_progress(id: String) -> String:
	if state.get("screen") != "battle":
		return ""
	var f: Dictionary = state.fight
	match id:
		"goggles":
			return "本场已触发" if f.has("last_fusion_turn") else "本场首铸减费"
		"forge_warmth", "double_mold":
			return "本回合已触发" if f.get("last_fusion_turn", -1) == f.turn else "本回合可触发"
		"double_crucible":
			return "本回合 %d/%d" % [mini(f.get("turn_products_played", 0), Relics.DOUBLE_CRUCIBLE_PLAYS), Relics.DOUBLE_CRUCIBLE_PLAYS]
		"hungry_forge":
			return "本场 %d/%d" % [mini(f.get("products_played", 0), Relics.HUNGRY_FORGE_PLAYS), Relics.HUNGRY_FORGE_PLAYS]
		"whole_core":
			return "本回合已返还" if f.get("whole_core_used", false) else "本回合可返还"
		"time_crucible":
			return "本场首张牌将回响" if f.get("relic_echo_pending", false) else "本场已触发"
	return ""


func can_play(card: Dictionary) -> bool:
	return card.cost <= state.fight.energy and not (state.fight.get("no_attack", false) and Cards.is_attack(card))


func resolve_card(card: Dictionary, instance: Dictionary, enemy: Dictionary, chosen: int,
		attack_bonus: int, attack_multiplier: int) -> void:
	var f: Dictionary = state.fight
	var guard := Cards.block_gain(card)
	f.block += guard
	var ward := {"gain": guard, "hp": state.hp, "block": f.block}
	var affected: Array = f.enemies if card.get("area", false) else [enemy]
	var reduction := Cards.block_reduction_percent(card)
	if reduction > 0:
		if has_relic("sharp_nail"):
			reduction = mini(100, reduction + 10)
		for target: Dictionary in affected:
			if target.hp <= 0 or target.block <= 0:
				continue
			var removed := ceili(target.block * reduction / 100.0)
			target.block -= removed
			line("%s的格挡被削减 %d。" % [ENEMIES[target.id].name, removed])
			events.append({"kind": "status", "enemy": target.index, "hp": target.hp,
				"block": target.block, "label": "破甲 −%d" % removed})
	if Cards.is_attack(card):
		var power: int = card.get("damage", 0) + (card.get("fused_bonus", 0) if f.fused else 0) + attack_bonus
		for target: Dictionary in affected:
			resolve_hits(target, card, instance.get("id", ""), power, ward if target == enemy else {"gain": 0}, attack_multiplier)
		var overdraw_weak: bool = overdraw_status().weak_turns > 0
		for target: Dictionary in f.enemies:
			var splash: int = card.get("extra_area", 0) + (card.get("splash", 0) if target != enemy else 0)
			if splash and target.hp > 0 and state.hp > 0:
				var splash_event := {"kind": "splash", "card": card, "id": instance.get("id", "")}
				if dodge_attack(target, splash_event):
					continue
				splash = (splash + relic_strength()) * attack_multiplier
				if overdraw_weak:
					splash = floori(splash * .75)
				if target.get("vulnerable", 0):
					splash = floori(splash * 1.5)
				enemy_hit(target, player_damage(splash, target), false, splash_event, true)
		var chain_stacks: int = int(card.get("chain_status", 0))
		if chain_stacks > 0:
			for target: Dictionary in f.enemies:
				if target.hp > 0:
					target["chain_status"] = maxi(int(target.get("chain_status", 0)), chain_stacks)
					events.append({"kind": "status", "enemy": target.index, "hp": target.hp,
						"block": target.block, "label": "连锁 %d" % chain_stacks})
			line("连锁在敌人之间蔓延，所有敌人获得 %d 层连锁。" % chain_stacks)
	elif guard:
		events.append({"kind": "guard", "ward": ward, "id": instance.get("id", "")})
	for target: Dictionary in f.enemies:
		if target.hp <= 0:
			continue
		if target == enemy or card.get("area_status", false):
			apply_target_effects(target, card)
		target["paralyze"] = target.get("paralyze", 0) + card.get("all_paralyze", 0)
		target["poison"] = target.get("poison", 0) + card.get("area_poison", 0)
	var product_energy: int = card.get("next_paid_product_energy", 0) + card.get("fuse_discount", 0)
	if product_energy > 0:
		f["next_paid_product_energy"] = f.get("next_paid_product_energy", 0) + product_energy
	if card.get("next_fuse_discount", 0):
		f["pending_product_energy"] = f.get("pending_product_energy", 0) + card.next_fuse_discount
	if card.get("double_next_turn", false):
		f["pending_double_attack"] = true
	for key: String in ["counter", "retain_block", "retain_hand", "charge", "reduce",
		"attack_bonus", "next_attack_bonus", "hand_bonus", "delayed_blast", "next_draw_down", "evade", "hit_attack_down",
		"hit_weak", "hit_oil", "hit_poison", "hit_burn", "hit_shock"]:
		if card.get(key, 0):
			f[key] = f.get(key, 0) + card[key]
	for pair: Array in [["protect", "protected"], ["stasis", "stasis"], ["poison_ward", "poison_ward"]]:
		if card.get(pair[0], false):
			f[pair[1]] = true
	for key: String in ["no_attack", "no_draw", "halve_hit", "reflect", "invisible", "charge_on_hit", "charge_area"]:
		if card.get(key, false):
			f[key] = true
	if card.get("retain_half", false):
		f["retain_block"] = maxi(f.retain_block, ceili(f.block * .5))
	if card.get("death_ward", false) and not f.get("death_ward_granted", false):
		f["death_ward_granted"] = true
		f["death_ward"] = true
	if card.get("backpack", false):
		f["backpack"] = true
	if card.get("echo", false):
		f["echo_pending"] = true
	if card.get("barbs", 0):
		f["barbs"] = f.get("barbs", 0) + card.barbs
		line("倒刺叠加 · 本场自动用牌追加伤害提升至 %d。" % f.barbs)
	if card.get("overdraw_strength", 0):
		var strength_until: int = f.turn + card.overdraw_turns - 1
		var effects: Array = f.get_or_add("overdraw_effects", [])
		effects.append({"strength":card.overdraw_strength, "strength_until":strength_until,
			"weak_until":strength_until + card.overdraw_weak})
	if card.get("rest_energy", 0):
		f["rest_pending"] = true
		f["next_rest_energy"] = f.get("next_rest_energy", 0) + card.rest_energy
		f["next_rest_draw"] = f.get("next_rest_draw", 0) + card.rest_draw
	apply_card_choice(card.get("choice", ""), chosen)
	var draw_count: int = card.get("draw", 0)
	if card.get("first_draw_per_turn", false):
		if not f.has("draw_once"):
			f["draw_once"] = {}
		var source_uid: int = instance.get("origin_uid", instance.get("uid", -1))
		if f["draw_once"].has(source_uid):
			draw_count = 0
		else:
			f["draw_once"][source_uid] = true
	if f.get("no_draw", false):
		draw_count = 0
	draw_cards(f, draw_count)
	if card.get("self_loss", 0):
		var loss: int = mini(state.hp, card.self_loss)
		state.hp -= loss
		events.append({"kind": "blast", "damage": loss, "hp": state.hp, "block": f.block})


func apply_target_effects(enemy: Dictionary, card: Dictionary) -> void:
	for key: String in ["weak", "poison", "vulnerable", "paralyze", "attack_down", "block_lock", "miss", "oil"]:
		if card.get(key, 0):
			enemy[key] = int(enemy.get(key, 0)) + card[key]
	if card.get("delay", false):
		enemy["delay"] = true
	if card.get("poison_double", false):
		var stacks: int = enemy.get("poison", 0)
		enemy["poison"] = stacks * 2
		line("%s的中毒层数翻倍：%d → %d。" % [ENEMIES[enemy.id].name, stacks, enemy.poison])
		events.append({"kind": "status", "enemy": enemy.index, "hp": enemy.hp, "block": enemy.block,
			"label": "中毒 ×2", "buff": false})
	if not (card.get("oil_burn_double", false) and Cards.is_attack(card)):
		apply_card_burn(enemy, card)
	if card.get("foresee", false):
		var upcoming := enemy.duplicate()
		var action := intent(enemy)
		advance_enemy_clock(upcoming, boss_overloaded(upcoming))
		upcoming["strength"] = int(upcoming.get("strength", 0)) + int(action.get("strength", 0))
		if action.has("block_bonus"):
			upcoming["block_bonus"] = int(upcoming.get("block_bonus", 0)) + int(action.block_bonus)
		upcoming.erase("attack_down")
		if action.get("cleanse", false):
			upcoming["cleansed"] = true
			upcoming.weak = 0
		elif action.get("attack", 0) and upcoming.weak > 0:
			upcoming.weak -= 1
		line("%s下一步 · %s" % [ENEMIES[enemy.id].name, intent_text(upcoming)])
	if not Cards.is_attack(card):
		for key: String in ["delay", "burn", "poison", "paralyze", "weak"]:
			if card.get(key, 0):
				events.append({"kind": "status", "enemy": enemy.index, "hp": enemy.hp, "block": enemy.block,
					"label": {"delay": "延迟", "burn": "灼烧", "poison": "中毒", "paralyze": "麻痹", "weak": "虚弱"}[key]})
				break


func apply_card_burn(enemy: Dictionary, card: Dictionary) -> void:
	var burn: int = card.get("burn", 0)
	var immune: bool = ENEMIES[enemy.id].get("immune", false)
	if card.get("oil_burn_double", false) and burn > 0 and int(enemy.get("oil", 0)) > 0:
		burn *= 2
		enemy.erase("oil")
		line("%s身上的热油烧尽。" % ENEMIES[enemy.id].name if immune
			else "%s身上的热油被引燃，本次灼烧翻倍。" % ENEMIES[enemy.id].name)
	if card.get("board_oil", 0) and state.fight.board.any(func(slot: Dictionary) -> bool:
		return slot.card != null and slot.card.id == "oil"):
		burn += card.board_oil
	apply_enemy_burn(enemy, burn)


func apply_enemy_burn(enemy: Dictionary, stacks: int) -> void:
	if stacks > 0 and enemy.hp > 0 and not ENEMIES[enemy.id].get("immune", false):
		enemy.burn += stacks + int(has_relic("copper_flint"))


func apply_greasy_hit(enemy: Dictionary, damage: int) -> int:
	if enemy.burn > 0:
		return floori(damage * 1.5)
	enemy["oil"] = maxi(1, int(enemy.get("oil", 0)))
	return damage


func trigger_chain(source: Dictionary, card: Dictionary = {}, source_id: String = "") -> void:
	if int(source.get("chain_status", 0)) <= 0:
		return
	for target: Dictionary in state.fight.enemies:
		if state.hp <= 0:
			break
		if target.hp <= 0:
			continue
		var stacks: int = int(target.get("chain_status", 0))
		if stacks <= 0:
			continue
		var dealt := enemy_hit(target, stacks, false, {"kind": "chain", "card": card, "id": source_id})
		if dealt > 0:
			line("%s受到连锁伤害 %d。" % [ENEMIES[target.id].name, dealt])


func overdraw_status() -> Dictionary:
	var f: Dictionary = state.fight
	var status := {"strength":0, "strength_turns":0, "weak_turns":0}
	for effect: Dictionary in f.get("overdraw_effects", []):
		if f.turn <= effect.strength_until:
			status.strength += effect.strength
			var turns_left: int = effect.strength_until - f.turn + 1
			if status.strength_turns == 0 or turns_left < status.strength_turns:
				status.strength_turns = turns_left
		elif f.turn <= effect.weak_until:
			status.weak_turns = maxi(status.weak_turns, effect.weak_until - f.turn + 1)
	return status


func relic_strength() -> int:
	return int(state.fight.get("strength", 0)) + int(state.fight.get("envy_strength", 0))


func low_health(enemy: Dictionary, threshold_percent: int = 30) -> bool:
	return enemy.hp * 100 < enemy.max_hp * threshold_percent


func resolve_hits(enemy: Dictionary, card: Dictionary, id: String, power: int, ward: Dictionary, attack_multiplier: int) -> void:
	var target := enemy
	var bonus: int = target.get("poison", 0) * card.get("poison_blast", 0)
	if card.get("clear_poison", false) and not card.get("damage", 0) and bonus == 0:
		return
	for i in card.get("hits", 1):
		if i > 0 and card.get("chain", false):
			for other: Dictionary in state.fight.enemies:
				if other.hp > 0 and other != target:
					target = other
					break
		if target.hp <= 0 or state.hp <= 0:
			break
		attack_card(target, card, id, power + bonus, i, ward if i == 0 else {"gain": 0}, attack_multiplier)


func attack_card(enemy: Dictionary, card: Dictionary, id: String, power: int, strike_no: int,
		ward: Dictionary, attack_multiplier: int) -> void:
	var f: Dictionary = state.fight
	var poison_bonus: int = enemy.get("poison", 0) * card.get("poison_bonus", 0)
	if card.get("poison_bonus_cap", 0):
		poison_bonus = mini(poison_bonus, card.poison_bonus_cap)
	var damage: int = power + poison_bonus
	var overdraw := overdraw_status()
	if damage > 0:
		damage += f.get("ready_charge", 0) + overdraw.strength + relic_strength()
		f["ready_charge"] = 0
		if strike_no == 0:
			damage += f.get("attack_bonus", 0) + f.get("gear_power", 0)
			f.erase("attack_bonus")
			f.erase("gear_power")
	var elite_or_boss: bool = node_for(f.node).get("type", "") in ["elite", "boss"]
	if card.get("execute", false) and low_health(enemy):
		damage *= 2
	var execution: bool = card.get("execute_kill", false) and low_health(enemy, 15 if elite_or_boss else 30)
	damage *= attack_multiplier
	if f.weak > 0 or overdraw.weak_turns > 0:
		damage = floori(damage * .75)
		f.weak = maxi(0, f.weak - 1)
	if enemy.get("vulnerable", 0):
		damage = floori((damage + card.get("vulnerable_bonus", 0)) * 1.5)
	var swing := {"kind": "swing", "card": card, "id": id, "ward": ward, "hit_index": strike_no}
	if dodge_attack(enemy, swing):
		return
	if card.get("clear_poison", false):
		enemy["poison"] = 0
	var ignites: bool = card.get("fuel", false) and int(enemy.get("oil", 0)) > 0
	var oil_fire: bool = not card.get("oil_burn_double", false) and not ignites \
			and card.get("burn", 0) > 0 and int(enemy.get("oil", 0)) > 0
	if card.get("greasy", false):
		damage = apply_greasy_hit(enemy, damage)
	if oil_fire:
		damage = floori(damage * 1.5)
		enemy["oil"] = int(enemy.oil) - 1
		line("%s身上的热油被火焰引燃，本次伤害提升。" % ENEMIES[enemy.id].name)
	if ignites:
		damage = floori(damage * 1.5)
		enemy["oil"] = int(enemy.oil) - 1
	if (ignites or card.get("always_ignite", false)) and not ENEMIES[enemy.id].get("immune", false):
		var ignite := floori(damage * .5)
		if card.get("ignite_cap", 0):
			ignite = mini(ignite, card.ignite_cap)
		enemy["ignite"] = maxi(enemy.get("ignite", 0), ignite)
	var fatal := execution
	enemy["ignore_block_hit"] = card.get("ignore_block", 0)
	var dealt := enemy_hit(enemy, enemy.hp if fatal else player_damage(damage, enemy), fatal or card.get("pierce", false), swing, true)
	if enemy.hp <= 0 or state.hp <= 0:
		return
	if card.get("oil_burn_double", false):
		apply_card_burn(enemy, card)
	if card.get("poison_hit", false):
		var poison_add := ceili(dealt / 3.0)
		if card.get("poison_cap", 0):
			poison_add = mini(poison_add, card.poison_cap)
		enemy["poison"] = enemy.get("poison", 0) + poison_add
	apply_equipment_poison(enemy)
	if card.get("oiled", false) and not ignites:
		enemy["oil"] = maxi(1, int(enemy.get("oil", 0)))


func dodge_attack(enemy: Dictionary, event: Dictionary) -> bool:
	if enemy.get("dodge", 0) <= 0:
		return false
	enemy.dodge -= 1
	event["dodged"] = true
	enemy_hit(enemy, 0, false, event)
	line("%s闪过了攻击。" % ENEMIES[enemy.id].name)
	return true


func apply_equipment_poison(enemy: Dictionary) -> void:
	if enemy.hp <= 0:
		return
	for gear: Dictionary in state.equipment:
		if gear.kind == "poison":
			enemy["poison"] = enemy.get("poison", 0) + gear.value


func player_damage(amount: int, enemy: Dictionary) -> int:
	if state.fight.get("self_bonus", 0):
		amount = floori(amount * 1.3)
	if has_relic("pride") and low_health(enemy):
		amount = floori(amount * 1.5)
	return amount


func apply_card_choice(mode: String, uid: int) -> void:
	var f: Dictionary = state.fight
	if f.hand.size() >= hand_limit() or f.get("no_draw", false):
		return
	if mode == "copy":
		var index := card_position(f.hand, uid)
		if index >= 0:
			var source: Dictionary = f.hand[index]
			var copy: Dictionary = source.duplicate(true)
			copy["uid"] = next_uid()
			copy["temporary"] = true
			copy["origin_uid"] = source.get("origin_uid", source.uid)
			f.hand.append(copy)
	elif mode == "reclaim":
		var index := card_position(f.discard, uid)
		if index >= 0:
			f.hand.append(f.discard.pop_at(index))


func stage(uid: int, index: int) -> bool:
	var f: Dictionary = state.fight
	if not can_stage(index):
		return false
	var pos: int = f.hand.find_custom(func(card: Dictionary) -> bool:
		return card.uid == uid and not card.has("result") and not card.get("temporary", false))
	if pos == -1 or not Cards.has_recipe(f.hand[pos].get("id", "")):
		return false
	place_on_board(index, f.hand.pop_at(pos))
	return true


func stage_material(slot: int, index: int) -> bool:
	if not can_stage(index) or slot < 0 or slot >= state.material_slots.size():
		return false
	var id: String = state.material_slots[slot].material
	if not Cards.is_recipe_material(id) or not Materials.take(state.material_slots, slot, 1):
		return false
	place_on_board(index, {"id": id, "uid": next_uid()})
	return true


func can_stage(index: int) -> bool:
	if state.get("screen") != "battle" or index < 0 or index >= 9:
		return false
	var cell: Dictionary = state.fight.board[index]
	return not cell.slag and cell.card == null


func place_on_board(index: int, card: Dictionary) -> void:
	var f: Dictionary = state.fight
	f.board[index].card = card
	if f.base < 0:
		f.base = index


func refresh_base() -> void:
	var f: Dictionary = state.fight
	if f.base < 0 or f.board[f.base].card == null:
		f.base = f.board.find_custom(func(slot: Dictionary) -> bool: return slot.card != null)


func unstage(index: int) -> bool:
	if not can_unstage(index):
		return false
	var f: Dictionary = state.fight
	var card: Dictionary = f.board[index].card
	if Cards.data(card).kind == "material":
		gain_material(card.id, 1)
	else:
		f.hand.append(card)
	f.board[index].card = null
	refresh_base()
	return true


func can_unstage(index: int) -> bool:
	var f: Dictionary = state.fight
	if index < 0 or index >= f.board.size() or f.board[index].card == null:
		return false
	var card: Dictionary = f.board[index].card
	if Cards.data(card).kind == "material":
		return state.material_slots.any(func(slot: Dictionary) -> bool:
			return slot.count == 0 or (slot.material == card.id and slot.count < material_stack_limit()))
	return f.hand.size() < hand_limit()


func move_tile(from: int, to: int) -> bool:
	var f: Dictionary = state.fight
	if f.board[from].card == null or f.board[to].slag or f.board[to].card != null:
		return false
	f.board[to].card = f.board[from].card
	f.board[from].card = null
	if f.base == from:
		f.base = to
	return true


func fuse(option: Dictionary) -> bool:
	if option.is_empty() or not melt_blocker().is_empty():
		return false
	var f: Dictionary = state.fight
	var recipes := Cards.options(f.board, f.base)
	var pos := recipes.find_custom(func(other: Dictionary) -> bool: return other.indices == option.get("indices", []))
	if pos < 0:
		return false
	var recipe: Dictionary = recipes[pos]
	var preview := fusion_preview(recipe)
	if not preview.blocker.is_empty():
		return false
	events.clear()
	for index: int in recipe.indices:
		var ingredient: Dictionary = f.board[index].card
		if preview.discard_tiles.has(index):
			f.discard.append(ingredient)
		remove_from_board(index)
	events.append({"kind":"discard_forge", "tiles":preview.discard_tiles,
		"materials":preview.material_tiles, "discard_count":f.discard.size()})
	for drop: Dictionary in preview.refunds:
		gain_material(drop.id, drop.amount)
	var tongs: bool = not preview.refunds.is_empty()
	refresh_base()
	var first_this_turn: bool = f.get("last_fusion_turn", -1) != f.turn
	f["last_fusion_turn"] = f.turn
	if tongs:
		f["tongs_used"] = true
	var wager := 0.0
	if preview.wager:
		wager = Relics.WAGER_BONUS if randf() < Relics.WAGER_CHANCE else Relics.WAGER_PENALTY
	var result := fusion_product_stats(recipe, preview, wager)
	var product := {"uid": next_uid(), "result": result}
	var announcement: String = "熔铸 %s" % result.name
	if preview.wager:
		var wager_percent := roundi(wager * 100.0)
		product["wager_percent"] = wager_percent
		announcement += "（赌注 %s%d%%）" % ["+" if wager_percent > 0 else "−", absi(wager_percent)]
	f["last_fuse_uid"] = -1
	var cooldown: int = preview.cooldown
	if cooldown > 0:
		f.cooling.append({"card":product, "turns":cooldown})
		line("%s，冷却 %d 回合后入手。" % [announcement, cooldown])
	else:
		f.hand.append(product)
		f.last_fuse_uid = product.uid
		line("%s，已加入手牌。" % announcement)
	record_melt()
	record_recipe(result.recipe_id, result.name)
	if first_this_turn and has_relic("forge_warmth"):
		var previous_hand: int = f.hand.size()
		draw_cards(f, 1)
		if f.hand.size() > previous_hand:
			line("熔炉的余温 · 本回合首铸抽 1 张牌。")
	return true


func fusion_preview(option: Dictionary) -> Dictionary:
	var card: Dictionary = option.get("card", {})
	var preview := {"blocker":melt_blocker(), "cooldown":0, "refunds":[], "wager":false,
		"discard_tiles":[], "material_tiles":[], "mold":false, "cost":card.get("cost", 0)}
	if state.get("screen") != "battle":
		return preview
	var f: Dictionary = state.fight
	for index: int in option.get("indices", []):
		var ingredient: Dictionary = f.board[index].card
		if Cards.data(ingredient).kind == "material":
			preview.material_tiles.append(index)
		elif not ingredient.has("result") and not ingredient.get("temporary", false):
			preview.discard_tiles.append(index)
	if not card.is_empty():
		var last_fusion: int = f.get("last_fusion_turn", -1)
		preview.mold = has_relic("double_mold") and last_fusion != f.turn
		preview.cooldown = int(preview.mold)
		if has_relic("goggles") and last_fusion < 0:
			preview.cost = maxi(0, preview.cost - 1)
	if not Relics.main_values(card).is_empty():
		preview.wager = has_relic("artisan_bet")
		if first_fuse_tongs():
			for index: int in preview.material_tiles:
				preview.refunds.append({"id":f.board[index].card.id, "amount":1})
	if not preview.blocker.is_empty():
		return preview
	if preview.cooldown == 0 and f.hand.size() >= hand_limit():
		preview.blocker = "手牌已满，先打出或备料一张"
	elif not preview.refunds.is_empty() and not fits_materials(preview.refunds):
		preview.blocker = "材料格放不下退还的材料"
	return preview


func fusion_product_stats(option: Dictionary, preview: Dictionary, wager: float = 0.0) -> Dictionary:
	var result := Relics.product_stats(option.card, state.relics, not preview.refunds.is_empty(), preview.mold, wager)
	result.cost = preview.cost
	return result


func first_fuse_tongs() -> bool:
	return has_relic("hot_tongs") and not state.fight.get("tongs_used", false)


func record_melt() -> void:
	var f: Dictionary = state.fight
	f.fused = true
	state.fused += 1


func discard_material(index: int, all: bool = false) -> bool:
	if index < 0 or index >= state.material_slots.size():
		return false
	return Materials.take(state.material_slots, index, state.material_slots[index].count if all else 1)


func remove_from_board(index: int) -> void:
	state.fight.board[index].card = null


func disrupt(enemy: Dictionary, action: Dictionary) -> void:
	var board: Array = state.fight.board
	match action.disrupt:
		"scorch":
			var index: int = action.tile
			if index < 0 or board[index].card == null or Cards.data(board[index].card).kind != "material":
				return
			line("%s烧毁了熔台上的%s。" % [ENEMIES[enemy.id].name, Cards.data(board[index].card).name])
			remove_from_board(index)
		"steal", "crush":
			if action.tile < 0:
				return
			var slot: Dictionary = board[action.tile]
			line("%s%s了 %s。" % [ENEMIES[enemy.id].name, DISRUPT_NAMES[action.disrupt], Cards.data(slot.card).name])
			remove_from_board(action.tile)
			if action.disrupt == "crush":
				slot.slag = true
				line("该格熔台在本场战斗中无法继续存放材料。")
		"slag":
			for index: int in [4, 0, 8, 2, 6, 1, 7, 3, 5]:
				if board[index].card == null and not board[index].slag:
					board[index].slag = true
					line("炉心用炉渣堵住了一格熔台。")
					break
		"area":
			for index: int in action.tiles:
				remove_from_board(index)
				board[index].slag = false
			line("炉心粉碎了标记区域，清除了其中的牌和炉渣。")
	refresh_base()


func steal_supply(enemy: Dictionary) -> void:
	var available: Array = []
	for index in state.material_slots.size():
		if state.material_slots[index].count > 0:
			available.append(index)
	if available.is_empty():
		return
	var index: int = available.pick_random()
	var id: String = state.material_slots[index].material
	Materials.take(state.material_slots, index, 1)
	line("窃料贼偷走了%s ×1。" % Cards.BOOK[id].name)
	events.append({"kind":"disrupt","enemy":enemy.index,"disrupt":"steal"})


func end_turn(retained: Array = [], keep_events: bool = false) -> bool:
	if state.screen != "battle":
		return false
	if not keep_events:
		events.clear()
	var f: Dictionary = state.fight
	clear_self_melt()
	var keep_all: bool = f.get("backpack", false)
	var kept: Array = []
	var discarded: Array[int] = []
	var expired: Array[int] = []
	for card: Dictionary in f.hand:
		if card.get("temporary", false):
			expired.append(card.uid)
		elif keep_all or (kept.size() < f.get("retain_hand", 0) and retained.has(card.uid)):
			kept.append(card)
		elif not card.has("result"):
			f.discard.append(card)
			discarded.append(card.uid)
		else:
			expired.append(card.uid)
	f.hand = kept
	if not discarded.is_empty() or not expired.is_empty():
		events.append({"kind":"discard_hand", "cards":discarded, "expired":expired,
			"hand":kept.duplicate(), "discard_count":f.discard.size()})
	var burn: int = f.get("burn", 0)
	if burn > 0:
		f.burn -= 1
		var dealt := player_hit(burn, {"kind":"player_burn"})
		line("工匠受到 %d 灼烧伤害。" % dealt)
		if finish():
			return true
	for enemy: Dictionary in f.enemies:
		if enemy.hp <= 0:
			continue
		var ignite: int = enemy.get("ignite", 0)
		if ignite:
			var dealt := enemy_hit(enemy, ignite, false, {"kind": "burn"})
			enemy.ignite = maxi(0, ignite - 2)
			line("%s受到 %d 燃伤害。" % [ENEMIES[enemy.id].name, dealt])
	if finish():
		return true
	for enemy: Dictionary in f.enemies:
		var poison: int = enemy.get("poison", 0)
		if enemy.hp <= 0 or poison <= 0:
			continue
		var dealt := enemy_hit(enemy, poison, true, {"kind": "poison"})
		enemy.poison -= 1
		line("%s受到 %d 中毒伤害。" % [ENEMIES[enemy.id].name, dealt])
		if finish():
			return true
	for enemy: Dictionary in f.enemies:
		if enemy.hp <= 0:
			continue
		if not f.get("stasis", false):
			if enemy.get("delay", false):
				enemy.delay = false
			else:
				act_enemy(enemy)
		if state.hp > 0 and enemy.hp > 0:
			tick_enemy_after_action(enemy)
		if finish():
			return true
	# The next player turn begins with an empty slate.
	for slot: Dictionary in f.board:
		if slot.card == null:
			continue
		if Cards.data(slot.card).kind == "material":
			if gain_material(slot.card.id, 1) == 0:
				line("材料格已满，丢弃了 %s。" % Cards.BOOK[slot.card.id].name)
		else:
			f.discard.append(slot.card)
		slot.card = null
	f.base = -1
	start_turn()
	var delayed: int = f.get("delayed_blast", 0)
	if delayed:
		f.erase("delayed_blast")
		for enemy: Dictionary in f.enemies:
			if enemy.hp > 0 and state.hp > 0:
				enemy_hit(enemy, delayed, false, {"kind": "splash"})
		line("引线燃尽，全体受到 %d 伤害。" % delayed)
		finish()
	return true


func act_enemy(enemy: Dictionary) -> void:
	var f: Dictionary = state.fight
	var overloaded := boss_overloaded(enemy)
	var action := intent(enemy)
	enemy.block = 0
	if enemy.get("paralyze", 0):
		enemy.paralyze -= 1
		enemy.clock += 1
		enemy["turn_hp"] = enemy.hp
		line("%s被麻痹，跳过了行动。" % ENEMIES[enemy.id].name)
		return
	if action.get("rewind", false):
		var previous: int = int(enemy.get("turn_hp", enemy.hp))
		if previous > enemy.hp:
			enemy.hp = mini(enemy.max_hp, previous)
			line("%s拨回指针，生命回到上一回合的 %d。" % [ENEMIES[enemy.id].name, enemy.hp])
			events.append({"kind": "status", "enemy": enemy.index, "hp": enemy.hp,
				"block": enemy.block, "label": "回溯", "buff": true})
		else:
			line("%s拨回指针，但生命没有变化。" % ENEMIES[enemy.id].name)
	if action.get("cleanse", false):
		enemy["cleansed"] = true
		enemy.weak = 0
		enemy.burn = 0
		enemy.erase("block_lock")
		enemy.erase("poison")
		line("%s进行了净化。" % ENEMIES[enemy.id].name)
		events.append({"kind": "status", "enemy": enemy.index, "hp": enemy.hp, "block": enemy.block, "label": "净化", "buff": true})
	enemy.erase("attack_down")
	var miss: int = enemy.get("miss", 0)
	enemy.erase("miss")
	if action.get("attack", 0) > 0 and enemy.weak > 0:
		enemy.weak -= 1
	if action.has("disrupt"):
		if action.disrupt == "steal_supply":
			steal_supply(enemy)
		elif not f.get("protected", false):
			disrupt(enemy, action)
			events.append({"kind": "disrupt", "enemy": enemy.index, "disrupt": action.disrupt})
	var harm := 0
	for i in action.get("hits", 1):
		if not action.hit or enemy.hp <= 0 or state.hp <= 0:
			break
		var power: int = action.hit
		if f.get("invisible", false) or (miss > 0 and randi_range(1, 100) <= miss):
			power = 0
		elif f.get("evade", 0):
			f.evade -= 1
			power = 0
		var kind := "blast" if action.get("wide", false) else "strike"
		harm += player_hit(power, {"kind":kind, "enemy":enemy.index, "hit_index":i, "action": action.get("name", "")})
		if power > 0 and state.hp > 0:
			react_to_attack(enemy, power)
	if action.hit:
		line("%s发起攻击，你失去 %d 生命。" % [ENEMIES[enemy.id].name, harm])
	if enemy.hp > 0 and state.hp > 0:
		apply_enemy_support(enemy, action)
		if not f.get("invisible", false):
			apply_enemy_debuffs(action)
			var burn: int = action.get("burn", 0)
			if burn > 0:
				f["burn"] = f.get("burn", 0) + burn
				events.append({"kind":"burn_cast", "enemy":enemy.index, "amount":burn})
				line("%s给工匠施加 %d 层灼烧。" % [ENEMIES[enemy.id].name, burn])
	if enemy.id == "abyss_core" and not f.get("legacy", false):
		enemy["pressure"] = 0 if action.get("reset_pressure", false) else mini(3, int(enemy.get("pressure", 0)) + 1)
	enemy["turn_hp"] = enemy.hp
	advance_enemy_clock(enemy, overloaded)


func advance_enemy_clock(enemy: Dictionary, overloaded: bool) -> void:
	enemy.clock += 1
	if overloaded:
		enemy["phase_turn"] = enemy.get("phase_turn", 0) + 1


func apply_enemy_support(enemy: Dictionary, action: Dictionary) -> void:
	var effects: Array[String] = []
	var block: int = action.get("block", 0)
	if block and not enemy.get("block_lock", 0):
		enemy.block += block
		effects.append("格挡 +%d" % block)
	var healing := mini(action.get("heal", 0), enemy.max_hp - enemy.hp)
	if healing > 0:
		enemy.hp += healing
		effects.append("回复 %d" % healing)
	var strength: int = action.get("strength", 0)
	if strength > 0:
		enemy["strength"] = enemy.get("strength", 0) + strength
		effects.append("力量 +%d" % strength)
		if has_relic("envy"):
			var f: Dictionary = state.fight
			f["envy_strength"] = f.get("envy_strength", 0) + 1
			line("嫉妒 · 获得 1 点力量。")
	var block_bonus: int = action.get("block_bonus", 0)
	if block_bonus > 0:
		enemy["block_bonus"] = int(enemy.get("block_bonus", 0)) + block_bonus
		effects.append("本场防御 +%d" % block_bonus)
	var dodge: int = action.get("dodge", 0)
	if dodge > int(enemy.get("dodge", 0)):
		enemy["dodge"] = dodge
		effects.append("回避 %d" % dodge)
	if not effects.is_empty():
		var label := " · ".join(effects)
		line("%s · %s。" % [ENEMIES[enemy.id].name, label])
		events.append({"kind": "status", "enemy": enemy.index, "hp": enemy.hp, "block": enemy.block,
			"label": label, "buff": true, "pose": action.get("pose", "")})


func apply_enemy_debuffs(action: Dictionary) -> void:
	var f: Dictionary = state.fight
	f.weak += action.get("weak", 0)
	if action.get("frail", 0):
		f["frail_until"] = f.turn + FRAIL_ROUNDS
	if action.get("slow", 0):
		f["next_draw_down"] = f.get("next_draw_down", 0) + action.slow


func react_to_attack(enemy: Dictionary, power: int) -> void:
	var f: Dictionary = state.fight
	if f.get("poison_ward", false):
		enemy.weak += 1
	for effect: Array in [["hit_weak", "weak"], ["hit_attack_down", "attack_down"], ["hit_oil", "oil"], ["hit_poison", "poison"]]:
		var extra: int = f.get(effect[0], 0)
		if extra:
			enemy[effect[1]] = int(enemy.get(effect[1], 0)) + extra
	apply_enemy_burn(enemy, f.get("hit_burn", 0))
	var counter: int = f.counter + f.get("hit_shock", 0)
	if f.get("reflect", false):
		counter += power
		f.erase("reflect")
	if counter and enemy.hp > 0:
		enemy_hit(enemy, counter, false, {"kind": "counter"})
		line("反击命中%s。" % ENEMIES[enemy.id].name)
	if f.get("charge_on_hit", false):
		f["hit_charge"] = f.get("hit_charge", 0) + 1
		if f.hit_charge >= 3:
			f.hit_charge = 0
			for target: Dictionary in f.enemies if f.get("charge_area", false) else [enemy]:
				if target.hp > 0 and state.hp > 0:
					enemy_hit(target, 6, false, {"kind": "splash"})


func tick_enemy_after_action(enemy: Dictionary) -> void:
	var name: String = ENEMIES[enemy.id].name
	if enemy.hp > 0 and enemy.burn:
		var stacks: int = enemy.burn
		var burn := floori(stacks * .5) if state.fight.get("legacy", false) and enemy.id == "elite" else stacks
		if burn:
			line("%s受到 %d 灼烧伤害。" % [name, enemy_hit(enemy, burn, false, {"kind": "burn"})])
		enemy.burn -= 1
	enemy["vulnerable"] = maxi(0, enemy.get("vulnerable", 0) - 1)


func must_take_card_reward() -> bool:
	return has_relic("lust") and not state.reward.is_empty()


func reward(index: int) -> bool:
	if state.screen != "reward":
		return false
	if index == -1:
		if must_take_card_reward():
			return false
	elif index < 0 or index >= state.reward.size() or not gain_card(state.reward[index]):
		return false
	state.reward = []
	if not state.relic_reward.is_empty():
		state.screen = "relic_reward"
	else:
		receive_material_reward()
		state.screen = "material_reward"
	return true


func take_relic_reward(index: int = -1) -> bool:
	if state.screen != "relic_reward":
		return false
	if index != -1 and (index < 0 or index >= state.relic_reward.size() or not add_relic(state.relic_reward[index])):
		return false
	state.relic_reward = []
	receive_material_reward()
	state.screen = "material_reward"
	return true


func receive_material_reward() -> void:
	for drop: Dictionary in state.material_reward:
		if not drop.has("received"):
			drop["received"] = gain_material(drop.id, drop.amount)


func take_material_reward() -> void:
	if state.screen != "material_reward":
		return
	state.material_reward = []
	if state.floor == last_floor():
		if state.get("chapter", 1) < ChapterMap.CHAPTER_COUNT:
			start_chapter(state.chapter + 1)
		else:
			state.screen = "won"
	else:
		next_floor()


func rest(index: int = -1) -> bool:
	if state.screen != "rest":
		return false
	if index < 0:
		if has_relic("pride"):
			return false
		state.hp = mini(state.max_hp, state.hp + roundi(state.max_hp * .30))
	elif index < state.deck.size() and Cards.can_upgrade(state.deck[index]):
		state.deck[index]["upgraded"] = true
	else:
		return false
	next_floor()
	return true


func leave_camp() -> bool:
	if state.screen != "rest" or not has_relic("pride"):
		return false
	next_floor()
	return true


func remove_deck_card(index: int, sell: bool = false) -> bool:
	if state.screen != "rest" or state.deck.size() <= MIN_DECK or not valid_deck_index(index):
		return false
	if has_relic("gluttony") and not sell:
		return false
	state.deck.remove_at(index)
	if sell:
		gain_gold(20)
	next_floor()
	return true


func feast_at_camp(first: int, second: int) -> bool:
	if state.screen != "rest" or not has_relic("gluttony") or state.deck.size() < MIN_DECK + 2:
		return false
	if first == second or not valid_deck_index(first) or not valid_deck_index(second):
		return false
	state.deck.remove_at(maxi(first, second))
	state.deck.remove_at(mini(first, second))
	change_max_hp(6)
	next_floor()
	return true


func melt_blocker() -> String:
	if state.get("screen") != "battle":
		return "战斗中可熔铸"
	if state.self_melt_used:
		return "本章熔炉已封闭"
	return ""


func equipment_card_index(uid: int) -> int:
	var hand: Array = state.fight.hand
	var index := card_position(hand, uid)
	if index < 0 or hand[index].get("temporary", false) or hand[index].get("borrowed", false) or hand[index].has("result"):
		return -1
	var instance: Dictionary = hand[index]
	return state.deck.find_custom(func(card: Dictionary) -> bool:
		if instance.has("duid"):
			return card.get("duid", -1) == instance.duid
		return card.id == instance.id and card.get("upgraded", false) == instance.get("upgraded", false))


func melt_equipment(uid: int) -> bool:
	if not melt_blocker().is_empty() or state.equipment.size() >= 3 or state.deck.size() <= MIN_DECK:
		return false
	if state.melt_equipment_blocked or state.fight.energy < equipment_cost():
		return false
	var deck_index := equipment_card_index(uid)
	if deck_index < 0:
		return false
	events.clear()
	var instance: Dictionary = state.deck.pop_at(deck_index)
	var card := Cards.data(instance)
	var kind: String = card.kind
	if kind == "ability":
		kind = "skill"
	var name: String = {"attack": "铁拳套", "defense": "铁护腕", "skill": "刻印护符"}[kind]
	var power: int = card.get(Cards.primary(card.kind), card.get("draw", 2))
	if kind == "defense":
		power = Cards.block_gain(card)
	if instance.id == "venom":
		kind = "poison"
		name = "毒囊"
		power = card.poison
	state.equipment.append({"name": name, "kind": kind, "value": floori(power * .6), "source": instance})
	state.fight.hand.remove_at(card_position(state.fight.hand, uid))
	state.fight.energy -= equipment_cost()
	line("熔装 · %s成为永久装备%s。" % [card.name, name])
	record_melt()
	return true


func equipment_cost() -> int:
	return 2


func melt_blood() -> bool:
	if not melt_blocker().is_empty() or state.fight.get("blood_melt_used", false) or state.hp <= 20:
		return false
	events.clear()
	var f: Dictionary = state.fight
	state.hp -= 10
	f["blood_melt_used"] = true
	for index in f.board.size():
		if f.board[index].card != null:
			unstage(index)
	draw_cards(f, 2)
	line("熔血 · 失去 10 生命，重摆台面并抽 2 张。")
	record_melt()
	return true


func melt_self() -> bool:
	if not melt_blocker().is_empty() or state.hp >= 20 or state.fight.get("self_used", false):
		return false
	events.clear()
	var bonus := roundi(state.max_hp * .30)
	state.max_hp += bonus
	state.hp += bonus
	state.fight["self_bonus"] = bonus
	state.fight["self_used"] = true
	state.fight.energy += 2
	state.self_melt_used = not has_relic("self_melt_seal")
	draw_cards(state.fight, 3)
	line("熔我 · 炉火入体。" if has_relic("self_melt_seal") else "熔我 · 炉火入体，本章剩余的熔铸已封闭。")
	record_melt()
	return true


func clear_self_melt() -> void:
	var bonus: int = state.fight.get("self_bonus", 0)
	if bonus:
		state.max_hp -= bonus
		if state.hp > 0:
			state.hp = maxi(1, state.hp - bonus)
		state.fight.erase("self_bonus")


func potion_blocker(index: int) -> String:
	if state.screen != "battle":
		return "战斗中可用"
	if state.fight.get("potion_used", false):
		return "本场已用过药水"
	if index < 0 or index >= state.potions.size():
		return "没有这瓶药水"
	var id: String = state.potions[index]
	if id == "kindling" and not state.fight.board.any(func(slot: Dictionary) -> bool:
			return slot.card != null and Cards.data(slot.card).kind == "material"):
		return "台面没有材料"
	if id == "still_water" and (state.fight.hand.size() >= hand_limit() or state.fight.get("no_draw", false)
			or (state.fight.draw.is_empty() and state.fight.discard.is_empty())):
		return "现在无法抽牌"
	return ""


func use_potion(index: int, target: int) -> bool:
	if not potion_blocker(index).is_empty():
		return false
	var f: Dictionary = state.fight
	var id: String = state.potions[index]
	if id == "acid" and not select_target(target):
		return false
	events.clear()
	state.potions.remove_at(index)
	f["potion_used"] = true
	match id:
		"acid": enemy_hit(f.enemies[target], 15, false, {"kind":"splash"})
		"iron_skin":
			f.block += 20
			events.append({"kind":"guard","ward":{"gain":20,"hp":state.hp,"block":f.block}})
		"kindling":
			for cell: Dictionary in f.board:
				if cell.card != null and Cards.data(cell.card).kind == "material":
					cell.card["material_value_bonus"] = cell.card.get("material_value_bonus", 0) + 2
		"still_water": draw_cards(f, 3)
	line("使用%s。" % POTIONS[id][0])
	finish()
	return true
