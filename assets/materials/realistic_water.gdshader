shader_type spatial;
render_mode blend_mix, cull_disabled;

// Stylized-AAA realistic river & plunge-pool water shader:
//   * Multi-directional animated surface wave ripples & layered normal perturbation
//   * Depth-based absorption: translucent golden-amber/teal shallows -> deep emerald-viridian river
//   * Fresnel sky reflections + crisp directional sun specular sparkle
//   * Animated shoreline & boulder whitewater foam (driven by scene depth + vertex foam mask)
//
// Performance: normals come from analytic-derivative value noise (vnoise_d /
// fbm_d), which returns value + gradient in a SINGLE evaluation. The old code
// ran 7 finite-difference fbm() calls of 4 octaves each (28 vnoise() samples per
// pixel); this version uses 3 + 2 + 2 = 7 octaves total.
//
// Renderer safety: transparent (no depth_draw_always, so particles/beams/flags
// are no longer depth-clipped behind water). Under Compatibility/WebGL2 the
// depth/screen texture reads are compiled out and depth comes from vertex
// colour R, avoiding screen-copy stalls and collapsed foam.
//
// Vertex colour channels:
//   R = authored river depth (0.0 shallow bank .. 1.0 deep channel)
//   G = flow speed multiplier (0.5 calm pool .. 2.2 rapids)
//   B = boulder/rapids whitewater foam intensity (0.0 .. 1.0)

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

uniform vec3 shallow_color : source_color = vec3(0.76, 0.56, 0.24);
uniform vec3 mid_color : source_color = vec3(0.14, 0.66, 0.64);
uniform vec3 deep_color : source_color = vec3(0.05, 0.25, 0.34);
uniform vec3 sky_reflect_color : source_color = vec3(0.86, 0.91, 0.95);
uniform vec3 foam_color : source_color = vec3(0.95, 0.99, 1.0);

uniform float flow_speed = 0.55;
uniform float wave_scale = 0.22;
uniform float wave_height = 0.14;
uniform float normal_strength = 0.55;
uniform float foam_threshold = 0.42;
uniform float clarity_depth = 3.2;

varying vec3 v_world_pos;
varying vec4 v_color;

// Old finite-difference step sizes, kept as gradient scales so the wave normal
// magnitude matches the previous authoring exactly.
const float FD_STEP_A = 0.18;
const float FD_STEP_B = 0.14;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Cubic-Hermite value noise plus its analytic gradient.
// Returns vec3(value, dvalue/dx, dvalue/dy).
vec3 vnoise_d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	float k = a - b - c + d;
	float val = a + (b - a) * u.x + (c - a) * u.y + k * u.x * u.y;
	vec2 grad = du * vec2((b - a) + k * u.y, (c - a) + k * u.x);
	return vec3(val, grad);
}

// Fractal sum of vnoise_d in a single pass. `m` carries the exact chain rule for
// the rotating/scaling domain warp: p_{i+1} = rot * (2.05 * p_i) + offset, so
// d/dp_0 = (2.05 * rot^T)^i, i.e. m = transpose(rot) * m * 2.05.
vec3 fbm_d(vec2 p, int octaves) {
	float value = 0.0;
	vec2 grad = vec2(0.0);
	float amp = 0.5;
	mat2 m = mat2(vec2(1.0, 0.0), vec2(0.0, 1.0));
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < octaves; i++) {
		vec3 n = vnoise_d(p);
		value += amp * n.x;
		grad += amp * (m * n.yz);
		p = rot * p * 2.05 + vec2(13.7, 7.3);
		m = transpose(rot) * m * 2.05;
		amp *= 0.5;
	}
	return vec3(value, grad);
}

// Value-only variant for the foam mask (2 octaves).
float fbm2(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 2; i++) {
		v += amp * vnoise_d(p).x;
		p = rot * p * 2.05 + vec2(13.7, 7.3);
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	v_color = COLOR;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float spd = max(COLOR.g, 0.35) * flow_speed;
	float w1 = sin(wp.x * 0.42 + wp.z * 0.28 + TIME * 2.4 * spd);
	float w2 = cos(wp.x * 0.27 - wp.z * 0.51 + TIME * 3.1 * spd);
	float ripple = (w1 * 0.6 + w2 * 0.4) * wave_height * (0.4 + 0.6 * COLOR.b);
	VERTEX.y += ripple;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float spd = max(v_color.g, 0.35) * flow_speed;
	vec2 flow_uv = UV * vec2(3.5, 1.0) - vec2(0.0, TIME * spd);

	// Dual scrolling warped noise layers for directional flow normals.
	// Primary layer: 3 octaves. Secondary warped layer: 2 octaves.
	vec2 uv_a = v_world_pos.xz * wave_scale - vec2(0.0, TIME * spd * 1.45);
	vec2 uv_b = v_world_pos.xz * (wave_scale * 1.85) + vec2(TIME * spd * 0.42, -TIME * spd * 2.1);

	vec3 na = fbm_d(uv_a, 3);
	float n0 = na.x;
	vec2 n_grad = na.yz * FD_STEP_A;

	vec3 nb = fbm_d(uv_b + vec2(n0 * 0.8, -n0 * 0.6), 2);
	float m0 = nb.x;
	vec2 m_grad = nb.yz * FD_STEP_B;

	vec3 ripple_n = normalize(vec3(
		-(n_grad.x * 2.4 + m_grad.x * 1.8) * normal_strength,
		1.0,
		-(n_grad.y * 2.4 + m_grad.y * 1.8) * normal_strength
	));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(ripple_n, 0.0)).xyz, 0.82));

	// Real depth-buffer sampling blended with authored river-channel depth.
	// Compatibility/WebGL2 has no cheap screen copy here, so it falls back to
	// the authored depth channel and skips both texture reads entirely.
	float water_depth;
	float depth_t;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth_t = clamp(v_color.r, 0.0, 1.0);
	water_depth = depth_t * max(clarity_depth, 0.2);
#else
	float raw_depth = texture(depth_tex, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	vec4 view_pos = INV_PROJECTION_MATRIX * ndc;
	view_pos.xyz /= max(view_pos.w, 0.0001);
	water_depth = max(VERTEX.z - view_pos.z, 0.0);
	depth_t = clamp(max(water_depth / max(clarity_depth, 0.2), v_color.r * 0.72), 0.0, 1.0);
#endif

	// Shallow translucent amber-teal -> mid turquoise -> deep river
	vec3 water_tint = mix(shallow_color, mid_color, smoothstep(0.0, 0.42, depth_t));
	water_tint = mix(water_tint, deep_color, smoothstep(0.38, 1.0, depth_t));

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Blend straight to the analytic tint: no scene-colour copy, no depth read.
	vec3 base_col = water_tint;
#else
	// Subtle refracted riverbed transmission
	vec2 refract_uv = clamp(SCREEN_UV + ripple_n.xz * 0.018 * (1.0 - depth_t * 0.65), vec2(0.002), vec2(0.998));
	vec3 under_col = texture(screen_tex, refract_uv).rgb;
	float transmit = clamp(0.52 * (1.0 - depth_t), 0.04, 0.55);
	vec3 base_col = mix(water_tint, under_col * mix(vec3(1.0), water_tint * 1.35, 0.55), transmit);
#endif

	// Fresnel sky reflection
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.6);
	base_col = mix(base_col, sky_reflect_color, clamp(fresnel * 0.72, 0.0, 0.78));

	// Churning whitewater foam at shoreline, rapids, and around boulders
	float foam_noise = fbm2(flow_uv * 2.4 + vec2(m0 * 1.4, -n0 * 1.2));
	float shore_foam = (1.0 - smoothstep(0.0, 0.58, water_depth)) * smoothstep(0.32, 0.68, foam_noise + 0.22);
	float rapids_foam = smoothstep(foam_threshold, foam_threshold + 0.30, foam_noise + v_color.b * 0.65);
	float crest_foam = smoothstep(0.68, 0.88, n0 * 0.55 + m0 * 0.55) * (0.28 + 0.55 * v_color.b);
	float total_foam = clamp(max(max(shore_foam, rapids_foam * v_color.b), crest_foam), 0.0, 1.0);

	ALBEDO = mix(base_col, foam_color, total_foam);
	ROUGHNESS = mix(0.08, 0.62, total_foam);
	SPECULAR = mix(0.85, 0.20, total_foam);
	METALLIC = 0.02;
	ALPHA = clamp(mix(0.76, 0.98, depth_t + total_foam * 0.6 + fresnel * 0.25), 0.72, 0.99);
}
