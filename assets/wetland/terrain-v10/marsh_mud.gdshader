shader_type spatial;
// One opaque, unchanged earth mesh. World-space packed material channels
// describe decomposing organics, mineral grit and moisture, never loose slabs.
uniform sampler2D marsh_fields : filter_linear_mipmap, repeat_enable;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = world.xz;
	vec3 strata = texture(marsh_fields, p * .19).rgb;
	vec3 grains = texture(marsh_fields, p * 1.31 + vec2(.29,.47)).rgb;
	// Near the current waterline, peat stays damp and dark. High points
	// retain warmer dry marl and silt; scattered leaf deposits interrupt it.
	float exposure = smoothstep(.001, .026, world.y);
	float dry = smoothstep(.25, .75, strata.r * .68 + grains.r * .32) * exposure;
	vec3 wet_peat = vec3(.062,.051,.030);
	vec3 dry_silt = vec3(.193,.153,.090);
	vec3 earth = mix(wet_peat,dry_silt,dry);
	float litter = smoothstep(.24,.66,strata.b*.60+grains.b*.40);
	earth = mix(earth, vec3(.074,.081,.038), litter*.59);
	float grit = smoothstep(.20,.80,grains.g);
	ALBEDO = earth * mix(.72,1.29,grit);
	ROUGHNESS = mix(.74,.96,exposure);
	SPECULAR = .13;
}
