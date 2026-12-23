// 땅에 뻗는 달아오른 금(BoomFx): 가운데에서 끝까지 차례로 갈라지고, 식으면 검은 틈으로 남는다.
// 개체 변환: 원점 = 가운데, x축 = 반지름 m(방향 = 돌림), y축 = (태어난 때, 뻗는 데 걸리는 초, 수명), z축 = (칸 0~3, 밝기, 0)
// COLOR.rgb = 불빛 빛깔(가장 큰 값 1), a = 식는 빠르기
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform sampler2D web : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
varying flat vec3 v_l;
varying flat vec3 v_k;
varying flat vec4 v_c;
varying vec3 v_w;

void vertex() {
	vec3 ax = MODEL_MATRIX[0].xyz;
	v_l = MODEL_MATRIX[1].xyz;
	v_k = MODEL_MATRIX[2].xyz;
	v_c = COLOR;
	float age = clock - v_l.x;
	float on = age >= 0.0 && age < v_l.z ? 1.0 : 0.0;
	vec3 w = MODEL_MATRIX[3].xyz + (ax * VERTEX.x + vec3(-ax.z, 0.0, ax.x) * VERTEX.z) * on;
	v_w = w;
	vec3 pv = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	VERTEX = pv - normalize(pv) * 0.22;      // 돌길·풀 밑에 묻히지 않게 눈 쪽으로 한 뼘
}

void fragment() {
	float age = clock - v_l.x;
	vec2 u = clamp(UV, vec2(0.004), vec2(0.996));
	vec3 s = texture(web, (u + vec2(mod(v_k.x, 2.0), floor(v_k.x * 0.5))) * 0.5).rgb;
	float gone = age / max(v_l.y, 0.001);
	float since = (gone * 1.05 - s.g);                       // 금이 이 자리에 닿은 뒤
	float open = smoothstep(0.0, 0.05, since);
	float tip = open * exp(-max(since, 0.0) * 7.0);          // 뻗어 나가는 끝이 가장 밝다
	float late = max(age - s.g * v_l.y, 0.0);
	float n = textureLod(noise3, v_w * 0.16 + vec3(0.0, clock * 0.03, 0.0), 0.0).r;
	float n2 = textureLod(noise3, v_w * 0.55, 0.0).g;
	float cool = exp(-late * v_c.a * (0.55 + 1.1 * n));      // 자리마다 식는 때가 다르다
	float out_k = 1.0 - smoothstep(v_l.z * 0.65, v_l.z, age);
	float line = smoothstep(0.12, 0.42, s.r);
	float hot = smoothstep(0.35, 0.95, s.r) * (0.45 + 0.75 * n2);
	vec3 deep = v_c.rgb * v_c.rgb * vec3(0.9, 0.55, 0.45);
	vec3 c = deep * line * 1.5 * cool + v_c.rgb * hot * 2.6 * cool * cool;
	c += mix(v_c.rgb, vec3(1.0), 0.45) * s.r * tip * 3.4;
	c += deep * s.b * s.b * (0.5 * cool + 1.1 * tip);        // 틈 둘레 흙이 받는 빛
	float a = clamp(line * 0.92 + s.b * 0.45, 0.0, 0.92);    // 갈라진 틈·그을린 둘레
	c *= v_k.y * open * out_k;
	ALBEDO = fx_space(c);
	ALPHA = a * open * out_k;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	PREMUL_ALPHA_FACTOR = 1.0;
#endif
}
