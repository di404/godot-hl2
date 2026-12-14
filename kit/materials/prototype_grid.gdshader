// A simple world-space grid for blocking out levels.
// Lines every meter, with a fainter line every quarter meter.
shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.55, 0.56, 0.58);
uniform vec3 line_color : source_color = vec3(0.35, 0.36, 0.38);
uniform float grid_size = 1.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.85;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float grid_line(vec2 p, float size, float width) {
	vec2 g = abs(fract(p / size - 0.5) - 0.5) * size;
	vec2 aa = fwidth(p) * 1.5;
	vec2 l = 1.0 - smoothstep(vec2(width) - aa, vec2(width) + aa, g);
	return max(l.x, l.y);
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 p = n.y > 0.5 ? world_pos.xz : (n.x > n.z ? world_pos.zy : world_pos.xy);
	float big = grid_line(p, grid_size, 0.012);
	float small = grid_line(p, grid_size * 0.25, 0.005) * 0.4;
	ALBEDO = mix(base_color, line_color, max(big, small));
	ROUGHNESS = roughness_value;
}
