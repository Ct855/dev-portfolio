extends RefCounted

const Cards = preload("res://native/cards.gd")
const Relics = preload("res://native/relics.gd")
const RelicArt = preload("res://native/relic_art.gd")
const UI = preload("res://native/interface.gd")


class RelicHalo extends Control:
	var tint: Color

	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var center := size * .5
		var radius := minf(size.x, size.y) * .44
		for ring in range(5, 0, -1):
			draw_circle(center, radius * (.54 + float(ring) * .13), Color(tint, .033))
		draw_arc(center, radius, -.1, TAU - .1, 80, Color(tint, .32), 1.0, true)
		draw_arc(center, radius * .87, -.6, TAU - .6, 64, Color(tint, .14), 1.0, true)
		for n in 12:
			var axis := Vector2.from_angle(TAU * float(n) / 12)
			draw_line(center + axis * radius * .87, center + axis * radius, Color(tint, .28), 1.0, true)


static func comparison(before: Dictionary, after: Dictionary) -> HBoxContainer:
	var row := UI.hbox(19)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(card_face(before, "强化前", UI.MUTED, 250, 158))
	var arrow := UI.label("→", 29, UI.BRASS)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(arrow)
	row.add_child(card_face(after, "强化后", UI.TEAL, 250, 158, before))
	return row


static func card_face(instance: Dictionary, caption: String, accent: Color, width: int,
		art_height: int, previous: Dictionary = {}) -> VBoxContainer:
	var card := Cards.data(instance)
	var column := UI.vbox(7)
	column.custom_minimum_size.x = width
	column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var role := UI.label(caption, 14, accent)
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(role)
	var frame := UI.panel(Color("e6d1ad"), accent, 9, 9)
	frame.material = UI.paper_ink()
	column.add_child(frame)
	var fields := UI.vbox(8)
	frame.add_child(fields)
	var art_frame := UI.panel(Color("252721"), Color("8f7252"), 5, 1)
	art_frame.clip_contents = true
	fields.add_child(art_frame)
	art_frame.add_child(UI.illustration(card, Vector2(width - 20, art_height)))
	var info := UI.hbox(6)
	fields.add_child(info)
	var title := UI.label(card.name, 20, Color("2d2219"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(title)
	var fee_color := Color("a9dcc2") if not previous.is_empty() and card.cost != Cards.data(previous).cost else UI.BRASS
	var fee := UI.label("%d 费" % card.cost, 14, fee_color)
	fee.add_theme_stylebox_override("normal", UI.box(Color("2c2723"), Color("80694b"), 5, 5))
	info.add_child(fee)
	fields.add_child(UI.label(card_type(card), 12, Color("69553b")))
	fields.add_child(UI.rule(Color("a48461")))
	var original := Cards.describe(Cards.data(previous)).split(" · ") if not previous.is_empty() else PackedStringArray()
	var effects := UI.vbox(3)
	fields.add_child(effects)
	for effect: String in Cards.describe(card).split(" · ", false):
		var changed := not previous.is_empty() and effect not in original
		var line := UI.label(effect, 14, Color("205449") if changed else Color("31271d"))
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effects.add_child(line)
	UI.ignore_mouse(column)
	return column


static func card_type(card: Dictionary) -> String:
	var kind: String = Cards.TYPES[card.kind]
	if Cards.is_attack(card):
		return kind + (" · 全体伤害" if card.get("area", false) else " · 单体伤害")
	return kind


static func relic(id: String, accent: Color) -> VBoxContainer:
	var data := Relics.item(id)
	var column := UI.vbox(10)
	var halo := RelicHalo.new()
	halo.tint = accent
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.custom_minimum_size = Vector2(248, 216)
	halo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(halo)
	var icon := TextureRect.new()
	icon.texture = RelicArt.texture(id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.fill(icon, halo)
	icon.offset_left = 24
	icon.offset_right = -24
	icon.offset_top = 14
	icon.offset_bottom = -14
	var title := UI.label(data.name, 30, accent)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var tier := UI.label(Relics.TIERS[data.tier] + "宝物", 14, UI.MUTED)
	tier.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(tier)
	column.add_child(UI.rule(accent.darkened(.64)))
	var description: Array = [data.benefit, data.tradeoff] if data.tier == "chapter" else [data.text]
	for line: String in description:
		var text := UI.label(line, 16)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(text)
	UI.ignore_mouse(column)
	return column


static func reveal(subject: Control) -> void:
	subject.modulate.a = 0.0
	await subject.get_tree().process_frame
	if not is_instance_valid(subject) or not subject.is_inside_tree():
		return
	subject.pivot_offset = subject.size * .5
	subject.scale = Vector2.ONE * .91
	var motion := subject.create_tween().set_parallel()
	motion.tween_property(subject, "modulate:a", 1.0, .25)
	motion.tween_property(subject, "scale", Vector2.ONE, .36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
