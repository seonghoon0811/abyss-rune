shader_type spatial;
// 적이 던지고 떨어뜨리는 깨진 룬돌(g1.3.874): 겉은 식은 돌, 갈라진 틈 속에만 붉은 룬빛이 남는다. 한 면이 통째로 단색으로 빛나던 것을 바꿈.
uniform vec3 stone : source_color = vec3(0.30, 0.275, 0.255);
uniform vec3 hot : source_color = vec3(0.95, 0.17, 0.05);
uniform float fine = 5.0;      // 1m 안의 틈 수
uniform float power = 2.2;
varying vec3 at;

vec3 hash3(vec3 p) {
	return fract(sin(vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
}

void vertex() {
	at = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	vec3 p = at * fine;
	vec3 c = floor(p);
	vec3 f = fract(p);
	float a = 8.0;
	float b = 8.0;
	vec3 mine = vec3(0.0);
	for (int z = -1; z <= 1; z++) for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec3 g = vec3(float(x), float(y), float(z));
		vec3 h = hash3(c + g);
		float d = length(g + h - f);
		if (d < a) { b = a; a = d; mine = h; } else if (d < b) { b = d; }
	}
	float d = b - a;
	float gap = 1.0 - smoothstep(0.02, 0.11, d);
	float core = 1.0 - smoothstep(0.0, 0.05, d);
	float live = smoothstep(0.45, 0.85, mine.x);      // 조각마다 남은 빛이 다르다
	ALBEDO = mix(stone * (0.65 + 0.7 * mine.y), vec3(0.03, 0.025, 0.02), gap * 0.8);
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
	EMISSION = (hot * gap * 0.35 + mix(hot, vec3(1.0, 0.55, 0.28), 0.5) * core) * live * power;
}
