// 마지막 수문장의 가슴에 매달린 이름돌 셋(g1.3.738). 정점 색 r = 몇째 돌, UV = 돌 앞면의 자리. lit만큼 위에서부터 켜진다. 새긴 글자는 홈이라 빛은 깊은 곳에만 있다.
shader_type spatial;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float lit = 0.0;         // 켜진 이름의 수(0~3)
uniform float flare = 0.0;       // 이름을 부르는 순간

float bar(vec2 p, vec2 a, vec2 b) {
	vec2 q = p - a, d = b - a;
	return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0));
}

void fragment() {
	float n = texture(noise_tex, UV * 0.8 + COLOR.r).r;
	float id = floor(COLOR.r * 3.0);
	vec2 p = UV - 0.5;
	float d = bar(p, vec2(0.0, -0.36), vec2(0.0, 0.36));                 // 세로 줄기에 가지가 다른 룬 셋
	if (id < 0.5) {
		d = min(d, min(bar(p, vec2(0.0, 0.30), vec2(0.24, 0.10)), bar(p, vec2(0.0, 0.06), vec2(0.24, -0.14))));
	} else if (id < 1.5) {
		d = min(d, min(bar(p, vec2(-0.24, 0.24), vec2(0.0, 0.02)), bar(p, vec2(0.24, 0.24), vec2(0.0, 0.02))));
	} else {
		d = min(d, min(bar(p, vec2(-0.22, 0.12), vec2(0.22, -0.12)), bar(p, vec2(-0.20, -0.30), vec2(0.20, -0.30))));
	}
	float face = step(0.6, COLOR.g);
	float cut = (1.0 - smoothstep(0.035, 0.065, d)) * face;
	float deep = (1.0 - smoothstep(0.0, 0.045, d)) * face;
	float on = clamp(lit - id, 0.0, 1.0);
	ALBEDO = mix(mix(vec3(0.085, 0.080, 0.075), vec3(0.17, 0.155, 0.135), n), vec3(0.012), cut);
	ROUGHNESS = 0.78;
	SPECULAR = 0.3;
	EMISSION = vec3(0.98, 0.80, 0.46) * (deep * (0.9 + 1.6 * flare) + 0.05 * face * (1.0 - cut)) * on;
}
