shader_type spatial;
render_mode cull_disabled;

// Wind-swaying instanced 3D multi-blade grass & fern shader (zero flat green planes):
//   * Travelling gust wave across world (x, z) so lush fields ripple organically
//   * Real-time kart push-away deformation via `kart_position` uniform
//   * Optional mowed stadium turf stripes (`stripe_strength` > 0) matching concept art
//   * Root-to-tip colour gradient + warm backlit sun translucency

uniform vec3 root_color : source_color = vec3(0.16, 0.42, 0.12);
uniform vec3 tip_color : source_color = vec3(0.42, 0.78, 0.20);
uniform vec3 stripe_tint : source_color = vec3(0.56, 0.88, 0.24);
uniform float stripe_strength = 0.0;
uniform float stripe_width = 11.0;
uniform float wind_strength = 0.26;
uniform float wind_speed = 1.65;
uniform float blade_height = 0.65;
uniform vec3 kart_position = vec3(0.0, -1000.0, 0.0);
uniform float bend_radius = 4.8;
uniform float bend_strength = 0.72;
uniform float roughness_val = 0.72;

varying float v_height;
varying float v_stripe;
varying float v_rand;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float h = clamp(VERTEX.y / max(blade_height, 0.05), 0.0, 1.0);
	v_height = h;
	v_rand = hash21(floor(origin.xz * 0.5));
	v_stripe = step(0.5, fract((origin.x + origin.z * 0.35) / max(stripe_width, 1.0)));

	// Travelling multi-octave wind wave across the field
	float wave_phase = origin.x * 0.11 + origin.z * 0.085 - TIME * wind_speed;
	float gust = sin(wave_phase) * 0.65 + sin(wave_phase * 2.13 + 1.4) * 0.35;
	float flutter = cos(TIME * wind_speed * 1.7 + origin.x * 0.37 - origin.z * 0.29) * 0.28;
	float h2 = h * h;
	vec3 world_sway = vec3(gust * wind_strength * h2, -abs(gust) * wind_strength * 0.22 * h2, flutter * wind_strength * h2);

	// Kart push-away deformation
	vec3 away = origin - kart_position;
	away.y = 0.0;
	float d = length(away);
	if (d < bend_radius && d > 0.001) {
		float push = 1.0 - d / bend_radius;
		world_sway += normalize(away) * (push * push * bend_strength * h2);
		world_sway.y -= push * push * 0.32 * h2;
	}

	VERTEX += (inverse(MODEL_MATRIX) * vec4(world_sway, 0.0)).xyz;
}

void fragment() {
	vec3 base_tip = mix(tip_color, stripe_tint, v_stripe * stripe_strength);
	// Subtle organic hue variation per tuft
	base_tip *= mix(0.90, 1.10, v_rand);
	vec3 col = mix(root_color, base_tip, pow(v_height, 0.72));
	ALBEDO = col;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.16;
	BACKLIGHT = base_tip * (0.32 * v_height);
}
