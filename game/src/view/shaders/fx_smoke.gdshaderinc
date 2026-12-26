// 연기·흙먼지 뭉치(g1.3.56 이펙트 기준 — 재료 '먼지 뭉치'): 3D 부피로 렌더한 64장 묶음(tools/fx/smoke_puff.py)을 나이에 따라 넘긴다.
// 묶음 R = 위 빛(하늘빛) 받은 밝기, G = 아래 가운데 불빛 받은 밝기, A = 짙기. 두 칸 사이는 섞어 부드럽게 넘긴다.
// 빛을 직접 받지 않는 대신(빌보드라 법선이 없음) 위 빛·불빛을 미리 구운 값으로 칠한다 → 아래서 달아오른 먼지가 식으며 잿빛이 된다.
// 묶음 색(COLOR) = 먼지 색 곱·투명도, 묶음 덧값(INSTANCE_CUSTOM): r = 나이(0~1), g = 돌림(라디안), b = 불빛 세기, a = 좌우 뒤집기(±1).
// Forward+에서는 깊이 그림으로 바닥·벽에 닿는 곳을 부드럽게 지운다(부드러운 입자) — 판이 땅을 자르는 직선이 안 보이게.
// FEEL_PLACE = 화면 그림을 흐려 읽어 그 자리의 흙빛을 따른다(fx_smoke). 화면 전체를 복사하고 줄이는 값이 들어 그래픽 하·최하는 fx_smoke_plain을 쓴다(g1.3.985).

uniform sampler2D atlas : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform sampler2D wisp_tex : hint_default_white, filter_linear_mipmap, repeat_enable;   // 결(noise_rg)
uniform float grid = 8.0;
uniform vec3 lit_col : source_color = vec3(0.36, 0.34, 0.31);     // 위 빛을 다 받은 먼지
uniform vec3 shade_col : source_color = vec3(0.06, 0.056, 0.052);  // 그늘진 먼지
uniform vec3 glow_col : source_color = vec3(1.0, 0.42, 0.1);     // 아래 불빛(잿불·호박)
uniform float glow_energy = 2.2;
uniform float soft_m = 0.45;
uniform float local = 0.75;        // 그 자리의 흙빛과 불빛을 얼마나 따르나(김은 덜)
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#ifdef FEEL_PLACE
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
#endif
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
	return textureLod(atlas, (clamp(r, vec2(0.03), vec2(0.97)) + o) / grid, 2.0);   // 구운 그림의 잔돌기와 방울은 흐려서 지운다(g1.3.975)
}

void fragment() {
	vec2 c = UV - vec2(0.5);
	c.x *= v_cus.a;
	float cs = cos(v_cus.g);
	float sn = sin(v_cus.g);
	vec2 r = clamp(vec2(c.x * cs - c.y * sn, c.x * sn + c.y * cs) + vec2(0.5), vec2(0.004), vec2(0.996));
	// 뭉치마다 다른 결로 휘고 뜯는다: 가장자리가 고르면 찰흙 덩이였다
	vec2 own = vec2(v_cus.g * 3.7, v_cus.g * 1.9 + v_cus.a * 0.31);
	vec2 curl = textureLod(wisp_tex, c * 0.55 + own + vec2(0.0, -0.10 * v_cus.r), 2.0).rg - 0.5;
	r += curl * (0.22 + 0.25 * v_cus.r);
	float shred = textureLod(wisp_tex, c * vec2(1.2, 0.9) + own.yx + curl * 0.4 - vec2(0.0, 0.18 * v_cus.r), 1.5).r;
	float n = grid * grid - 1.0;
	float fr = mix(0.24, 1.0, clamp(v_cus.r, 0.0, 1.0)) * n;                    // 묶음의 앞 장들은 갓 뭉친 단단한 덩이라 진흙 뭉치로 보였다(g1.3.975)
	float young = 1.0 - smoothstep(0.05, 0.40, v_cus.r);
	float f0 = floor(fr);
	vec4 s = mix(cell(f0, r), cell(min(f0 + 1.0, n), r), fr - f0);
	vec3 air = mix(shade_col, lit_col, mix(s.r, 0.35 + 0.65 * s.r, 0.6)) * COLOR.rgb;
#if defined(FEEL_PLACE) && CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// 먼지는 그 자리의 흙이 떠오른 것이고 그 자리의 불빛을 받는다. 어디서나 같은 잿빛이면 갱도의 누런 바닥에서 푸른 솜 뭉치로 떴다(g1.3.975)
	vec3 place = textureLod(screen_tex, SCREEN_UV, 6.0).rgb;
	float bright = max(dot(place, vec3(0.299, 0.587, 0.114)), 0.0005);
	vec3 hue = min(place / bright, vec3(2.0));
	air *= mix(vec3(1.0), hue, local) * mix(1.0, clamp(bright * 5.5 + 0.45, 0.45, 1.6), local);
#else
	air *= mix(vec3(1.0), vec3(1.08, 0.80, 0.60), local);      // 화면을 읽지 않는 갈래: 어느 바닥에서나 덜 뜨는 마른 흙빛
#endif
	vec3 col = air + glow_col * s.g * v_cus.b * glow_energy;
	float fringe = 1.0 - smoothstep(0.22, 0.50, length(c));                      // 판의 네모 끝까지 차지 않게
	float a = smoothstep(0.0, 1.0, s.a) * fringe * smoothstep(0.18 + 0.20 * v_cus.r, 0.72, shred * 0.9 + s.a * 0.32) * mix(1.0, 0.8, young) * COLOR.a;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vw = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_z = -vw.z / vw.w;
	a *= clamp((scene_z + VERTEX.z) / soft_m, 0.0, 1.0);
#endif
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
