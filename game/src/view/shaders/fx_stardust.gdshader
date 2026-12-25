// 별과 별 사이를 달리는 별똥별: 늘 이어진 점선이 아니라 불씨 꼬리를 끈 덩이 하나가 한 별에서 다음 별로 건너간다. 원통 겉에 알갱이만 남기고 나머지는 비운다.
// 메시: 원통(높이 1, y축 = 흐르는 쪽). 개체 크기의 y = 길이 m.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform float gain = 1.0;
uniform float flash = 0.0;   // 별이 터질 때 줄 전체가 번쩍
varying float v_m;
varying float v_len;
varying float v_id;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float star_head(float len, float id) {   // 별에 닿은 뒤 한동안 쉬었다가 다음 것이 떠난다
	float run = len + 14.0;
	return fract(clock * 8.0 / run + id * 7.3) * run;
}

void vertex() {
	v_len = length(MODEL_MATRIX[1].xyz);
	v_m = (VERTEX.y + 0.5) * v_len;
	v_id = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.61);
	float s = v_m / max(v_len, 0.01);
	float sag = sin(s * 3.14159);
	vec3 n = textureLod(noise3, vec3(v_m * 0.11 - clock * 0.12, v_id, clock * 0.07), 0.0).rgb - 0.5;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + (n * vec3(0.9, 0.5, 0.9) + vec3(0.0, -0.35, 0.0)) * sag;
	float back = star_head(v_len, v_id) - v_m;   // 머리는 둥글고 꼬리로 갈수록 뾰족하게
	float thick = max(pow(clamp(1.0 - back / 3.4, 0.0, 1.0), 1.6) * smoothstep(-0.18, 0.12, back), 0.35 * flash);
	vec3 axis = (MODEL_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0)).xyz + (w - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	w = mix(axis, w, thick);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	float sum = 0.0;
	for (int k = 0; k < 3; k++) {   // 크기·빠르기가 다른 알갱이 세 겹
		float fk = float(k);
		vec2 cell = vec2((v_m - clock * (2.2 + 1.7 * fk)) * (3.0 + 2.5 * fk), UV.x * (3.0 + fk * 2.0));
		vec2 id = floor(cell);
		float r = h21(id + vec2(v_id * 71.0, fk * 13.0));
		vec2 c = fract(cell) - 0.5 - (vec2(h21(id + 3.1), h21(id + 7.7)) - 0.5) * 0.5;
		sum += step(0.86, r) * smoothstep(0.34, 0.0, length(c)) * (0.5 + 1.8 * pow(abs(h21(id + 9.2)), 4.0));
	}
	float veil = textureLod(noise3, vec3(v_m * 0.2 - clock * 0.4, UV.x * 0.3, v_id), 0.0).g;
	float fray = textureLod(noise3, vec3(v_m * 0.55 - clock * 3.4, UV.x * 0.6 + v_id, clock * 0.5), 0.0).r * 0.65 + textureLod(noise3, vec3(v_m * 1.7 - clock * 9.0, UV.x * 1.3, v_id), 0.0).g * 0.35;   // 매끈한 막대가 아니라 뜯기며 타는 꼬리
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float ends = smoothstep(0.0, 0.5, v_m) * smoothstep(0.0, 0.5, v_len - v_m);
	float back = star_head(v_len, v_id) - v_m;
	float tail = smoothstep(3.4, 0.0, back) * smoothstep(-0.18, 0.05, back);
	float hot = tail * tail * tail;
	float lit = max(tail, 0.75 * flash);
	vec3 c = vec3(1.0, 0.5, 0.16) * sum * lit * 0.9
		+ mix(vec3(1.0, 0.26, 0.04), vec3(1.0, 0.5, 0.15), hot) * smoothstep(0.42, 0.68, fray + 0.16 * hot) * smoothstep(0.1, 0.9, face) * 1.3 * (hot * 0.42 + tail * 0.2 + 0.3 * flash);
	ALBEDO = fx_space(c * ends * gain);
}
