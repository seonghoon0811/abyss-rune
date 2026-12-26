// 유리통에 담긴, 뽑아낸 룬(g1.3.936): 탁한 호박빛 물속에 뜨거운 가닥이 천천히 감긴다.
// 통째로 고르게 빛나던 때는 각진 면마다 색이 갈린 주황 플라스틱 통이었다. 결은 면이 아니라 통 속의 자리를 따라가 모서리에서 끊기지 않는다.
shader_type spatial;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 hot : source_color = vec3(1.0, 0.70, 0.32);
uniform vec3 deep : source_color = vec3(0.20, 0.065, 0.012);
uniform float power = 0.62;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

float swirl(vec3 p, float t) {
	float a = texture(noise_tex, p.xy * 2.6 + vec2(0.02, -0.05) * t).g;
	float b = texture(noise_tex, p.zy * 2.3 + vec2(-0.03, -0.04) * t + a * 0.16).g;
	return clamp((a * 0.45 + b * 0.55 - 0.34) / 0.38, 0.0, 1.0);
}

void fragment() {
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float near = swirl(at, TIME);
	float far = swirl(at * 1.15 - look * 0.16 + 0.37, TIME * 0.7);
	float strand = pow(near, 5.0) + 0.55 * pow(far, 4.0);
	float murk = mix(0.25, 1.0, far);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = deep * 0.35 * murk;
	ROUGHNESS = 0.16;
	SPECULAR = 0.6;
	EMISSION = (deep * murk * 0.55 + hot * strand * 0.9) * (1.0 - 0.65 * rim) * power;
}
