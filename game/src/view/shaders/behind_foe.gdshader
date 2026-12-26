// 나무·지붕·바위 뒤로 들어간 이름 있는 적(g1.3.556, 557에서 얼룩 → 테): 몸 윤곽을 따라가는 얇은 테만 비친다.
// 보이는 적 화소는 enemy_overlay가 스텐실 2를, 주인공은 rim이 1을, 가려진 몸 안쪽은 behind_mark가 1을 남긴다.
// 여기서는 아무것도 적히지 않은(0) 화소에만 그리므로 부풀린 몸에서 바깥 테만 남는다.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_greater, 1;

uniform vec4 tone : source_color = vec4(0.80, 0.77, 0.69, 1.0);
uniform float width = 1.7;   // 테 굵기(1080p 화소)

varying float wy;

void vertex() {
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 n = (PROJECTION_MATRIX * vec4(MODELVIEW_NORMAL_MATRIX * NORMAL, 0.0)).xy;
	n = length(n) > 0.0001 ? normalize(n) : vec2(0.0);
	clip.xy += n * width / vec2(960.0 * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y / 1.7778, 540.0) * clip.w;
	// 가림은 앞에 1.6m(큰 몸은 그 키만큼) 넘게 선 것만 친다: 제 발밑 바닥과 제 몸에 걸려 테두리에 점선이 생기지 않게
	vec4 nearer = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) + vec4(0.0, 0.0, max(1.6, length(MODEL_MATRIX[1].xyz) * 1.3), 0.0));
	clip.z = nearer.z / nearer.w * clip.w;
	POSITION = clip;
}

void fragment() {
	if (wy < 0.08) {   // 땅에 찔러 넣은 갈고리와 땅속으로 든 몸은 가린 것이 아니다: 흰 점선 낙서로 떴다(g1.3.945)
		discard;
	}
	ALBEDO = tone.rgb;
	ALPHA = 0.62;
}
