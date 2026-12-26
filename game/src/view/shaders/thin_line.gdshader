shader_type spatial;
// 가는 줄(시위·걸린 화살대) — g1.3.217(성훈 님 12-22 「이건 뭐냐 대체」: 등 뒤 긴 흰 점선).
// 4mm 원기둥 시위는 쿼터뷰 1080p에서 화소 반 개 굵기라 화소 사이로 끊겨 흰 점선이 되었다(하 단계는 3D 해상도 0.73배라 더 심함).
// → 카메라를 보는 띠로 그리고, 화면에서 min_px 화소보다 가늘어지지 않게 늘린다(멀어져도 이어진 한 줄). 가장자리는 부드럽게 흐려
// 계단이 덜 보인다. 메시 = 네 점 띠: x = ±1(옆), y = -0.5..0.5(길이 — 노드 basis.y가 실제 길이·방향).
// skip_vertex_transform: VERTEX를 보기 공간에서 직접 준다(POSITION 덮어쓰기는 가벼운 그리기(Compatibility)에서 먹지 않아
// 띠가 2m 판으로 보였다).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix, skip_vertex_transform;

uniform vec4 color : source_color = vec4(0.9, 0.62, 0.32, 1.0);
uniform float energy = 1.0;      // 1보다 크면 빛 번짐(glow) 문턱을 넘음
uniform float radius = 0.005;    // 실제 반굵기(m) — 가까이선 이 굵기
uniform float min_px = 1.7;      // 화면에서 최소 굵기(화소)
uniform float edge = 0.45;       // 띠 가운데부터 이 비율까지는 진하게, 바깥은 흐려짐

varying float v_side;

void vertex() {
	vec3 vc = (MODELVIEW_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0)).xyz;
	vec3 dir = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 side = cross(dir, -vc);
	float sl = length(side);
	side = sl > 1e-6 ? side / sl : vec3(1.0, 0.0, 0.0);
	vec4 cp = PROJECTION_MATRIX * vec4(vc, 1.0);
	float px = 2.0 * cp.w / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);   // 이 깊이에서 화소 하나의 크기(m) — 원근·평행 둘 다
	float hw = max(radius, 0.5 * min_px * px) / edge;
	v_side = VERTEX.x;
	VERTEX = vc + side * v_side * hw;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float a = 1.0 - smoothstep(edge, 1.0, abs(v_side));
	ALBEDO = color.rgb * energy;
	ALPHA = a * color.a;
}
