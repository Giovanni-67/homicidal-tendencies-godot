shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Static weathered timber, measured in existing quayside mesh meters.
// One small original tileable grain sample. Seams are staggered by board
// row, not a checker texture or overlaid/coplanar slab. No moving geometry.
uniform sampler2D grain_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 wood_tone : source_color = vec4(0.67, 0.59, 0.46, 1.0);
varying vec3 local_pos;
varying float top_face;

void vertex() {
	local_pos = VERTEX;
	top_face = NORMAL.y;
}

float seam(float q, float w) {
	float edge = min(fract(q), 1.0 - fract(q));
	float aa = max(.0008, fwidth(q) * .58);
	// Avoid shimmer when far boards become narrower than a pixel.
	return (1.0 - smoothstep(w, w + aa, edge)) * (1.0 - smoothstep(.10,.44,aa));
}

void fragment() {
	// Long planks run parallel to the quay, with a different end-joint
	// location on each neighboring row. Salt-weathered roughness remains matte.
	float cross_board = (local_pos.z + 2.7) / .235;
	float row = floor(cross_board);
	float shift = fract(row * .61803399) * 2.95;
	float lengthwise = (local_pos.x + shift) / 2.95;
	float board = floor(lengthwise);
	float grain = texture(grain_tex, vec2(local_pos.x * .31 + row * .17, local_pos.z * 2.1)).r;
	float grain_tone = mix(.73, 1.24, grain);
	float variation = .86 + .21 * fract(sin((row * 13.1 + board * 4.73)) * 1548.36);
	float gap = max(seam(cross_board,.009), seam(lengthwise,.0027));
	float edge = smoothstep(.025,.13,abs(abs(local_pos.z)-2.7));
	vec3 finish = wood_tone.rgb * grain_tone * variation;
	finish *= mix(.48,1.0,edge);
	finish *= mix(1.0,.38,gap);
	if (top_face < .5) finish = wood_tone.rgb * (.45 + grain * .29);
	ALBEDO = finish;
	ROUGHNESS = .88 + .07 * (1.0-grain);
	SPECULAR = .15;
}
