shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

uniform bool is_glass = true;
uniform vec3 liquid_low_tint = vec3(0.052, 0.46, 0.52);
uniform vec3 liquid_rim_tint = vec3(0.21, 0.65, 0.68);

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, 2.6);
	if (is_glass) {
		ALBEDO = mix(vec3(0.55, 0.74, 0.72), vec3(0.81, 0.92, 0.92), rim);
		ROUGHNESS = 0.086;
		SPECULAR = 0.66;
		ALPHA = 0.095 + 0.39 * rim;
	} else {
		ALBEDO = mix(liquid_low_tint, liquid_rim_tint, rim);
		ROUGHNESS = 0.22;
		SPECULAR = 0.38;
		ALPHA = 0.66 + 0.16 * rim;
	}
}
