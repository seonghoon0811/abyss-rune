// 탐식 군체의 어미의 배(g1.3.706): 빤 빛이 막 안에 고여 있다. fill만큼 아래에서 차오르고, 속에서 애벌레 그림자가 꿈틀댄다. 정점 색 = 가림.
shader_type spatial;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float fill = 0.35;       // 빤 빛의 양(0~1)
uniform float flare = 0.0;       // 빨아들이는 순간 밝아짐
varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX += NORMAL * 0.012 * sin(TIME * 2.3 + VERTEX.y * 5.0);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec2 round_uv = vec2(atan(at.x, at.z + 0.2) * 0.32, at.y * 0.62);   // 배를 두른 자리: 이음매가 등판 밑에 숨는다
	float skin = texture(noise_tex, round_uv * 1.7).r;
	float vein = 1.0 - smoothstep(0.0, 0.05, abs(texture(noise_tex, round_uv * 0.8 + 0.13).g - 0.5));
	vec2 q = vec2(at.x * 0.9 + at.z * 0.6, at.y * 0.8 - TIME * 0.05);
	float grub = smoothstep(0.54, 0.66, texture(noise_tex, q + 0.06 * sin(TIME * 0.9 + at.y * 4.0)).r);       // 속에서 도는 애벌레
	float level = 1.0 - smoothstep(0.35 + fill * 1.2, 0.75 + fill * 1.2, at.y + 0.05 * sin(TIME * 1.4 + at.x * 6.0));   // 빛은 아래부터 고인다
	float lit = level * (0.25 + 0.9 * fill + flare) * mix(0.25, 1.0, facing) * (1.0 - 0.86 * grub) * (1.0 - 0.72 * vein);
	vec3 deep = vec3(0.40, 0.30, 0.10), thin = vec3(0.95, 0.86, 0.52);
	ALBEDO = mix(vec3(0.052, 0.026, 0.018), vec3(0.125, 0.078, 0.046), skin) * COLOR.r * (1.0 - 0.6 * vein) * (1.0 - 0.45 * grub);
	ROUGHNESS = 0.38 + 0.25 * skin;
	SPECULAR = 0.45;
	EMISSION = mix(deep, thin, facing * lit) * lit * 0.80 * mix(0.55, 1.15, skin);
}
