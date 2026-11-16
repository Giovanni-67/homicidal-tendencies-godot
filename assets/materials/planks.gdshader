shader_type spatial;
void fragment(){
 vec2 p=UV*vec2(18.0,220.0);
 float seam=step(.025,fract(p.y));
 float grain=sin(p.x*23.0+sin(p.y*4.0))*.018;
 ALBEDO=mix(vec3(.42,.31,.18),vec3(.66,.58,.45)+grain,seam);
 ROUGHNESS=.68;
}
