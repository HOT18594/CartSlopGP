shader_type spatial;
render_mode cull_disabled;

// Bespoke STADIUM CIRCUIT track shader (zero default grey asphalt!):
//   COLOR.r = Coated deep indigo-slate championship racing tarmac with tire-wear
//             sheen, crisp white dashed centerlines, and animated pulsing cyan/gold
//             embedded LED pace strips along both road edges.
//   COLOR.g = Contrasting terracotta-ochre compacted clay rallycross infield sector
//             with stylized wheel ruts and painted chalk edge lines.
//   COLOR.b = Skywalk Jump elevated championship speed deck with animated glowing
//             forward cyan boost chevrons.

uniform sampler2D tarmac_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tarmac_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D clay_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D clay_nor : hint_normal, filter_linear_mipmap, repeat_enable;

uniform vec3 tarmac_base : source_color = vec3(0.16, 0.20, 0.31);
uniform vec3 tarmac_groove : source_color = vec3(0.10, 0.13, 0.22);
uniform vec3 clay_tint : source_color = vec3(0.94, 0.56, 0.32);
uniform vec3 led_cyan : source_color = vec3(0.16, 0.92, 1.00);
uniform vec3 led_gold : source_color = vec3(1.00, 0.80, 0.22);
uniform float pulse_speed = 3.2;

varying vec4 v_weights;

void vertex() {
	v_weights = COLOR;
}

void fragment() {
	float w_sum = max(v_weights.r + v_weights.g + v_weights.b, 0.001);
	float w_tarmac = v_weights.r / w_sum;
	float w_clay = v_weights.g / w_sum;
	float w_deck = v_weights.b / w_sum;

	float u = UV.x;
	float v = UV.y;
	vec2 tile_uv = vec2(u * 3.0, v * 1.4);

	// 1. Coated Indigo-Slate Championship Tarmac
	float r_tex = texture(tarmac_rough, tile_uv * 2.0).r;
	// Racing grooves at u ~ 0.30 and 0.70
	float groove = exp(-pow((u - 0.30) * 8.0, 2.0)) + exp(-pow((u - 0.70) * 8.0, 2.0));
	vec3 tarmac_col = mix(tarmac_base, tarmac_groove, clamp(groove * 0.55 + (1.0 - r_tex) * 0.22, 0.0, 0.78));

	// Crisp white dashed centerline + subtle painted side shoulder line
	float dash = step(0.45, fract(v * 0.95));
	float center_line = (1.0 - smoothstep(0.008, 0.014, abs(u - 0.5))) * dash;
	float edge_dist = min(u, 1.0 - u);
	float paint_edge = (1.0 - smoothstep(0.064, 0.072, edge_dist)) * smoothstep(0.044, 0.050, edge_dist);
	tarmac_col = mix(tarmac_col, vec3(0.94, 0.96, 1.0), clamp(center_line * 0.82 + paint_edge * 0.65, 0.0, 0.92));

	// Embedded animated LED pace strips along both edges (cyan inner, gold outer accent)
	float led_band = (1.0 - smoothstep(0.030, 0.040, edge_dist)) * smoothstep(0.010, 0.018, edge_dist);
	float led_chase = 0.58 + 0.42 * sin(v * 6.28318 * 1.2 - TIME * pulse_speed);
	float led_seg = smoothstep(0.15, 0.28, fract(v * 1.8 - TIME * pulse_speed * 0.22));
	vec3 led_col = mix(led_cyan, led_gold, 1.0 - smoothstep(0.014, 0.025, edge_dist));
	vec3 tarmac_emit = led_col * led_band * (0.95 + 1.15 * led_chase * led_seg);

	// 2. Terracotta-Ochre Rallycross Clay Sector
	vec3 clay_sample = texture(clay_diff, tile_uv * 1.6).rgb;
	vec3 clay_col = clay_sample * clay_tint * 1.28;
	// Darker compacted tire ruts & brighter dry outer berm
	clay_col = mix(clay_col, clay_col * 0.76, clamp(groove * 0.52, 0.0, 0.55));
	float clay_edge = (1.0 - smoothstep(0.042, 0.055, edge_dist)) * smoothstep(0.015, 0.026, edge_dist);
	clay_col = mix(clay_col, vec3(0.96, 0.92, 0.82), clay_edge * 0.55);

	// 3. Skywalk Elevated Boost Deck (glowing animated forward chevrons!)
	vec3 deck_col = vec3(0.12, 0.22, 0.40);
	float chev_v = fract(v * 1.4 - TIME * 2.1 + abs(u - 0.5) * 1.6);
	float chev_mask = smoothstep(0.15, 0.22, chev_v) * (1.0 - smoothstep(0.44, 0.52, chev_v))
		* (1.0 - smoothstep(0.34, 0.42, abs(u - 0.5)));
	float deck_rail = 1.0 - smoothstep(0.04, 0.07, edge_dist);
	vec3 deck_emit = led_cyan * (chev_mask * 2.4 + deck_rail * 1.4);

	// Blend all three surfaces seamlessly by vertex weights
	ALBEDO = tarmac_col * w_tarmac + clay_col * w_clay + deck_col * w_deck;
	EMISSION = tarmac_emit * w_tarmac + deck_emit * w_deck;

	vec3 n_tarmac = texture(tarmac_nor, tile_uv * 2.0).rgb;
	vec3 n_clay = texture(clay_nor, tile_uv * 1.6).rgb;
	NORMAL_MAP = clamp(n_tarmac * (w_tarmac + w_deck) + n_clay * w_clay, vec3(0.0), vec3(1.0));
	NORMAL_MAP_DEPTH = mix(0.45, 0.85, w_clay);

	float rough_tarmac = mix(0.42, 0.28, clamp(groove * 0.7, 0.0, 1.0)) + (r_tex - 0.5) * 0.14;
	ROUGHNESS = clamp(rough_tarmac * w_tarmac + 0.86 * w_clay + 0.24 * w_deck, 0.16, 0.94);
	METALLIC = 0.08 * w_tarmac + 0.22 * w_deck;
	SPECULAR = mix(0.62, 0.24, w_clay);
}
