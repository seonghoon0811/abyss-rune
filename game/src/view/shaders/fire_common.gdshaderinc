// 불 묶음 공통(g1.3.78) — fire.gdshader(더하기: 잿불·대장간·룬 금빛·뒤틀린 자줏빛) · fire_dark.gdshader(대심연 검은 불)가 같이 쓴다.
// 연소 유체 시뮬레이션으로 구운 64장 불꽃 묶음(tools/fx/fire_sim.py — 온도·부력·소용돌이·식힘)을 카메라를 보는 판에 넘겨 그린다.
// 디아블로4·POE2의 불과 같은 방식(시뮬레이션 묶음 + 판 여러 겹 + 불빛·불티·연기). 판 하나 = 불 하나(지도 MultiMesh로도 그린다).
// - 판 아래 가운데가 불 밑(MODEL_MATRIX 원점 — MultiMesh면 그 개체). 판은 카메라를 보고, 높이는 내려다본 만큼(0.8) 줄여
//   실제 불 높이로 읽히게. 가로 크기 = MODEL_MATRIX x축 길이, 세로 = y축 길이.
// - 판마다 시작 장·좌우 뒤집기·빠르기를 자리로 정한다 → 여러 장이 겹치면 덤불처럼 타는 큰 불, 촛불 여럿이 따로 떤다.
// - 색은 온도 띠 넷(c_lo → c_mid → c_hi → c_core)으로 칠한다 — 빛 색만(아트 규칙 0-6). 적 공격 색(#d8344c)은 안 쓴다.
// - halo = 1: 묶음 대신 불 둘레 옅은 빛무리(가운데 기준 둥근 판, 불빛처럼 일렁임).
// - 고급 그래픽(Forward+)에서는 깊이로 장작·땅에 닿는 곳을 부드럽게 지운다(부드러운 입자).

uniform sampler2D flip : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float grid = 8.0;
uniform float fps = 24.0;
uniform float speed = 1.0;
uniform float gain = 1.0;
uniform vec3 c_lo = vec3(1.0, 0.24, 0.03);
uniform vec3 c_mid = vec3(1.0, 0.52, 0.11);
uniform vec3 c_hi = vec3(1.0, 0.76, 0.36);
uniform vec3 c_core = vec3(1.0, 0.9, 0.7);
uniform float halo = 0.0;
uniform float soft_m = 0.3;
uniform float base_fade = 0.1;   // 판 아랫단 지우는 몫(장작 속 0.1, 균열·구덩이에서 솟는 불 0.3 — 판 밑 곧은 선이 안 보이게)
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#endif

#include "res://src/view/shaders/hash.gdshaderinc"
#include "res://src/view/shaders/add_space.gdshaderinc"

varying float v_off;
varying float v_flip;
varying float v_spd;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = halo > 0.5 ? sx : length(MODEL_MATRIX[1].xyz) * 0.8;
	float pv = halo > 0.5 ? 0.0 : 0.5;
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 up = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 w = base + right * VERTEX.x * sx + up * (VERTEX.y + pv) * sy;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	float h = hash21(floor(base.xz * 37.0 + base.y * 11.0) + vec2(3.1, 7.7));
	float h2 = hash21(floor(base.xz * 53.0 + base.y * 17.0) + vec2(11.3, 1.9));
	v_off = h * grid * grid;
	v_flip = h2 < 0.5 ? -1.0 : 1.0;
	v_spd = 0.88 + 0.26 * fract(h * 7.31);
}

float cell(float f, vec2 r) {
	vec2 o = vec2(mod(f, grid), floor(f / grid));
	return texture(flip, (r + o) / grid).r;
}

// 묶음 온도(0~1). 판 아랫단(장작 속)은 서서히 — 판 밑 곧은 선이 안 보이게
float fire_temp(vec2 uv0) {
	vec2 uv = uv0;
	uv.x = v_flip < 0.0 ? 1.0 - uv.x : uv.x;
	uv = clamp(uv, vec2(0.004), vec2(0.996));
	float n = grid * grid;
	float fr = mod(TIME * fps * speed * v_spd + v_off, n);
	float f0 = floor(fr);
	float s = mix(cell(f0, uv), cell(mod(f0 + 1.0, n), uv), fr - f0);
	return s * s * smoothstep(0.0, base_fade, 1.0 - uv0.y);
}

vec3 ramp(float t) {
	vec3 c = mix(c_lo * 0.3, c_lo, smoothstep(0.04, 0.3, t));
	c = mix(c, c_mid, smoothstep(0.3, 0.55, t));
	c = mix(c, c_hi, smoothstep(0.55, 0.8, t));
	return mix(c, c_core, smoothstep(0.8, 1.0, t));
}

// 빛무리 세기(가운데 1 → 가장자리 0)와 일렁임(불빛처럼 몇 겹 사인 — 판마다 다르게)
float halo_glow(vec2 uv) {
	float d = length(uv - 0.5) * 2.0;
	// 가장자리에서 기울기까지 0으로(g1.3.494): 옛 끝(0.75~1.0에서 뚝)은 가벼운 그리기에서 횃불 둘레에 둥근 주황 원판으로 보였다
	float e = max(1.0 - d * d, 0.0);
	float g = exp(-d * d * 3.2) * e * e;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	g *= g;   // 이 그리기는 빛을 화면 색으로 더해 옅은 둘레가 부풀어 보인다
#endif
	float ph = v_off * 0.37;
	float fl = 0.82 + 0.1 * sin(TIME * 8.3 + ph) + 0.06 * sin(TIME * 13.7 + ph * 2.1) + 0.05 * sin(TIME * 3.1 + ph * 0.6);
	return g * fl;
}

// 고급 그래픽: 뒤 물체(장작·땅)에 닿는 곳을 부드럽게
float soft_fade(vec2 screen_uv, vec3 vtx, mat4 inv_proj) {
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	float depth = texture(depth_tex, screen_uv).r;
	vec4 vw = inv_proj * vec4(screen_uv * 2.0 - 1.0, depth, 1.0);
	float scene_z = -vw.z / vw.w;
	return clamp((scene_z + vtx.z) / soft_m, 0.0, 1.0);
#else
	return 1.0;
#endif
}
