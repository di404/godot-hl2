shader_type spatial;
// Level surface for whitebox shapes such as CSG boxes. The textures are projected from the world,
// so shapes need no UVs and textures line up across neighbouring boxes.

group_uniforms texture;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
/** How many metres one copy of the texture covers. */
uniform float texture_size = 2.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness_scale : hint_range(0.0, 2.0) = 1.0;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;

group_uniforms wear;
/** A photo with blotches (any texture works) that decides where dirt sits and where paint has flaked off. */
uniform sampler2D wear_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
/** The wear photo's average brightness and how much it varies, so its blotches can be stretched to full strength. */
uniform float wear_center = 0.72;
uniform float wear_spread = 0.02;
/** How many metres one blotch pattern covers. */
uniform float wear_size = 7.0;

group_uniforms paint;
/** Paints walls in two colours with a stripe between them, like an old corridor. Floors and ceilings stay bare. */
uniform bool painted = false;
uniform vec4 lower_paint : source_color = vec4(0.2, 0.29, 0.27, 1.0);
uniform vec4 upper_paint : source_color = vec4(0.62, 0.62, 0.57, 1.0);
uniform vec4 stripe_color : source_color = vec4(0.14, 0.13, 0.12, 1.0);
/** Height of the stripe above the floor, in metres. */
uniform float band_height = 1.15;
uniform float stripe_width = 0.07;
/** How much paint has flaked off, showing the bare wall. */
uniform float chipping : hint_range(0.0, 1.0) = 0.3;
uniform float paint_roughness : hint_range(0.0, 1.0) = 0.6;

group_uniforms grime;
/** World height of the floor that dirt collects above. */
uniform float floor_height = 0.0;
/** How high the dirt reaches up the walls, in metres. */
uniform float grime_height = 0.6;
uniform float grime_amount : hint_range(0.0, 1.0) = 0.45;

varying vec3 world_position;
varying vec3 world_normal;


void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}


vec3 blend_weights(vec3 n) {
	vec3 w = pow(abs(n), vec3(8.0));
	return w / (w.x + w.y + w.z);
}


// One sample per axis, mixed by how much the surface faces that axis.
vec4 project(sampler2D tex, vec3 p, vec3 w) {
	return texture(tex, vec2(p.z, -p.y)) * w.x + texture(tex, p.xz) * w.y + texture(tex, vec2(p.x, -p.y)) * w.z;
}


float project_wear(vec3 p, vec3 w) {
	vec3 c = texture(wear_texture, vec2(p.z, -p.y)).rgb * w.x + texture(wear_texture, p.xz).rgb * w.y + texture(wear_texture, vec2(p.x, -p.y)).rgb * w.z;
	return dot(c, vec3(0.333));
}


vec3 project_normal(vec3 p, vec3 n, vec3 w) {
	vec3 tx = texture(normal_texture, vec2(p.z, -p.y)).xyz * 2.0 - 1.0;
	vec3 ty = texture(normal_texture, p.xz).xyz * 2.0 - 1.0;
	vec3 tz = texture(normal_texture, vec2(p.x, -p.y)).xyz * 2.0 - 1.0;
	ty.y = -ty.y;
	tx.xy *= normal_strength;
	ty.xy *= normal_strength;
	tz.xy *= normal_strength;
	// Whiteout blend: each tangent-space normal is laid onto the surface normal of its axis.
	tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	return normalize(tx.zyx * w.x + ty.xzy * w.y + tz * w.z);
}


void fragment() {
	vec3 n = normalize(world_normal);
	vec3 w = blend_weights(n);
	vec3 p = world_position / texture_size;

	vec3 base = project(albedo_texture, p, w).rgb * tint.rgb;
	float rough = project(roughness_texture, p, w).r * roughness_scale;
	float metal = metallic;
	float wall = 1.0 - smoothstep(0.4, 0.7, abs(n.y));
	float height = world_position.y - floor_height;
	// Two scales of the wear photo, stretched so their blotches cover the whole 0 to 1 range.
	vec3 q = world_position / wear_size;
	float wear_a = project_wear(q, w);
	float wear_b = project_wear(q * 3.7 + 0.31, w);
	float blotch = clamp(((wear_a + wear_b) * 0.5 - wear_center) / wear_spread * 0.3 + 0.5, 0.0, 1.0);
	float blotch_large = clamp((wear_a - wear_center) / wear_spread * 0.3 + 0.5, 0.0, 1.0);

	if (painted && wall > 0.0) {
		float lower = 1.0 - smoothstep(band_height - 0.004, band_height + 0.004, height);
		float stripe = step(abs(height - band_height), stripe_width * 0.5);
		vec3 paint = mix(upper_paint.rgb, lower_paint.rgb, lower);
		paint = mix(paint, stripe_color.rgb, stripe);
		// Old paint is never one flat colour: let the blotches show through faintly.
		paint *= mix(0.86, 1.08, blotch);
		float bare = smoothstep(1.0 - chipping * 0.5, 1.0 - chipping * 0.5 + 0.02, blotch_large * (0.8 + lower * 0.2));
		base = mix(base, mix(base * 0.7, paint, 1.0 - bare), wall);
		rough = mix(rough, mix(paint_roughness, rough, bare), wall);
	}

	float grime = (1.0 - smoothstep(0.0, grime_height, height)) * wall * grime_amount;
	grime *= smoothstep(0.15, 0.75, blotch);
	base *= 1.0 - grime * 0.6;
	rough = mix(rough, 1.0, grime * 0.5);

	ALBEDO = base;
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	METALLIC = metal;
	NORMAL = normalize((VIEW_MATRIX * vec4(project_normal(p, n, w), 0.0)).xyz);
}
