// 보스가 몸으로 치는 순간의 궤적(g1.3.473): 판정 넓이 그대로 공기를 가르고 지나간다.
// 부채꼴(line = 0): UV.x = 휘두른 각 0 → 1, UV.y = 안 0 → 밖 1. 줄(line = 1): UV.x = 내지른 길이 0 → 1, UV.y = 왼 0 → 오른 1.
// 머리(head)가 한쪽 끝에서 다른 끝으로 지나가고, 지나간 자리는 결 따라 찢어지며 식는다.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float t = 0.0;        // 치는 순간부터 지난 초
uniform float sweep = 0.1;    // 머리가 끝까지 가는 초
uniform float life = 0.34;
uniform float span = 1.6;     // 부채꼴 전체 각(라디안)
uniform float r_in = 0.4;     // 안쪽 반지름 몫
uniform float way = 1.0;      // 휘두른 쪽(1 왼 → 오른, -1 반대)
uniform float lean = 0.12;    // 시작 쪽이 들린 만큼(반지름 몫)
uniform float line = 0.0;
uniform float wide = 0.3;     // 줄: 길이에 견준 폭

void vertex() {
	float r = mix(r_in, 1.0, UV.y);
	float a = (UV.x - 0.5) * span * way;
	vec3 fan = vec3(cos(a) * r, (0.5 - UV.x) * 2.0 * lean * r, sin(a) * r);
	float side = UV.y * 2.0 - 1.0;
	vec3 bar = vec3(UV.x, (1.0 - side * side) * wide * 0.35, side * wide * 0.5 * mix(1.0, 0.35, UV.x * UV.x));
	VERTEX = mix(fan, bar, line);
}

void fragment() {
	float head = t / sweep;
	float behind = head - UV.x;
	float on = smoothstep(0.0, 0.05, behind);
	float age = clamp((t - UV.x * sweep) / life, 0.0, 1.0);
	float n = texture(noise_tex, vec2(UV.x * 0.5 - t * 0.5, UV.y * 5.0)).g;   // 휘두른 쪽으로 길게 늘어난 결
	float edge = mix(UV.y, 1.0 - abs(UV.y * 2.0 - 1.0) * 0.55, line);   // 부채꼴은 바깥이, 줄은 가운데가 칼날
	float torn = smoothstep(age * 1.05, age * 1.05 + 0.3, n * 0.65 + edge * 0.5);
	float rim = mix(exp(-pow(abs((1.0 - UV.y) / 0.055), 2.0)), exp(-pow(abs((UV.y * 2.0 - 1.0) / 0.16), 2.0)), line);
	float front = exp(-pow(abs(max(behind, 0.0) / 0.16), 2.0)) * (1.0 - smoothstep(1.0, 1.5, head));
	float body = pow(abs(edge), 2.2) * torn * pow(abs(1.0 - age), 1.4);
	float ends = mix(1.0, smoothstep(0.0, 0.28, UV.x) * (1.0 - smoothstep(0.8, 1.0, UV.x)), step(span, 6.0) + line * (1.0 - step(span, 6.0)));
	ALBEDO = (tint * (body * (0.25 + 1.1 * n * n) * 0.8 + rim * torn * (1.0 - age) * 1.5) + vec3(1.0, 0.97, 0.92) * (front * pow(abs(edge), 5.0) * (0.3 + 1.2 * n) * 0.9 + rim * pow(abs(1.0 - age), 4.0) * 1.6)) * on * ends;
}
