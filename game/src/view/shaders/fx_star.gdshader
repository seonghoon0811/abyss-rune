// 맞은 순간 번쩍(g1.3.130): 길이가 제각각인 가는 불침이 사방으로 터짐. 카메라를 보는 판 한 장(VfxKit.star).
// 옛 판 = 흐린 원 한 장(점 그림) → 참고작 타격 번쩍처럼 가는 빛살이 짧게 뻗었다 사라진다.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.7, 0.35, 1.0);
uniform float t = 0.0;        // 0 → 1 수명
uniform float energy = 4.0;
uniform float spin = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float c = cos(spin), s = sin(spin);
	p = vec2(c * p.x - s * p.y, s * p.x + c * p.y);
	float r = length(p);
	// 렌즈에 맺힌 십자별이 아니라 쇠가 부딪친 자리: 바늘이 고르지 않게 뻗고 뿌리부터 꺼진다
	float a = atan(p.y, p.x) / 6.2831853 + 0.5;
	float needles = 0.0;
	for (int k = 0; k < 2; k++) {
		float n = k == 0 ? 17.0 : 29.0;
		float id = floor(a * n);
		float h = fract(sin((id + spin * 91.7 + float(k) * 31.0) * 12.9898) * 43758.5453);
		float g = fract(sin((id + spin * 57.3 + float(k) * 11.0) * 78.233) * 24634.6345);
		float off = abs(fract(a * n) - 0.3 - 0.4 * g) / n * 6.2831853 * r;     // 바늘 가운데에서 떨어진 거리
		float far = (k == 0 ? 0.95 : 0.6) * h * h * sqrt(clamp(t * 5.0 + 0.15, 0.0, 1.0));
		float along = clamp(r / max(far, 0.01), 0.0, 1.0);
		needles += exp(-off * mix(130.0, 260.0, along)) * (1.0 - along) * smoothstep(t * 0.8 - 0.05, t * 0.8 + 0.1, along + 0.12) * step(r, far);
	}
	float core = exp(-r * r * 150.0) * (1.0 - smoothstep(0.0, 0.5, t));
	float halo = exp(-r * r * 9.0) * 0.12;
	float life = pow(abs(1.0 - t), 1.4);
	vec3 col = mix(tint.rgb, vec3(1.0, 0.95, 0.85), 0.5) * core * 0.4 + mix(tint.rgb, vec3(1.0, 0.95, 0.85), 0.15) * needles * 1.4 + tint.rgb * halo;
	ALBEDO = col * energy * life;
}
