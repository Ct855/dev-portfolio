shader_type canvas_item;

float grain_at(vec2 point) {
	vec3 h = fract(vec3(point.xyx) * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void fragment() {
	vec2 pixel = floor(FRAGCOORD.xy);
	float fleck = grain_at(pixel);
	float fiber = grain_at(floor(pixel / vec2(5.0, 1.8)));
	COLOR.rgb *= 0.91 + fleck * 0.12 + fiber * 0.07;
}
