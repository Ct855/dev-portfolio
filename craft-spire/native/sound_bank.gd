extends Node

const MIX_RATE := 22050
const PLAYER_COUNT := 8
const SfxBank = preload("res://native/sfx_bank.gd")

var enabled := true
var cache: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var cursor := 0
var recent_ms: Array[int] = []
var variation := RandomNumberGenerator.new()


func _ready() -> void:
	variation.randomize()
	for i in PLAYER_COUNT:
		var player := AudioStreamPlayer.new()
		player.volume_db = -8.0
		add_child(player)
		players.append(player)


func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		for player: AudioStreamPlayer in players:
			player.stop()


func has_cue(cue: String) -> bool:
	return SfxBank.has(cue)


func play(cue: String, volume_offset: float = 0.0, pitch: float = 1.0) -> void:
	if not enabled or players.is_empty():
		return
	var stream: AudioStream = null
	if SfxBank.has(cue):
		stream = SfxBank.pick(cue, variation)
		pitch *= variation.randf_range(.97, 1.03)
	else:
		stream = cache.get(cue)
		if stream == null:
			stream = build(cue)
			cache[cue] = stream
	var now := Time.get_ticks_msec()
	recent_ms = recent_ms.filter(func(ms: int) -> bool: return now - ms < 90)
	var stacked := recent_ms.size()
	recent_ms.append(now)
	var offset := volume_offset
	if stacked > 0:
		# Several simultaneous hits: keep each landing readable instead of stacking loudness.
		offset -= 3.0 * mini(stacked, 3)
	var player: AudioStreamPlayer = players[cursor]
	cursor = (cursor + 1) % players.size()
	player.stream = stream
	player.volume_db = clampf(-8.0 + offset, -38.0, 4.0)
	player.pitch_scale = pitch
	player.play()


func build(cue: String) -> AudioStreamWAV:
	var duration := .2
	var mix := PackedFloat32Array()
	match cue:
		"click":
			duration = .055
		"select":
			duration = .075
		"tile":
			duration = .10
		"play":
			duration = .18
		"fuse":
			duration = .58
		"forge":
			duration = .78
		"route":
			duration = .24
		"end":
			duration = .34
		"reward":
			duration = .52
		"heal":
			duration = .48
		"gold":
			duration = .30
		"rest":
			duration = .68
		"shop":
			duration = .42
		"victory":
			duration = 1.05
		"defeat":
			duration = .95
		"draw":
			duration = .075
		"discard":
			duration = .10
		"shuffle":
			duration = .58
		"dodge":
			duration = .17
		"buff":
			duration = .30
		"debuff":
			duration = .30
		"fall":
			duration = .38
		"hit_slash":
			duration = .17
		"hit_heavy":
			duration = .26
		"hit_thrust":
			duration = .13
		"hit_bash":
			duration = .23
		"hit_block":
			duration = .19
		"hit_fire":
			duration = .38
		"hit_burst":
			duration = .44
		"hit_poison":
			duration = .28
		"hit_chain":
			duration = .22
		"hit_burn":
			duration = .32
	mix.resize(roundi(duration * MIX_RATE))
	mix.fill(0.0)
	match cue:
		"click":
			add_tone(mix, 1180.0, 720.0, .12, .04, .2, 3.0)
		"select":
			add_tone(mix, 720.0, 940.0, .10, .02, .1, 2.5)
		"tile":
			add_tone(mix, 250.0, 165.0, .22, .12, .35, 2.2)
		"play":
			add_noise(mix, .20, .30, 1.4, 0.0, 11)
			add_tone(mix, 300.0, 520.0, .12, .02, .2, 2.0)
		"fuse":
			add_tone(mix, 185.0, 82.0, .26, .18, .4, 1.4)
			add_tone(mix, 540.0, 250.0, .10, .05, .8, 2.2)
			add_noise(mix, .16, .18, 2.0, .03, 21)
			add_noise(mix, .12, .16, 2.0, .13, 22)
			add_noise(mix, .09, .14, 2.0, .23, 23)
		"forge":
			add_noise(mix, .025, .50, 4.0, 0.0, 205)
			add_metal_strike(mix, .38, .62, .006, 201)
			add_tone(mix, 110.0, 70.0, .14, .08, .2, 1.8, .006, 206)
			add_noise(mix, .022, .38, 4.0, .19, 207)
			add_metal_strike(mix, .30, .74, .196, 202)
			add_noise(mix, .028, .46, 3.5, .41, 208)
			add_metal_strike(mix, .40, .56, .416, 203)
			add_tone(mix, 98.0, 58.0, .16, .10, .2, 1.6, .416, 209)
		"route":
			add_tone(mix, 165.0, 105.0, .22, .08, .2, 1.8)
			add_noise(mix, .08, .10, 2.0, .01, 31)
		"end":
			add_tone(mix, 220.0, 88.0, .22, .05, .3, 1.6)
		"reward":
			add_tone(mix, 523.25, 523.25, .13, .0, .2, 2.6)
			add_tone(mix, 659.25, 659.25, .12, .0, .2, 2.6, .08, 41)
			add_tone(mix, 783.99, 783.99, .12, .0, .2, 2.6, .16, 42)
		"heal":
			add_tone(mix, 392.0, 392.0, .08, .0, .2, 2.0)
			add_tone(mix, 493.88, 493.88, .07, .0, .2, 2.0, .03, 51)
			add_tone(mix, 587.33, 587.33, .07, .0, .2, 2.0, .06, 52)
		"gold":
			add_tone(mix, 1320.0, 1180.0, .12, .02, .5, 3.0)
			add_tone(mix, 1760.0, 1560.0, .10, .02, .4, 3.0, .06, 61)
		"rest":
			add_noise(mix, .10, .14, .8, 0.0, 71)
			add_tone(mix, 120.0, 92.0, .08, .03, .2, 1.2)
			add_noise(mix, .05, .10, 2.0, .12, 72)
			add_noise(mix, .04, .09, 2.0, .29, 73)
			add_noise(mix, .05, .08, 2.0, .47, 74)
		"shop":
			add_tone(mix, 880.0, 870.0, .12, .0, .6, 3.0)
			add_tone(mix, 1320.0, 1300.0, .06, .0, .4, 3.0, .02, 81)
		"victory":
			for i in 4:
				var note: float = [392.0, 493.88, 587.33, 783.99][i]
				add_tone(mix, note, note, .14, .0, .3, 2.2, .12 * i, 90 + i)
		"defeat":
			for i in 4:
				var note: float = [329.63, 277.18, 220.0, 164.81][i]
				add_tone(mix, note, note * .98, .13, .02, .3, 1.8, .15 * i, 100 + i)
		"draw":
			add_noise(mix, .13, .20, 2.4, 0.0, 111)
			add_tone(mix, 820.0, 620.0, .05, .0, .1, 3.0)
		"discard":
			add_noise(mix, .16, .22, 1.8, 0.0, 112)
			add_tone(mix, 410.0, 250.0, .06, .0, .2, 2.0)
		"shuffle":
			for i in 6:
				add_noise(mix, .07, .13, 2.0, .065 * i, 120 + i)
		"dodge":
			add_noise(mix, .22, .22, 1.2, 0.0, 131)
			add_tone(mix, 920.0, 280.0, .08, .0, .2, 2.0)
		"buff":
			add_tone(mix, 440.0, 880.0, .13, .0, .3, 2.0)
		"debuff":
			add_tone(mix, 440.0, 170.0, .13, .02, .3, 2.0)
		"fall":
			add_tone(mix, 125.0, 48.0, .28, .16, .3, 1.2)
		"hit_slash":
			add_noise(mix, .07, .20, 2.8, 0.0, 141)
			add_metal_strike(mix, .25, 1.18, .015, 241)
			add_tone(mix, 165.0, 68.0, .16, .03, .3, 2.0, .015, 242)
		"hit_heavy":
			add_metal_strike(mix, .34, .72, 0.0, 243)
			add_tone(mix, 96.0, 38.0, .30, .14, .4, 1.3)
			add_noise(mix, .10, .18, 2.2, 0.0, 244)
		"hit_thrust":
			add_noise(mix, .055, .20, 2.5, 0.0, 143)
			add_metal_strike(mix, .19, 1.52, .01, 245)
			add_tone(mix, 540.0, 180.0, .10, .02, .2, 2.0, .01, 246)
		"hit_bash":
			add_metal_strike(mix, .32, .86, 0.0, 247)
			add_tone(mix, 138.0, 52.0, .25, .10, .5, 1.5)
			add_tone(mix, 1260.0, 720.0, .09, .02, .4, 3.0, .015, 248)
		"hit_block":
			add_tone(mix, 640.0, 430.0, .17, .10, .6, 2.0)
			add_tone(mix, 310.0, 220.0, .10, .06, .3, 1.8)
		"hit_fire":
			add_noise(mix, .26, .28, .9, 0.0, 151)
			add_tone(mix, 170.0, 58.0, .16, .08, .3, 1.2)
			add_noise(mix, .06, .12, 2.0, .08, 152)
			add_noise(mix, .05, .10, 2.0, .21, 153)
		"hit_burst":
			add_noise(mix, .38, .38, .8, 0.0, 154)
			add_tone(mix, 92.0, 34.0, .34, .12, .4, .9)
		"hit_poison":
			add_tone(mix, 230.0, 82.0, .16, .06, .4, 1.6)
			add_tone(mix, 360.0, 150.0, .08, .04, .3, 1.8, .05, 155)
			add_tone(mix, 180.0, 70.0, .08, .04, .3, 1.8, .11, 156)
		"hit_chain":
			add_noise(mix, .24, .24, 1.4, 0.0, 157)
			add_tone(mix, 1280.0, 310.0, .16, .04, .5, 1.6)
		"hit_burn":
			add_noise(mix, .24, .22, .9, 0.0, 158)
			add_tone(mix, 320.0, 120.0, .10, .05, .3, 1.4)
		_:
			add_tone(mix, 440.0, 330.0, .10, .02, .2, 2.0)
	return finalize(mix)


func add_metal_strike(mix: PackedFloat32Array, gain: float, pitch: float, delay: float, seed_value: int) -> void:
	var partials := [1.0, 2.76, 5.40, 8.93]
	var weights := [1.0, .52, .25, .12]
	for i in partials.size():
		add_tone(mix, 310.0 * pitch * partials[i], 300.0 * pitch * partials[i],
			gain * weights[i], .0, .0, 3.0 + i * 1.5, delay, seed_value + i)
	add_noise(mix, .035, gain * 1.4, 3.5, delay, seed_value + 8)


func add_tone(mix: PackedFloat32Array, start_freq: float, end_freq: float, gain: float,
		noise: float = 0.0, harmonic: float = 0.0, envelope_power: float = 2.0,
		delay: float = 0.0, seed_value: int = 1) -> void:
	var start := roundi(delay * MIX_RATE)
	if start >= mix.size():
		return
	var available := float(mix.size() - start) / MIX_RATE
	var length := roundi(minf(.5, available) * MIX_RATE)
	if length <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var phase := 0.0
	for i in length:
		var t := float(i) / length
		var freq := lerpf(start_freq, end_freq, t)
		phase += TAU * freq / MIX_RATE
		var env := minf(t * 90.0, 1.0) * pow(1.0 - t, envelope_power)
		var sample := sin(phase) + harmonic * sin(phase * 2.005)
		if noise > 0.0:
			sample += rng.randf_range(-1.0, 1.0) * noise
		mix[start + i] += sample * env * gain


func add_noise(mix: PackedFloat32Array, duration: float, gain: float,
		envelope_power: float = 2.0, delay: float = 0.0, seed_value: int = 1) -> void:
	var start := roundi(delay * MIX_RATE)
	if start >= mix.size():
		return
	var available := float(mix.size() - start) / MIX_RATE
	var length := roundi(minf(duration, available) * MIX_RATE)
	if length <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var previous := 0.0
	for i in length:
		var t := float(i) / length
		var env := minf(t * 120.0, 1.0) * pow(1.0 - t, envelope_power)
		var white := rng.randf_range(-1.0, 1.0)
		var sample := white * .72 + previous * .28
		previous = sample
		mix[start + i] += sample * env * gain


func finalize(mix: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(mix.size() * 2)
	for i in mix.size():
		var sample := clampf(mix[i], -1.0, 1.0)
		data.encode_s16(i * 2, roundi(sample * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.data = data
	return stream
