extends Control

const UI = preload("res://native/interface.gd")
const NaiwaMotion = preload("res://native/naiwa_motion.gd")
const BACKDROP = preload("res://native/illustrations/bell_foundry.webp")
const RESERVOIR = preload("res://native/illustrations/reservoir.webp")
const KILN = preload("res://native/illustrations/kiln.webp")
const CAMP = preload("res://native/illustrations/camp.webp")
const ART := {
	"hero": preload("res://native/illustrations/hero.webp"),
	"sentry": preload("res://native/illustrations/sentry.webp"),
	"rust": preload("res://native/illustrations/rust.webp"),
	"thief": preload("res://native/illustrations/thief.webp"),
	"slime": preload("res://native/illustrations/slime.webp"),
	"fire_slime": preload("res://native/illustrations/fire_slime.webp"),
	"slime_pup_heavy": preload("res://native/illustrations/slime_pup_heavy.webp"),
	"slime_pup_quick": preload("res://native/illustrations/slime_pup_quick.webp"),
	"moss": preload("res://native/illustrations/moss.webp"),
	"elite": preload("res://native/illustrations/elite.webp"),
	"naiwa": NaiwaMotion.STAND,
	"molten": preload("res://native/illustrations/molten.webp"),
	"overseer": preload("res://native/illustrations/overseer.webp"),
	"miner": preload("res://native/illustrations/miner.webp"),
	"boss": preload("res://native/illustrations/boss.webp"),
	"slag_crawler": preload("res://native/illustrations/slag_crawler.webp"),
	"ash_hound": preload("res://native/illustrations/ash_hound.webp"),
	"iron_leech": preload("res://native/illustrations/iron_leech.webp"),
	"pressure_worker": preload("res://native/illustrations/pressure_worker.webp"),
	"forge_priest": preload("res://native/illustrations/forge_priest.webp"),
	"pit_foreman": preload("res://native/illustrations/pit_foreman.webp"),
	"rewind_clock": preload("res://native/illustrations/rewind_clock.webp"),
	"abyss_core": preload("res://native/illustrations/abyss_core.webp"),
}
signal vitals_changed(index: int, hp: int, block: int)
signal contact_sound(style: String)
const FX = preload("res://native/combat_fx.gd")
const Motion = preload("res://native/action_frames.gd")
const Idle = preload("res://native/idle_motion.gd")
const POSES := {
	"naiwa_brace": preload("res://native/illustrations/motion/naiwa/brace.webp"),
	"naiwa_rage": preload("res://native/illustrations/motion/naiwa/rage.webp"),
	"naiwa_hurt": preload("res://native/illustrations/motion/naiwa/hurt.webp"),
	"hero_attack": preload("res://native/illustrations/motion/hero_attack.webp"),
	"hero_hurt": preload("res://native/illustrations/motion/hero_hurt.webp"),
	"sentry_attack": preload("res://native/illustrations/motion/sentry_attack.webp"),
	"sentry_hurt": preload("res://native/illustrations/motion/sentry_hurt.webp"),
	"rust_attack": preload("res://native/illustrations/motion/rust_attack.webp"),
	"rust_hurt": preload("res://native/illustrations/motion/rust_hurt.webp"),
	"thief_attack": preload("res://native/illustrations/motion/thief_attack.webp"),
	"thief_hurt": preload("res://native/illustrations/motion/thief_hurt.webp"),
	"slime_attack": preload("res://native/illustrations/motion/slime_attack.webp"),
	"slime_hurt": preload("res://native/illustrations/motion/slime_hurt.webp"),
	"fire_slime_windup": preload("res://native/illustrations/motion/fire_slime_windup.webp"),
	"fire_slime_attack": preload("res://native/illustrations/motion/fire_slime_attack.webp"),
	"fire_slime_hurt": preload("res://native/illustrations/motion/fire_slime_hurt.webp"),
	"slime_pup_heavy_windup": preload("res://native/illustrations/motion/slime_pup_heavy_windup.webp"),
	"slime_pup_heavy_attack": preload("res://native/illustrations/motion/slime_pup_heavy_attack.webp"),
	"slime_pup_heavy_hurt": preload("res://native/illustrations/motion/slime_pup_heavy_hurt.webp"),
	"slime_pup_quick_windup": preload("res://native/illustrations/motion/slime_pup_quick_windup.webp"),
	"slime_pup_quick_attack": preload("res://native/illustrations/motion/slime_pup_quick_attack.webp"),
	"slime_pup_quick_hurt": preload("res://native/illustrations/motion/slime_pup_quick_hurt.webp"),
	"moss_attack": preload("res://native/illustrations/motion/moss_attack.webp"),
	"moss_hurt": preload("res://native/illustrations/motion/moss_hurt.webp"),
	"elite_attack": preload("res://native/illustrations/motion/elite_attack.webp"),
	"elite_hurt": preload("res://native/illustrations/motion/elite_hurt.webp"),
	"molten_attack": preload("res://native/illustrations/motion/molten_attack.webp"),
	"molten_hurt": preload("res://native/illustrations/motion/molten_hurt.webp"),
	"overseer_attack": preload("res://native/illustrations/motion/overseer_attack.webp"),
	"overseer_hurt": preload("res://native/illustrations/motion/overseer_hurt.webp"),
	"miner_attack": preload("res://native/illustrations/motion/miner_attack.webp"),
	"miner_hurt": preload("res://native/illustrations/motion/miner_hurt.webp"),
	"boss_attack": preload("res://native/illustrations/motion/boss_attack.webp"),
	"boss_hurt": preload("res://native/illustrations/motion/boss_hurt.webp"),
	"hero_windup": preload("res://native/illustrations/motion/hero_windup.webp"),
	"hero_thrust": preload("res://native/illustrations/motion/hero_thrust.webp"),
	"hero_guard": preload("res://native/illustrations/motion/hero_guard.webp"),
	"hero_cast": preload("res://native/illustrations/motion/hero_cast.webp"),
	"hero_recover": preload("res://native/illustrations/motion/hero_recover.webp"),
	"hero_step_in": preload("res://native/illustrations/motion/hero_step_in.webp"),
	"hero_swing_mid": preload("res://native/illustrations/motion/hero_swing_mid.webp"),
	"hero_swing_follow": preload("res://native/illustrations/motion/hero_swing_follow.webp"),
	"hero_thrust_step": preload("res://native/illustrations/motion/hero_thrust_step.webp"),
	"hero_hurt_settle": preload("res://native/illustrations/motion/hero_hurt_settle.webp"),
	"hero_guard_brace": preload("res://native/illustrations/motion/hero_guard_brace.webp"),
	"hero_cast_ready": preload("res://native/illustrations/motion/hero_cast_ready.webp"),
	"hero_cast_lower": preload("res://native/illustrations/motion/hero_cast_lower.webp"),
	"hero_roll_start": preload("res://native/illustrations/motion/hero_roll_start.webp"),
	"hero_roll_tuck": preload("res://native/illustrations/motion/hero_roll_tuck.webp"),
	"hero_roll_land": preload("res://native/illustrations/motion/hero_roll_land.webp"),
	"hero_roll_rise": preload("res://native/illustrations/motion/hero_roll_rise.webp"),
	"slag_crawler_windup": preload("res://native/illustrations/motion/slag_crawler_windup.webp"),
	"slag_crawler_attack": preload("res://native/illustrations/motion/slag_crawler_attack.webp"),
	"slag_crawler_hurt": preload("res://native/illustrations/motion/slag_crawler_hurt.webp"),
	"ash_hound_windup": preload("res://native/illustrations/motion/ash_hound_windup.webp"),
	"ash_hound_attack": preload("res://native/illustrations/motion/ash_hound_attack.webp"),
	"ash_hound_hurt": preload("res://native/illustrations/motion/ash_hound_hurt.webp"),
	"iron_leech_windup": preload("res://native/illustrations/motion/iron_leech_windup.webp"),
	"iron_leech_attack": preload("res://native/illustrations/motion/iron_leech_attack.webp"),
	"iron_leech_hurt": preload("res://native/illustrations/motion/iron_leech_hurt.webp"),
	"pressure_worker_windup": preload("res://native/illustrations/motion/pressure_worker_windup.webp"),
	"pressure_worker_attack": preload("res://native/illustrations/motion/pressure_worker_attack.webp"),
	"pressure_worker_hurt": preload("res://native/illustrations/motion/pressure_worker_hurt.webp"),
	"forge_priest_windup": preload("res://native/illustrations/motion/forge_priest_windup.webp"),
	"forge_priest_attack": preload("res://native/illustrations/motion/forge_priest_attack.webp"),
	"forge_priest_hurt": preload("res://native/illustrations/motion/forge_priest_hurt.webp"),
	"pit_foreman_windup": preload("res://native/illustrations/motion/pit_foreman_windup.webp"),
	"pit_foreman_attack": preload("res://native/illustrations/motion/pit_foreman_attack.webp"),
	"pit_foreman_hurt": preload("res://native/illustrations/motion/pit_foreman_hurt.webp"),
	"rewind_clock_windup": preload("res://native/illustrations/motion/rewind_clock_windup.webp"),
	"rewind_clock_attack": preload("res://native/illustrations/motion/rewind_clock_attack.webp"),
	"rewind_clock_hurt": preload("res://native/illustrations/motion/rewind_clock_hurt.webp"),
	"abyss_core_windup": preload("res://native/illustrations/motion/abyss_core_windup.webp"),
	"abyss_core_attack": preload("res://native/illustrations/motion/abyss_core_attack.webp"),
	"abyss_core_hurt": preload("res://native/illustrations/motion/abyss_core_hurt.webp"),
}
const HERO_POSE_LAYOUT := {
	"step_in": Vector2(.96, .52), "swing_mid": Vector2(1.02, .46), "swing_follow": Vector2(.87, .48),
	"thrust_step": Vector2(.87, .48), "hurt_settle": Vector2(.93, .52), "guard_brace": Vector2(.91, .51),
	"cast_ready": Vector2(.98, .49), "cast_lower": Vector2(.99, .49),
	"roll_start": Vector2(.77, .48), "roll_tuck": Vector2(.72, .5),
	"roll_land": Vector2(.79, .49), "roll_rise": Vector2(.99, .50),
}
const INK := Color("171823")
const EMBER := Color("ffac62")
const WARD := Color("aee4da")
const SCENE_PAD := 20.0
const FLOOR_INSET := 18.0

var crew: Dictionary = {}
var signature: Array = []
var elapsed := 0.0
var backdrop: Texture2D = BACKDROP
var world: Node2D
var shake_power := 0.0
var shake_clock := 0.0
var freeze_until := 0.0
var hud_clearance := 55.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	world = Node2D.new()
	add_child(world)
	resized.connect(arrange)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func shake(power: float) -> void:
	shake_power = maxf(shake_power, power)


func hitstop(seconds: float) -> void:
	freeze_until = maxf(freeze_until, Time.get_ticks_msec() / 1000.0 + seconds)
	Engine.time_scale = 0.08


func ghost(index: int, tint: Color = Color(1.0, .84, .66, .16)) -> void:
	var actor: Dictionary = crew[index]
	var sprite: Sprite2D = actor.sprite
	if not sprite.is_visible_in_tree():
		return
	var echo := Sprite2D.new()
	echo.texture = sprite.texture
	echo.centered = false
	echo.offset = sprite.offset
	echo.z_index = -1
	world.add_child(echo)
	echo.global_transform = sprite.global_transform
	echo.modulate = tint
	var fade := echo.create_tween()
	fade.tween_property(echo, "modulate:a", 0.0, .16)
	fade.tween_callback(echo.queue_free)


func cast_fight(fight: Dictionary) -> void:
	backdrop = location_art(fight.get("arena", fight.node))
	var ids: Array = fight.enemies.map(func(e: Dictionary) -> String: return e.id)
	if ids != signature:
		for actor: Dictionary in crew.values():
			world.remove_child(actor.rig)
			actor.rig.queue_free()
		crew.clear()
		signature = ids
		spawn(-1, "hero")
		for i in ids.size():
			spawn(i, ids[i])
		arrange()
	for enemy: Dictionary in fight.enemies:
		var actor: Dictionary = crew[enemy.index]
		var rig: Node2D = actor.rig
		if enemy.hp > 0 and not rig.visible:
			rig.position = actor.at
			rig.rotation = 0.0
			rig.modulate.a = 1.0
			actor.acting = false
			actor.idle_weight = 0.0
			set_pose(enemy.index, "idle")
			apply_actor_pose(actor)
		rig.visible = enemy.hp > 0


static func location_art(room: String) -> Texture2D:
	match room:
		"tunnel", "pool", "shaft": return RESERVOIR
		"vent", "core", "abyss": return KILN
		_: return BACKDROP


func spawn(index: int, id: String) -> void:
	var rig := Node2D.new()
	world.add_child(rig)
	var sprite := Sprite2D.new()
	sprite.texture = ART[id]
	sprite.centered = false
	sprite.offset = Vector2(-sprite.texture.get_width() * 0.5, -sprite.texture.get_height())
	var profile: Dictionary = Idle.PROFILES[id]
	sprite.material = Idle.make_material(profile)
	(sprite.material as ShaderMaterial).set_shader_parameter("rim_dir",
		Vector2(.62, -.78) if index < 0 else Vector2(-.62, -.78))
	rig.add_child(sprite)
	crew[index] = {"id": id, "rig": rig, "sprite": sprite, "height": 0.0, "at": Vector2.ZERO,
		"pose": "idle", "following": "", "pose_box": Rect2(), "acting": false,
		"idle_phase": fposmod(.55 + (index + 1) * 1.63, TAU), "idle_weight": 0.0,
		"idle_profile": profile, "idle_pivot": Vector2.ZERO, "idle_offset_y": 0.0,
		"spin": 0.0, "unit": 1.0, "ghost_at": Vector2.ZERO, "core_exposed": false}


func arrange() -> void:
	var multiple := signature.size() > 1
	var trio := signature.size() == 3
	for i: int in crew:
		var actor: Dictionary = crew[i]
		var x := 0.245 if i < 0 else (0.748 if not multiple else 0.60 + i * 0.24)
		if trio:
			x = .205 if i < 0 else .49 + i * .195
		var feet := Vector2(size.x * x, size.y - hud_clearance - (4 if i == 1 else 0))
		var height_ratio := 0.70
		match actor.id:
			"boss": height_ratio = 0.77
			"abyss_core": height_ratio = 0.81
			"slime", "moss", "slag_crawler": height_ratio = 0.46
			"fire_slime": height_ratio = 0.60
			"slime_pup_heavy": height_ratio = 0.38
			"slime_pup_quick": height_ratio = 0.32
			"thief", "miner", "ash_hound": height_ratio = 0.60
			"elite", "molten", "pit_foreman", "rewind_clock": height_ratio = 0.73
			"iron_leech": height_ratio = 0.48
			"pressure_worker": height_ratio = 0.66
			"forge_priest": height_ratio = 0.75
		var image_size: Vector2 = ART[actor.id].get_size()
		var width_limit := size.x * (0.245 if multiple and i >= 0 else 0.38)
		if trio and i >= 0:
			width_limit = size.x * (.205 if actor.id == "fire_slime" else .162)
		var height_limit := minf(size.y * height_ratio, maxf(56.0, feet.y - 52.0))
		var factor := minf(width_limit / image_size.x, height_limit / image_size.y)
		actor.height = image_size.y * factor
		var idle_box := drawing_box(actor, "idle", ART[actor.id])
		var anchor: Vector2 = actor.idle_profile.pivot
		actor.idle_pivot = (idle_box.position + idle_box.size * anchor) * float(actor.height)
		actor.rig.position += feet - actor.at
		actor.at = feet
		set_pose(i, actor.pose)
		apply_actor_pose(actor)
	queue_redraw()


func marker(index: int, above: bool) -> Vector2:
	if not crew.has(index):
		return Vector2.ZERO
	var actor: Dictionary = crew[index]
	return actor.at + world.position - Vector2(0, actor.height + 8.0 if above else 0.0)


func actor_width(index: int) -> float:
	if not crew.has(index):
		return 0
	var sprite: Sprite2D = crew[index].sprite
	return sprite.texture.get_width() * float(crew[index].unit)


func _process(delta: float) -> void:
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() / 1000.0 >= freeze_until:
		Engine.time_scale = 1.0
	if not is_visible_in_tree():
		return
	elapsed += delta
	shake_clock += delta
	shake_power = move_toward(shake_power, 0.0, delta * 46.0)
	world.position = Vector2(sin(shake_clock * 83.0), cos(shake_clock * 61.0)) * shake_power \
		if shake_power > 0.15 else Vector2.ZERO
	for actor: Dictionary in crew.values():
		if not actor.rig.visible:
			continue
		var resting: bool = not actor.acting and actor.pose == "idle"
		actor.idle_weight = move_toward(actor.idle_weight, 1.0 if resting else 0.0, delta * (5.0 if resting else 9.0))
		if resting:
			actor.idle_phase = fposmod(actor.idle_phase + delta * TAU / actor.idle_profile.period, TAU)
			if actor.id == "naiwa":
				actor.sprite.texture = NaiwaMotion.idle_frame(elapsed)
		apply_actor_pose(actor)
	queue_redraw()


func apply_actor_pose(actor: Dictionary) -> void:
	var sprite: Sprite2D = actor.sprite
	var profile: Dictionary = actor.idle_profile
	var weight := smoothstep(0.0, 1.0, actor.idle_weight)
	var angle := Idle.sway_angle(profile, actor.idle_phase) * weight
	# Never let a standing rig lift off its ground anchor: idle hover is negative
	# (upwards), so clamp it away and keep every profile planted.
	actor.idle_offset_y = maxf(0.0, Idle.hover_offset(profile, actor.idle_phase) * float(actor.height) * weight)
	var pivot: Vector2 = actor.idle_pivot
	var spin_center := Vector2(.012, -.34) * float(actor.height)
	var spin_offset := spin_center - spin_center.rotated(actor.spin)
	sprite.position = pivot - pivot.rotated(angle) + spin_offset.rotated(angle) + Vector2(0, actor.idle_offset_y)
	sprite.rotation = angle + actor.spin
	var breath: float = float(profile.get("breath", .012)) * sin(actor.idle_phase * 2.0 + .6) * weight
	sprite.scale = Vector2(1.0 - breath * .5, 1.0 + breath) * float(actor.unit)
	if profile.has("glow_gain"):
		var light: float = Idle.ember_pulse(actor.idle_phase) * profile.glow_gain * weight
		(sprite.material as ShaderMaterial).set_shader_parameter("ember_light", light)
	if actor.get("core_exposed", false):
		var pulse := .5 + .5 * sin(elapsed * 4.2)
		var shader := sprite.material as ShaderMaterial
		shader.set_shader_parameter("rim_color", WARD)
		shader.set_shader_parameter("rim_strength", .72 + pulse * .38)
		shader.set_shader_parameter("ember_light", .22 + pulse * .38)


func expose_core(index: int) -> void:
	var actor: Dictionary = crew[index]
	actor["core_exposed"] = true
	var shader := actor.sprite.material as ShaderMaterial
	shader.set_shader_parameter("rim_color", Color("97ecdd"))
	shader.set_shader_parameter("rim_strength", .95)
	shader.set_shader_parameter("shade_strength", .24)


func backdrop_region() -> Rect2:
	var tex_size := backdrop.get_size()
	var zoom := maxf(size.x / tex_size.x, size.y / tex_size.y)
	var crop := size / zoom
	var floor_edge := .765
	if backdrop == RESERVOIR:
		floor_edge = .852
	elif backdrop == KILN:
		floor_edge = .804
	# Keep a strip of the painted floor behind the characters' contact shadows.
	var floor_depth := tex_size.y * (1.0 - floor_edge)
	var screen_depth := hud_clearance + FLOOR_INSET + SCENE_PAD
	var maximum_height := floor_depth * (size.y + SCENE_PAD * 2.0) / screen_depth
	crop *= minf(1.0, maximum_height / crop.y)
	return Rect2(Vector2((tex_size.x - crop.x) * .5, tex_size.y - crop.y), crop)


func _draw() -> void:
	if size.x < 1 or size.y < 1:
		return
	var pad := Vector2.ONE * SCENE_PAD
	draw_set_transform(world.position)
	draw_texture_rect_region(backdrop, Rect2(-pad, size + pad * 2.0), backdrop_region(), Color("bec3ce"))
	for actor: Dictionary in crew.values():
		if actor.rig.visible:
			var feet: Vector2 = actor.at
			feet.x = actor.rig.position.x
			var lift: float = maxf(0.0, feet.y - actor.rig.position.y - actor.idle_offset_y)
			var radius: float = actor.height * .34 * clampf(1.0 - lift / 110.0, .74, 1.0)
			draw_set_transform(feet + world.position, 0, Vector2(1.0, 0.13))
			if actor.get("core_exposed", false):
				var pulse := .5 + .5 * sin(elapsed * 3.6 + actor.idle_phase)
				draw_circle(Vector2.ZERO, radius * (1.12 + pulse * .18), Color(WARD, .05 + pulse * .05))
				draw_arc(Vector2.ZERO, radius * (1.12 + pulse * .18), 0.0, TAU, 48,
					Color(WARD, .28 + pulse * .30), .035, true)
			draw_circle(Vector2.ZERO, radius, Color(0.14, .125, .165, clampf(.8 - lift * .013, .48, .8)))
			draw_set_transform(world.position)
	for i in 26:
		var t := fposmod(elapsed * (0.08 + (i % 3) * 0.012) + i * 0.267, 1.0)
		var pos := Vector2(fposmod(i * 177.9 + t * 12.0, size.x), size.y * (0.84 - t * 0.70))
		var color := Color(EMBER, 0.58 * sin(t * PI))
		if i % 4 == 0:
			draw_circle(pos, 1.8 + 1.2 * sin(t * PI), Color(EMBER, 0.34 * sin(t * PI)))
		else:
			draw_line(pos, pos + Vector2(1, -2.5), color, 1.4, true)
	for i in 14:
		var drift := fposmod(elapsed * (0.035 + (i % 4) * 0.006) + i * 0.371, 1.0)
		var mote := Vector2(fposmod(i * 293.3 + drift * 46.0, size.x), size.y * (0.30 + 0.52 * fposmod(i * 0.618, 1.0)))
		draw_circle(mote, 1.2 + (i % 3) * .5, Color(0.86, 0.84, 0.82, 0.16 * sin(drift * PI)))
	draw_set_transform(Vector2.ZERO)


func pose_art(id: String, pose: String) -> Texture2D:
	var key := id + "_" + pose
	return Motion.ART.get(key, POSES.get(key, ART[id]))


func drawing_box(actor: Dictionary, pose: String, frame: Texture2D) -> Rect2:
	var idle: Texture2D = ART[actor.id]
	var bounds := frame.get_size()
	var ratio := clampf(sqrt((bounds.y / bounds.x) * idle.get_width() / idle.get_height()), .77, 1.10)
	var layout := Vector2(ratio, .5)
	if actor.id == "hero":
		layout = Motion.HERO_LAYOUT.get(pose, HERO_POSE_LAYOUT.get(pose, layout))
	else:
		layout = Motion.ENEMY_LAYOUT.get(actor.id + "_" + pose, layout)
	var dimensions := bounds * layout.x / bounds.y
	return Rect2(-dimensions * Vector2(layout.y, 1.0), dimensions)


func set_pose(index: int, pose: String) -> void:
	var actor: Dictionary = crew[index]
	var sprite: Sprite2D = actor.sprite
	var frame := pose_art(actor.id, pose)
	var box := drawing_box(actor, pose, frame)
	actor.pose = pose
	actor.following = ""
	actor.pose_box = box
	sprite.texture = frame
	var unit := box.size.y / frame.get_height()
	sprite.offset = box.position / unit
	actor.unit = actor.height * unit
	sprite.scale = Vector2.ONE * float(actor.unit)
	var shader := sprite.material as ShaderMaterial
	shader.set_shader_parameter("pose_mix", 0.0)
	shader.set_shader_parameter("units_per_pixel", unit)


func shader_rect(box: Rect2) -> Vector4:
	return Vector4(box.position.x, box.position.y, box.size.x, box.size.y)


func sample_pose(frame: float, index: int, poses: Array) -> void:
	var actor: Dictionary = crew[index]
	var key := 0
	while key + 1 < poses.size() and frame >= poses[key + 1][0]:
		key += 1
	var current: String = poses[key][1]
	if actor.pose != current:
		set_pose(index, current)
	var shader := actor.sprite.material as ShaderMaterial
	if key == poses.size() - 1 or current == poses[key + 1][1]:
		shader.set_shader_parameter("pose_mix", 0.0)
		return
	var following: String = poses[key + 1][1]
	if actor.following != following:
		var art := pose_art(actor.id, following)
		var next_box := drawing_box(actor, following, art)
		var box: Rect2 = actor.pose_box
		shader.set_shader_parameter("following", art)
		shader.set_shader_parameter("current_box", shader_rect(box))
		shader.set_shader_parameter("following_box", shader_rect(next_box))
		shader.set_shader_parameter("blend_canvas", shader_rect(box.merge(next_box).grow(.16)))
		shader.set_shader_parameter("current_landmarks", Motion.landmarks(actor.id, current, box))
		shader.set_shader_parameter("following_landmarks", Motion.landmarks(actor.id, following, next_box))
		actor.following = following
	var fraction := inverse_lerp(float(poses[key][0]), float(poses[key + 1][0]), frame)
	# Hold each drawing, then morph quickly so the silhouette never smears for long.
	shader.set_shader_parameter("pose_mix", smoothstep(.2, .8, fraction))


func sample_path(frame: float, index: int, path: Array) -> void:
	var actor: Dictionary = crew[index]
	var rig: Node2D = actor.rig
	var key := 0
	while key + 2 < path.size() and frame > path[key + 1][0]:
		key += 1
	var a: Vector3 = path[key][1]
	var b: Vector3 = path[key + 1][1]
	var start: float = path[key][0]
	var finish: float = path[key + 1][0]
	var before: Array = path[maxi(0, key - 1)]
	var after: Array = path[mini(key + 2, path.size() - 1)]
	var point := a.cubic_interpolate_in_time(b, before[1], after[1],
		clampf(inverse_lerp(start, finish, frame), 0.0, 1.0), finish - start,
		before[0] - start, after[0] - start)
	rig.position = actor.at + Vector2(point.x, point.y)
	rig.rotation = point.z
	if actor.pose != "idle" and rig.position.distance_to(actor.ghost_at) > maxf(24.0, float(actor.height) * .22):
		actor.ghost_at = rig.position
		ghost(index)


func schedule_motion(tween: Tween, index: int, poses: Array, path: Array = []) -> void:
	var frames: float = poses[-1][0]
	var duration := frames * Motion.FRAME_TIME
	crew[index].acting = true
	crew[index].ghost_at = crew[index].rig.position
	tween.set_parallel(true)
	sample_pose(0.0, index, poses)
	tween.tween_method(sample_pose.bind(index, poses), 0.0, frames, duration)
	if not path.is_empty():
		tween.tween_method(sample_path.bind(index, path), 0.0, frames, duration)


func chest(index: int) -> Vector2:
	var actor: Dictionary = crew[index]
	return actor.rig.position + Vector2(0, actor.idle_offset_y - actor.height * .52)


func effect(index: int, style: String, direction: float = 1.0) -> void:
	emit_effect(chest(index), style, direction, clampf(crew[index].height * .34, 40, 86))


func emit_effect(point: Vector2, style: String, direction: float, radius: float, duration: float = .43) -> void:
	var burst := FX.new()
	burst.position = point
	burst.direction = direction
	burst.radius = radius
	burst.style = style
	burst.duration = duration
	burst.z_index = 3
	world.add_child(burst)


func float_text(index: int, words: String, color: Color) -> void:
	# Floating labels live under a Node2D, so they must set the embedded UI font explicitly.
	var label := UI.label(words, 25, color)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 7)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 5
	world.add_child(label)
	label.size = label.get_minimum_size()
	label.pivot_offset = label.size * .5
	label.position = chest(index) - Vector2(label.size.x * .5, crew[index].height * .32)
	label.scale = Vector2(1.45, 1.45)
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "scale", Vector2.ONE, .2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position:y", label.position.y - 24, .48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, .18).set_delay(.32)
	tween.chain().tween_callback(label.queue_free)


func show_vitals(index: int, event: Dictionary) -> void:
	if event.has("hp"):
		vitals_changed.emit(index, event.hp, event.block)


func receive(index: int, damage: int, style: String, direction: float, event: Dictionary, cue: String = "") -> void:
	var actor: Dictionary = crew[index]
	var rig: Node2D = actor.rig
	if event.get("dodged", false):
		contact_sound.emit("dodge")
		float_text(index, "闪避", WARD)
		var dodge := rig.create_tween()
		schedule_motion(dodge, index, [[0.0, "idle"], [5.5, "idle"]],
			[[0.0, Vector3.ZERO], [2.15, Vector3(direction * 18, -4, 0)], [5.5, Vector3.ZERO]])
		await dodge.finished
		actor.acting = false
		return
	var kind := str(event.get("kind", ""))
	var guarded: bool = damage == 0 and event.get("blocked", 0) > 0
	var color := WARD if guarded else EMBER
	effect(index, "block" if guarded else style, direction)
	if damage > 0:
		emit_effect(chest(index), "impact", direction, clampf(crew[index].height * .30, 34, 78), .30)
		shake(clampf(1.6 + damage * .32, 2.0, 9.5))
		hitstop(clampf(.018 + damage * .0022, .02, .07))
	else:
		shake(1.4)
	var impact_cue := cue if not cue.is_empty() else style
	if guarded and (cue.is_empty() or kind in ["swing", "strike", "counter"]):
		impact_cue = "block_perfect"
	contact_sound.emit(impact_cue)
	if damage > 0 and impact_cue != "self_loss":
		contact_sound.emit("hurt_player" if index == -1 else "hurt_enemy")
	show_vitals(index, event)
	if kind == "poison":
		emit_effect(chest(index), "poison_bubbles", 1.0, clampf(crew[index].height * .58, 46, 130), .95)
	elif kind in ["burn", "player_burn"]:
		emit_effect(chest(index), "burn_flames", 1.0, clampf(crew[index].height * .56, 46, 130), .85)
	var words := "格挡" if guarded else ("−%d" % damage if damage else "无伤")
	if kind == "barbs" and damage > 0:
		words = "倒刺 " + words
	if event.get("blocked", 0) > 0 and damage > 0:
		words += "  挡 %d" % event.blocked
	float_text(index, words, color)

	var stopped: bool = index >= 0 and damage > 0 and event.get("hp", 1) == 0
	var poses: Array = [[0.0, "idle"], [7.4, "idle"]]
	if index == -1:
		poses = Motion.HURT if damage > 0 else Motion.BLOCK
	elif damage > 0:
		poses = [[0.0, "idle"], [1.55, "hurt"], [3.4, "hurt"], [7.4, "idle"]]
		if stopped:
			poses = [[0.0, "idle"], [1.55, "hurt"], [4.9, "hurt"]]
	var strength := 0.32 if guarded else clampf(.70 + damage / 22.0, .70, 1.60)
	var shader := actor.sprite.material as ShaderMaterial
	var flash := .38 if guarded else .76
	shader.set_shader_parameter("ink", color)
	shader.set_shader_parameter("flash", flash)
	var end: float = poses[-1][0]
	var kick := Vector3(direction * 25.0, -6.5, direction * .14) * strength
	var path := [[0.0, Vector3.ZERO], [2.15, kick], [3.55, kick * .85]]
	if stopped:
		path.append([end, kick * .72])
	else:
		path.append([end - 1.3, kick * -.075])
		path.append([end, Vector3.ZERO])
	var reel := rig.create_tween()
	schedule_motion(reel, index, poses, path)
	reel.tween_method(func(progress: float) -> void:
		shader.set_shader_parameter("flash", flash * (1.0 - progress) * (1.0 - progress)),
		0.0, 1.0, end * Motion.FRAME_TIME)
	await reel.finished
	actor.acting = false


func card_style(event: Dictionary) -> String:
	var card: Dictionary = event.card
	if card.get("splash", 0) or event.id == "powder":
		return "burst"
	if card.get("burn", 0) or card.get("oiled", false) or card.get("fuel", false) or event.id == "oil":
		return "fire"
	if card.get("poison_hit", false) or card.get("poison_blast", 0) or card.get("poison", 0):
		return "poison"
	if card.get("pierce", false) or event.id in ["thrust", "breach", "rope"] or card.name == "缚身刺":
		return "thrust"
	if event.id == "bash" or card.name == "石壁撞击":
		return "bash"
	return "heavy" if card.get("damage", 0) >= 10 or event.id == "wood" else "slash"


func enemy_style(id: String) -> String:
	match id:
		"boss", "abyss_core", "slime", "fire_slime", "slag_crawler", "forge_priest": return "fire"
		"molten", "elite", "sentry", "pressure_worker", "pit_foreman", "rewind_clock": return "heavy"
		"rust": return "bash"
		"thief", "moss", "overseer", "iron_leech": return "thrust"
		"ash_hound": return "slash"
		_: return "slash"


func card_hit_cue(card: Dictionary, event_id: String = "") -> String:
	var id := str(card.get("id", ""))
	var recipe := str(card.get("recipe_id", id))
	var title := str(card.get("name", ""))
	if id == "lightning" or event_id == "lightning":
		return "hit_thunder"
	if id == "bash" or recipe in ["L2_heavy_bash", "L2_slash_bash", "L2_b2_guard"] or title in ["盾斩", "剑盾"]:
		return "hit_shield"
	if id == "execute" or recipe in ["L2_execute_iron", "L2_execute_poison", "L2_heavy_execute"]:
		return "execute"
	if id == "heavy" or recipe.begins_with("L2_heavy") or recipe == "B2_wood2_stone2":
		if recipe.contains("wood") or title == "木槌" or title == "攻城槌":
			return "hit_hammer_wood" if title == "木槌" else "hit_hammer_iron"
		if recipe.contains("stone") or title == "石锤":
			return "hit_hammer_stone"
		if recipe.contains("iron"):
			return "hit_hammer_iron"
		return "hit_heavy"
	if (recipe.contains("combo") or id == "combo") and (recipe.contains("wood") or title == "连棍"):
		return "hit_hammer_wood"
	if recipe.contains("stone") and int(card.get("damage", 0)) >= 8:
		return "hit_hammer_stone"
	if card.get("pierce", false) or id in ["thrust", "venom", "breach"] \
			or event_id in ["thrust", "breach"] \
			or title in ["突刺", "毒针", "长枪", "铁尖", "雷针", "透甲刺", "穿刺斩", "寻隙", "毒矛"]:
		return "hit_thrust"
	if int(card.get("hits", 1)) > 1 and int(card.get("damage", 0)) < 10:
		return "hit_thrust"
	if int(card.get("damage", 0)) >= 15:
		return "hit_heavy"
	return "hit_slash"


func card_element_cue(card: Dictionary, event_id: String = "") -> String:
	if str(card.get("id", "")) == "lightning" or event_id == "lightning":
		return ""
	if int(card.get("burn", 0)) > 0 or card.get("oil_burn_double", false):
		return "elem_fire"
	if card.get("greasy", false) or int(card.get("oil", 0)) > 0:
		return "elem_oil"
	if int(card.get("poison", 0)) > 0 or int(card.get("poison_blast", 0)) > 0 or int(card.get("poison_bonus", 0)) > 0:
		return "elem_poison"
	if card.get("chain", false) and int(card.get("chain_status", 0)) == 0:
		return "elem_shock"
	return ""


func card_launch_cue(card: Dictionary) -> String:
	var recipe := str(card.get("recipe_id", card.get("id", "")))
	var title := str(card.get("name", ""))
	if recipe == "LL_wood_leather_rope" or title == "长弓":
		return "bow_release"
	if recipe == "L2_stone_rope" or title == "投石索":
		return "sling_release"
	if recipe in ["L2_powder_rope", "LL_powder_powder_rope"] or title == "引线" or title == "爆破索":
		return "fuse_burn"
	if card.get("area", false) and int(card.get("damage", 0)) > 0:
		return "whoosh_wide"
	return ""


func followup_cue(event: Dictionary) -> String:
	var card: Dictionary = event.get("card", {})
	if event.kind in ["splash", "barbs"] and (str(event.get("id", "")) == "lightning" or str(card.get("id", "")) == "lightning"):
		return "silent"
	return {
		"splash": "hit_splash", "burn": "dot_burn", "poison": "dot_poison",
		"chain": "chain_zap", "barbs": "thorns_tick",
	}.get(event.kind, "")


func enemy_action_cue(id: String, action: String) -> String:
	match id:
		"sentry":
			return "enemy_wood_shield"
		"rust", "molten":
			return "enemy_rust_iron"
		"thief":
			return "enemy_thief_sand" if action == "撒沙" else "enemy_thief_blade"
		"slime":
			return "enemy_slime_ignite" if action == "油溅" else "enemy_slime_soft"
		"slime_pup_heavy", "slime_pup_quick":
			return "enemy_slime_soft"
		"fire_slime":
			if action == "喷火":
				return "enemy_fire_spray"
			if action == "吐焰":
				return "enemy_fire_breath"
			return "enemy_fire_body"
		"moss", "slag_crawler":
			return "enemy_crawler"
		"elite", "miner", "pit_foreman", "overseer":
			return "enemy_hammer_heavy"
		"ash_hound":
			return "enemy_hound_roar" if action == "威慑低吼" else "enemy_hound_bite"
		"iron_leech":
			return "enemy_leech_acid" if action == "酸液侵蚀" else "enemy_leech_pierce"
		"pressure_worker":
			return "enemy_pressure_valve"
		"forge_priest":
			return "enemy_priest_flame"
		"boss":
			match action:
				"双炉锤": return "boss_furnace_hammer"
				"熔渣喷口", "熔渣喷吐": return "boss_slag_vent"
				"过载喷发": return "boss_overload"
				_: return "enemy_hammer_heavy"
		"abyss_core":
			match action:
				"过压增压": return "abyss_charge"
				"紧急泄压": return "abyss_release"
				"超压喷发": return "abyss_overpressure"
				"连锁重锤": return "abyss_chain_hammer"
				"熔核喷射": return "enemy_fire_spray"
				_: return "enemy_hammer_heavy"
		"rewind_clock":
			if action == "钟摆重击":
				return "enemy_hammer_heavy"
			if action == "齿轮三连":
				return "enemy_crawler"
			return "enemy_pressure_valve"
		_:
			return "hit_slash"


func enemy_disrupt_cue(kind: String) -> String:
	match kind:
		"steal", "steal_supply":
			return "enemy_steal"
		"crush":
			return "enemy_crush"
		"slag":
			return "enemy_slag_fill"
		"scorch", "area":
			return "boss_slag_vent"
		_:
			return "enemy_crush"


func cast_bolt(start: Vector2, finish: Vector2, duration: float) -> void:
	var bolt := Node2D.new()
	bolt.position = start
	bolt.rotation = (finish - start).angle()
	bolt.z_index = 2
	world.add_child(bolt)
	for i in 3:
		var flame := Polygon2D.new()
		var offset := Vector2(-i * 3, (i - 1) * 5)
		flame.polygon = PackedVector2Array([offset + Vector2(-58 + i * 9, -4), offset + Vector2(8, -8 + i),
			offset + Vector2(20, 0), offset + Vector2(6, 8 - i), offset + Vector2(-23, 4)])
		flame.color = [Color("a64434"), Color("ff9939"), Color("ffdf87")][i]
		bolt.add_child(flame)
	var flight := bolt.create_tween()
	flight.tween_property(bolt, "position", finish, duration)
	await flight.finished
	bolt.queue_free()


func strike(attacker: int, target: int, damage: int, style: String = "slash", event: Dictionary = {},
		override_cue: String = "") -> void:
	var actor: Dictionary = crew[attacker]
	var rig: Node2D = actor.rig
	var direction := signf(crew[target].at.x - actor.at.x)
	var ranged := style in ["fire", "burst"]
	var heavy := style in ["heavy", "bash"]
	var action_name := str(event.get("action", ""))
	var contact_cue := override_cue
	var launch_cue := ""
	if contact_cue.is_empty():
		if attacker >= 0:
			contact_cue = enemy_action_cue(crew[attacker].id, action_name)
			if action_name.contains("蓄") or action_name.contains("增压") or action_name.contains("架锤"):
				contact_sound.emit("windup_charge")
		else:
			var card: Dictionary = event.get("card", {})
			contact_cue = card_hit_cue(card, str(event.get("id", "")))
			launch_cue = card_launch_cue(card)
	if not launch_cue.is_empty():
		contact_sound.emit(launch_cue)
	var clip := Motion.strike_clip(style, actor.id)
	var end: float = clip.poses[-1][0]
	var release: float = clip.release
	var stride_ratio := .04 if ranged else (.105 if heavy else .08)
	var stride := clampf(actor.height * stride_ratio, 6.0, 26.0)
	var tilt := .085 if event.get("hit_index", 0) % 2 == 1 else .13
	var travel := Vector3(direction * stride, -1.5 if ranged else -3.0, direction * tilt)
	var load := Vector3(-direction * stride * .42, 2.0, -direction * .058)
	var arrival := .96 if ranged else .88
	var path := [
		[0.0, Vector3.ZERO], [clip.load, load],
		[release - 1.05, travel * .54], [release, travel * arrival],
		[release + 1.2, travel], [end - 1.25, travel * .08], [end, Vector3.ZERO],
	]
	rig.z_index = 1
	var motion := rig.create_tween()
	schedule_motion(motion, attacker, clip.poses, path)
	var cue := rig.create_tween()
	cue.tween_interval(release * Motion.FRAME_TIME)
	await cue.finished
	if ranged:
		await cast_bolt(chest(attacker) + Vector2(direction * actor.height * .30, -actor.height * .07),
			chest(target), (clip.contact - release) * Motion.FRAME_TIME)
	else:
		var sprite: Sprite2D = actor.sprite
		var weapon := Motion.landmarks(actor.id, actor.pose, actor.pose_box)[4] * float(actor.height)
		var tip := rig.transform * (sprite.transform * (weapon / sprite.scale))
		var wake := "jab_wake" if style == "thrust" else "swing_wake"
		emit_effect(tip, wake, direction, clampf(actor.height * .19, 22, 46), .16)
		if heavy:
			emit_effect(actor.at + Vector2(direction * actor.height * .16, -4.0), "dust", direction,
				clampf(actor.height * .30, 30, 62), .46)
	if event.get("kind", "") == "burn_cast":
		effect(target, "burn", direction)
		contact_sound.emit("enemy_fire_breath")
		float_text(target, "灼烧 +%d" % event.amount, EMBER)
	else:
		await receive(target, damage, style, direction, event, contact_cue)
		var element := card_element_cue(event.get("card", {}), str(event.get("id", ""))) if attacker < 0 else ""
		if not element.is_empty():
			await get_tree().create_timer(.045).timeout
			contact_sound.emit(element)
	if motion.is_running():
		await motion.finished
	rig.z_index = 0
	actor.acting = false


func ward(event: Dictionary) -> void:
	effect(-1, "guard")
	float_text(-1, "+%d 格挡" % event.gain, WARD)
	show_vitals(-1, event)


func naiwa_attack(event: Dictionary) -> void:
	var index: int = event.enemy
	var actor: Dictionary = crew[index]
	var rig: Node2D = actor.rig
	var sprite: Sprite2D = actor.sprite
	var frames := NaiwaMotion.laugh_frames()
	var frame_count := frames.size()
	actor.acting = true
	set_pose(index, "attack")
	sprite.texture = frames[0]
	var reel := rig.create_tween()
	reel.tween_method(func(frame: float) -> void:
		sprite.texture = frames[mini(int(frame), frame_count - 1)],
		0.0, float(frame_count), frame_count / NaiwaMotion.FPS)
	await get_tree().create_timer(NaiwaMotion.LAUGH_RELEASE, false).timeout
	contact_sound.emit("enemy_naiwa_laugh")
	var direction := signf(crew[-1].at.x - actor.at.x)
	var mouth := rig.position + Vector2(direction * .045, -.89) * float(actor.height)
	await cast_soundwave(mouth, chest(-1))
	await receive(-1, event.damage, "soundwave_hit", direction, event, "hit_heavy")
	if reel.is_running():
		await reel.finished
	var recovery := rig.create_tween()
	schedule_motion(recovery, index, [[0.0, "attack"], [4.0, "idle"]])
	await recovery.finished
	actor.acting = false


func cast_soundwave(start: Vector2, finish: Vector2) -> void:
	var wave := FX.new()
	wave.style = "soundwave"
	wave.position = start
	wave.rotation = (finish - start).angle()
	wave.radius = 63.0
	wave.duration = .40
	wave.z_index = 3
	world.add_child(wave)
	var flight := wave.create_tween()
	flight.tween_property(wave, "position", finish, .31)
	await flight.finished
	wave.queue_free()


func guard_action(event: Dictionary) -> void:
	var hero: Dictionary = crew[-1]
	var rig: Node2D = hero.rig
	var motion := rig.create_tween()
	var rolling: bool = event.get("id", "") == "roll"
	var path := [[0.0, Vector3.ZERO], [2.1, Vector3(-9, 4, -.05)],
		[4.0, Vector3(-13, 5, -.025)], [6.1, Vector3(-5, 1, -.012)], [8.6, Vector3.ZERO]]
	if rolling:
		path = [[0.0, Vector3.ZERO], [1.48, Vector3(-9, 3, .02)], [3.1, Vector3(14, -7, .09)],
			[Motion.ROLL_TUCK, Vector3(34, -15, .03)], [6.8, Vector3(63, -24, 0)],
			[Motion.ROLL_UNTUCK, Vector3(87, -13, .02)], [Motion.ROLL_LAND, Vector3(101, 0, .04)],
			[11.8, Vector3(91, 2, -.025)], [13.4, Vector3(48, 0, -.045)], [16.4, Vector3.ZERO]]
	schedule_motion(motion, -1, Motion.ROLL if rolling else Motion.GUARD, path)
	if rolling:
		# The curled drawing turns around its middle throughout the airborne phase.
		motion.tween_method(func(progress: float) -> void:
			hero.spin = TAU * smoothstep(0.0, 1.0, progress),
			0.0, 1.0, (Motion.ROLL_UNTUCK - Motion.ROLL_TUCK) * Motion.FRAME_TIME
		).set_delay(Motion.ROLL_TUCK * Motion.FRAME_TIME)
	var contact_frame := Motion.ROLL_LAND if rolling else 3.7
	motion.tween_callback(ward.bind(event.ward)).set_delay(contact_frame * Motion.FRAME_TIME)
	if not rolling:
		motion.tween_callback(func() -> void: contact_sound.emit("guard_raise")).set_delay(contact_frame * Motion.FRAME_TIME)
	await motion.finished
	hero.spin = 0.0
	hero.acting = false


func present(event: Dictionary) -> void:
	match event.kind:
		"swing":
			if event.ward.gain:
				ward(event.ward)
			await strike(-1, event.enemy, event.damage, card_style(event), event)
		"strike":
			if crew[event.enemy].id == "naiwa":
				await naiwa_attack(event)
			else:
				await strike(event.enemy, -1, event.damage, enemy_style(crew[event.enemy].id), event)
		"burn_cast":
			await strike(event.enemy, -1, 0, "fire", event)
		"counter":
			await strike(-1, event.enemy, event.damage, "thrust", event, "counter_blade")
		"guard":
			await guard_action(event)
		"fall":
			contact_sound.emit("fall")
			var actor: Dictionary = crew[event.enemy]
			var rig: Node2D = actor.rig
			actor.acting = true
			set_pose(event.enemy, "hurt")
			emit_effect(chest(event.enemy), "death", 1.0, clampf(actor.height * .52, 46, 110), .62)
			shake(3.2)
			var fall := rig.create_tween().set_parallel(true)
			fall.tween_property(rig, "rotation", .34, .30).set_trans(Tween.TRANS_SINE)
			fall.tween_property(rig, "position", rig.position + Vector2(17, 12), .30).set_trans(Tween.TRANS_SINE)
			fall.tween_property(rig, "modulate:a", 0.0, .30).set_delay(.06)
			await fall.finished
			rig.hide()
		"blast":
			var blast_cue := "self_loss"
			if int(event.get("enemy", -1)) >= 0:
				var blast_id: String = crew[event.enemy].id
				if blast_id == "boss":
					blast_cue = "boss_overload"
				elif blast_id == "abyss_core":
					blast_cue = "abyss_overpressure"
				elif blast_id in ["slime", "fire_slime"]:
					blast_cue = "enemy_slime_ignite"
				else:
					blast_cue = "explosion"
			await receive(-1, event.damage, "burst", -1, event, blast_cue)
		"player_burn":
			await receive(-1, event.damage, "burn", -1, event, "dot_burn")
		"splash", "burn", "poison", "chain", "barbs":
			var style: String = "burst" if event.kind == "splash" else ("thrust" if event.kind in ["chain", "barbs"] else event.kind)
			await receive(event.enemy, event.damage, style, 1, event, followup_cue(event))
		"core_exposed":
			expose_core(event.enemy)
			contact_sound.emit("debuff")
			emit_effect(chest(event.enemy), "core_exposed", 1.0,
				clampf(crew[event.enemy].height * .78, 70, 145), .88)
			float_text(event.enemy, "核心暴露", WARD)
			show_vitals(event.enemy, event)
			shake(8.5)
			hitstop(.09)
			await get_tree().create_timer(.34).timeout
		"status":
			var label: String = event.label
			var pose: String = event.get("pose", "")
			var pose_motion: Tween
			if not pose.is_empty():
				pose_motion = create_tween()
				schedule_motion(pose_motion, event.enemy, [[0.0, "idle"], [3.8, pose], [10.8, pose], [15.0, "idle"]])
				await get_tree().create_timer(3.8 * Motion.FRAME_TIME, false).timeout
			var status_cue := "buff" if event.get("buff", false) else "debuff"
			if pose == "brace":
				status_cue = "guard_raise"
			elif label == "灼烧":
				status_cue = "elem_fire"
			elif label.begins_with("连锁 "):
				status_cue = "elem_shock"
			elif label == "中毒 ×2":
				status_cue = "poison_blast"
			contact_sound.emit(status_cue)
			var style := "block" if event.get("buff", false) else ("burn" if label == "灼烧" else "thrust")
			if pose == "rage":
				style = "rage"
			effect(event.enemy, style)
			emit_effect(chest(event.enemy), "buff" if event.get("buff", false) else "debuff", 1.0,
				clampf(crew[event.enemy].height * .34, 40, 82), .5)
			float_text(event.enemy, label, WARD if event.get("buff", false) else EMBER)
			show_vitals(event.enemy, event)
			if pose_motion != null:
				if pose_motion.is_running():
					await pose_motion.finished
				crew[event.enemy].acting = false
			else:
				await get_tree().create_timer(.24).timeout
		"disrupt":
			var motion := create_tween()
			schedule_motion(motion, event.enemy, [[0.0, "idle"], [2.0, "windup"],
				[3.25, "attack"], [4.4, "attack"], [7.2, "idle"]])
			motion.tween_callback(func() -> void: contact_sound.emit(enemy_disrupt_cue(str(event.get("disrupt", ""))))).set_delay(2.0 * Motion.FRAME_TIME)
			motion.tween_callback(effect.bind(event.enemy, "heavy", -1)).set_delay(3.25 * Motion.FRAME_TIME)
			await motion.finished
			crew[event.enemy].acting = false
