// Shared body of arch.gdshader and arch_cutout.gdshader: the material of the modelled architecture
// and props in kit/architecture. Models are UV-mapped in metres in Blender, so one texture size
// works on every piece. Their vertex colour carries baked dirt (red channel: 1 clean, 0 dirty).
// The level-wide wetness and the flood mark come from the global shader parameters that the
// Weather node sets, so every material in a level reacts together.

global uniform float world_wetness;
global uniform float flood_line;

group_uniforms texture;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metallic_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
/** How many metres one copy of the texture covers. */
uniform float texture_size = 2.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness_scale : hint_range(0.0, 2.0) = 1.0;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;

group_uniforms weathering;
/** A photo with large blotches. Sampled across the world to break up repeats and to place puddles. */
uniform sampler2D variation_texture : hint_default_white, filter_linear_mipmap, repeat_enable;
/** How strongly the large blotches lighten and darken the surface. */
uniform float variation : hint_range(0.0, 1.0) = 0.25;
/** How dark the baked dirt in the vertex colour gets. */
uniform float dirt : hint_range(0.0, 1.0) = 0.55;
/** 0 for metal and glazed tiles that stay the same colour wet, 1 for brick and concrete that soak up water. */
uniform float porosity : hint_range(0.0, 1.0) = 1.0;
/** Lets puddles form on flat, upward-facing parts. */
uniform bool puddles = false;
/** Under a roof: the rain set by the weather never reaches it, so it stays dry. The flood stain still shows. */
uniform bool sheltered = false;
/** Leaves the stain of old flood water on walls below the level's flood line. */
uniform bool flood_stain = true;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void arch_surface(vec2 uv, vec4 vcolor, out vec3 albedo, out float rough, out float metal, out vec3 normal_map, out float alpha) {
	vec2 st = uv / texture_size;
	vec4 col = texture(albedo_texture, st);
	albedo = col.rgb * tint.rgb;
	alpha = col.a;
	rough = texture(roughness_texture, st).r * roughness_scale;
	metal = metallic * texture(metallic_texture, st).r;
	normal_map = texture(normal_texture, st).rgb;

	vec3 n = normalize(world_normal);
	float up = smoothstep(0.75, 0.95, n.y);
	// Two scales of one photo, so neither repeats visibly.
	float big = texture(variation_texture, world_position.xz * 0.043 + world_position.y * 0.021).r;
	float small = texture(variation_texture, world_position.xz * 0.19 + vec2(world_position.y * 0.17, 0.37)).r;
	float blotch = clamp((big * 0.6 + small * 0.4 - 0.5) * 3.0 + 0.5, 0.0, 1.0);
	albedo *= mix(1.0 - variation * 0.5, 1.0 + variation * 0.35, blotch);

	float clean = vcolor.r;
	float grime = (1.0 - clean) * dirt;
	albedo *= 1.0 - grime * 0.75;
	rough = mix(rough, 1.0, grime * 0.4);

	if (flood_stain) {
		float below = 1.0 - smoothstep(flood_line - 0.02, flood_line + 0.02, world_position.y);
		float edge = 1.0 - smoothstep(0.0, 0.06, abs(world_position.y - flood_line - 0.03));
		float wall = 1.0 - up;
		float depth = clamp((flood_line - world_position.y) * 0.4, 0.0, 1.0);
		albedo = mix(albedo, albedo * vec3(0.62, 0.6, 0.52), below * wall * (0.55 + depth * 0.3));
		albedo = mix(albedo, vec3(0.16, 0.14, 0.1), edge * wall * 0.55 * (0.6 + blotch * 0.4));
	}

	float wet = sheltered ? 0.0 : clamp(world_wetness, 0.0, 1.0);
	if (wet > 0.0) {
		float soak = wet * mix(0.25, 1.0, porosity);
		albedo *= mix(1.0, 0.55, soak * porosity);
		rough = mix(rough, 0.22, soak);
		if (puddles) {
			float pool = smoothstep(0.62, 0.7, (1.0 - small) * 0.55 + (1.0 - big) * 0.6 - (1.0 - wet) * 0.6) * up;
			albedo = mix(albedo, albedo * 0.45, pool);
			rough = mix(rough, 0.03, pool);
			normal_map = mix(normal_map, vec3(0.5, 0.5, 1.0), pool);
		}
	}
}
