// 모래의 왕국의 창(가까운 것): 작은 해 원반. 겹겹의 동심 고리로 켜져 있고, 끄면(on 1 → 0) 바깥 고리부터 식으며
// 마지막에 가운데 한 점이 남았다 사라진다. 꺼진 창은 까만 유리에 하늘빛이 비스듬히 걸린다.
shader_type spatial;
render_mode cull_back;

uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform float on : hint_range(0.0, 1.0) = 1.0;
uniform float energy = 1.6;
uniform vec3 hot : source_color = vec3(1.0, 0.78, 0.44);
uniform vec3 rim_col : source_color = vec3(0.93, 0.45, 0.13);
uniform float seed = 0.0;

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float edge = 1.0 - smoothstep(0.97, 1.0, r);
	float a = atan(q.y, q.x);
	float aa = fwidth(r);
	// 동심 살(룬 유리를 문 가는 합금 고리)과 어긋난 짧은 새김
	float rings = 0.0;
	for (int i = 1; i < 5; i++) {
		float rr = float(i) * 0.2 + 0.02;
		float notch = step(0.16, fract(a / 6.28318 * float(3 + i * 2) + float(i) * 0.31 + seed));
		rings = max(rings, (1.0 - smoothstep(0.012, 0.012 + aa * 1.5, abs(r - rr))) * mix(0.45, 1.0, notch));
	}
	float n = texture(noise_rg, q * 0.35 + vec2(seed, TIME * 0.012)).r;
	float body = mix(1.15, 0.42, smoothstep(0.0, 1.0, r)) * mix(0.75, 1.2, n);
	float lit = smoothstep(r - 0.12, r + 0.04, on * 1.16 - 0.04) * step(0.001, on);
	float glow = lit * body * (1.0 - rings * 0.78);
	vec3 col = mix(hot, rim_col, smoothstep(0.25, 1.0, r));
	ALBEDO = mix(vec3(0.02, 0.022, 0.028), vec3(0.16, 0.12, 0.08), rings);
	ROUGHNESS = 0.22;
	METALLIC = 0.2;
	EMISSION = col * glow * energy * edge;
}
