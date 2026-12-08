extends RefCounted

const STARTER := ["bstrike", "bstrike", "bstrike", "bstrike", "bstrike", "bguard", "bguard", "bguard", "bguard", "slash"]
const BASICS := ["heavy", "breach", "wind", "wall", "roll", "counter", "overdraw"]
const WORKSHOP := ["slash", "thrust", "guard", "bash", "combo", "venom", "smoke", "thorn", "hold", "search", "kindle", "strip", "scheme", "reclaim", "core"]
const RARE := ["detonate", "lightning", "charge", "execute", "mirror", "copy", "protect", "disturb", "barbs"]
const EPIC := ["echo", "plague", "stasis"]
const MATERIALS := ["wood", "stone", "oil", "powder", "leather", "rope", "iron", "poison", "thunder"]

const BOOK := {
	"bstrike": {"name": "基础打击", "kind": "attack", "art": 0, "tags": ["锋"], "damage": 6},
	"bguard": {"name": "基础防御", "kind": "defense", "art": 2, "tags": ["硬"], "block": 6},
	"slash": {"name": "剑劈砍", "kind": "attack", "art": 0, "tags": ["锋"], "damage": 9},
	"thrust": {"name": "突刺", "kind": "attack", "art": 1, "tags": ["锋"], "damage": 4, "draw": 1, "cost": 0, "upgrade": {"damage": 5, "draw": 2}},
	"guard": {"name": "格挡", "kind": "defense", "art": 2, "tags": ["硬"], "block": 6},
	"bash": {"name": "盾击", "kind": "defense", "art": 3, "tags": ["硬"], "block": 5, "damage": 6, "upgrade": {"damage": 8, "block": 8}},
	"heavy": {"name": "重斩", "kind": "attack", "art": 8, "tags": ["锋", "硬"], "damage": 16, "cost": 2, "upgrade": {"damage": 22}},
	"breach": {"name": "破甲刺", "kind": "attack", "art": 9, "tags": ["锋"], "damage": 5, "vulnerable": 1, "armor_percent": 50, "upgrade": {"damage": 7, "vulnerable": 2, "armor_percent": 70}},
	"wind": {"name": "回风斩", "kind": "attack", "art": 10, "tags": ["锋"], "damage": 6, "area": true, "fused_bonus": 3, "upgrade": {"damage": 9, "area": false}},
	"wall": {"name": "铁壁", "kind": "defense", "art": 11, "tags": ["硬", "韧"], "block": 14, "cost": 2, "upgrade": {"block": 20}},
	"roll": {"name": "翻滚", "kind": "defense", "art": 12, "tags": ["韧"], "block": 3, "draw": 1, "cost": 0, "upgrade": {"block": 5}},
	"counter": {"name": "反击", "kind": "defense", "art": 13, "tags": ["硬", "锋"], "block": 6, "counter": 3, "upgrade": {"block": 9, "counter": 4}},
	"combo": {"name": "连击", "kind": "attack", "art": 10, "tags": ["锋"], "damage": 5, "hits": 2, "upgrade": {"damage": 7}},
	"venom": {"name": "淬毒刃", "kind": "attack", "art": 17, "tags": ["锋", "毒"], "damage": 4, "poison": 3, "upgrade": {"damage": 6, "poison": 4}},
	"smoke": {"name": "烟雾弹", "kind": "defense", "art": 7, "tags": ["缠", "油"], "block": 5, "weak": 1, "upgrade": {"block": 8, "weak": 2}},
	"thorn": {"name": "荆棘甲", "kind": "defense", "art": 13, "tags": ["硬", "锋"], "block": 7, "counter": 2, "upgrade": {"block": 9, "counter": 3}},
	"hold": {"name": "坚守", "kind": "defense", "art": 11, "tags": ["韧"], "block": 6, "retain_block": 3},
	"search": {"name": "翻找", "kind": "skill", "art": 12, "tags": ["巧"], "draw": 3},
	"kindle": {"name": "引燃", "kind": "skill", "art": 6, "tags": ["燃"], "burn": 3, "oil_burn_double": true},
	"strip": {"name": "拆解", "kind": "skill", "art": 9, "tags": ["锋"], "armor_percent": 100, "upgrade": {"cost": 0}},
	"detonate": {"name": "毒爆", "kind": "skill", "art": 7, "tags": ["毒"], "poison_double": true, "cost": 2,
		"exhaust": true, "upgrade": {"exhaust": false}},
	"lightning": {"name": "雷矛", "kind": "attack", "art": 1, "tags": ["雷", "锋"], "damage": 9, "splash": 3, "upgrade": {"damage": 12, "splash": 5}},
	"charge": {"name": "蓄势斩", "kind": "attack", "art": 8, "tags": ["锋"], "damage": 5, "next_attack_bonus": 3, "upgrade": {"damage": 8, "next_attack_bonus": 5}},
	"execute": {"name": "处决", "kind": "attack", "art": 8, "tags": ["锋"], "damage": 14, "cost": 2, "execute": true},
	"mirror": {"name": "护心镜", "kind": "defense", "art": 2, "tags": ["硬"], "block": 6, "reduce": 3},
	"scheme": {"name": "预谋", "kind": "skill", "art": 10, "tags": ["巧"], "double_next_turn": true, "draw": 1, "upgrade": {"draw": 2, "cost": 0}},
	"copy": {"name": "复制", "kind": "skill", "art": 15, "tags": ["巧"], "choice": "copy", "exhaust": true, "upgradable": false},
	"reclaim": {"name": "回收", "kind": "ability", "art": 16, "tags": ["巧"], "choice": "reclaim", "cost": 1},
	"protect": {"name": "护台", "kind": "skill", "art": 11, "tags": ["巧"], "protect": true, "cost": 0,
		"exhaust": true, "upgrade": {"exhaust": false}},
	"disturb": {"name": "扰乱", "kind": "skill", "art": 12, "tags": ["巧", "缠"], "delay": true, "cost": 3},
	"echo": {"name": "回响", "kind": "ability", "art": 10, "tags": ["巧"], "echo": true, "exhaust": true, "cost": 2, "upgradable": false},
	"plague": {"name": "万毒归心", "kind": "ability", "art": 17, "tags": ["毒"], "cost": 2, "poison_blast": 5, "exhaust": true},
	"core": {"name": "熔炉之心", "kind": "ability", "art": 17, "tags": ["巧"], "cost": 2, "next_paid_product_energy": 1, "draw": 2, "exhaust": true},
	"stasis": {"name": "时间停滞", "kind": "ability", "art": 12, "tags": ["巧"], "cost": 3, "stasis": true, "exhaust": true},
	"barbs": {"name": "倒刺", "kind": "ability", "art": 13, "tags": ["锋"], "cost": 2, "barbs": 3, "exhaust": true, "upgrade": {"cost": 1}},
	"overdraw": {"name": "透支", "kind": "ability", "art": 8, "tags": ["巧"], "cost": 2, "overdraw_strength": 3,
		"overdraw_turns": 2, "overdraw_weak": 3, "exhaust": true, "upgrade": {"cost": 1, "overdraw_weak": 2}},
	"lazy_rest": {"name": "休息", "kind": "defense", "tags": ["韧"], "cost": 3, "block": 20,
		"rest_energy": 1, "rest_draw": 2, "upgrade": {"rest_energy": 2, "rest_draw": 3}},
	"wood": {"name": "木", "kind": "material", "art": 4, "tags": ["韧"], "value": 2, "bias": "attack", "cost": 0},
	"stone": {"name": "石", "kind": "material", "art": 5, "tags": ["硬"], "value": 2, "bias": "defense", "cost": 0},
	"oil": {"name": "热油", "kind": "material", "art": 6, "tags": ["油", "燃"], "value": 3, "bias": "attack", "cost": 0},
	"powder": {"name": "火药", "kind": "material", "art": 7, "tags": ["燃", "爆"], "value": 4, "bias": "attack", "cost": 0},
	"leather": {"name": "皮革", "kind": "material", "art": 14, "tags": ["韧"], "value": 3, "bias": "defense", "cost": 0},
	"rope": {"name": "麻绳", "kind": "material", "art": 15, "tags": ["缠"], "value": 2, "bias": "attack", "cost": 0},
	"iron": {"name": "铁片", "kind": "material", "art": 16, "tags": ["锋"], "value": 4, "bias": "attack", "cost": 0},
	"poison": {"name": "毒药", "kind": "material", "art": 6, "tags": ["毒"], "value": 3, "bias": "attack", "cost": 0},
	"thunder": {"name": "雷石", "kind": "material", "art": 5, "tags": ["雷"], "value": 3, "bias": "attack", "cost": 0},
}

const RECIPES = preload("res://native/fusion_catalog.gd").RECIPES
