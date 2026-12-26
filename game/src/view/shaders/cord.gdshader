shader_type spatial;
render_mode cull_disabled;   // 그물의 줄은 얇은 띠라 뒷면도 그린다
// 꼰 줄: COLOR.r = 가닥 사이 골(0)과 등(1). 심지는 군데군데만 속불이 산다(통째로 빛나면 구운 관처럼 보였다, g1.3.873).
uniform vec3 tint : source_color = vec3(0.42, 0.35, 0.25);
uniform vec3 deep : source_color = vec3(0.10, 0.08, 0.06);
uniform float ember = 0.0;
varying vec3 at;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.99, 78.23, 37.72))) * 43758.5);
}

float lump(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(hash(i), hash(i + vec3(1, 0, 0)), hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)));
	vec4 b = vec4(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)));
	vec4 c = mix(a, b, f.y);
	return mix(mix(c.x, c.y, f.x), mix(c.z, c.w, f.x), f.z);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = mod(at, 256.0);   // 큰 지도에서도 결이 뭉개지지 않게
	float worn = lump(p * 5.0) * 0.6 + lump(p * 17.0) * 0.4;
	float back = smoothstep(0.1, 0.9, COLOR.r);
	ALBEDO = mix(deep, tint * (0.6 + 0.7 * worn), back);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	float lit = smoothstep(0.60, 0.82, lump(p * 2.6 + vec3(0.0, TIME * 0.35, 0.0)) * 0.75 + worn * 0.3);
	EMISSION = mix(vec3(0.75, 0.10, 0.015), vec3(1.0, 0.42, 0.10), lit) * lit * (0.45 + 0.55 * (1.0 - back)) * ember;
}
