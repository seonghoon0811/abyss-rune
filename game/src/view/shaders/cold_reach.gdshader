// 등불지기 망자의 식은 빛이 미치는 둘레(g1.3.835): 땅 위에 번진 옅은 빛. 끝자락만 조금 짙고 군데군데 끊겨 일렁인다.
// 고르게 칠한 하늘색 띠였을 때는 땅에 페인트를 부은 것처럼 보였다.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.5, 0.74, 1.0);
uniform float reach = 7.0;        // 반지름(m)

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	float d = length(at) / reach;
	float slow = texture(noise_tex, at * 0.045 + vec2(TIME * 0.006, 0.0)).r;
	float fine = texture(noise_tex, at * 0.21 - vec2(0.0, TIME * 0.018)).r;
	float ragged = d + (slow - 0.5) * 0.10;                                       // 원이 아니라 번진 가장자리
	float lip = smoothstep(0.86, 0.95, ragged) * (1.0 - smoothstep(0.95, 0.99, ragged));
	float broken = smoothstep(0.44, 0.70, slow * 0.55 + fine * 0.45 + 0.06);
	float wash = smoothstep(0.25, 0.95, ragged) * (1.0 - smoothstep(0.95, 0.99, ragged)) * 0.10;
	float on = (lip * broken * (0.55 + 0.45 * fine) + wash * (0.4 + fine)) * (1.0 - smoothstep(0.97, 1.0, d));
	ALBEDO = tint * on * 0.085;
}
