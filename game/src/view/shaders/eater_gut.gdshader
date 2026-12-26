// 수로의 포식자의 배(g1.3.670): 얇게 늘어난 살 뒤로 삼킨 빛이 비친다.
// 정점 색의 밝기 = 살이 얇은 만큼(배 가운데 1, 등 쪽 0). 가운데일수록, 마주 볼수록 속이 훤하고 가장자리는 두꺼운 살로 남는다.
shader_type spatial;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 hot : source_color = vec3(1.0, 0.86, 0.46);
uniform vec3 deep : source_color = vec3(0.78, 0.30, 0.07);
uniform float rough = 0.26;
uniform float spec = 0.55;
uniform float grain = 1.0;      // 속 일렁임의 잘기(작은 몸일수록 크게)
uniform float wart : hint_range(0.0, 1.0) = 0.0;   // 갓과 알의 거죽(포자등·녹물 어미, g1.3.930): 얼룩의 가장자리가 헐고, 골에 때가 끼고, 잔 사마귀가 돋는다
uniform float power = 0.45;      // 삼킨 빛의 양(싸움에서 1.6까지)

varying vec3 at;

void vertex() {
	at = VERTEX * grain;
}

void fragment() {
	float lum = dot(COLOR.rgb, vec3(0.30, 0.59, 0.11));
	float fine = clamp((texture(noise_tex, UV * 1.9 + 0.23).g - 0.25) / 0.48, 0.0, 1.0);
	float mid = clamp((texture(noise_tex, UV * 0.62 + 0.57).r - 0.25) / 0.48, 0.0, 1.0);
	float thin = mix(smoothstep(0.07, 0.34, lum), smoothstep(0.15, 0.27, lum + (fine - 0.5) * 0.13 + (mid - 0.5) * 0.10), wart);
	float face = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	vec2 uv = at.zy * 0.42;
	float slosh = texture(noise_tex, uv + vec2(TIME * 0.035, -TIME * 0.05)).r;
	float slosh2 = texture(noise_tex, uv * 2.1 - vec2(TIME * 0.06, TIME * 0.02)).g;
	float light = smoothstep(0.28, 0.80, slosh * 0.6 + slosh2 * 0.5);
	float vein = smoothstep(0.02, 0.09, abs(texture(noise_tex, at.zy * 0.7 + 0.31).r - 0.5));
	float inside = thin * face * mix(0.35, 1.0, light) * mix(0.25, 1.0, vein);
	vec3 col = COLOR.rgb * mix(0.9, 0.55, thin);
	float pore = smoothstep(0.30, 0.05, texture(noise_tex, UV * 3.4 + 0.11).b);
	float grime = smoothstep(0.62, 0.20, fine * 0.55 + mid * 0.45);
	col *= mix(1.0, (0.45 + 0.95 * fine) * (0.65 + 0.6 * mid), wart);
	col = mix(col, vec3(0.022, 0.019, 0.014), wart * max(grime * 0.62 * (1.0 - thin * 0.6), pore * 0.7));
	inside *= mix(1.0, (0.35 + 0.9 * fine) * (1.0 - pore * 0.8), wart);
	ALBEDO = col;
	NORMAL_MAP = texture(normal_tex, UV * mix(1.0, 1.6, wart)).rgb;
	NORMAL_MAP_DEPTH = mix(0.4, 1.3, wart);
	ROUGHNESS = clamp(rough + wart * (0.30 - 0.45 * fine), 0.1, 1.0);
	SPECULAR = spec;
	EMISSION = mix(deep, hot, clamp(inside * 1.15, 0.0, 1.0)) * inside * power * 2.4;
}
