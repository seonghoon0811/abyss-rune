// 이름 있는 적의 몸에 박힌 룬 하나(g1.3.557). 룬 모델(assets/runes, 룬 특색 스레드의 rune_kit.py)의 정점 색은 색이 아니라 빛 정보다:
// R = 핵과 홈의 빛 세기, G = 켜지는 단 ÷ 3. step_now = 지금 단(0 꺼진 돌 · 1 핵 · 2 굵은 홈 · 3 가는 새김).
shader_type spatial;

uniform vec3 base : source_color = vec3(0.30, 0.285, 0.27);
uniform float metal = 0.0;
uniform float rough = 0.75;
uniform float step_now : hint_range(0.0, 3.0) = 3.0;
uniform float power = 1.45;

void fragment() {
	float on = smoothstep(COLOR.g * 3.0 - 0.6, COLOR.g * 3.0, step_now + 0.001) * step(0.01, step_now);
	float h = COLOR.r * on;
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = rough;
	vec3 ember = mix(vec3(0.55, 0.05, 0.006), vec3(1.0, 0.36, 0.05), smoothstep(0.1, 0.6, h));
	EMISSION = mix(ember, vec3(1.0, 0.70, 0.30), smoothstep(0.7, 1.0, h)) * h * power * (0.9 + 0.1 * sin(TIME * 2.1));
}
