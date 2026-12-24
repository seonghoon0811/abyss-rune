// 이펙트가 주인공을 덮지 않게(12-24, 모션 스레드 「불길이 주인공을 통째로 가린다」): 화면에서 주인공 몸 둘레만 이펙트를 옅게 한다.
// v = 조각의 눈 좌표(VERTEX), view = VIEW_MATRIX. player_pos = 전역 셰이더 값(WorldView가 매 프레임 넣음, 가슴 높이).
global uniform vec3 player_pos;

float hero_gap(vec3 v, mat4 view, float low) {
	vec3 h = (view * vec4(player_pos, 1.0)).xyz;
	vec2 p = (v.xy / -v.z - h.xy / -h.z) * -h.z;
	p.y *= p.y > 0.0 ? 0.85 : 0.72;
	return mix(low, 1.0, smoothstep(0.35, 1.1, length(p)));
}
