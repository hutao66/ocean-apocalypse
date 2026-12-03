shader_type spatial;
render_mode cull_disabled, shadows_disabled;

varying float fish_tone;
varying float flank;

void vertex() {
	float tail_flex = smoothstep(0.02, 0.40, -VERTEX.z);
	float beat = TIME * 8.5 + VERTEX.z * 8.0 + INSTANCE_CUSTOM.x * TAU;
	VERTEX.x += sin(beat) * tail_flex * tail_flex * 0.056;
	fish_tone = INSTANCE_CUSTOM.y;
	flank = clamp(abs(NORMAL.x) * (1.0 - smoothstep(0.0, 0.072, abs(VERTEX.y))), 0.0, 1.0);
}

void fragment() {
	vec3 back_color = mix(vec3(0.018, 0.048, 0.053), vec3(0.037, 0.075, 0.070), fish_tone);
	ALBEDO = back_color + vec3(0.029, 0.047, 0.049) * flank;
	ROUGHNESS = 0.48;
	METALLIC = 0.18;
}
