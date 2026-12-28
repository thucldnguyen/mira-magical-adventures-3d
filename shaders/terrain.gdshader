shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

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

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = world_pos.xz;
	float n_large = fbm(xz * 0.09);
	float n_med   = fbm(xz * 0.35 + vec2(13.4, 7.1));
	float n_fine  = noise(xz * 2.2);

	// Rich sunlit meadow grass palette (lush clover + warm meadow gold + dappled shade)
	vec3 grass_base  = vec3(0.24, 0.50, 0.21);
	vec3 grass_warm  = vec3(0.35, 0.58, 0.22);
	vec3 grass_shade = vec3(0.17, 0.39, 0.19);
	vec3 col = mix(grass_shade, grass_base, smoothstep(0.25, 0.65, n_large));
	col = mix(col, grass_warm, smoothstep(0.45, 0.85, n_med) * 0.65);

	// Biome blending: Whispering Mushroom Grove (West, rich emerald moss)
	float grove_w = smoothstep(16.0, 6.0, length(xz - vec2(-24.0, -10.0)));
	col = mix(col, vec3(0.16, 0.41, 0.23) * (0.85 + 0.3 * n_med), grove_w * 0.72);

	// Biome blending: Sunflower Hill (South, warm golden sunlit meadow)
	float hill_w = smoothstep(17.0, 6.0, length(xz - vec2(-12.0, 20.0)));
	col = mix(col, vec3(0.40, 0.58, 0.20) * (0.88 + 0.25 * n_med), hill_w * 0.65);

	// Biome blending: Crystal River sandy banks (x = 12.0)
	float bank_d = abs(xz.x - 12.0);
	float sand_w = smoothstep(5.4, 3.2, bank_d + (n_med - 0.5) * 1.1);
	vec3 sand_col = mix(vec3(0.70, 0.60, 0.42), vec3(0.80, 0.71, 0.52), n_fine);
	col = mix(col, sand_col, sand_w);

	// Organic meandering dirt paths with pebbled micro-detail!
	float d_path = min(
		min(seg_dist(xz, vec2(0.0, -5.0), vec2(0.0, 2.2)),
		    seg_dist(xz, vec2(0.0, 1.5), vec2(24.0, 1.5))),
		min(seg_dist(xz, vec2(0.0, 1.5), vec2(-24.0, -9.5)),
		    seg_dist(xz, vec2(0.0, 1.5), vec2(-11.0, 19.5)))
	);
	float path_mask = smoothstep(2.15, 1.35, d_path + (n_med - 0.5) * 0.75);
	// Don't paint dirt over the river water
	path_mask *= smoothstep(2.6, 3.8, bank_d);
	vec3 dirt_col = mix(vec3(0.62, 0.48, 0.33), vec3(0.72, 0.59, 0.41), n_fine * 0.65 + n_med * 0.35);
	col = mix(col, dirt_col, path_mask * 0.92);

	// Subtle dappled micro-texture so ground never looks flat
	col *= (0.93 + 0.14 * n_fine);

	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.84, path_mask);
	METALLIC = 0.0;
}
