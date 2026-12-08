extends Node2D

const IVORY := Color("fff0bc")
const AMBER := Color("f6a447")
const RUST := Color("ca5635")
const AQUA := Color("97ecdd")
const INK := Color("342530")
const STEEL := Color("b3cee1")

var style := "slash"
var age := 0.0
var duration := 0.43
var direction := 1.0
var radius := 68.0


func _process(delta: float) -> void:
	age += delta
	if age >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := clampf(age / duration, 0.0, 1.0)
	var opacity := 1.0 - smoothstep(0.46, 1.0, t)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(direction, 1.0) * radius)
	match style:
		"swing_wake":
			var tip := lerpf(-1.52, .62, ease(t, .48))
			crescent(tip - 1.03, tip, .84, .088, Color(AMBER, opacity * .72))
			crescent(tip - .76, tip, .91, .035, Color(IVORY, opacity * .75))
		"jab_wake":
			var drift := t * .30
			draw_colored_polygon(PackedVector2Array([Vector2(-1.25 + drift, .09), Vector2(.12, -.03),
				Vector2(.52 + drift, -.08), Vector2(-.14, .14)]), Color(STEEL, opacity * .78))
		"slash", "heavy":
			var angle := lerpf(-2.7, 0.72, minf(1.0, t * 3.5))
			crescent(angle - 1.65, angle, 1.25, .17 if style == "heavy" else .11, Color(INK, opacity))
			crescent(angle - 1.73, angle, 1.22, .12 if style == "heavy" else .072, Color(IVORY, opacity))
			crescent(angle - 1.55, angle - .14, 1.39, .032, Color(AMBER, opacity))
			chips(t, opacity, AMBER, 11 if style == "heavy" else 7)
		"thrust":
			var start := -2.05 + t * .95
			var end := .18 + .55 * minf(t * 3.0, 1.0)
			for i in 3:
				var offset := (i - 1) * .10
				var points := PackedVector2Array([Vector2(start + absf(offset) * 6.0, offset),
					Vector2(-.15, offset - .05), Vector2(end, offset - .10), Vector2(-.2, offset + .025)])
				draw_colored_polygon(points, Color(IVORY if i == 1 else STEEL, opacity))
			chips(t, opacity, STEEL, 6)
		"fire", "burst", "burn":
			var rise := 0.65 + sin(t * PI) * .65
			for i in 7:
				var x := float(i - 3) * .20
				var h := rise * (0.62 + .5 * sin(i * 2.48 + .7)) + t * .45
				var wobble := .2 * sin(i * 1.9 + t * 8.0)
				var base := Vector2(x, .34 - .18 * t)
				var outer := PackedVector2Array([base + Vector2(-.24,0), base + Vector2(-.27,-h*.40),
					base + Vector2(-.11+wobble,-h*.64), base + Vector2(wobble,-h),
					base + Vector2(.14,-h*.46), base + Vector2(.26,-h*.64), base + Vector2(.20,0)])
				draw_colored_polygon(outer, Color(RUST if i % 2 == 0 else AMBER, opacity))
				draw_colored_polygon(PackedVector2Array([base + Vector2(-.12,0),base + Vector2(wobble*.6,-h*.63),base + Vector2(.12,0)]), Color(IVORY, opacity))
			if style == "burst":
				draw_arc(Vector2.ZERO, .22 + t * 1.38, -2.9, 2.5, 42, Color(AMBER, opacity), .05, true)
			chips(t, opacity, AMBER, 13)
		"bash":
			var spread := .33 + t * .96
			draw_arc(Vector2.ZERO, spread, -.94, .94, 22, Color(IVORY, opacity), .065, true)
			draw_arc(Vector2.ZERO, spread * 1.21, -.67, .67, 20, Color(AMBER, opacity * .72), .035, true)
			chips(t, opacity, AMBER, 10)
		"soundwave":
			for i in 3:
				var center := Vector2(-.70 * i, 0)
				var reach := (.48 + .68 * t) * (1.0 - .13 * i)
				var alpha := opacity * (1.0 - .23 * i)
				draw_arc(center, reach, -1.09, 1.09, 32, Color(STEEL, alpha * .36), .15, true)
				draw_arc(center, reach, -1.09, 1.09, 32, Color(IVORY, alpha), .055, true)
		"soundwave_hit":
			var reach := .20 + ease(t, .42) * 1.10
			draw_arc(Vector2.ZERO, reach, 0.0, TAU, 48, Color(IVORY, opacity), .050, true)
			draw_arc(Vector2.ZERO, reach * .72, 0.0, TAU, 40, Color(STEEL, opacity * .66), .035, true)
		"rage":
			var reach := .46 + t * .77
			draw_arc(Vector2.ZERO, reach, -.92 * PI, -.08 * PI, 40, Color(RUST, opacity * .86), .065, true)
			chips(t, opacity, RUST, 12)
		"guard", "block":
			var grow := .88 + .24 * sin(t * PI)
			var shield := PackedVector2Array([Vector2(-.47,-.50),Vector2(0,-.70),Vector2(.48,-.49),
				Vector2(.41,.12),Vector2(.23,.39),Vector2(0,.61),Vector2(-.25,.41),Vector2(-.42,.12)])
			for i in shield.size():
				shield[i] *= grow
			draw_colored_polygon(shield, Color(.25,.71,.70,opacity*.27))
			shield.append(shield[0])
			draw_polyline(shield, Color(AQUA, opacity), .055, true)
			draw_polyline(PackedVector2Array([Vector2(-.26,-.13),Vector2(-.04,.12),Vector2(.30,-.27)]), Color(IVORY, opacity), .054, true)
			if style != "guard":
				chips(t, opacity, AQUA, 8)
		"poison":
			chips(t, opacity, Color("a3d484"), 14)
			draw_arc(Vector2.ZERO, .22 + t * 1.05, -2.8, 2.3, 38, Color("96c785", opacity), .045, true)
		"poison_bubbles":
			# Bubbles well up over the whole body, swell as they rise and burst near the top.
			for i in 12:
				var mark := i * 1.37
				var phase := fposmod(t * 1.2 + i * .17, 1.0)
				var spot := Vector2(sin(mark * 2.1) * .56 + .06 * sin(t * 9.0 + mark), .58 - phase * 1.20)
				var bubble := (.07 + .07 * fposmod(sin(mark * 3.3) * 43.0, 1.0)) * (.45 + phase * .85)
				var fade := opacity * (1.0 - smoothstep(.78, 1.0, phase))
				draw_circle(spot, bubble, Color("a3d484", fade * .32))
				draw_arc(spot, bubble, 0.0, TAU, 20, Color("d8f0b4", fade * .92), .018, true)
				draw_circle(spot + Vector2(-bubble * .34, -bubble * .36), bubble * .22, Color(IVORY, fade * .85))
				if phase > .80:
					var pop := (phase - .80) / .20
					draw_arc(spot, bubble * (1.0 + pop * 1.1), 0.0, TAU, 18,
						Color("96c785", fade * (1.0 - pop)), .014, true)
		"burn_flames":
			# Flame tongues lick up from the body and shed embers while the burn lands.
			for i in 8:
				var mark := i * 2.17
				var lift := fposmod(t * 1.3 + i * .21, 1.0)
				var flame := (.30 + .34 * sin(mark * 1.7 + .5)) * (.55 + .75 * sin(lift * PI))
				var base := Vector2((i - 3.5) * .17 + .05 * sin(t * 10.0 + mark), .54 - lift * .30)
				var wobble := .07 * sin(t * 14.0 + mark)
				var outer := PackedVector2Array([base + Vector2(-.13, 0), base + Vector2(-.15, -flame * .42),
					base + Vector2(-.06 + wobble, -flame * .72), base + Vector2(wobble, -flame),
					base + Vector2(.08, -flame * .55), base + Vector2(.14, -flame * .68), base + Vector2(.11, 0)])
				draw_colored_polygon(outer, Color(RUST if i % 2 == 0 else AMBER, opacity * .88))
				draw_colored_polygon(PackedVector2Array([base + Vector2(-.06, 0),
					base + Vector2(wobble * .6, -flame * .62), base + Vector2(.06, 0)]), Color(IVORY, opacity * .92))
			for i in 9:
				var mark := i * 1.91
				var lift := fposmod(t * 1.6 + i * .13, 1.0)
				draw_circle(Vector2(sin(mark * 2.7) * .58, .52 - lift * 1.25),
					.022 * (1.0 - lift) + .008, Color(AMBER, opacity * (1.0 - lift)))
		"impact":
			var reach := .18 + ease(t, .35) * 1.02
			draw_arc(Vector2.ZERO, reach, 0.0, TAU, 40, Color(IVORY, opacity * .9), .075 * (1.0 - t) + .012, true)
			draw_arc(Vector2.ZERO, reach * .62, 0.0, TAU, 32, Color(AMBER, opacity * .7), .04 * (1.0 - t) + .008, true)
			star(Vector2.ZERO, .62 * (1.0 - t * .6), .13, 6, Color(IVORY, opacity))
			star(Vector2.ZERO, .34 * (1.0 - t * .6), .10, 4, Color(AMBER, opacity))
			chips(t, opacity, IVORY, 9)
		"core_exposed":
			var reach := .20 + ease(t, .28) * 1.55
			draw_arc(Vector2.ZERO, reach, 0.0, TAU, 56, Color(AQUA, opacity * .95), .065 * (1.0 - t) + .012, true)
			draw_arc(Vector2.ZERO, reach * .68, 0.0, TAU, 44, Color(IVORY, opacity * .85), .038 * (1.0 - t) + .008, true)
			draw_arc(Vector2.ZERO, reach * 1.18, 0.0, TAU, 48, Color(AMBER, opacity * .55), .025, true)
			star(Vector2.ZERO, .78 * (1.0 - t * .45), .20, 8, Color(AQUA, opacity * .85))
			star(Vector2.ZERO, .44 * (1.0 - t * .55), .14, 4, Color(IVORY, opacity))
			for i in 12:
				var angle := TAU * i / 12.0 + .17 * sin(i * 2.3)
				var ray := Vector2.from_angle(angle)
				var inner := ray * (.28 + t * .42)
				var outer := ray * (.70 + t * 1.05)
				draw_line(inner, outer, Color(AQUA if i % 2 == 0 else AMBER, opacity * .75), .026, true)
			chips(t, opacity, AQUA, 16)
		"dust":
			for i in 6:
				var side := (i - 2.5) * .26
				var puff := Vector2(side * (.6 + t * 1.25), .30 - t * .16 - absf(side) * .1)
				draw_circle(puff, (.14 + .10 * sin(i * 1.7)) * (.55 + t * .9), Color(0.80, 0.78, 0.76, opacity * .40))
				draw_circle(puff + Vector2(0, -.05), (.09 + .06 * sin(i * 2.9)) * (.55 + t * .8), Color(0.93, 0.91, 0.88, opacity * .32))
		"death":
			var swell := .30 + ease(t, .40) * 1.05
			draw_arc(Vector2.ZERO, swell, 0.0, TAU, 44, Color(RUST, opacity * .8), .07 * (1.0 - t) + .014, true)
			draw_arc(Vector2.ZERO, swell * .58, 0.0, TAU, 34, Color(IVORY, opacity * .6), .035, true)
			for i in 16:
				var ray := Vector2.from_angle(TAU * i / 16.0 + .21 * sin(i * 2.7))
				var head := ray * (.30 + t * (.85 + .42 * sin(i * 1.9))) + Vector2(0, -t * t * .95)
				var tail := head - ray * (.16 + .10 * (1.0 - t)) + Vector2(0, -.10 * t)
				draw_line(tail, head, Color(IVORY if i % 3 == 0 else AMBER, opacity * .85), .028, true)
			for i in 7:
				var lift := fposmod(t * 1.4 + i * .17, 1.0)
				var spot := Vector2((i - 3) * .22 + .08 * sin(i * 3.1 + t * 6.0), .45 - lift * 1.25)
				draw_circle(spot, .09 * (1.0 - lift), Color(0.24, 0.22, 0.24, opacity * .55 * (1.0 - lift)))
		"buff", "debuff":
			var up := 1.0 if style == "buff" else -1.0
			var tint := AQUA if style == "buff" else RUST
			for i in 3:
				var travel := fposmod(t * 1.25 + i * .33, 1.0)
				var y := (.55 - travel * 1.10) * up
				var w := .50 - travel * .16
				draw_polyline(PackedVector2Array([Vector2(-w, y + .16 * up), Vector2(0, y - .06 * up),
					Vector2(w, y + .16 * up)]), Color(tint, opacity * (1.0 - travel)), .05, true)
			draw_arc(Vector2.ZERO, .32 + t * .60, 0.0, TAU, 34, Color(tint, opacity * .55), .03, true)
		_:
			chips(t, opacity, AMBER, 12)


func star(center: Vector2, radius: float, width: float, points: int, color: Color) -> void:
	var shape := PackedVector2Array()
	for i in points * 2:
		var angle := TAU * i / (points * 2.0) - PI * .5
		var reach := radius if i % 2 == 0 else radius * (1.0 - width / maxf(radius, .001))
		shape.append(center + Vector2.from_angle(angle) * reach)
	draw_colored_polygon(shape, color)


func crescent(start: float, finish: float, reach: float, width: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 19:
		var u := i / 18.0
		var axis := Vector2.from_angle(lerpf(start, finish, u))
		points.append(axis * reach)
	for i in range(17, 0, -1):
		var u := i / 18.0
		var axis := Vector2.from_angle(lerpf(start, finish, u))
		points.append(axis * (reach - width * sin(PI * u)))
	draw_colored_polygon(points, color)


func chips(t: float, opacity: float, color: Color, count: int) -> void:
	for i in count:
		var ray := Vector2.from_angle(TAU * i / count + .18 * sin(i * 3.9))
		var travel := (.20 + t * (1.08 + .37 * sin(i * 2.3)))
		var head := ray * travel + Vector2(0, t * t * .36)
		var length := .20 * (1.0 - t) + .035
		var base := head - ray * length
		var side := ray.orthogonal() * (.018 + .027 * (1.0 - t))
		draw_colored_polygon(PackedVector2Array([head, base + side, base - side]),
			Color(IVORY if i % 3 == 0 else color, opacity))
