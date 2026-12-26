// 물건에 박힌 룬 홈·광석·불기(g1.3.886): 한 색으로 고르게 빛나면 네온 조각으로 보였다. 식은 껍질 사이로 깊은 곳에서만 빛이 새고, 천천히 숨 쉰다.
shader_type spatial;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 hot : source_color = vec3(1.0, 0.5, 0.18);
uniform vec3 deep : source_color = vec3(0.5, 0.10, 0.02);
uniform float power = 1.0;
uniform float grain = 1.0;                  // 결의 촘촘함
uniform vec3 stretch = vec3(1.0);           // 나뭇결처럼 한쪽으로 늘일 때

varying vec3 at;
varying vec3 way;

void vertex() {
	at = VERTEX * stretch;
	way = abs(NORMAL);
}

vec4 tri(float k, vec3 off) {
	vec3 p = at * k * grain + off;
	vec3 b = pow(way, vec3(4.0));
	b /= b.x + b.y + b.z;
	return texture(noise_tex, p.zy) * b.x + texture(noise_tex, p.xz) * b.y + texture(noise_tex, p.xy) * b.z;
}

void fragment() {
	float n = tri(0.9, vec3(0.0, TIME * 0.012, 0.0)).r;
	float fine = tri(3.7, vec3(0.31)).g;
	float seam = 1.0 - smoothstep(0.0, 0.060, abs(n - 0.5 + (fine - 0.5) * 0.35));
	float pool = smoothstep(0.52, 0.84, n * 0.7 + fine * 0.4);
	float heat = clamp(seam * 0.85 + pool * 0.55, 0.0, 1.0);
	float breathe = 0.85 + 0.15 * sin(TIME * 1.7 + n * 9.0);
	ALBEDO = mix(vec3(0.030, 0.026, 0.024) + deep * 0.05, deep * 0.35, heat);
	ROUGHNESS = mix(0.85, 0.4, heat);
	SPECULAR = 0.3;
	EMISSION = (deep * heat * 0.8 + hot * pow(heat, 2.2) * 1.5) * power * breathe;
}
