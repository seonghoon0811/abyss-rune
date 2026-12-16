// 칼 궤적 — 연기 꼬리 겹(g1.3.58 이펙트 기준서 v1 §2-2 L2). 빛 겹(sword_trail / slash)과 같은 띠·같은 UV를 한 번 더 그린다.
// 칼이 지나간 뒤 어두운 재·먼지 연기가 남았다가 잡음 따라 흩어진다(밝은 빛만 있으면 '빛나는 띠'로만 읽힘).
// mode 0 = 칼 띠(UV.x 나이 0→1), mode 1 = 부채꼴(UV.x 휘두른 순서, head가 지금 칼끝 — slash.gdshader와 같은 셈).
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 smoke : source_color = vec4(0.11, 0.1, 0.092, 1.0);
uniform float strength = 0.42;
uniform int mode = 0;
uniform float head = 0.0;
uniform float tail = 0.6;
uniform float fade = 1.0;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

void fragment() {
	float v = clamp(UV.y, 0.0, 1.0);
	float age;
	float w = 1.0;
	if (mode == 0) {
		age = clamp(UV.x, 0.0, 1.0);
		w = COLOR.a;
	} else {
		float behind = head - UV.x;
		if (behind < 0.0) {
			discard;
		}
		age = clamp(behind / (tail * 1.6), 0.0, 1.0);
	}
	vec3 n = texture(noise_tex, vec2(UV.x * 1.1 + TIME * 0.12, v * 0.8 - TIME * 0.05)).rgb;
	float m = smoothstep(0.2, 0.75, v) * smoothstep(1.0, 0.86, v);
	float born = smoothstep(0.04, 0.28, age);
	float thr = age * 0.75;
	float e = smoothstep(thr, thr + 0.3, n.r * 0.7 + n.b * 0.3);
	ALBEDO = smoke.rgb;
	ALPHA = clamp(m * born * e * (1.0 - age) * strength * w * fade, 0.0, 1.0);
}
