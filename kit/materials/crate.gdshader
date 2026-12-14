// A wooden crate: a darker frame around each face and boards inside it.
// Works on a box mesh centered on its origin. box_size is the box size in meters.
shader_type spatial;

uniform vec3 albedo : source_color = vec3(0.66, 0.48, 0.28);
uniform vec3 box_size = vec3(0.6);
uniform float frame_width = 0.07;
uniform float board_width = 0.15;

varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 n = abs(local_normal);
	vec2 uv;
	vec2 half_size;
	if (n.x > 0.5) {
		uv = local_pos.zy; half_size = box_size.zy * 0.5;
	} else if (n.y > 0.5) {
		uv = local_pos.xz; half_size = box_size.xz * 0.5;
	} else {
		uv = local_pos.xy; half_size = box_size.xy * 0.5;
	}
	vec2 to_edge = half_size - abs(uv);
	float edge = min(to_edge.x, to_edge.y);
	vec3 color = albedo;
	// Smooth lines (no flicker at a distance): how much one pixel covers.
	float px = fwidth(edge);
	if (edge < frame_width) {
		// The frame, with a thin dark line where it meets the boards.
		float seam = 1.0 - smoothstep(0.006 - px, 0.006 + px, frame_width - edge);
		color *= mix(0.8, 0.55, seam);
	} else {
		// Boards run sideways, with narrow dark gaps between them.
		float y = (uv.y + half_size.y - frame_width) / board_width;
		float w = fwidth(y);
		float d = abs(fract(y + 0.5) - 0.5); // distance to the nearest gap, in boards
		float gap = 1.0 - smoothstep(0.03 - w, 0.03 + w, d);
		gap *= clamp(1.5 - w * 4.0, 0.0, 1.0); // fade the gaps out far away
		// Each board gets a slightly different shade.
		float board = floor(y + 0.5);
		float shade = 0.92 + 0.08 * fract(sin(board * 12.9898) * 43758.5453);
		color *= mix(shade, 0.5, gap);
		// Edge of the frame, smoothed.
		float seam = 1.0 - smoothstep(0.0, px * 1.5 + 0.004, edge - frame_width);
		color *= mix(1.0, 0.7, seam);
	}
	ALBEDO = color;
	ROUGHNESS = 0.85;
}
