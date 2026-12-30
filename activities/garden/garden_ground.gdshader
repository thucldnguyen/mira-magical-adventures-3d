shader_type spatial;
render_mode diffuse_burley, specular_disabled;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.04;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = world_pos.xz;
	float n_large = fbm(xz * 0.10);
	float n_med   = fbm(xz * 0.34 + vec2(11.2, 5.7));
	float n_fine  = noise(xz * 5.2);

	// Calm, matte Sunflower Hill clover meadow (no bright white sand blow-out on WebGL)
	vec3 grass_shade = vec3(0.18, 0.40, 0.19);
	vec3 grass_base  = vec3(0.24, 0.49, 0.21);
	vec3 grass_warm  = vec3(0.32, 0.54, 0.21);
	vec3 col = mix(grass_shade, grass_base, smoothstep(0.24, 0.66, n_large));
	col = mix(col, grass_warm, smoothstep(0.46, 0.86, n_med) * 0.58);

	// Soft earthy garden footpath ring connecting the 3 beds, seed crates, can, and basket
	float clearing_d = length((xz - vec2(0.0, 1.2)) * vec2(0.14, 0.22));
	float warm_patch = (1.0 - smoothstep(0.65, 1.15, clearing_d + (n_med - 0.5) * 0.18)) * 0.18;
	col = mix(col, vec3(0.34, 0.48, 0.22), warm_patch);

	col *= (0.94 + 0.12 * n_fine);

	ALBEDO = col;
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
}
