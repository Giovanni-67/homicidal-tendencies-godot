shader_type spatial;
uniform sampler2D aggregate : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(.7,.72,.65,1.0);
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec3 stone=texture(aggregate,world.xz*1.8).rgb;
 float grain=dot(stone,vec3(.299,.587,.114));
 vec2 cell=fract(world.xz/0.6);
 float joint=1.0-smoothstep(.002,.006,min(min(cell.x,1.0-cell.x),min(cell.y,1.0-cell.y)));
 ALBEDO=tint.rgb*(.87+grain*.22)*(1.0-joint*.09);
 ROUGHNESS=.68;
}
