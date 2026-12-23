// 솟는 얼음 송곳(기술 변화 「얼음 이랑」): 면마다 밝기가 갈리는 깎인 얼음. 밑동은 서리로 희고 속은 짙은 청록, 모서리만 얇게 빛난다.
// COLOR = 면 안의 무게 중심 자리(모서리 찾기), UV.y = 높이 0~1
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying float v_face;
varying vec3 v_p;

void vertex() {
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_face = clamp(dot(n, normalize(vec3(-0.45, 0.55, 0.7))) * 0.5 + 0.5, 0.0, 1.0);
	v_p = VERTEX;
}

void fragment() {
	float h = clamp(UV.y, 0.0, 1.0);
	float crack = texture(noise, vec2(v_p.x + v_p.z, v_p.y * 0.35) * 1.7).r;
	vec3 deep = vec3(0.015, 0.075, 0.13);
	vec3 pale = vec3(0.36, 0.6, 0.74);
	vec3 c = mix(deep, pale, pow(v_face, 2.4) * (0.65 + 0.5 * crack));
	c = mix(c, vec3(0.6, 0.74, 0.82), (1.0 - smoothstep(0.0, 0.3, h)) * 0.55 * smoothstep(0.35, 0.7, crack));   // 밑동 서리
	float e = min(COLOR.r, min(COLOR.g, COLOR.b));
	float edge = 1.0 - smoothstep(0.0, 0.05, e);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = c;
	ROUGHNESS = mix(0.14, 0.5, crack);
	SPECULAR = 0.7;
	EMISSION = c * 0.35 + vec3(0.3, 0.62, 0.85) * (edge * 0.3 + rim * 0.25);
}
