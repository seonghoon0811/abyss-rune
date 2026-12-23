class_name NpcWork
extends RefCounted
## 두 자리 사이에서 상자를 옮기는 사람(12-23, 지도 props 칸 carry = [x, y, 보는 각]). 상자는 두 자리에 놓인 받침 상자 위를 오간다:
## 쉬기 → 들기 → 안고 걷기 → 내려놓기 → 쉬기 → 되가져오기. 놀라거나 말을 걸면 멈췄다가 하던 데서 잇는다.

const REACH := 0.72        ## 몸에서 상자까지(m) — life_moves.py BOX_KEYS의 앞 거리
const BOX := Vector3(0.6, 0.85, 0.8)   ## 상자 모델 크기 배율(폭 0.5·높이 0.3·깊이 0.33m)
const BOX_MID := 0.15      ## 상자 바닥에서 가운데까지
const TOUCH := 1.75        ## 들기 동작에서 상자를 잡는 때(초)
const SPEED := 0.85        ## 안고 걷는 빠르기(m/s)
const BASE_W := 0.8        ## 두 자리에 놓인 받침 상자의 폭(m, 지도에 놓는다)
const REST := [7.0, 16.0]

var view: MapView
var _jobs: Dictionary = {} ## 사람 → {ends: [[자리, 각] ×2], at, state, t, box, r, l, held, v, rest}
var _rng := RandomNumberGenerator.new()


func _init(map_view: MapView) -> void:
	view = map_view


func add(i: int, pr: Dictionary) -> void:
	var cm := view.npcs[i]
	var c: Array = pr["carry"]
	var box := view.kit.instance("crate")
	box.scale = BOX
	view.add_child(box)
	box.visible = false
	_rng.seed = hash(str(pr["at"]))
	_jobs[i] = {"ends": [[Vector2(cm.position.x, cm.position.z), cm.rotation.y], [Vector2(float(c[0]), float(c[1])), -deg_to_rad(float(c[2]))]],
		"at": 0, "state": "rest", "t": 0.0, "box": box, "r": cm.fist("r"), "l": cm.fist("l"), "held": 0.0, "v": 0.0,
		"rest": _rng.randf_range(2.0, 7.0), "seen": -1.0}


func loaded(i: int) -> bool:
	return _jobs.has(i) and float(_jobs[i]["held"]) > 0.0


## 상자가 받침 위에 놓이는 자리.
func _spot(job: Dictionary, end: int) -> Transform3D:
	var e: Array = job["ends"][end]
	var yaw := float(e[1])
	var at: Vector2 = e[0]
	var to := at + Vector2(cos(yaw), -sin(yaw)) * REACH
	var y := view.kit.aabb("crate").size.y * BASE_W / view.kit.aabb("crate").size.x
	return Transform3D(Basis(Vector3.UP, yaw + PI * 0.5), Vector3(to.x, y, to.y))


## 두 주먹 사이, 몸의 앞을 보게.
func _in_hands(i: int, job: Dictionary) -> Transform3D:
	var a := (job["r"] as Node3D).global_position
	var b := (job["l"] as Node3D).global_position
	var across := (b - a) * Vector3(1, 0, 1)
	var x := across.normalized() if across.length() > 0.1 else view.npcs[i].global_basis.z.normalized()
	return Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), (a + b) * 0.5 - Vector3.UP * BOX_MID)


## 상자를 그린다(사람을 반응·대화가 움직이는 동안에도 부른다).
func place_box(i: int) -> void:
	var job: Dictionary = _jobs[i]
	var box: Node3D = job["box"]
	box.visible = view.npcs[i].visible
	if not box.visible:
		return
	var k := smoothstep(0.0, 1.0, float(job["held"]))
	var t := _spot(job, int(job["at"]))
	if k > 0.0:
		t = t.interpolate_with(_in_hands(i, job), k)
	box.global_transform = Transform3D(t.basis.scaled_local(BOX), t.origin)


func tick_boxes() -> void:
	for i: int in _jobs:
		place_box(i)


## 이 사람을 여기서 움직였으면 true.
func tick(i: int, dt: float) -> bool:
	if not _jobs.has(i):
		return false
	var job: Dictionary = _jobs[i]
	var cm := view.npcs[i]
	if view.clock() - float(job["seen"]) > 0.25:   # 놀라거나 말하느라 끊겼다: 들거나 놓던 중이면 그 동작을 처음부터
		if job["state"] == "up":
			job["state"] = "walk" if float(job["held"]) > 0.0 else "rest"
			if job["state"] == "walk":
				job["at"] = 1 - int(job["at"])
				job["held"] = 1.0
		elif job["state"] == "down" and float(job["held"]) <= 0.0:
			job["state"] = "rest"
		job["t"] = 0.0
		job["v"] = 0.0
	job["seen"] = view.clock()
	job["t"] = float(job["t"]) + dt
	var t := float(job["t"])
	match str(job["state"]):
		"rest":
			if t < float(job["rest"]):
				return false
			_go(job, "up")
			cm.pace(1.0)
			cm.play("l_box_up", 0.35)
		"up":
			job["held"] = clampf((t - TOUCH) / 0.2, 0.0, 1.0)
			if t >= cm.anim.get_animation("l_box_up").length - 0.05:
				job["held"] = 1.0
				job["at"] = 1 - int(job["at"])
				_go(job, "walk")
		"walk":
			_walk(cm, job, dt)
		"down":
			var long := cm.anim.get_animation("l_box_down").length
			cm.play("l_box_down", 0.3)
			job["held"] = clampf((long - TOUCH - t) / 0.2, 0.0, 1.0)
			if t >= long - 0.05:
				job["held"] = 0.0
				job["rest"] = _rng.randf_range(REST[0], REST[1])
				_go(job, "rest")
				view.resume(i)
	return true


func _go(job: Dictionary, state: String) -> void:
	job["state"] = state
	job["t"] = 0.0
	job["v"] = 0.0


func _walk(cm: CharacterModel, job: Dictionary, dt: float) -> void:
	var e: Array = job["ends"][int(job["at"])]
	var goal: Vector2 = e[0]
	var at := Vector2(cm.position.x, cm.position.z)
	var left := at.distance_to(goal)
	var there := left < 0.04
	var yaw := float(e[1]) if there else -(goal - at).angle()
	var off := absf(angle_difference(cm.rotation.y, yaw))
	cm.rotation.y = rotate_toward(cm.rotation.y, yaw, dt * minf(1.9, 0.5 + off * 3.0))
	if there and off < 0.02:
		_go(job, "down")
		return
	# 짐을 안고는 먼저 돌아선 뒤에 걷는다
	var want := 0.0 if there or off > 0.6 else minf(SPEED * (1.0 - off), maxf(left * 1.6, 0.25))
	job["v"] = move_toward(float(job["v"]), want, dt * 1.6)
	var next := at.move_toward(goal, float(job["v"]) * dt)
	cm.position = Vector3(next.x, 0.0, next.y)
	var k := clampf(maxf(float(job["v"]), 0.45) / cm.scale.x / CharacterModel.stride("l_walk_load"), 0.4, 1.3)
	cm.play("l_walk_load", 0.3, k)
