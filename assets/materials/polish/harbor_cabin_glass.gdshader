shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Opaque tinted cabin glass on the existing authored loft. A shallow sky
// sheen and a warmer low horizon are inexpensive color cues, not a real
// reflected scene, transparency, or an additional rendering pass.
uniform vec4 low_tint : source_color = vec4(0.10, 0.18, 0.21, 1.0);
uniform vec4 sky_tint : source_color = vec4(0.30, 0.43, 0.49, 1.0);
varying vec3 pane_local;

void vertex() {
	pane_local = VERTEX;
}

void fragment() {
	float pane_height = clamp((pane_local.y - 0.99) / 0.49, 0.0, 1.0);
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	float horizon = 1.0 - smoothstep(0.035, 0.14, abs(pane_height - 0.60 + pane_local.z * 0.055));
	vec3 tint = mix(low_tint.rgb, sky_tint.rgb, 0.16 + 0.68 * smoothstep(0.12, 0.94, pane_height));
	ALBEDO = mix(tint, sky_tint.rgb, fresnel * 0.30);
	ROUGHNESS = 0.30;
	METALLIC = 0.08;
	SPECULAR = 0.46;
	EMISSION = sky_tint.rgb * (0.06 + 0.08 * horizon + 0.07 * fresnel);
}
