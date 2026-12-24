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

// (12-24) 칼끝을 따라 그은 가는 흰 줄, 나란한 줄무늬가 「선으로 그린 휙」·분홍 띠로 보였다 → 결을 땅에 붙은 잡음으로 휘어 놓고,
//   칼 바로 뒤만 뜨겁고 안쪽·오래된 쪽부터 뜯겨 나가 불 가닥 몇 줄만 남는다(BoomFx.arc와 같은 결).
void fragment() {
	float age = clamp(UV.x, 0.0, 1.0);
	float v = clamp(UV.y, 0.0, 1.0);
	float ga = clamp(age / glow_frac, 0.0, 1.0);
	float bend = textureLod(noise3, v_at * 0.4, 0.0).r - 0.5;
	float bend2 = textureLod(noise3, v_at * 1.1 + 0.3, 0.0).g - 0.5;
	vec3 q = vec3(age * 0.45, v * 0.9 + bend * 0.16 + bend2 * 0.06, 0.3 + TIME * 0.05);
	float n1 = textureLod(noise3, q, 0.0).r;
	float n2 = textureLod(noise3, q * vec3(2.2, 2.7, 1.0) + 0.3, 0.0).r;
	float n3 = textureLod(noise3, q * vec3(4.0, 6.3, 1.0) + 0.6, 0.0).g;
	float n = n1 * 0.42 + n2 * 0.34 + n3 * 0.24;
	float n4 = textureLod(noise3, q * vec3(7.0, 17.0, 1.0) + 0.1, 0.0).r;
	float strand = smoothstep(0.42, 0.78, n3 * 0.55 + n4 * 0.45);   // 잡음의 가운데값을 따라 그으면 등고선·대리석 무늬가 된다 → 짙은 자리만 밝게
	float eat = 0.3 + 0.32 * pow(1.0 - v, 1.3) + 0.42 * pow(ga, 0.7) + 0.3 * smoothstep(0.88 + bend * 0.2, 1.0, v);
	float left = smoothstep(eat - 0.02, eat + 0.1, n + 0.08);
	float hot = exp(-ga * 5.0);
	float t = left * (0.1 + 0.55 * strand + 0.45 * hot * v);
	vec3 deep = edge.rgb * edge.rgb;
	vec3 col = deep * t * 1.3 + edge.rgb * smoothstep(0.25, 0.7, t) * t + core.rgb * smoothstep(0.55, 1.0, t) * 1.2;
	ALBEDO = fx_space(col * (1.0 - ga) * COLOR.a * power * smoothstep(0.0, 0.03, age));
}
