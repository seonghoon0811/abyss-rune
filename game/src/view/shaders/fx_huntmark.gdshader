// 사냥감 자국: 땅에 그을어 새긴 발톱 자국 넷. 그을음 위에서 갈라진 숯불이 숨 쉬듯 달아올랐다 식는다(매끈한 주황 조각이 아니라 탄 땅).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler3D noise3 : filter_linear, repeat_enable;
varying vec3 v_at;

void vertex() {
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec3 n = textureLod(noise3, vec3(v_at.xz * 0.55, TIME * 0.12), 0.0).rgb;
	vec3 m = textureLod(noise3, vec3(v_at.xz * 1.7, TIME * 0.3), 0.0).rgb;
	p += (n.rg - 0.5) * 0.1;
	float r = length(p);
	float f = fract((atan(p.y, p.x) / 6.28318 + 0.5) * 4.0) / 0.74;
	float w = f < 1.0 ? 0.075 * sin(3.14159 * pow(abs(f), 0.6)) : -0.05;
	float d = abs(r - (0.86 - 0.24 * f * f)) - w;
	float burn = smoothstep(0.012, -0.03, d + (m.g - 0.5) * 0.16);
	float vein = smoothstep(0.075, 0.0, abs(m.r - 0.5)) + smoothstep(0.62, 0.8, n.b);
	float soot = smoothstep(0.13, -0.01, d + (n.g - 0.5) * 0.12);
	vec3 hot = mix(vec3(0.75, 0.09, 0.01), vec3(1.0, 0.62, 0.22), clamp(vein, 0.0, 1.0)) * (0.35 + 1.5 * vein);
	ALBEDO = mix(vec3(0.012, 0.009, 0.008), hot, burn * (0.3 + 0.7 * clamp(vein, 0.0, 1.0)));
	ALPHA = clamp(soot * 0.72 + burn * 0.28, 0.0, 1.0);
}
