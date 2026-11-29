shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Soft volumetric light beam shader for Stadium sweeping spotlights and
// Redwood Valley Smoky Mountains golden sunbeams / canyon mist shafts.

uniform vec3 beam_color : source_color = vec3(1.0, 0.92, 0.72);
uniform float intensity = 0.22;
uniform float shimmer_speed = 0.65;

void fragment() {
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	// Soft cylinder edge falloff so beams never show hard polygon outlines
	float edge = pow(ndotv, 1.9);
	// Fade softly at both source and far tip
	float length_fade = smoothstep(0.0, 0.14, UV.y) * pow(1.0 - UV.y, 1.5);
	float shimmer = 0.85 + 0.15 * sin(UV.y * 9.0 - TIME * shimmer_speed + UV.x * 6.28318);
	float alpha = edge * length_fade * shimmer * intensity;
	ALBEDO = beam_color;
	ALPHA = clamp(alpha, 0.0, 0.65);
}
