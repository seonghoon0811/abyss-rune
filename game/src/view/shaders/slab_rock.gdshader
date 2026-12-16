// 솟구친 돌판(g1.3.56 이펙트 기준 — 재료 '부서진 땅'): 내려찍은 둘레에서 땅이 판째로 들려 솟는다.
// 판은 움직이므로 물체 좌표 삼면 투영(질감이 판에 붙어 다님). 땅 밑에 묻혀 있던 아래쪽은 달궈졌다 식는다(heat).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.34, 0.32, 0.3);
uniform float uv_scale = 1.6;
uniform float heat = 0.0;          // 0~1: 처음 달궈짐 → 식음
uniform float top_y = 0.0;         // 물체 좌표에서 '원래 땅 겉' 높이(이보다 아래가 땅속이던 면)

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(ln), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = lp * uv_scale;
	vec3 c = texture(albedo_tex, p.zy).rgb * w.x + texture(albedo_tex, p.xz).rgb * w.y + texture(albedo_tex, p.xy).rgb * w.z;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(g), c, 0.35) * tint * 2.0;
	// 땅속이던 면(위 겉면이 아닌 옆·아래)은 흙·그을음으로 더 어둡게
	float under = smoothstep(top_y - 0.02, top_y - 0.16, lp.y);
	c *= mix(1.0, 0.5, under);
	float deep = smoothstep(top_y - 0.12, top_y - 0.3, lp.y);   // 가장 깊이 묻혀 있던 아랫단만 달궈짐
	ALBEDO = c;
	ROUGHNESS = 0.92;
	float hot = deep * heat;
	EMISSION = vec3(0.9, 0.22, 0.04) * hot * hot * 1.4;
}
