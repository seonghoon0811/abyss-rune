// 별과 별을 잇는 별가루 흐름: 곧은 줄이 아니라 성긴 알갱이가 한 별에서 다음 별로 흘러간다. 원통 겉에 알갱이만 남기고 나머지는 비운다.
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

void vertex() {
	v_len = length(MODEL_MATRIX[1].xyz);
	v_m = (VERTEX.y + 0.5) * v_len;
	v_id = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.61);
	float s = v_m / max(v_len, 0.01);
	float sag = sin(s * 3.14159);
	vec3 n = textureLod(noise3, vec3(v_m * 0.11 - clock * 0.12, v_id, clock * 0.07), 0.0).rgb - 0.5;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + (n * vec3(0.9, 0.5, 0.9) + vec3(0.0, -0.35, 0.0)) * sag;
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
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float ends = smoothstep(0.0, 0.5, v_m) * smoothstep(0.0, 0.5, v_len - v_m);
	vec3 c = vec3(1.0, 0.84, 0.56) * sum * (0.75 + 1.6 * flash) + vec3(1.0, 0.58, 0.24) * smoothstep(0.4, 0.8, veil) * face * (0.03 + 0.5 * flash);
	ALBEDO = fx_space(c * ends * gain);
}
