// 이름 있는 적이 지고 든 물건의 겉면(g1.3.489). 돌·나무·쇠·놋쇠가 저마다 제 결과 제 색을 갖는다.
// 물건 좌표 삼면 투영: 세계 좌표로 비추면 적이 걸을 때 무늬가 겉면을 미끄러진다.
// COLOR.rgb = 가림 × 덩어리 색 차이, COLOR.a = 0이면 깎인 모서리(tools/assets/named_kit.py _carve).
shader_type spatial;
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 base : source_color = vec3(0.4);          // 질감에 곱하는 색
uniform vec3 stain : source_color = vec3(0.2);         // 얼룩(녹·그을음·이끼 때)
uniform vec3 worn : source_color = vec3(0.6);          // 닳은 모서리
uniform float stain_amount : hint_range(0.0, 1.0) = 0.4;
uniform float uv_scale = 1.6;
uniform float grain = 0.0;                             // 1 = 모델 UV의 결을 따른다(나무)
uniform float cracked : hint_range(0.0, 1.0) = 0.0;    // 돌·흙그릇: 금과 떨어져 나간 거죽
uniform float normal_depth = 1.0;
uniform float metal = 0.0;
uniform float rough = 0.85;
uniform float painted = 0.0;                          // 1 = 색이 정점에 칠해진 물건(보스 방의 등·관·관짝·쇠창). COLOR.rgb가 곧 그 색이다(g1.3.971)
uniform float fill = 0.62;                             // 어두운 굴에서 형태가 죽지 않게 하는 하늘빛

varying vec3 opos;
varying vec3 onrm;

vec2 tri_noise(vec3 p, vec3 w) {
	return texture(noise_tex, p.zy).rg * w.x + texture(noise_tex, p.xz).rg * w.y + texture(noise_tex, p.xy).rg * w.z;
}

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
}

void fragment() {
	vec3 own = base;
	vec3 shade = COLOR.rgb;
	vec3 grime = stain;
	float ao = COLOR.r;
	float cracks = cracked;
	float iron = metal;
	float gloss = rough;
	if (painted > 0.5) {
		vec3 c = COLOR.rgb;
		float lum = dot(c, vec3(0.299, 0.587, 0.114));
		float tint = (max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b))) / max(max(c.r, max(c.g, c.b)), 0.001);
		float stony = smoothstep(0.10, 0.24, lum) * (1.0 - smoothstep(0.22, 0.45, tint));   // 옅고 빛깔 없는 것 = 돌, 어둡거나 누런 것 = 쇠와 놋쇠
		c *= 1.35 / (1.0 + 1.6 * max(lum - 0.10, 0.0) / 0.30);                              // 새로 깎은 흰 대리석과 금빛이 등불 밑에서 플라스틱으로 떴다
		c = mix(vec3(dot(c, vec3(0.333))), c, 0.78);
		own = base * c;
		grime = c * stain;
		shade = vec3(1.0);
		ao = 1.0;
		cracks = stony * 0.8;
		iron = mix(0.48, 0.0, stony);
		gloss = mix(0.46, 0.88, stony);
	}
	vec3 n = normalize(onrm);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 p = opos * uv_scale;
	vec3 col;
	vec3 on;
	if (grain > 0.5) {
		col = texture(albedo_tex, UV * uv_scale).rgb;
		vec2 t = (texture(normal_tex, UV * uv_scale).xy * 2.0 - 1.0) * normal_depth;
		vec3 a = normalize(cross(abs(n.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), n));
		on = normalize(n + a * t.x + cross(n, a) * t.y);
	} else {
		col = texture(albedo_tex, p.zy).rgb * w.x + texture(albedo_tex, p.xz).rgb * w.y + texture(albedo_tex, p.xy).rgb * w.z;
		vec2 tx = (texture(normal_tex, p.zy).xy * 2.0 - 1.0) * normal_depth;
		vec2 ty = (texture(normal_tex, p.xz).xy * 2.0 - 1.0) * normal_depth;
		vec2 tz = (texture(normal_tex, p.xy).xy * 2.0 - 1.0) * normal_depth;
		on = normalize(n + vec3(0.0, tx.y, tx.x) * w.x + vec3(ty.x, 0.0, ty.y) * w.y + vec3(tz.x, tz.y, 0.0) * w.z);
	}
	float grey = dot(col * own, vec3(0.299, 0.587, 0.114));
	float mid = dot(own, vec3(0.299, 0.587, 0.114));
	// 질감에서는 밝고 어두운 결만 가져오고 색은 재질이 정한다(사진의 회색이 모든 물건을 같은 얼룩으로 만들던 까닭)
	col = own * grey / max(mid, 0.001);
	float big = tri_noise(opos * 1.1, w).r;
	vec2 small = tri_noise(opos * 4.6 + 0.37, w);
	float fine = small.r;
	float s = smoothstep(0.62 - 0.45 * stain_amount, 0.80 - 0.30 * stain_amount, big * 0.65 + fine * 0.35 + (1.0 - ao) * 0.45);
	col = mix(col, grime * (0.55 + 0.9 * fine), s * step(0.001, stain_amount));
	// 오래 지고 다닌 물건: 얼룩덜룩하게 바래고, 위에서 흘러내린 때가 줄지고, 돌은 금이 가 있다. 고른 빛깔이면 갓 깎은 새것으로 보였다(g1.3.955)
	float fade = clamp((tri_noise(opos * 0.62 + 0.21, w).g - 0.30) / 0.40, 0.0, 1.0);
	float run = clamp((texture(noise_tex, vec2((opos.x + opos.z) * 2.3, opos.y * 0.28)).r - 0.30) / 0.40, 0.0, 1.0);
	col *= mix(0.52, 1.10, fade * 0.65 + big * 0.35) * mix(0.70, 1.08, smoothstep(0.15, 0.75, run));
	if (cracks > 0.0) {
		float line = abs(big * 0.72 + fine * 0.28 - 0.5);
		float thin = fwidth(line);
		float cut = (1.0 - smoothstep(0.004, 0.016 + thin, line)) * smoothstep(0.35, 0.7, fade);
		float chip = smoothstep(0.66, 0.74, small.g * 0.6 + fade * 0.4);          // 떨어져 나간 거죽
		col *= 1.0 - cracks * (0.78 * cut + 0.34 * chip);
	}
	float edge = (1.0 - COLOR.a) * smoothstep(0.46, 0.66, small.g * 0.6 + big * 0.4);   // 군데군데만 닳는다(고르면 흰 테두리 선으로 읽힌다)
	// 깎인 모서리는 1cm 남짓이라 게임 거리에서는 화소보다 가늘다 → 군데군데만 찍혀 흰 점선이 됐다(g1.3.558). 화소가 모서리보다 굵으면 지운다
	float px = -VERTEX.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	edge *= 1.0 - smoothstep(0.004, 0.011, px);
	col = mix(col, worn * (0.45 + 0.6 * fine), edge * 0.7);
	col = col * shade * mix(0.62, 1.0, ao);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(on, 0.0)).xyz);
	ALBEDO = col;
	METALLIC = iron * (1.0 - s * 0.85);
	ROUGHNESS = clamp(gloss + s * 0.25 - edge * 0.25, 0.2, 1.0);
	SPECULAR = 0.4;
	// 카메라가 위에서 내려다보므로 위를 보는 면을 제 색으로 밝힌다(몸에는 enemy_overlay의 edge_top이 같은 일을 한다)
	float up = (MODEL_MATRIX * vec4(on, 0.0)).y;
	EMISSION = col * fill * (0.35 + 1.5 * smoothstep(-0.1, 0.9, up));
}
