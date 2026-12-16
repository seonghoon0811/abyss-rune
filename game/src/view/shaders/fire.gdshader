shader_type spatial;
// 불꽃: 세로로 선 판 하나(카메라 쪽으로 Y축만 돈다)에 위로 흐르는 잡음으로 불 혀·불똥을 그린다.
// 판 아래 62%가 불 몸통, 위쪽은 불똥만. 더하기 섞기라 겹쳐도 어두워지지 않는다.
// 색은 빛 색(아트 규칙: 색은 빛에만) — 주황·노랑·흰빛, 적 공격 색(#d8344c)은 쓰지 않는다.
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float speed = 1.0;
uniform float sparks = 1.0;
uniform float gain = 1.0;   // 큰 불(혀 여러 장이 겹침)은 낮춰 하얗게 타지 않게

varying float v_seed;

void vertex() {
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
	vec3 fwd = normalize(cross(side, up));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side * length(MODEL_MATRIX[0].xyz), 0.0),
			vec4(up * length(MODEL_MATRIX[1].xyz), 0.0), vec4(fwd, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	v_seed = fract(MODEL_MATRIX[3].x * 0.731 + MODEL_MATRIX[3].z * 0.377) * 37.0;
}

#include "res://src/view/shaders/hash.gdshaderinc"

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.5 * vnoise(p);
	v += 0.25 * vnoise(p * 2.03 + 7.1);
	v += 0.125 * vnoise(p * 4.01 + 3.7);
	return v / 0.875;
}

vec3 ramp(float t) {
	vec3 ember = vec3(0.45, 0.12, 0.03);
	vec3 orange = vec3(1.0, 0.42, 0.08);
	vec3 yellow = vec3(1.0, 0.76, 0.32);
	vec3 core = vec3(1.0, 0.86, 0.6);
	vec3 c = mix(ember, orange, smoothstep(0.0, 0.35, t));
	c = mix(c, yellow, smoothstep(0.35, 0.7, t));
	return mix(c, core, smoothstep(0.7, 1.0, t));
}

void fragment() {
	float t = TIME * speed;
	// y: 판 아래 0 → 위 1, x: 가운데 0
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float body = p.y / 0.62;
	// 위로 흐르는 잡음 두 겹(빠른 잔물결 + 느린 큰 흔들림)
	float n = fbm(vec2(p.x * 4.0 + v_seed, p.y * 3.2 - t * 1.9));
	float sway = (vnoise(vec2(v_seed, t * 0.7 + p.y * 1.5)) - 0.5) * 0.18 * body;
	float px = p.x + sway + (n - 0.5) * 0.22 * body;
	// 물방울 모양: 아래가 둥글고 위로 갈수록 가늘어지는 폭
	float w = 0.36 * pow(max(1.0 - body, 0.0), 0.75) * smoothstep(-0.02, 0.16, body);
	float side = 1.0 - smoothstep(w * 0.35, w, abs(px));
	float top = 1.0 - smoothstep(0.45, 1.0, body + (n - 0.5) * 0.55);
	float flame = side * top;
	float heat = clamp(flame * (0.55 + n * 0.75) * (1.15 - body * 0.5), 0.0, 1.0);
	vec3 col = ramp(heat) * heat * 1.3;   // 1.7이면 위에서 볼 때 흰 삼각형으로 탄다

	// 불똥: 위로 오르며 흔들리는 작은 점(칸마다 하나), 오를수록 사그라든다
	float spark = 0.0;
	if (sparks > 0.0) {
		vec2 g = vec2(p.x * 7.0, p.y * 6.0 - t * 1.4);
		vec2 cell = floor(g);
		float h = hash21(cell + vec2(floor(v_seed * 7.0) * 13.0, 0.0));
		vec2 c = vec2(0.5 + (h - 0.5) * 0.7 + sin(t * 3.0 + h * 20.0) * 0.12, fract(h * 13.7));
		float d = length(fract(g) - c);
		float life = smoothstep(0.25, 0.5, p.y) * (1.0 - smoothstep(0.75, 1.0, p.y));
		spark = step(0.72, h) * (1.0 - smoothstep(0.03, 0.09, d)) * life * sparks;
		spark *= 1.0 - smoothstep(0.18, 0.5, abs(p.x));
	}
	col += vec3(1.0, 0.62, 0.22) * spark * 1.6;
	// 더하기 섞기: 밝기를 미리 곱해 두고 ALPHA는 1(안 쓰는 곳은 0을 더함)
	ALBEDO = col * gain;
	ALPHA = 1.0;
}
