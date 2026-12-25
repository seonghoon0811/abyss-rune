// 쇳물(g1.3.673): 식은 껍질 조각 사이로 뜨거운 속이 비치고, 껍질이 천천히 떠다닌다. power = 0이면 다 식은 검은 쇠.
shader_type spatial;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 hot : source_color = vec3(1.0, 0.80, 0.42);
uniform vec3 deep : source_color = vec3(0.78, 0.25, 0.04);
uniform float power = 1.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 uv = at.xz * 0.23 + at.yy * 0.31;
	vec2 bend = (texture(noise_tex, uv * 0.7 + TIME * 0.006).rg - 0.5) * 0.22;
	float a = texture(noise_tex, uv + bend + vec2(TIME * 0.011, 0.0)).r;
	float b = texture(noise_tex, uv * 1.9 - bend + vec2(0.0, TIME * 0.017)).g;
	float seam = 1.0 - smoothstep(0.0, 0.085, abs(a - 0.5));          // 껍질이 갈라진 금
	float open = smoothstep(0.50, 0.74, b * 0.65 + a * 0.45);         // 껍질이 덜 덮인 자리
	float heat = clamp(max(seam, open) * power, 0.0, 1.0);
	vec3 crust = vec3(0.045, 0.040, 0.040) * mix(0.7, 1.5, b);
	ALBEDO = mix(crust, deep * 0.4, heat);
	ROUGHNESS = mix(0.72, 0.35, heat);
	METALLIC = 0.35 * (1.0 - heat);
	EMISSION = mix(deep, hot, smoothstep(0.35, 1.0, heat)) * heat * (0.85 + 0.45 * power) + deep * 0.16 * power;
}
