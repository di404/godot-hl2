shader_type spatial;
render_mode cull_disabled;
// arch.gdshader for see-through sheets such as gratings and chain-link fence: the albedo
// texture's alpha cuts holes into the surface.
#include "res://kit/materials/arch/arch.gdshaderinc"

void fragment() {
	vec3 albedo; float rough; float metal; vec3 nm; float alpha;
	arch_surface(UV, COLOR, albedo, rough, metal, nm, alpha);
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	METALLIC = metal;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = normal_strength;
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
