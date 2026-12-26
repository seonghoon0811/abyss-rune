// 작은 등불(반디): 쇠 갓·살은 빛을 받는 쇠, 유리는 속이 들여다보이는 불. 불은 유리 겉이 아니라 가운데 심지 자리에 있어 도는 동안 유리 뒤에서 어긋나 보인다.
// 꼭짓점 색 r = 1 유리 / 0 쇠.
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
varying vec3 v_p;
varying vec3 v_eye;
varying float v_id;

void vertex() {
	v_p = VERTEX;
	v_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	v_id = fract(MODEL_MATRIX[3].x * 0.71 + MODEL_MATRIX[3].z * 0.37);
}

void fragment() {
	vec3 d = normalize(v_p - v_eye);
	// 심지(세로 짧은 불)까지 눈길이 얼마나 가까이 지나나
	float t = clamp(-dot(v_eye.xz, d.xz) / max(dot(d.xz, d.xz), 1e-4), 0.0, 100.0);
	vec3 q = v_eye + d * t;
	float h = clamp((q.y + 0.1) / 0.2, 0.0, 1.0);
	float n = textureLod(noise3, vec3(v_id * 7.0, q.y * 1.3 - clock * 0.9, clock * 0.3 + v_id), 0.0).g - 0.5;
	float r = length(q.xz + vec2(n, -n) * 0.09 * h) / mix(0.05, 0.012, h);
	float side = step(-0.13, q.y) * (1.0 - smoothstep(0.08, 0.16, q.y));
	float core = exp(-r * r * 0.7) * side;
	float halo = exp(-r * 0.42) * (0.75 + 0.7 * n);
	float soot = 0.55 + 0.45 * textureLod(noise3, v_p * 3.0 + v_id, 0.0).r;
	float glass = COLOR.r;
	ALBEDO = mix(vec3(0.05, 0.042, 0.036), vec3(0.03, 0.012, 0.004), glass);
	METALLIC = 0.6 * (1.0 - glass);
	ROUGHNESS = mix(0.55, 0.25, glass);
	EMISSION = glass * (vec3(1.0, 0.8, 0.46) * core * 3.4 + vec3(1.0, 0.36, 0.07) * (halo * 0.9 + 0.1) * soot);
}
