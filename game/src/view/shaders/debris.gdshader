// 튀는 돌 조각(g1.3.53): 여러 개 묶음 바위 조각. 묶음 색 = 돌 색, 묶음 덧값 r = 달궈진 정도(막 터진 조각은 호박빛으로 빛남).
shader_type spatial;
render_mode cull_back, shadows_disabled;

varying float v_hot;

void vertex() {
	v_hot = INSTANCE_CUSTOM.r;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	EMISSION = vec3(1.0, 0.42, 0.1) * v_hot * v_hot * 2.2;
}
