// 총구에서 튀는 빈 룬 탄피(BoltFx): 청동 통이 빙글 돌며 떨어져 한 번 튀고 뒹군다. 속은 막 쏜 열로 잠깐 달아 있다.
// 개체 변환은 fx_chunk와 같다: 원점 = 던진 자리, x축 = 처음 속도, y축 = (태어난 때, 수명, 크기 m), z축 = 도는 축(길이 = rad/s)
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, skip_vertex_transform;

uniform float clock = 0.0;
const float G = 17.0;
varying float v_t;
varying float v_in;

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
	float t2 = clamp(age - land, 0.0, 0.34);
	p.xz += v.xz * 0.5 * t2;
	p.y = max(p.y, 0.0) + max(t2 * (0.34 - t2), 0.0) * 7.0;
	float rate = max(length(ax), 0.01);
	mat3 m = spin(ax / rate, rate * (t1 + t2 * 0.7));
	float size = l.z * on * (1.0 - smoothstep(l.y * 0.85, l.y, age));
	v_t = age;
	v_in = UV.y;
	VERTEX = (VIEW_MATRIX * vec4(p + m * VERTEX * size + vec3(0.0, size * 0.3, 0.0), 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(m * NORMAL, 0.0)).xyz);
}

void fragment() {
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	float ring = smoothstep(0.42, 0.46, abs(v_in - 0.5));
	ALBEDO = mix(vec3(0.62, 0.4, 0.15), vec3(0.3, 0.17, 0.07), ring);
	METALLIC = 0.75;
	ROUGHNESS = 0.38;
	EMISSION = vec3(1.0, 0.5, 0.16) * (FRONT_FACING ? 0.25 : 1.6) * exp(-v_t * 5.0);
}
