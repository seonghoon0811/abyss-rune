// 튀는 돌 조각(g1.3.53, g1.3.56 돌 질감): 여러 개 묶음 바위 조각. 묶음 색 = 돌 색, 묶음 덧값 r = 달궈진 정도(막 터진 조각은 잿불빛으로 빛남).
// g1.3.56: 단색이면 종이 조각처럼 보였다 → 물체 좌표 삼면 투영 돌 질감(조각에 붙어 같이 돎) + 달궈진 빛은 갈라진 결(어두운 곳)에만.
shader_type spatial;
render_mode cull_back, shadows_disabled;

uniform sampler2D rock_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float uv_scale = 3.0;

varying float v_hot;
varying vec3 lp;
varying vec3 ln;

void vertex() {
	v_hot = INSTANCE_CUSTOM.r;
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(ln), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = lp * uv_scale;
	vec3 t = texture(rock_tex, p.zy).rgb * w.x + texture(rock_tex, p.xz).rgb * w.y + texture(rock_tex, p.xy).rgb * w.z;
	float g = dot(t, vec3(0.3, 0.59, 0.11));
	ALBEDO = COLOR.rgb * mix(vec3(g), t, 0.3) * 1.15;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	// 달궈진 빛은 갈라진 금에만: 돌 전체가 주황이면 색종이 조각처럼 보였다
	vec3 c = lp * 5.0 + sin(lp.yzx * 9.0) * 0.6;
	float crack = smoothstep(0.16, 0.0, abs(sin(c.x + sin(c.y * 1.3)) * 0.6 + sin(c.z * 1.1 + c.y) * 0.4)) * smoothstep(0.55, 0.2, g);
	EMISSION = mix(vec3(0.9, 0.16, 0.02), vec3(2.6, 1.0, 0.22), crack * v_hot) * v_hot * (0.015 + 1.3 * crack);
}
