shader_type spatial;
render_mode specular_disabled;

varying vec2 seabed_position;
varying float seabed_depth;

float sand_hash(vec2 cell) {
	vec3 mixed = fract(vec3(cell.xyx) * vec3(0.1031, 0.11369, 0.13787));
	mixed += dot(mixed, mixed.yzx + vec3(19.19));
	return fract((mixed.x + mixed.y) * mixed.z);
}

float sand_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 weight = fract(point);
	weight = weight * weight * (3.0 - 2.0 * weight);
	float lower = mix(sand_hash(cell), sand_hash(cell + vec2(1.0, 0.0)), weight.x);
	float upper = mix(sand_hash(cell + vec2(0.0, 1.0)), sand_hash(cell + vec2(1.0)), weight.x);
	return mix(lower, upper, weight.y);
}

void vertex() {
	seabed_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float shore_distance = length(seabed_position * vec2(0.87, 1.0));
	float basin = smoothstep(2.8, 15.0, shore_distance);
	float shelf = sand_noise(seabed_position * 0.31) * 0.44;
	VERTEX.y -= basin * 7.0 + smoothstep(13.0, 31.0, shore_distance) * 11.0 + shelf;
	seabed_depth = 0.95 - VERTEX.y;
}

void fragment() {
	vec2 p = seabed_position;
	float silt = sand_noise(p * 0.48 + vec2(-3.1, 4.7));
	float sediment = sand_noise(p * 1.3) * 0.35 + silt * 0.65;
	float grain = sand_noise(p * 12.0);
	vec3 raw_sand = mix(vec3(0.18, 0.25, 0.20), vec3(0.53, 0.47, 0.34), sediment);
	vec2 ray_position = p + vec2(silt, sediment) * 0.37;
	float ray_a = sin(dot(ray_position, vec2(4.6, 2.7)) + TIME * 0.72);
	float ray_b = sin(dot(ray_position, vec2(2.1, -4.35)) - TIME * 0.46 + ray_a * 0.9);
	float caustic = smoothstep(0.77, 1.0, ray_a * 0.52 + ray_b * 0.48);
	caustic *= 1.0 - smoothstep(0.9, 4.5, seabed_depth);
	ALBEDO = raw_sand * (mix(0.84, 1.09, grain) + 0.25 * caustic);
	ROUGHNESS = 1.0;
}
