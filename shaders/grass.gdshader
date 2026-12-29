shader_type spatial;
render_mode cull_disabled, unshaded;
uniform float breeze = 1.0;
varying vec3 tint;
void vertex(){
	vec3 root = MODEL_MATRIX[3].xyz;
	float seed = fract(sin(dot(root.xz, vec2(17.21,73.43)))*1351.9);
	float tip = clamp(VERTEX.y*0.81,0.,1.);
	float sway = sin(TIME*1.7 + root.x*0.55 + root.z*0.83);
	VERTEX.x += tip*tip*breeze*(sway*0.14+0.12);
	vec3 base = mix(vec3(0.17,0.48,0.25),vec3(0.28,0.61,0.20), seed);
	vec3 top = mix(vec3(0.55,0.85,0.27),vec3(0.84,0.94,0.39),seed);
	if(root.z > 26. && root.x < 0.) top = mix(top, vec3(1.,0.8,0.32),0.55);
	tint = mix(base,top,tip);
}
void fragment(){ ALBEDO = tint; }
