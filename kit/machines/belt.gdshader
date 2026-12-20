shader_type spatial;
// A conveyor belt's rubber surface. The ribs move along the belt at the speed its conveyor sets.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(0.18, 0.18, 0.17, 1.0);
/** Metres between two ribs. */
uniform float rib_spacing = 0.18;
instance uniform float belt_speed = 0.0;

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	// The belt runs along the model's -Z, so ribs are bands across Z that slide with time.
	float along = local_position.z + TIME * belt_speed;
	float rib = smoothstep(0.42, 0.5, abs(fract(along / rib_spacing) - 0.5));
	vec2 uv = vec2(local_position.x, along) * 0.6;
	vec3 base = texture(albedo_texture, uv).rgb * tint.rgb;
	ALBEDO = base * mix(1.0, 0.55, rib);
	ROUGHNESS = mix(0.75, 0.9, rib);
	NORMAL_MAP = texture(normal_texture, uv).rgb;
}
