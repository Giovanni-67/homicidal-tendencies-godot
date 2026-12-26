shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// One opaque surface: stylized night-sky Fresnel, normal ripples, and
// broken pools of distant practical light. No screen texture or extra pass.
uniform vec4 deep_water : source_color = vec4(0.055, 0.16, 0.22, 1.0);
uniform vec4 horizon_tint : source_color = vec4(0.16, 0.28, 0.36, 1.0);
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
	// Fade small waves once their frequency no longer fits a pixel.
	float detail = 1.0 - smoothstep(0.85, 2.8, max(fwidth(a), fwidth(b)));
	float ripple = (0.43 * sin(a) + 0.33 * sin(b)) * detail + 0.24 * sin(c);
	vec2 slope = vec2(0.039 * cos(a) - 0.046 * cos(b), 0.047 * cos(a) + 0.021 * cos(b)) * detail + vec2(0.010, 0.015) * cos(c);
	vec3 up_view = mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0);
	// Leave the thin box side faces intact and animate its upper surface.
	if (dot(NORMAL, up_view) > 0.5) {
		NORMAL = normalize(mat3(VIEW_MATRIX) * normalize(vec3(slope.x, 1.0, slope.y)));
	}
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 color = mix(deep_water.rgb, horizon_tint.rgb, fresnel * 0.70);
	ALBEDO = color * (1.0 + ripple * 0.16);
	ROUGHNESS = 0.42 + 0.08 * ripple;
	SPECULAR = 0.36;
	// These are a bounded subset of the existing skyline window placements.
	vec3 eye = CAMERA_POSITION_WORLD;
	float glint = practical_glint(p, eye, vec3(-9.75, 1.99, -19.87), ripple);
	glint += practical_glint(p, eye, vec3(-2.55, 1.55, -19.87), ripple);
	glint += practical_glint(p, eye, vec3(4.65, 1.12, -19.87), ripple);
	glint += practical_glint(p, eye, vec3(11.85, 3.72, -19.87), ripple);
	float broken = smoothstep(-0.15, 0.65, ripple);
	EMISSION = vec3(0.72, 0.49, 0.25) * min(glint, 1.0) * broken * 0.25;
}
