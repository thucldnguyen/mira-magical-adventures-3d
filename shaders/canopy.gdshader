shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic;
uniform float breeze = 1.0;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	float sway = sin(TIME*1.5 + world.z*0.87 + world.x*0.45);
	VERTEX.x += 0.024 * breeze * sway * min(VERTEX.y,6.0);
}
void fragment() {
	vec4 tex = texture(leaves,UV);
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.39;
	ROUGHNESS = 0.93;
	if(!FRONT_FACING) NORMAL = -NORMAL;
}
