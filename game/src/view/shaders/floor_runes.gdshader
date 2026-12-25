// 지하 바닥 룬 무늬(g1.3.62 → g1.3.85 다시) — 걷는 곳에만 깔리는 얇은 덧판(MapView._build_floor_runes).
// kind 0 = 가라앉은 룬 공방(아트 규칙 0-7 「이음매 없는 검은 석재 + 흰빛 합금, 정밀한 기하, 회로처럼 새긴 룬 홈」 · 시안 d03b·h04b):
//          4.2m 큰 판마다 테두리에 박은 합금 줄 + 안쪽으로 판 겹줄 홈, 판 일부에 고리·마름모 눈·네 갈래 살(정밀 상감).
//          합금은 빛을 받는 금속(빛나지 않음), 군데군데 닳아 빠져 빈 홈만 남는다. 살아 있는 도관은 드물게(약 1할)
//          흰빛 금색으로 천천히 숨 쉰다. g1.3.84까지의 주황 격자 + 끝 동그라미(성냥개비·전자 회로판)는 뺐다.
//          (12-23) 얇은 금만 그은 바닥이 흙바닥 위의 도면처럼 보여, 벽과 나란한 큰 판돌을 실제로 깐 바닥으로 바꿨다: 판마다 색·기울기가
//          다르고 모서리가 닳았다. 합금 상감은 폭 11cm에 높이가 있는 띠로, 큰 고리 하나가 8.4m 칸 넷 가운데 하나에만 들어간다.
// kind 1 = 작은 심연(아트 규칙 0-4 「뒤틀린 룬 = 탁한 자주 #9a5a86, 결정·균열에서 새어 나옴」 · 시안 n03):
//          금은 검게 그을린 틈(빛 없음)이고, 틈 일부(약 1할)에서만 탁한 자줏빛이 새어 나와 둘레를 옅게 물들인다.
//          g1.3.84까지의 형광 자주 실금 그물(바닥 전체가 빛나는 보드게임 판)은 뺐다.
// 빛을 받는 덧판(합금이 불빛에 반짝이고, 그을린 틈은 어둠과 함께 어두워짐) — 빛나는 것은 EMISSION으로만.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D walk_mask : filter_linear, repeat_disable;   // 걷는 곳 = 1(1m 한 칸)
uniform vec2 b_pos;
uniform vec2 b_size;
uniform int kind = 0;
uniform vec3 live_col : source_color = vec3(1.0, 0.88, 0.66);    // 흰빛 금 도관
uniform vec3 alloy_col : source_color = vec3(0.66, 0.62, 0.54);   // 흰빛 합금(빛을 받는 금속)
uniform vec3 rift_col : source_color = vec3(0.6, 0.35, 0.53);    // #9a5a86
uniform float energy = 1.0;
uniform sampler2D slab_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slab_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// 정수 해시 — 내장 그래픽(Intel·ANGLE)에서 칸 경계가 끊기지 않게(g1.3.37 교훈)
#include "res://src/view/shaders/hash.gdshaderinc"

float h21(vec2 p) {
	return hash21(p);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), u.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), u.x), u.y);
}

float band(float d, float w) {
	return 1.0 - smoothstep(w, w * 1.6, abs(d));
}

// 띠 하나: x = 띠 안(0~1), y = 띠를 가로지르는 기울기(-1~1)
vec2 strap(float d, float w) {
	return vec2(1.0 - smoothstep(w * 0.86, w, abs(d)), smoothstep(w * 0.45, w, abs(d)) * sign(d) * step(abs(d), w * 1.15));
}

// 금: 보로노이 경계(F2 - F1)를 잡음으로 비틀어 그린다(5m 칸 — 예전 3.4m보다 성기게)
vec2 cracks(vec2 x) {
	vec2 g = x / 5.0 + (vec2(vnoise(x * 0.3), vnoise(x * 0.3 + 5.2)) - 0.5) * 0.7;
	vec2 i = floor(g);
	vec2 f = fract(g);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int yy = -1; yy <= 1; yy++) {
		for (int xx = -1; xx <= 1; xx++) {
			vec2 o = vec2(float(xx), float(yy));
			vec2 pt = o + vec2(h21(i + o), h21(i + o + vec2(19.0, 71.0))) * 0.85 + 0.075 - f;
			float d = dot(pt, pt);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float e = sqrt(d2) - sqrt(d1);
	float wob = vnoise(x * 1.7) * 0.04;
	float core = 1.0 - smoothstep(0.004, 0.012 + wob * 0.55, e);   // 칸 단위(5m) — 틈 너비 약 6~18cm
	float halo = 1.0 - smoothstep(0.016, 0.05 + wob * 0.7, e);
	return vec2(core, halo);
}

void fragment() {
	vec2 uv = (wp.xz - b_pos) / b_size;
	float walk = smoothstep(0.55, 0.95, texture(walk_mask, uv).r);
	vec3 col = vec3(0.0);
	vec3 emit = vec3(0.0);
	float metal = 0.0;
	float rough = 0.9;
	float a = 0.0;
	if (kind == 0) {
		// 던전의 벽은 지도 축에서 45도 돌아가 있다: 판돌도 벽과 나란히
		vec2 q = vec2(wp.x - wp.z, wp.x + wp.z) * 0.70711;
		float row = floor(q.y / 1.7);
		float u = q.x / 2.6 + h21(vec2(row, 11.0));
		vec2 id = vec2(floor(u), row);
		vec2 f = vec2((fract(u) - 0.5) * 2.6, (fract(q.y / 1.7) - 0.5) * 1.7);
		vec2 half_ = vec2(1.3, 0.85);
		float wear = vnoise(wp.xz * 5.3) * 0.05 + vnoise(wp.xz * 1.1 + 3.0) * 0.05;
		vec2 e = half_ - abs(f);                                            // 두 모서리까지(m)
		float edge = min(e.x, e.y);
		float gap = 1.0 - smoothstep(0.012, 0.03 + wear * 0.5, edge);
		vec2 bev = (e.x < e.y ? vec2(sign(f.x), 0.0) : vec2(0.0, sign(f.y))) * (1.0 - smoothstep(0.03, 0.09 + wear, edge));
		vec2 tilt = vec2(h21(id + 2.0), h21(id + 5.0)) - 0.5;
		float tone = 0.72 + h21(id + 9.0) * 0.56;
		vec3 st = texture(slab_tex, q * 0.31 + tilt * 3.0).rgb;
		vec3 sn = texture(slab_nor, q * 0.31 + tilt * 3.0).rgb * 2.0 - 1.0;
		float g = dot(st, vec3(0.3, 0.6, 0.1));
		col = mix(vec3(g), st, 0.35) * vec3(0.5, 0.49, 0.48) * tone;
		float dirt = smoothstep(0.45, 0.75, vnoise(wp.xz * 0.42 + 8.0)) * 0.55 + (1.0 - smoothstep(0.0, 0.3, edge)) * 0.3;
		col = mix(col, vec3(0.052, 0.045, 0.038), clamp(dirt, 0.0, 0.8));   // 이음매와 구석에 앉은 흙
		// 합금 고리: 8.4m 칸 넷 가운데 하나
		vec2 big = q / 8.4;
		vec2 bid = floor(big);
		vec2 bf = (fract(big) - 0.5) * 8.4;
		float has = step(h21(bid + vec2(7.0, 3.0)), 0.26);
		float r = length(bf);
		vec2 s1 = strap(r - 3.1, 0.11);
		vec2 s2 = strap(r - 1.5, 0.08);
		float spoke = min(abs(bf.x), abs(bf.y));
		float on_spoke = step(1.5, r) * step(r, 3.1);
		vec2 s3 = strap((abs(bf.x) < abs(bf.y) ? bf.x : bf.y), 0.08) * on_spoke;
		float torn = step(0.42, vnoise(wp.xz * 0.9 + 1.3));                 // 뜯겨 나간 자리 = 빈 홈
		float al = max(max(s1.x, s2.x), s3.x) * has;
		vec2 slope = (bf / max(r, 0.01)) * (s1.y + s2.y) * has + (abs(bf.x) < abs(bf.y) ? vec2(1.0, 0.0) : vec2(0.0, 1.0)) * s3.y * has;
		float alloy = al * torn;
		float hollow = al * (1.0 - torn);
		col = mix(col, vec3(0.02, 0.018, 0.016), max(gap * 0.9, hollow * 0.85));
		col = mix(col, alloy_col * (0.42 + 0.3 * vnoise(wp.xz * 7.0)), alloy);
		metal = alloy * 0.55;
		rough = mix(0.62 + g * 0.3 + dirt * 0.3, 0.42, alloy);
		vec2 nq = sn.xy * 0.55 * (1.0 - alloy) + tilt * 0.07 + bev * 0.75 + slope * mix(-0.5, 0.8, torn);
		vec3 wn = normalize(vec3((nq.x + nq.y) * 0.70711, 1.0, (nq.y - nq.x) * 0.70711));
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
		a = 1.0;
	} else {
		// (12-23) 틈을 고르게 채운 자줏빛 줄은 네온 선으로 보였다 → 폭이 들쭉날쭉한 깊은 틈으로. 벌어진 입술이 빛을 받고, 불씨 같은 자줏빛은
		// 틈 바닥에 드문드문 끼어 있다. 바닥 위로는 번지지 않는다.
		vec2 k = cracks(wp.xz);
		float spread = smoothstep(0.42, 0.62, vnoise(wp.xz * 0.06 + 7.7));     // 금이 간 자리(약 절반)
		float seep = smoothstep(0.68, 0.84, vnoise(wp.xz * 0.22 + 2.9));       // 그중 속이 살아 있는 곳
		float grain = smoothstep(0.52, 0.8, vnoise(wp.xz * 5.3)) * smoothstep(0.35, 0.7, vnoise(wp.xz * 1.4 + 3.1));
		float lip = smoothstep(0.1, 0.5, k.y) * (1.0 - smoothstep(0.02, 0.5, k.x));
		vec3 rock = texture(slab_tex, wp.xz * 0.32).rgb * vec3(0.4, 0.36, 0.4);
		col = mix(rock, vec3(0.004, 0.003, 0.005), smoothstep(0.05, 0.6, k.x));
		vec2 tilt = vec2(dFdx(k.y), dFdy(k.y));
		NORMAL = normalize(NORMAL + vec3(-tilt * 9.0, 0.0) * lip);
		rough = 0.92;
		emit = rift_col * energy * 0.5 * seep * grain * smoothstep(0.55, 1.0, k.x);
		a = max(smoothstep(0.05, 0.5, k.x), lip * 0.85) * spread;
	}
	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = emit;
	ALPHA = clamp(a * walk, 0.0, 1.0);
}
