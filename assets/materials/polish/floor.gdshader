shader_type spatial;
uniform sampler2D aggregate : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(.7,.72,.65,1.0);
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 // Soften aggregate at oblique angles rather than sparkling behind the cast.
 vec2 tile = world.xz / 0.6;
 vec2 footprint = max(fwidth(tile), vec2(0.0001));
 float detail = 1.0 - smoothstep(0.025, 0.15, max(footprint.x, footprint.y));
 vec3 stone = texture(aggregate, world.xz * 1.8).rgb;
 float grain = dot(stone, vec3(0.299, 0.587, 0.114));
 // Integrate narrow grout per axis; distant lines fade instead of growing wider.
 vec2 edge = 0.5 - abs(fract(tile) - 0.5);
 vec2 width = max(footprint, vec2(0.002));
 vec2 grout = (1.0 - smoothstep(vec2(0.0), width + 0.004, edge)) * min(vec2(1.0), 0.008 / width);
 float joint = max(grout.x, grout.y);
 ALBEDO = tint.rgb * (0.89 + (grain - 0.45) * 0.14 * detail) * (1.0 - joint * 0.11);
 ROUGHNESS = mix(0.69, 0.79, joint);
}
