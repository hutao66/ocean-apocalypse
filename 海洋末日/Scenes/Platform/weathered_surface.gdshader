shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.45, 0.5, 0.54, 1.0);
uniform int surface_kind = 0;
uniform float metalness : hint_range(0.0, 1.0) = 0.3;
varying vec3 object_position;
varying vec3 object_normal;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 whole = floor(p);
	vec3 part = fract(p);
	vec3 fade = part * part * (3.0 - 2.0 * part);
	float a = mix(hash31(whole), hash31(whole + vec3(1,0,0)), fade.x);
	float b = mix(hash31(whole + vec3(0,1,0)), hash31(whole + vec3(1,1,0)), fade.x);
	float c = mix(hash31(whole + vec3(0,0,1)), hash31(whole + vec3(1,0,1)), fade.x);
	float d = mix(hash31(whole + vec3(0,1,1)), hash31(whole + vec3(1,1,1)), fade.x);
	return mix(mix(a, b, fade.y), mix(c, d, fade.y), fade.z);
}

void vertex() {
	object_position = VERTEX;
	object_normal = NORMAL;
}

void fragment() {
	vec3 p = object_position;
	float discoloration = noise3(p * 7.0 + 31.0);
	float small_marks = noise3(p * 81.0 + 18.0);
	if (surface_kind == 1) {
		float long_grain = noise3((p + vec3(0.0, 0.0, discoloration * 0.015)) * vec3(6, 110, 160));
		float split_grain = noise3(p * vec3(27, 110, 225) + 8.0);
		float streaks = smoothstep(0.57, 0.84, long_grain);
		float grain_tone = 0.78 + discoloration * 0.24 + split_grain * 0.10 - streaks * 0.19;
		ALBEDO = base_color.rgb * grain_tone;
		METALLIC = 0.0;
		ROUGHNESS = mix(0.74, 0.93, long_grain);
	} else {
		float factory_paint = discoloration * 0.13 + 0.87;
		float fine_oxidation = smoothstep(0.56, 0.91, small_marks * 0.44 + discoloration * 0.56);
		float scraped_edge = (1.0 - max(max(abs(object_normal.x), abs(object_normal.y)), abs(object_normal.z))) * 2.5;
		scraped_edge = clamp(scraped_edge, 0.0, 1.0) * (0.19 + 0.4 * small_marks);
		vec3 finish = base_color.rgb * factory_paint;
		finish = mix(finish, vec3(0.17, 0.115, 0.081), fine_oxidation * 0.22);
		finish = mix(finish, vec3(0.27, 0.31, 0.30), scraped_edge * metalness);
		ALBEDO = finish;
		METALLIC = metalness;
		ROUGHNESS = clamp(0.52 + discoloration * 0.28 - scraped_edge * 0.30, 0.18, 0.86);
	}
}
