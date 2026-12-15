// 체력·룬빛 구슬(디아블로·POE식 둥근 병): 어두운 유리 속에서 액체가 차오른 높이(fill)만큼 출렁인다.
// 액체 윗면 물결 + 안쪽 소용돌이 결 + 유리 반사 한 점 + 가장자리 그늘. 쇠 테두리는 ActionBar가 따로 그린다.
shader_type canvas_item;

uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec4 liquid : source_color = vec4(0.5, 0.08, 0.07, 1.0);
uniform vec4 liquid_hi : source_color = vec4(0.95, 0.35, 0.22, 1.0);
uniform float flash = 0.0;   // 맞거나 차오를 때 잠깐 밝게
uniform float time_k = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	if (r > 1.0) {
		discard;
	}
	float t = TIME * time_k;
	float level = 1.0 - fill * 2.0;                       // 화면 y(아래 +1)에서 액체 윗면
	float wave = sin(c.x * 5.0 + t * 2.2) * 0.025 + sin(c.x * 9.0 - t * 3.1) * 0.012;
	float in_liquid = smoothstep(level + wave - 0.012, level + wave + 0.012, c.y);
	// 액체 안쪽 결(천천히 도는 연기 같은 무늬)
	vec2 q = c * 2.2 + vec2(t * 0.15, -t * 0.32);
	float swirl = noise(q) * 0.6 + noise(q * 2.3 + 4.0) * 0.4;
	float depth = clamp((c.y - level) * 0.6, 0.0, 1.0);
	vec3 col = mix(liquid_hi.rgb, liquid.rgb, depth) * (0.75 + 0.5 * swirl);
	// 윗면 빛 띠
	float surface = smoothstep(0.05, 0.0, abs(c.y - (level + wave))) * step(0.001, fill) * step(fill, 0.999);
	col += liquid_hi.rgb * surface * 0.8;
	vec3 glass = vec3(0.025, 0.022, 0.024) + vec3(0.03) * noise(c * 6.0);
	vec3 o = mix(glass, col, in_liquid);
	// 가장자리 그늘 + 반사 한 점(왼쪽 위)
	o *= 1.0 - smoothstep(0.55, 1.0, r) * 0.65;
	float spec = smoothstep(0.32, 0.0, length(c - vec2(-0.38, -0.46))) * 0.35;
	o += vec3(spec) + liquid_hi.rgb * flash * 0.5;
	COLOR = vec4(o, 1.0);
}
