extends Button

signal dropped(data: Dictionary, tile: int)
signal card_dropped(uid: int, target: int)

var payload: Dictionary = {}
var tile := -1
var allow_drop := false
var play_target := -2
var ghost_text := ""
var ghost_panel: StyleBoxFlat


func _get_drag_data(_point: Vector2) -> Variant:
	if payload.is_empty() or disabled:
		return null
	var ghost := Label.new()
	ghost.text = ghost_text
	ghost.custom_minimum_size = Vector2(130, 38)
	ghost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ghost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ghost.add_theme_stylebox_override("normal", ghost_panel)
	set_drag_preview(ghost)
	return payload


func _can_drop_data(_point: Vector2, data: Variant) -> bool:
	return accepts(data)


func accepts(data: Variant) -> bool:
	if disabled or not data is Dictionary:
		return false
	if play_target != -2:
		var mode := "self" if play_target == -1 else "enemy"
		return data.has("hand") and data.get("playable", false) and data.get("targeting", "") == mode
	return allow_drop and (data.has("material") or data.has("board") or (data.has("hand") and data.get("stageable", true)))


func _drop_data(_point: Vector2, data: Variant) -> void:
	if play_target == -2:
		dropped.emit(data, tile)
	else:
		card_dropped.emit(data.hand, play_target)
