shader_type spatial;
// 땅 위에 낮게 깔려 천천히 흐르는 안개. 짙기는 거리장 그림(mask.r, 걷는 곳 = 옅은 바닥값 → 걷는 곳 밖 = 1)이 정하고,
// 주인공 둘레는 걷어 낸다(바깥 가장자리로 다가가도 몸이 묻히지 않게). g1.3.83
// g1.3.92 「지상 잿빛 황혼」(아트 규칙 0-6 「남은 하늘빛 = 흐린 잿빛 황혼, 지상 전체」·4-2 「완전 검정 금지」, 시안 a01·a05):
// 들판 안개는 잿빛(color), 야영지 둘레(mask.g = 1)만 예전처럼 어두운 안개(camp_color, 바이블 3-1 「어둠이 사방에서 밀려오는 빛의 원」).
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform vec3 player_pos;
uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec4 mask_rect = vec4(0.0, 0.0, 1.0, 1.0);   // 거리장 원점 xz, 크기 xz(m)
uniform vec3 color : source_color = vec3(0.11, 0.11, 0.112);       // 들판 잿빛 안개
uniform vec3 camp_color : source_color = vec3(0.012, 0.013, 0.016); // 야영지 둘레 어둠
uniform float density = 0.8;
uniform float camp_density = 1.0;   // 야영지 둘레 짙기 배율
uniform float flow = 1.0;        // 흐름 빠르기·방향(층마다 다르게 — 두 겹이 엇갈려 흐른다)
uniform float clear_r = 4.5;     // 주인공 둘레 걷어 내는 반지름(m)
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 mk = texture(mask, (wpos.xz - mask_rect.xy) / mask_rect.zw).rg;
	float m = mk.r;
	if (m < 0.003) {
		discard;
	}
	vec2 p = wpos.xz * 0.05;
	float t = TIME * flow;
	float n = texture(noise_rg, p + vec2(t * 0.007, t * 0.004)).r * 0.6
		+ texture(noise_rg, p * 2.3 - vec2(t * 0.012, -t * 0.003)).g * 0.4;
	float clear = smoothstep(clear_r, clear_r + 5.0, distance(wpos.xz, player_pos.xz));
	ALBEDO = mix(color, camp_color, mk.g);
	ALPHA = clamp(m * (0.45 + n * 0.85), 0.0, 1.0) * density * mix(1.0, camp_density, mk.g) * clear;
}
