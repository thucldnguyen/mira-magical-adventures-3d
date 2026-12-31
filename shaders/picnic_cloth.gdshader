shader_type spatial;
render_mode unshaded;
uniform sampler2D fabric : source_color, filter_linear_mipmap, repeat_enable;
void fragment() {
	float v = texture(fabric, UV * vec2(0.85, 0.205)).g;
	float pattern = smoothstep(0.12, 1.0, v);
	vec3 berry = vec3(0.54, 0.115, 0.21);
	vec3 cream = vec3(0.97, 0.83, 0.67);
	vec3 cloth = mix(berry, cream, pattern);
	float edge = min(min(UV.x, 1.0-UV.x)*4.5, min(UV.y, 1.0-UV.y));
	cloth = mix(berry, cloth, smoothstep(0.02,0.036,edge));
	cloth *= 0.96 + 0.04 * dot(NORMAL, normalize(vec3(-0.4,0.5,0.75)));
	ALBEDO = OUTPUT_IS_SRGB ? cloth : pow(cloth,vec3(2.2));
}
