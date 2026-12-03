shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform int surface = 0;
uniform bool use_vertex_color = false;
uniform bool submerged = false;

varying vec3 field_position;
varying vec3 field_normal;

float hash_point(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.38, 0.73));
	p += dot(p, p.zxy + 19.19);
	return fract((p.x + p.y) * p.z);
}

float grain_noise(vec3 p) {
	vec3 corner = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float z0 = mix(
		mix(hash_point(corner), hash_point(corner + vec3(1, 0, 0)), f.x),
		mix(hash_point(corner + vec3(0, 1, 0)), hash_point(corner + vec3(1, 1, 0)), f.x), f.y);
	float z1 = mix(
		mix(hash_point(corner + vec3(0, 0, 1)), hash_point(corner + vec3(1, 0, 1)), f.x),
		mix(hash_point(corner + vec3(0, 1, 1)), hash_point(corner + vec3(1, 1, 1)), f.x), f.y);
	return mix(z0, z1, f.z);
}

void vertex() {
	field_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	field_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 p = field_position;
	vec3 base = use_vertex_color ? COLOR.rgb : tint.rgb;
	float large_patches = grain_noise(p * 0.62);
	float fine_grain = grain_noise(p * 39.0);
	float mottling = grain_noise(p * 5.3 + vec3(5.7, 7.0, 3.2));
	float coating = 0.76 + 0.30 * large_patches + 0.16 * fine_grain;
	float wear = smoothstep(0.53, 0.88, mottling * 0.75 + 0.25 * large_patches);
	float rough = 0.86;
	if (surface == 1) {
		float flow = grain_noise(p * vec3(2.4, 0.7, 19.0));
		float crest = sin(p.z * 7.2 + p.x * 2.2 + 6.5 * large_patches);
		coating = 0.65 + 0.25 * flow + 0.09 * crest + 0.16 * fine_grain;
		base = mix(base, base * vec3(0.74, 0.81, 0.75), wear * 0.64);
	} else if (surface == 2) {
		float rain_marks = grain_noise(p * vec3(11.0, 1.3, 11.0));
		coating -= 0.25 * smoothstep(0.48, 0.84, rain_marks) * (1.0 - abs(field_normal.y));
		base = mix(base, vec3(0.16, 0.22, 0.16), wear * 0.42);
	} else if (surface == 3) {
		base = mix(base, vec3(0.24, 0.10, 0.052), wear * 0.53);
		METALLIC = mix(0.38, 0.12, wear);
		rough = mix(0.48, 0.82, wear);
	}
	float caustic = 0.0;
	if (submerged) {
		vec2 distortion = vec2(large_patches, grain_noise(p * 0.74 + vec3(4.0, 2.0, -1.0))) - 0.5;
		vec2 shimmer = p.xz + vec2(0.31, -0.25) * p.y + distortion * 0.85;
		float ripple = sin(dot(shimmer, vec2(5.2, 3.2)) + TIME * 0.58);
		ripple += sin(dot(shimmer, vec2(2.65, -4.35)) - TIME * 0.39 + 0.6 * ripple);
		caustic = 0.054 * smoothstep(1.28, 1.94, ripple) * (0.45 + 0.55 * abs(field_normal.y));
	}
	ALBEDO = base * coating + caustic * vec3(0.43, 0.73, 0.65);
	ROUGHNESS = rough;
}
