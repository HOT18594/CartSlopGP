shader_type spatial;
render_mode cull_disabled;

// Bespoke SHIPYARD / DOCKYARD QUAY track shader (ZERO plain grey asphalt!):
//   COLOR.r = Sunlit Harbor Pier Concrete with crisp expansion-joint slab grid,
//             painted yellow/black diagonal maritime hazard edge borders, subtle
//             tyre wear & crisp white port lane markings.
//   COLOR.g = Ribbed Rust-Red Industrial Cargo Ship Steel Deck ("SS SLOPFREIGHT"
//             & Elevated Container Catwalk): corrugated steel deck ribs, yellow/black
//             cross-deck hazard bands, and animated glowing cyan maritime boost chevrons!
//   COLOR.b = Weathered Wet Timber Seawall Wharf & Drawbridge Planks: transverse
//             harbor wharf timbers with glossy ocean spray specular sheen & salt edges.

uniform sampler2D pier_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D pier_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D pier_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_nor : hint_normal, filter_linear_mipmap, repeat_enable;

uniform vec3 pier_tint : source_color = vec3(0.56, 0.54, 0.49);
uniform vec3 ship_steel_base : source_color = vec3(0.68, 0.27, 0.18);
uniform vec3 ship_steel_rib : source_color = vec3(0.46, 0.17, 0.12);
uniform vec3 hazard_yellow : source_color = vec3(0.95, 0.74, 0.12);
uniform vec3 hazard_black : source_color = vec3(0.14, 0.17, 0.22);
uniform vec3 cyan_glow : source_color = vec3(0.14, 0.88, 0.98);
uniform vec3 wharf_tint : source_color = vec3(0.60, 0.42, 0.25);

varying vec4 v_weights;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.3);
	return fract(p.x * p.y);
}

void vertex() {
	v_weights = COLOR;
}

void fragment() {
	float w_sum = max(v_weights.r + v_weights.g + v_weights.b, 0.001);
	float w_pier = v_weights.r / w_sum;
	float w_ship = v_weights.g / w_sum;
	float w_wharf = v_weights.b / w_sum;

	float u = UV.x;
	float v = UV.y;
	float edge_dist = min(u, 1.0 - u);

	// 1. Weathered Coastal Harbor Pier Concrete + Yellow/Black Diagonal Maritime Hazard Borders
	// Normalize concrete detail around 1.0 so pier reads as realistic warm concrete (never black, never snow-white!)
	vec2 p_uv = vec2(u * 2.4, v * 1.4);
	vec3 p_tex = texture(pier_diff, p_uv).rgb;
	float p_r = texture(pier_rough, p_uv).r;
	float p_luma = dot(p_tex, vec3(0.299, 0.587, 0.114));
	float p_detail = mix(0.84, 1.12, clamp(p_luma * 2.1, 0.0, 1.0));
	vec3 pier_col = pier_tint * p_detail;
	// Crisp concrete expansion joint slabs
	float joint_u = 1.0 - smoothstep(0.015, 0.032, abs(fract(u * 3.0) - 0.5) * 2.0);
	float joint_v = 1.0 - smoothstep(0.015, 0.032, abs(fract(v * 0.85) - 0.5) * 2.0);
	pier_col *= mix(1.0, 0.76, max(joint_u, joint_v) * 0.72);
	// Realistic darker rubber tyre racing grooves
	float groove = exp(-pow((u - 0.30) * 7.5, 2.0)) + exp(-pow((u - 0.70) * 7.5, 2.0));
	pier_col = mix(pier_col, pier_col * 0.82, clamp(groove * 0.42, 0.0, 0.42));
	// Crisp yellow/black diagonal maritime caution border along both pier road edges!
	float haz_band = (1.0 - smoothstep(0.076, 0.088, edge_dist)) * smoothstep(0.012, 0.022, edge_dist);
	float diag = step(0.5, fract((u * 12.0 + v * 2.8) * 1.1));
	vec3 haz_col = mix(hazard_black, hazard_yellow, diag);
	pier_col = mix(pier_col, haz_col, haz_band * 0.96);
	// Crisp dashed white dockyard centerline
	float center_dash = (1.0 - smoothstep(0.008, 0.016, abs(u - 0.5))) * step(0.44, fract(v * 0.85));
	pier_col = mix(pier_col, vec3(0.92, 0.94, 0.96), center_dash * 0.84);

	// 2. Ribbed Bright Rust-Red Industrial Cargo Ship Steel Deck ("SS SLOPFREIGHT" & Catwalk)
	float rib_pattern = 0.5 + 0.5 * sin(u * 6.28318 * 14.0);
	float deck_plate_v = 1.0 - smoothstep(0.02, 0.05, abs(fract(v * 1.35) - 0.5) * 2.0);
	vec3 ship_col = mix(ship_steel_rib, ship_steel_base, smoothstep(0.22, 0.78, rib_pattern));
	ship_col *= mix(0.92, 1.08, p_detail - 0.90);
	ship_col *= mix(1.0, 0.82, deck_plate_v * 0.55);
	// Bold yellow/black diagonal hazard safety bands along cargo deck edges & periodic deck crossings
	float ship_edge_haz = (1.0 - smoothstep(0.068, 0.082, edge_dist)) * smoothstep(0.010, 0.020, edge_dist);
	float cross_haz = 1.0 - smoothstep(0.05, 0.08, abs(fract(v * 0.25) - 0.5));
	float cross_diag = step(0.5, fract(u * 14.0 + v * 3.0));
	ship_col = mix(ship_col, mix(hazard_black, hazard_yellow, diag), ship_edge_haz * 0.96);
	ship_col = mix(ship_col, mix(hazard_black, hazard_yellow, cross_diag), cross_haz * 0.76 * smoothstep(0.08, 0.14, edge_dist));
	// Animated glowing cyan maritime speed chevrons pulsing down the center of the cargo ship deck!
	float chev_v = fract(v * 0.85 - TIME * 1.65 + abs(u - 0.5) * 1.55);
	float chev_mask = smoothstep(0.14, 0.21, chev_v) * (1.0 - smoothstep(0.29, 0.36, chev_v))
		* (1.0 - smoothstep(0.20, 0.28, abs(u - 0.5)));
	vec3 ship_emit = cyan_glow * (chev_mask * 1.85);

	// 3. Sunlit Honey-Cedar Wet Timber Seawall Wharf & Bascule Drawbridge Planks
	float plank_id = floor(v * 7.2);
	float plank_f = fract(v * 7.2);
	float plank_seam = smoothstep(0.0, 0.07, plank_f) * (1.0 - smoothstep(0.93, 1.0, plank_f));
	float plank_var = hash21(vec2(plank_id, 7.3));
	vec3 wood_tex = texture(wood_diff, vec2(v * 2.0, u * 3.5 + plank_var)).rgb;
	float wood_luma = dot(wood_tex, vec3(0.299, 0.587, 0.114));
	float wood_detail = mix(0.84, 1.16, clamp(wood_luma * 2.4, 0.0, 1.0));
	vec3 wharf_col = wharf_tint * wood_detail * mix(0.90, 1.12, plank_var);
	wharf_col *= mix(0.52, 1.0, plank_seam);
	// Wet sea-spray Fresnel gleam on the harbor wharf planks
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.2);
	wharf_col = mix(wharf_col, vec3(0.82, 0.96, 1.00), fresnel * 0.32);
	float wharf_trim = 1.0 - smoothstep(0.046, 0.068, edge_dist);
	wharf_col = mix(wharf_col, hazard_yellow, wharf_trim * 0.62);

	ALBEDO = pier_col * w_pier + ship_col * w_ship + wharf_col * w_wharf;
	EMISSION = ship_emit * w_ship;

	// Tangent-space normal maps live in [0..1] where flat = (0.5, 0.5, 1.0); never normalize()!
	vec3 n_pier = texture(pier_nor, p_uv).rgb;
	vec3 n_wood = texture(wood_nor, vec2(v * 2.0, u * 3.5)).rgb;
	NORMAL_MAP = clamp(n_pier * (w_pier + w_ship) + n_wood * w_wharf, vec3(0.0), vec3(1.0));
	NORMAL_MAP_DEPTH = mix(0.45, 0.62, w_wharf);

	float rough_pier = clamp(0.68 + (p_r - 0.5) * 0.18, 0.50, 0.84);
	float rough_ship = mix(0.38, 0.56, rib_pattern);
	float rough_wharf = mix(0.30, 0.54, plank_seam);
	ROUGHNESS = rough_pier * w_pier + rough_ship * w_ship + rough_wharf * w_wharf;
	METALLIC = 0.02 * w_pier + 0.08 * w_ship + 0.02 * w_wharf;
	SPECULAR = mix(0.42, 0.68, w_ship + w_wharf * 0.5);
}
