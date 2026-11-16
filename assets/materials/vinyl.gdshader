shader_type spatial;
void fragment() {
 vec2 tile = UV * vec2(32.0, 28.0);
 vec2 line = step(vec2(0.025), fract(tile));
 float grid = line.x * line.y;
 float alternate = mod(floor(tile.x) + floor(tile.y), 2.0);
 ALBEDO = mix(vec3(0.25, 0.30, 0.28), mix(vec3(0.49,0.53,0.47),vec3(0.45,0.49,0.44),alternate),grid);
 ROUGHNESS = 0.76;
}
