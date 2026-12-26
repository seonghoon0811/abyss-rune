// 파내어 던진 흙·진흙·소금 덩이와 그 부스러기(g1.3.948): 젖은 얼룩, 알갱이, 박힌 잔돌. 한 색으로 칠한 덩이는 빚다 만 찰흙으로 보였다.
shader_type spatial;
#include "res://src/view/shaders/tumble.gdshaderinc"

uniform vec3 tone : source_color = vec3(0.33, 0.255, 0.18);
uniform float rough = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 at;
varying vec3 way;

void vertex() {
	at = VERTEX;
	way = NORMAL;
	VERTEX = tumbled(VERTEX, INSTANCE_CUSTOM.x);
	NORMAL = tumbled(NORMAL, INSTANCE_CUSTOM.x);
}

vec4 around(vec3 p, vec3 w) {
	return texture(noise_tex, p.zy) * w.x + texture(noise_tex, p.xz) * w.y + texture(noise_tex, p.xy) * w.z;
}

float spread(float x) {
	return clamp((x - 0.28) / 0.42, 0.0, 1.0);
}

void fragment() {
	vec3 w = pow(abs(way) + 0.001, vec3(3.0));
	w /= w.x + w.y + w.z;
	float damp = spread(around(at * 0.8 + 0.3, w).r);
	float lump = spread(around(at * 2.8, w).g);
	float grain = spread(around(at * 8.5, w).r);
	float high = lump * 0.6 + grain * 0.4;
	float grit = smoothstep(0.78, 0.90, spread(around(at * 4.1 + 0.6, w).b));          // 박힌 잔돌
	vec3 col = tone * mix(0.42, 1.12, lump) * mix(0.66, 1.10, damp) * (0.70 + 0.52 * grain);
	col = mix(col, vec3(dot(tone, vec3(0.34))) * 1.55, grit * 0.65);
	ALBEDO = col;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 slope = sign(det) * (dFdx(high) * r1 + dFdy(high) * r2);
	float near = 1.0 - smoothstep(0.012, 0.05, length(fwidth(at)));      // 몇 픽셀 안 되는 부스러기에서는 결이 줄무늬로 깨진다(g1.3.976)
	NORMAL = normalize(abs(det) * NORMAL - clamp(slope * 0.035 * near, -abs(det) * 0.9, abs(det) * 0.9));      // 울퉁불퉁한 겉
	ROUGHNESS = clamp(mix(rough, rough * 0.72, damp), 0.0, 1.0);
	SPECULAR = 0.3;
}
