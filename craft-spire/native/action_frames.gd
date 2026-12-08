extends RefCounted

# Key times are authored in 24 fps units. Pose and movement tracks sample at render time.
const FRAMES_PER_SECOND := 24.0
const FRAME_TIME := 1.0 / FRAMES_PER_SECOND
const ART := {
	"hero_swing_load": preload("res://native/illustrations/motion/inbetweens/hero_swing_load.webp"),
	"hero_swing_raise": preload("res://native/illustrations/motion/inbetweens/hero_swing_raise.webp"),
	"hero_swing_peak": preload("res://native/illustrations/motion/inbetweens/hero_swing_peak.webp"),
	"hero_swing_down": preload("res://native/illustrations/motion/inbetweens/hero_swing_down.webp"),
	"hero_swing_contact": preload("res://native/illustrations/motion/inbetweens/hero_swing_contact.webp"),
	"hero_swing_reset": preload("res://native/illustrations/motion/inbetweens/hero_swing_reset.webp"),
	"hero_thrust_pull": preload("res://native/illustrations/motion/inbetweens/hero_thrust_pull.webp"),
	"hero_thrust_mid": preload("res://native/illustrations/motion/inbetweens/hero_thrust_mid.webp"),
	"hero_thrust_retract": preload("res://native/illustrations/motion/inbetweens/hero_thrust_retract.webp"),
	"hero_thrust_pullback": preload("res://native/illustrations/motion/inbetweens/hero_thrust_pullback.webp"),
	"hero_guard_raise": preload("res://native/illustrations/motion/inbetweens/hero_guard_raise.webp"),
	"hero_guard_lower": preload("res://native/illustrations/motion/inbetweens/hero_guard_lower.webp"),
	"hero_cast_charge": preload("res://native/illustrations/motion/inbetweens/hero_cast_charge.webp"),
	"hero_cast_palm": preload("res://native/illustrations/motion/inbetweens/hero_cast_palm.webp"),
	"hero_cast_follow": preload("res://native/illustrations/motion/inbetweens/hero_cast_follow.webp"),
	"hero_hurt_snap": preload("res://native/illustrations/motion/inbetweens/hero_hurt_snap.webp"),
	"hero_hurt_catch": preload("res://native/illustrations/motion/inbetweens/hero_hurt_catch.webp"),
	"hero_hurt_reset": preload("res://native/illustrations/motion/inbetweens/hero_hurt_reset.webp"),
	"hero_roll_dip": preload("res://native/illustrations/motion/inbetweens/hero_roll_dip.webp"),
	"hero_roll_dive": preload("res://native/illustrations/motion/inbetweens/hero_roll_dive.webp"),
	"hero_roll_turn": preload("res://native/illustrations/motion/inbetweens/hero_roll_turn.webp"),
	"hero_roll_open": preload("res://native/illustrations/motion/inbetweens/hero_roll_open.webp"),
	"hero_roll_shift": preload("res://native/illustrations/motion/inbetweens/hero_roll_shift.webp"),
	"hero_roll_push": preload("res://native/illustrations/motion/inbetweens/hero_roll_push.webp"),
	"hero_swing_arc": preload("res://native/illustrations/motion/inbetweens/hero_swing_arc.webp"),
	"hero_swing_hit": preload("res://native/illustrations/motion/inbetweens/hero_swing_hit.webp"),
	"hero_heavy_peak": preload("res://native/illustrations/motion/inbetweens/hero_heavy_peak.webp"),
	"hero_thrust_reach": preload("res://native/illustrations/motion/inbetweens/hero_thrust_reach.webp"),
	"hero_cast_release": preload("res://native/illustrations/motion/inbetweens/hero_cast_release.webp"),
	"hero_hurt_jerk": preload("res://native/illustrations/motion/inbetweens/hero_hurt_jerk.webp"),
	"hero_roll_curl": preload("res://native/illustrations/motion/inbetweens/hero_roll_curl.webp"),
	"hero_guard_set": preload("res://native/illustrations/motion/inbetweens/hero_guard_set.webp"),
	"sentry_reset": preload("res://native/illustrations/motion/inbetweens/sentry_reset.webp"),
	"sentry_windup": preload("res://native/illustrations/motion/inbetweens/sentry_windup.webp"),
	"rust_windup": preload("res://native/illustrations/motion/inbetweens/rust_windup.webp"),
	"thief_windup": preload("res://native/illustrations/motion/inbetweens/thief_windup.webp"),
	"slime_windup": preload("res://native/illustrations/motion/inbetweens/slime_windup.webp"),
	"moss_windup": preload("res://native/illustrations/motion/inbetweens/moss_windup.webp"),
	"elite_windup": preload("res://native/illustrations/motion/inbetweens/elite_windup.webp"),
	"molten_windup": preload("res://native/illustrations/motion/inbetweens/molten_windup.webp"),
	"overseer_windup": preload("res://native/illustrations/motion/inbetweens/overseer_windup.webp"),
	"miner_windup": preload("res://native/illustrations/motion/inbetweens/miner_windup.webp"),
	"boss_windup": preload("res://native/illustrations/motion/inbetweens/boss_windup.webp"),
	"boss_reset": preload("res://native/illustrations/motion/inbetweens/boss_reset.webp"),
}
const HERO_LAYOUT := {
	"swing_load": Vector2(.79, .5), "swing_raise": Vector2(.94, .51), "swing_peak": Vector2(1.03, .49),
	"swing_down": Vector2(.99, .46), "swing_contact": Vector2(.86, .49), "swing_reset": Vector2(.95, .5),
	"thrust_pull": Vector2(.93, .52), "thrust_mid": Vector2(.88, .48), "thrust_retract": Vector2(.83, .49),
	"thrust_pullback": Vector2(.93, .5), "guard_raise": Vector2(.92, .51), "guard_lower": Vector2(.96, .50),
	"cast_charge": Vector2(.98, .49), "cast_palm": Vector2(1.0, .49), "cast_follow": Vector2(.97, .48),
	"hurt_snap": Vector2(.93, .52), "hurt_catch": Vector2(.92, .51), "hurt_reset": Vector2(.97, .50),
	"roll_dip": Vector2(.82, .49), "roll_dive": Vector2(.76, .49), "roll_turn": Vector2(.75, .5),
	"roll_open": Vector2(.84, .51), "roll_shift": Vector2(.82, .49), "roll_push": Vector2(.90, .50),
	"swing_arc": Vector2(1.00, .55), "swing_hit": Vector2(.81, .54), "heavy_peak": Vector2(1.08, .72),
	"thrust_reach": Vector2(.81, .51), "cast_release": Vector2(.96, .49), "hurt_jerk": Vector2(.98, .37),
	"roll_curl": Vector2(.92, .65), "guard_set": Vector2(.89, .34),
}
const ENEMY_LAYOUT := {
	"slime_windup": Vector2(.69, .50),
	"moss_windup": Vector2(.87, .50),
	"slag_crawler_windup": Vector2(.96, .45), "slag_crawler_attack": Vector2(.93, .27),
	"slag_crawler_hurt": Vector2(.89, .54),
	"ash_hound_windup": Vector2(1.03, .45), "ash_hound_attack": Vector2(.99, .28),
	"ash_hound_hurt": Vector2(1.00, .83),
	"iron_leech_windup": Vector2(.77, .42), "iron_leech_attack": Vector2(.77, .21),
	"iron_leech_hurt": Vector2(.77, .66),
	"pressure_worker_windup": Vector2(.78, .47), "pressure_worker_attack": Vector2(.77, .40),
	"pressure_worker_hurt": Vector2(.79, .40),
	"forge_priest_windup": Vector2(.93, .60), "forge_priest_attack": Vector2(.77, .67),
	"forge_priest_hurt": Vector2(.89, .55),
	"pit_foreman_windup": Vector2(1.08, .55), "pit_foreman_attack": Vector2(.81, .77),
	"pit_foreman_hurt": Vector2(.96, .48),
	"abyss_core_windup": Vector2(.98, .68), "abyss_core_attack": Vector2(.86, .62),
	"abyss_core_hurt": Vector2(1.00, .68),
	"rewind_clock_windup": Vector2(1.0, .42), "rewind_clock_attack": Vector2(1.0, .47),
	"rewind_clock_hurt": Vector2(1.0, .52),
}

const SWING := [[0.0, "idle"], [3.0, "swing_load"], [8.4, "attack"], [9.5, "swing_contact"],
	[12.0, "recover"], [15.4, "idle"]]
const HEAVY := [[0.0, "idle"], [6.0, "windup"], [10.45, "attack"], [11.55, "swing_contact"],
	[14.05, "recover"], [17.5, "idle"]]
const THRUST := [[0.0, "idle"], [2.2, "thrust_pull"], [7.0, "thrust"], [9.6, "thrust_pullback"],
	[13.0, "idle"]]
const CAST := [[0.0, "idle"], [3.55, "cast_charge"], [6.4, "cast"], [10.8, "cast_lower"],
	[14.2, "idle"]]
const BASH := [[0.0, "idle"], [4.9, "guard"], [7.8, "attack"], [9.05, "swing_contact"],
	[10.7, "guard_lower"], [14.0, "idle"]]
const HURT := [[0.0, "idle"], [1.1, "hurt_snap"], [1.75, "hurt_jerk"], [2.4, "hurt"],
	[3.95, "hurt_catch"], [5.35, "hurt_settle"], [6.6, "hurt_reset"], [8.25, "idle"]]
const GUARD := [[0.0, "idle"], [1.45, "guard_raise"], [3.7, "guard"], [6.65, "guard_lower"],
	[8.6, "idle"]]
const BLOCK := [[0.0, "idle"], [1.2, "guard_raise"], [2.65, "guard"], [5.4, "guard_lower"],
	[7.0, "idle"]]
const ROLL_TUCK := 4.75
const ROLL_UNTUCK := 8.65
const ROLL_LAND := 10.7
const ROLL := [[0.0, "idle"], [2.7, "roll_start"], [ROLL_TUCK, "roll_tuck"], [ROLL_UNTUCK, "roll_tuck"],
	[ROLL_LAND, "roll_land"], [14.6, "roll_rise"], [16.4, "idle"]]

# Head, hips, front foot, rear foot and hammer head in each drawing's UVs.
const HERO_LANDMARKS := {
	"idle": [Vector2(.55,.12),Vector2(.44,.58),Vector2(.77,.96),Vector2(.10,.95),Vector2(.91,.66)],
	"swing_load": [Vector2(.61,.18),Vector2(.42,.67),Vector2(.67,.96),Vector2(.21,.97),Vector2(.85,.81)],
	"swing_raise": [Vector2(.58,.16),Vector2(.45,.61),Vector2(.90,.94),Vector2(.12,.95),Vector2(.85,.28)],
	"step_in": [Vector2(.57,.11),Vector2(.45,.55),Vector2(.92,.95),Vector2(.09,.96),Vector2(.10,.24)],
	"windup": [Vector2(.63,.33),Vector2(.41,.67),Vector2(.85,.96),Vector2(.08,.96),Vector2(.56,.09)],
	"swing_peak": [Vector2(.49,.25),Vector2(.45,.59),Vector2(.87,.96),Vector2(.11,.97),Vector2(.83,.11)],
	"swing_mid": [Vector2(.46,.25),Vector2(.41,.60),Vector2(.78,.96),Vector2(.08,.95),Vector2(.88,.14)],
	"swing_down": [Vector2(.45,.24),Vector2(.42,.59),Vector2(.79,.96),Vector2(.10,.95),Vector2(.88,.15)],
	"attack": [Vector2(.50,.13),Vector2(.41,.60),Vector2(.75,.96),Vector2(.09,.96),Vector2(.92,.35)],
	"swing_contact": [Vector2(.54,.14),Vector2(.41,.57),Vector2(.77,.96),Vector2(.10,.96),Vector2(.91,.58)],
	"swing_follow": [Vector2(.59,.21),Vector2(.44,.6),Vector2(.77,.96),Vector2(.09,.96),Vector2(.91,.79)],
	"recover": [Vector2(.66,.15),Vector2(.46,.58),Vector2(.67,.96),Vector2(.08,.94),Vector2(.86,.84)],
	"swing_reset": [Vector2(.54,.14),Vector2(.46,.60),Vector2(.64,.97),Vector2(.22,.90),Vector2(.88,.52)],
	"thrust_pull": [Vector2(.64,.15),Vector2(.46,.58),Vector2(.78,.96),Vector2(.08,.96),Vector2(.88,.37)],
	"thrust_mid": [Vector2(.56,.14),Vector2(.42,.58),Vector2(.82,.96),Vector2(.06,.96),Vector2(.90,.31)],
	"thrust_step": [Vector2(.56,.16),Vector2(.43,.58),Vector2(.82,.97),Vector2(.07,.95),Vector2(.91,.33)],
	"thrust": [Vector2(.51,.14),Vector2(.38,.56),Vector2(.65,.96),Vector2(.08,.96),Vector2(.92,.26)],
	"thrust_retract": [Vector2(.56,.14),Vector2(.39,.56),Vector2(.73,.97),Vector2(.06,.96),Vector2(.92,.32)],
	"thrust_pullback": [Vector2(.57,.14),Vector2(.43,.61),Vector2(.85,.96),Vector2(.08,.96),Vector2(.90,.38)],
	"guard_raise": [Vector2(.54,.14),Vector2(.44,.61),Vector2(.82,.96),Vector2(.12,.96),Vector2(.85,.25)],
	"guard_brace": [Vector2(.52,.16),Vector2(.40,.56),Vector2(.77,.96),Vector2(.12,.96),Vector2(.87,.66)],
	"guard": [Vector2(.57,.20),Vector2(.43,.61),Vector2(.78,.96),Vector2(.08,.96),Vector2(.85,.73)],
	"guard_lower": [Vector2(.55,.14),Vector2(.47,.58),Vector2(.87,.97),Vector2(.13,.96),Vector2(.88,.59)],
	"cast_ready": [Vector2(.57,.14),Vector2(.48,.60),Vector2(.90,.97),Vector2(.12,.96),Vector2(.60,.35)],
	"cast_charge": [Vector2(.58,.18),Vector2(.44,.56),Vector2(.89,.97),Vector2(.13,.96),Vector2(.25,.11)],
	"cast_palm": [Vector2(.58,.18),Vector2(.45,.55),Vector2(.89,.97),Vector2(.13,.96),Vector2(.25,.10)],
	"cast": [Vector2(.54,.20),Vector2(.44,.55),Vector2(.90,.97),Vector2(.12,.96),Vector2(.18,.10)],
	"cast_follow": [Vector2(.52,.19),Vector2(.43,.54),Vector2(.88,.97),Vector2(.12,.96),Vector2(.16,.10)],
	"cast_lower": [Vector2(.47,.11),Vector2(.49,.54),Vector2(.74,.96),Vector2(.09,.97),Vector2(.89,.76)],
	"hurt_snap": [Vector2(.40,.13),Vector2(.45,.60),Vector2(.63,.97),Vector2(.22,.96),Vector2(.89,.52)],
	"hurt": [Vector2(.19,.11),Vector2(.41,.58),Vector2(.79,.96),Vector2(.18,.96),Vector2(.89,.33)],
	"hurt_catch": [Vector2(.57,.14),Vector2(.44,.58),Vector2(.75,.96),Vector2(.09,.95),Vector2(.85,.68)],
	"hurt_settle": [Vector2(.54,.14),Vector2(.43,.54),Vector2(.50,.97),Vector2(.12,.85),Vector2(.83,.70)],
	"hurt_reset": [Vector2(.57,.13),Vector2(.45,.61),Vector2(.84,.96),Vector2(.09,.96),Vector2(.88,.55)],
	"roll_dip": [Vector2(.65,.18),Vector2(.43,.61),Vector2(.70,.96),Vector2(.13,.96),Vector2(.85,.66)],
	"roll_start": [Vector2(.80,.21),Vector2(.47,.57),Vector2(.75,.94),Vector2(.07,.96),Vector2(.73,.44)],
	"roll_dive": [Vector2(.75,.40),Vector2(.41,.58),Vector2(.55,.96),Vector2(.09,.88),Vector2(.53,.59)],
	"roll_tuck": [Vector2(.31,.34),Vector2(.48,.74),Vector2(.87,.44),Vector2(.86,.66),Vector2(.61,.38)],
	"roll_turn": [Vector2(.37,.60),Vector2(.68,.47),Vector2(.34,.16),Vector2(.55,.09),Vector2(.60,.43)],
	"roll_open": [Vector2(.30,.31),Vector2(.49,.75),Vector2(.87,.89),Vector2(.74,.80),Vector2(.48,.39)],
	"roll_land": [Vector2(.66,.22),Vector2(.39,.61),Vector2(.86,.97),Vector2(.12,.96),Vector2(.52,.53)],
	"roll_shift": [Vector2(.64,.29),Vector2(.34,.62),Vector2(.86,.96),Vector2(.13,.95),Vector2(.47,.55)],
	"roll_push": [Vector2(.67,.14),Vector2(.45,.60),Vector2(.66,.97),Vector2(.10,.97),Vector2(.85,.59)],
	"roll_rise": [Vector2(.53,.12),Vector2(.41,.60),Vector2(.86,.96),Vector2(.10,.96),Vector2(.91,.55)],
	"swing_arc": [Vector2(.41,.15),Vector2(.47,.56),Vector2(.71,.95),Vector2(.33,.96),Vector2(.67,.41)],
	"swing_hit": [Vector2(.59,.20),Vector2(.46,.57),Vector2(.71,.96),Vector2(.19,.95),Vector2(.62,.53)],
	"heavy_peak": [Vector2(.48,.33),Vector2(.44,.56),Vector2(.92,.96),Vector2(.43,.96),Vector2(.76,.17)],
	"thrust_reach": [Vector2(.54,.20),Vector2(.50,.57),Vector2(.79,.96),Vector2(.04,.95),Vector2(.85,.29)],
	"cast_release": [Vector2(.61,.25),Vector2(.51,.57),Vector2(.77,.94),Vector2(.25,.96),Vector2(.20,.74)],
	"hurt_jerk": [Vector2(.25,.18),Vector2(.47,.55),Vector2(.51,.96),Vector2(.23,.96),Vector2(.17,.55)],
	"roll_curl": [Vector2(.66,.21),Vector2(.55,.56),Vector2(.68,.96),Vector2(.62,.95),Vector2(.76,.52)],
	"guard_set": [Vector2(.55,.15),Vector2(.57,.56),Vector2(.55,.94),Vector2(.30,.96),Vector2(.75,.18)],
}
const ENEMY_LANDMARKS := {
	"sentry_idle": [Vector2(.55,.19),Vector2(.51,.61),Vector2(.16,.96),Vector2(.85,.96),Vector2(.15,.23)],
	"sentry_windup": [Vector2(.44,.32),Vector2(.52,.62),Vector2(.19,.96),Vector2(.83,.96),Vector2(.16,.18)],
	"sentry_attack": [Vector2(.41,.19),Vector2(.49,.60),Vector2(.36,.96),Vector2(.86,.94),Vector2(.06,.90)],
	"sentry_hurt": [Vector2(.53,.22),Vector2(.52,.62),Vector2(.18,.96),Vector2(.88,.96),Vector2(.14,.22)],
	"sentry_reset": [Vector2(.43,.23),Vector2(.51,.61),Vector2(.33,.96),Vector2(.85,.96),Vector2(.10,.91)],
	"slime_idle": [Vector2(.33,.29),Vector2(.40,.69),Vector2(.12,.92),Vector2(.81,.91),Vector2(.76,.56)],
	"slime_windup": [Vector2(.29,.37),Vector2(.45,.68),Vector2(.10,.94),Vector2(.82,.94),Vector2(.78,.60)],
	"slime_attack": [Vector2(.34,.23),Vector2(.51,.56),Vector2(.31,.62),Vector2(.88,.92),Vector2(.12,.50)],
	"slime_hurt": [Vector2(.26,.20),Vector2(.43,.68),Vector2(.12,.95),Vector2(.86,.93),Vector2(.77,.44)],
	"slag_crawler_idle": [Vector2(.23,.47),Vector2(.51,.48),Vector2(.56,.95),Vector2(.86,.94),Vector2(.52,.78)],
	"slag_crawler_windup": [Vector2(.19,.48),Vector2(.48,.55),Vector2(.13,.95),Vector2(.80,.95),Vector2(.60,.55)],
	"slag_crawler_attack": [Vector2(.21,.45),Vector2(.47,.42),Vector2(.26,.95),Vector2(.27,.95),Vector2(.55,.62)],
	"slag_crawler_hurt": [Vector2(.19,.36),Vector2(.48,.46),Vector2(.40,.95),Vector2(.67,.95),Vector2(.64,.52)],
	"ash_hound_idle": [Vector2(.21,.35),Vector2(.49,.43),Vector2(.30,.95),Vector2(.77,.95),Vector2(.83,.71)],
	"ash_hound_windup": [Vector2(.20,.53),Vector2(.53,.51),Vector2(.19,.94),Vector2(.87,.95),Vector2(.46,.57)],
	"ash_hound_attack": [Vector2(.24,.45),Vector2(.52,.50),Vector2(.26,.95),Vector2(.30,.95),Vector2(.26,.73)],
	"ash_hound_hurt": [Vector2(.23,.33),Vector2(.50,.42),Vector2(.72,.94),Vector2(.86,.95),Vector2(.62,.76)],
	"iron_leech_idle": [Vector2(.30,.45),Vector2(.55,.54),Vector2(.27,.95),Vector2(.49,.95),Vector2(.56,.03)],
	"iron_leech_windup": [Vector2(.20,.42),Vector2(.53,.51),Vector2(.36,.95),Vector2(.49,.94),Vector2(.42,.31)],
	"iron_leech_attack": [Vector2(.21,.67),Vector2(.55,.63),Vector2(.15,.96),Vector2(.31,.94),Vector2(.86,.14)],
	"iron_leech_hurt": [Vector2(.21,.36),Vector2(.50,.57),Vector2(.57,.95),Vector2(.74,.95),Vector2(.30,.04)],
	"pressure_worker_idle": [Vector2(.22,.45),Vector2(.53,.49),Vector2(.34,.94),Vector2(.67,.95),Vector2(.50,.78)],
	"pressure_worker_windup": [Vector2(.24,.46),Vector2(.46,.49),Vector2(.17,.94),Vector2(.75,.95),Vector2(.73,.52)],
	"pressure_worker_attack": [Vector2(.22,.35),Vector2(.51,.49),Vector2(.25,.96),Vector2(.76,.95),Vector2(.17,.58)],
	"pressure_worker_hurt": [Vector2(.22,.37),Vector2(.48,.44),Vector2(.36,.95),Vector2(.56,.94),Vector2(.70,.56)],
	"forge_priest_idle": [Vector2(.20,.35),Vector2(.44,.57),Vector2(.39,.95),Vector2(.74,.96),Vector2(.09,.07)],
	"forge_priest_windup": [Vector2(.27,.37),Vector2(.56,.58),Vector2(.46,.95),Vector2(.76,.95),Vector2(.54,.09)],
	"forge_priest_attack": [Vector2(.15,.16),Vector2(.61,.51),Vector2(.57,.95),Vector2(.81,.94),Vector2(.08,.12)],
	"forge_priest_hurt": [Vector2(.25,.58),Vector2(.51,.58),Vector2(.36,.95),Vector2(.70,.96),Vector2(.62,.09)],
	"pit_foreman_idle": [Vector2(.24,.34),Vector2(.50,.47),Vector2(.30,.96),Vector2(.71,.96),Vector2(.51,.97)],
	"pit_foreman_windup": [Vector2(.19,.32),Vector2(.51,.48),Vector2(.30,.96),Vector2(.78,.96),Vector2(.43,.59)],
	"pit_foreman_attack": [Vector2(.22,.52),Vector2(.51,.51),Vector2(.74,.96),Vector2(.80,.96),Vector2(.51,.76)],
	"pit_foreman_hurt": [Vector2(.22,.36),Vector2(.44,.50),Vector2(.34,.95),Vector2(.60,.96),Vector2(.52,.77)],
	"abyss_core_idle": [Vector2(.21,.46),Vector2(.50,.54),Vector2(.49,.95),Vector2(.52,.95),Vector2(.48,.61)],
	"abyss_core_windup": [Vector2(.22,.42),Vector2(.49,.52),Vector2(.49,.95),Vector2(.88,.95),Vector2(.55,.60)],
	"abyss_core_attack": [Vector2(.20,.47),Vector2(.49,.48),Vector2(.57,.95),Vector2(.65,.95),Vector2(.62,.47)],
	"abyss_core_hurt": [Vector2(.22,.48),Vector2(.51,.52),Vector2(.35,.95),Vector2(.75,.95),Vector2(.65,.54)],
}
const COMMON_LANDMARKS := [Vector2(.50,.22),Vector2(.50,.55),Vector2(.24,.88),
	Vector2(.77,.88),Vector2(.25,.47)]


static func strike_clip(style: String, id: String) -> Dictionary:
	var ranged := style in ["fire", "burst"]
	if id != "hero":
		var release := 6.6
		var contact := release + 3.4 if ranged else release
		var recovery := "reset" if ART.has(id + "_reset") else "idle"
		return {"poses": [[0.0, "idle"], [4.2, "windup"], [release, "attack"],
			[release + 1.3, "attack"], [10.8, recovery], [13.5, "idle"]],
			"load": 4.2, "release": release, "contact": contact}
	match style:
		"fire", "burst": return {"poses": CAST, "load": 3.55, "release": 6.4, "contact": 9.8}
		"thrust": return {"poses": THRUST, "load": 3.7, "release": 7.0, "contact": 7.0}
		"bash": return {"poses": BASH, "load": 4.9, "release": 7.8, "contact": 7.8}
		"heavy": return {"poses": HEAVY, "load": 6.0, "release": 10.45, "contact": 10.45}
		_: return {"poses": SWING, "load": 4.5, "release": 8.4, "contact": 8.4}


static func landmarks(id: String, pose: String, box: Rect2) -> PackedVector2Array:
	var anchors: Array = HERO_LANDMARKS.get(pose, COMMON_LANDMARKS) if id == "hero" \
		else ENEMY_LANDMARKS.get(id + "_" + pose, COMMON_LANDMARKS)
	var points := PackedVector2Array()
	for anchor: Vector2 in anchors:
		points.append(box.position + box.size * anchor)
	return points
