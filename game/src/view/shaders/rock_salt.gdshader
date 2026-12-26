// 땅속에서 밀려 올라온 소금 덩이(g1.3.944): 켜켜이 앉은 뿌연 켜, 반듯하게 쪼개진 면, 밑동부터 올라온 흙물. 원점은 땅.
// 전에는 녹슨 놋쇠 재질을 빌려 써서 얼룩무늬를 칠한 나무토막으로 보였다.
shader_type spatial;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 at;
varying vec3 way;

void vertex() {
	at = VERTEX;
	way = NORMAL;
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
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 deep = at - look * 0.06;                                    // 속은 눈을 따라 밀려 비쳐 보인다
	float big = spread(around(deep * 0.55 + 0.2, w).r);
	float mid = spread(around(at * 1.9, w).g);
	float grain = spread(around(at * 9.0, w).r);
	float layer = spread(texture(noise_tex, vec2(deep.y * 1.6 + deep.x * 0.25 + big * 0.12, 0.37)).r);      // 해마다 앉은 켜
	float seam = abs(fract(at.y * 1.7 + at.x * 0.9 + big * 0.35) * 2.0 - 1.0);
	float cut = smoothstep(0.955, 0.995, seam) * smoothstep(0.35, 0.65, mid);                                  // 쪼개진 금
	vec3 col = mix(vec3(0.105, 0.112, 0.118), vec3(0.330, 0.345, 0.350), layer * 0.30 + big * 0.70);
	col = mix(col, vec3(0.250, 0.170, 0.150), smoothstep(0.60, 0.95, big) * smoothstep(0.5, 0.9, layer) * 0.45);   // 쇳물이 밴 붉은 켜
	col *= 0.62 + 0.38 * mid + 0.22 * grain;
	col = mix(col, vec3(0.050, 0.043, 0.038), cut * 0.75);
	float mud = smoothstep(0.95, 0.10, at.y + (mid - 0.5) * 0.7);
	float run = smoothstep(0.62, 0.80, spread(around(at * vec3(2.6, 0.35, 2.6), w).g)) * smoothstep(2.2, 0.4, at.y);
	float dirt = clamp(mud * 0.9 + run * 0.6, 0.0, 0.93);
	col = mix(col, vec3(0.052, 0.040, 0.030) * (0.6 + 0.8 * grain), dirt);
	float bare = 1.0 - dirt;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = col + vec3(0.10, 0.098, 0.09) * rim * bare;
	ROUGHNESS = mix(0.92, mix(0.16, 0.60, grain), bare);
	SPECULAR = 0.5;
}
