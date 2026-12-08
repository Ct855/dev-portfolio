extends RefCounted

const LEVELS := 15
const SHOP_LIMIT := 2
const MAP_VERSION := 2
const CHAPTER_COUNT := 2
const CHAPTER_NAMES := {1: "余烬工坊", 2: "灰烬深井"}
const CHAPTER_LABELS := {1: "第一章", 2: "第二章"}
const ROOM_WEIGHTS := {"rest": 3, "shop": 1, "elite": 3, "fight": 6, "event": 3}
const SPACED_TYPES := ["rest", "shop", "elite"]
const TYPES := {
	"fight": ["战斗", "战", "a78563"], "elite": ["精英", "精", "e5a46d"],
	"event": ["事件", "?", "aa9bd0"], "shop": ["商店", "商", "e4c572"],
	"rest": ["篝火", "火", "dd8a6a"], "chest": ["宝箱", "宝", "93c8ae"],
	"boss": ["首领", "王", "ed846c"],
}
const ENCOUNTERS := [
	{"name":"锻炉入口","text":"木桩卫兵","enemies":["sentry"],"arena":"gate"},
	{"name":"锈甲长廊","text":"锈甲卫","enemies":["rust"],"arena":"hall"},
	{"name":"废料通道","text":"窃料贼","enemies":["thief"],"arena":"tunnel"},
	{"name":"火油沉池","text":"火油史莱姆","enemies":["slime"],"arena":"pool"},
]
const GROUP_ENCOUNTERS := [
	{"name":"沉池伏击","text":"窃料贼与火油史莱姆","enemies":["thief","slime"],"arena":"pool","scale":.8},
	{"name":"熔泡巢","text":"火史莱姆与两只小史莱姆","enemies":["slime_pup_heavy","fire_slime","slime_pup_quick"],
		"arena":"pool"},
]
const ELITES := [
	{"name":"沉铸作坊","text":"铸甲匠","enemies":["elite"],"arena":"hall"},
	{"name":"重锤升降井","text":"双锤兵","enemies":["miner"],"arena":"shaft"},
	{"name":"回声锻厅","text":"奶蛙","enemies":["naiwa"],"arena":"hall"},
]
const ENCOUNTERS_2 := [
	{"name":"熔渣裂隙","text":"熔渣爬虫","enemies":["slag_crawler"],"arena":"abyss"},
	{"name":"灰烬回廊","text":"灰烬猎犬","enemies":["ash_hound"],"arena":"abyss"},
	{"name":"锈链深井","text":"蚀铁水蛭","enemies":["iron_leech"],"arena":"shaft"},
	{"name":"高压泵房","text":"炉压工","enemies":["pressure_worker"],"arena":"vent"},
]
const GROUP_ENCOUNTERS_2 := [
	{"name":"深井猎群","text":"两只灰烬猎犬","enemies":["ash_hound","ash_hound"],"arena":"abyss","scale":.9},
	{"name":"锈链巢穴","text":"蚀铁水蛭与熔渣爬虫","enemies":["iron_leech","slag_crawler"],"arena":"shaft","scale":.9},
]
const ELITES_2 := [
	{"name":"熔炉祭坛","text":"熔炉祭司","enemies":["forge_priest"],"arena":"core"},
	{"name":"深井锤廊","text":"深井监工","enemies":["pit_foreman"],"arena":"shaft"},
	{"name":"时序钟楼","text":"回溯钟表","enemies":["rewind_clock"],"arena":"core"},
]
const BOSS_ROOMS := {
	1: {"id":"core","name":"炉心王座","text":"炉心守卫","enemies":["boss"],"arena":"core"},
	2: {"id":"core","name":"深渊炉心","text":"深渊炉心","enemies":["abyss_core"],"arena":"abyss"},
}


static func weighted_kind(weights: Dictionary) -> String:
	var total := 0
	for weight: int in weights.values():
		total += weight
	var roll := randi_range(1, total)
	for id: String in weights:
		roll -= weights[id]
		if roll <= 0:
			return id
	return weights.keys()[0]


static func _pick(items: Array, rng: RandomNumberGenerator) -> Variant:
	return items[rng.randi_range(0, items.size() - 1)]


static func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held: Variant = items[i]
		items[i] = items[j]
		items[j] = held


static func roll_map(seed_value: int = -1, chapter: int = 1) -> Array:
	var rng := RandomNumberGenerator.new()
	if seed_value < 0:
		rng.randomize()
	else:
		rng.seed = seed_value + (chapter - 1) * 1000003
	for attempt in 64:
		var map := _build_map(route_layout(rng), rng, chapter)
		_link_map(map)
		if _valid_graph(map):
			return map
		# Keep retrying with the same seeded stream so a seed always has one result.
	return _fallback_map(rng, chapter)


static func _build_map(kinds_by_floor: Array, rng: RandomNumberGenerator, chapter: int = 1) -> Array:
	var map: Array = []
	for floor in LEVELS:
		var row: Array = []
		var kinds: Array = kinds_by_floor[floor]
		var final_camp := floor == LEVELS - 2
		var single_lane := rng.randi_range(0, 2) if final_camp else 1
		for index in kinds.size():
			var lane := single_lane if kinds.size() == 1 else index
			var node := make_node(floor, lane, kinds[index], rng, chapter)
			if final_camp:
				node["final_camp"] = true
			row.append(node)
		map.append(row)
	return map


static func route_layout(rng: RandomNumberGenerator) -> Array:
	var cycle: Array[String] = []
	for kind: String in ROOM_WEIGHTS:
		for copy in ROOM_WEIGHTS[kind]:
			cycle.append(kind)
	var pool: Array[String] = []
	var node_count := 3 * (LEVELS - 3) + 2
	while pool.size() < node_count:
		_shuffle(cycle, rng)
		pool.append_array(cycle.slice(0, node_count - pool.size()))
	# The entrance, an early fight branch, and the final camp count toward the mix.
	pool.erase("fight")
	pool.erase("fight")
	pool.erase("rest")
	var special := pool.filter(func(kind: String) -> bool: return kind in SPACED_TYPES)
	var normal := pool.filter(func(kind: String) -> bool: return kind not in SPACED_TYPES)

	var rows: Array = [["fight"]]
	for floor in range(1, LEVELS - 2):
		rows.append(["", "", ""])
	rows[1][1] = "fight"
	var single_slot_floors := range(2, LEVELS - 3)
	_shuffle(single_slot_floors, rng)
	var spare := 2 * (LEVELS - 4) - special.size()
	single_slot_floors.resize(rng.randi_range(0, mini(spare, single_slot_floors.size())))
	var slots: Array[Vector2i] = []
	for floor in range(1, LEVELS - 3):
		var lanes := [0, 2] if floor == 1 else [0, 1, 2]
		_shuffle(lanes, rng)
		var count := 1 if floor in single_slot_floors else 2
		for lane: int in lanes.slice(0, count):
			slots.append(Vector2i(floor, lane))
	var early_shops := slots.filter(func(slot: Vector2i) -> bool: return slot.x >= 2 and slot.x <= 5)
	var first_shop: Vector2i = _pick(early_shops, rng)
	rows[first_shop.x][first_shop.y] = "shop"
	slots.erase(first_shop)
	special.erase("shop")
	for kind: String in ["elite", "shop"]:
		for i in special.count(kind):
			var available := slots.filter(func(slot: Vector2i) -> bool: return not rows[slot.x].has(kind))
			var slot: Vector2i = _pick(available, rng)
			rows[slot.x][slot.y] = kind
			slots.erase(slot)
			special.erase(kind)
	_shuffle(slots, rng)
	for kind: String in special:
		var slot: Vector2i = slots.pop_back()
		rows[slot.x][slot.y] = kind
	var shops_placed := 0
	for floor in range(1, LEVELS - 2):
		for lane in 3:
			if rows[floor][lane] == "shop":
				shops_placed += 1
				if shops_placed > SHOP_LIMIT:
					rows[floor][lane] = "fight"

	_shuffle(normal, rng)
	for floor in range(1, LEVELS - 2):
		for lane in 3:
			if rows[floor][lane].is_empty():
				rows[floor][lane] = normal.pop_back()
	rows.append(["rest"])
	rows.append(["boss"])
	return rows


static func make_node(floor: int, lane: int, kind: String, rng: RandomNumberGenerator = null, chapter: int = 1) -> Dictionary:
	var node := {"id": "f%02d_%d" % [floor + 1, lane], "floor": floor, "lane": lane,
		"type": kind, "name": TYPES[kind][0], "text": "", "arena": "gate", "spaced_rooms": true}
	var chooser: Callable = _pick.bind(rng) if rng != null else func(items: Array) -> Variant: return items.pick_random()
	var encounters: Array = ENCOUNTERS_2 if chapter == 2 else ENCOUNTERS
	var groups: Array = GROUP_ENCOUNTERS_2 if chapter == 2 else GROUP_ENCOUNTERS
	var elites: Array = ELITES_2 if chapter == 2 else ELITES
	match kind:
		"fight":
			if floor == 0:
				node.merge(encounters[0], true)
				node.id = "gate"
			elif floor >= 5 and (rng.randf() if rng != null else randf()) < .22:
				node.merge(chooser.call(groups), true)
			else:
				node.merge(chooser.call(encounters), true)
		"elite":
			node.merge(chooser.call(elites), true)
		"boss":
			node.merge(BOSS_ROOMS.get(chapter, BOSS_ROOMS[1]), true)
		"event":
			node.name = "未知事件"
			node.text = "可能遇到事件、战斗或商店"
		"shop": node.name = "炉边商店"
		"rest": node.name = "余烬营地"
		"chest": node.name = "封存宝箱"
	return node


static func _fallback_map(rng: RandomNumberGenerator, chapter: int = 1) -> Array:
	var rows: Array = [["fight"], ["event", "fight", "event"], ["fight", "rest", "fight"],
		["event", "shop", "event"], ["fight", "elite", "fight"], ["event", "rest", "event"],
		["fight", "shop", "fight"], ["event", "elite", "event"], ["fight", "rest", "fight"],
		["event", "event", "event"], ["fight", "elite", "fight"], ["event", "rest", "event"],
		["fight", "event", "fight"], ["rest"], ["boss"]]
	for floor in range(1, LEVELS - 2):
		_shuffle(rows[floor], rng)
	var map := _build_map(rows, rng, chapter)
	_link_map(map)
	return map


static func _link_map(map: Array) -> void:
	for floor in range(map.size() - 1):
		for from: Dictionary in map[floor]:
			from.next_ids = []
			for next: Dictionary in map[floor + 1]:
				if connected(from, next):
					from.next_ids.append(next.id)
	for row: Array in map:
		for node: Dictionary in row:
			if node.type == "boss":
				node.next_ids = []


static func _valid_graph(map: Array) -> bool:
	var reached: Dictionary = {"gate": true}
	for floor in range(map.size() - 1):
		for node: Dictionary in map[floor]:
			if reached.has(node.id) and node.get("next_ids", []).is_empty():
				return false
		for node: Dictionary in map[floor]:
			if reached.has(node.id):
				for id: String in node.get("next_ids", []):
					reached[id] = true
	var boss_count := 0
	var shop_count := 0
	for row: Array in map:
		for node: Dictionary in row:
			if not reached.has(node.id):
				return false
			if node.type == "boss":
				boss_count += 1
			if node.type == "shop":
				shop_count += 1
			for id: String in node.get("next_ids", []):
				var next := find(map, id)
				if next.is_empty() or next.floor != node.floor + 1:
					return false
	return boss_count == 1 and shop_count == SHOP_LIMIT


static func find(map: Array, id: String) -> Dictionary:
	for row: Array in map:
		for node: Dictionary in row:
			if node.id == id:
				return node
	return {}


static func adjacent(from: Dictionary, next: Dictionary) -> bool:
	return next.floor == from.floor + 1 and connected(from, next)


static func connected(from: Dictionary, next: Dictionary) -> bool:
	# Shortcuts allow one lane change per floor crossed. Every path converges at the final camp.
	var distance: int = next.floor - from.floor
	if distance <= 0 or (not next.get("final_camp", false) and absi(next.lane - from.lane) > distance):
		return false
	return not from.get("spaced_rooms", false) or from.type not in SPACED_TYPES or next.type not in SPACED_TYPES
