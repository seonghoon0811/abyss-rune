// 갇혀 흐르는 빛(g1.3.670): 도관 속의 기둥, 뱉어 낸 덩이, 성소의 등. 가운데가 희게 타고 가장자리는 제 빛깔로 남아 유리나 막에 싸인 것처럼 읽힌다.
shader_type spatial;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 hot : source_color = vec3(1.0, 0.86, 0.46);
uniform vec3 deep : source_color = vec3(0.80, 0.36, 0.08);
uniform float power = 1.0;       // 0 = 빈 유리

uniform float barrel = 0.0;      // 1 = 세로로 선 등: 유리가 각져도 속의 불은 하나의 둥근 불꽃으로 비친다(면마다 고른 주황 판이었다, g1.3.886)

varying vec3 at;
varying vec3 eye;

void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	if (barrel > 0.5) {   // 눈에서 나온 빛줄기가 등의 심지에서 얼마나 비켜 가나
		vec2 dir = normalize(at.xz - eye.xz);
		float miss = abs(at.x * dir.y - at.z * dir.x) / max(length(at.xz), 0.05);
		float flick = 0.06 * sin(TIME * 9.0 + at.y * 7.0) + 0.04 * sin(TIME * 15.0);
		face = clamp(1.12 - miss * 1.35 + flick, 0.0, 1.0) * mix(0.55, 1.0, smoothstep(0.42, 0.05, abs(at.y)));
	}
	float a = atan(at.z, at.x) * 0.32;
	float n = texture(noise_tex, vec2(a, at.y * 0.30 - TIME * 0.22)).r;
	float n2 = texture(noise_tex, vec2(a * 2.0 + 0.4, at.y * 0.75 - TIME * 0.41)).g;
	float body = smoothstep(0.15, 0.85, n * 0.6 + n2 * 0.5);
	float heart = pow(face, 1.8) * mix(0.55, 1.0, body);
	vec3 c = mix(deep, hot, clamp(heart * 1.3, 0.0, 1.0));
	c = mix(c, vec3(1.0), smoothstep(0.75, 1.0, heart) * 0.45);
	ALBEDO = mix(vec3(0.05, 0.055, 0.05), deep * 0.3, clamp(power, 0.0, 1.0));
	ROUGHNESS = 0.18;
	SPECULAR = 0.6;
	EMISSION = c * mix(mix(0.35, 0.07, barrel), 1.0 + barrel * 0.5, heart) * power * 1.9;
}
