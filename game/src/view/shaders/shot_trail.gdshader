// 적이 쏜 것의 꼬리(g1.3.862): 앞(+X)으로 나는 판 한 장이 늘 카메라를 본다. rough 0 = 화살이 가른 바람 줄, 1 = 흩어지는 연기.
// UV.x = 0 꼬리 → 1 머리. 더하는 빛이 아니라 섞는 빛이라 땅이 밝아도 형광 막대로 뜨지 않는다.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.8, 0.4, 0.3, 0.5);
uniform float rough = 0.0;
uniform float seed = 0.0;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

void vertex() {
	vec3 org = MODEL_MATRIX[3].xyz;
	vec3 along = normalize(MODEL_MATRIX[0].xyz);
	vec3 side = normalize(cross(along, INV_VIEW_MATRIX[3].xyz - org));
	vec3 at = org + along * VERTEX.x + side * VERTEX.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float a = UV.x;
	float v = abs(UV.y * 2.0 - 1.0);
	float n = texture(noise_tex, vec2(a * 0.7 - TIME * 1.1 + seed, UV.y * 0.6 + seed * 3.1)).r;
	float wide = mix(mix(0.12, 0.9, a), mix(1.0, 0.45, a), rough);
	wide *= sqrt(max(1.0 - pow(max((a - 0.88) / 0.12, 0.0), 2.0), 0.0004));   // 머리는 둥글게
	float body = 1.0 - smoothstep(wide * 0.25, wide, v + (n - 0.5) * 1.1 * rough);
	float torn = mix(1.0, smoothstep(0.52 - a * 0.42, 0.72 - a * 0.36, n), rough);
	ALBEDO = tint.rgb * mix(0.55, 1.0, a);
	ALPHA = tint.a * body * torn * a * mix(a, 1.0, rough) * (1.0 - smoothstep(0.94, 1.0, a) * rough);
}
