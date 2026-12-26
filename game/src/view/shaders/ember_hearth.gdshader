// 잿불을 삼킨 것의 속 불(g1.3.705): 삼킨 불빛들이 한데 뒤엉켜 끓는다. 면의 꺾임이 보이지 않게 자리만으로 칠한다.
shader_type spatial;
render_mode unshaded;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float power = 1.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX += NORMAL * 0.05 * sin(TIME * 6.0 + VERTEX.y * 9.0 + VERTEX.x * 5.0);
}

void fragment() {
	float t = TIME * 0.42;
	float a = texture(noise_tex, vec2(at.x * 0.9 + at.z * 0.7, at.y * 0.55 - t)).r;
	float b = texture(noise_tex, vec2(at.x * 1.9 - at.z * 1.3 + a * 0.35, at.y * 1.15 - t * 1.9)).r;
	float f = smoothstep(0.22, 0.80, a * 0.62 + b * 0.55);
	float rim = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 0.7);
	vec3 c = mix(vec3(0.26, 0.025, 0.004), vec3(1.0, 0.27, 0.035), smoothstep(0.0, 0.5, f));
	c = mix(c, vec3(1.0, 0.70, 0.26), smoothstep(0.55, 1.0, f));
	ALBEDO = c * (0.35 + 1.5 * f) * mix(0.35, 1.0, rim) * (0.25 + 1.35 * power);
}
