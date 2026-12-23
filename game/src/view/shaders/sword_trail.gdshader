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

// (12-24) 칼끝을 따라 그은 가는 흰 줄과 드문 가닥이 「선으로 그린 휙」으로 보였다 → 줄을 없애고, 칼끝 쪽이 진하고 안으로 옅어지는
//   넓은 불 면 하나를 칼이 지난 쪽으로 빗질한 결로 찢는다. 나이 들수록 결 사이가 벌어지다 흩어진다.
void fragment() {
	float age = clamp(UV.x, 0.0, 1.0);
	float v = clamp(UV.y, 0.0, 1.0);
	float ga = clamp(age / glow_frac, 0.0, 1.0);
	float n1 = texture(noise_tex, vec2(UV.x * 0.5 - TIME * 0.4, v * 1.9)).g;
	float n2 = texture(noise_tex, vec2(UV.x * 0.9 + 0.37, v * 6.0 + 0.21)).g;
	float n3 = texture(noise_tex, vec2(UV.x * 1.6 + 0.71, v * 15.0 + 0.5)).g;
	float rip = texture(noise_tex, vec2(UV.x * 1.2 - TIME * 0.6, v * 0.7 + 0.3)).r;
	float n = n1 * 0.4 + n2 * 0.35 + n3 * 0.25;
	float out_edge = smoothstep(1.0, 0.86 - 0.1 * rip, v);              // 바깥 끝: 종이 오린 듯한 테 없이 풀린다
	float sheet = smoothstep(0.12, 0.92, v) * v * v * out_edge;
	float brush = 0.22 + 0.78 * smoothstep(0.34, 0.66, n);
	float torn = smoothstep(ga * 0.62 + 0.02, ga * 0.62 + 0.24, n * 0.7 + rip * 0.3 + 0.16 * v);
	float lead = smoothstep(0.0, 0.05 + 0.2 * (1.0 - v), age);          // 칼 바로 뒤: 칼끝 쪽부터 드러남
	float b = sheet * brush * torn * lead * pow(1.0 - ga, 1.3);
	vec3 hot = mix(edge.rgb, core.rgb, 0.6);
	vec3 col = mix(edge.rgb * edge.rgb, hot, clamp(b * 1.5, 0.0, 1.0)) * b * 2.6;
	ALBEDO = fx_space(col * COLOR.a * power);
}
