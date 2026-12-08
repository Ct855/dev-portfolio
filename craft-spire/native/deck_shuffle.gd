extends Control

signal shuffle_started

const UI = preload("res://native/interface.gd")
const CARD_RECT := Rect2(-24, -33, 48, 66)
const BACK := Color("253835")
const INLAY := Color("728578")

var caption: Label
var source: Button
var destination: Button
var progress := 0.0
var visible_cards := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	caption = UI.label("", 16, UI.PAPER)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.custom_minimum_size = Vector2(208, 33)
	caption.add_theme_stylebox_override("normal", UI.box(Color("201d21f5"), UI.COPPER, 4, 7))
	add_child(caption)


func play(draw_pile: Button, discard_pile: Button, count: int, from_discard: bool) -> void:
	source = discard_pile if from_discard else draw_pile
	destination = draw_pile
	visible_cards = mini(count, 6)
	caption.text = "%s · %d 张" % ["弃牌洗回抽牌堆" if from_discard else "开场洗牌", count]
	caption.reset_size()
	show()
	shuffle_started.emit()
	update_progress(0.0)
	var motion := create_tween()
	motion.tween_method(update_progress, 0.0, 1.0, .90 if from_discard else .72)
	await motion.finished
	hide()
	source = null
	destination = null


func local_center(control: Control) -> Vector2:
	return get_global_transform().affine_inverse() * control.get_global_rect().get_center()


func shuffle_center(start: Vector2, finish: Vector2) -> Vector2:
	var mid := start.lerp(finish, .5)
	return Vector2(clampf(mid.x - 12.0, 116.0, size.x - 116.0), maxf(88.0, mid.y - 111.0))


func update_progress(value: float) -> void:
	progress = value
	if is_instance_valid(source) and is_instance_valid(destination):
		var center := shuffle_center(local_center(source), local_center(destination))
		var x := clampf(center.x - caption.size.x * .5, 12.0, size.x - caption.size.x - 12.0)
		caption.position = Vector2(roundf(x), roundf(center.y + 43.0))
	caption.modulate.a = smoothstep(0.0, .12, progress) * (1.0 - smoothstep(.91, 1.0, progress))
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(source) or not is_instance_valid(destination):
		return
	var start := local_center(source)
	var finish := local_center(destination)
	var center := shuffle_center(start, finish)
	var riffle := smoothstep(.28, .49, progress) * (1.0 - smoothstep(.66, .84, progress))
	draw_arc(center, 58.0 + progress * 16.0, -.9, 1.0, 24, Color(UI.COPPER, riffle * .68), 2.0, true)
	draw_arc(center, 58.0 + progress * 16.0, 2.23, 4.15, 24, Color(UI.COPPER, riffle * .68), 2.0, true)
	for i in visible_cards:
		draw_shuffling_card(i, start, finish, center)
	var landing := smoothstep(.72, .87, progress)
	var pulse := landing * (1.0 - smoothstep(.87, 1.0, progress))
	var outline := Rect2(finish - destination.size * .5, destination.size).grow(landing * 7.0)
	draw_rect(outline, Color(UI.BRASS, pulse * .70), false, 2.0, true)


func draw_shuffling_card(index: int, start: Vector2, finish: Vector2, center: Vector2) -> void:
	var order := float(index)
	var side := -1.0 if index % 2 == 0 else 1.0
	var spread := 33.0 + floorf(order * .5) * 13.0
	var fan := center + Vector2(side * spread, absf(spread - 33.0) * .42)
	var stacked := center + Vector2((order - float(visible_cards - 1) * .5) * 3.0, -order * 1.2)
	var delay := order * .022
	var lift := smoothstep(delay, .25 + delay, progress)
	var weave := smoothstep(.35 + delay, .59 + delay, progress)
	var land := smoothstep(.69, .97, progress)
	var point := start.lerp(fan, lift) + Vector2(0, -sin(PI * lift) * 17.0)
	point = point.lerp(stacked, weave) + Vector2(0, -sin(PI * weave) * (8.0 + side * 5.0))
	point = point.lerp(finish, land)
	var angle := side * (.31 + spread * .003) * lift * (1.0 - weave) * (1.0 - land)
	var scale_factor := lerpf(.47, 1.0, lift) * lerpf(1.0, .48, land)
	var alpha := smoothstep(delay, delay + .08, progress) * (1.0 - smoothstep(.87, 1.0, progress))
	draw_set_transform(point, angle, Vector2.ONE * scale_factor)
	paint_card_back(self, alpha)
	draw_set_transform(Vector2.ZERO)


static func paint_card_back(canvas: CanvasItem, alpha: float) -> void:
	canvas.draw_rect(Rect2(CARD_RECT.position + Vector2(2, 4), CARD_RECT.size), Color(0.04, .04, .06, alpha * .65))
	canvas.draw_rect(CARD_RECT, Color(BACK, alpha))
	canvas.draw_rect(CARD_RECT.grow(-1.0), Color(UI.BRASS, alpha), false, 2.0)
	canvas.draw_rect(CARD_RECT.grow(-5.0), Color(INLAY, alpha), false, 1.0)
	var crest := PackedVector2Array([Vector2(0, -16), Vector2(11, 0), Vector2(0, 16), Vector2(-11, 0), Vector2(0, -16)])
	canvas.draw_polyline(crest, Color(UI.BRASS, alpha), 1.5, true)
	canvas.draw_circle(Vector2.ZERO, 4.0, Color(UI.COPPER, alpha), true, -1.0, true)
	canvas.draw_line(Vector2(-12, -22), Vector2(12, -22), Color(INLAY, alpha), 1.0)
	canvas.draw_line(Vector2(-12, 22), Vector2(12, 22), Color(INLAY, alpha), 1.0)
