class_name NpcWork
extends RefCounted
## 짐을 옮기는 사람(12-23, 지도 props 칸 carry = [x, y, 보는 각]).
## - load 칸이 없으면: 상자 하나를 두 받침 사이에서 옮기고 쉬었다가 되가져온다.
## - load = {"what": box·sack·hay, "n": 개수}: 짐 받침에 늘어놓은 짐을 하나씩 수레로 나른다(빈손으로 걸어 돌아와 다음 것). 다 실으면
##   평소처럼 쉬고, 눈에 안 띄는 동안 짐이 처음 자리로 돌아간다.
## 놀라거나 말을 걸면 짐을 든 채 멈췄다가 하던 데서 잇는다.

const REACH := 0.72        ## 몸에서 짐까지(m) — life_moves.py BOX_KEYS·work_moves.py AHEAD의 앞 거리
const BOX := Vector3(0.6, 0.85, 0.8)   ## 상자 모델 크기 배율(폭 0.5·높이 0.3·깊이 0.33m)
const BASE_W := 0.8        ## 상자 하나를 옮길 때 두 자리에 놓인 받침 상자의 폭(m, 지도에 놓는다)
const PALLET := 0.34       ## 짐 받침 높이(m)
const BED := 0.8           ## 수레 짐칸 높이(m)
const REST := [7.0, 16.0]
const AWAY := 20.0         ## 이만큼 안 보였으면 다 실은 짐을 되돌려 놓는다(초)

## up 들기·set 짐칸에 얹기·walk 걷기·stand 든 채 멈추기, grab 드는 동작에서 짐을 잡는 때, put 얹는 동작에서 놓는 때(초),
## over·off = 두 손에서 어깨로, 어깨에서 두 손으로 넘기는 때, gap 옆 짐까지(m), mid 짐 원점에서 바닥까지, hang 두 주먹 가운데에서 짐 원점까지
const KINDS := {
	"box": {"model": "crate", "scale": BOX, "up": "l_box_up", "down": "l_box_down", "set": "l_box_set", "walk": "l_walk_load", "stand": "l_stand_load",
		"grab": 1.75, "put": 1.2, "gap": 0.62, "mid": 0.0, "hang": -0.15, "speed": 0.85},
	"sack": {"model": "load_sack", "scale": Vector3.ONE, "up": "l_sack_up", "down": "l_sack_down", "set": "l_sack_set", "walk": "l_walk_sack", "stand": "l_stand_sack",
		"grab": 1.75, "put": 1.55, "over": [3.9, 4.6], "off": [0.3, 0.95], "gap": 0.7, "mid": 0.17, "hang": 0.0, "speed": 0.95},
	"hay": {"model": "load_hay", "scale": Vector3(0.85, 1.0, 1.0), "up": "l_sack_up", "down": "l_sack_down", "set": "l_sack_set", "walk": "l_walk_sack", "stand": "l_stand_sack",
		"grab": 1.75, "put": 1.55, "over": [3.9, 4.6], "off": [0.3, 0.95], "gap": 1.02, "mid": 0.17, "hang": 0.0, "speed": 0.95},
}
const SHOULDER := Vector3(-0.28, 1.69, 0.0)     ## 어깨에 멘 짐의 가운데(모델 공간, 곧게 선 자세)

var view: MapView
var _jobs: Dictionary = {} ## 사람 → {what, ends: [[자리, 각] ×2], high, both, items, place, k, at, state, t, held, over, v, rest, seen, r, l, chest}
var _rng := RandomNumberGenerator.new()


func _init(map_view: MapView) -> void:
	view = map_view


func add(i: int, pr: Dictionary) -> void:
	var cm := view.npcs[i]
	var c: Array = pr["carry"]
	var load: Dictionary = pr.get("load", {})
	var what := str(load.get("what", "box"))
	var items: Array[Node3D] = []
	var place := []
	for k: int in int(load.get("n", 1)):
		var one := view.kit.instance(KINDS[what]["model"])
		one.scale = KINDS[what]["scale"]
		view.add_child(one)
		one.visible = false
		items.append(one)
		place.append(0)
	_rng.seed = hash(str(pr["at"]))
	var sk := cm.skeleton
	var chest := sk.find_bone("spine_03")
	var rest := Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), SHOULDER)
	_jobs[i] = {"what": what, "ends": [[Vector2(cm.position.x, cm.position.z), cm.rotation.y], [Vector2(float(c[0]), float(c[1])), -deg_to_rad(float(c[2]))]],
		"high": not load.is_empty(), "both": load.is_empty(), "items": items, "place": place, "k": 0, "at": 0, "state": "rest", "t": 0.0,
		"r": cm.fist("r"), "l": cm.fist("l"), "held": 0.0, "over": 0.0, "v": 0.0, "rest": _rng.randf_range(2.0, 7.0), "seen": -1.0,
		"chest": chest, "on": sk.get_bone_global_rest(chest).affine_inverse() * rest}
	sk.skeleton_updated.connect(place_box.bind(i))   # 그 프레임의 자세가 정해진 뒤에 놓는다(먼저 놓으면 짐이 손보다 한 장 늦다)


func loaded(i: int) -> bool:
	return _jobs.has(i) and float(_jobs[i]["held"]) > 0.0


## 짐을 든 채 멈춘 자세.
func stand_clip(i: int) -> String:
	return KINDS[_jobs[i]["what"]]["stand"]


## k째 짐을 들거나 놓으려고 서는 자리.
func _stop(job: Dictionary, end: int, k: int) -> Vector2:
	var e: Array = job["ends"][end]
	var yaw := float(e[1])
	return (e[0] as Vector2) + Vector2(sin(yaw), cos(yaw)) * ((k - ((job["items"] as Array).size() - 1) * 0.5) * float(KINDS[job["what"]]["gap"]))


## k째 짐이 end 자리에 놓인 곳.
func _spot(job: Dictionary, end: int, k: int) -> Transform3D:
	var yaw := float(job["ends"][end][1])
	var to := _stop(job, end, k) + Vector2(cos(yaw), -sin(yaw)) * REACH
	var y := PALLET if end == 0 else BED
	if not job["high"]:
		y = view.kit.aabb("crate").size.y * BASE_W / view.kit.aabb("crate").size.x
	return Transform3D(Basis(Vector3.UP, yaw + PI * 0.5), Vector3(to.x, y + float(KINDS[job["what"]]["mid"]), to.y))


## 두 주먹 사이, 몸의 앞을 보게.
func _in_hands(i: int, job: Dictionary) -> Transform3D:
	var a := (job["r"] as Node3D).global_position
	var b := (job["l"] as Node3D).global_position
	var across := (b - a) * Vector3(1, 0, 1)
	var x := across.normalized() if across.length() > 0.1 else view.npcs[i].global_basis.z.normalized()
	return Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), (a + b) * 0.5 + Vector3.UP * float(KINDS[job["what"]]["hang"]))


func _on_shoulder(i: int, job: Dictionary) -> Transform3D:
	var sk := view.npcs[i].skeleton
	return (sk.global_transform * sk.get_bone_global_pose(int(job["chest"])) * (job["on"] as Transform3D)).orthonormalized()


## 짐을 그린다(사람을 반응·대화가 움직이는 동안에도 부른다).
func place_box(i: int) -> void:
	var job: Dictionary = _jobs[i]
	var items: Array[Node3D] = job["items"]
	var shown := view.npcs[i].visible
	for k: int in items.size():
		var one := items[k]
		one.visible = shown
		if not shown:
			continue
		var t := _spot(job, int(job["place"][k]), k)
		var h := smoothstep(0.0, 1.0, float(job["held"]))
		if k == int(job["k"]) and h > 0.0:
			var in_hands := _in_hands(i, job)
			var over := smoothstep(0.0, 1.0, float(job["over"]))
			if over > 0.0:
				in_hands = in_hands.interpolate_with(_on_shoulder(i, job), over)
			t = t.interpolate_with(in_hands, h)
		one.global_transform = Transform3D(t.basis.scaled_local(KINDS[job["what"]]["scale"]), t.origin)


func tick_boxes() -> void:
	for i: int in _jobs:
		place_box(i)


## 이 사람을 여기서 움직였으면 true.
func tick(i: int, dt: float) -> bool:
	if not _jobs.has(i):
		return false
	var job: Dictionary = _jobs[i]
	var kind: Dictionary = KINDS[job["what"]]
	var cm := view.npcs[i]
	var gone := view.clock() - float(job["seen"])
	if gone > 0.25:   # 놀라거나 말하느라 끊겼다: 들거나 놓던 중이면 그 동작을 처음부터
		_resume(job)
		if job["state"] == "done" and gone > AWAY:
			(job["place"] as Array).fill(0)
			job["k"] = 0
			_go(job, "rest")
	job["seen"] = view.clock()
	job["t"] = float(job["t"]) + dt
	var t := float(job["t"])
	match str(job["state"]):
		"done":
			return false
		"rest":
			if t < float(job["rest"]):
				return false
			_go(job, "back" if job["high"] else "up")
		"back":   # 빈손으로 다음 짐 앞에
			if view.rounds.step(i, job, _stop(job, 0, int(job["k"])), float(job["ends"][0][1]), dt):
				_go(job, "up")
		"up":
			cm.play(kind["up"], 0.35)
			cm.pace(1.0)
			job["held"] = clampf((t - float(kind["grab"])) / 0.2, 0.0, 1.0)
			job["over"] = _span(kind, "over", t)
			if t >= cm.move_of(kind["up"]).length - 0.05:
				job["held"] = 1.0
				job["over"] = 1.0 if kind.has("over") else 0.0
				_lift(job)
				_go(job, "walk")
		"walk":
			_walk(cm, job, kind, dt)
		"down":
			var clip: String = kind["set"] if job["high"] else kind["down"]
			var long := cm.move_of(clip).length
			cm.play(clip, 0.3)
			cm.pace(1.0)
			var put := float(kind["put"]) if job["high"] else long - float(kind["grab"])
			job["held"] = clampf((put + (0.2 if job["high"] else 0.0) - t) / 0.2, 0.0, 1.0)
			job["over"] = (1.0 - _span(kind, "off", t) if kind.has("off") else 0.0) if job["high"] else _span(kind, "over", long - t)
			if t >= long - 0.05:
				job["held"] = 0.0
				_next(i, job)
	return true


func _span(kind: Dictionary, key: String, t: float) -> float:
	return clampf(inverse_lerp(kind[key][0], kind[key][1], t), 0.0, 1.0) if kind.has(key) else 0.0


## 하나를 내려놓은 뒤.
func _next(i: int, job: Dictionary) -> void:
	if job["both"]:
		job["rest"] = _rng.randf_range(REST[0], REST[1])
		_go(job, "rest")
		view.resume(i)
		return
	job["k"] = int(job["k"]) + 1
	job["at"] = 0
	if int(job["k"]) < (job["items"] as Array).size():
		_go(job, "back")
		return
	_go(job, "done")
	view.resume(i)


## 들어 올린 짐은 이제 저쪽 것이다(놓을 때 저쪽 자리로 내려간다).
func _lift(job: Dictionary) -> void:
	job["at"] = 1 - int(job["at"])
	job["place"][int(job["k"])] = int(job["at"])


func _resume(job: Dictionary) -> void:
	var held := float(job["held"]) > 0.0
	match str(job["state"]):
		"up":
			job["state"] = "walk" if held else ("back" if job["high"] else "rest")
			if held:
				_lift(job)
		"down":
			if not held:
				job["state"] = "rest" if job["both"] else "back"
				if not job["both"]:
					job["k"] = int(job["k"]) + 1
					job["at"] = 0
					if int(job["k"]) >= (job["items"] as Array).size():
						job["state"] = "done"
	if held:
		job["held"] = 1.0
		job["over"] = 1.0 if KINDS[job["what"]].has("over") else 0.0
	job["t"] = 0.0
	job["v"] = 0.0


func _go(job: Dictionary, state: String) -> void:
	job["state"] = state
	job["t"] = 0.0
	job["v"] = 0.0


func _walk(cm: CharacterModel, job: Dictionary, kind: Dictionary, dt: float) -> void:
	if haul(cm, job, _stop(job, int(job["at"]), int(job["k"])), float(job["ends"][int(job["at"])][1]), kind["walk"], kind["speed"], dt):
		_go(job, "down")


## 짐을 든 걸음으로 goal까지 가서 yaw로 돌아서면 true(물동이 든 사람도 쓴다 — npc_well.gd).
static func haul(cm: CharacterModel, job: Dictionary, goal: Vector2, face: float, clip: String, speed: float, dt: float) -> bool:
	var at := Vector2(cm.position.x, cm.position.z)
	var left := at.distance_to(goal)
	var there := left < 0.04
	var yaw := face if there else -(goal - at).angle()
	var off := absf(angle_difference(cm.rotation.y, yaw))
	cm.rotation.y = rotate_toward(cm.rotation.y, yaw, dt * minf(1.9, 0.5 + off * 3.0))
	if there and off < 0.02:
		return true
	# 짐을 안고는 먼저 돌아선 뒤에 걷는다
	var want := 0.0 if there or off > 0.6 else minf(speed * (1.0 - off), maxf(left * 1.6, 0.25))
	job["v"] = move_toward(float(job["v"]), want, dt * 1.6)
	var next := at.move_toward(goal, float(job["v"]) * dt)
	cm.position = Vector3(next.x, 0.0, next.y)
	var k := clampf(maxf(float(job["v"]), 0.45) / cm.scale.x / CharacterModel.stride(clip), 0.4, 1.3)
	cm.play(clip, 0.3, k)
	return false
