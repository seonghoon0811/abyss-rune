// 빛으로 벼린 판(검과 방패 · 거신의 도끼): 네온 테를 두른 유리판이 아니라, 두께와 모서리가 있는 검은 쇠돌 판에 깊은 홈이 패이고 그 바닥에서만 볕이 탄다.
// COLOR.r = 홈 바닥, COLOR.g = 모서리(닳아 밝은 쇠). 나타날 때는 불티처럼 뭉쳐 들고, 사라질 때는 잡음대로 타 들어가며 부서진다.
shader_type spatial;
render_mode cull_disabled;

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform float show : hint_range(0.0, 1.0) = 1.0;
uniform float heat = 1.0;
uniform float whole = 0.0;      // 1이면 판 전체가 달아오른 빛(찌르는 칼)
uniform float seed = 0.0;
uniform vec3 tint = vec3(1.0, 0.56, 0.18);
uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 v_p;
varying vec3 v_n;

void vertex() {
	v_p = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
	v_p = vec3(length(MODEL_MATRIX[0].xyz) * VERTEX.x, length(MODEL_MATRIX[1].xyz) * VERTEX.y, length(MODEL_MATRIX[2].xyz) * VERTEX.z);   // m, 물건에 붙은 자리
	v_n = NORMAL;
}

void fragment() {
	vec3 q = v_p * 0.33 + seed;
	float a = textureLod(noise3, q, 0.0).r;
	float b = textureLod(noise3, q * 2.6 + 0.3, 0.0).g;
	float d = textureLod(noise3, q * 7.0 + 0.6, 0.0).r;
	float n = a * 0.5 + b * 0.32 + d * 0.18;
	float cut = mix(0.78, 0.18, show);
	if (n < cut && show < 0.995) {
		discard;
	}
	float burn = (1.0 - smoothstep(0.0, 0.07, n - cut)) * step(show, 0.995);
	vec3 w = abs(v_n);
	vec3 r = (texture(rock, v_p.zy * 0.7).rgb * w.x + texture(rock, v_p.xz * 0.7).rgb * w.y + texture(rock, v_p.xy * 0.7).rgb * w.z) / (w.x + w.y + w.z);
	float groove = smoothstep(0.35, 0.8, COLOR.r);
	float edge = COLOR.g;
	float flow = textureLod(noise3, v_p * vec3(0.8, 0.5, 0.8) + vec3(0.0, -clock * 0.7, seed), 0.0).r;
	float fine = textureLod(noise3, v_p * 2.2 + vec3(seed, -clock * 1.4, 0.0), 0.0).g;
	float t = groove * (0.25 + 1.1 * smoothstep(0.3, 0.75, flow * 0.6 + fine * 0.4)) * heat;
	t = max(t, whole * heat * (0.35 + 0.9 * smoothstep(0.3, 0.7, flow * 0.5 + fine * 0.5)));
	t = max(t, burn * 1.1);
	vec3 deep = tint * tint * vec3(0.9, 0.42, 0.3);
	vec3 glow = deep * smoothstep(0.0, 0.35, t) * 1.2 + tint * smoothstep(0.3, 0.8, t) * 1.7 + vec3(1.0, 0.86, 0.6) * smoothstep(0.85, 1.4, t) * 2.2;
	ALBEDO = mix(r * vec3(0.42, 0.36, 0.31), vec3(0.42, 0.34, 0.26), edge * (0.35 + 0.6 * d)) * (1.0 - 0.7 * groove);
	METALLIC = 0.35 + 0.4 * edge;
	ROUGHNESS = mix(0.62, 0.36, edge) + 0.2 * (d - 0.5);
	EMISSION = glow;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
