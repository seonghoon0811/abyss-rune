// 칼 궤적 — 빛 겹(g1.3.58 이펙트 기준서 v1 §2-2 L2 「칼 궤적 4겹」 중 심·몸). 연기 꼬리는 trail_smoke.gdshader, 불티는 SkillFx 입자.
// 띠: 칼밑~칼끝이 지난 자리를 이은 메시(ImmediateMesh). UV.x = 나이(0 지금 → 1 띠 끝), UV.y = 칼밑 0 → 칼끝 1,
// COLOR.a = 그 순간 칼끝 속도에서 나온 세기(느리게 움직이면 안 보임).
// 옛 판(g1.3.53): 한 가지 색 띠 + 고른 결 줄 → "코딩으로 그림 만들어 붙인 것 같다"(성훈 님 12-16 18:00).
//   심 = 칼끝 쪽 가는 백열 선, 지금 칼이 있는 앞 끝이 가장 밝고 금방 식음(라이엇 VFX 규칙: 앞 끝이 가장 밝아야 빨라 보임)
//   몸 = 잿불 주황 면, 흐르는 잡음으로 가장자리가 찢기고 나이가 들수록 잡음 문턱이 올라가 가닥으로 부서지며 사라짐
// 빛나는 부분은 띠 수명의 앞 glow_frac만 — 뒤는 연기 겹이 이어받는다.
// g1.3.58 둘째 판: 첫 판도 Forward+ 캡처에서 '꽉 찬 주황 띠 + 칼끝 쪽 흰 테두리'(만화 같은 띠)로 보였다 →
//   몸을 면이 아니라 칼 지난 방향으로 늘어난 잡음 결(섬유)로, 흰 심은 칼 바로 뒤 짧게만, 띠 앞 끝(지금 칼)이 가장 밝게.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core : source_color = vec4(1.0, 0.95, 0.84, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.5, 0.16, 1.0);
uniform float power = 1.0;
uniform float glow_frac = 0.45;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform sampler3D noise3 : filter_linear, repeat_enable;
varying vec3 v_at;

void vertex() {
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// (12-24) 나란한 줄무늬는 「무늬 넣은 띠」로 보였다 → 결을 띠가 아니라 땅에 붙은 잡음에서만 얻고(가로세로 고르게), 칼이 지난 자리에
//   불길 덩이가 남아 뒤로 밀리며 뜯겨 꺼지게 한다. 띠의 네 가장자리는 어디도 곧게 드러나지 않는다.
void fragment() {
	float age = clamp(UV.x, 0.0, 1.0);
	float v = clamp(UV.y, 0.0, 1.0);
	float ga = clamp(age / glow_frac, 0.0, 1.0);
	vec3 p = v_at * 0.62 - vec3(0.0, TIME * 0.5, 0.0);
	vec3 warp = vec3(textureLod(noise3, p * 0.6, 0.0).r, textureLod(noise3, p * 0.6 + 0.37, 0.0).g, textureLod(noise3, p * 0.6 + 0.71, 0.0).r) - 0.5;
	vec3 q = p * vec3(1.35, 0.8, 1.35) + warp * 0.18;   // 크게 휘저으면 대리석 무늬가 된다
	float n = textureLod(noise3, q, 0.0).r * 0.5 + textureLod(noise3, q * 2.1 + 0.3, 0.0).g * 0.32 + textureLod(noise3, q * 4.7 + 0.6, 0.0).r * 0.18;
	// 칼끝 쪽이 가장 두껍고, 안쪽·오래된 쪽부터 먹힌다
	float body = smoothstep(0.0, 0.5, v) * smoothstep(1.0, 0.82, v + warp.x * 0.3) * smoothstep(0.0, 0.1, age + warp.y * 0.05);
	float d = n + 0.34 * body - 0.40 - 0.34 * pow(max(ga, 0.0), 0.75);
	float fire = smoothstep(0.0, 0.26, d);
	float t = fire * (0.3 + 0.95 * smoothstep(0.02, 0.4, d)) * (1.0 - 0.45 * ga);   // 두꺼운 속일수록 뜨겁다(잡음 띠마다 색이 갈리지 않게)
	vec3 deep = edge.rgb * vec3(0.75, 0.52, 0.35);   // 붉은빛은 적 예고의 색이라 주황에서 멈춘다
	vec3 col = mix(deep * t * 1.6, edge.rgb * 1.05 * t, smoothstep(0.1, 0.75, t));
	col = mix(col, core.rgb * 1.25, smoothstep(0.85, 1.25, t) * (1.0 - ga));
	ALBEDO = fx_space(col * smoothstep(0.0, 0.25, body) * pow(max(1.0 - ga, 0.0), 0.8) * COLOR.a * power);
}
