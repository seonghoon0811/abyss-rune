// 사제장이 퍼낸 그늘 한 덩이: 굳은 돌이 아니라 출렁이는 검은 진액. 빛을 내지 않고, 젖은 겉에만 둘레 빛이 얇게 맺힌다.
shader_type spatial;
render_mode cull_back, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float wet = 1.0;     // 1 = 젖은 진액 · 낮으면 빛을 먹는 그늘(솟는 손)
varying vec3 at;

void vertex() {
	float t = TIME * 5.0;
	float swell = sin(VERTEX.x * 9.0 + t) * sin(VERTEX.y * 8.0 - t * 1.3) + sin(VERTEX.z * 11.0 + t * 0.8) * 0.6;
	VERTEX += NORMAL * swell * 0.035;
	at = VERTEX;
}

void fragment() {
	vec4 n = texture(noise_tex, at.xy * 1.4 + vec2(at.z, TIME * 0.25));
	vec3 bend = vec3(n.r - 0.5, n.g - 0.5, 0.0) * 0.9 * wet;
	NORMAL = normalize(NORMAL + bend);
	ALBEDO = mix(vec3(0.010, 0.009, 0.011), vec3(0.045, 0.040, 0.046), smoothstep(0.5, 0.8, n.r) * wet);
	ROUGHNESS = mix(0.78, 0.24, wet);
	SPECULAR = mix(0.12, 0.55, wet);
	RIM = 0.25;
	RIM_TINT = 0.0;
}
