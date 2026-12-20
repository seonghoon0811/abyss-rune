// 환경 모델 UV 질감 재질 본문. env_uv.gdshader(보통) · env_occ_uv.gdshader(가림 처리)가 불러 씀. 값은 EnvKit이 모델의 StandardMaterial3D에서 옮긴다.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float roughness = 0.92;
uniform float specular = 0.3;
uniform float normal_depth = 1.0;
uniform float saturation = 1.0;     // 사진 질감의 이끼·녹 색을 잿빛 세계에 맞춰 뺀다
// g1.3.79 건물 결 재질(EnvKit.MATS uvtex): 가림·거칠기 지도(ARM) + 아랫단 때. 사진 모델(나무·바위)은 arm_mix 0·grime 0이라 그대로.
uniform sampler2D arm_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float arm_mix = 0.0;
#include "res://src/view/shaders/env_grime.gdshaderinc"
// g1.3.84 흙 덮임(고대 룬 고리 돌덩이): 땅 높이 가까운 윗면에 마당 흙을 얼룩지게 덮는다 — 돌이 땅 위에 놓인 판이 아니라
// 땅에 묻힌 덩이로 읽히게(POE2 모래 묻힌 포장 돌). 흙 색·질감·큰 얼룩은 마당 바닥(ground_core)과 같은 값을 EnvKit이 넣는다.
// 움푹한 곳(꼭짓점 가림이 짙은 곳·질감의 어두운 구멍)일수록 먼저 덮임. dust = 0이면 꺼짐.
uniform float dust = 0.0;
uniform sampler2D dust_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D dust_noise : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 dust_tint : source_color = vec3(0.5);
uniform float dust_scale = 2.8;
uniform float dust_sat = 0.4;
uniform float dust_macro = 0.3;
// g1.3.96 거목 이끼(시안 a02): 꼭짓점 색 알파 = 모델이 적은 이끼 몫(tools/assets/tree_kit.py). 잡음으로 가장자리를 흩뜨려
// 직접 만든 쿠션 이끼 질감(삼면 투영)을 덮는다 — 면마다 재질을 나누면 이끼 가장자리가 계단(픽셀 위장무늬)으로 보였다.
// 윗면 이끼는 흐린 하늘빛을 조금 받아(moss_fill) 어둠 속 껍질과 갈린다(시안: 볕 든 이끼 L* 약 32, 껍질 약 9). moss = 0이면 꺼짐.
uniform float moss = 0.0;
uniform sampler2D moss_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D moss_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_noise : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 moss_tint : source_color = vec3(0.5);
uniform float moss_scale = 1.0;
uniform float moss_sat = 0.8;
uniform float moss_fill = 0.0;

void vertex() {
	g_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	g_wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
#ifdef OCCLUDE
	occlude(VERTEX, VIEW_MATRIX, FRAGCOORD.xy);
#endif
	vec4 c = texture(albedo_tex, UV) * albedo_color;
	vec3 col = mix(vec3(dot(c.rgb, vec3(0.299, 0.587, 0.114))), c.rgb, saturation);
	// 꼭짓점 색 = 모델 굽기에서 넣은 가림 × 부품마다 색 차이(tools/assets/weather.py) — 꼭짓점 색 없는 모델은 흰색(1)
	vec3 alb = col * COLOR.rgb * grime_factor(dot(c.rgb, vec3(0.333)) / max(dot(albedo_color.rgb, vec3(0.333)), 0.05));
	vec3 nmap = texture(normal_tex, UV).rgb;
	vec3 arm = texture(arm_tex, UV).rgb;
	float rough = mix(roughness, arm.g, arm_mix);
	float ao = mix(1.0, arm.r, arm_mix);
	if (dust > 0.0) {
		float up = smoothstep(0.35, 0.85, normalize(g_wnrm).y);
		float low = 1.0 - smoothstep(0.05, 0.3, g_wpos.y);
		float n1 = texture(dust_noise, g_wpos.xz / 3.1).r;
		float n2 = texture(dust_noise, g_wpos.xz / 0.7 + vec2(0.37, 0.11)).g;
		float pit = 0.5 - dot(c.rgb, vec3(0.333)) / max(dot(albedo_color.rgb, vec3(0.333)), 0.05);
		float k = n1 * 0.7 + n2 * 0.3 + (1.0 - COLOR.r) * 0.9 + pit * 0.25 + (1.0 - arm.r) * arm_mix * 0.4;
		float m = smoothstep(0.58, 0.72, k) * up * low * dust;
		if (m > 0.003) {
			vec3 dc = texture(dust_tex, g_wpos.xz / dust_scale).rgb * dust_tint;
			dc = mix(vec3(dot(dc, vec3(0.299, 0.587, 0.114))), dc, dust_sat);
			dc *= mix(1.0 - dust_macro, 1.0 + dust_macro * 0.35, texture(dust_noise, g_wpos.xz / 260.0).g);
			alb = mix(alb, dc * mix(1.0, COLOR.r, 0.5), m);
			nmap = mix(nmap, vec3(0.5, 0.5, 1.0), m * 0.7);
			rough = mix(rough, 0.95, m);
			ao = mix(ao, 1.0, m);
		}
	}
	vec3 memit = vec3(0.0);
	if (moss > 0.0) {
		vec3 wn = normalize(g_wnrm);
		float up = wn.y;
		float n1 = texture(moss_noise, vec2(g_wpos.x + g_wpos.z, g_wpos.y * 0.55) / 2.3).r;   // 세운 면(줄기): 세로로 긴 얼룩
		float n2 = texture(moss_noise, g_wpos.xz / 1.6 + vec2(0.21, 0.57)).g;               // 누운 면(뿌리 등)
		float n3 = texture(moss_noise, (g_wpos.xz + vec2(g_wpos.y)) / 0.45).r;              // 잔 얼룩
		float nz = mix(n1, n2, smoothstep(0.2, 0.7, abs(up)));
		float k = COLOR.a * 1.1 + (nz - 0.5) * 1.1 + (n3 - 0.5) * 0.35 + up * 0.15;
		float m = smoothstep(0.55, 0.72, k) * moss;
		if (m > 0.003) {
			vec3 w = pow(abs(wn), vec3(4.0));
			w /= (w.x + w.y + w.z);
			vec3 p = g_wpos * moss_scale;
			vec3 mc = (texture(moss_tex, p.zy).rgb * w.x + texture(moss_tex, p.xz).rgb * w.y + texture(moss_tex, p.xy).rgb * w.z) * moss_tint;
			mc = mix(vec3(dot(mc, vec3(0.299, 0.587, 0.114))), mc, moss_sat) * COLOR.rgb;
			// 큰 쿠션 덩이(0.4~1.5m) 밝기 차 + 옆면·아랫면은 어둡게 — 질감 잔무늬만으로는 게임 거리에서 민 초록 판으로 읽혔다
			float macro = texture(moss_noise, (g_wpos.xz + vec2(g_wpos.y * 0.7)) / 1.1 + vec2(0.63, 0.29)).r * 0.6
				+ texture(moss_noise, (g_wpos.xz - vec2(g_wpos.y * 0.5)) / 0.42 + vec2(0.17, 0.81)).g * 0.4;
			mc *= mix(0.5, 1.1, smoothstep(0.25, 0.75, macro)) * mix(0.62, 1.0, smoothstep(-0.3, 0.7, up));
			alb = mix(alb, mc, m);
			vec3 mn = texture(moss_nor, p.zy).rgb * w.x + texture(moss_nor, p.xz).rgb * w.y + texture(moss_nor, p.xy).rgb * w.z;
			nmap = mix(nmap, mn, m);
			rough = mix(rough, 0.97, m);
			ao = mix(ao, 1.0, m);
			memit = mc * m * moss_fill * clamp(0.5 + 1.2 * up, 0.15, 1.2);
		}
	}
	ALBEDO = alb;
	EMISSION = memit;
	NORMAL_MAP = nmap;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = rough;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	SPECULAR = specular;
}
