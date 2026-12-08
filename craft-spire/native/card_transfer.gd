extends Control

signal card_landed(drawing: bool)

const UI = preload("res://native/interface.gd")
const DeckShuffle = preload("res://native/deck_shuffle.gd")
const REVEAL := .45
const STAGGER := .058

var caption: Label
var pile: Button
var accent: Color
var flights: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	caption = UI.label("", 16)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.custom_minimum_size = Vector2(124, 32)
	caption.z_index = 2
	add_child(caption)
	hide()


func play(views: Array[Button], expired: Array[Button], anchor: Button, drawing: bool, arrived: Callable,
		caption_text: String = "") -> void:
	if views.is_empty() and expired.is_empty():
		return
	pile = anchor
	accent = UI.TEAL if drawing else UI.COPPER
	caption.text = "%s · %d 张" % ["抽牌" if drawing else "弃牌", views.size()] if caption_text.is_empty() else caption_text
	caption.add_theme_stylebox_override("normal", UI.box(Color("201d21f5"), accent, 4, 5))
	caption.visible = not views.is_empty()
	caption.reset_size()
	show()
	var motion := create_tween().set_parallel()
	var duration := .35 if drawing else .32
	for index in views.size():
		var view := views[index]
		var face := view.duplicate(0) as Button
		face.focus_mode = Control.FOCUS_NONE
		face.z_index = 0
		face.modulate = Color.WHITE
		face.hide()
		add_child(face)
		face.size = view.size
		face.pivot_offset = face.size * .5
		UI.ignore_mouse(face)
		var flight := {"view":view, "face":face, "back":false}
		flights.append(flight)
		var delay := STAGGER * index
		motion.tween_method(move_card.bind(flight, drawing), 0.0, 1.0, duration).set_delay(delay)
		motion.tween_callback(land_card.bind(flight, drawing, arrived, index + 1)).set_delay(delay + duration)
	for view: Button in expired:
		motion.tween_property(view, "modulate:a", 0.0, .23).set_trans(Tween.TRANS_SINE)
	update_caption()
	await motion.finished
	for flight: Dictionary in flights:
		flight.face.queue_free()
	flights.clear()
	pile = null
	hide()


func local_transform(view: Control) -> Transform2D:
	return get_global_transform().affine_inverse() * view.get_global_transform()


func update_caption() -> void:
	var center := local_transform(pile) * (pile.size * .5)
	caption.position = Vector2(clampf(center.x - caption.size.x * .5, 12.0, size.x - caption.size.x - 12.0),
		maxf(10.0, center.y - 62.0))


func move_card(progress: float, flight: Dictionary, drawing: bool) -> void:
	var view: Button = flight.view
	var face: Button = flight.face
	view.modulate.a = 0.0
	var hand_transform := local_transform(view)
	var hand_point := hand_transform * (view.size * .5)
	var pile_point := local_transform(pile) * (pile.size * .5)
	var time := smoothstep(0.0, 1.0, progress)
	var start := pile_point if drawing else hand_point
	var end := hand_point if drawing else pile_point
	var arc := sin(PI * time)
	var point := start.lerp(end, time) + Vector2(0.0, -arc * (74.0 if drawing else 43.0))
	var hand_angle := hand_transform.get_rotation()
	face.rotation = lerpf(-.18, hand_angle, time) if drawing else lerpf(hand_angle, .22, time)
	var hand_scale := hand_transform.get_scale()
	var small := Vector2.ONE * .21
	face.scale = small.lerp(hand_scale, time) if drawing else hand_scale.lerp(small, time)
	if drawing:
		face.scale.x *= clampf(absf(progress - REVEAL) / .16, .07, 1.0)
	else:
		face.modulate.a = 1.0 - .70 * smoothstep(.72, 1.0, progress)
	face.position = point - face.pivot_offset
	flight.back = drawing and progress < REVEAL
	face.visible = not flight.back
	update_caption()
	queue_redraw()


func land_card(flight: Dictionary, drawing: bool, arrived: Callable, count: int) -> void:
	flight.back = false
	flight.face.hide()
	if drawing:
		flight.view.modulate.a = 1.0
	card_landed.emit(drawing)
	arrived.call(count)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(pile) or flights.is_empty():
		return
	var anchor := local_transform(pile) * (pile.size * .5)
	draw_rect(Rect2(anchor - pile.size * .5, pile.size).grow(2.0), Color(accent, .8), false, 1.5, true)
	for flight: Dictionary in flights:
		if flight.back:
			var face: Button = flight.face
			draw_set_transform(face.position + face.pivot_offset, face.rotation, face.scale * face.size / DeckShuffle.CARD_RECT.size)
			DeckShuffle.paint_card_back(self, 1.0)
	draw_set_transform(Vector2.ZERO)
