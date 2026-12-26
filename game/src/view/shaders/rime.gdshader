// 팔백 년 묵은 얼음(g1.3.674): 겉은 서리가 뿌옇고, 벗겨진 자리로 깊은 푸른 속과 금이 보인다. 투명하지 않다(뒤가 비치지 않아 값이 싸다).
shader_type spatial;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float glow = 0.05;       // 속에서 도는 옅은 빛

varying vec3 at;
varying vec3 way;

void vertex() {
	at = VERTEX;
	way = NORMAL;
}

vec4 around(vec3 p, vec3 w) {   // 세 쪽에서 입힌 결
	return texture(noise_tex, p.zy) * w.x + texture(noise_tex, p.xz) * w.y + texture(noise_tex, p.xy) * w.z;
}

// 결의 등고선을 금으로 쓰던 때는 하늘색 물감에 흰 얼룩을 두른 만화 얼음이었다(g1.3.936). 금은 비스듬히 갈라진 곧은 면이고, 서리는 가는 알갱이로 번진다.
float split(vec3 p, vec3 dir, float bend) {
	float d = abs(fract(dot(p, dir) + bend) * 2.0 - 1.0);
	return smoothstep(0.93, 0.995, d);
}

void fragment() {
	vec3 w = pow(abs(way) + 0.001, vec3(3.0));
	w /= w.x + w.y + w.z;
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 below = at - look * 0.05 - way * 0.04;                        // 눈을 따라 조금 밀려 두께가 느껴진다
	float cloud = clamp((around(below * 1.5, w).g - 0.25) / 0.48, 0.0, 1.0);
	float fine = clamp((around(at * vec3(17.0, 2.6, 17.0), w).g - 0.25) / 0.48, 0.0, 1.0);
	float mid = clamp((around(at * 4.2 + 0.3, w).g - 0.25) / 0.48, 0.0, 1.0);
	float crack = split(below, vec3(4.3, 3.1, 1.9), cloud * 0.9) * smoothstep(0.35, 0.70, cloud) + split(below, vec3(-3.1, 5.2, 2.3), mid * 0.5) * smoothstep(0.55, 0.85, mid) * 0.7;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float up = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0);
	float bite = COLOR.g * 0.42 + up * 0.55 + (fine - 0.5) * 0.42 + (cloud - 0.5) * 0.40;
	float rime = smoothstep(0.30, 1.25, bite);
	vec3 inside = mix(vec3(0.007, 0.014, 0.018), vec3(0.036, 0.062, 0.072), cloud * cloud);
	vec3 col = mix(inside, vec3(0.23, 0.265, 0.28), rime);
	col = mix(col, vec3(0.42, 0.49, 0.52), clamp(crack * 0.55 + rim * 0.30, 0.0, 1.0));
	ALBEDO = col * mix(0.70, 1.0, COLOR.b);
	ROUGHNESS = mix(0.12 + 0.18 * fine, 0.78, rime);
	SPECULAR = 0.5;
	EMISSION = vec3(0.34, 0.56, 0.64) * (rim * 0.25 + crack * 0.30 + cloud * cloud * 0.12) * glow * 3.0 * (1.0 - rime);
}
