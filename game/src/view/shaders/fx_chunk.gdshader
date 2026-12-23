// 터질 때 솟구쳐 떨어지는 돌덩이(BoomFx): 깨진 면이 달아올랐다가 식고, 땅에 떨어져 잠깐 뒹군 뒤 가라앉는다.
// 개체 변환: 원점 = 던진 자리, x축 = 처음 속도, y축 = (태어난 때, 수명, 크기 m), z축 = 도는 축(길이 = rad/s)
// COLOR.rgb = 달아오른 빛깔, a = 밝기. INSTANCE_CUSTOM.x = 씨, y = 길쭉함
shader_type spatial;
render_mode cull_back, depth_draw_opaque, skip_vertex_transform;

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
const float G = 17.0;
varying vec3 v_o;
varying vec3 v_n;
varying float v_t;

mat3 spin(vec3 a, float t) {
	float c = cos(t), s = sin(t), o = 1.0 - c;
	return mat3(vec3(o * a.x * a.x + c, o * a.x * a.y + a.z * s, o * a.x * a.z - a.y * s),
		vec3(o * a.x * a.y - a.z * s, o * a.y * a.y + c, o * a.y * a.z + a.x * s),
		vec3(o * a.x * a.z + a.y * s, o * a.y * a.z - a.x * s, o * a.z * a.z + c));
}

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 l = MODEL_MATRIX[1].xyz;
	vec3 ax = MODEL_MATRIX[2].xyz;
	float age = clock - l.x;
	float on = age >= 0.0 && age < l.y ? 1.0 : 0.0;
	float land = (v.y + sqrt(v.y * v.y + 2.0 * G * max(o.y, 0.0))) / G;
	float t1 = min(age, land);
	vec3 p = o + v * t1 + vec3(0.0, -0.5 * G * t1 * t1, 0.0);
	float t2 = clamp(age - land, 0.0, 0.32);          // 한 번 튄다
	p.xz += v.xz * 0.45 * t2;
	p.y = max(p.y, 0.0) + max(t2 * (0.32 - t2), 0.0) * 5.0;
	float rate = max(length(ax), 0.01);
	mat3 m = spin(ax / rate, rate * (t1 + t2 * 0.6));
	float size = l.z * on * (1.0 - smoothstep(l.y * 0.8, l.y, age));
	vec3 q = VERTEX * vec3(1.0, 1.0 + INSTANCE_CUSTOM.y, 0.75);
	v_o = VERTEX + INSTANCE_CUSTOM.x;
	v_n = NORMAL;
	v_t = age;
	VERTEX = (VIEW_MATRIX * vec4(p + m * q * size + vec3(0.0, size * 0.25, 0.0), 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(m * NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 w = abs(v_n);
	vec3 t = w.x > w.y && w.x > w.z ? texture(rock, v_o.yz * 0.55).rgb : (w.y > w.z ? texture(rock, v_o.xz * 0.55).rgb : texture(rock, v_o.xy * 0.55).rgb);
	float n = textureLod(noise3, v_o * 0.23, 0.0).r;
	float n2 = textureLod(noise3, v_o * 0.7, 0.0).g;
	float seam = pow(clamp(1.0 - abs(n * 0.7 + n2 * 0.3 - 0.5) * 2.6, 0.0, 1.0), 5.0);
	float side = smoothstep(0.1, 0.75, dot(normalize(v_n), normalize(vec3(0.4, -0.8, 0.3))));   // 땅에서 뜯긴 아랫면
	float cool = exp(-v_t * (1.4 + 1.6 * n));
	ALBEDO = t * 0.075;
	ROUGHNESS = 0.92;
	EMISSION = COLOR.rgb * COLOR.rgb * COLOR.a * smoothstep(0.25, 0.8, side * (0.4 + n2)) * 1.6 * cool;
}
