// 칼 궤적 — 빛 겹(g1.3.59 이펙트 기준서 v1 §2-2 L2 「칼 궤적 4겹」 중 심·몸). 연기 꼬리는 trail_smoke.gdshader, 불티는 SkillFx 입자.
// 띠: 칼밑~칼끝이 지난 자리를 이은 메시(ImmediateMesh). UV.x = 나이(0 지금 → 1 띠 끝), UV.y = 칼밑 0 → 칼끝 1,
// COLOR.a = 그 순간 칼끝 속도에서 나온 세기(느리게 움직이면 안 보임).
// 옛 판(g1.3.53): 한 가지 색 띠 + 고른 결 줄 → "코딩으로 그림 만들어 붙인 것 같다"(성훈 님 12-16 18:00).
//   심 = 칼끝 쪽 가는 백열 선, 지금 칼이 있는 앞 끝이 가장 밝고 금방 식음(라이엇 VFX 규칙: 앞 끝이 가장 밝아야 빨라 보임)
//   몸 = 잿불 주황 면, 흐르는 잡음으로 가장자리가 찢기고 나이가 들수록 잡음 문턱이 올라가 가닥으로 부서지며 사라짐
// 빛나는 부분은 띠 수명의 앞 glow_frac만 — 뒤는 연기 겹이 이어받는다.
// g1.3.59 둘째 판: 첫 판도 Forward+ 캡처에서 '꽉 찬 주황 띠 + 칼끝 쪽 흰 테두리'(만화 같은 띠)로 보였다 →
//   몸을 면이 아니라 칼 지난 방향으로 늘어난 잡음 결(섬유)로, 흰 심은 칼 바로 뒤 짧게만, 띠 앞 끝(지금 칼)이 가장 밝게.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core : source_color = vec4(1.0, 0.95, 0.84, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.5, 0.16, 1.0);
uniform float power = 1.0;
uniform float glow_frac = 0.45;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

#include "res://src/view/shaders/add_space.gdshaderinc"

void fragment() {
	float age = clamp(UV.x, 0.0, 1.0);
	float v = clamp(UV.y, 0.0, 1.0);
	float ga = clamp(age / glow_frac, 0.0, 1.0);
	// 잡음 G = 가로로 늘어난 결 → UV.x(칼 지난 방향)를 따라 길게 쓸린 가닥 두 겹
	float fib = texture(noise_tex, vec2(UV.x * 0.9 - TIME * 0.5, v * 2.2)).g;
	float fib2 = texture(noise_tex, vec2(UV.x * 1.8 + 0.37, v * 4.0 + 0.21)).g;
	float br = texture(noise_tex, vec2(UV.x * 1.4 - TIME * 0.7, v * 0.9)).r;
	float tipv = 0.985 - (br - 0.5) * 0.16 * ga;
	float strands = smoothstep(0.42, 0.8, fib) * 0.8 + smoothstep(0.55, 0.9, fib2) * 0.55;
	float rad = pow(v, 1.6) * smoothstep(tipv + 0.012, tipv - 0.06, v) * smoothstep(0.04, 0.3, v);
	float thr = ga * 0.88 + 0.02;
	float erode = smoothstep(thr, thr + 0.22, br * 0.55 + fib * 0.45 + (1.0 - ga) * 0.2);
	float body = rad * (0.05 + strands) * erode * pow(1.0 - ga, 1.4);
	// 흰 심: 칼끝 쪽 가는 선, 칼 바로 뒤(띠 수명의 앞 1/3 빛 구간)만
	float core_line = smoothstep(tipv - 0.07, tipv - 0.02, v) * smoothstep(tipv + 0.012, tipv - 0.008, v);
	core_line *= pow(1.0 - clamp(age / (glow_frac * 0.35), 0.0, 1.0), 3.0) * (0.6 + 0.4 * fib);
	// 앞 끝: 지금 칼이 있는 자리
	float front = exp(-age * age / 0.0009) * smoothstep(0.2, 0.9, v);
	vec3 hot = mix(edge.rgb, core.rgb, 0.75);
	vec3 col = edge.rgb * body * 0.7 + hot * (core_line * 1.2 + front * 0.45);
	ALBEDO = fx_space(col * COLOR.a * power);
}
