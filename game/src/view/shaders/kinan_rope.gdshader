// 키난의 줄(g1.3.749): 세 가닥으로 꼰 금빛 섬유. 오백예순아홉 사람의 이름이 줄을 따라 천천히 흘러가고, 당기면 빨라진다.
// span = 1이면 원통(UV.y = 길이 0~1)을 a에서 b까지 휘어 놓는다(sag = 가운데가 처지는 m, 음수면 들린다). 0이면 메시 그대로.
shader_type spatial;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float span = 0.0;
uniform vec3 a = vec3(0.0);
uniform vec3 b = vec3(0.0, 1.0, 0.0);
uniform float sag = 0.0;
uniform float thick = 0.05;
uniform float shake = 0.0;       // 튕긴 줄의 떨림(m)
uniform float len = 4.0;         // 꼬임을 셀 길이(m)
uniform float flow = 0.0;        // 이름이 흘러간 거리(m)
uniform float glow = 0.25;       // 흐르는 이름의 밝기
uniform vec4 tint : source_color = vec4(0.60, 0.49, 0.33, 1.0);

varying float along;

vec3 way(float t) {
	vec3 p = mix(a, b, t);
	p.y -= sag * 4.0 * t * (1.0 - t);
	p += vec3(0.5, 1.0, 0.5) * shake * sin(t * 3.14159) * sin(TIME * 70.0 + t * 9.0);
	return p;
}

void vertex() {
	along = UV.y * len;
	if (span > 0.5) {
		float t = UV.y;
		vec3 p = way(t);
		vec3 d = normalize(way(min(t + 0.02, 1.0)) - way(max(t - 0.02, 0.0)));
		vec3 u = normalize(cross(d, abs(d.y) > 0.93 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
		vec3 v = cross(d, u);
		vec3 n = u * VERTEX.x + v * VERTEX.z;
		VERTEX = p + n * thick;
		NORMAL = n;
		TANGENT = d;
	}
}

void fragment() {
	float ply = fract(UV.x * 3.0 + along * 2.4);           // 세 가닥이 감아 돈다
	float round_ = sin(ply * 3.14159);
	float fiber = texture(noise_tex, vec2(UV.x * 2.0 + along * 0.9, along * 0.35)).r;
	float worn = texture(noise_tex, vec2(along * 0.11, UV.x * 0.3)).g;
	ALBEDO = tint.rgb * mix(0.40, 1.0, pow(max(round_, 0.0), 0.7)) * (0.55 + 0.75 * fiber) * mix(0.7, 1.12, worn) * mix(vec3(0.34, 0.25, 0.20), vec3(1.0), COLOR.r);
	ROUGHNESS = 0.78;
	SPECULAR = 0.28;
	float name = smoothstep(0.80, 0.93, texture(noise_tex, vec2((along - flow) * 0.16, 0.37)).r);
	EMISSION = vec3(1.0, 0.74, 0.34) * (name * glow * 2.6 + 0.10 * glow) * (1.0 - 0.55 * round_);   // 빛은 꼬임의 골에서 샌다
	NORMAL_MAP = vec3(0.5 + 0.42 * cos(ply * 3.14159), 0.5 + 0.18 * (fiber - 0.5), 1.0);
	NORMAL_MAP_DEPTH = 0.8;
}
