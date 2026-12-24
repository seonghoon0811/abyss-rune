// 그을린 등피 속에서 타는 식은 불(g1.3.561): 오르엔의 등불, 이름 있는 적의 장대 등불. 고른 하늘색 겉면은 색종이로 읽혔다.
// 겉면의 점에서 눈길을 이어 등 한가운데 선 불꽃 판에 닿은 자리를 그린다(어느 쪽에서 보아도 속에 있다).
shader_type spatial;

uniform vec3 middle;                                       // 등피 가운데(물건 좌표)
uniform vec3 extent = vec3(0.05);                          // 등피 반 크기
uniform vec3 core : source_color = vec3(0.72, 0.90, 1.0);
uniform vec3 body : source_color = vec3(0.16, 0.42, 1.0);
uniform vec3 glass : source_color = vec3(0.10, 0.13, 0.17);
uniform float power = 1.0;

varying vec3 at;
varying flat vec3 eye;

float hash1(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float wave(float x) {
	float i = floor(x);
	float f = x - i;
	return mix(hash1(i), hash1(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 dir = normalize(at - eye);
	vec3 n = normalize(vec3(eye.x - middle.x, 0.0, eye.z - middle.z) + vec3(1e-5));
	vec3 q = at + dir * clamp(dot(middle - at, n) / min(dot(dir, n), -0.15), 0.0, extent.y * 2.0);
	float y = (q.y - middle.y) / extent.y * 0.5 + 0.5;
	float x = dot(q - middle, vec3(n.z, 0.0, -n.x)) / max(extent.x, extent.z);
	float sway = (wave(y * 2.2 - TIME * 1.9) - 0.5) * 0.7 * y + (wave(y * 5.0 - TIME * 4.1) - 0.5) * 0.25 * y;
	float up = clamp((y - 0.10) / (0.72 + 0.16 * wave(TIME * 3.3)), 0.0, 1.0);
	float wide = 0.72 * sqrt(up) * pow(abs(1.0 - up), 0.75) * 1.55;
	float d = abs(x + sway) / max(wide, 0.02);
	float fire = (1.0 - smoothstep(0.55, 1.0, d)) * step(0.001, up) * step(up, 0.999);
	float heart = (1.0 - smoothstep(0.10, 0.55, d)) * (1.0 - smoothstep(0.25, 0.75, up));
	float halo = exp(-3.0 * (x * x + (y - 0.40) * (y - 0.40) * 3.0));
	float soot = smoothstep(0.45, 1.0, y);
	ALBEDO = glass * (1.0 - 0.8 * soot);
	ROUGHNESS = 0.25;
	SPECULAR = 0.5;
	EMISSION = (body * halo * 0.16 * (1.0 - 0.7 * soot) + mix(body * 0.8, core, heart) * fire) * power;
}
