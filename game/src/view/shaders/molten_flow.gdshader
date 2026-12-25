// 쇳물 길의 바닥(g1.3.744): 식어 가는 쇳물. 검은 살얼음 같은 껍질이 천천히 밀려가고 그 사이 골에서만 달아오른 속이 비친다.
// 전에는 밝기가 고른 노란 판이라 돌 사이로 금종이를 깐 것처럼 보였다. 자리는 세계 좌표라 토막끼리 이어진다.
shader_type spatial;
render_mode cull_back;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float energy = 1.0;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	vec2 drift = vec2(TIME * 0.006, -TIME * 0.005);
	float bend = texture(noise_tex, p * 0.11).r - 0.5;
	float big = texture(noise_tex, p * 0.17 + drift + bend * 0.22).r;
	float fine = texture(noise_tex, p * 0.83 + drift * 1.6).g;
	float f = big * 0.7 + fine * 0.3;
	float gap = 1.0 - smoothstep(0.015, 0.075 + 0.05 * fine, abs(f - 0.5));       // 껍질 사이의 골
	float slow = texture(noise_tex, p * 0.05 + vec2(TIME * 0.01, 0.0)).b;
	float heat = gap * smoothstep(0.25, 0.7, slow + 0.12);                         // 길을 따라 식은 데와 산 데가 있다
	ALBEDO = mix(vec3(0.045, 0.036, 0.032) * (0.6 + 0.9 * fine), vec3(0.05, 0.015, 0.005), gap);
	ROUGHNESS = mix(0.82, 0.55, gap);
	SPECULAR = 0.35;
	vec3 hot = mix(vec3(0.55, 0.07, 0.008), vec3(1.0, 0.36, 0.05), smoothstep(0.15, 0.6, heat));
	hot = mix(hot, vec3(1.0, 0.72, 0.32), smoothstep(0.65, 1.0, heat));
	EMISSION = hot * (0.06 * (1.0 - gap) + heat * 1.7) * energy;
}
