shader_type spatial;
render_mode cull_disabled;

// Bespoke SUNSET CANYON track shader (ZERO plain grey asphalt!):
//   COLOR.r ("normal")    = Warm Terracotta-Ochre Compacted Red-Rock Canyon Trail
//                           with red-sand shoulder drifts, warm compacted tyre grooves,
//                           and crisp painted cream/turquoise Route-66 desert highway dashes!
//   COLOR.g ("timber")    = Weathered Old-West Railroad Mine-Trestle Timber Planks
//                           with cross-ties, iron bolt rails, and animated glowing golden
//                           speed chevrons on the Rim-Ledge split route & jump approach!
//   COLOR.b ("wet_stone") = Sun-Baked Striped Navajo Slickrock & Wet Oasis Canyon Stone
//                           with flowing turquoise spring shimmer & Fresnel glint along
//                           the Oasis River Gorge & Waterfall Sweeper!

uniform sampler2D dirt_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_nor : hint_normal, filter_linear_mipmap, repeat_enable;

uniform vec3 trail_base : source_color = vec3(0.68, 0.39, 0.23);
uniform vec3 trail_sand : source_color = vec3(0.76, 0.50, 0.30);
uniform vec3 dash_cream : source_color = vec3(0.95, 0.89, 0.74);
uniform vec3 dash_turquoise : source_color = vec3(0.18, 0.74, 0.72);
uniform vec3 timber_base : source_color = vec3(0.56, 0.36, 0.20);
uniform vec3 iron_rail : source_color = vec3(0.32, 0.28, 0.26);
uniform vec3 gold_chevron : source_color = vec3(1.00, 0.76, 0.18);
uniform vec3 slickrock_a : source_color = vec3(0.64, 0.34, 0.21);
uniform vec3 slickrock_b : source_color = vec3(0.74, 0.49, 0.30);
uniform vec3 oasis_sheen : source_color = vec3(0.28, 0.84, 0.82);

varying vec4 v_weights;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.3);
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

void vertex() {
	v_weights = COLOR;
}

void fragment() {
	float w_sum = max(v_weights.r + v_weights.g + v_weights.b, 0.001);
	float w_trail = v_weights.r / w_sum;
	float w_timber = v_weights.g / w_sum;
	float w_wet = v_weights.b / w_sum;

	float u = UV.x;
	float v = UV.y;
	float edge_dist = min(u, 1.0 - u);

	// 1. Warm Terracotta-Ochre Compacted Red-Rock Canyon Trail (normalized around 1.0!)
	vec2 d_uv = vec2(u * 2.5, v * 1.35);
	vec3 d_tex = texture(dirt_diff, d_uv).rgb;
	float d_r = texture(dirt_rough, d_uv).r;
	float d_luma = dot(d_tex, vec3(0.299, 0.587, 0.114));
	float d_detail = mix(0.84, 1.14, clamp(d_luma * 2.15, 0.0, 1.0));
	float dune_n = vnoise(vec2(u * 6.0, v * 2.4));
	vec3 trail_col = mix(trail_base, trail_sand, dune_n * 0.42) * d_detail;

	// Warm compacted tyre grooves along left & right racing lanes
	float groove = exp(-pow((u - 0.30) * 7.2, 2.0)) + exp(-pow((u - 0.70) * 7.2, 2.0));
	trail_col = mix(trail_col, trail_col * 0.80, clamp(groove * 0.46, 0.0, 0.46));

	// Windblown red-ochre desert sand shoulder drifts along outer edges
	float sand_drift = (1.0 - smoothstep(0.015, 0.22, edge_dist)) * (0.65 + 0.35 * vnoise(vec2(u * 14.0, v * 7.0)));
	trail_col = mix(trail_col, trail_sand * 1.06, clamp(sand_drift * 0.62, 0.0, 0.62));

	// Crisp painted cream & turquoise Route-66 desert highway edge stripes & center dashes!
	float edge_stripe = (1.0 - smoothstep(0.062, 0.072, edge_dist)) * smoothstep(0.036, 0.046, edge_dist);
	trail_col = mix(trail_col, dash_cream, edge_stripe * 0.88);
	float turq_trim = (1.0 - smoothstep(0.026, 0.034, edge_dist)) * smoothstep(0.012, 0.020, edge_dist);
	trail_col = mix(trail_col, dash_turquoise, turq_trim * 0.86);
	float center_dash = (1.0 - smoothstep(0.010, 0.020, abs(u - 0.5))) * step(0.42, fract(v * 0.78));
	float dash_alt = step(0.5, fract(floor(v * 0.78) * 0.5));
	vec3 center_col = mix(dash_cream, dash_turquoise, dash_alt * 0.35);
	trail_col = mix(trail_col, center_col, center_dash * 0.86);

	// 2. Weathered Old-West Railroad Mine-Trestle Timber Planks + Golden Boost Chevrons
	float plank_id = floor(v * 7.6);
	float plank_f = fract(v * 7.6);
	float plank_seam = smoothstep(0.0, 0.075, plank_f) * (1.0 - smoothstep(0.925, 1.0, plank_f));
	float plank_var = hash21(vec2(plank_id, 11.7));
	vec3 wood_tex = texture(bark_diff, vec2(v * 2.1, u * 3.6 + plank_var)).rgb;
	float wood_luma = dot(wood_tex, vec3(0.299, 0.587, 0.114));
	float wood_detail = mix(0.84, 1.16, clamp(wood_luma * 2.35, 0.0, 1.0));
	vec3 timber_col = timber_base * wood_detail * mix(0.88, 1.14, plank_var);
	timber_col *= mix(0.48, 1.0, plank_seam);

	// Recessed Old-West iron railroad runner rails & bolt heads near both edges
	float rail_band = (1.0 - smoothstep(0.010, 0.022, abs(u - 0.16))) + (1.0 - smoothstep(0.010, 0.022, abs(u - 0.84)));
	float bolt = 1.0 - smoothstep(0.14, 0.32, length(vec2((abs(u - 0.5) - 0.34) * 20.0, (plank_f - 0.5) * 2.0)));
	timber_col = mix(timber_col, iron_rail, clamp(rail_band * 0.88 + bolt * 0.55, 0.0, 0.90));
	float outer_guard = 1.0 - smoothstep(0.044, 0.068, edge_dist);
	timber_col = mix(timber_col, vec3(0.44, 0.25, 0.14), outer_guard * 0.72);

	// Animated glowing golden Old-West speed chevrons down the center of the timber trestle!
	float chev_v = fract(v * 0.82 - TIME * 1.55 + abs(u - 0.5) * 1.60);
	float chev_mask = smoothstep(0.14, 0.21, chev_v) * (1.0 - smoothstep(0.29, 0.36, chev_v))
		* (1.0 - smoothstep(0.19, 0.28, abs(u - 0.5)));
	vec3 timber_emit = gold_chevron * (chev_mask * 1.55);

	// 3. Sun-Baked Striped Navajo Slickrock & Wet Oasis Canyon Stone
	float strata_wave = sin(u * 14.0 + vnoise(vec2(u * 3.5, v * 2.2)) * 2.6 + v * 1.4) * 0.5 + 0.5;
	float strata_fine = sin(u * 32.0 + v * 3.8) * 0.5 + 0.5;
	vec3 wet_col = mix(slickrock_a, slickrock_b, strata_wave * 0.72 + strata_fine * 0.28) * d_detail;

	// Flowing turquoise oasis spring water sheet & golden-sky Fresnel glint!
	float spring_flow = vnoise(vec2(u * 4.8 + TIME * 1.15, v * 3.4 - TIME * 0.65));
	float spring_streak = smoothstep(0.56, 0.84, spring_flow);
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.8);
	wet_col = mix(wet_col, oasis_sheen, clamp(fresnel * 0.44 + spring_streak * 0.34, 0.0, 0.66));
	float foam_rib = smoothstep(0.76, 0.90, spring_flow) * (1.0 - smoothstep(0.04, 0.30, edge_dist));
	wet_col = mix(wet_col, vec3(0.92, 0.97, 0.96), foam_rib * 0.55);

	ALBEDO = trail_col * w_trail + timber_col * w_timber + wet_col * w_wet;
	EMISSION = timber_emit * w_timber;

	// Tangent-space normal maps live in [0..1]; never call normalize() on NORMAL_MAP!
	vec3 n_dirt = texture(dirt_nor, d_uv).rgb;
	vec3 n_wood = texture(bark_nor, vec2(v * 2.1, u * 3.6)).rgb;
	NORMAL_MAP = clamp(n_dirt * (w_trail + w_wet) + n_wood * w_timber, vec3(0.0), vec3(1.0));
	NORMAL_MAP_DEPTH = mix(0.56, 0.42, w_wet);

	float rough_trail = clamp(0.74 + (d_r - 0.5) * 0.18, 0.56, 0.90);
	float rough_timber = mix(0.66, 0.44, clamp(rail_band, 0.0, 1.0));
	float rough_wet = mix(0.16, 0.38, foam_rib);
	ROUGHNESS = rough_trail * w_trail + rough_timber * w_timber + rough_wet * w_wet;
	METALLIC = 0.02 * w_trail + clamp(rail_band * 0.22, 0.0, 0.22) * w_timber + 0.04 * w_wet;
	SPECULAR = mix(0.34, 0.86, w_wet + rail_band * 0.35 * w_timber);
}
