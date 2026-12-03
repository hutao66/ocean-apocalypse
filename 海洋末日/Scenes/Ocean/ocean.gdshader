shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

// Ocean coordinates are in world metres. Keep the displacement terms in
// sync with Ocean.get_surface_height so floating props follow the same waves.
instance uniform float wave_time = 0.0;
instance uniform float wave_scale = 1.0;
instance uniform vec3 sunlight_direction = vec3(-0.47, 0.62, -0.62);
instance uniform vec3 water_tint = vec3(1.0);
instance uniform vec3 sky_reflection = vec3(0.27, 0.42, 0.46);
// Fine ripple strength, sun glint, rain rings, and wind-driven foam.
instance uniform vec4 water_motion = vec4(1.0, 1.0, 0.0, 0.10);
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;

varying vec2 ocean_position;

float surface_hash(vec2 cell) {
	vec3 mixed = fract(vec3(cell.xyx) * vec3(0.1031, 0.11369, 0.13787));
	mixed += dot(mixed, mixed.yzx + vec3(19.19));
	return fract((mixed.x + mixed.y) * mixed.z);
}

float surface_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 weight = fract(point);
	weight = weight * weight * (3.0 - 2.0 * weight);
	float lower = mix(surface_hash(cell), surface_hash(cell + vec2(1.0, 0.0)), weight.x);
	float upper = mix(surface_hash(cell + vec2(0.0, 1.0)), surface_hash(cell + vec2(1.0)), weight.x);
	return mix(lower, upper, weight.y);
}

float get_view_depth(vec2 uv, mat4 inverse_projection) {
	float raw_depth = texture(scene_depth, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, raw_depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw_depth);
#endif
	vec4 view_position = inverse_projection * vec4(ndc, 1.0);
	return -view_position.z / view_position.w;
}

float rain_rings(vec2 point, float footprint) {
	vec2 tiled = point * 2.65;
	vec2 cell = floor(tiled);
	float seed = surface_hash(cell + vec2(7.0, 19.0));
	vec2 center = vec2(seed, surface_hash(cell + vec2(-3.0, 5.0))) * 0.16 + 0.42;
	float age = fract(wave_time * (1.35 + seed * 0.8) + seed);
	float ring_width = max(0.022, footprint * 1.6);
	float distance_to_ring = abs(length(fract(tiled) - center) - age * 0.34);
	return (1.0 - smoothstep(0.0, ring_width, distance_to_ring)) * (1.0 - age) * smoothstep(0.03, 0.15, age);
}

void vertex() {
	ocean_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float broad_phase = dot(ocean_position, vec2(0.375, 0.125)) + wave_time * 0.75;
	float cross_phase = dot(ocean_position, vec2(-0.25, 0.625)) - wave_time;
	float surface_phase = dot(ocean_position, vec2(0.875, 0.375)) + wave_time * 1.25;
	VERTEX.y += (sin(broad_phase) * 0.066 + sin(cross_phase) * 0.036 + sin(surface_phase) * 0.019) * wave_scale;
}

void fragment() {
	vec2 p = ocean_position;
	float broad_phase = dot(p, vec2(0.375, 0.125)) + wave_time * 0.75;
	float cross_phase = dot(p, vec2(-0.25, 0.625)) - wave_time;
	float surface_phase = dot(p, vec2(0.875, 0.375)) + wave_time * 1.25;
	vec2 broad_slope = vec2(0.375, 0.125) * (0.066 * cos(broad_phase));
	vec2 cross_slope = vec2(-0.25, 0.625) * (0.036 * cos(cross_phase));
	vec2 surface_slope = vec2(0.875, 0.375) * (0.019 * cos(surface_phase));

	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float detail_visibility = 1.0 - smoothstep(0.075, 0.245, footprint);
	float current_x = surface_noise(p * 0.29 + vec2(6.2, -9.3));
	float current_z = surface_noise(p * 0.38 + vec2(-3.8, 4.0));
	vec2 ripples = p + (vec2(current_x, current_z) - 0.5) * 2.7;
	float ripple_a = dot(ripples, vec2(2.75, 4.75)) + wave_time * 1.875 + sin(broad_phase);
	float ripple_b = dot(ripples, vec2(3.5, -2.25)) - wave_time * 1.125 + sin(cross_phase);
	float ripple_c = dot(ripples, vec2(8.875, -5.25)) + wave_time * 2.75 + 0.5 * sin(ripple_a);
	vec2 ripple_slope = vec2(2.75, 4.75) * (0.0065 * cos(ripple_a));
	ripple_slope += vec2(3.5, -2.25) * (0.007 * cos(ripple_b));
	ripple_slope += vec2(8.875, -5.25) * (0.0026 * cos(ripple_c) * detail_visibility);
	vec2 slope = (broad_slope + cross_slope + surface_slope) * wave_scale + ripple_slope * water_motion.x;
	vec3 normal_world = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 view_world = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
	vec3 light_world = normalize(sunlight_direction);
	vec3 half_vector = normalize(light_world + view_world);

	// Opaque silhouettes near the surface remain visible through refraction.
	// Reject perturbed samples from above the surface near floating structures.
	float surface_depth = -VERTEX.z;
	float water_depth = max(0.0, get_view_depth(SCREEN_UV, INV_PROJECTION_MATRIX) - surface_depth);
	vec3 refraction_normal = mat3(VIEW_MATRIX) * vec3(-slope.x, 0.0, -slope.y);
	vec2 offset = refraction_normal.xy * vec2(0.025, -0.025) * smoothstep(0.0, 1.2, water_depth);
	vec2 refracted_uv = clamp(SCREEN_UV + offset, vec2(0.001), vec2(0.999));
	float refracted_depth = get_view_depth(refracted_uv, INV_PROJECTION_MATRIX) - surface_depth;
	float refraction_weight = smoothstep(0.018, 0.16, refracted_depth);
	vec3 underwater = texture(scene_color, mix(SCREEN_UV, refracted_uv, refraction_weight)).rgb;
	float optical_depth = min(mix(water_depth, refracted_depth, refraction_weight), 45.0);
	vec3 transmission = exp(-optical_depth * vec3(0.33, 0.17, 0.105));
	float tint = surface_noise(p * 0.065 + vec2(10.5, 3.7));
	vec3 water_color = mix(vec3(0.009, 0.076, 0.122), vec3(0.017, 0.120, 0.151), tint) * water_tint;
	vec3 water = underwater * transmission + water_color * (vec3(1.0) - transmission);

	float facing = clamp(dot(normal_world, view_world), 0.0, 1.0);
	float fresnel = 0.0204 + 0.62 * pow(1.0 - facing, 5.0);
	water = mix(water, sky_reflection, fresnel);

	float alignment = clamp(dot(normal_world, half_vector), 0.0, 1.0);
	float reflected_sun = pow(alignment, 165.0) * 0.045;
	float scatter = surface_noise(ripples * 1.7 + vec2(4.2, -5.1));
	float glints = pow(alignment, 1550.0) * smoothstep(0.55, 0.84, scatter) * 0.22 * detail_visibility;
	water += vec3(0.98, 0.94, 0.78) * (reflected_sun + glints) * water_motion.y;
	if (water_motion.z > 0.01 && detail_visibility > 0.10) {
		water += sky_reflection * (rain_rings(p, footprint) * water_motion.z * detail_visibility * 0.22);
	}
	float crest = sin(broad_phase) * 0.70 + sin(cross_phase) * 0.24 + sin(surface_phase) * 0.06;
	float broken_foam = smoothstep(0.29, 0.83, scatter + surface_noise(p * 0.38 + vec2(wave_time * 0.10, 0.0)) * 0.31);
	float foam = smoothstep(0.99 - water_motion.w * 0.22, 0.99, crest) * broken_foam * water_motion.w;
	water = mix(water, mix(vec3(0.55, 0.66, 0.67), sky_reflection, 0.22), foam * 0.64);
	ALBEDO = water;
	// Alpha selects the transparent pass. The shader already composited the background.
	ALPHA = 1.0;
}
