// 몸에서 뿜는 빛줄기(g1.3.373): 흰 심 + 색 가장자리 + 앞으로 흐르는 결. 카메라를 보는 판 한 장(BodyFx가 세운다).
// UV.x = 뿌리 0 → 끝 1, UV.y = 가로(가운데 0.5).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.66, 0.24, 1.0);
uniform float power = 1.0;
uniform float len = 8.0;
uniform float soft = 0.0;   // 1 = 등불이 비추는 빛(g1.3.831): 심이 없고, 멀어질수록 퍼지며 옅어지고, 빛 속에 먼지가 떠간다
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

void fragment() {
	float v = abs(UV.y - 0.5) * 2.0;
	float n = texture(noise_tex, vec2(UV.x * len * 0.11 - TIME * 3.4, UV.y * 0.5 + TIME * 0.21)).g;
	float n2 = texture(noise_tex, vec2(UV.x * len * 0.26 - TIME * 5.3, UV.y * 0.9)).g;
	float w = mix(0.55, 1.0, smoothstep(0.0, 0.16, UV.x)) * (0.86 + 0.3 * n2);
	// 심은 결을 따라 끊기고 굵기가 다르다. 고르게 흰 심은 형광등으로 보였다(g1.3.831)
	float core = exp(-pow(abs(v / (0.15 * w)), 2.0));
	float edge = exp(-pow(abs(v / (0.42 * w)), 2.0)) * (0.55 + 0.9 * n);
	float halo = pow(max(1.0 - v, 0.0), 2.0) * 0.28;
	ALBEDO = (vec3(1.0, 0.96, 0.86) * core * (0.5 + 2.4 * n * n2 * 2.0) + tint.rgb * (edge * 2.6 + halo)) * power * tint.a;
	if (soft > 0.5) {
		float open = mix(0.22, 1.0, UV.x);
		float slow = texture(noise_tex, vec2(UV.x * len * 0.07 - TIME * 0.10, UV.y * 0.35 + TIME * 0.05)).g;
		float shaft = pow(max(1.0 - v / open, 0.0), 1.3) / open * 0.42;
		float fall = smoothstep(0.0, 0.03, UV.x) * pow(1.0 - UV.x * 0.86, 1.4);
		ALBEDO = tint.rgb * shaft * fall * (0.35 + 1.25 * slow) * 1.5 * power;
	}
}
