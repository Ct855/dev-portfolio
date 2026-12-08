extends Control

var from := Vector2.ZERO
var to := Vector2.ZERO
var target := Rect2()
var tint := Color("d8b285")


func trace(origin: Vector2, pointer: Vector2, zone: Rect2, color: Color) -> void:
	from = origin
	to = pointer if zone.size == Vector2.ZERO else zone.position + zone.size * Vector2(.5, .43)
	target = zone
	tint = color
	show()
	queue_redraw()


func _draw() -> void:
	var delta := to - from
	if delta.length() < 16:
		return
	var bend := clampf(absf(delta.x) * .42, 16, 180)
	var control_a := from + Vector2(0, -bend)
	var control_b := to + Vector2(-signf(delta.x) * bend, 28)
	var path := PackedVector2Array()
	for i in 25:
		path.append(from.bezier_interpolate(control_a, control_b, to, i / 24.0))
	draw_polyline(path, Color("171219e9"), 9.0, true)
	draw_polyline(path, tint, 4.0, true)
	var axis := (path[-1] - path[-2]).normalized()
	var wing := axis.orthogonal() * 9.0
	var base := to - axis * 18.0
	draw_colored_polygon(PackedVector2Array([to + axis * 3.0, base + wing * 1.25, base - wing * 1.25]), Color("171219"))
	draw_colored_polygon(PackedVector2Array([to, base + wing, base - wing]), tint)
	draw_circle(from, 5, tint, true, -1.0, true)
	if target.size != Vector2.ZERO:
		var box := target.grow(3)
		for corner: Vector2 in [Vector2(0,0), Vector2(1,0), Vector2(0,1), Vector2(1,1)]:
			var at := box.position + box.size * corner
			var inward := Vector2.ONE - corner * 2
			draw_line(at, at + Vector2(inward.x * 18, 0), tint, 3, true)
			draw_line(at, at + Vector2(0, inward.y * 18), tint, 3, true)
