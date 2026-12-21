// 맞은 순간 번쩍(g1.3.130): 네 갈래 빛살 + 흰 핵 + 둥근 번짐. 카메라를 보는 판 한 장(VfxKit.star).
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
	float grow = mix(0.55, 1.0, sqrt(t));
	float rays = exp(-abs(p.y) * 60.0) * exp(-abs(p.x) * 2.6 / grow) + exp(-abs(p.x) * 60.0) * exp(-abs(p.y) * 3.4 / grow);
	vec2 q = vec2(p.x + p.y, p.x - p.y) * 0.7071;
	rays += 0.35 * (exp(-abs(q.y) * 80.0) * exp(-abs(q.x) * 6.0) + exp(-abs(q.x) * 80.0) * exp(-abs(q.y) * 6.0));
	float core = exp(-r * r * 40.0);
	float halo = exp(-r * r * 6.0) * 0.35;
	float life = pow(1.0 - t, 2.0);
	vec3 col = vec3(1.0, 0.97, 0.9) * core * 2.0 + tint.rgb * (rays + halo);
	ALBEDO = col * energy * life;
}
