class_name DoorRow
extends Node3D
## 밀려오는 문짝 한 토막(g1.3.839, 드랄의 「문짝 줄 밀기」): 눕혀 있던 문짝이 일어서 땅을 긁으며 가다가, 줄 끝에서 앞으로 넘어져 묻힌다.
## 판정(움직이는 벽)과 같은 빠르기로 간다.

const LEAF := Vector2(2.4, 3.8)   ## bw_leaf의 너비·높이(m)
const SIZE := 0.6                 ## 문짝 크기 배율
const RISE := 0.26                ## 일어서는 초
const DROP := 0.38                ## 넘어지는 초
const SINK := 0.9                 ## 넘어진 문짝이 묻히는 초

var _t := 0.0
var _len := 0.0
var _speed := 1.0
var _leaves: Array[Node3D] = []


## at = 토막 가운데가 떠나는 자리, fwd = 나아가는 쪽, leaf = 문짝 모델의 메시들
func setup(at: Vector3, fwd: Vector3, wide: float, length: float, speed: float, leaf: Array[Mesh]) -> void:
	_len = length
	_speed = speed
	position = at
	rotation.y = atan2(fwd.x, fwd.z)   # +Z = 나아가는 쪽
	var n := maxi(roundi(wide / (LEAF.x * SIZE)), 1)
	for i in n:
		var hinge := Node3D.new()   # 원점 = 문짝 밑변
		for m in leaf:
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.scale = Vector3(wide / float(n) / LEAF.x * 0.97, SIZE * (1.0 + 0.07 * sin(float(i) * 2.3 + wide)), SIZE)
			hinge.add_child(mi)
		hinge.position = Vector3((float(i) + 0.5) * wide / float(n) - wide * 0.5, 0.0, 0.0)
		add_child(hinge)
		_leaves.append(hinge)
	_place()


func _process(dt: float) -> void:
	_t += dt
	_place()


func _place() -> void:
	var gone := _len / _speed
	var run := minf(_t, gone) * _speed
	for i in _leaves.size():
		var h := _leaves[i]
		var own := float(i) * 1.7
		var up := smoothstep(0.0, RISE, _t - 0.03 * float(i % 3))
		var fall := clampf((_t - gone - 0.05 * float(i % 3)) / DROP, 0.0, 1.0)
		# 밀릴 때는 뒤로 조금 누워 긁히며 떤다
		var lean := -0.16 + 0.05 * sin(_t * 19.0 + own) + 0.03 * sin(_t * 31.0 + own * 2.0)
		h.rotation.x = lerpf(lerpf(-1.45, lean, up), 1.5, fall * fall)
		h.rotation.z = 0.035 * sin(_t * 23.0 + own) * (1.0 - fall)
		h.position.z = run + 0.10 * sin(_t * 9.0 + own) * up * (1.0 - fall)
		h.position.y = -0.12 - 0.5 * smoothstep(0.35, 1.0, (_t - gone - DROP) / SINK)
	if _t > gone + DROP + SINK:
		queue_free()
