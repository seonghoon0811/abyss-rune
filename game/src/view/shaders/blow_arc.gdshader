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
uniform float size = 4.0;     // 길이·반지름 m: 결과 칼날의 굵기는 넓이와 상관없이 m로 잰다(g1.3.563)

void vertex() {
	float r = mix(r_in, 1.0, UV.y);
	float a = (UV.x - 0.5) * span * way;
	vec3 fan = vec3(cos(a) * r, (0.5 - UV.x) * 2.0 * lean * r, sin(a) * r);
	float side = UV.y * 2.0 - 1.0;
	vec3 bar = vec3(UV.x, (1.0 - side * side) * wide * 0.1, side * wide * 0.5 * mix(1.0, 0.6, UV.x * UV.x));
	VERTEX = mix(fan, bar, line);
}

// 부채꼴 전체를 한 빛깔로 채우면 넓은 공격에서 매끈한 쇠테나 탄환처럼 보였다. 가는 실 여러 가닥이 바깥 칼날로 모이고 사이는 빈다.
void fragment() {
	float head = t / sweep;
	float behind = head - UV.x;
	float on = smoothstep(0.0, 0.05, behind);
	float age = clamp((t - UV.x * sweep) / life, 0.0, 1.0);
	float arc = span * (r_in + (1.0 - r_in) * UV.y);
	float along = UV.x * size * mix(arc, 1.0, line);                                     // 휘두른 쪽 m
	float off = mix((1.0 - UV.y) * (1.0 - r_in), abs(UV.y - 0.5) * wide, line) * size;     // 칼날에서 떨어진 m
	float across = mix(off, (UV.y - 0.5) * wide * size, line);
	float bend = texture(noise_tex, vec2(along * 0.018 + 0.2, across * 0.03 - t * 0.2)).r - 0.5;                 // 실이 나란한 테가 되지 않게 비낀다
	float drift = across + along * mix(0.16, 0.0, line) + bend * 0.8;
	float n = texture(noise_tex, vec2(along * 0.13 - t * 1.4, drift * 0.95)).g;                          // 길게 늘어난 결
	float n2 = texture(noise_tex, vec2(along * 0.31 - t * 2.6 + 0.5, drift * 2.3 + 0.37)).g;
	float deep = exp(-off / mix(0.3 + 0.075 * size, 0.18 + 0.2 * wide * size, line));      // 칼날에서 안으로 옅어짐
	float eat = 0.46 + age * 0.45 - deep * 0.26;
	float strand = smoothstep(eat - 0.06, eat + 0.26, n) * (0.12 + 0.88 * smoothstep(0.38, 0.62, n2));
	float cool = 1.0 - age;
	float blade = exp(-off * off / 0.006) * smoothstep(0.2 + age * 0.6, 0.5 + age * 0.6, n2 * 0.6 + n * 0.5) * cool * cool;   // 손가락 굵기의 날
	float front = exp(-pow(max(behind, 0.0) * mix(span, 1.0, line) * size / 0.8, 2.0)) * (1.0 - smoothstep(1.0, 1.5, head));
	float ends = mix(1.0, smoothstep(0.0, 0.28, UV.x) * (1.0 - smoothstep(0.8, 1.0, UV.x)), step(span, 6.0) + line * (1.0 - step(span, 6.0)));
	vec3 hot = vec3(1.0, 0.95, 0.86);
	// 줄로 내지른 자리: 고르게 이어진 빛은 유리 막대로 보였다(g1.3.967) → 짧게 끊긴 바람결만 남기고, 힘은 뜯긴 돌과 먼지가 맡는다
	float gust = 0.0;
	for (int i = 0; i < 2; i++) {
		float row = across * (7.0 + 6.0 * float(i)) + bend * 5.0 + float(i) * 3.7;
		float id = floor(row);
		float x = along * (0.55 + 0.5 * fract(sin(id * 12.99) * 43758.5)) - t * 3.0 + fract(sin(id * 78.2) * 24634.6) * 9.0;
		float pick = fract(sin(dot(vec2(floor(x), id), vec2(127.1, 311.7))) * 43758.5);
		float u = fract(x);
		float dart = smoothstep(0.0, 0.7, u) * (1.0 - smoothstep(0.86, 1.0, u));      // 뒤로 갈수록 가늘게 스러진다
		gust += smoothstep(0.62, 1.0, pick) * dart * (1.0 - smoothstep(0.0, 0.16 + 0.3 * dart, abs(fract(row) - 0.5)));
	}
	gust *= cool * 0.2 * (1.0 - smoothstep(0.3, 0.5, abs(UV.y - 0.5)));
	ALBEDO = mix(tint * (strand * deep * cool * 1.25 + blade * 1.6) + hot * (blade * cool * 1.5 + front * deep * deep * (0.2 + 1.1 * n2 * n2)), tint * gust, line) * on * ends;
}
