// CPUParticles3D의 조각을 구르게 한다(g1.3.976). 입자가 스스로 도는 것은 세로축뿐이라, 튀는 돌과 결정이 모두 똑바로 선 채 날아갔다.
// custom.x = 입자마다 다른 각(라디안). 입자를 쓰지 않는 물건은 tumble 0.
uniform float tumble = 0.0;

vec3 tumbled(vec3 v, float turn) {
	float a = turn * tumble;
	vec3 axis = vec3(0.80, 0.0, 0.60);
	return v * cos(a) + cross(axis, v) * sin(a) + axis * dot(axis, v) * (1.0 - cos(a));
}
