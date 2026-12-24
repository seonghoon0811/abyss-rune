// 도깨비불(CannonFx 혼불 유도포): 늘 화면을 보는 불꽃 하나. 해골처럼 꺼진 두 눈과 벌어진 입이 불결에 일그러진다. 속은 창백한 푸른 불, 꼬리는 보랏빛.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform float seed = 0.0;
uniform float gain = 1.0;
uniform float cry = 0.0;            // 울부짖는 정도(입이 벌어진다)
uniform vec2 trail = vec2(0.0, 1.0);   // 화면에서 꼬리가 끌리는 쪽

void vertex() {
	float k = length(MODEL_MATRIX[0].xyz);
	mat4 m = mat4(INV_VIEW_MATRIX[0] * k, INV_VIEW_MATRIX[1] * k, INV_VIEW_MATRIX[2] * k, MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

float blob(vec2 p, vec2 c, vec2 r) {
	return length((p - c) / r);
}

void fragment() {
	vec2 q = (UV - 0.5) * vec2(2.0, -2.0);
	vec2 up = normalize(trail + vec2(0.0001, 0.0));
	vec2 p = vec2(dot(q, vec2(up.y, -up.x)), dot(q, up));          // p.y = 꼬리 쪽
	vec2 w = textureLod(noise3, vec3(p * 0.55 + vec2(0.0, -clock * 0.9), seed + clock * 0.12), 0.0).rg - 0.5;
	vec2 f = textureLod(noise3, vec3(p * 1.7 + vec2(0.0, -clock * 1.6), seed), 0.0).rg - 0.5;
	float t = clamp((p.y + 0.45) / 1.4, 0.0, 1.0);
	vec2 s = p + (w * 0.55 + f * 0.22) * (0.12 + 1.1 * t);
	float head = 1.0 - length((s - vec2(0.0, -0.42)) / vec2(0.40, 0.42));
	float width = 0.36 * (1.0 - t) * (1.0 - t * 0.4);
	float tail = s.y > -0.42 ? (width - abs(s.x)) * 2.6 : -1.0;   // 0으로 두면 네모 판 가장자리에 점이 흩뿌려진다
	float body = max(head, tail - smoothstep(0.75, 1.0, t));
	float on = smoothstep(0.0, 0.20, body + f.r * 0.30);
	// 얼굴: 화면 기준으로 바로 선다
	vec2 g = q - (-up * 0.42) + w * 0.13;
	float eyes = min(blob(vec2(abs(g.x), g.y), vec2(0.145, 0.06), vec2(0.088, 0.115)), 9.0);
	float mouth = blob(g, vec2(0.0, -0.19 - 0.05 * cry), vec2(0.085 + 0.03 * cry, 0.07 + 0.11 * cry));
	float nose = blob(g, vec2(0.0, -0.045), vec2(0.028, 0.045));
	float hole = 1.0 - smoothstep(0.75, 1.15, min(min(eyes, mouth), nose));
	float hot = smoothstep(0.1, 0.75, body + f.g * 0.4);
	vec3 c = mix(vec3(0.16, 0.08, 0.62), vec3(0.10, 0.46, 1.15), smoothstep(0.0, 0.4, body) * (1.0 - t * 0.7));
	c = mix(c, vec3(0.75, 1.35, 1.75), hot * hot * (1.0 - t));
	c = mix(c, vec3(0.006, 0.012, 0.05), hole * 0.94);
	float a = on * gain;
	ALBEDO = fx_space(c * (0.8 + 0.5 * cry)) * a;
	ALPHA = a * mix(0.55, 0.95, max(hole, hot));
}
