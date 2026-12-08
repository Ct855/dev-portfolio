extends Control

signal chosen(uid: int)

const CARD_SIZE := preload("res://native/interface.gd").HAND_CARD_SIZE
const ROW_HEIGHT := CARD_SIZE.y + 20.0
var entries: Array = []
var hovered := -1
var pressed_slot := -1
var active := -1
var drag_allowed := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(leave_hand)
	resized.connect(arrange)


func append_card(card: Button, payload: Dictionary) -> void:
	var uid: int = payload.hand
	entries.append({"button": card, "data": payload})
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.pressed.connect(func() -> void: chosen.emit(uid))
	card.focus_entered.connect(func() -> void:
		hovered = entries.find_custom(func(entry: Dictionary) -> bool: return entry.data.hand == uid)
		arrange())
	card.focus_exited.connect(leave_hand)
	add_child(card)


func leave_hand() -> void:
	hovered = -1
	arrange()


func spacing() -> float:
	return clampf((size.x - CARD_SIZE.x - 20) / maxf(1, entries.size() - 1), 1, 104)


func center_for(index: int) -> float:
	return size.x * .5 + (index - (entries.size() - 1) * .5) * spacing()


func arrange() -> void:
	if not is_inside_tree():
		return
	for index in entries.size():
		var entry: Dictionary = entries[index]
		var card: Button = entry.button
		var offset := index - (entries.size() - 1) * .5
		var lifted: bool = hovered == index or active == entry.data.hand
		var drop := minf(absf(offset) * 1.4, 8.0)
		var goal := Vector2(center_for(index) - CARD_SIZE.x * .5, 3 + drop - (10 if lifted else 0))
		var angle := 0.0 if lifted else clampf(offset * .034, -.14, .14)
		card.pivot_offset = Vector2(CARD_SIZE.x * .5, CARD_SIZE.y * .89)
		card.z_index = 25 if lifted else 0
		var previous: Variant = entry.get("tween")
		if previous != null:
			previous.kill()
		if entry.get("positioned", false):
			var motion := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			motion.tween_property(card, "position", goal, .12)
			motion.tween_property(card, "rotation", angle, .12)
			motion.tween_property(card, "scale", Vector2.ONE * (1.045 if lifted else 1.0), .12)
			entry["tween"] = motion
		else:
			card.position = goal
			card.rotation = angle
			card.size = CARD_SIZE
			entry["positioned"] = true


func slot_at(at: Vector2) -> int:
	if entries.is_empty() or at.y < 0 or at.y > CARD_SIZE.y + 32:
		return -1
	if at.x < center_for(0) - CARD_SIZE.x * .5 or at.x > center_for(entries.size() - 1) + CARD_SIZE.x * .5:
		return -1
	# Each card keeps a stable region even as a neighbour is raised on hover.
	return clampi(floori((at.x - center_for(0)) / spacing() + .5), 0, entries.size() - 1)


func _get_tooltip(at_position: Vector2) -> String:
	var index := slot_at(at_position)
	return entries[index].button.tooltip_text if index >= 0 else ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var index := slot_at(event.position)
		if index != hovered:
			hovered = index
			arrange()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pressed_slot = slot_at(event.position)
		else:
			var clicked := pressed_slot
			pressed_slot = -1
			if clicked >= 0 and clicked == slot_at(event.position):
				chosen.emit(entries[clicked].data.hand)


func _get_drag_data(at: Vector2) -> Variant:
	if not drag_allowed:
		return null
	var index := pressed_slot if pressed_slot >= 0 else slot_at(at)
	pressed_slot = -1
	if index < 0:
		return null
	var entry: Dictionary = entries[index]
	var payload: Dictionary = entry.data.duplicate()
	if not payload.get("stageable", false) and not payload.get("playable", false):
		return null
	var card: Button = entry.button
	payload["origin"] = card.get_global_transform() * Vector2(CARD_SIZE.x * .5, 16)
	var ghost := Label.new()
	ghost.text = payload.name
	ghost.custom_minimum_size = Vector2(109, 30)
	ghost.position = Vector2(16, 13)
	ghost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ghost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ghost.add_theme_stylebox_override("normal", card.get_theme_stylebox("normal").duplicate())
	ghost.add_theme_color_override("font_color", Color("292124"))
	set_drag_preview(ghost)
	return payload
