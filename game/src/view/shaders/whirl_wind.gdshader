// Q 회오리 — 칼을 따라 도는 검압 결(g1.3.58, 이펙트 기준서 v1 §3-3 「도는 칼」 둘째 겹; 첫째 겹은 진짜 칼 궤적 띠).
// 몸 둘레 납작한 원판(UV 가운데 0.5,0.5 · UV.x = +X, UV.y = +Z). head_ang = 지금 칼끝의 세계 각도 atan2(z, x).
// 옛 판(g1.3.53): 늘 둥글게 꽉 찬 고리에 도는 결 → Forward+에서 '납작한 주황 원판'(성훈 님 지적: 그림 붙인 것 같다).
// 새 판: 칼끝 바로 뒤만 밝고 tail_ang만큼 뒤로 옅어지는 부채꼴 — 디아블로4 휠윈드처럼 몸을 따라 돈다(정지 원판 X).
//   결 = 잡음 G(가로로 늘어난 결)를 '칼 뒤로 몇 도' 좌표로 읽어 호를 따라 쓸린 가닥, 나이 들수록 잡음 문턱이 올라가 부서짐.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float fade = 1.0;
uniform float head_ang = 0.0;
uniform float dirn = 1.0;          // +1 = 각도가 커지는 쪽으로 돈다
uniform float tail_ang = 2.6;      // 뒤로 남는 각(라디안)
uniform float blade_r = 0.58;      // 칼끝이 도는 반지름(원판 반지름 1 기준)
uniform vec4 core : source_color = vec4(1.0, 0.92, 0.78, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.5, 0.18, 1.0);
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

#include "res://src/view/shaders/add_space.gdshaderinc"

void fragment() {
	vec2 c = UV - vec2(0.5);
	float r = length(c) * 2.0;
	if (r > 1.0) {
		discard;
	}
	float ang = atan(c.y, c.x);
	// 앞 끝을 칼보다 0.1라디안 앞에 두고 부드럽게 켠다 — 칼 자리에서 칼로 자른 듯한 곧은 경계가 보였다(g1.3.58 캡처)
	float behind = mod((head_ang + 0.1 * dirn - ang) * dirn, 6.2831853);
	float lead = smoothstep(0.0, 0.16, behind);
	behind = max(behind - 0.1, 0.0);
	float k = clamp(1.0 - behind / tail_ang, 0.0, 1.0);
	if (k <= 0.0) {
		discard;
	}
	float ga = 1.0 - k;
	float s = behind / 6.2831853;
	float fib = texture(noise_tex, vec2(s * 1.3 - TIME * 0.25, r * 2.4)).g;
	float fib2 = texture(noise_tex, vec2(s * 2.6 + 0.37, r * 4.4 + 0.21)).g;
	float br = texture(noise_tex, vec2(s * 3.1 + 0.12, r * 0.9 - TIME * 0.35)).r;
	// 칼 자리(blade_r 근처)가 가장 진하고, 바깥으로 검압이 옅게 판정 끝까지
	float rad = smoothstep(0.18, blade_r, r) * smoothstep(1.0, 0.82, r) * (0.45 + 0.55 * exp(-pow(abs((r - blade_r) / 0.22), 2.0)));
	float strands = smoothstep(0.42, 0.8, fib) * 0.8 + smoothstep(0.55, 0.9, fib2) * 0.55;
	float thr = ga * 0.85;
	float erode = smoothstep(thr, thr + 0.25, br * 0.55 + fib * 0.45 + k * 0.2);
	float b = rad * (0.12 + strands) * erode * pow(abs(k), 1.8);
	float front = exp(-behind * behind / 0.045) * exp(-pow(abs((r - blade_r) / 0.16), 2.0));
	vec3 hot = mix(edge.rgb, core.rgb, 0.7);
	ALBEDO = fx_space((edge.rgb * b * 0.42 + hot * front * 0.5) * lead * fade);
}
