class_name Entity
extends RefCounted
## 규칙 세계의 모든 개체(플레이어·몹·투사체)의 공통 바탕.
## 위치는 땅 평면 Vector2(x, y) = 3D의 (x, z). 높이는 화면 쪽 일이다.
## prev_*는 직전 규칙 칸 값: 화면이 alpha로 보간해 부드럽게 그린다.

var id: int = 0
var pos: Vector2 = Vector2.ZERO
var prev_pos: Vector2 = Vector2.ZERO
var facing: float = 0.0       ## 라디안, atan2(y, x)
var prev_facing: float = 0.0
var radius: float = 0.4
var alive: bool = true


## 매 규칙 칸 시작에 부른다.
func save_prev() -> void:
	prev_pos = pos
	prev_facing = facing


## 순간이동(부활·구역 이동)처럼 보간하면 안 되는 이동.
func teleport(p: Vector2) -> void:
	pos = p
	prev_pos = p


func interp_pos(alpha: float) -> Vector2:
	return prev_pos.lerp(pos, alpha)


func interp_facing(alpha: float) -> float:
	return lerp_angle(prev_facing, facing, alpha)
