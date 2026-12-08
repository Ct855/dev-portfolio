extends RefCounted

const Cards = preload("res://native/cards.gd")
const LIMIT := 8
const WAGER_CHANCE := 0.8
const WAGER_BONUS := 0.3
const WAGER_PENALTY := -0.2
const TIERS := {"common": "普通", "uncommon": "罕见", "rare": "稀有", "legendary": "传说", "chapter": "章节"}
const MATERIAL_GROUP := ["old_weight", "slag_collection"]
const DOUBLE_CRUCIBLE_PLAYS := 2
const HUNGRY_FORGE_PLAYS := 3
const CHAPTER_ITEMS := {
	"greed": {"name":"贪婪", "tier":"chapter", "accent":Color("e4b96d"),
		"benefit":"立即获得 3 张随机普通牌。每回合多抽 2 张牌。",
		"tradeoff":"获得的金币减少 30%。"},
	"wrath": {"name":"暴怒", "tier":"chapter", "accent":Color("e89176"),
		"benefit":"每回合获得 1 点力量。",
		"tradeoff":"每次实际失去生命的伤害 +1。"},
	"lust": {"name":"色欲", "tier":"chapter", "accent":Color("dda2b9"),
		"benefit":"每回合初始精力 +1。获得牌时额外获得一张相同的升级牌。",
		"tradeoff":"有空位时必须领取一张战斗卡牌奖励。"},
	"sloth": {"name":"懒惰", "tier":"chapter", "accent":Color("a8b9df"),
		"benefit":"获得「休息」。3 费，获得 20 格挡并结束回合。下回合精力 +1，多抽 2 张。",
		"tradeoff":"淬炼后，下回合精力 +2，多抽 3 张。"},
	"gluttony": {"name":"暴食", "tier":"chapter", "accent":Color("dfad84"),
		"benefit":"篝火可献出牌组中两张牌，增加 6 点生命上限。",
		"tradeoff":"取代篝火的单张删牌。"},
	"envy": {"name":"嫉妒", "tier":"chapter", "accent":Color("a0cea7"),
		"benefit":"敌人获得力量时，你在本场战斗获得 1 点力量。",
		"tradeoff":"获得的金币增加 50%。"},
	"pride": {"name":"傲慢", "tier":"chapter", "accent":Color("cbb4e7"),
		"benefit":"每回合初始精力 +1。对生命低于 30% 的敌人，每段攻击伤害 +50%。",
		"tradeoff":"无法在篝火休息回血。"},
}
const ITEMS := {
	"smith_thumb": {"name":"铁匠的拇指","tier":"common","text":"每场开战随机一个已占用的材料格 +1 份。"},
	"old_weight": {"name":"旧秤砣","tier":"common","text":"材料格上限提高到 11 格。"},
	"goggles": {"name":"学徒的护目镜","tier":"common","text":"每场战斗首次熔铸的产物打出费用 −1，最低为 0。"},
	"bread": {"name":"半块面包","tier":"common","text":"每场战斗开始时回复 3 生命。"},
	"rag_glove": {"name":"专家手套","tier":"rare","text":"每次受到的伤害减少 1。"},
	"copper_flint": {"name":"铜制打火石","tier":"rare","text":"每次给敌人施加灼烧时，多施加 1 层。"},
	"sharp_nail": {"name":"磨尖的钉子","tier":"common","text":"你的破甲额外削减 10 个百分点的格挡，最高 100%。"},
	"salt_bag": {"name":"一小袋盐","tier":"common","text":"战胜后额外获得 1 份随机材料。"},
	"dead_knuckle": {"name":"亡者的指节","tier":"common","text":"每场战斗首次击杀敌人时抽 1 张牌。"},
	"whetstone_shard": {"name":"磨刀石碎片","tier":"common","text":"选牌组中的一张攻击牌，令其每段伤害永久 +2。"},
	"forge_warmth": {"name":"熔炉的余温","tier":"uncommon","text":"每回合首次在熔合台成功熔铸后，抽 1 张牌。"},
	"double_crucible": {"name":"双联坩埚","tier":"uncommon","text":"每回合打出第 2 张熔铸产物后，获得 5 格挡。"},
	"quench_trough": {"name":"淬火油槽","tier":"uncommon","text":"熔合产物的每段伤害及其他可修改主数值 +2。"},
	"artisan_ledger": {"name":"匠人的账簿","tier":"uncommon","text":"战斗的卡牌奖励增加一个候选。"},
	"anvil_heart": {"name":"铁砧的心脏","tier":"uncommon","text":"每回合开始时获得 3 格挡。"},
	"slag_collection": {"name":"熔渣的收藏","tier":"uncommon","text":"材料的单格叠加上限提高到 12 份。"},
	"hungry_forge": {"name":"贪食的炉口","tier":"rare","text":"每场战斗打出第 3 张熔铸产物后，获得 2 精力。"},
	"double_mold": {"name":"双刃的模具","tier":"rare","text":"每回合首次熔铸的产物主数值 +50%，冷却 1 回合后入手。"},
	"hot_tongs": {"name":"灼热的镊子","tier":"rare","text":"每场首次用材料熔合出有主数值的产物时退还材料，该次主数值 −3。"},
	"broken_core": {"name":"残缺的炉心","tier":"rare","text":"每回合初始精力 +1，基础抽牌数 −1。"},
	"artisan_bet": {"name":"匠人的赌注","tier":"rare","text":"熔合产物主数值有 80% 概率 +30%，20% 概率 −20%。"},
	"whole_core": {"name":"完整的炉心","tier":"legendary","text":"每回合首次打出付费熔铸产物后，返还 1 精力。"},
	"time_crucible": {"name":"时间的坩埚","tier":"legendary","text":"每场战斗打出的第一张牌额外触发一次。"},
	"self_melt_seal": {"name":"熔我之证","tier":"legendary","text":"生命上限永久 −15。每场可熔我一次，本章熔合权限继续可用。"},
}


static func item(id: String) -> Dictionary:
	return CHAPTER_ITEMS[id] if CHAPTER_ITEMS.has(id) else ITEMS[id]


static func description(data: Dictionary) -> String:
	if data.tier == "chapter":
		return "%s %s" % [data.benefit, data.tradeoff]
	return data.text


static func compatible(id: String, owned: Array) -> bool:
	if not ITEMS.has(id) or owned.has(id) or owned.size() >= LIMIT:
		return false
	return not MATERIAL_GROUP.has(id) or not owned.any(func(other: String) -> bool: return MATERIAL_GROUP.has(other))


static func candidates(owned: Array, tiers: Array, has_attack: bool) -> Array:
	return ITEMS.keys().filter(func(id: String) -> bool:
		return (id != "whetstone_shard" or has_attack) and tiers.has(ITEMS[id].tier) and compatible(id, owned))


static func main_values(card: Dictionary) -> Dictionary:
	var values := {}
	if card.get("damage", 0) > 0:
		values["damage"] = card.damage
	var block := Cards.block_gain(card)
	if block > 0:
		values["block"] = block
	if values.is_empty() and card.get("delayed_blast", 0) > 0:
		values["delayed_blast"] = card.delayed_blast
	return values


static func product_stats(card: Dictionary, owned: Array, tongs: bool, mold: bool, wager: float) -> Dictionary:
	var result := card.duplicate()
	var flat := (2 if owned.has("quench_trough") else 0) - (3 if tongs else 0)
	var percent := (150 if mold else 100) + roundi(wager * 100.0)
	var values := main_values(card)
	for key: String in values:
		var base: int = values[key]
		@warning_ignore("integer_division")
		var changed := clampi((base + flat) * percent / 100, 0, base * 180 / 100)
		if key == "block" and card.get("sturdy", false):
			if changed < 2:
				result.erase("sturdy")
			else:
				changed -= 2
		result[key] = changed
	return result
