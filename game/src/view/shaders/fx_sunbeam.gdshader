// 구름 틈 볕(광휘의 비): 원통 겉이 안 읽히게 테두리·바닥을 넓게 지우고, 안에서 결이 갈라진 빛살만 남긴다.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0, 0.76, 0.42);
uniform float strength = 0.3;
uniform float clock = 0.0;
uniform float seed = 0.0;
uniform sampler3D noise3 : filter_linear, repeat_enable;
varying float high;

void vertex() {
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float x = UV.x * 6.0;
	float ray = textureLod(noise3, vec3(x, seed + clock * 0.06, UV.y * 0.12), 0.0).g;
	float fine = textureLod(noise3, vec3(x * 2.7, seed - clock * 0.09, UV.y * 0.2), 0.0).r;
	float rays = smoothstep(0.36, 0.78, ray * 0.65 + fine * 0.35);
	float dust = textureLod(noise3, vec3(x * 0.5, UV.y * 2.2 - clock * 0.1, seed), 0.0).b;
	float vert = smoothstep(0.15, 2.6, high) * (1.0 - smoothstep(4.0, 11.0, high));
	float near = smoothstep(12.0, 20.0, -VERTEX.z);
	ALBEDO = fx_space(tint * strength * pow(abs(face), 2.6) * vert * near * (0.12 + 1.5 * rays) * (0.6 + 0.8 * dust));
}
