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
	ALBEDO = COLOR.rgb * mix(vec3(g), t, 0.3) * 1.7;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	float crack = smoothstep(0.42, 0.18, g);     // 어두운 결 = 갈라진 틈
	EMISSION = vec3(1.0, 0.32, 0.06) * v_hot * v_hot * (0.25 + 1.6 * crack);
}
