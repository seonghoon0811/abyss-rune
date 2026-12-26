// 점등사가 땅에 새기고 몸에 두르는 룬 돌: 룬 모양으로 깎은 두꺼운 검은 돌, 불은 깊이 판 홈 바닥에만 있다.
// 메시 = assets/fx/rune/<룬>.res(꼭짓점 칸은 fx_relic과 같음: COLOR.r 홈, g 켜지는 차례, b 핵, a 쇠). 앞면(+Z)을 위로 눕혀 쓴다.
shader_type spatial;
render_mode cull_disabled;

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform float grow : hint_range(0.0, 1.0) = 1.0;    // 땅에서 솟은 몫, 홈이 켜진 데까지
uniform float gain = 1.0;                           // 1 → 0: 부스러져 사라짐
uniform float heat = 1.0;                           // 홈 속 불의 세기
uniform vec3 tint = vec3(1.0, 0.42, 0.1);

varying vec3 v_m;
varying vec3 v_n;

void vertex() {
	v_m = VERTEX;
	v_n = NORMAL;
	VERTEX = vec3(VERTEX.x, VERTEX.z - (1.0 - grow) * 0.7, -VERTEX.y);
	NORMAL = vec3(NORMAL.x, NORMAL.z, -NORMAL.y);
}

void fragment() {
	float n = textureLod(noise3, v_m * 0.42, 0.0).r;
	float f = textureLod(noise3, v_m * 1.7, 0.0).g;
	float gone = (1.0 - gain) * 1.25 - 0.12 - (n * 0.7 + f * 0.3) * 0.95;
	if (grow < 0.01 || (gain < 0.995 && gone > 0.0)) {
		discard;
	}
	vec3 w = pow(abs(v_n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 st = texture(rock, v_m.zy * 0.7).rgb * w.x + texture(rock, v_m.xz * 0.7).rgb * w.y + texture(rock, v_m.xy * 0.7).rgb * w.z;
	float g = dot(st, vec3(0.333));
	ALBEDO = mix(vec3(0.013) + 0.24 * vec3(g * g) * (0.35 + 1.2 * f) * vec3(0.88, 0.94, 1.05), vec3(0.055, 0.045, 0.036) * (0.5 + f), COLOR.a);
	METALLIC = COLOR.a * 0.45;
	ROUGHNESS = mix(0.82 - 0.2 * g, 0.58, COLOR.a);
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + (vec3(n, f, g) - 0.5) * 0.7);
	// 바위 결만큼 겉을 울퉁불퉁하게(매끈하면 등불빛을 받아 황토색 찰흙으로 보인다)
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * 0.09 * (dFdx(g) * r1 + dFdy(g) * r2));
	float h = COLOR.r * smoothstep(COLOR.g - 0.22, COLOR.g, grow * 1.05);
	float seam = smoothstep(0.2, 0.0, abs(textureLod(noise3, v_m * 2.2, 0.0).g - 0.5));
	h *= mix(1.0, 0.1 + 0.72 * seam, COLOR.b);   // 핵은 굳은 겉의 갈라진 금만 탄다
	h *= 0.7 + 0.6 * textureLod(noise3, v_m * 0.8 + vec3(0.0, clock * 0.5, 0.0), 0.0).r;
	vec3 c = mix(tint * tint * 0.35, tint * 1.5, smoothstep(0.12, 0.6, h));
	c = mix(c, tint * 2.6 + 0.35, smoothstep(0.66, 1.1, h));
	float edge = smoothstep(-0.16, 0.0, gone) * step(gain, 0.995);
	EMISSION = min(c * smoothstep(0.03, 0.25, h) * heat + tint * 1.8 * edge * (0.4 + f), vec3(7.0));
}

// 바로 곁에서 터진 불빛에 돌이 허옇게 떠 황토색 찰흙으로 보이지 않게 센 빛은 눌러 받는다
void light() {
	vec3 e = LIGHT_COLOR * ATTENUATION / PI;
	e /= 1.0 + 0.5 * max(e.r, max(e.g, e.b));
	DIFFUSE_LIGHT += e * max(dot(NORMAL, LIGHT), 0.0);
	SPECULAR_LIGHT += e * pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), mix(28.0, 10.0, ROUGHNESS)) * 0.02;
}
