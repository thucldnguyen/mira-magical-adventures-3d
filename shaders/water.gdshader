shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.32, 0.78, 0.92, 0.86);
uniform vec4 deep_color : source_color = vec4(0.16, 0.56, 0.80, 0.94);
uniform vec4 foam_color : source_color = vec4(0.92, 0.98, 1.0, 0.95);
uniform float flow_speed = 0.65;
uniform float wave_scale = 0.45;

void vertex() {
	float t = TIME * 1.8;
	float w = sin(VERTEX.x * 0.6 + t) * 0.012 + cos(VERTEX.z * 0.5 - t * 1.2) * 0.012;
	VERTEX.y += w;
}

void fragment() {
	vec2 uv1 = UV * vec2(6.0, 18.0) + vec2(0.0, -TIME * flow_speed);
	vec2 uv2 = UV * vec2(10.0, 26.0) + vec2(sin(TIME * 0.5) * 0.2, -TIME * flow_speed * 1.4);
	float ripple = sin(uv1.x * 6.283 + sin(uv1.y * 4.0)) * 0.5 + 0.5;
	float sparkle = pow(max(0.0, sin(uv2.x * 6.283) * cos(uv2.y * 6.283)), 6.0);
	float edge = smoothstep(0.0, 0.14, UV.x) * (1.0 - smoothstep(0.86, 1.0, UV.x));
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, edge * 0.75 + ripple * 0.15);
	col = mix(col, foam_color.rgb, (1.0 - edge) * (0.40 + 0.23*sin(uv1.y * 4. + ripple*2.)) + sparkle * 0.45);
	ALBEDO = col;
	ROUGHNESS = 0.16;
	METALLIC = 0.05;
	ALPHA = mix(shallow_color.a, deep_color.a, edge);
}
