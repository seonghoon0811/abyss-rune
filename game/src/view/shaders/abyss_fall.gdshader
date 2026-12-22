// 떨어지는 모래(소리 없이 내리는 금빛 줄기): 위에서 아래로 갈수록 성기게 흩어진다. still = 멈춘 모래(그친 모래 장면).
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.86, 0.62, 0.36);
uniform float strength = 0.55;
uniform float height = 60.0;
uniform float t_pos = 0.0;    // 흐른 시간(AbyssView가 센다 — 멈추면 모래도 멈춘다)

void fragment() {
	float down = UV.y;
	float x = UV.x - 0.5;
	float w = mix(0.36, 0.5, down);
	float body = 1.0 - smoothstep(w * 0.55, w, abs(x));
	vec2 p = vec2(UV.x * 1.3, down * height * 0.028 - t_pos * 0.42);
	float s = texture(noise_rg, vec2(p.x * 2.4, p.y * 0.35)).r * 0.6 + texture(noise_rg, vec2(p.x * 6.0, p.y * 0.9 - t_pos * 0.1)).g * 0.4;
	float thin = smoothstep(mix(0.22, 0.52, down), mix(0.62, 0.86, down), s);
	float a = body * thin * smoothstep(0.0, 0.015, down) * (1.0 - smoothstep(0.55, 1.0, down));
	ALBEDO = tint * mix(1.0, 0.72, down);
	ALPHA = a * strength;
}
