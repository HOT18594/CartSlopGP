shader_type spatial;

// ZZZ-style stylized glowing pit-bay garage floor for the Vehicle Select showroom.
//   - Crisp architectural pit-bay blueprint grid (1.5 m major / 0.5 m minor).
//   - Concentric glowing radial pit-bay rings (r = 2.6 m, r = 4.2 m) with dashed
//     radial ticks.
//   - Diagonal racing chevron hazard lines flanking the turntable bay.
//   - Smooth radial distance falloff so the outer edge fades into the dark
//     moody garage horizon.
// Renders in world space around the turntable center (world x/z origin), so the
// floor plane must sit centered on the turntable. Compatible with both Mobile and
// Compatibility/WebGL2: no depth texture, and every smoothstep uses a < b.
// The plane is only ever viewed from above (+Y), so the default back-face culling
// is correct here and skips a whole extra raster pass (no `cull_disabled`).

uniform vec3 base_color : source_color = vec3(0.045, 0.055, 0.12);
uniform vec3 grid_color : source_color = vec3(0.14, 0.24, 0.44);
uniform vec3 accent_color : source_color = vec3(1.0, 0.82, 0.18);
uniform float accent_pulse = 0.0;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float line_dist(float p, float spacing) {
	// 0 at a grid line, spacing/2 at the cell centre.
	return abs(fract(p / spacing - 0.5) - 0.5) * spacing;
}

float line_mask(float p, float spacing, float half_w) {
	float d = line_dist(p, spacing);
	float aa = fwidth(p) + 0.0001;
	return 1.0 - smoothstep(half_w - aa, half_w + aa, d);
}

float ring_mask(float radius, float half_w) {
	float d = abs(length(v_world.xz) - radius);
	float aa = fwidth(length(v_world.xz)) + 0.0001;
	return 1.0 - smoothstep(half_w - aa, half_w + aa, d);
}

void fragment() {
	float x = v_world.x;
	float z = v_world.z;
	float r = length(vec2(x, z));

	// 1. Pit-bay blueprint grid: 0.5 m minor lines, 1.5 m major lines.
	float minor = max(line_mask(x, 0.5, 0.012), line_mask(z, 0.5, 0.012));
	float major = max(line_mask(x, 1.5, 0.03), line_mask(z, 1.5, 0.03));
	float grid = clamp(minor * 0.5 + major * 0.85, 0.0, 1.0);

	// 2. Concentric glowing pit-bay rings (r = 2.6, 4.2).
	float ring = ring_mask(2.6, 0.02) + ring_mask(4.2, 0.02) * 0.7;

	// Dashed radial ticks inside the outer ring band (r ~ 3.4).
	float ang = atan(z, x);
	float tick = 1.0 - step(0.32, fract(ang * 48.0 / 6.2831853));
	float tick_band = ring_mask(3.4, 0.05);
	float ticks = tick * tick_band;

	// 3. Diagonal racing chevron hazard lines flanking the turntable bay.
	float chev_band = smoothstep(4.4, 4.7, r) * (1.0 - smoothstep(6.6, 7.0, r));
	float chev_dir = fract((x + z) * 0.32);
	float chev = step(0.5, chev_dir) * chev_band;

	// 4. Radial falloff into the dark garage horizon.
	float falloff = 1.0 - smoothstep(12.0, 21.0, r);

	vec3 col = base_color;
	col = mix(col, grid_color, grid * 0.55);
	col += accent_color * ring * 0.55;
	col += accent_color * ticks * 0.30;
	col += accent_color * chev * 0.28;

	float pulse = 0.55 + 0.45 * clamp(accent_pulse, 0.0, 1.0);
	vec3 emit = grid_color * grid * 0.30 * pulse
		+ accent_color * (ring * 0.9 + ticks * 0.4 + chev * 0.45) * pulse;

	col = mix(vec3(0.012, 0.018, 0.05), col, falloff);
	emit *= falloff;

	ALBEDO = col;
	EMISSION = emit;
	ROUGHNESS = 0.26;
	METALLIC = 0.38;
	SPECULAR = 0.5;
}
