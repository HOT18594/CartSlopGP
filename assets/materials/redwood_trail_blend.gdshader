shader_type spatial;
render_mode cull_disabled;

// Bespoke REDWOOD VALLEY track shader (zero grey asphalt!):
//   COLOR.r = Warm compacted autumn forest dirt trail (terracotta/ochre earth,
//             compacted tire ruts, dappled fallen crimson/orange/gold leaves on edges)
//   COLOR.g = Weathered cedar timber logging bridge planks (transverse planks,
//             woodgrain streaks, recessed plank seams, mossy outer rims)
//   COLOR.b = Glistening wet mossy slate stone (Waterfall Pass-By: wet flagstones,
//             low roughness, animated flowing sheet water shimmer & Fresnel reflection)

uniform sampler2D dirt_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_nor : hint_normal, filter_linear_mipmap, repeat_enable;

uniform vec3 dirt_tint : source_color = vec3(1.12, 0.78, 0.48);
uniform vec3 timber_tint : source_color = vec3(0.92, 0.64, 0.40);
uniform vec3 wet_stone_col : source_color = vec3(0.32, 0.39, 0.41);
uniform vec3 moss_col : source_color = vec3(0.24, 0.44, 0.18);
uniform vec3 sky_glint : source_color = vec3(0.84, 0.92, 0.96);

varying vec4 v_weights;
varying vec3 v_world_pos;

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
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float w_sum = max(v_weights.r + v_weights.g + v_weights.b, 0.001);
	float w_dirt = v_weights.r / w_sum;
	float w_timber = v_weights.g / w_sum;
	float w_wet = v_weights.b / w_sum;

	float u = UV.x;
	float v = UV.y;
	float edge_dist = min(u, 1.0 - u);
	vec2 d_uv = vec2(u * 2.6, v * 1.4);

	// 1. Compacted Autumn Forest Dirt Trail
	vec3 d_tex = texture(dirt_diff, d_uv).rgb;
	float d_r = texture(dirt_rough, d_uv).r;
	vec3 dirt_col = d_tex * dirt_tint * 1.18;
	// Twin compacted wheel ruts + soft warm center crown
	float rut = exp(-pow((u - 0.30) * 7.5, 2.0)) + exp(-pow((u - 0.70) * 7.5, 2.0));
	dirt_col = mix(dirt_col, dirt_col * 0.74, clamp(rut * 0.48, 0.0, 0.5));
	// Dappled crimson/orange/gold fallen autumn leaf litter concentrated on trail margins!
	float shoulder_band = 1.0 - smoothstep(0.02, 0.28, edge_dist);
	float leaf_cell = vnoise(vec2(u * 24.0, v * 18.0));
	float leaf_mask = smoothstep(0.62 - shoulder_band * 0.32, 0.78 - shoulder_band * 0.24, leaf_cell);
	float leaf_hue = hash21(floor(vec2(u * 24.0, v * 18.0)));
	vec3 leaf_c = mix(vec3(0.84, 0.22, 0.09), vec3(0.96, 0.62, 0.12), leaf_hue);
	dirt_col = mix(dirt_col, leaf_c, leaf_mask * (0.28 + 0.68 * shoulder_band));
	// Hint of mossy earth at the very outermost shoulder
	float edge_moss = 1.0 - smoothstep(0.0, 0.06, edge_dist);
	dirt_col = mix(dirt_col, moss_col, edge_moss * 0.55);

	// 2. Weathered Cedar Timber Bridge Planks (transverse boards across u)
	float plank_id = floor(v * 7.5);
	float plank_f = fract(v * 7.5);
	float seam = smoothstep(0.0, 0.07, plank_f) * (1.0 - smoothstep(0.93, 1.0, plank_f));
	float plank_var = hash21(vec2(plank_id, 3.1));
	vec3 wood_grain = texture(bark_diff, vec2(v * 2.2, u * 3.8 + plank_var)).rgb;
	vec3 timber_col = wood_grain * timber_tint * mix(0.82, 1.18, plank_var) * 1.35;
	timber_col *= mix(0.32, 1.0, seam);
	// Outer runner timber beams & moss
	float runner = 1.0 - smoothstep(0.04, 0.07, edge_dist);
	timber_col = mix(timber_col, timber_col * 0.72 + moss_col * 0.25, runner);

	// 3. Glistening Wet Mossy Slate Stone (Waterfall Pass-By)
	vec2 st_uv = vec2(u * 6.5, v * 4.5);
	float stone_n = vnoise(st_uv);
	float stone_n2 = vnoise(st_uv * 2.3 + vec2(3.1, 7.4));
	float crack = smoothstep(0.24, 0.36, abs(fract(st_uv.x + stone_n * 0.35) - 0.5))
		* smoothstep(0.22, 0.35, abs(fract(st_uv.y + stone_n2 * 0.35) - 0.5));
	vec3 wet_col = mix(moss_col * 0.68, wet_stone_col * mix(0.82, 1.22, stone_n2), clamp(crack + 0.35, 0.0, 1.0));
	// Animated rushing waterfall sheet flowing across the wet stone road!
	float sheet = vnoise(vec2(u * 5.0 - TIME * 1.45, v * 3.0 + TIME * 0.45));
	float foam_streak = smoothstep(0.64, 0.86, sheet) * smoothstep(0.25, 0.92, u);
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.2);
	wet_col = mix(wet_col, sky_glint, clamp(fresnel * 0.58 + sheet * 0.16, 0.0, 0.68));
	wet_col = mix(wet_col, vec3(0.92, 0.98, 1.0), foam_streak * 0.65);

	ALBEDO = dirt_col * w_dirt + timber_col * w_timber + wet_col * w_wet;

	vec3 n_dirt = texture(dirt_nor, d_uv).rgb;
	vec3 n_wood = texture(bark_nor, vec2(v * 2.2, u * 3.8)).rgb;
	NORMAL_MAP = clamp(n_dirt * (w_dirt + w_wet) + n_wood * w_timber, vec3(0.0), vec3(1.0));
	NORMAL_MAP_DEPTH = mix(0.75, 0.42, w_wet);

	float rough_dirt = clamp(0.78 + (d_r - 0.5) * 0.20, 0.58, 0.96);
	float rough_wet = mix(0.11, 0.38, foam_streak);
	ROUGHNESS = rough_dirt * w_dirt + 0.74 * w_timber + rough_wet * w_wet;
	SPECULAR = mix(0.26, 0.92, w_wet);
	METALLIC = 0.04 * w_wet;
}
