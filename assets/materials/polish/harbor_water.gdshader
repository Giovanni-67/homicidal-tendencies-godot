shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// One opaque surface: stylized night-sky Fresnel, normal ripples, and
// broken pools of distant practical light. No screen texture or extra pass.
uniform vec4 deep_water : source_color = vec4(0.09, 0.21, 0.27, 1.0);
uniform vec4 horizon_tint : source_color = vec4(0.20, 0.31, 0.38, 1.0);
uniform vec3 harbor_origin = vec3(0.0);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Approximate the reflection footprint of a distant luminous window on
// the water plane. A soft stretched lobe is split by the moving ripples.
// This is authored lighting, not a reflection of scene geometry.
float practical_glint(vec2 p, vec3 eye, vec3 light_at, float ripple) {
	float t = (eye.y - world.y) / max(0.1, eye.y + light_at.y - 2.0 * world.y);
	vec2 center = mix(eye.xz, light_at.xz, clamp(t, 0.0, 1.0));
	vec2 axis = normalize(light_at.xz - eye.xz + vec2(0.001, 0.0));
	vec2 offset = p - center;
	float across = dot(offset, vec2(-axis.y, axis.x));
	float along = dot(offset, axis);
	float strip = 1.0 - smoothstep(0.04, 0.48, abs(across + ripple * 0.16));
	float reach = 1.0 - smoothstep(0.24, 2.6, abs(along));
	return strip * reach;
}

void fragment() {
	vec2 p = world.xz;
	float a = dot(p, vec2(3.9, 4.7)) - TIME * 0.83 + sin(dot(p, vec2(0.61, 0.82)) + TIME * 0.12) * 1.7;
	float b = dot(p, vec2(-4.7, 2.1)) + TIME * 0.58 + sin(dot(p, vec2(0.89, -0.48)) - TIME * 0.16) * 1.6;
	float c = dot(p, vec2(0.75, 1.15)) - TIME * 0.27;
	// Broken short capillary crests follow uneven cross waves, rather than
	// uniform blurred long stripes. Fade them before their period is subpixel.
	float d = dot(p, vec2(12.2, -7.6)) + TIME * 1.02 + 1.4 * sin(c);
	float detail = 1.0 - smoothstep(0.85, 2.8, max(fwidth(a), fwidth(b)));
	float fine_detail = 1.0 - smoothstep(0.55, 2.0, fwidth(d));
	float wave_a = sin(a), wave_b = sin(b), wave_c = sin(c), wave_d = sin(d);
	float ripple = (0.43 * wave_a + 0.33 * wave_b) * detail + 0.24 * wave_c;
	float fine_crest = smoothstep(0.50, 0.91, wave_d) * fine_detail * smoothstep(-0.40, 0.48, ripple);
	float fine_slope = 0.022 * cos(d) * fine_detail;
	vec2 slope = vec2(0.054 * cos(a) - 0.059 * cos(b), 0.063 * cos(a) + 0.032 * cos(b)) * detail + vec2(0.014, 0.022) * cos(c) + vec2(fine_slope, -0.65 * fine_slope);
	vec3 up_view = mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0);
	// Leave the thin box side faces intact and animate its upper surface.
	if (dot(NORMAL, up_view) > 0.5) {
		NORMAL = normalize(mat3(VIEW_MATRIX) * normalize(vec3(slope.x, 1.0, slope.y)));
	}
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 color = mix(deep_water.rgb, horizon_tint.rgb, fresnel * 0.70);
	// Local dock shadow suggests contact without adding a probe or another
	// surface; the original quay footprint is unchanged and anchored once.
	vec2 local = world.xz - harbor_origin.xz;
	float dock_shadow = (1.0 - smoothstep(0.10, 1.0, abs(local.y - 1.3))) * smoothstep(-15.1, -14.4, local.x) * (1.0 - smoothstep(4.35, 5.1, local.x));
	ALBEDO = color * (1.0 + ripple * 0.28 + fine_crest * 0.13) * (1.0 - 0.17 * dock_shadow);
	ROUGHNESS = 0.40 + 0.09 * ripple - 0.05 * fine_crest;
	SPECULAR = 0.38;
	// These are a bounded subset of the existing skyline window placements.
	vec3 eye = CAMERA_POSITION_WORLD;
	float glint = practical_glint(p, eye, harbor_origin + vec3(-9.75, 1.99, -19.87), ripple);
	glint += practical_glint(p, eye, harbor_origin + vec3(-2.55, 1.55, -19.87), ripple);
	glint += practical_glint(p, eye, harbor_origin + vec3(4.65, 1.12, -19.87), ripple);
	glint += practical_glint(p, eye, harbor_origin + vec3(11.85, 3.72, -19.87), ripple);
	// The same four authored window glints break into narrow ripples: the
	// small moving wavelets catch more light than the intervening troughs.
	float broken = smoothstep(-0.10, 0.65, ripple) * (0.60 + 0.40 * fine_crest);
	float crest = smoothstep(0.12, 0.76, ripple);
	vec3 sky_ripple = vec3(0.034, 0.061, 0.079) * crest + vec3(0.018, 0.034, 0.046) * fine_crest;
	EMISSION = (sky_ripple + vec3(0.72, 0.49, 0.25) * min(glint, 1.0) * broken * 0.54) * (1.0 - 0.20 * dock_shadow);
}
