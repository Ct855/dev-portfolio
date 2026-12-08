shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ink : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform sampler2D following : source_color, filter_linear, repeat_disable;
uniform float pose_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec4 current_box;
uniform vec4 following_box;
uniform vec4 blend_canvas;
uniform float units_per_pixel = 1.0;
uniform vec2 current_landmarks[5];
uniform vec2 following_landmarks[5];
uniform vec4 ember_region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float ember_light = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.74, 0.46, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.50;
uniform vec2 rim_dir = vec2(0.62, -0.78);
uniform float rim_width = 0.014;
uniform float shade_strength : hint_range(0.0, 1.0) = 0.16;
uniform float ground_shade : hint_range(0.0, 1.0) = 0.14;
varying vec2 pose_point;
varying vec4 tint;

void vertex() {
	tint = COLOR;
	if (pose_mix > 0.0) {
		pose_point = blend_canvas.xy + UV * blend_canvas.zw;
		VERTEX = pose_point / units_per_pixel;
	}
}

float inside_texture(vec2 uv) {
	return float(all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0))));
}

float region_weight(vec2 uv, vec4 region) {
	vec2 offset = (uv - region.xy) / region.zw;
	return 1.0 - smoothstep(0.0, 1.0, dot(offset, offset));
}

vec4 shade_embers(vec4 pixel, vec2 uv) {
	if (ember_light != 0.0) {
		float warmth = smoothstep(0.11, 0.42, pixel.r - pixel.b) * smoothstep(0.38, 0.77, pixel.r);
		float glow = ember_light * warmth * region_weight(uv, ember_region);
		pixel.rgb += glow * vec3(1.0, 0.68, 0.27);
	}
	return pixel;
}

vec2 drawing_displacement(vec2 point, float blend) {
	vec2 delta = vec2(0.0);
	float total = 0.0;
	for (int i = 0; i < 5; i++) {
		vec2 anchor = mix(current_landmarks[i], following_landmarks[i], blend);
		vec2 difference = point - anchor;
		float distance_squared = dot(difference, difference);
		float weight = 1.0 / (0.006 + distance_squared);
		weight *= weight;
		delta += weight * (following_landmarks[i] - current_landmarks[i]);
		total += weight;
	}
	return delta / total;
}

void fragment() {
	vec4 base;
	float lit = 0.0;
	float dark = 0.0;
	vec2 toward = rim_dir * rim_width;
	if (pose_mix > 0.0) {
		vec2 displacement = drawing_displacement(pose_point, pose_mix);
		vec2 first_uv = (pose_point - pose_mix * displacement - current_box.xy) / current_box.zw;
		vec2 second_uv = (pose_point + (1.0 - pose_mix) * displacement - following_box.xy) / following_box.zw;
		vec4 first = shade_embers(texture(TEXTURE, first_uv), first_uv);
		vec4 second = shade_embers(texture(following, second_uv), second_uv);
		first.a *= inside_texture(first_uv);
		second.a *= inside_texture(second_uv);
		// Keep full shading over the shared silhouette and suppress detached echoes.
		float coverage = min(first.a, second.a);
		float ink_blend = mix(smoothstep(0.14, 0.86, pose_mix), pose_mix, coverage);
		vec4 merged = mix(vec4(first.rgb * first.a, first.a), vec4(second.rgb * second.a, second.a), ink_blend);
		base = vec4(merged.rgb / max(merged.a, 0.001), merged.a) * tint;
		float first_in = inside_texture(first_uv);
		float second_in = inside_texture(second_uv);
		lit = mix((1.0 - texture(TEXTURE, first_uv + toward).a) * first_in,
			(1.0 - texture(following, second_uv + toward).a) * second_in, ink_blend) * base.a;
		dark = mix((1.0 - texture(TEXTURE, first_uv - toward).a) * first_in,
			(1.0 - texture(following, second_uv - toward).a) * second_in, ink_blend) * base.a;
	} else {
		base = shade_embers(COLOR, UV);
		lit = (1.0 - texture(TEXTURE, UV + toward).a) * base.a;
		dark = (1.0 - texture(TEXTURE, UV - toward).a) * base.a;
	}
	base.rgb += rim_color.rgb * lit * rim_strength;
	base.rgb *= 1.0 - dark * shade_strength;
	base.rgb *= 1.0 - smoothstep(0.62, 1.0, UV.y) * ground_shade;
	COLOR = base;
	COLOR.rgb = mix(COLOR.rgb, ink.rgb, flash);
}
