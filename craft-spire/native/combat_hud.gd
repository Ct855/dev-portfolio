extends RefCounted

const UI = preload("res://native/interface.gd")
const Status = preload("res://native/combat_status.gd")
const TILE := Vector2(26, 25)
const GAP := 3
const VISIBLE_ROWS := 1
const STRIP_HEIGHT := VISIBLE_ROWS * (TILE.y + GAP) - GAP


class Glyph extends TextureRect:
	func _init(id: String, extent: int) -> void:
		texture = Status.icon(id)
		custom_minimum_size = Vector2(extent, extent)
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mouse_filter = Control.MOUSE_FILTER_IGNORE


class HintPanel extends PanelContainer:
	const BODY_WIDTH := 278.0

	func configure(data: Dictionary) -> void:
		var tint: Color = data.tint
		var surface := UI.box(Color("152023"), tint.darkened(.36), 8, 11)
		surface.shadow_color = Color("0a1014b8")
		surface.shadow_size = 5
		surface.shadow_offset = Vector2(0, 2)
		add_theme_stylebox_override("panel", surface)
		var column := UI.vbox(7)
		column.custom_minimum_size.x = BODY_WIDTH
		add_child(column)
		var header := UI.hbox(8)
		column.add_child(header)
		header.add_child(Glyph.new(data.id, 28))
		var headings := UI.vbox(2)
		headings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(headings)
		headings.add_child(UI.label(data.title, 16, UI.PAPER))
		if not data.subtitle.is_empty():
			headings.add_child(UI.label(data.subtitle, 12, tint))
		column.add_child(UI.rule(tint.darkened(.62)))
		for line: String in data.lines:
			var text := UI.label("", 13, Color("d9d1c1"))
			text.custom_minimum_size.x = BODY_WIDTH
			text.size.x = BODY_WIDTH
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.text = line
			column.add_child(text)
		UI.ignore_mouse(self)


class StatusIcon extends PanelContainer:
	var data: Dictionary

	func _make_custom_tooltip(_for_text: String) -> Object:
		var tip := HintPanel.new()
		tip.configure(data)
		return tip


class EnemyTarget extends "res://native/drag_button.gd":
	var forecast: Dictionary

	func _make_custom_tooltip(_for_text: String) -> Object:
		var tip := HintPanel.new()
		tip.configure(forecast)
		return tip


static func strip() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.custom_minimum_size.y = STRIP_HEIGHT
	var grid := GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	scroll.add_child(grid)
	return scroll


static func set_statuses(scroll: ScrollContainer, entries: Array[Dictionary]) -> void:
	var grid := scroll.get_child(0) as GridContainer
	UI.clear(grid)
	for data: Dictionary in entries:
		var tile := StatusIcon.new()
		tile.name = data.id
		tile.data = data
		tile.tooltip_text = data.title
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		tile.custom_minimum_size = TILE
		var tint: Color = data.tint
		var face := UI.box(Color("1a2428"), tint.darkened(.58), 4)
		tile.add_theme_stylebox_override("panel", face)
		var art := Glyph.new(data.id, 21)
		tile.add_child(art)
		if not data.value.is_empty():
			var numeral := UI.label(data.value, 9 if data.value.length() > 2 else 10, Color("fff0d5"))
			numeral.add_theme_color_override("font_outline_color", Color("11181d"))
			numeral.add_theme_constant_override("outline_size", 4)
			numeral.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			numeral.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			UI.fill(numeral, art)
			numeral.offset_right = -1
		tile.mouse_entered.connect(func() -> void:
			face.border_color = tint
			tile.queue_redraw())
		tile.mouse_exited.connect(func() -> void:
			face.border_color = tint.darkened(.58)
			tile.queue_redraw())
		grid.add_child(tile)
	scroll.scroll_vertical = 0
	scroll.visible = not entries.is_empty()


static func fit_strip(scroll: ScrollContainer, width: float) -> void:
	var grid := scroll.get_child(0) as GridContainer
	var count := grid.get_child_count()
	scroll.custom_minimum_size.y = STRIP_HEIGHT
	if count == 0:
		return
	var step := TILE.x + GAP
	var columns := maxi(1, floori((width + GAP) / step))
	if count > columns * VISIBLE_ROWS:
		var track := scroll.get_v_scroll_bar().get_combined_minimum_size().x
		columns = maxi(1, floori((width + GAP - track) / step))
	grid.columns = mini(count, columns)


static func intent_badge(forecast: Dictionary, aimed: bool) -> PanelContainer:
	var tint: Color = forecast.tint
	var frame := UI.panel(Color("191e22f8"), tint.darkened(.34 if aimed else .52), 6, 5)
	var row := UI.hbox(6)
	frame.add_child(row)
	row.add_child(Glyph.new(forecast.id, 22))
	var labels := UI.vbox(0)
	row.add_child(labels)
	labels.add_child(UI.label(forecast.action, 11, UI.PAPER))
	if not forecast.summary.is_empty():
		labels.add_child(UI.label(forecast.summary, 12, tint))
	if not forecast.extras.is_empty():
		var extras := UI.vbox(0)
		extras.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(extras)
		for id: String in forecast.extras:
			extras.add_child(Glyph.new(id, 13))
	UI.ignore_mouse(frame)
	return frame


static func forecast(run, foe: Dictionary) -> Dictionary:
	var lock: String = run.intent_interruption(foe)
	var title: String = run.ENEMIES[foe.id].name
	if not lock.is_empty():
		var paused := {
			"hidden":["intent_hidden", "意图隐藏", "熔我效果隐藏了敌人这次行动的内容。"],
			"stasis":["intent_pause", "时间停滞", "本回合敌人的行动暂停。"],
			"delay":["intent_pause", "行动延迟", "跳过这次行动，下一次仍从当前招式继续。"],
			"paralyze":["intent_pause", "麻痹", "跳过这次行动，消耗 1 层麻痹并推进招式循环。"],
		}
		var rule: Array = paused[lock]
		return plan(rule[0], title, rule[1], "", [rule[2]])
	var action: Dictionary = run.intent(foe)
	var effects: Array[Array] = []
	if action.get("attack", 0) > 0:
		var wide: bool = action.get("wide", false)
		var hits: int = action.hits
		var measure := "%d × %d" % [action.hit, hits] if hits > 1 else str(action.hit)
		var caption := "范围攻击" if wide else "攻击"
		var explanation := "%s工匠，造成 %d 点伤害（格挡前）。" % [caption, action.hit]
		if hits > 1:
			explanation = "%s工匠 %d 次，每次 %d 点伤害（共 %d 点，格挡前）。" % [caption, hits, action.hit, action.hit * hits]
		effects.append(["intent_wide" if wide else "intent_attack", caption + " " + measure, explanation])
	if action.get("rewind", false):
		var memory: int = foe.get("turn_hp", foe.hp)
		var healing := maxi(0, mini(foe.max_hp, memory) - foe.hp)
		effects.append(["intent_rewind", "+%d 生命" % healing,
			"回溯至记忆生命 %d，按当前生命计算会回复 %d 点。" % [memory, healing]])
	if action.get("block", 0) > 0:
		var locked: bool = foe.get("block_lock", 0) > 0 and not action.get("cleanse", false)
		var block: int = action.block
		effects.append(["intent_defense", "格挡 +%d" % (0 if locked else block),
			"当前受到封锁格挡的限制，本次无法获得格挡。" if locked else "给自己增加 %d 点格挡。" % block])
	if action.get("heal", 0) > 0:
		var hp: int = mini(action.heal, foe.max_hp - foe.hp)
		effects.append(["intent_heal", "回复 %d" % hp, "最多回复 %d 点生命，当前可回复 %d 点。" % [action.heal, hp]])
	var strength: int = action.get("strength", 0)
	var defense: int = action.get("block_bonus", 0)
	if strength > 0 or defense > 0:
		var boosts: Array[String] = []
		var details: Array[String] = []
		if strength > 0:
			boosts.append("力量 +%d" % strength)
			details.append("给自己提高 %d 点力量。" % strength)
		if defense > 0:
			boosts.append("防御 +%d" % defense)
			details.append("本场战斗中，之后每次防御多获得 %d 点格挡。" % defense)
		effects.append(["intent_buff", " · ".join(boosts), " ".join(details)])
	if action.get("dodge", 0) > 0:
		effects.append(["intent_buff", "回避 %d" % action.dodge, "回避次数至少提高到 %d 次。" % action.dodge])
	for status: Array in [["burn", "灼烧"], ["weak", "虚弱"]]:
		if action.get(status[0], 0) > 0:
			effects.append([status[0], "%s %d" % [status[1], action[status[0]]],
				"给工匠施加 %d 层%s。" % [action[status[0]], status[1]]])
	if action.get("frail", 0) > 0:
		effects.append(["frail", "破绽 %d" % run.FRAIL_ROUNDS,
			"工匠获得 %d 回合破绽，承受敌方攻击伤害 +25%%。" % run.FRAIL_ROUNDS])
	if action.get("slow", 0) > 0:
		effects.append(["intent_debuff", "少抽 %d" % action.slow, "工匠下回合少抽 %d 张牌。" % action.slow])
	if action.get("cleanse", false):
		effects.append(["intent_buff", "净化", "行动前清除自身的虚弱、灼烧、中毒和封锁格挡。"])
	if action.has("disrupt"):
		effects.append(disruption(run, action))
	if action.get("reset_pressure", false):
		effects.append(["intent_disrupt", "炉压清空", "喷发后炉压归零。"])
	if effects.is_empty():
		effects.append(["intent_wait", "", "本次行动为停歇。"])
	var lead: Array = effects[0]
	var action_name: String = action.get("name", Status.DEFINITIONS[lead[0]][0])
	var lines: Array[String] = []
	for effect: Array in effects:
		lines.append(effect[2])
	if foe.get("poison", 0) > 0 or foe.get("ignite", 0) > 0:
		var before: Array[String] = []
		if foe.get("poison", 0) > 0:
			before.append("%d 中毒" % foe.poison)
		if foe.get("ignite", 0) > 0:
			before.append("%d 燃伤" % foe.ignite)
		lines.append("行动前结算 " + "、".join(before) + "。")
	if foe.id == "abyss_core" and not run.state.fight.get("legacy", false):
		lines.append("当前炉压 %d / 3。" % foe.get("pressure", 0))
	if run.state.fight.get("invisible", false):
		lines.append("工匠当前隐形，可避开攻击和附带减益。")
	var offer := plan(lead[0], title, action_name, lead[1], lines)
	for effect: Array in effects.slice(1, 3):
		offer.extras.append(effect[0])
	return offer


static func disruption(run, action: Dictionary) -> Array:
	var name: String = run.DISRUPT_NAMES.get(action.disrupt, "干扰熔台")
	var detail := ""
	match action.disrupt:
		"steal_supply":
			detail = "从背包随机偷走 1 份材料。"
		"scorch":
			var tile: int = action.get("tile", -1)
			detail = "烧毁熔合台标记格中的材料。"
			if tile >= 0:
				detail = "烧毁熔合台第 %d 行第 %d 列的材料。" % [floori(float(tile) / 3) + 1, tile % 3 + 1]
		"steal", "crush":
			detail = "%s熔合台上的目标牌。" % name
		"slag":
			detail = "用炉渣堵住熔合台的一格。"
		"area":
			detail = "粉碎标记的 2 × 2 区域，清除其中的牌和炉渣。"
	if action.disrupt != "steal_supply" and run.state.fight.get("protected", false):
		detail += "当前熔台防护可以抵挡这次干扰。"
	return ["intent_disrupt", name, detail]


static func plan(id: String, title: String, action: String, summary: String, lines: Array) -> Dictionary:
	var data := Status.entry(id)
	data.title = title
	data.subtitle = "下一次行动 · " + action
	data.action = action
	data.summary = summary
	data.lines = lines
	data.extras = []
	return data
