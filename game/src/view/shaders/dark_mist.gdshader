shader_type spatial;
// 걷는 곳 밖 검은 안개(아트 규칙 0-6 「불빛 밖은 어둠」, 바이블 3-1 「어둠이 사방에서 밀려오는 빛의 원」):
// 땅 위에 낮게 깔려 천천히 흐르는 어둠. 짙기는 거리장 그림(mask, 걷는 곳 = 0 → 7m 밖 = 1)이 정하고,
// 주인공 둘레는 걷어 낸다(바깥 가장자리로 다가가도 몸이 묻히지 않게). g1.3.83
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform vec3 player_pos;
uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec4 mask_rect = vec4(0.0, 0.0, 1.0, 1.0);   // 거리장 원점 xz, 크기 xz(m)
uniform vec3 color : source_color = vec3(0.012, 0.013, 0.016);
uniform float density = 0.8;
uniform float flow = 1.0;        // 흐름 빠르기·방향(층마다 다르게 — 두 겹이 엇갈려 흐른다)
uniform float clear_r = 4.5;     // 주인공 둘레 걷어 내는 반지름(m)
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float m = texture(mask, (wpos.xz - mask_rect.xy) / mask_rect.zw).r;
	if (m < 0.003) {
		discard;
	}
	vec2 p = wpos.xz * 0.05;
	float t = TIME * flow;
	float n = texture(noise_rg, p + vec2(t * 0.007, t * 0.004)).r * 0.6
		+ texture(noise_rg, p * 2.3 - vec2(t * 0.012, -t * 0.003)).g * 0.4;
	float clear = smoothstep(clear_r, clear_r + 5.0, distance(wpos.xz, player_pos.xz));
	ALBEDO = color;
	ALPHA = clamp(m * (0.45 + n * 0.85), 0.0, 1.0) * density * clear;
}
