// 떠도는 불회오리(기술 변화 「떠도는 불회오리」): 깔때기 껍질 두 겹에 비스듬히 감겨 오르는 불 결을 흘린다.
// 심(노랑) → 겉(주황) → 식은 결(검붉음), 결 사이는 뚫려 뒤가 보인다. UV.x = 둘레, UV.y = 아래 0 → 위 1.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float clock = 0.0;
uniform float spin = 1.6;
uniform float grow : hint_range(0.0, 1.0) = 1.0;
uniform float gain = 1.0;
uniform float flow = 0.75;   // 결이 위(앞)로 흐르는 빠르기
uniform float sway = 0.22;   // 휘청임
uniform vec3 hot = vec3(3.6, 1.9, 0.55);
uniform vec3 mid = vec3(1.9, 0.52, 0.07);
uniform vec3 cool = vec3(0.42, 0.05, 0.008);

void vertex() {
	float h = UV.y;
	float a = clock * 2.3;
	// 기둥이 휘청인다: 위로 갈수록 크게
	VERTEX.xz += vec2(sin(a + h * 3.1), cos(a * 0.8 + h * 2.4)) * sway * h * h;
	VERTEX.xz *= mix(0.2, 1.0, grow);
	VERTEX.y *= grow;
}

void fragment() {
	float h = UV.y;
	vec2 p = vec2(UV.x * 2.0 + h * 1.5 - clock * spin, h * 0.9 - clock * flow);
	float n = texture(noise, p).r * 0.62 + texture(noise, p * vec2(2.0, 2.3) + vec2(0.31, -clock * flow * 0.8)).r * 0.38;
	float v = smoothstep(0.34 + 0.3 * h * h, 0.78, n);
	float edge = smoothstep(0.0, 0.07, h) * (1.0 - smoothstep(0.62, 1.0, h));
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	v *= edge * mix(1.0, 0.55, face);
	vec3 c = mix(cool, mid, smoothstep(0.05, 0.45, v));
	c = mix(c, hot, smoothstep(0.5, 0.95, v) * (1.0 - 0.6 * h));
	ALBEDO = fx_space(c * v * gain);
	ALPHA = clamp(v * 0.55 * gain, 0.0, 0.8);
}
