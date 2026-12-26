// 삼킨 창 서른(g1.3.704): UV2.x = 꺼지는 차례(0~1), UV2.y = 흔들리는 때. lit보다 뒤인 창은 식어 검은 유리가 된다. 켜진 창에는 안에서 오가는 그림자가 스친다.
shader_type spatial;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float lit = 1.0;         // 아직 켜진 몫 = 남은 체력
uniform float flare = 0.0;       // 한꺼번에 밝아짐

void fragment() {
	float on = 1.0 - smoothstep(lit - 0.012, lit + 0.012, UV2.x);
	float t = TIME * 0.35 + UV2.y * 17.0;
	float sway = texture(noise_tex, vec2(t * 0.31, UV2.y)).r;
	float who = (1.0 - smoothstep(0.10, 0.17, abs(UV.x - fract(t * 0.21) * 1.8 + 0.4))) * smoothstep(0.30, 0.42, UV.y) * step(0.55, UV2.y);   // 저녁 짓는 사람
	float glow = mix(0.62, 1.0, sway) * (1.0 - 0.55 * who) * (0.72 + 0.4 * (1.0 - UV.y));
	float grime = smoothstep(0.30, 0.62, texture(noise_tex, UV * 0.35 + UV2.y * 3.7).g) * 0.6 + 0.4 * smoothstep(0.55, 1.0, abs(UV.x - 0.5) + abs(UV.y - 0.5));   // 그을음이 앉은 유리: 가장자리부터 막혀 있다
	glow *= 1.0 - 0.72 * grime;
	vec3 c = mix(vec3(0.85, 0.20, 0.025), vec3(1.0, 0.56, 0.17), glow);
	ALBEDO = mix(vec3(0.014, 0.012, 0.012), vec3(0.20, 0.10, 0.03), on);
	ROUGHNESS = 0.22;
	SPECULAR = 0.55;
	EMISSION = c * glow * on * (1.75 + flare * 4.0);
}
