shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never;

// Stylized AAA expanding shockwave blast ring shader.
// Renders a crisp glowing plasma crest, trailing crackling radial arcs,
// and smooth fade-out as progress advances from 0.0 to 1.0.

uniform vec3 ring_color : source_color = vec3(1.0, 0.22, 0.72);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float intensity = 2.4;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	// Soft circular outer boundary so quad corners are invisible.
	float circle_mask = 1.0 - smoothstep(0.93, 1.0, r);

	// Crisp bright leading electric plasma wave crest near outer edge.
	float crest_pos = 0.86;
	float crest_width = mix(0.085, 0.048, progress);
	float crest_dist = abs(r - crest_pos);
	float crest = exp(-pow(crest_dist / max(crest_width, 0.01), 2.0));
	float hot_core = exp(-pow(crest_dist / max(crest_width * 0.34, 0.008), 2.0));

	// Trailing plasma wake + crackling radial lightning arcs behind the crest.
	float trail_band = smoothstep(0.32, 0.84, r) * (1.0 - smoothstep(0.84, 0.95, r));
	float arc_wave_a = sin(ang * 14.0 + TIME * 18.0 + r * 16.0);
	float arc_wave_b = sin(ang * 23.0 - TIME * 24.0 - r * 22.0);
	float arc_wave_c = cos(ang * 9.0 + TIME * 11.0 + sin(r * 14.0) * 2.2);
	float crackle = pow(clamp(0.5 + 0.5 * (arc_wave_a * 0.52 + arc_wave_b * 0.34 + arc_wave_c * 0.28), 0.0, 1.0), 3.6);

	// Secondary inner echo ripple trailing behind the main wave.
	float echo_ring = exp(-pow((r - 0.62) / 0.065, 2.0)) * (0.45 + 0.55 * crackle);

	// Smooth fade-out as progress -> 1.0 with strong initial blast punch.
	float fade = pow(1.0 - clamp(progress, 0.0, 1.0), 1.35);

	float energy = (crest * 1.15 + trail_band * (0.28 + crackle * 0.95) + echo_ring * 0.55) * circle_mask * fade;
	vec3 hot_white = vec3(1.0, 0.96, 0.84);
	vec3 accent_gold = vec3(1.0, 0.86, 0.28);

	vec3 col = mix(ring_color, accent_gold, clamp(crackle * 0.55 + echo_ring * 0.35, 0.0, 1.0));
	col = mix(col, hot_white, clamp(hot_core * 0.85, 0.0, 1.0));

	ALBEDO = col * intensity;
	ALPHA = clamp(energy * intensity * 0.65, 0.0, 1.0);
}
