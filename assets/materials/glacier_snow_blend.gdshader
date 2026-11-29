shader_type spatial;
render_mode cull_disabled;

// Bespoke GLACIER PASS 3-surface stylized alpine track shader
// (ZERO plain grey asphalt and ZERO blinding snow-white blowout!):
//   COLOR.r ("normal")    = Crisp Groomed Alpine Packed Snow & Slalom Track:
//                           cool powder-blue/cream groomed corduroy lines,
//                           subtle darker ski/tire racing grooves, micro-ice
//                           sparkle, painted red/blue alpine ski-slalom border
//                           stripes & dashed alpine centerline.
//   COLOR.g ("timber")    = Warm Heated Bavarian Timber Chalet Bridge & Lodge
//                           Planks: rich cedar-amber planks with frosted
//                           snow-dusted outer rims & warm lantern sheen.
//   COLOR.b ("wet_stone") = Translucent Shimmering Turquoise Glacier Ice Sheet
//                           (Crystal Ice Cavern, High Ice-Bridge Split & Frozen
//                           Fjord Descent): crystalline cyan-blue glacier ice
//                           with deep internal ice-crack veins, Fresnel sparkle,
//                           and animated glowing cyan alpine boost chevrons!

uniform sampler2D snow_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_nor : hint_normal, filter_linear_mipmap, repeat_enable;

uniform vec3 snow_base : source_color = vec3(0.68, 0.77, 0.86);
uniform vec3 snow_groove : source_color = vec3(0.56, 0.67, 0.79);
uniform vec3 slalom_red : source_color = vec3(0.88, 0.22, 0.20);
uniform vec3 slalom_blue : source_color = vec3(0.16, 0.48, 0.88);
uniform vec3 timber_base : source_color = vec3(0.58, 0.38, 0.22);
uniform vec3 frost_rim : source_color = vec3(0.76, 0.86, 0.94);
uniform vec3 ice_shallow : source_color = vec3(0.30, 0.68, 0.88);
uniform vec3 ice_deep : source_color = vec3(0.14, 0.42, 0.68);
uniform vec3 ice_crack : source_color = vec3(0.72, 0.93, 1.00);
uniform vec3 ice_chevron_glow : source_color = vec3(0.18, 0.92, 1.00);

varying vec4 v_weights;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.3);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float ice_veins(vec2 p) {
	float n1 = value_noise(p * 1.4);
	float n2 = value_noise(p * 3.1 + vec2(4.7, 9.2));
	float ridge1 = 1.0 - abs(n1 * 2.0 - 1.0);
	float ridge2 = 1.0 - abs(n2 * 2.0 - 1.0);
	return max(pow(ridge1, 10.0), pow(ridge2, 12.0) * 0.72);
}

void vertex() {
	v_weights = COLOR;
}

void fragment() {
	float w_sum = max(v_weights.r + v_weights.g + v_weights.b, 0.001);
	float w_snow = v_weights.r / w_sum;
	float w_timber = v_weights.g / w_sum;
	float w_ice = v_weights.b / w_sum;

	float u = UV.x;
	float v = UV.y;
	float edge_dist = min(u, 1.0 - u);
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.0);

	// 1. Crisp Groomed Alpine Packed Snow & Slalom Track (COLOR.r)
	// Groomed snowcat corduroy ridges running along the course + soft tire tracks
	vec2 s_uv = vec2(u * 3.0, v * 1.8);
	float s_rough_tex = texture(snow_rough, s_uv).r;
	float corduroy = 0.5 + 0.5 * sin(u * 6.28318 * 28.0);
	float macro_drift = value_noise(vec2(u * 5.0, v * 1.4));
	vec3 snow_col = snow_base * mix(0.92, 1.06, corduroy) * mix(0.93, 1.05, macro_drift);
	// Subtle darker groomed ski/kart tire tracks for crisp depth readability
	float tracks = exp(-pow((u - 0.31) * 8.0, 2.0)) + exp(-pow((u - 0.69) * 8.0, 2.0));
	snow_col = mix(snow_col, snow_groove, clamp(tracks * 0.52, 0.0, 0.52));
	// Crisp painted red/blue alternating alpine ski-slalom border stripes!
	float border_band = (1.0 - smoothstep(0.072, 0.088, edge_dist)) * smoothstep(0.012, 0.024, edge_dist);
	float slalom_alt = step(0.5, fract(v * 0.65));
	vec3 slalom_col = mix(slalom_red, slalom_blue, slalom_alt);
	snow_col = mix(snow_col, slalom_col, border_band * 0.92);
	// Crisp alpine blue dashed center racing line
	float center_dash = (1.0 - smoothstep(0.008, 0.018, abs(u - 0.5))) * step(0.42, fract(v * 0.85));
	snow_col = mix(snow_col, vec3(0.24, 0.58, 0.90), center_dash * 0.72);
	// Subtle cool crystalline frost sparkle (clamped below blowout!)
	float sparkle_h = hash21(floor(vec2(u * 90.0, v * 48.0)));
	float sparkle = step(0.975, sparkle_h) * (0.35 + 0.65 * fresnel);
	snow_col = min(snow_col + vec3(0.14, 0.18, 0.22) * sparkle, vec3(0.88, 0.93, 0.97));

	// 2. Warm Heated Bavarian Timber Chalet Bridge & Alpine Lodge Planks (COLOR.g)
	// Normalize wood texture around 1.0 so timber stays rich honey-cedar (never black!)
	float plank_id = floor(v * 7.6);
	float plank_f = fract(v * 7.6);
	float plank_seam = smoothstep(0.0, 0.075, plank_f) * (1.0 - smoothstep(0.925, 1.0, plank_f));
	float plank_var = hash21(vec2(plank_id, 13.7));
	vec2 w_uv = vec2(v * 2.2, u * 3.6 + plank_var);
	vec3 wood_tex = texture(wood_diff, w_uv).rgb;
	float wood_luma = dot(wood_tex, vec3(0.299, 0.587, 0.114));
	float wood_detail = mix(0.84, 1.16, clamp(wood_luma * 2.3, 0.0, 1.0));
	vec3 timber_col = timber_base * wood_detail * mix(0.88, 1.12, plank_var);
	timber_col *= mix(0.56, 1.0, plank_seam);
	// Subtle dark iron bolt bands near deck edges & frosted snow-dusted outer rims!
	float rim_frost = 1.0 - smoothstep(0.042, 0.115, edge_dist);
	float frost_noise = value_noise(vec2(u * 14.0, v * 3.5));
	timber_col = mix(timber_col, frost_rim, rim_frost * mix(0.55, 0.88, frost_noise));
	// Warm alpine lodge lantern sheen across the heated planks
	timber_col += vec3(0.12, 0.08, 0.03) * fresnel * (1.0 - rim_frost);

	// 3. Translucent Shimmering Turquoise Glacier Ice Sheet (COLOR.b)
	float depth_n = value_noise(vec2(u * 4.5, v * 2.2));
	float depth_n2 = value_noise(vec2(u * 9.0 + 3.1, v * 4.5 - 1.7));
	vec3 ice_col = mix(ice_deep, ice_shallow, clamp(0.32 + depth_n * 0.52 + depth_n2 * 0.24, 0.0, 1.0));
	// Internal crystalline ice-crack veins & shimmering Fresnel cyan-white rim
	float cracks = ice_veins(vec2(u * 5.2, v * 2.4));
	ice_col = mix(ice_col, ice_crack, clamp(cracks * 0.82, 0.0, 0.85));
	ice_col = mix(ice_col, vec3(0.76, 0.95, 1.00), fresnel * 0.42);
	// Crisp frosted snow shoulders framing the turquoise ice sheet
	float ice_shoulder = 1.0 - smoothstep(0.028, 0.085, edge_dist);
	ice_col = mix(ice_col, vec3(0.70, 0.84, 0.94), ice_shoulder * 0.78);
	// Animated glowing cyan alpine boost chevrons pulsing smoothly down the ice!
	float chev_v = fract(v * 0.78 - TIME * 1.55 + abs(u - 0.5) * 1.65);
	float chev_mask = smoothstep(0.14, 0.21, chev_v) * (1.0 - smoothstep(0.28, 0.35, chev_v))
		* (1.0 - smoothstep(0.19, 0.28, abs(u - 0.5)));
	vec3 ice_emit = ice_chevron_glow * (chev_mask * 1.45 + cracks * 0.12);

	ALBEDO = snow_col * w_snow + timber_col * w_timber + ice_col * w_ice;
	EMISSION = ice_emit * w_ice;

	// Tangent-space normal maps live in [0..1] where flat = (0.5, 0.5, 1.0); never normalize()!
	vec3 n_snow = texture(snow_nor, s_uv).rgb;
	vec3 n_wood = texture(wood_nor, w_uv).rgb;
	vec3 n_ice = mix(vec3(0.5, 0.5, 1.0), n_snow, 0.35);
	NORMAL_MAP = clamp(n_snow * w_snow + n_wood * w_timber + n_ice * w_ice, vec3(0.0), vec3(1.0));
	NORMAL_MAP_DEPTH = 0.44 * w_snow + 0.62 * w_timber + 0.28 * w_ice;

	float rough_snow = clamp(0.64 + (s_rough_tex - 0.5) * 0.18, 0.48, 0.82);
	float rough_timber = mix(0.46, 0.68, plank_seam);
	float rough_ice = mix(0.16, 0.32, ice_shoulder);
	ROUGHNESS = rough_snow * w_snow + rough_timber * w_timber + rough_ice * w_ice;
	METALLIC = 0.02 * w_snow + 0.02 * w_timber + 0.06 * w_ice;
	SPECULAR = 0.42 * w_snow + 0.46 * w_timber + 0.76 * w_ice;
}
