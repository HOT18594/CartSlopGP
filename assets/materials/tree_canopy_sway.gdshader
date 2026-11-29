shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

// AAA Stylized Tree Canopy Leaf & Redwood Frond Shader:
//   * Crisp alpha-scissored organic leaf/frond silhouettes (leaf_broad / leaf_frond)
//   * Luminance-preserving recoloring so olive-green leaf textures tint cleanly into
//     fiery autumn crimson, scarlet, burnt orange, gold, AND lush evergreen redwoods
//   * Local crown height & radial depth shading (rich shaded interior -> sunlit outer tips)
//   * Live wind breeze rustle in VERTEX + translucent sun BACKLIGHT glow!

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;
uniform float alpha_cutoff : hint_range(0.1, 0.8) = 0.40;
uniform float wind_strength : hint_range(0.0, 0.6) = 0.22;
uniform float wind_speed : hint_range(0.2, 4.0) = 1.65;
uniform float sun_tip_boost : hint_range(0.0, 0.6) = 0.28;
uniform float interior_ao : hint_range(0.2, 0.9) = 0.56;
uniform vec3 sun_highlight_tint : source_color = vec3(1.06, 0.94, 0.68);
uniform float backlight_strength : hint_range(0.0, 1.0) = 0.42;

varying vec3 v_inst_col;
varying float v_crown_ao;
varying float v_sun_lift;

void vertex() {
	// Per-instance colour from MultiMesh (or white fallback)
	v_inst_col = COLOR.rgb;

	// Local crown position drives organic interior occlusion & sunlit upper-outer tips
	float radial = clamp(length(VERTEX.xz) * 1.15, 0.0, 1.0);
	float height_t = clamp((VERTEX.y + 0.15) * 0.95, 0.0, 1.0);
	v_crown_ao = mix(interior_ao, 1.0, clamp(radial * 0.65 + height_t * 0.45, 0.0, 1.0));
	v_sun_lift = smoothstep(0.25, 0.95, height_t * 0.65 + radial * 0.35);

	// Gentle, cohesive Smoky Mountain breeze swaying the whole crown smoothly
	vec3 world_origin = MODEL_MATRIX[3].xyz;
	float tree_phase = world_origin.x * 0.09 + world_origin.z * 0.07;
	float leaf_phase = VERTEX.x * 2.1 + VERTEX.y * 1.8 + VERTEX.z * 2.4;
	float gust = sin(TIME * wind_speed + tree_phase) * 0.78
		+ sin(TIME * (wind_speed * 1.85) + tree_phase * 1.4 + leaf_phase) * 0.22;
	float sway_mask = clamp(radial * 0.72 + height_t * 0.35, 0.12, 1.0);
	VERTEX.x += gust * wind_strength * 0.075 * sway_mask;
	VERTEX.z += cos(TIME * (wind_speed * 1.25) + tree_phase + leaf_phase * 0.45) * wind_strength * 0.055 * sway_mask;
	VERTEX.y += sin(TIME * (wind_speed * 1.55) + leaf_phase * 0.6) * wind_strength * 0.022 * sway_mask;
}

void fragment() {
	vec4 tex = texture(leaf_tex, UV);
	if (tex.a < alpha_cutoff) {
		discard;
	}

	// Extract natural leaf vein & soft tonal variation without muddy green multiplication
	float luma = dot(tex.rgb, vec3(0.30, 0.59, 0.11));
	float vein_mod = clamp(0.74 + luma * 0.72, 0.62, 1.24);

	// Subtle warm golden sun-dapple on upper outer leaves
	vec3 base_col = v_inst_col * vein_mod * v_crown_ao;
	vec3 sunlit = mix(base_col, base_col * sun_highlight_tint + vec3(0.06, 0.03, 0.0), v_sun_lift * sun_tip_boost);

	ALBEDO = clamp(sunlit, vec3(0.02), vec3(1.0));
	ROUGHNESS = 0.76;
	SPECULAR = 0.22;
	METALLIC = 0.0;
	BACKLIGHT = clamp(v_inst_col * (0.65 + 0.45 * v_sun_lift), vec3(0.0), vec3(1.0)) * backlight_strength;
	ALPHA = 1.0;
}
