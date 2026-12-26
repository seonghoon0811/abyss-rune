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
uniform float torn : hint_range(0.0, 1.0) = 0.0;       // 해진 옷(망자, g1.3.918): 닳아 뚫린 자리로 거죽이 비치고, 마른 얼룩과 풀린 실밥이 남는다
uniform float mangy : hint_range(0.0, 1.0) = 0.0;      // 털 빠지고 헌 짐승 가죽(g1.3.920): 얼룩덜룩한 거죽, 짓무른 데, 주름에 낀 때
uniform float sac : hint_range(0.0, 1.0) = 0.0;        // 알이 찬 배(균열의 어미, g1.3.928): 정점 색이 옅은 자리만 얇은 막이 되어 알과 핏줄이 비친다
uniform float glut : hint_range(0.0, 2.0) = 0.0;       // 삼킨 빛(빛 먹은 큰 사슴, g1.3.949): 가죽이 얇은 데로 배어 나온다
uniform float horn : hint_range(0.0, 1.0) = 0.0;       // 뿔·이빨·발톱(g1.3.931): 자란 마디, 결을 따라 튼 금, 골에 낀 검은 때
uniform float rag_scale = 1.0;                          // 해진 무늬만 잘게(몸마다 옷 좌표의 크기가 다르다)
uniform vec3 under : source_color = vec3(0.36, 0.29, 0.25);

varying float low;

vec2 cell(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float spread(float x) {   // 잡음은 가운데에 몰려 있다: 넓게 펴야 얼룩이 보인다
	return clamp((x - 0.30) / 0.40, 0.0, 1.0);
}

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
	float hole = 0.0;
	if (torn > 0.0) {
		uv *= rag_scale;
		float wear = spread(texture(noise_tex, uv * 0.42 + 0.61).r) * 0.72 + spread(texture(noise_tex, uv * 1.7 + 0.2).g) * 0.28;
		float at = mix(1.20, 0.86, torn);
		hole = smoothstep(at, at + 0.03, wear);
		float fray = smoothstep(at - 0.16, at, wear) * (1.0 - hole);
		float thread = spread(texture(noise_tex, vec2(uv.x * 7.0, uv.y * 0.7)).g);
		float fold = spread(texture(noise_tex, vec2(uv.x * 1.1 + 0.3, uv.y * 0.22)).r);                 // 세로로 진 구김에 낀 때
		col *= mix(1.0, 0.55 + 0.80 * fold, torn);
		col *= mix(1.0, 0.75 + 0.5 * thread, torn);
		float dried = smoothstep(0.62, 0.80, spread(texture(noise_tex, uv * 0.26 + 0.83).g));            // 말라붙은 피와 재
		col = mix(col, vec3(0.040, 0.026, 0.021), dried * 0.75 * torn);
		col = mix(col, col * mix(0.35, 2.2, thread), fray * torn);
		col = mix(col, under * (0.25 + 0.9 * fine) * mix(0.45, 1.0, smoothstep(at + 0.03, at + 0.12, wear)), hole);   // 뚫린 가장자리는 그늘진다
	}
	if (mangy > 0.0) {
		vec2 hv = UV * rag_scale;
		float pat = spread(texture(noise_tex, hv * 0.21 + 0.17).r) * 0.65 + spread(texture(noise_tex, hv * 0.63 + 0.71).g) * 0.35;
		float crease = spread(texture(noise_tex, hv * 0.97 + 0.29).r) * 0.6 + spread(texture(noise_tex, hv.yx * 1.63).g) * 0.4;
		col *= mix(1.0, mix(0.42, 1.18, smoothstep(0.10, 0.90, pat)), mangy);
		col *= mix(1.0, 0.62 + 0.62 * crease, mangy);
		float sore = smoothstep(0.82, 1.0, spread(texture(noise_tex, hv * 0.41 + 0.47).g)) * smoothstep(0.25, 0.6, pat);
		col = mix(col, vec3(0.072, 0.030, 0.022) * (0.45 + 0.9 * crease), sore * 0.65 * mangy);
	}
	if (horn > 0.0) {
		float grow = spread(texture(noise_tex, vec2(uv.x * 0.35, uv.y * 3.1)).r);                       // 마디: 위아래로 좁게 겹친다
		float split = spread(texture(noise_tex, vec2(uv.x * 2.9 + 0.4, uv.y * 0.30)).g);                // 결을 따라 튼 금
		float yellow = spread(texture(noise_tex, uv * 0.8 + 0.71).g);
		col *= mix(1.0, (0.40 + 0.95 * grow) * (0.62 + 0.55 * split), horn);
		col *= mix(vec3(1.0), mix(vec3(0.66, 0.57, 0.46), vec3(0.98, 0.95, 0.89), yellow), horn);
		col = mix(col, vec3(0.020, 0.014, 0.010), horn * 0.75 * smoothstep(0.30, 0.04, grow * 0.6 + split * 0.4));
	}
	float wet = 0.0;
	if (sac > 0.0) {
		wet = sac * smoothstep(0.11, 0.19, dot(COLOR.rgb, vec3(0.333))) * COLOR.a;   // 알파 0 = 뼈(집게 이빨)
		vec2 q = UV * 3.7 + (mid - 0.5) * 0.8;
		vec2 home = floor(q);
		float near = 9.0;
		float who = 0.0;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 g = home + vec2(float(x), float(y));
				vec2 h = cell(g);
				float far = length(g + 0.2 + h * 0.6 - q);
				if (far < near) {
					near = far;
					who = h.y;
				}
			}
		}
		float girth = 0.26 + 0.16 * who;                                       // 알의 크기가 저마다 다르다
		float egg = smoothstep(girth, girth - 0.18, near) * step(0.22, who);
		float halo = smoothstep(0.13, 0.0, abs(near - girth)) * step(0.22, who);   // 알에 밀려 얇아진 막
		float v1 = abs(texture(noise_tex, UV * 0.46 + 0.05).r - 0.5);
		float v2 = abs(texture(noise_tex, UV * 1.15 + 0.43).g - 0.5);
		float vein = max(1.0 - smoothstep(0.004, 0.022, v1), 0.65 * (1.0 - smoothstep(0.004, 0.026, v2)));
		vec3 skin = mix(vec3(0.030, 0.014, 0.020), vec3(0.100, 0.056, 0.054), spread(big * 0.6 + mid.r * 0.4));
		skin = mix(skin, vec3(0.150, 0.070, 0.074), halo * 0.55);
		skin = mix(skin, vec3(0.010, 0.004, 0.013), egg * 0.88);
		skin = mix(skin, vec3(0.022, 0.004, 0.012), vein * 0.8 * (1.0 - egg * 0.6));
		col = mix(col, skin * (0.75 + 0.5 * fine), wet);
	}
	if (glut > 0.0) {
		vec2 gv = UV * rag_scale;
		float swim = texture(noise_tex, gv * 0.085 + vec2(0.13, TIME * 0.010)).r * 0.75 + texture(noise_tex, gv * 0.21 - vec2(TIME * 0.014, 0.0)).g * 0.25;
		float thin = smoothstep(0.38, 0.70, swim);                                                       // 얇은 데로 넓게 번진다. 경계가 서면 표범 무늬가 된다
		float hair = mix(0.25, 1.0, spread(texture(noise_tex, gv * vec2(3.1, 0.8)).g)) * mix(1.0, 0.35, dirt);      // 털과 때에 가려 고르지 않다
		float full = 0.80 + 0.20 * sin(TIME * 1.1 + swim * 3.0);                                         // 삼킨 빛이 숨에 맞춰 찬다
		EMISSION = mix(vec3(0.20, 0.080, 0.020), vec3(0.86, 0.58, 0.24), thin * thin * thin) * thin * hair * full * glut;
	}
	ALBEDO = col;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = mix(clamp(rough + dirt * 0.25, 0.0, 1.0), 0.26 + 0.22 * fine, wet);
	METALLIC = metal * (1.0 - dirt * 0.85);
	SPECULAR = mix(spec, 0.6, wet);
	RIM = rim_light * (1.0 - dirt * 0.6) * (1.0 - hole);
	RIM_TINT = 0.6;
}
