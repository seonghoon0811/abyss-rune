class_name Rng
extends RefCounted
## 같은 시드 = 같은 결과. 난수 흐름을 둘로 나눈다.
##  sim: 규칙(피해·확률·적 배치)만 쓴다.
##  fx : 연출(파편·흔들림·소리 높낮이)만 쓴다.
## 연출을 고치거나 늘려도 sim 흐름이 그대로라 봇 판 결과가 바뀌지 않는다(웹 v0.10.53 VR 규칙을 이어받음).

var seed_value: int
var sim := RandomNumberGenerator.new()
var fx := RandomNumberGenerator.new()


func _init(seed_in: int) -> void:
	seed_value = seed_in
	sim.seed = seed_in
	fx.seed = hash(seed_in) ^ 0x2545F491


## 0~1 사이 규칙용 난수.
func roll() -> float:
	return sim.randf()


## 확률 p로 true.
func chance(p: float) -> bool:
	return sim.randf() < p


func range_f(lo: float, hi: float) -> float:
	return sim.randf_range(lo, hi)


func range_i(lo: int, hi: int) -> int:
	return sim.randi_range(lo, hi)
