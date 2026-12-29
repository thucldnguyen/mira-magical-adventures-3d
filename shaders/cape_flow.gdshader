shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 cape_color : source_color = vec4(0.42, 0.20, 0.72, 1.0);
uniform vec4 trim_color : source_color = vec4(0.96, 0.78, 0.24, 1.0);
uniform float flow_amount : hint_range(0.0, 1.5) = 0.25;
uniform float bank_bend : hint_range(-1.0, 1.0) = 0.0;
uniform float motion_scale : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	// UV.y = 0 at shoulders (pinned!), UV.y = 1 at bottom hem (flows freely!)
	float pin = smoothstep(0.05, 0.95, UV.y);
	float pin2 = pin * pin;
	float t = TIME * (3.2 + flow_amount * 6.5);

	// Billow backward (-Z is behind Mira when she faces +Z) and lift slightly in flight!
	float back_lift = pin2 * (0.14 + flow_amount * 0.78);
	float wave_z = sin(UV.y * 6.5 - t + UV.x * 2.5) * (0.04 + flow_amount * 0.11) * pin * motion_scale;
	float wave_x = cos(UV.y * 4.5 - t * 0.85) * (0.025 + flow_amount * 0.06) * pin * motion_scale;

	VERTEX.z -= back_lift + wave_z;
	VERTEX.y += pin2 * (flow_amount * 0.42);
	VERTEX.x += bank_bend * pin2 * 0.35 + wave_x;
}

void fragment() {
	// Gold trim along the side & bottom edges of Mira's purple superhero cape!
	float edge_x = min(UV.x, 1.0 - UV.x);
	float edge_b = 1.0 - UV.y;
	float is_trim = 1.0 - smoothstep(0.045, 0.07, min(edge_x, edge_b));
	ALBEDO = mix(cape_color.rgb, trim_color.rgb, is_trim);
	ROUGHNESS = mix(0.62, 0.36, is_trim);
	METALLIC = mix(0.04, 0.30, is_trim);
}
