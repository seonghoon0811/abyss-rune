shader_type spatial;
// 발밑 그림자(g1.3.196): 몸마다 바닥 판 하나, 바닥 밝기에 곱한다. 두 겹 —
//  닿은 자리 = 발밑이 가장 어둡고 몸 반지름 밖으로 풀리는 둥근 어둠
//  누운 그림자 = 몸을 덮는 가장 센 빛(달·가까운 불)의 반대쪽으로 눕는, 멀수록 넓고 옅은 띠
// INSTANCE_CUSTOM = (눕는 쪽 x, 눕는 쪽 z, 누운 그림자 세기, 닿은 자리 세기). UV 가운데 = 발, 판 반쪽 = 몸 반지름 × REACH.
// 곱하기 섞기는 웹판(OpenGL) 그리기에서 판 전체가 새까맣게 나온다 → 검은색을 투명도로 섞는다(결과는 곱하기와 같다).
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;

const float REACH = 5.0;
varying vec4 info;

void vertex() {
	info = INSTANCE_CUSTOM;
	// 바닥 돌결과 겹쳐 깜박이지 않게 카메라 쪽으로 아주 조금 당긴다
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) + vec4(0.0, 0.0, 0.06, 0.0));
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * REACH;   // 몸 반지름 = 1
	float d = length(p);
	float contact = info.a * (1.0 - smoothstep(0.1, 1.55, d));
	float len = length(info.xy);
	float lie = 0.0;
	if (len > 0.001) {
		vec2 dir = info.xy / len;
		float reach = len * (REACH - 1.6);
		float t = clamp(dot(p, dir) / reach, 0.0, 1.0);
		float w = mix(0.95, 1.45, t);
		lie = info.b * (1.0 - smoothstep(0.25, 1.0, length(p - dir * t * reach) / w)) * (1.0 - 0.75 * t);
	}
	ALBEDO = vec3(0.0);
	ALPHA = clamp(1.0 - (1.0 - contact) * (1.0 - lie), 0.0, 1.0);
}
