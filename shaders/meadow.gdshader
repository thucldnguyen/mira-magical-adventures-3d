shader_type spatial;
varying vec2 p;
void vertex(){p = VERTEX.xz;}
float road(vec2 end, vec2 q){
	vec2 v = end - vec2(0.,1.5);
	return length(q - v * clamp(dot(q,v)/dot(v,v),0.,1.));
}
void fragment(){
	float waves = sin(p.x*1.7 + sin(p.y*2.3)) * cos(p.y*1.9) + 0.5*sin(p.x*6.1-p.y*3.);
	float tone = sin(p.x*0.61+sin(p.y*0.75)) * cos(p.y*.47);
	vec3 grass = vec3(.47,.72,.44);
	grass = mix(grass,vec3(.32,.59,.55),1.-smoothstep(3.,13.,length(p-vec2(-24.,-10.))));
	grass = mix(grass,vec3(.74,.78,.37),1.-smoothstep(4.,14.,length(p-vec2(-12.,20.))));
	grass = mix(grass,vec3(.34,.72,.60),1.-smoothstep(3.,11.,abs(p.x-12.)));
	vec2 q=p-vec2(0.,1.5);
	q += .34*sin(q.yx*.65) + .09*waves;
	float d=min(min(road(vec2(-25.,-10.),q),road(vec2(-11.,20.),q)),min(road(vec2(24.,1.5),q),road(vec2(0.,-5.),q)));
	vec3 sand = vec3(.90,.74,.53) + .02*waves - .055*smoothstep(.8,1.55,d);
	vec3 c=mix(sand,grass+.034*tone+.013*waves,smoothstep(1.38,1.57,d));
	ALBEDO=OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2)); ROUGHNESS=1.; SPECULAR=0.;
}
