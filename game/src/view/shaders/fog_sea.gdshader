// 안개 바다(g1.3.93, 시안 b01 s202 — 절벽 끝 요새 아래를 채운 밝은 잿빛 안개, a01·a05 낮게 깔린 안개):
// 낭떠러지 속에 깔린 판. Forward+에서는 판 뒤 땅까지의 두께(깊이 그림)만큼 짙어진다 —
// 벼랑 윗단 가까이는 옅어 바위가 비치고, 깊은 곳은 밑바닥이 안 보이며, 판이 벼랑을 자르는 직선이 안 생긴다.
// 웹(Compatibility)은 깊이 그림이 없어 구름 잡음 × fallback_alpha.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform vec3 color_lit : source_color = vec3(0.36, 0.36, 0.365);   // 구름 윗면
uniform vec3 color_deep : source_color = vec3(0.26, 0.26, 0.27);   // 구름 사이
uniform float density = 0.1;        // 두께 1m당 짙기
uniform float max_alpha = 0.97;
uniform float cloud = 0.55;         // 구름 잡음이 짙기를 흔드는 정도
uniform float flow = 1.0;           // 흐름 빠르기·방향(판마다 다르게)
uniform float fallback_alpha = 0.6;
// 대심연 구덩이(g1.3.94): xz 가운데, z = 반지름(<0 = 없음), w = 1 구덩이 안을 비움(잿빛 안개 바다) / -1 구덩이 안만(자줏빛 김)
uniform vec4 hole = vec4(0.0, 0.0, -1.0, 1.0);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#endif

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz * 0.03;
	float t = TIME * flow;
	float n = texture(noise_rg, p + vec2(t * 0.005, t * 0.003)).r * 0.6
		+ texture(noise_rg, p * 2.6 - vec2(t * 0.009, -t * 0.004)).g * 0.4;
	n = smoothstep(0.2, 0.8, n);
	float k = mix(1.0 - cloud, 1.0 + cloud * 0.6, n);
	float a;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vw = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_z = -vw.z / vw.w;
	float thick = max(scene_z + VERTEX.z, 0.0);
	a = 1.0 - exp(-thick * density * k);
#else
	a = fallback_alpha * k;
#endif
	if (hole.z > 0.0) {
		float kh = smoothstep(hole.z * 0.85, hole.z * 1.15, distance(wpos.xz, hole.xy));
		a *= hole.w > 0.0 ? kh : 1.0 - kh;
	}
	ALBEDO = mix(color_deep, color_lit, n);
	ALPHA = clamp(a, 0.0, max_alpha);
}
