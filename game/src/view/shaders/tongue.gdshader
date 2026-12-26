// 채찍처럼 뻗는 혀(g1.3.978): 가운데 골, 돌기, 힘줄과 침. 한 색 막대를 이어 붙인 것이라 고무 호스로 보였다.
// 마디를 이어 붙이므로 결은 마디 번호로 잇는다. 긴 쪽 = +X
shader_type spatial;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 flesh : source_color = vec3(0.42, 0.13, 0.115);
uniform vec3 vein : source_color = vec3(0.15, 0.045, 0.075);
uniform float pitch = 0.17;     // 마디 사이(m)

varying vec3 at;
varying float up;

void vertex() {
	at = vec3(VERTEX.x + float(INSTANCE_ID) * pitch, VERTEX.y, VERTEX.z);
	up = NORMAL.y;
	float knot = sin(at.x * 5.3) * 0.5 + sin(at.x * 11.7 + 1.3) * 0.3;      // 힘줄이 불거져 굵기가 고르지 않다
	VERTEX += NORMAL * (0.016 * knot - 0.040 * exp(-pow(VERTEX.z / 0.035, 2.0)) * smoothstep(0.3, 0.9, NORMAL.y));
}

void fragment() {
	float slow = texture(noise_tex, at.xz * vec2(0.45, 0.9)).r;
	float bud = smoothstep(0.50, 0.66, texture(noise_tex, at.xz * vec2(2.6, 3.4)).g) * smoothstep(0.1, 0.7, up);      // 돌기
	float cord = smoothstep(0.46, 0.60, texture(noise_tex, vec2(at.x * 0.35, at.z * 2.2 + at.y * 2.0)).r);
	float groove = exp(-pow(at.z / 0.022, 2.0)) * smoothstep(0.3, 0.9, up);
	vec3 col = mix(vein, flesh, cord * 0.75 + 0.25 * slow);
	col = mix(col, flesh * 1.45 + vec3(0.05), bud * 0.6) * (1.0 - 0.6 * groove);
	ALBEDO = col * mix(0.55, 1.0, smoothstep(-0.7, 0.4, up));
	float slime = smoothstep(0.44, 0.60, texture(noise_tex, at.xz * vec2(0.8, 1.7) + 0.4).g);
	ROUGHNESS = mix(0.62, 0.16, slime);
	SPECULAR = 0.55;
	NORMAL = normalize(NORMAL + vec3(slow - 0.5, bud * 0.35 - 0.12, 0.0) * 0.6);
	RIM = 0.2;
}
