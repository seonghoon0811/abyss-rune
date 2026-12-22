// 빛길: 땅에 판 룬 홈에 등불 빛이 흘러든다. UV.x = 길 위 거리(m), UV.y = 가로(0~1).
// 홈 = 가운데 끊긴 굵은 획 + 1.6m마다 룬 갈래. 앞머리는 밝고 지나간 자리는 숯불처럼 남았다가 꺼진다.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float t = 0.0;      // 0 → 1
uniform float len = 24.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float x = UV.x;
	float n = noise(vec2(x * 2.3, UV.y * 5.0));
	float y = (UV.y - 0.5) * 1.1 + (noise(vec2(x * 0.9, 3.0)) - 0.5) * 0.16;
	float cell = floor(x / 1.6);
	float cx = fract(x / 1.6) * 1.6;
	float gap = smoothstep(0.0, 0.07, cx) * smoothstep(1.42, 1.34, cx);         // 획 사이 끊김
	float groove = smoothstep(0.05 + 0.03 * n, 0.015, abs(y)) * gap;
	float side = hash(vec2(cell, 7.0)) > 0.5 ? 1.0 : -1.0;
	float by = y * side;
	float bx = cx - (0.45 + 0.4 * hash(vec2(cell, 2.0)));
	float reach = 0.14 + 0.16 * hash(vec2(cell, 5.0));
	float lean = 0.3 + 0.9 * hash(vec2(cell, 9.0));
	float branch = smoothstep(0.045, 0.015, abs(bx - by * lean)) * step(0.0, by) * smoothstep(reach + 0.04, reach, by) * step(0.35, hash(vec2(cell, 11.0)));
	float shape = max(groove, branch) * smoothstep(0.12, 0.6, n);
	float glow = exp(-y * y * 26.0) * 0.17 * (0.5 + n) * smoothstep(0.55, 0.3, abs(y));
	float head = t / 0.36 * (len + 3.0);                                       // 2.2초에 끝까지 닿는다
	float behind = head - x;
	float on = smoothstep(0.0, 1.0, behind);
	float hot = exp(-max(behind, 0.0) * 0.55) * on;
	float fade = 1.0 - smoothstep(0.55 + 0.25 * x / len * 0.6, 1.0, t);
	float ends = smoothstep(0.0, 1.2, x) * smoothstep(0.0, 4.0, len - x);
	vec3 ember = vec3(1.0, 0.34, 0.07);
	vec3 col = mix(ember, vec3(1.0, 0.86, 0.6), hot) * (shape * (0.6 + 1.8 * hot) + glow * (0.7 + 1.3 * hot));
	ALBEDO = col * on * fade * ends;
}
