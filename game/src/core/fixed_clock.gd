class_name FixedClock
extends RefCounted
## 고정 간격 시계. 화면 프레임 시간(delta)을 모아 규칙을 정확히 1/hz초씩 돌린다.
## 프레임이 흔들려도 판정·밸런스가 같고, 화면은 alpha(직전 칸과 지금 칸 사이 비율)로 보간한다.
## 너무 느려 max_steps를 넘으면 남는 시간은 버린다(죽음의 나선 방지) → dropped_time에 쌓아 측정한다.

var step: float
var max_steps: int
var alpha: float = 0.0
var dropped_time: float = 0.0
var _acc: float = 0.0


func _init(hz: int, max_steps_per_frame: int) -> void:
	step = 1.0 / float(hz)
	max_steps = max_steps_per_frame


## 이번 프레임에 돌릴 규칙 칸 수.
func advance(delta: float) -> int:
	_acc += maxf(delta, 0.0)
	# 1e-9: 1/60을 여러 번 더할 때 생기는 부동소수 오차로 한 칸을 잃지 않게.
	var n := floori(_acc / step + 1e-9)
	if n > max_steps:
		dropped_time += float(n - max_steps) * step
		n = max_steps
		_acc = fmod(_acc, step)
	else:
		_acc -= float(n) * step
	_acc = maxf(_acc, 0.0)
	alpha = clampf(_acc / step, 0.0, 1.0)
	return n
