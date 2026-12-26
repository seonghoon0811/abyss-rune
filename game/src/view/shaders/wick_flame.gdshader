// 몸에 진 초와 등잔의 불꽃(g1.3.955): 한 점마다 화면을 보고 선 불길 한 자락. 각진 뿔을 고르게 칠하면 위에서 노란 네모 조각으로 보였다.
// VERTEX = 불꽃 밑동(넷이 같다) · UV = 네 귀 · UV2.x = 키(m) · UV2.y = 저마다의 씨
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

uniform float power : hint_range(0.0, 1.0) = 1.0;     // 1 = 다 탄다 · 0 = 꺼졌다

varying float own;

void vertex() {
	own = UV2.y;
	float tall = UV2.x * length(MODEL_MATRIX[1].xyz) * mix(0.35, 1.0, power);
	vec3 foot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 side = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) + INV_VIEW_MATRIX[1].xyz * 0.8);
	vec3 at = foot + side * (UV.x - 0.5) * tall * 0.95 + up * (0.92 - UV.y) * tall * 1.5;
	VERTEX = (VIEW_MATRIX * vec4(at + normalize(INV_VIEW_MATRIX[2].xyz) * 0.05, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float h = 1.0 - UV.y;
	float sway = (texture(noise_tex, vec2(own * 7.3, h * 0.35 - TIME * 0.55)).r - 0.5) * 0.9 * h;
	float x = (UV.x - 0.5) * 2.0 + sway;
	float wide = 0.62 * pow(max(1.0 - h, 0.0), 0.75) * smoothstep(-0.02, 0.22, h);
	wide = max(wide, 0.002);                                     // 너비가 0이면 끝줄이 통째로 칠해져 불꽃 위에 가는 가로금이 떴다
	float body = smoothstep(wide, wide * 0.25, abs(x)) * smoothstep(0.02, 0.10, h) * smoothstep(1.0, 0.95, h);
	float core = smoothstep(wide * 0.55, 0.0, abs(x)) * smoothstep(0.75, 0.15, h);
	float beat = 0.85 + 0.25 * texture(noise_tex, vec2(own * 3.1, TIME * 0.9)).g;
	ALBEDO = mix(vec3(1.25, 0.34, 0.05), vec3(2.2, 1.45, 0.62), core) * beat;
	ALPHA = clamp(body * (0.55 + 0.45 * core), 0.0, 1.0) * smoothstep(0.0, 0.25, power);
}
