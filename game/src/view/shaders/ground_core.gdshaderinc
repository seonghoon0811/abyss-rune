// 바닥(공통 본문 — ground.gdshader·ground_solid.gdshader가 불러 씀): 세계 좌표(x,z)로 질감을 깐다. 질감 A 위에 잡음 모양으로 질감 B(이끼·흙 등)를 섞고,
// 아주 큰 잡음으로 밝기를 흔들어 반복 무늬가 덜 보이게 한다.
// 화면 전체를 덮는 셰이더라 가볍게: 잡음은 계산하지 않고 미리 만든 그림(noise_rg.png) 한 장에서 읽고,
// 거칠기는 고정값(어두운 장면에서 차이가 거의 안 보임).
// 가장자리: 꼭짓점 색 R = '이 바닥 모양 안쪽 정도'(0~1, 흐린 값). 여기에 잡음을 더해 0.5 밑은 잘라 내서
// 다각형 모서리 직선 대신 들쭉날쭉한 경계가 된다(필드 바닥). 색이 없는 메시(던전 바닥·바깥 판)는 1이라 안 잘림.
// 채도: 잿빛 세계 규칙(아트 규칙 0장) — 바닥은 채도를 낮추고 색은 빛에만 준다.
uniform sampler2D albedo_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D albedo_b : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform float scale_a = 3.0;      // 질감 한 장이 덮는 길이(m)
uniform float scale_b = 4.0;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float mix_b = 0.0;        // 0 = B 안 씀, 1에 가까울수록 B가 넓게
uniform float mix_size = 14.0;    // 섞임 얼룩 크기(m)
uniform float macro = 0.22;       // 큰 얼룩 밝기 차이
uniform float normal_depth = 1.0;
uniform float roughness = 0.9;
uniform float saturation = 1.0;   // 0 = 회색, 1 = 원래 색
uniform float edge_noise = 0.55;  // 가장자리 흔들림 세기
uniform float edge_size = 7.0;    // 가장자리 굽이 크기(m)
uniform float edge_crumb = 0.0;   // 경계가 흙덩이·부스러기로 흩어지는 폭(0 = 한 줄로 잘림). 탄 밭·갈던 땅은 자로 자른 듯 끝나지 않는다(12-24)
// g1.3.264 큰길 둘레: 덮개(풀)가 늘어나는 가장자리 구간(edge 값)과 맨땅에 까는 자갈 양 — 돌길 바로 옆이 풀 융단이던 것(12-22)
uniform float rim_lo = 0.55;
uniform float rim_hi = 0.95;
uniform float bare_gravel = 0.0;
// 땅 다시 짓기(성훈 님 12-23 「땅도 그대로 두지말고 땅도 작업해」, 그림 R05·R06 · 디아블로4 2022-03 소식 「젖은 바닥, 패인 자리에 고인 물」):
// lock = 두 질감이 섞이는 경계를 돌 무늬로 깨뜨리는 세기(흙이 돌 틈부터 메운다), wet = 축축한 곳의 넓이(불빛이 번들거린다)
uniform float lock = 0.0;
uniform float wet = 0.0;
// g1.3.85 자연 발광 이끼(아트 규칙 0-6 「룬이 스며든 자연 = 스스로 빛남」 · 시안 a02 룬 이끼 숲): 땅 자체가 빛난다.
// 이끼가 덮인 얼룩(약 4할)은 어둡고 푸른 융단 + 그 안의 작은 빛 알갱이·이끼 결이 청록으로, 드물게 보랏빛. 0이면 꺼짐
uniform float glow = 0.0;
uniform vec3 glow_col : source_color = vec3(0.3, 0.92, 0.84);
uniform vec3 glow_col2 : source_color = vec3(0.58, 0.42, 0.9);

varying vec2 wxz;
varying float edge;
varying vec3 cov;   // 땅 덮개 무게(g1.3.98, 꼭짓점 색 g·b·a = 풀·이끼·자갈)

#include "res://src/view/shaders/hash.gdshaderinc"
#include "res://src/view/shaders/cover.gdshaderinc"

// 빛 알갱이(g1.3.85): 0.22m 칸마다 한 알(칸 안쪽에 흩어 둠 — 칸 경계를 안 넘어 이웃 칸을 안 봐도 됨).
// 질감 그림을 작게 되풀이하면 물방울무늬 격자로 보여서(첫 시험 캡처) 칸 해시로 그린다.
float glow_speck(vec2 x, float dens) {
	vec2 g = x / 0.22;
	vec2 i = floor(g);
	vec2 f = fract(g);
	vec2 c = vec2(hash21(i + vec2(3.0, 7.0)), hash21(i + vec2(11.0, 5.0))) * 0.56 + 0.22;
	float rr = 0.07 + 0.13 * hash21(i + vec2(17.0, 1.0));
	return step(hash21(i), dens) * (1.0 - smoothstep(rr * 0.35, rr, length(f - c)));
}

void vertex() {
	wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	edge = COLOR.r;
	cov = COLOR.gba;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float rim = 1.0;
#ifdef GROUND_EDGE
	if (edge < 0.999) {
		float wob = texture(noise_rg, wxz / (edge_size * 8.0)).g - 0.5;
		float grain = texture(noise_rg, wxz / 9.0).r - 0.5;
		float e = edge + wob * edge_noise * 2.0 + grain * edge_noise * 0.7;
		if (edge_crumb > 0.0) {
			mat2 tilt = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
			float clod = texture(noise_rg, wxz / 1.7).r * 0.45 + texture(noise_rg, tilt * wxz / 0.61).r * 0.35 + hash21(floor(wxz * 22.0)) * 0.2;
			e += (clod - 0.5) * edge_crumb;
		}
		if (e < 0.5) {
			discard;
		}
		// 경계 바로 안쪽을 조금 어둡게: 닳은 길 가장자리·흙이 덮인 턱처럼 보여 '칠한 띠' 느낌이 줄어든다
		rim = mix(edge_crumb > 0.0 ? 0.94 : 0.78, 1.0, smoothstep(0.5, 0.66, e));
	}
#endif
	vec2 uva = wxz / scale_a;
	vec3 col = texture(albedo_a, uva).rgb * tint_a;
	vec3 nrm = texture(normal_a, uva).rgb;
	float n = texture(noise_rg, wxz / (mix_size * 8.0)).r;
	float m = mix_b > 0.0 ? smoothstep(0.62 - mix_b * 0.45, 0.78 - mix_b * 0.45, n) : 0.0;
	float tone = dot(col, vec3(0.299, 0.587, 0.114)) / max(dot(tint_a, vec3(0.299, 0.587, 0.114)), 0.01);   // 돌 무늬의 밝기 = 어림한 높이
	if (mix_b > 0.0 && lock > 0.0) {
		float cut = 0.7 - mix_b * 0.45;
		m = smoothstep(cut - 0.05, cut + 0.05, n + (0.13 - tone) * lock);
	}
	if (m > 0.004) {
		vec2 uvb = wxz / scale_b;
		col = mix(col, texture(albedo_b, uvb).rgb * tint_b, m);
		nrm = mix(nrm, texture(normal_b, uvb).rgb, m);
	}
	float big = texture(noise_rg, wxz / 260.0).g;
	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, saturation);
	vec3 cc;
	vec3 cn;
	float ck = cover_layer(wxz, cov, cover + cover_rim * (1.0 - smoothstep(rim_lo, rim_hi, edge)), cc, cn);
	if (bare_gravel > 0.0) {
		// 덮개 아래 맨땅 = 다진 흙에 자갈·부서진 돌 부스러기(포장에서 떨어져 나옴), 풀 덮개 쪽으로 갈수록 성기게
		vec3 gc;
		vec3 gn;
		float gk = cover_layer(wxz + vec2(17.0, 5.0), vec3(0.0, 0.0, 1.0), bare_gravel, gc, gn) * (1.0 - ck);
		col = mix(col, gc, gk);
		nrm = mix(nrm, gn, gk);
	}
	col = mix(col, cc, ck);
	nrm = mix(nrm, cn, ck);
	ALBEDO = col * mix(1.0 - macro, 1.0 + macro * 0.35, big) * rim;
	if (glow > 0.0) {
		float moss = smoothstep(0.42, 0.66, texture(noise_rg, wxz / 24.0).r) * rim;
		float clump = texture(noise_rg, wxz / 5.3 + vec2(0.21, 0.4)).r;          // 알갱이가 모인 덩이(약 5m)
		float soft = smoothstep(0.5, 0.85, texture(noise_rg, wxz / 7.9 + vec2(0.6, 0.2)).g);   // 이끼 결이 옅게 빛나는 곳
		float speck = glow_speck(wxz, moss * smoothstep(0.35, 0.75, clump) * 0.55);
		float violet = smoothstep(0.68, 0.82, texture(noise_rg, wxz / 46.0 + vec2(0.52, 0.13)).g);
		ALBEDO *= mix(vec3(1.0), vec3(0.5, 0.68, 0.64), moss * 0.75);
		EMISSION = mix(glow_col, glow_col2, violet) * glow * (speck * 0.9 + moss * soft * 0.1);
	}
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = roughness;
	if (wet > 0.0) {
		float damp = texture(noise_rg, wxz / 37.0 + vec2(0.13, 0.57)).g * 0.7 + texture(noise_rg, wxz / 8.3 + vec2(0.41, 0.23)).r * 0.3;
		float w = smoothstep(0.86 - wet * 0.6, 1.0 - wet * 0.6, damp) * (1.0 - ck);
		float pool = w * smoothstep(0.2, 0.06, tone);             // 낮은 틈에 물이 고여 매끈하다
		ALBEDO *= 1.0 - 0.38 * w;
		ROUGHNESS = mix(roughness, mix(0.42, 0.16, pool), w);
		NORMAL_MAP_DEPTH = normal_depth * (1.0 - 0.7 * pool);
	}
}
