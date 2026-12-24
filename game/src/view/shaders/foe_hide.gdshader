// 새로 빚은 적·보스 몸의 살·천·쇠·돌(g1.3.560). 색은 정점 색에 있고, 그 위에 잿빛 세상의 때를 얹는다:
// 물 빠진 색 · 얼룩 · 그을음 · 발치의 진흙 · 돌의 금. 고른 색 한 판이면 플라스틱 인형으로 읽혔다.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 tone = vec4(1.0);                         // 정점 색에 곱하는 밝기(1을 넘을 수 있어 색이 아니라 수)
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float normal_depth = 0.9;
uniform float rough = 0.9;
uniform float metal = 0.0;
uniform float spec = 0.2;
uniform float rim_light = 0.35;
uniform float keep_color : hint_range(0.0, 1.0) = 0.5;  // 남은 채도
uniform vec3 stain : source_color = vec3(0.20, 0.17, 0.14);
uniform float stain_amount : hint_range(0.0, 1.0) = 0.6;
uniform float cracks : hint_range(0.0, 1.0) = 0.0;
uniform float uv_scale = 1.0;

varying float low;

void vertex() {
	low = VERTEX.y;
}

void fragment() {
	vec3 col = COLOR.rgb * tone.rgb * texture(albedo_tex, UV).rgb;
	float grey = dot(col, vec3(0.30, 0.59, 0.11));
	col = mix(vec3(grey) * vec3(1.03, 1.0, 0.95), col, keep_color);
	vec2 uv = UV * uv_scale;
	float big = texture(noise_tex, uv * 0.23 + 0.11).r;
	vec2 mid = texture(noise_tex, uv * 0.9 + 0.37).rg;
	float fine = texture(noise_tex, uv * 3.7).g;
	float blot = smoothstep(0.42, 0.66, big * 0.55 + mid.r * 0.35 + fine * 0.10);
	float mud = smoothstep(0.62, 0.02, low + (mid.g - 0.5) * 0.35);   // 발치에서 올라온 진흙과 재
	float dirt = clamp(blot * stain_amount + mud * 0.75, 0.0, 0.92);
	col = mix(col, stain * (0.35 + 0.65 * grey + 0.5 * fine), dirt);
	col *= 0.72 + 0.56 * mix(mid.r, fine, 0.45);
	if (cracks > 0.0) {   // 돌의 금: 두 잡음이 같아지는 가는 줄
		float line = abs(big * 0.6 + mid.r * 0.4 - 0.5);
		float w = fwidth(line);
		col *= 1.0 - cracks * 0.8 * (1.0 - smoothstep(0.004, 0.018 + w, line));
	}
	ALBEDO = col;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = clamp(rough + dirt * 0.25, 0.0, 1.0);
	METALLIC = metal * (1.0 - dirt * 0.85);
	SPECULAR = spec;
	RIM = rim_light * (1.0 - dirt * 0.6);
	RIM_TINT = 0.6;
}
