class_name SpringFollow
extends RefCounted
## 규칙 자리를 속도까지 이어받아 뒤따르는 용수철(g1.3.195). 넘치지 않고(임계 감쇠) 출발·멈춤·대시에서 속도가 한 프레임에 튀지 않는다.
## 예전 지수 따라가기(lerp)는 자리는 이어져도 첫 프레임에 속도가 확 붙어 툭 끊겨 보였다. 프레임 수가 달라도 같은 길을 그린다.

var pos := Vector3.ZERO
var vel := Vector3.ZERO


func snap(p: Vector3) -> void:
	pos = p
	vel = Vector3.ZERO


## lag = 고르게 갈 때 뒤처지는 시간(초).
func step(target: Vector3, lag: float, dt: float) -> Vector3:
	var w := 2.0 / maxf(lag, 0.001)
	var k := exp(-w * dt)
	var d := pos - target
	var c := (vel + d * w) * dt
	pos = target + (d + c) * k
	vel = (vel - c * w) * k
	return pos
