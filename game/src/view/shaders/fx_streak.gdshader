// 불티 줄(g1.3.130): 빠르게 튀는 불티를 점이 아니라 속도 방향으로 늘어난 가는 줄로(참고작 타격 불꽃).
// 메시 = 속도 축(+Y)을 공유하는 십자 두 장(VfxKit) — 위에서 보는 카메라에서도 늘 한 장은 보인다.
// UV.x = 가로(0~1), UV.y = 길이(0 꼬리 → 1 머리). 색은 입자 색(COLOR — 1을 넘는 HDR 값 그대로).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float energy = 3.0;

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float y = UV.y;
	float body = smoothstep(0.0, 0.7, y) * smoothstep(1.0, 0.85, y);
	float m = exp(-pow(abs(x / 0.35), 2.0)) * body;
	vec3 hot = mix(COLOR.rgb, vec3(1.0, 0.96, 0.88), smoothstep(0.6, 0.95, y) * 0.7);
	ALBEDO = hot * m * COLOR.a * energy;
}
