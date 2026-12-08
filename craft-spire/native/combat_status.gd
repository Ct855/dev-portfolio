extends RefCounted

const ATLAS = preload("res://native/illustrations/combat_icons.png")
const ICON_SIZE := 48
const ICON_COLUMNS := 8
const DEFINITIONS := {
	"block": ["格挡", "点", "抵消可格挡的伤害。下个自身回合会结算保留的格挡。", "81bcdf"],
	"strength": ["力量", "点", "每点力量提高每段攻击伤害 1 点。", "eac785"],
	"overdraw_strength": ["透支 · 力量", "点", "透支暂时提高力量，力量结束后进入透支虚弱。", "f4cf81"],
	"weak": ["虚弱", "层", "工匠每段攻击只造成 75% 伤害，并消耗 1 层。", "cd9ccf"],
	"overdraw_weak": ["透支 · 虚弱", "回合", "持续期间每段攻击只造成 75% 伤害。", "cb9ac9"],
	"frail": ["破绽", "回合", "受到的敌方攻击伤害提高 25%。", "e5ad96"],
	"burn": ["灼烧", "层", "在工匠回合结束时按层数结算伤害，然后减少 1 层。", "f38b55"],
	"ignite": ["燃", "层", "在敌人行动前按层数结算燃伤，随后减少 2 层。", "ffc272"],
	"poison": ["中毒", "层", "敌方行动前受到等同层数的伤害，伤害穿过格挡，随后减少 1 层。", "94d28a"],
	"oil": ["挂油", "层", "与火焰招式联动。伤害提升或灼烧翻倍由打出的招式决定。", "e9b563"],
	"vulnerable": ["易伤", "层", "受到的攻击伤害提高 50%。在自己的行动阶段后减少 1 层。", "ef9a7f"],
	"paralyze": ["麻痹", "层", "轮到该敌人正常行动时跳过这次行动、推进招式循环，并消耗 1 层。", "d5b4ed"],
	"delay": ["行动延迟", "", "本次敌方行动被跳过。招式循环停在当前一步。", "e3b980"],
	"dodge": ["回避", "次", "闪过来袭的一次攻击，每次闪避消耗一次回避。", "8fcfc5"],
	"block_lock": ["封锁格挡", "回合", "持续期间该敌人无法依靠招式获得格挡。", "e7967d"],
	"attack_down": ["攻击降低", "点", "下一次行动的每段攻击伤害降低相应数值。", "d8a2b3"],
	"miss": ["失准", "%", "下一次行动时，每段攻击按这个概率打空。", "d1a6df"],
	"chain_status": ["连锁", "层", "被直接攻击并受伤时，所有处于连锁的敌人按各自层数再受一次伤害。工匠新回合开始时减少 1 层。", "9bd8eb"],
	"pressure": ["炉压", "", "深渊炉心行动后通常增加 1 点炉压，达到 3 点会准备超压喷发。受到直接攻击的生命伤害会泄压 1 点。", "ecb879"],
	"core_exposed": ["核心暴露", "", "深渊炉心进入第二阶段，受到的伤害提高 50%。", "ffab83"],
	"boss_overload": ["炉心过载", "", "炉心守卫进入过载阶段，切换当前的招式循环。", "ffbb74"],
	"fire_immune": ["灼烧免疫", "", "该敌人能抵抗施加给它的灼烧和燃。", "edaa7c"],
	"overseer_aura": ["监工助阵", "点", "铁面监工存活时，其他敌人的每段攻击获得 2 点伤害加成。", "e2bf81"],
	"molten_guard": ["熔铁护甲", "点", "工匠回合开始时，熔铁守卫获得 4 点格挡。", "8fbdd3"],
	"slime_explosion": ["濒死爆炸", "点", "火油史莱姆倒下时爆炸，对工匠造成伤害。", "f3a669"],
	"rewind_memory": ["回溯记忆", "生命", "回溯会在当前生命低于记忆值时恢复生命。每次行动后会更新记忆值。", "bdb6ec"],
	"stasis": ["时间停滞", "", "本回合所有敌人的行动暂停。", "a8b3ed"],
	"invisible": ["隐形", "", "本回合敌人的攻击和附带减益会打空。", "adc6cf"],
	"evade": ["闪避", "次", "闪过接下来的来袭攻击，每次消耗一次。", "8fd3c6"],
	"counter": ["反击", "点", "本回合每次遭到攻击时，反击来袭者。", "dfae82"],
	"retain_block": ["保留格挡", "点", "下回合可留下这些格挡，最高为回合结束时实际剩余的格挡。", "8ccee2"],
	"retain_hand": ["保留手牌", "张", "回合结束时可选择保留的手牌数量。", "bccde3"],
	"backpack": ["背包", "", "本场战斗每次回合结束时保留手牌。", "e4bd8e"],
	"reduce": ["伤害减免", "点", "下次实际受到伤害时减免这些伤害，然后消耗此效果。", "82bbc0"],
	"halve_hit": ["伤害减半", "", "下次实际受到的伤害减半，并消耗此效果。", "9bcab1"],
	"reflect": ["反弹", "", "本回合将首次来袭攻击的伤害反弹给攻击者。", "a5cddc"],
	"death_ward": ["免死", "", "本场下一次致命伤害会使工匠保留 1 点生命。", "e6b086"],
	"barbs": ["倒刺", "点", "打出卡牌使敌人受到伤害时，对同一目标追加伤害，可触发连锁。", "c7d187"],
	"next_attack_bonus": ["下张攻击强化", "点", "下次打出的攻击牌每段伤害提高。", "f1ba78"],
	"attack_bonus": ["本回合下一击强化", "点", "本回合下一次攻击的首段获得额外伤害。", "edca77"],
	"gear_power": ["铁拳套", "点", "本回合首次攻击的首段获得装备提供的额外伤害。", "ccbeb2"],
	"charge": ["下回合蓄力", "点", "下回合第一击获得这些额外伤害。", "ecbd80"],
	"ready_charge": ["蓄力待发", "点", "下一次攻击的第一段获得额外伤害。", "f0b777"],
	"double_first_attack": ["攻击翻倍", "", "本回合首张攻击牌的伤害翻倍。", "ecc380"],
	"pending_double_attack": ["下回合攻击翻倍", "", "下回合第一张攻击牌的伤害翻倍。", "d5b5dc"],
	"no_attack": ["攻击封锁", "", "本回合无法打出攻击牌。", "d68e8b"],
	"no_draw": ["抽牌封锁", "", "本回合无法抽牌或换牌。", "d38f91"],
	"hand_bonus": ["手牌上限", "张", "本场战斗的手牌上限提高。", "b6c9e1"],
	"next_draw_down": ["下回合少抽", "张", "下回合开始时少抽这些牌。", "dca7be"],
	"protected": ["熔台防护", "", "本回合抵挡针对熔合台的干扰。", "a0cbbd"],
	"poison_ward": ["虚弱护甲", "", "本回合受到攻击时，让攻击者获得 1 层虚弱。", "b9d398"],
	"hit_oil": ["受击挂油", "层", "本回合受到攻击时，给攻击者施加对应层数的油。", "e0b776"],
	"hit_weak": ["受击虚弱", "层", "本回合受到攻击时，给攻击者施加对应层数的虚弱。", "c7a4cd"],
	"hit_attack_down": ["受击压制", "点", "本回合受到攻击时，削减攻击者下一次行动的攻击。", "dda5a5"],
	"hit_poison": ["受击施毒", "层", "本回合受到攻击时，给攻击者施加对应层数的中毒。", "9ccf92"],
	"hit_burn": ["受击灼烧", "层", "本回合受到攻击时，给攻击者施加对应层数的灼烧。", "ef9d72"],
	"hit_shock": ["受击放电", "点", "本回合受到攻击时，对攻击者造成额外电击反伤。", "a9d7ec"],
	"charge_on_hit": ["受击蓄电", "", "本回合每遭到 3 次攻击，释放一次 6 点伤害的电击。", "accde7"],
	"delayed_blast": ["引线待爆", "点", "下个工匠回合开始后爆炸，对所有存活敌人造成伤害。", "ef9b68"],
	"echo_pending": ["回响", "", "下一张牌会额外触发一次。", "c9b4e0"],
	"relic_echo_pending": ["时间的坩埚", "", "本场战斗打出的第一张牌会额外触发一次。", "cab7eb"],
	"next_paid_product_energy": ["造物返还", "点", "本回合打出下一张付费造物后返还这些精力。", "a9d3a8"],
	"pending_product_energy": ["下回合造物返还", "点", "下回合打出首张付费造物后返还这些精力。", "b9cddc"],
	"rest_bonus": ["休息补给", "", "下回合开始时额外获得精力与抽牌。", "c4c4df"],
	"self_bonus": ["熔我", "生命", "暂时提高生命上限和攻击伤害。效果持续至回合结束，期间敌人意图隐藏。", "f0a474"],
	"fused": ["已熔铸", "", "本回合已成功熔铸，带有熔铸联动的牌可以触发对应效果。", "cfae79"],
	"cooling": ["造物冷却", "张", "对应造物在冷却结束后加入手牌。", "a4cae5"],
	"poison_gear": ["毒囊", "层", "攻击命中后，装备会对目标施加额外中毒。", "93c4a0"],
	"wrath_harm": ["暴怒 · 易受伤", "点", "每次实际受到的伤害额外增加 1 点。", "e89984"],
	"pride_power": ["傲慢", "", "目标生命低于 30% 时，每段攻击伤害提高 50%。", "cbb0e5"],
	"intent_attack": ["攻击", "", "", "efae84"],
	"intent_wide": ["范围攻击", "", "", "f2a379"],
	"intent_defense": ["防御", "", "", "8dc3df"],
	"intent_buff": ["强化", "", "", "f1ca8a"],
	"intent_debuff": ["减益", "", "", "dcb6db"],
	"intent_heal": ["恢复", "", "", "9fd1ad"],
	"intent_rewind": ["回溯", "", "", "cec1ed"],
	"intent_disrupt": ["干扰", "", "", "e7ac82"],
	"intent_pause": ["暂停", "", "", "b6c6ec"],
	"intent_hidden": ["意图隐藏", "", "", "b3b7ca"],
	"intent_wait": ["待机", "", "", "bfaa95"],
	"block_bonus": ["防御强化", "点", "本场战斗中，每次防御额外获得这些格挡。", "8dc3df"],
}

static var icons := {}


static func icon(id: String) -> AtlasTexture:
	if not icons.has(id):
		var source := "intent_defense" if id == "block_bonus" else id
		var index := DEFINITIONS.keys().find(source)
		assert(index >= 0, "Missing combat icon: " + id)
		var entry := AtlasTexture.new()
		entry.atlas = ATLAS
		@warning_ignore("integer_division")
		entry.region = Rect2((index % ICON_COLUMNS) * ICON_SIZE, (index / ICON_COLUMNS) * ICON_SIZE, ICON_SIZE, ICON_SIZE)
		entry.filter_clip = true
		icons[id] = entry
	return icons[id]


static func entry(id: String, value: String = "", detail: String = "") -> Dictionary:
	var definition: Array = DEFINITIONS[id]
	return {"id":id, "title":definition[0], "value":value, "tint":Color(definition[3]),
		"subtitle":value + (" " + definition[1] if not value.is_empty() and not definition[1].is_empty() else ""),
		"lines": [definition[2] if detail.is_empty() else detail]}


static func append_fields(entries: Array[Dictionary], source: Dictionary, keys: Array, details: Dictionary = {}) -> void:
	for id: String in keys:
		var value: Variant = source.get(id, 0)
		if value:
			entries.append(entry(id, "" if value is bool else str(value), details.get(id, "")))


static func player(run) -> Array[Dictionary]:
	var fight: Dictionary = run.state.fight
	var statuses: Array[Dictionary] = []
	append_fields(statuses, fight, ["block"])
	if run.relic_strength() > 0:
		statuses.append(entry("strength", str(run.relic_strength())))
	var overdraw: Dictionary = run.overdraw_status()
	if overdraw.strength > 0:
		statuses.append(entry("overdraw_strength", str(overdraw.strength),
			"当前提升 %d 点力量。最早一项透支力量剩余 %d 回合，结束后进入透支虚弱。" % [overdraw.strength, overdraw.strength_turns]))
	if overdraw.weak_turns > 0:
		statuses.append(entry("overdraw_weak", str(overdraw.weak_turns)))
	append_fields(statuses, fight, ["burn", "weak"])
	if run.frail_turns() > 0:
		statuses.append(entry("frail", str(run.frail_turns())))
	append_fields(statuses, fight, ["barbs", "counter", "evade", "reflect", "death_ward", "reduce", "halve_hit",
		"retain_block", "retain_hand", "backpack", "no_attack", "no_draw", "hand_bonus", "next_draw_down",
		"next_attack_bonus", "attack_bonus", "gear_power", "charge", "ready_charge", "double_first_attack",
		"pending_double_attack", "echo_pending", "relic_echo_pending", "protected", "stasis", "invisible", "poison_ward",
		"hit_oil", "hit_weak", "hit_attack_down", "hit_poison", "hit_burn", "hit_shock", "delayed_blast",
		"next_paid_product_energy", "pending_product_energy", "self_bonus", "fused"])
	if fight.get("charge_on_hit", false):
		var scope := "全体存活敌人" if fight.get("charge_area", false) else "攻击者"
		statuses.append(entry("charge_on_hit", "%d/3" % fight.get("hit_charge", 0),
			"本回合每遭到 3 次攻击，对%s造成 6 点电击伤害。" % scope))
	if fight.get("next_rest_energy", 0) or fight.get("next_rest_draw", 0):
		statuses.append(entry("rest_bonus", "", "下回合获得 %d 点精力，多抽 %d 张牌。" %
			[fight.get("next_rest_energy", 0), fight.get("next_rest_draw", 0)]))
	var cooling: Array = fight.get("cooling", [])
	if not cooling.is_empty():
		statuses.append(entry("cooling", str(cooling.size())))
	var poison_gear := 0
	for gear: Dictionary in run.state.equipment:
		if gear.kind == "poison":
			poison_gear += int(gear.value)
	if poison_gear > 0:
		statuses.append(entry("poison_gear", str(poison_gear)))
	if run.has_relic("wrath"):
		statuses.append(entry("wrath_harm", "1"))
	if run.has_relic("pride"):
		statuses.append(entry("pride_power"))
	return statuses


const ENEMY_DETAILS := {
	"block":"抵消可格挡的伤害。该敌人开始正常行动时会清空目前的格挡。",
	"burn":"轮到该敌人行动后，按当时的灼烧层数结算伤害，随后减少 1 层。",
	"weak":"进行攻击行动时，每段攻击只造成 75% 伤害，行动消耗 1 层。"
}


static func enemy(run, foe: Dictionary) -> Array[Dictionary]:
	var statuses: Array[Dictionary] = []
	append_fields(statuses, foe, ["block", "strength", "block_bonus", "poison", "burn", "ignite", "oil", "weak", "vulnerable",
		"chain_status", "paralyze", "delay", "dodge", "attack_down", "miss", "block_lock", "core_exposed"], ENEMY_DETAILS)
	var legacy: bool = run.state.fight.get("legacy", false)
	if foe.id == "abyss_core" and not legacy:
		statuses.append(entry("pressure", "%d/3" % foe.get("pressure", 0)))
	if foe.id == "boss" and run.boss_overloaded(foe):
		statuses.append(entry("boss_overload"))
	if run.ENEMIES[foe.id].get("immune", false):
		statuses.append(entry("fire_immune"))
	match foe.id:
		"overseer": statuses.append(entry("overseer_aura", "2"))
		"molten": statuses.append(entry("molten_guard", "4"))
		"slime": statuses.append(entry("slime_explosion", str(roundi((8 if legacy else 6) * foe.scale))))
		"rewind_clock": statuses.append(entry("rewind_memory", str(foe.get("turn_hp", foe.hp))))
	if run.state.fight.get("stasis", false):
		statuses.append(entry("stasis"))
	return statuses
