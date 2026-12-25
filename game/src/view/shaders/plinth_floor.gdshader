// 기단의 바닥 여섯 칸(g1.3.661): 가운데를 축으로 60도씩 나뉜 홈과, 칸마다 한 왕국의 색으로 새긴 룬.
// 판정이 아니라 자리를 알려 주는 그림이다(판정 예고는 telegraph). 다음에 터질 칸의 룬이 먼저 밝아지고, 터진 칸은 식는다.
// 테두리의 살깃은 고리가 도는 쪽으로 흐른다.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, unshaded;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform float reach = 15.0;
uniform float turn = 1.0;          // 도는 쪽(+ = 위에서 보아 시계 반대쪽)
uniform float flow = 0.0;          // 흐른 각(라디안)
uniform float wake = 0.0;          // 0 꺼짐 ~ 1 싸움
uniform vec3 six[6] : source_color;
uniform float lit[6];              // 0 식음 · 0.3 쉼 · 1 다음 칸

varying vec2 lp;

void vertex() {
	lp = VERTEX.xz * reach;
	VERTEX = vec3(lp.x, 0.0, lp.y);
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * v;
	vec4 near = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - 0.10 / max(length(v.xyz), 0.5)), 1.0);
	POSITION.z = near.z / near.w * POSITION.w;
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 e = b - a;
	return length(p - a - e * clamp(dot(p - a, e) / dot(e, e), 0.0, 1.0));
}

// 여섯 룬: 세로 획 하나에 가지가 다르게 붙는다(칸 가운데가 원점, 바깥이 위)
float rune(vec2 p, int k) {
	float d = seg(p, vec2(0.0, -1.1), vec2(0.0, 1.1));
	if (k == 0) {
		d = min(d, seg(p, vec2(0.0, 1.1), vec2(0.62, 0.45)));
		d = min(d, seg(p, vec2(0.0, 0.35), vec2(0.62, -0.30)));
	} else if (k == 1) {
		d = min(d, seg(p, vec2(-0.6, 0.55), vec2(0.0, 0.0)));
		d = min(d, seg(p, vec2(0.6, 0.55), vec2(0.0, 0.0)));
	} else if (k == 2) {
		d = min(d, seg(p, vec2(0.0, 1.1), vec2(-0.55, 0.4)));
		d = min(d, seg(p, vec2(-0.55, 0.4), vec2(0.0, -0.2)));
	} else if (k == 3) {
		d = min(d, seg(p, vec2(-0.6, -0.5), vec2(0.6, 0.5)));
	} else if (k == 4) {
		d = min(d, seg(p, vec2(0.0, 0.2), vec2(0.6, -0.5)));
		d = min(d, seg(p, vec2(0.0, 0.2), vec2(-0.6, -0.5)));
	} else {
		d = min(d, seg(p, vec2(-0.55, 1.0), vec2(0.55, 0.4)));
		d = min(d, seg(p, vec2(-0.55, -0.4), vec2(0.55, -1.0)));
	}
	return d;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 정으로 판 홈: x = 깎인 자리(어둡다), y = 바닥에 고인 빛(가운데 가는 심과 벽에 번진 빛), 너비와 빛이 고르지 않다
vec2 carve(float d, float w, vec2 p) {
	float n = noise(p * 5.0);
	w *= 0.72 + 0.55 * noise(p * 2.3 + 7.0);
	float bed = 1.0 - smoothstep(w * 0.78, w, d);
	float pool = exp(-pow(d / w * 2.6, 2.0)) * (0.35 + 0.95 * n) + 0.20 * bed * (1.0 - smoothstep(0.0, w, d));
	return vec2(bed, pool);
}

void fragment() {
	float r = length(lp);
	float a = atan(lp.y, lp.x);
	float s = fract(a / TAU + 1.0) * 6.0;      // 0번 칸은 +x부터 시계쪽(게임의 각)
	int k = min(int(floor(s)), 5);
	float mid = (float(k) + 0.5) * TAU / 6.0;
	vec3 col = mix(six[k], vec3(0.80, 0.84, 0.95), 0.22);
	float on = lit[k];
	vec2 dir = vec2(cos(mid), sin(mid));
	vec2 q = vec2(dot(lp, vec2(-dir.y, dir.x)), dot(lp, dir) - 6.6) / 1.15;
	vec2 mark = carve(rune(q, k) * 1.15, 0.17, lp);
	float to_line = abs(s - round(s)) / 6.0 * TAU * r;                // 칸 사이 홈까지(m)
	float span = smoothstep(2.0, 2.2, r) * (1.0 - smoothstep(reach - 0.8, reach - 0.7, r));
	vec2 spoke = carve(to_line, 0.11, lp) * span;
	vec2 rim = max(carve(abs(r - (reach - 0.55)), 0.12, lp), carve(abs(r - 2.0), 0.10, lp));
	float ph = fract((a * turn + flow) / TAU * 48.0);                 // 살깃: 도는 쪽으로 흐른다
	float w = (r - (reach - 1.15)) / 0.32;
	vec2 chev = carve(abs(ph - 0.35 - abs(w) * 0.22) * TAU / 48.0 * r, 0.14, lp) * step(abs(w), 1.0);
	float edge = 1.0 - smoothstep(reach - 0.4, reach - 0.3, r);
	vec3 pearl = vec3(0.80, 0.84, 0.95);
	vec3 glow = (col * mark.y * (0.16 + 2.4 * on) + pearl * mark.y * max(on - 0.6, 0.0) * 1.2) + pearl * (spoke.y * 0.30 + rim.y * 0.45 + chev.y * 0.6);
	float bed = max(max(mark.x, spoke.x), max(rim.x, chev.x));
	ALBEDO = fx_space(glow * wake);
	ALPHA = bed * edge * mix(0.55, 0.94, wake);
}
