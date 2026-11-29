shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

// Multi-layered translucent cascading waterfall sheet:
//   * High-speed vertical flow streaks across two scrolling turbulence layers
//   * Soft feathered lateral edges & foaming plunge-pool base transition
//   * Specular wet highlights & gentle vertex billowing

uniform vec3 water_tint : source_color = vec3(0.36, 0.80, 0.88);
uniform vec3 foam_tint : source_color = vec3(0.95, 0.99, 1.0);
uniform float cascade_speed = 1.65;
uniform float streak_scale = 5.5;
uniform float mist_fade_bottom = 0.16;
uniform float edge_feather = 0.14;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float streaks(vec2 uv) {
	float a = vnoise(uv * vec2(streak_scale, streak_scale * 0.35));
	float b = vnoise(uv * vec2(streak_scale * 2.1, streak_scale * 0.65) + vec2(4.2, 1.7));
	float c = vnoise(uv * vec2(streak_scale * 4.3, streak_scale * 1.1) - vec2(1.9, 6.1));
	return a * 0.5 + b * 0.33 + c * 0.17;
}

void vertex() {
	float billow = sin(UV.y * 8.0 - TIME * 7.5 + UV.x * 5.0) * 0.18;
	float edge_damp = sin(clamp(UV.x, 0.0, 1.0) * 3.14159);
	VERTEX += NORMAL * billow * edge_damp * (0.3 + 0.7 * UV.y);
}

void fragment() {
	vec2 uv1 = vec2(UV.x, UV.y - TIME * cascade_speed);
	vec2 uv2 = vec2(UV.x * 1.35 + 0.17, UV.y * 1.15 - TIME * cascade_speed * 1.38);
	float s1 = streaks(uv1);
	float s2 = streaks(uv2);
	float flow = s1 * 0.58 + s2 * 0.42;

	// Extra frothy whitewater at the crest lip (UV.y near 0) and plunge impact (UV.y near 1)
	float crest_foam = (1.0 - smoothstep(0.0, 0.18, UV.y)) * 0.85;
	float plunge_foam = smoothstep(1.0 - mist_fade_bottom * 1.6, 1.0, UV.y) * 0.92;
	float streak_foam = smoothstep(0.46, 0.76, flow);
	float foam = clamp(max(streak_foam, max(crest_foam, plunge_foam)), 0.0, 1.0);

	// Soft vertical & horizontal edge feathering
	float side_mask = smoothstep(0.0, edge_feather, UV.x) * (1.0 - smoothstep(1.0 - edge_feather, 1.0, UV.x));
	float top_mask = smoothstep(0.0, 0.04, UV.y);
	float bot_mask = 1.0 - smoothstep(1.0 - mist_fade_bottom, 1.0, UV.y);
	float body_alpha = side_mask * top_mask * mix(0.62, 0.96, foam) * mix(0.55, 1.0, bot_mask);

	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.5);

	ALBEDO = mix(water_tint, foam_tint, clamp(foam + fresnel * 0.25, 0.0, 1.0));
	ROUGHNESS = mix(0.14, 0.55, foam);
	SPECULAR = 0.65;
	EMISSION = foam_tint * (foam * 0.14 + plunge_foam * 0.16);
	ALPHA = clamp(body_alpha, 0.0, 0.96);
}
