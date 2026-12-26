shader_type spatial;
render_mode depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
// 밀려오는 촛농(g1.3.838). 물과 달리 두껍고 느리다: 덩이째 앞으로 말려 넘어가고 앞자락에 방울이 처진다. flat_len > 0 = 지나간 자리에 굳는 얇은 막.
// 가장자리는 잘라 낸다(ALPHA_SCISSOR): 섞으면 막이 물마루 위로 비쳐 보인다.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float flat_len = 0.0;
uniform float reach = 1.0;      // 막: 앞머리가 온 데까지(0~1)
uniform float fade = 1.0;
uniform float wide = 3.0;
uniform float roll = 0.0;       // 굴러간 거리(m)

// 잡음의 80%가 0.25~0.73에 든다 → 0~1로 넓혀 쓴다
float wide_noise(vec2 q) {
	return clamp((texture(noise_tex, q).r - 0.25) * 2.05, 0.0, 1.0);
}

// 두께: 옆(m)과 앞뒤(m)로 본 덩이. 흘러내린 골은 앞뒤로 길다.
float thick(vec2 m) {
	return wide_noise(vec2(m.x * 0.16, m.y * 0.10)) * 0.65 + wide_noise(vec2(m.x * 0.52 + 0.3, m.y * 0.17)) * 0.35;
}

void vertex() {
	if (flat_len <= 0.0) {
		vec2 m = vec2(UV.x * wide, UV.y * 3.4 - roll * 1.25);
		float body = smoothstep(0.0, 0.3, UV.y);
		VERTEX += NORMAL * vec3(1.0 / wide, 1.0, 1.0) * (thick(m) - 0.45) * 0.55 * body;
		VERTEX.z += smoothstep(0.6, 0.95, UV.y) * (wide_noise(vec2(UV.x * wide * 0.7, 0.21)) - 0.4) * 0.65;   // 방울마다 처지는 길이가 다르다
	}
}

void fragment() {
	bool film = flat_len > 0.0;
	vec2 m = film ? vec2(UV.x * wide, UV.y * flat_len) : vec2(UV.x * wide, UV.y * 3.4 - roll * 1.25);
	float t = thick(m);
	vec2 slope = vec2(thick(m + vec2(0.07, 0.0)) - t, thick(m + vec2(0.0, 0.07)) - t);
	vec3 cold = vec3(0.42, 0.275, 0.120);
	vec3 melt = vec3(0.70, 0.475, 0.195);
	vec3 gully = vec3(0.15, 0.075, 0.026);
	float a;
	if (film) {
		float side = (1.0 - abs(UV.x - 0.5) * 2.0) * wide * 0.5;
		float cool = smoothstep(0.0, 0.35, reach - UV.y);
		ALBEDO = mix(gully, mix(melt, cold * 0.62, cool), smoothstep(0.05, 0.6, t));
		ROUGHNESS = mix(0.25, 0.7, cool);
		// 얇은 데부터 갈라지며 걷힌다: 한꺼번에 흐려지지 않는다
		a = step(0.42, side * 0.8 + (t - 0.5) * 1.5) * step(0.30, t) * step(UV.y, reach) * step(1.0 - fade, t);
	} else {
		ALBEDO = mix(gully, mix(cold, melt, smoothstep(0.35, 0.8, t)), smoothstep(0.0, 0.42, t));
		ROUGHNESS = mix(0.5, 0.24, t);
		EMISSION = vec3(0.50, 0.21, 0.05) * (0.05 + 0.16 * smoothstep(0.6, 1.0, UV.y));   // 속에 남은 불기운
		a = step(1.0 - fade, t * 0.96 + 0.02);
	}
	SPECULAR = film ? 0.25 : 0.4;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(slope.x * 5.0, 0.0, slope.y * 5.0, 0.0)).xyz * (film ? 0.6 : 1.0));
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
