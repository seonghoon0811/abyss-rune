// 지하 바닥 룬 무늬(g1.3.62 → g1.3.85 다시) — 걷는 곳에만 깔리는 얇은 덧판(MapView._build_floor_runes).
// kind 0 = 가라앉은 룬 공방(아트 규칙 0-7 「이음매 없는 검은 석재 + 흰빛 합금, 정밀한 기하, 회로처럼 새긴 룬 홈」 · 시안 d03b·h04b):
//          4.2m 큰 판마다 테두리에 박은 합금 줄 + 안쪽으로 판 겹줄 홈, 판 일부에 고리·마름모 눈·네 갈래 살(정밀 상감).
//          합금은 빛을 받는 금속(빛나지 않음), 군데군데 닳아 빠져 빈 홈만 남는다. 살아 있는 도관은 드물게(약 1할)
//          흰빛 금색으로 천천히 숨 쉰다. g1.3.84까지의 주황 격자 + 끝 동그라미(성냥개비·전자 회로판)는 뺐다.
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

const float TILE = 4.2;

// x = 합금 줄(테두리·상감), y = 판 홈(겹줄), z = 살아 있을 수 있는 상감 줄(고리·눈·살)
vec3 inlay(vec2 x) {
	vec2 g = x / TILE;
	vec2 id = floor(g);
	vec2 f = (fract(g) - 0.5) * TILE;            // 판 가운데 기준(m)
	float db = TILE * 0.5 - max(abs(f.x), abs(f.y));   // 판 테두리까지(m)
	float seam = band(db, 0.036);
	float groove = band(db - 0.17, 0.022);
	float r = length(f);
	float dia = abs(f.x) + abs(f.y);
	float ax = min(abs(f.x), abs(f.y));
	float hsh = h21(id + vec2(7.0, 3.0));
	float motif = 0.0;
	if (hsh < 0.4) {
		// 고리 + 마름모 눈 + 고리에서 테두리 홈까지 네 갈래 살(R02와 같은 문법의 고대 판)
		motif = max(band(r - 1.15, 0.03), band(dia - 0.4, 0.028));
		motif = max(motif, band(ax, 0.03) * step(1.15, r) * step(0.2, db));
		groove = max(groove, band(r - 1.32, 0.02));
	} else if (hsh < 0.65) {
		// 겹마름모(판을 45° 돌린 정밀 상감)
		motif = max(band(dia - 1.45, 0.03), band(dia - 1.22, 0.022));
	}
	return vec3(max(seam, motif), groove, motif);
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
	float core = 1.0 - smoothstep(0.0015, 0.005 + wob * 0.15, e);   // 칸 단위(5m) — 틈 너비 약 3~5cm
	float halo = 1.0 - smoothstep(0.008, 0.035 + wob * 0.5, e);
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
		vec3 c = inlay(wp.xz);
		float worn = step(0.5, vnoise(wp.xz * 0.8 + 1.3)) * step(0.58, vnoise(wp.xz * 0.11 + 4.4));          // 합금이 빠진 자리 = 빈 홈
		float alloy = c.x * worn;
		float empty = max(c.x * (1.0 - worn), c.y);
		float alive = smoothstep(0.7, 0.78, vnoise(wp.xz * 0.06 + 3.1));   // 살아 있는 도관(약 1할)
		float pulse = 0.6 + 0.4 * sin(TIME * 1.1 - dot(wp.xz, vec2(0.35, 0.2)));
		float live = c.z * worn * alive;
		col = mix(vec3(0.015, 0.014, 0.013), alloy_col, alloy);
		metal = alloy * 0.7;
		rough = mix(0.85, 0.38, alloy);
		emit = live_col * energy * pulse * live;
		a = max(alloy * 0.6, empty * 0.55);
	} else {
		vec2 k = cracks(wp.xz);
		float spread = smoothstep(0.42, 0.62, vnoise(wp.xz * 0.06 + 7.7));     // 금이 간 자리(약 절반)
		float seep = smoothstep(0.66, 0.8, vnoise(wp.xz * 0.22 + 2.9));       // 그중 빛이 새는 곳(약 1할)
		float breath = 0.55 + 0.45 * sin(TIME * 0.8 + vnoise(wp.xz * 0.3) * 6.28);
		col = mix(vec3(0.03, 0.022, 0.03), vec3(0.006, 0.004, 0.007), k.x);   // 그을린 둘레 → 검은 틈
		emit = rift_col * energy * breath * seep * (k.x * 0.8 + k.y * 0.35);
		a = max(k.x * 0.9, k.y * 0.5) * spread;
	}
	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = emit;
	ALPHA = clamp(a * walk, 0.0, 1.0);
}
