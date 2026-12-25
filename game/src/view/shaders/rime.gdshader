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

void fragment() {
	vec3 w = pow(abs(way) + 0.001, vec3(3.0));
	w /= w.x + w.y + w.z;
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec4 a = around(at * 1.7, w);
	vec4 deep = around(at * 1.1 - look * 0.055, w);                    // 눈을 따라 조금 밀려 두께가 느껴진다
	float crack = 1.0 - smoothstep(0.0, 0.035, abs(deep.r - 0.5));
	float vein = 1.0 - smoothstep(0.0, 0.020, abs(around(at * 3.1 + 0.3, w).g - 0.5));
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float up = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0);
	float milk = clamp(dot(COLOR.rgb, vec3(0.40)) + (a.g - 0.5) * 1.2 + up * up * 0.26 - 0.06, 0.0, 1.0);
	vec3 inside = mix(vec3(0.018, 0.050, 0.072), vec3(0.075, 0.175, 0.220), deep.g);
	vec3 col = mix(inside, vec3(0.40, 0.48, 0.53), smoothstep(0.38, 0.88, milk));
	col = mix(col, vec3(0.52, 0.62, 0.67), crack * 0.40 + vein * 0.15);
	ALBEDO = col * mix(0.75, 1.0, COLOR.b);
	ROUGHNESS = mix(0.13, 0.62, smoothstep(0.35, 0.85, milk));
	SPECULAR = 0.55;
	EMISSION = vec3(0.30, 0.62, 0.74) * (pow(1.0 - face, 2.5) * 0.35 + crack * 0.5 + 0.15) * glow * 6.0;
}
