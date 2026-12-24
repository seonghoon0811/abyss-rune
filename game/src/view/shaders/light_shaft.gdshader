// 하늘 틈 빛 기둥(g1.3.126, 지하 컨셉 기준서 v1 2장 빛 넷 ① · 시안 board_strata·g01): 지상이 꺼진 틈으로 내려오는 잿빛 하늘빛.
// 원뿔 메시(위 좁고 아래 넓음) 겉면에 덧그리기 — 가운데(시선과 면이 마주 보는 곳)가 짙고 테두리는 옅게,
// 위·아래 끝은 사라지고, 먼지 결이 천천히 내려온다. 볼륨 안개가 없는 웹(가벼운 그리기)에서도 빛 기둥이 보이게.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(0.62, 0.66, 0.72);
uniform float strength = 0.22;
uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;

varying float high;   // 땅에서 높이(m)

void vertex() {
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(abs(face), 1.6);
	float v = UV.y;                       // 0 = 위 · 1 = 아래
	float vert = smoothstep(0.0, 0.35, v) * (1.0 - smoothstep(0.9, 1.0, v));
	vec2 nuv = vec2(UV.x * 3.0, v * 1.4 - TIME * 0.025);
	float n = texture(noise_rg, nuv).r * 0.6 + texture(noise_rg, nuv * 2.7 + vec2(0.3, TIME * 0.01)).g * 0.4;
	float streak = mix(0.55, 1.25, n);
	// 시점(23m) 가까이 지나는 윗부분은 지운다: 긴 기둥이 화면 반을 잿빛 판으로 덮었다(12-23)
	float near = smoothstep(12.0, 20.0, -VERTEX.z) * (1.0 - smoothstep(4.0, 11.0, high));
	ALBEDO = tint * strength * rim * rim * vert * streak * near;
}
