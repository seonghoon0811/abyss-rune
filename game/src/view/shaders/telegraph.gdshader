// 적 공격 예고(네임드·보스만 — 게임 규칙): 땅에 붙은 부채꼴. 가득 차는 순간이 타격.
// g1.3.60 v2 — 아트 규칙 5장 위계 2「적 공격 = 심연 적색 #d8344c + 흰 테두리 + 빗금」, 이펙트 기준서 §2-4
// 「흑백으로 바꿔도 적 예고가 내 이펙트보다 먼저 보일 것」:
// · 더하기 → 덮어 그리기(blend_mix): 어두운 땅·밝은 내 이펙트 어디서나 같은 세기로 읽힘(더하기는 밝은 곳에서 사라짐)
// · 가장자리 = 흰 선(5cm) + 안쪽 붉은 띠. 굵기를 미터로 맞춤(UV 비율이면 부채꼴 크기마다 굵기가 달라짐)
// · 아직 안 찬 곳 = 땅에 고정된 빗금이 천천히 흐름, 찬 곳 = 짙은 붉은 면, 차오르는 앞 = 밝은 띠
// · combat_fx가 render_priority를 높여 내 이펙트(반투명) 뒤에 그림 → 늘 위
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float fill = 0.0;
uniform float fade = 1.0;
uniform float reach = 3.0;        // 부채꼴 반지름(m)
uniform float arc_deg = 100.0;    // 부채꼴 각도(°), 360이면 옆 가장자리 없음
uniform float inner = 0.0;        // 고리 안쪽 반지름(m, g1.3.110 충격파 고리) — 0이면 꽉 찬 원·부채꼴
uniform float rect_w = 0.0;       // 0보다 크면 곧은 띠(돌진 예고): 길이 reach, 폭 rect_w
uniform vec4 color : source_color = vec4(0.847, 0.204, 0.298, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.94, 0.9, 1.0);
uniform float edge_w = 1.0;       // 흰 테 굵기 배율(설정 「적 공격 테두리 강조」 = 2.2, g1.3.131)

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float v = UV.y;     // 0 = 몸 쪽, 1 = 끝
	float u = UV.x;     // 0~1 각도
	float r = mix(inner, reach, v);
	float arc = radians(arc_deg);
	float d_side = arc_deg >= 359.0 ? 99.0 : min(u, 1.0 - u) * arc * r;
	if (rect_w > 0.0) {
		d_side = min(u, 1.0 - u) * rect_w;
	}
	float d = min(d_side, min(reach - r, inner > 0.0 ? r - inner : 99.0));   // 가장자리까지 거리(m)
	float white = smoothstep(0.075 * edge_w, 0.035 * edge_w, d);
	float band = smoothstep(0.34, 0.08, d);
	// 땅에 고정된 빗금: z가 같은 줄(세계 x축 방향) = 카메라 45°에서 화면 대각선 — 천천히 흐름
	float s = fract(wpos.z * 2.0 - TIME * 0.55);
	float hatch = smoothstep(0.0, 0.06, s) * smoothstep(0.36, 0.3, s);
	float fr = mix(inner, reach, fill);
	float filled = 1.0 - smoothstep(fr - 0.06, fr + 0.02, r);
	float front = smoothstep(0.32, 0.0, abs(r - fr)) * step(fill, 0.995) * step(0.02, fill);
	float hit = smoothstep(0.92, 1.0, fill);              // 타격 직전 한 번 더 진해짐
	float a = 0.10
		+ hatch * 0.30 * (1.0 - filled)
		+ filled * (0.30 + 0.12 * hit)
		+ front * 0.38
		+ band * 0.30
		+ white * 0.70;
	vec3 col = mix(color.rgb * (0.75 + 0.35 * filled + 0.4 * front), edge_color.rgb, white);
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 0.92) * fade;
}
