// 불티 줄(g1.3.130): 빠르게 튀는 불티를 점이 아니라 속도 방향으로 늘어난 가는 줄로(참고작 타격 불꽃).
// 메시 = 속도 축(+Y)을 공유하는 십자 두 장(VfxKit) — 위에서 보는 카메라에서도 늘 한 장은 보인다.
// UV.x = 가로(0~1), UV.y = 길이(0 꼬리 → 1 머리). 색은 입자 색(COLOR — 1을 넘는 HDR 값 그대로).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float energy = 2.4;

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float y = UV.y;
	float wide = mix(0.12, 0.7, y * y) * sqrt(clamp((1.0 - y) * 5.0, 0.0, 1.0));   // 꼬리는 가늘고 머리는 둥근 물방울
	float m = smoothstep(wide, wide * 0.3, x) * smoothstep(0.0, 0.6, y);
	vec3 hot = COLOR.rgb * mix(vec3(1.0, 0.45, 0.3), vec3(1.0), y);   // 꼬리로 갈수록 식는다
	hot = mix(hot, vec3(1.0, 0.92, 0.78), smoothstep(0.7, 0.95, y) * 0.3);
	ALBEDO = hot * m * COLOR.a * energy;
}
