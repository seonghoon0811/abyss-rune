// 칼이 지나간 길(BoomFx.arc): 바깥날은 면도날처럼 가늘고 희게, 안쪽은 결을 따라 찢어지며 꺼진다. 도톰하게 휜 면이라 보는 쪽마다 두께가 달라진다.
// 메시: UV.x = 호를 따라(0 = 먼저 벤 쪽), UV.y = 가로(0 안쪽 ~ 1 바깥날).
// 개체 변환: 원점 = 도는 가운데(칼 높이), x축 = (바깥 반지름, 안쪽 반지름, 도톰함 m), y축 = (태어난 때, 베는 초, 남는 초), z축 = (시작 각, 도는 각(부호 = 방향), 씨)
// INSTANCE_CUSTOM: x = 기울기(앞이 솟음 m), y = 0 불 · 1 번개, z = 앞 각, w = 결 굵기. COLOR.rgb = 빛깔, a = 밝기
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
varying flat vec3 v_x;
varying flat vec3 v_l;
varying flat vec3 v_k;
varying flat vec4 v_c;
varying flat vec4 v_u;

void vertex() {
	v_x = MODEL_MATRIX[0].xyz;
	v_l = MODEL_MATRIX[1].xyz;
	v_k = MODEL_MATRIX[2].xyz;
	v_c = COLOR;
	v_u = INSTANCE_CUSTOM;
	float age = clock - v_l.x;
	float on = age >= 0.0 && age < v_l.y + v_l.z ? 1.0 : 0.0;
	float a = v_k.x + v_k.y * UV.x;
	float since = max(age - UV.x * v_l.y, 0.0);
	float w = UV.y;
	float lump = textureLod(noise3, vec3(UV.x * abs(v_k.y) * 0.6, w * 0.35, v_k.z), 0.0).r - 0.5;
	float r = mix(v_x.y, v_x.x, w) + lump * 0.5 * w + since * (1.6 * w + lump * 1.3);          // 벤 뒤 바깥으로 조금 밀려 나간다
	float y = v_x.z * sin(w * 3.14159) * (0.7 + 1.2 * (lump + 0.5)) + since * (0.5 + lump * 1.6) * (1.0 - w * 0.6);
	y += v_u.x * cos(a - v_u.z) * r / max(v_x.x, 0.1);
	vec3 p = MODEL_MATRIX[3].xyz + vec3(cos(a) * r, y, sin(a) * r) * on;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	float age = clock - v_l.x;
	float since = age - UV.x * v_l.y;             // 칼이 여기를 지난 뒤
	if (since < 0.0) {
		discard;
	}
	float len = UV.x * abs(v_k.y) * v_x.x;          // m
	float w = UV.y;
	float x = clamp(since / v_l.z, 0.0, 1.0);
	float ends = smoothstep(0.0, 0.07, UV.x) * smoothstep(1.0, 0.95, UV.x);
	float ym = w * (v_x.x - v_x.y);                  // m
	// 나란한 줄(나뭇결)이 아니라 불길처럼: 결을 크게 휘고, 길이와 폭의 비를 3:1쯤으로만 눕힌다
	vec3 g = vec3(len * 0.13 - since * 0.5, ym * 0.13, v_k.z + since * 0.35);
	vec2 warp = textureLod(noise3, g, 0.0).rg - 0.5;
	vec3 q = vec3(len * 0.085 - since * 0.55, ym * 0.26 * v_u.w, v_k.z + since * 0.5);
	q.xy += warp * vec2(0.16, 0.34);
	float n1 = textureLod(noise3, q, 0.0).r;
	float n2 = textureLod(noise3, q * vec3(2.6, 2.3, 1.0) + 0.3, 0.0).r;
	float n3 = textureLod(noise3, q * vec3(6.0, 5.2, 1.0) + 0.6, 0.0).g;
	float n = n1 * 0.4 + n2 * 0.34 + n3 * 0.26;
	float strand = pow(clamp(1.0 - abs(n2 * 0.6 + n3 * 0.4 - 0.5) * 2.2, 0.0, 1.0), 6.0);   // 결을 따라 흐르는 가는 실
	// 안쪽일수록, 오래될수록 먼저 찢어진다
	float eat = 0.12 + 0.4 * pow(1.0 - w, 1.2) + 0.6 * pow(x, 0.6) + (1.0 - ends) * 0.5 + 0.3 * smoothstep(0.82 + warp.y * 0.5, 1.02, w);   // 바깥도 반듯한 테가 아니라 들쭉날쭉
	eat += 0.9 * (1.0 - smoothstep(0.0, 0.03, since - (1.0 - w) * 0.035));      // 칼끝은 뾰족하게 앞서 나간다
	float left = smoothstep(eat - 0.01, eat + 0.05, n + 0.1);
	float deepin = smoothstep(eat + 0.04, eat + 0.36, n + 0.1);
	float head = exp(-since * 26.0);                                       // 칼끝 바로 뒤
	float rim = exp(-pow((1.0 - w) / 0.045, 2.0)) * exp(-since * 30.0) * ends * smoothstep(0.42, 0.62, n2);       // 바깥날은 칼 바로 뒤에서만, 끊겨서
	float hot = exp(-x * 4.0);
	float sat = 1.0 - min(v_c.r, min(v_c.g, v_c.b)) / max(max(v_c.r, max(v_c.g, v_c.b)), 0.01);
	vec3 deep = v_c.rgb * v_c.rgb * mix(vec3(0.5), vec3(0.85, 0.45, 0.4), smoothstep(0.25, 0.7, sat));   // 쇠빛·바람은 분홍으로 식지 않게
	vec3 white = mix(v_c.rgb, vec3(1.0, 0.93, 0.8), 0.6);
	float t = deepin * (0.2 + 0.5 * hot) * (0.5 + n3) + strand * (0.16 + 0.5 * hot) + head * 0.45 * smoothstep(0.55, 1.0, w);
	vec3 c = deep * (0.25 + 0.9 * n2);
	c = mix(c, v_c.rgb * vec3(1.3, 1.0, 0.85), smoothstep(0.1, 0.5, t));
	c = mix(c, v_c.rgb + white * 0.9, smoothstep(0.5, 0.9, t));
	c = mix(c, white * 3.2, smoothstep(0.9, 1.6, t));
	float fine = textureLod(noise3, q * vec3(11.0, 9.0, 1.0) + 0.8, 0.0).r;
	float ridge = pow(1.0 - abs(fine * 2.0 - 1.0), 2.5);   // 머리카락 굵기의 결: 넓은 면이 한 빛깔로 납작해지지 않는다
	c *= 0.5 + 0.9 * ridge;
	float body = mix(1.0, smoothstep(0.22, 0.75, ridge * 0.75 + strand * 0.5 + (n3 - 0.5) * 0.6), smoothstep(0.0, 0.22, x));   // 식어 갈수록 면이 아니라 가닥만 남는다
	left *= body;
	c = c * left + v_c.rgb * rim * 2.2;
	float end = 1.0 - smoothstep(0.8, 1.0, x);
	c *= v_c.a * end;
	ALBEDO = fx_space(c);
	ALPHA = clamp(left * (0.12 + 0.45 * hot), 0.0, 0.9) * end * mix(0.3, 1.0, smoothstep(0.15, 0.5, sat));   // 쇠빛·바람은 덮는 면이 아니라 비치는 빛
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	PREMUL_ALPHA_FACTOR = 1.0;
#endif
}
