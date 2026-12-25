// 잿불을 삼킨 것의 살(g1.3.704): 겉은 식은 숯, 갈라진 틈 속에만 불기가 남아 숨 쉬듯 오르내린다. 정점 색 = 숯과 재의 빛깔.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float heat = 1.0;        // 0 = 다 식은 숯

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float seam(vec2 p) {
	vec2 c = floor(p), f = fract(p);
	float a = 8.0, b = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		float d = length(g + hash2(c + g) - f);
		if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	return b - a;
}

void fragment() {
	float n = texture(noise_tex, UV * 0.55).r;
	float fine = texture(noise_tex, UV * 3.1).g;
	float d = seam(UV * vec2(3.6, 4.8) + (n - 0.5) * 0.9);
	float gap = 1.0 - smoothstep(0.02, 0.09 + 0.12 * fine, d);
	float core = 1.0 - smoothstep(0.0, 0.055, d);
	float slow = texture(noise_tex, UV * 0.23 + vec2(TIME * 0.018, TIME * 0.011)).b;
	float live = smoothstep(0.16, 0.50, slow) * heat;                       // 불기는 몸의 몇 군데에만 몰려 돌아다닌다
	vec3 char_col = COLOR.rgb * (0.72 + 0.6 * fine);
	ALBEDO = mix(char_col, vec3(0.008, 0.006, 0.005), gap * 0.85);
	ROUGHNESS = mix(0.88, 0.96, gap);
	SPECULAR = 0.25;
	EMISSION = (vec3(0.95, 0.20, 0.03) * gap * 0.55 + vec3(1.0, 0.50, 0.13) * core * 1.9) * live;
}
