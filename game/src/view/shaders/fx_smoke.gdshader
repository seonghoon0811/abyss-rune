// 연기·흙먼지 뭉치(g1.3.56 이펙트 기준 — 재료 '먼지 뭉치'): 3D 부피로 렌더한 64장 묶음(tools/fx/smoke_puff.py)을 나이에 따라 넘긴다.
// 묶음 R = 위 빛(하늘빛) 받은 밝기, G = 아래 가운데 불빛 받은 밝기, A = 짙기. 두 칸 사이는 섞어 부드럽게 넘긴다.
// 빛을 직접 받지 않는 대신(빌보드라 법선이 없음) 위 빛·불빛을 미리 구운 값으로 칠한다 → 아래서 달아오른 먼지가 식으며 잿빛이 된다.
// 묶음 색(COLOR) = 먼지 색 곱·투명도, 묶음 덧값(INSTANCE_CUSTOM): r = 나이(0~1), g = 돌림(라디안), b = 불빛 세기, a = 좌우 뒤집기(±1).
// Forward+에서는 깊이 그림으로 바닥·벽에 닿는 곳을 부드럽게 지운다(부드러운 입자) — 판이 땅을 자르는 직선이 안 보이게.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D atlas : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform float grid = 8.0;
uniform vec3 lit_col : source_color = vec3(0.36, 0.34, 0.31);     // 위 빛을 다 받은 먼지
uniform vec3 shade_col : source_color = vec3(0.06, 0.056, 0.052);  // 그늘진 먼지
uniform vec3 glow_col : source_color = vec3(1.0, 0.42, 0.1);     // 아래 불빛(잿불·호박)
uniform float glow_energy = 2.2;
uniform float soft_m = 0.45;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#endif

varying vec4 v_cus;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	v_cus = INSTANCE_CUSTOM;
}

vec4 cell(float f, vec2 r) {
	vec2 o = vec2(mod(f, grid), floor(f / grid));
	return texture(atlas, (r + o) / grid);
}

void fragment() {
	vec2 c = UV - vec2(0.5);
	c.x *= v_cus.a;
	float cs = cos(v_cus.g);
	float sn = sin(v_cus.g);
	vec2 r = clamp(vec2(c.x * cs - c.y * sn, c.x * sn + c.y * cs) + vec2(0.5), vec2(0.004), vec2(0.996));
	float n = grid * grid - 1.0;
	float fr = clamp(v_cus.r, 0.0, 1.0) * n;
	float f0 = floor(fr);
	vec4 s = mix(cell(f0, r), cell(min(f0 + 1.0, n), r), fr - f0);
	vec3 col = mix(shade_col, lit_col, s.r) * COLOR.rgb + glow_col * s.g * v_cus.b * glow_energy;
	float a = s.a * COLOR.a;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vw = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_z = -vw.z / vw.w;
	a *= clamp((scene_z + VERTEX.z) / soft_m, 0.0, 1.0);
#endif
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
