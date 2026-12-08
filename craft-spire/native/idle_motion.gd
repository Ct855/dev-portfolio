extends RefCounted

const INK = preload("res://native/hit_ink.gdshader")

# Pivots are measured in the standing illustrations. Grounded characters pivot at a supporting foot.
const PROFILES := {
	"hero": {"period": 3.60, "tilt": .72, "pivot": Vector2(.76, .96)},
	"sentry": {"period": 3.22, "tilt": .70, "pivot": Vector2(.84, .98)},
	"rust": {"period": 4.15, "tilt": .50, "pivot": Vector2(.22, .97)},
	"thief": {"period": 2.95, "tilt": .92, "pivot": Vector2(.12, .98)},
	"slime": {"period": 3.44, "tilt": .24, "pivot": Vector2(.46, .96),
		"glow": Vector4(.45, .51, .50, .43), "glow_gain": .09},
	"fire_slime": {"period": 3.18, "tilt": .38, "pivot": Vector2(.50, .96),
		"glow": Vector4(.43, .68, .45, .41), "glow_gain": .11},
	"slime_pup_heavy": {"period": 3.55, "tilt": .54, "pivot": Vector2(.48, .96)},
	"slime_pup_quick": {"period": 2.86, "tilt": .68, "pivot": Vector2(.50, .96)},
	"moss": {"period": 3.34, "tilt": .88, "pivot": Vector2(.35, .97)},
	"elite": {"period": 4.05, "tilt": .55, "pivot": Vector2(.11, .98),
		"glow": Vector4(.40, .13, .21, .16), "glow_gain": .065},
	"naiwa": {"period": 3.90, "tilt": .32, "pivot": Vector2(.50, .99), "breath": 0.0},
	"molten": {"period": 4.28, "tilt": .42, "pivot": Vector2(.17, .98),
		"glow": Vector4(.48, .50, .62, .53), "glow_gain": .10},
	"overseer": {"period": 3.78, "tilt": .53, "pivot": Vector2(.36, .98)},
	"miner": {"period": 3.19, "tilt": .74, "pivot": Vector2(.25, .97)},
	"boss": {"period": 4.68, "tilt": .48, "pivot": Vector2(.49, .56), "hover": .024,
		"glow": Vector4(.48, .47, .37, .36), "glow_gain": .12},
	"slag_crawler": {"period": 3.10, "tilt": .35, "pivot": Vector2(.66, .99),
		"glow": Vector4(.54, .29, .36, .32), "glow_gain": .10, "breath": .010},
	"ash_hound": {"period": 2.70, "tilt": .80, "pivot": Vector2(.52, .99),
		"glow": Vector4(.57, .29, .45, .25), "glow_gain": .07, "breath": .014},
	"iron_leech": {"period": 3.80, "tilt": 1.10, "pivot": Vector2(.40, .05), "breath": .008},
	"pressure_worker": {"period": 3.60, "tilt": .45, "pivot": Vector2(.55, .995),
		"glow": Vector4(.47, .30, .40, .18), "glow_gain": .10, "breath": .012},
	"forge_priest": {"period": 4.20, "tilt": .35, "pivot": Vector2(.57, .995),
		"glow": Vector4(.41, .52, .45, .55), "glow_gain": .08, "breath": .010},
	"pit_foreman": {"period": 3.40, "tilt": .60, "pivot": Vector2(.50, .995),
		"glow": Vector4(.62, .45, .17, .32), "glow_gain": .09, "breath": .012},
	"rewind_clock": {"period": 4.00, "tilt": .45, "pivot": Vector2(.50, .99), "breath": .010},
	"abyss_core": {"period": 4.80, "tilt": .30, "pivot": Vector2(.50, .55), "hover": .030,
		"glow": Vector4(.50, .54, .35, .29), "glow_gain": .14, "breath": .006},
}


static func sway_angle(profile: Dictionary, phase: float) -> float:
	return deg_to_rad(profile.tilt) * (.82 * sin(phase) + .18 * sin(phase * 2.0 - .38))


static func hover_offset(profile: Dictionary, phase: float) -> float:
	return -float(profile.get("hover", 0.0)) * (.5 + .5 * cos(phase - .25))


static func ember_pulse(phase: float) -> float:
	return .8 * sin(phase) + .2 * sin(phase * 2.0 + .70)


static func make_material(profile: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = INK
	if profile.has("glow"):
		material.set_shader_parameter("ember_region", profile.glow)
	return material
