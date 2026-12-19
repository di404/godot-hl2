// Water surface. Waves come from two scrolling normal maps; deep water turns
// to the water's colour, shallow water stays clear.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear;
uniform sampler2D wave_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D wave_b : hint_normal, filter_linear_mipmap, repeat_enable;
// How many times the wave pattern repeats per metre.
uniform float wave_scale = 0.35;
uniform float wave_strength : hint_range(0.0, 1.0) = 0.4;
uniform float wave_speed = 0.025;

// Set per water node from its Color and Clarity.
instance uniform vec4 water_color : source_color = vec4(0.1, 0.33, 0.4, 1.0);
instance uniform float clarity = 4.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_position.xz * wave_scale;
	vec3 a = texture(wave_a, uv + TIME * wave_speed * vec2(1.0, 0.6)).rgb;
	vec3 b = texture(wave_b, uv * 1.6 - TIME * wave_speed * vec2(0.7, 1.0)).rgb;
	NORMAL_MAP = normalize(a + b - 1.0) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = wave_strength;
	ROUGHNESS = 0.04;
	SPECULAR = 0.6;
	ALBEDO = water_color.rgb;
	if (FRONT_FACING) {
		// How much water the eye looks through before reaching the floor.
		float depth = texture(depth_texture, SCREEN_UV).r;
		vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
		float thickness = max(VERTEX.z - behind.z / behind.w, 0.0);
		float murk = 1.0 - exp(-thickness / max(clarity, 0.01));
		ALPHA = mix(0.25, 0.92, murk);
	} else {
		// Seen from under water, the surface is a bright, wavy ceiling.
		ALPHA = 0.5;
	}
}
