// Fills the screen with water haze while the camera is under water.
// Far things fade into the water's colour; what lies above the surface
// is only hazed by the water in front of it.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix, fog_disabled, shadows_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear;
uniform vec4 water_color : source_color = vec4(0.1, 0.33, 0.4, 1.0);
uniform float clarity = 4.0;
uniform float surface_y = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 point = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 ray = point - eye;
	float distance = length(ray);
	// Rays that leave the water through the surface only travel that far in water.
	if (point.y > surface_y && ray.y > 0.0001) {
		distance *= clamp((surface_y - eye.y) / ray.y, 0.0, 1.0);
	}
	float haze = 1.0 - exp(-distance / max(clarity, 0.01));
	ALBEDO = water_color.rgb;
	ALPHA = mix(0.3, 0.97, haze);
}
