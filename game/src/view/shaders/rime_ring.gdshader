// 서리 등이 바닥에 남기는 미끄러운 고리(g1.3.695): 땅이 비치는 얇은 살얼음. 가장자리로 갈수록 서릿발이 되어 땅에 스민다.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float wake = 1.0;         // 0 = 녹아 없어짐

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float cracks(vec2 p) {            // 얼음장이 갈라진 금까지의 거리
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
	float n = texture(noise_tex, at * 0.33).r;
	float fine = texture(noise_tex, at * 1.9).g;
	float body = COLOR.a;                                              // 0 = 고리의 가장자리, 1 = 한가운데
	float skin = smoothstep(0.02, 0.34, body + (n - 0.5) * 0.42);
	float frost = 1.0 - smoothstep(0.12, 0.62, body + (fine - 0.5) * 0.5);
	float d = cracks(at * 0.85 + (n - 0.5) * 0.7);
	float line = 1.0 - smoothstep(0.010, 0.045, d);
	float bruise = (1.0 - smoothstep(0.03, 0.24, d)) * 0.35;           // 금 둘레가 뿌옇다
	vec3 col = mix(vec3(0.030, 0.085, 0.115), vec3(0.34, 0.45, 0.52), clamp(frost * 0.75 + bruise + (fine - 0.5) * 0.25, 0.0, 1.0));
	col = mix(col, vec3(0.62, 0.74, 0.80), line * 0.75);
	ALBEDO = col;
	ROUGHNESS = mix(0.10, 0.65, clamp(frost + bruise, 0.0, 1.0));
	SPECULAR = 0.6;
	EMISSION = vec3(0.24, 0.50, 0.62) * (line * 0.22 + frost * 0.05);
	ALPHA = skin * wake * mix(0.66, 0.86, max(line, frost));
}
