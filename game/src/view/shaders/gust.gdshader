shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 이어 쫓기의 바람 칼날: 반원통 띠(UV.x = 길이 0~1, UV.y = 옆 0~1)를 앞머리가 훑고 지나가며 결이 비틀려 흐르다 꼬리부터 찢어져 사라짐.
// 진짜 바람처럼 띄엄띄엄한 결로만 그림(가득 찬 빛 막대 X, 네온 X).
uniform vec3 tint : source_color = vec3(0.62, 0.86, 0.8);
uniform float t = 0.0;        // 0 = 떠남, 1 = 다 흩어짐
uniform float len_m = 5.0;    // 길이(m)
uniform float power = 1.0;    // 이어진 횟수로 진해짐
uniform float seed = 0.0;

float h1(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1)) + seed) * 43758.55); }
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float x = UV.x * len_m;
	float head = clamp(t / 0.3, 0.0, 1.0) * (len_m + 0.6);   // 앞머리 자리(m)
	float behind = head - x;
	float v = UV.y * 2.0 - 1.0;
	float nose = smoothstep(0.0, 1.5, behind);                 // 앞은 뾰족하게
	float w = mix(0.12, 1.0, nose) * mix(0.75, 1.0, vn(vec2(x * 1.3, t * 5.0)));
	float body = 1.0 - smoothstep(w * 0.72, w, abs(v));
	float yy = UV.y * 7.0 + x * 0.55 - t * 3.0;                // 나선으로 비틀린 결
	float s1 = vn(vec2(x * 0.55 - t * 9.0, yy * 2.2));
	float s2 = vn(vec2(x * 1.1 - t * 14.0, yy * 5.0 + 9.0));
	float streak = smoothstep(0.46, 0.9, s1 * 0.62 + s2 * 0.42);
	float edge = smoothstep(0.5, 0.95, abs(v) / max(w, 0.01)) * body;   // 칼날 가장자리
	float fade = smoothstep(0.3, 1.0, t + (1.0 - UV.x) * 0.22);
	float tear = smoothstep(fade * 1.15 - 0.16, fade * 1.15 + 0.1, vn(vec2(x * 1.7, UV.y * 5.0 + 3.0)) );
	float a = (streak * 0.9 + edge * 0.35 * s1 + 0.03) * body * step(0.0, behind) * tear * (1.0 - fade * 0.6);
	a *= smoothstep(0.0, 1.0, x) * smoothstep(0.0, 0.9, len_m - x + 0.25);   // 두 끝은 풀어짐(잘린 단면 X)
	float hot = smoothstep(1.6, 0.0, behind) * step(0.0, behind) * (1.0 - smoothstep(0.3, 0.4, t));
	ALBEDO = mix(tint, vec3(0.95, 1.0, 0.98), clamp(streak * 0.5 + hot * 0.6, 0.0, 1.0));
	ALPHA = clamp(a * (0.75 + 0.45 * power) + hot * body * 0.35, 0.0, 0.92);
}
