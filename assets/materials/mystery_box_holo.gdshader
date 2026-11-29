shader_type spatial;
render_mode blend_mix, cull_disabled, specular_schlick_ggx;

// Stylized AAA holographic/iridescent crystal-glass shader for the Mystery Box cube.
// Blends electric cyan, royal magenta, and championship gold with Fresnel iridescence,
// crisp glowing bevel edges, a translucent crystal core, internal starlight sparkles,
// and a pickup/respawn burst flash uniform.

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float time_speed = 1.0;
uniform float opacity : hint_range(0.1, 1.0) = 0.74;
uniform vec3 color_cyan : source_color = vec3(0.04, 0.90, 1.0);
uniform vec3 color_magenta : source_color = vec3(0.98, 0.18, 0.88);
uniform vec3 color_gold : source_color = vec3(1.0, 0.84, 0.20);

varying vec3 v_local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 holo_palette(float t) {
	float phase = fract(t) * 3.0;
	if (phase < 1.0) {
		return mix(color_cyan, color_magenta, smoothstep(0.0, 1.0, phase));
	} else if (phase < 2.0) {
		return mix(color_magenta, color_gold, smoothstep(0.0, 1.0, phase - 1.0));
	}
	return mix(color_gold, color_cyan, smoothstep(0.0, 1.0, phase - 2.0));
}

float sparkle_layer(vec2 uv, float scale, float t) {
	vec2 gv = fract(uv * scale) - 0.5;
	vec2 id = floor(uv * scale);
	float rnd = hash21(id);
	vec2 offset = vec2(rnd - 0.5, fract(rnd * 31.7) - 0.5) * 0.52;
	vec2 d = gv - offset;
	float dist = length(d);
	float star_cross = exp(-abs(d.x) * 28.0) * exp(-abs(d.y) * 7.5)
		+ exp(-abs(d.y) * 28.0) * exp(-abs(d.x) * 7.5);
	float dot_core = 1.0 - smoothstep(0.0, 0.14, dist);
	float twinkle = pow(0.5 + 0.5 * sin(t * (3.2 + rnd * 4.5) + rnd * 6.28318), 5.0);
	float gate = step(0.62, rnd);
	return (dot_core * 0.7 + star_cross * 0.65) * twinkle * gate;
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	float t = TIME * time_speed;
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndotv = clamp(abs(dot(n, v)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.2);

	// Diagonal flowing rainbow-gold iridescence across faces and viewing angles.
	float flow = (v_local_pos.x * 0.34 + v_local_pos.y * 0.46 + v_local_pos.z * 0.28)
		+ fresnel * 0.58 + t * 0.28;
	vec3 irid_a = holo_palette(flow);
	vec3 irid_b = holo_palette(flow + 0.33);
	vec3 crystal_col = mix(irid_a, irid_b, fresnel * 0.72);

	// Crisp bright edge bevel highlights around each cube face.
	float edge_dist = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float outer_bevel = 1.0 - smoothstep(0.018, 0.075, edge_dist);
	float inner_trim = (1.0 - smoothstep(0.0, 0.018, abs(edge_dist - 0.11))) * 0.55;
	float bevel_mask = clamp(outer_bevel + inner_trim, 0.0, 1.0);
	vec3 bevel_col = mix(color_gold, vec3(1.0, 0.99, 0.92), outer_bevel * 0.65);

	// Translucent glowing crystal core pulsing softly at face center.
	vec2 centered = UV - 0.5;
	float center_glow = exp(-dot(centered, centered) * 7.5);
	float core_pulse = 0.78 + 0.22 * sin(t * 3.8 + v_local_pos.y * 2.0);
	vec3 core_col = mix(color_cyan, color_gold, 0.42 + 0.32 * sin(t * 2.1));

	// Animated internal starlight sparkles (two counter-drifting parallax layers).
	vec2 drift_a = UV + vec2(t * 0.05, -t * 0.07);
	vec2 drift_b = UV + vec2(-t * 0.04, t * 0.06);
	float stars = sparkle_layer(drift_a, 7.0, t) + sparkle_layer(drift_b, 11.0, t * 1.25) * 0.85;
	vec3 star_col = mix(vec3(1.0, 0.98, 0.88), color_cyan, 0.28) * stars * 1.85;

	vec3 base_albedo = mix(crystal_col * 0.88, bevel_col, bevel_mask * 0.72);
	vec3 emit = crystal_col * (0.52 + fresnel * 1.15)
		+ core_col * center_glow * core_pulse * 0.82
		+ bevel_col * bevel_mask * 1.35
		+ star_col;

	// Pickup / respawn flash pushes to blazing championship white-gold.
	vec3 flash_col = vec3(1.0, 0.97, 0.85);
	ALBEDO = mix(base_albedo, flash_col, flash_amount);
	EMISSION = mix(emit, flash_col * 3.6, flash_amount);
	METALLIC = 0.24;
	ROUGHNESS = 0.08;
	SPECULAR = 0.95;

	float base_alpha = clamp(opacity * 0.68 + fresnel * 0.36 + bevel_mask * 0.32 + stars * 0.25, 0.32, 0.96);
	ALPHA = mix(base_alpha, 1.0, flash_amount);
}
