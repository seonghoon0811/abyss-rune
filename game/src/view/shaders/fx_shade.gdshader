// 쌍도끼의 그림자: 방금 그 자리에 있던 내 몸이 어스름으로 굳었다가 재처럼 풀려 날아간다. 테두리 빛을 두르지 않는다 —
// 몸은 어둡고, 풀려 나가는 자리만 황혼빛으로 탄다.
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque, shadows_disabled;

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float gone : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
varying vec3 v_w;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = textureLod(noise3, v_w * 0.55 + seed, 0.0).r * 0.65 + textureLod(noise3, v_w * 1.9 + seed, 0.0).g * 0.35;
	float left = n + 0.12 - gone * 1.0;
	if (left < 0.0) {
		discard;
	}
	ALBEDO = vec3(0.012, 0.009, 0.018);
	ROUGHNESS = 0.9;
	float edge = smoothstep(0.09, 0.0, left) * step(0.01, gone);
	float coal = smoothstep(0.56, 0.78, textureLod(noise3, v_w * 1.3 + seed + 0.4, 0.0).g) * (1.0 - gone);   // 몸속에 남은 숯불(실핏줄 무늬는 형광 선으로 보였다)
	EMISSION = mix(vec3(0.3, 0.06, 0.12), vec3(2.6, 0.8, 0.3), edge) * edge * 1.5 + vec3(0.18, 0.05, 0.015) * coal;
}
