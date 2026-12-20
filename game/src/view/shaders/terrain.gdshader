// 들판 높낮이 땅(g1.3.93, FieldTerrain): 평평한 턱·비탈 = 바깥 흙(ground_far와 같은 질감·얼룩),
// 가파른 면 = 세계 좌표 삼면 투영 절벽 바위(Poly Haven rock_face_03, 시안 a08·b03의 층진 잿빛 바위).
// 깊이 내려갈수록 어두워진다(낭떠러지 아래는 빛이 덜 닿음 — 그 위로 땅안개가 떠 안개 바다).
// 주인공과 카메라 사이에 들어온 면은 다른 벽처럼 디더로 뚫는다(occlude.gdshaderinc).
shader_type spatial;
render_mode cull_back;
#include "res://src/view/shaders/occlude.gdshaderinc"

uniform sampler2D albedo_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform float scale_a = 3.2;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 rock_tint : source_color = vec3(0.62, 0.61, 0.6);
uniform float rock_scale = 0.16;    // 1m에 바위 질감 몇 장
uniform float macro = 0.3;
uniform float saturation = 0.3;
uniform float steep_lo = 0.62;      // 법선 y가 이보다 작으면 다 바위
uniform float steep_hi = 0.86;      // 이보다 크면 다 흙
uniform float deep_dark = 0.45;     // 가장 깊은 곳 밝기 배율
uniform float deep_len = 18.0;      // 이 깊이(m)에서 가장 어둡다
uniform float streak_k = 0.45;      // 세로 결 세기
// 대심연 구덩이(g1.3.94): xz 가운데·반지름(z<0 = 없음). 깊은 벽은 아래에서 올라오는 뒤틀린 룬 자줏빛(#9a5a86)을 받는다.
uniform vec4 pit = vec4(0.0, 0.0, -1.0, 0.0);
uniform vec3 pit_glow : source_color = vec3(0.6, 0.35, 0.53);
uniform float pit_glow_k = 0.22;
uniform float ledge = 2.8;          // 층 높이(FieldTerrain.LEDGE)

varying vec3 wpos;
varying vec3 wnrm;
varying vec3 cov;   // 땅 덮개 무게(g1.3.98, 꼭짓점 색 r·g·b = 풀·이끼·자갈 — 가장 가까운 걷는 곳 구역에서)

#include "res://src/view/shaders/cover.gdshaderinc"

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	cov = COLOR.rgb;
}

void fragment() {
	if (wpos.y > player_pos.y - 0.6) {
		occlude(VERTEX, VIEW_MATRIX, FRAGCOORD.xy);   // 솟은 벼랑만 뚫는다(발밑 땅·낭떠러지는 그대로)
	}
	vec3 n = normalize(wnrm);
	// 흙(위에서 투영)
	vec2 uv = wpos.xz / scale_a;
	vec3 soil = texture(albedo_a, uv).rgb * tint_a;
	float big = texture(noise_rg, wpos.xz / 260.0).g;
	soil *= mix(1.0 - macro, 1.0 + macro * 0.35, big);
	// 바위(삼면 투영)
	vec3 bw = pow(abs(n), vec3(4.0));
	bw /= (bw.x + bw.y + bw.z);
	vec3 p = wpos * rock_scale;
	vec3 rock = (texture(rock_albedo, p.zy).rgb * bw.x + texture(rock_albedo, p.xz).rgb * bw.y + texture(rock_albedo, p.xy).rgb * bw.z) * rock_tint;
	// 세로 결(시안 b01 s202 벼랑의 세로 줄·a08 뾰족 바위): 면을 따라 가는 가로 좌표로 잡음을 위아래로 길게 늘여 틈을 어둡게
	vec2 tan_h = normalize(vec2(-n.z, n.x) + vec2(1e-4, 0.0));
	float u = dot(wpos.xz, tan_h);
	float streak = texture(noise_rg, vec2(u * 0.11, wpos.y * 0.012)).r * 0.65 + texture(noise_rg, vec2(u * 0.37, wpos.y * 0.03 + 0.31)).g * 0.35;
	rock *= mix(1.0 - streak_k, 1.0 + streak_k * 0.5, smoothstep(0.25, 0.75, streak));
	// 층마다 아래는 그늘·위 끝은 밝게(층진 바위 띠)
	float lf = fract(wpos.y / ledge);
	rock *= mix(0.72, 1.12, lf);
	// 흙·바위 경계는 잡음으로 들쭉날쭉
	float jag = texture(noise_rg, wpos.xz / 9.0 + wpos.y / 13.0).r - 0.5;
	float r = 1.0 - smoothstep(steep_lo, steep_hi, n.y + jag * 0.18);
	soil = mix(vec3(dot(soil, vec3(0.299, 0.587, 0.114))), soil, saturation);
	rock = mix(vec3(dot(rock, vec3(0.299, 0.587, 0.114))), rock, saturation);
	// 땅 덮개(g1.3.98): 평평한 흙에만(가파른 바위 면은 그대로) — 덮개 채도는 cover.gdshaderinc가 따로
	vec3 cc;
	vec3 cn;
	float ck = cover_layer(wpos.xz, cov, cover, cc, cn) * (1.0 - r);
	soil = mix(soil, cc * mix(1.0 - macro, 1.0 + macro * 0.35, big), ck);
	vec3 col = mix(soil, rock, r);
	col *= mix(1.0, deep_dark, smoothstep(-0.5, -deep_len, wpos.y));
	ALBEDO = col;
	if (pit.z > 0.0) {
		float inpit = 1.0 - smoothstep(pit.z * 0.9, pit.z * 1.2, distance(wpos.xz, pit.xy));
		float lift = smoothstep(-3.0, -15.0, wpos.y);
		EMISSION = pit_glow * inpit * lift * pit_glow_k * col * 4.0;   // 바닥 가까운 벽만, 바위 결 따라(평평한 자주 판이 되지 않게)
	}
	// 법선: 흙은 위 투영 법선 지도, 바위는 whiteout 섞기
	vec3 tx = texture(rock_normal, p.zy).xyz * 2.0 - 1.0;
	vec3 ty = texture(rock_normal, p.xz).xyz * 2.0 - 1.0;
	vec3 tz = texture(rock_normal, p.xy).xyz * 2.0 - 1.0;
	vec3 nx = vec3(0.0, tx.y, tx.x) + vec3(n.x, 0.0, 0.0);
	vec3 ny = vec3(ty.x, 0.0, ty.y) + vec3(0.0, n.y, 0.0);
	vec3 nz = vec3(tz.x, tz.y, 0.0) + vec3(0.0, 0.0, n.z);
	vec3 rn = normalize(nx * bw.x + ny * bw.y + nz * bw.z);
	vec3 sn = mix(texture(normal_a, uv).xyz, cn, ck) * 2.0 - 1.0;
	vec3 soil_n = normalize(vec3(sn.x * 0.6, 1.0, sn.y * 0.6) + n - vec3(0.0, 1.0, 0.0));
	vec3 wn = normalize(mix(soil_n, rn, r));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = mix(0.95, 0.85, r);
}
