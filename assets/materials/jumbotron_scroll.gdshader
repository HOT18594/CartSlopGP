shader_type spatial;
render_mode cull_disabled;

// Live-scrolling animated stadium Jumbotron & tier LED ribbon board shader.
// Renders vibrant racing chevrons, pulsing telemetry bars, and crisp LED pixel grid.

uniform vec3 primary_color : source_color = vec3(0.14, 0.86, 1.00);
uniform vec3 accent_color : source_color = vec3(1.00, 0.78, 0.16);
uniform vec3 secondary_color : source_color = vec3(0.95, 0.28, 0.34);
uniform vec3 bg_color : source_color = vec3(0.06, 0.10, 0.22);
uniform float scroll_speed = 0.85;
uniform float mode_ribbon = 0.0; // 0.0 = giant Jumbotron screen, 1.0 = long horizontal LED ribbon

void fragment() {
	vec2 uv = UV;
	float t = TIME * scroll_speed;
	vec3 col = bg_color;

	if (mode_ribbon > 0.5) {
		// Scrolling kinetic racing chevron & championship pulse ribbon
		float sx = fract(uv.x * 12.0 - t * 1.4);
		float chev = abs(uv.y - 0.5) * 1.4;
		float band = smoothstep(0.18, 0.24, fract(sx + chev)) * (1.0 - smoothstep(0.48, 0.56, fract(sx + chev)));
		float pulse = 0.65 + 0.35 * sin(uv.x * 18.0 - TIME * 4.2);
		vec3 stripe_c = mix(primary_color, accent_color, step(0.5, fract(uv.x * 3.0 - t * 0.35)));
		col = mix(bg_color, stripe_c * pulse, band);
		// Bright top & bottom trim rails
		float trim = 1.0 - smoothstep(0.04, 0.12, min(uv.y, 1.0 - uv.y));
		col = mix(col, primary_color * 1.2, trim);
	} else {
		// Giant Jumbotron: live animated race telemetry + sweeping speed lines + border frame
		float border = 1.0 - smoothstep(0.025, 0.06, min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)));
		// Left half: animated leaderboard equalizer bars
		float left_panel = step(uv.x, 0.44);
		float row_id = floor(uv.y * 7.0);
		float row_f = fract(uv.y * 7.0);
		float bar_len = 0.22 + 0.16 * sin(row_id * 1.7 + TIME * 1.8);
		float bar_mask = step(0.07, uv.x) * step(uv.x, 0.07 + bar_len) * step(0.22, row_f) * step(row_f, 0.78);
		vec3 bar_col = row_id < 1.0 ? accent_color : (row_id < 3.0 ? primary_color : vec3(0.86, 0.92, 1.0));
		// Right half: dynamic speeding track horizon graphic with chasing chevrons
		float right_panel = step(0.47, uv.x);
		float rx = (uv.x - 0.47) / 0.50;
		float ry = uv.y;
		float horizon = smoothstep(0.45, 0.52, ry);
		vec3 sky_g = mix(vec3(0.16, 0.56, 0.95), vec3(0.68, 0.90, 1.0), clamp((1.0 - ry) * 2.0, 0.0, 1.0));
		float road_proj = abs(rx - 0.5) / max(ry - 0.42, 0.06);
		float on_road = step(road_proj, 0.65) * horizon;
		float speed_stripe = smoothstep(0.45, 0.55, fract(1.5 / max(ry - 0.40, 0.05) - TIME * 3.5));
		vec3 cam_view = mix(sky_g, vec3(0.24, 0.66, 0.26), horizon);
		cam_view = mix(cam_view, mix(vec3(0.16, 0.20, 0.34), primary_color, speed_stripe * 0.45), on_road);
		// Animated glowing racing car blip in the jumbotron camera feed
		float blip_d = length(vec2((rx - 0.5 - sin(TIME * 2.1) * 0.08) * 1.6, ry - 0.72));
		cam_view = mix(cam_view, accent_color * 1.3, 1.0 - smoothstep(0.05, 0.12, blip_d));

		col = mix(col, bar_col, left_panel * bar_mask);
		col = mix(col, cam_view, right_panel * step(0.08, ry) * step(ry, 0.92));
		col = mix(col, mix(primary_color, accent_color, 0.5 + 0.5 * sin(TIME * 3.0)), border);
	}

	// Subtle LED pixel scanline sheen
	float scan = 0.90 + 0.10 * sin(uv.y * 120.0);
	ALBEDO = col * scan;
	EMISSION = col * scan * 1.45;
	ROUGHNESS = 0.25;
}
