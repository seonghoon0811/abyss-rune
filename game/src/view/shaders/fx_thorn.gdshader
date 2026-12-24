// 가시 지옥의 가시(BoltFx): 땅을 뚫고 비틀리며 솟았다가 재로 부서져 내린다. 밑동은 검보라, 끝은 은백.
// 개체 변환 = 자리·기울기·크기. INSTANCE_CUSTOM = (태어난 때, 수명, 씨, 끝 빛)
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
varying float v_h;
varying float v_age;
varying float v_out;
varying float v_seed;
varying float v_lit;
varying vec3 v_o;

void vertex() {
	float age = clock - INSTANCE_CUSTOM.x;
	float life = INSTANCE_CUSTOM.y;
	v_h = VERTEX.y;
	v_seed = INSTANCE_CUSTOM.z;
	v_lit = INSTANCE_CUSTOM.w;
	v_age = age;
	v_out = smoothstep(life - 0.55, life, age);
	float up = clamp(age / 0.09, 0.0, 1.0);
	up = up < 1.0 ? up * 1.12 : 1.0 + 0.12 * exp(-(age - 0.09) * 16.0) * cos((age - 0.09) * 40.0);   // 솟는 힘에 떤다
	float on = age >= 0.0 && age < life ? 1.0 : 0.0;
	float g = clamp(up * 1.25 - v_h * 0.25, 0.0, 1.15);
	vec3 p = VERTEX;
	p.xz *= mix(0.35, 1.0, clamp(up, 0.0, 1.0));
	p.y *= g;
	v_o = VERTEX * vec3(1.0, 2.2, 1.0) + v_seed;
	VERTEX = p * on;
}

void fragment() {
	float n = textureLod(noise3, v_o * 0.32, 0.0).r;
	float f = textureLod(noise3, v_o * 1.1, 0.0).g;
	if (v_out > 0.0 && n * 0.7 + f * 0.3 < v_out * 1.15 - 0.1 + (v_h - 0.5) * 0.2) {
		discard;
	}
	float tip = smoothstep(0.55, 1.0, v_h + (f - 0.5) * 0.25);
	vec3 bark = mix(vec3(0.035, 0.02, 0.05), vec3(0.13, 0.06, 0.17), f);
	ALBEDO = mix(bark, vec3(0.72, 0.72, 0.8), tip);
	METALLIC = tip * 0.6;
	ROUGHNESS = mix(0.62, 0.28, tip);
	float seam = pow(clamp(1.0 - abs(n - 0.5) * 7.0, 0.0, 1.0), 3.0) * (1.0 - tip);
	float edge = v_out > 0.0 ? smoothstep(0.12, 0.0, n * 0.7 + f * 0.3 - (v_out * 1.15 - 0.1 + (v_h - 0.5) * 0.2)) : 0.0;
	EMISSION = vec3(0.55, 0.2, 0.95) * (seam * (0.12 + 0.75 * exp(-v_age * 4.0)) * v_lit + edge * 1.2);
}
