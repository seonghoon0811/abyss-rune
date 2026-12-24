// 날아가는 화살(RuneFx.arrow_mesh): 나무 살·쇠 촉·깃이 빛을 받는 물건이고, 촉에서 살 앞쪽까지만 달아올라 있다.
// UV = (깃 0 → 촉 1, 부분 0 살 · 1 촉 · 2 깃)
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform vec3 glow = vec3(1.0, 0.6, 0.24);
uniform float hot = 1.0;

void fragment() {
	bool head = UV.y > 0.5 && UV.y < 1.5;
	bool fletch = UV.y > 1.5;
	ALBEDO = head ? vec3(0.12, 0.11, 0.1) : (fletch ? vec3(0.42, 0.38, 0.3) : vec3(0.2, 0.14, 0.09));
	METALLIC = head ? 0.8 : 0.0;
	ROUGHNESS = head ? 0.35 : 0.8;
	EMISSION = glow * hot * (head ? 2.4 : pow(abs(UV.x), 3.0) * 0.8);
}
