shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 hero;
uniform float breeze = 1.0;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	float sway = sin(TIME*1.5 + world.z*0.87 + world.x*0.45);
	VERTEX.x += 0.024 * breeze * sway * min(VERTEX.y,6.0);
}
void fragment() {
	vec4 tex = texture(leaves,UV);
	// Cut a small sightline through foreground leaves while preserving the silhouette.
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 ray = normalize(eye-hero);
	float along = dot(world-hero,ray);
	float gap = length(world-hero-along*ray);
	if (along > -0.2 && gap < 0.69) discard;
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.39;
	ROUGHNESS = 0.93;
	if(!FRONT_FACING) NORMAL = -NORMAL;
}
