shader_type spatial;
#include "res://kit/materials/arch/arch.gdshaderinc"

void fragment() {
	vec3 albedo; float rough; float metal; vec3 nm; float alpha;
	arch_surface(UV, COLOR, albedo, rough, metal, nm, alpha);
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	METALLIC = metal;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = normal_strength;
}
