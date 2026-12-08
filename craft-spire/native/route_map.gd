extends Control

const UI = preload("res://native/interface.gd")
const ChapterMap = preload("res://native/chapter_map.gd")
const ROW_HEIGHT := 88.0
const INSET := 24.0
const NODE_SIZE := Vector2(48, 48)

var route: Array = []
var path: Array = []
var floor: int
var scout: Dictionary
var graph_version := 1
var entries := {}


func configure(state: Dictionary, open_node: Callable, can_visit: Callable, interactive: bool) -> void:
	route = state.map
	path = state.path
	floor = state.floor
	scout = ChapterMap.find(route, path.back()) if not path.is_empty() else {}
	graph_version = state.get("map_version", 1)
	custom_minimum_size = Vector2(520, route.size() * ROW_HEIGHT + INSET * 2)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	for row: Array in route:
		for node: Dictionary in row:
			var info: Array = ChapterMap.TYPES[node.type]
			var visited: bool = path.has(node.id)
			var available: bool = can_visit.call(node.id) if interactive else false
			var hue := Color(info[2])
			var item := Button.new()
			item.text = info[1]
			item.add_theme_font_size_override("font_size", 19 if node.type != "boss" else 22)
			item.add_theme_color_override("font_color", Color("fff0d2") if available else (UI.TEAL if visited else hue.lightened(.08)))
			item.add_theme_color_override("font_disabled_color", UI.TEAL if visited else hue.lightened(.08).darkened(.12))
			for style: String in ["normal", "hover", "pressed", "disabled", "focus"]:
				item.add_theme_stylebox_override(style, StyleBoxEmpty.new())
			item.tooltip_text = "%s · %s" % [info[0], node.text if not node.text.is_empty() else node.name]
			item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if available else Control.CURSOR_ARROW
			item.disabled = not available
			item.set_meta("visited", visited)
			item.set_meta("available", available)
			item.pressed.connect(open_node.bind(node.id))
			add_child(item)
			entries[node.id] = item
	resized.connect(layout_nodes)
	layout_nodes()


func y_at(level: int) -> float:
	return INSET + (route.size() - 1 - level + .5) * ROW_HEIGHT


func position_for(node: Dictionary) -> Vector2:
	var center := size.x * .5
	if node.lane == 1 and route[node.floor].size() == 1:
		return Vector2(center, y_at(node.floor))
	var left := 76.0
	var right := size.x - 48.0
	return Vector2(lerpf(left, right, node.lane / 2.0), y_at(node.floor))


func node_radius(node: Dictionary) -> float:
	return 31.0 if node.type == "boss" else 23.0


func layout_nodes() -> void:
	for row: Array in route:
		for node: Dictionary in row:
			var item: Button = entries[node.id]
			var side := node_radius(node) * 2.0 + 10.0
			item.size = Vector2(side, side)
			item.position = position_for(node) - item.size * .5
	queue_redraw()


func _draw() -> void:
	if route.is_empty():
		return
	for level in route.size():
		var y := y_at(level)
		if level == floor:
			draw_rect(Rect2(8, y - ROW_HEIGHT * .5, size.x - 16, ROW_HEIGHT), Color("372b24"))
			draw_rect(Rect2(9, y - ROW_HEIGHT * .5, 3, ROW_HEIGHT), UI.COPPER)
		elif level % 2 == 0:
			draw_rect(Rect2(8, y - ROW_HEIGHT * .5, size.x - 16, ROW_HEIGHT), Color("191f23"))
		draw_line(Vector2(9, y + ROW_HEIGHT * .5), Vector2(size.x - 9, y + ROW_HEIGHT * .5), Color("343430"))
		draw_string(get_theme_default_font(), Vector2(23, y + 6), "%02d" % (level + 1), HORIZONTAL_ALIGNMENT_LEFT,
			-1, 16, UI.BRASS if level == floor else UI.MUTED.darkened(.2))
	for level in route.size() - 1:
		for from: Dictionary in route[level]:
			for next: Dictionary in route[level + 1]:
				if _edge_exists(from, next):
					var current: bool = scout.get("id", "") == from.id and entries[next.id].get_meta("available", false)
					var visited: bool = path.has(from.id) and path.has(next.id)
					if current:
						draw_connection(from, next, UI.COPPER, 2.6, false)
					elif visited:
						draw_connection(from, next, UI.TEAL, 3.0, false)
					else:
						draw_connection(from, next, Color("534d42"), 1.25, true)
	if not scout.is_empty() and floor > scout.floor + 1:
		for next: Dictionary in route[floor]:
			if entries[next.id].get_meta("available", false):
				draw_connection(scout, next, UI.COPPER, 2.6, false)
	for row: Array in route:
		for node: Dictionary in row:
			draw_node(node)


func _edge_exists(from: Dictionary, next: Dictionary) -> bool:
	if graph_version >= ChapterMap.MAP_VERSION and from.has("next_ids"):
		return from.next_ids.has(next.id)
	return ChapterMap.adjacent(from, next)


func draw_node(node: Dictionary) -> void:
	var item: Button = entries[node.id]
	var center := position_for(node)
	var radius := node_radius(node)
	var info: Array = ChapterMap.TYPES[node.type]
	var hue := Color(info[2])
	var visited: bool = item.get_meta("visited", false)
	var available: bool = item.get_meta("available", false)
	if available:
		draw_circle(center, radius + 7.0, Color(hue, .10))
		draw_circle(center, radius + 4.0, Color(hue, .16))
	elif visited:
		draw_circle(center, radius + 4.0, Color(UI.TEAL, .10))
	draw_circle(center, radius, Color("151b1f") if not visited else Color("22332f"))
	draw_arc(center, radius, 0, TAU, 48, UI.COPPER if available else (UI.TEAL if visited else hue.darkened(.52)), 2.4, true)
	if not available and not visited:
		draw_circle(center, radius - 3.0, Color("20252a"))


func draw_connection(from: Dictionary, next: Dictionary, hue: Color, width: float, dashed: bool) -> void:
	var a := position_for(from)
	var b := position_for(next)
	var bend := (b.x - a.x) * .46
	var curve := Curve2D.new()
	curve.add_point(a, Vector2(0, ROW_HEIGHT * .42), Vector2(bend, 0))
	curve.add_point(b, Vector2(-bend, 0), Vector2(0, -ROW_HEIGHT * .42))
	curve.bake_interval = 12.0
	if not dashed:
		draw_polyline(curve.get_baked_points(), hue, width, true)
		return
	var points := curve.get_baked_points()
	for i in range(points.size() - 1):
		if i % 2 == 0:
			draw_line(points[i], points[i + 1], hue, width, true)
