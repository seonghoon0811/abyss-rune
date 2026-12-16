// 가림 처리(디아블로·POE 방식): 플레이어와 카메라 사이에 있는 면은 플레이어 둘레만 디더 무늬로 뚫어
// 건물·벽·나무 뒤에 들어가도 캐릭터가 보이게 한다. 투명 그리기(정렬 문제·비용)를 쓰지 않고 불투명 그대로 discard.
// 화면 좌표 대신 '카메라에서 본 각도'로 재서 그리기 방식(웹·PC)마다 다른 화면 좌표 방향을 따지지 않는다.
// player_pos = 전역 셰이더 값(WorldView가 매 프레임 넣음, 플레이어 가슴 높이 세계 좌표).
global uniform vec3 player_pos;
uniform float occ_radius = 1.9;     // 뚫는 반지름(m, 플레이어 거리에서)
uniform float occ_soft = 0.9;       // 가장자리 디더로 흐려지는 폭(m)
uniform float occ_strength = 0.82;  // 가운데에서 지우는 비율(1 = 완전히 뚫림, 0.82 = 옅게 남김)
uniform float occ_depth = 0.0;      // 플레이어보다 이만큼(m) 뒤까지도 지운다(들어간 집 지붕 = 큰 값 → 지붕 전체, g1.3.44)

float occ_bayer(vec2 p) {
	// 4×4 바이어 무늬(0~1): 화면 화소마다 다른 문턱값 → 점점이 지워져 반투명처럼 보인다
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

// vertex_view = 조각의 시야 좌표(fragment의 VERTEX), view = VIEW_MATRIX, frag = FRAGCOORD.xy
void occlude(vec3 vertex_view, mat4 view, vec2 frag) {
	vec3 pv = (view * vec4(player_pos, 1.0)).xyz;
	float dp = -pv.z;
	float df = -vertex_view.z;
	if (df > dp - 0.7 + occ_depth) {
		return;   // 플레이어보다 뒤(또는 거의 같은 깊이) → 가리지 않음
	}
	// 조각 방향과 플레이어 방향 사이 거리(플레이어 거리로 환산한 m)
	vec3 a = normalize(pv);
	vec3 b = normalize(vertex_view);
	float off = length(cross(a, b)) * dp;
	float fade = (1.0 - smoothstep(occ_radius - occ_soft, occ_radius, off)) * occ_strength;
	if (fade > occ_bayer(frag)) {
		discard;
	}
}
