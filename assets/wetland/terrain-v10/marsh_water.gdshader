shader_type spatial;
// No transparency, reflection camera, SSR, displacement or additional draw:
// two existing flat, opaque sheets follow the *actual* triangulated bed.
uniform sampler2D marsh_fields : filter_linear_mipmap, repeat_enable;
uniform sampler2D terrain_depth : filter_linear, repeat_disable;
uniform float ripple_strength : hint_range(0.0,0.08) = 0.023;
uniform float sky_reflection : hint_range(0.0,1.0) = 0.63;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec2 p = world.xz;
	// Sample exact original mesh heights from the authored footprint.
	// Opaque depth-coloured shallows reproduce bank staining without alpha.
	float bed = texture(terrain_depth,(p + vec2(14.0,18.0))/vec2(28.0,36.0)).r*.18-.04;
	float submerged = max(.001-bed,0.0);
	float depth = smoothstep(.001,.027,submerged);
	vec3 broad = texture(marsh_fields,p*.15+vec2(.17,.09)).rgb;
	vec3 fines = texture(marsh_fields,p*.53+vec2(.34,.28)).rgb;

	// Tea-brown/olive water, dark in deeper pockets; light silt near land.
	// Broken low-contrast periphyton/organic mats occupy sheltered shallows.
	vec3 tannin = mix(vec3(.023,.038,.029),vec3(.048,.074,.038),broad.r);
	vec3 shallows = mix(vec3(.094,.083,.043),vec3(.166,.144,.066),broad.r);
	vec3 base = mix(shallows,tannin,depth);
	float mat = smoothstep(.24,.65,broad.b*.72+fines.b*.28) *
		(1.0-smoothstep(.012,.026,submerged));
	base = mix(base,vec3(.123,.142,.047)*(0.76+fines.g*.42),mat*.83);

	// Distort two small crossing waves with the fixed broad field. Distant
	// low-frequency glints dissolve toward a diffuse, humid sky reflection.
	vec2 warped = p + vec2(broad.r,broad.g)*.8;
	float a = dot(warped,vec2(3.1,1.28))-TIME*.41;
	float b = dot(warped,vec2(-1.17,4.53))+TIME*.29;
	float ripple = sin(a)*.65 + sin(b)*.35;
	float grazing = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.1);
	float reflected = (.11+.89*grazing) * sky_reflection * (1.0-mat*.82);
	vec3 horizon = mix(vec3(.076,.118,.122),vec3(.179,.239,.235),broad.r);
	// Soft light breaks in wider but irregular bands; no harsh repeated white lines.
	float glint = pow(clamp(ripple,0.0,1.0),3.0)*(.22+.78*grazing)*.034*(1.0-mat);
	ALBEDO = mix(base,horizon,reflected) + vec3(.010)*ripple*(1.0-mat) + glint*vec3(.9,.98,1.0);
	NORMAL_MAP = vec3(.5+(cos(a)*.75-cos(b)*.25)*ripple_strength*(1.0-mat),
		.5+(cos(a)*.23+cos(b)*.80)*ripple_strength*(1.0-mat),1.0);
	ROUGHNESS = mix(.31,.77,mat*.78+(1.0-depth)*.22);
	SPECULAR = .26;
	METALLIC = 0.0;
}
