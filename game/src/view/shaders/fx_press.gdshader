// 룬이 땅에 박혔다 빠진 자국: 룬 생김새대로 땅이 눌려 들어가고, 홈 자리에 남은 불이 식어 간다. 선으로 그린 원이나 글자를 대신한다.
// 그림 = assets/fx/rune_press.png(4×3칸, R 홈과 핵 · G 켜지는 차례 · B 덩어리 자리 · A 높이)
shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

uniform sampler2D press : filter_linear_mipmap, repeat_disable;
uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform vec2 cell = vec2(0.0);
uniform float lit = 1.0;
uniform float heat = 1.0;
uniform float gain = 1.0;
uniform float seed = 0.0;
uniform float size = 1.0;

vec4 at(vec2 uv) {
	return texture(press, (clamp(uv, 0.004, 0.996) + cell) / vec2(4.0, 3.0));
}

void fragment() {
	vec3 m = vec3(UV * size, seed);
	vec2 wob = vec2(textureLod(noise3, m * 0.35, 0.0).r, textureLod(noise3, m * 0.35 + 0.4, 0.0).g) - 0.5;
	vec2 uv = UV + wob * 0.05;
	vec4 p = at(uv);
	float e = 1.6 / 256.0;
	float hx = at(uv + vec2(e, 0)).a * at(uv + vec2(e, 0)).b - at(uv - vec2(e, 0)).a * at(uv - vec2(e, 0)).b;
	float hy = at(uv + vec2(0, e)).a * at(uv + vec2(0, e)).b - at(uv - vec2(0, e)).a * at(uv - vec2(0, e)).b;
	float n = textureLod(noise3, m * 0.8, 0.0).r;
	float f = textureLod(noise3, m * 2.6, 0.0).g;
	float body = smoothstep(0.25, 0.7, p.b + (n - 0.5) * 0.5);
	ALBEDO = vec3(0.022, 0.019, 0.017) * (0.7 + f);
	ROUGHNESS = 0.95;
	// 눌린 자리: 높이의 반대로 기운 벽(볼록이 아니라 오목)
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(vec3(hx, 0.0, hy) * 2.6, 0.0)).xyz);
	float on = smoothstep(p.g - 0.25, p.g, lit);
	// 핵이 박혔던 구덩이: 통째로 빛나면 노른자처럼 보인다 → 식은 딱지로 덮고 갈라진 틈에서만 불이 샌다
	float pit = smoothstep(0.35, 0.75, textureLod(press, (clamp(uv, 0.06, 0.94) + cell) / vec2(4.0, 3.0), 4.0).r);
	float split = smoothstep(0.10, 0.0, abs(n - 0.5)) + smoothstep(0.62, 0.8, f) * 0.35;
	float h = p.r * mix(1.0, clamp(split, 0.0, 1.0) * 0.8, pit) * on * (0.55 + 0.75 * n) * heat;
	vec3 c = mix(vec3(0.45, 0.035, 0.004), vec3(1.7, 0.45, 0.05), smoothstep(0.15, 0.6, h));
	c = mix(c, vec3(3.0, 1.6, 0.55), smoothstep(0.75, 1.2, h));
	EMISSION = c * smoothstep(0.05, 0.3, h) * gain;
	ALPHA = max(body * 0.82, smoothstep(0.1, 0.4, h)) * gain;
}
