class_name NpcRounds
extends RefCounted
## 할 자리를 옮겨 다니며 일하는 사람(12-23, 지도 props 칸 rounds = [[동작, x, y, 보는 각], …], 첫째 = 처음 선 자리).
## 한 자리에서 얼마 동안 일하고 다음 자리로 걸어간다. 끝나면 첫 자리부터 다시. 놀라거나 말하느라 끊기면 하던 자리에서 잇는다.

const LONG := [8.0, 15.0]     ## 되풀이 동작을 한 자리에서 하는 시간(초)
const TIMES := [2, 4]         ## 한 번짜리 동작을 한 자리에서 하는 횟수
const BREATH := 0.7           ## 한 번짜리 동작 사이 숨 돌리기(초)
const SPEED := 1.0            ## 걷는 빠르기(m/s)

var view: MapView
var _all: Dictionary = {}     ## 사람 → {stops, at, state do·breath·walk, t, left, long, v, seen}
var _rng := RandomNumberGenerator.new()


func _init(map_view: MapView) -> void:
	view = map_view


func add(i: int, pr: Dictionary) -> void:
	_rng.seed = hash(str(pr["at"]))
	var one := {"stops": pr["rounds"], "at": 0, "state": "do", "t": 0.0, "left": 0, "long": 0.0, "v": 0.0, "seen": -1.0}
	_all[i] = one
	_start(one)
	view.npcs[i].play(str(pr["rounds"][0][0]), 0.0)


func walking(i: int) -> bool:
	return _all.has(i) and _all[i]["state"] == "walk"


func _start(one: Dictionary) -> void:
	one["state"] = "do"
	one["t"] = 0.0
	one["long"] = _rng.randf_range(LONG[0], LONG[1])
	one["left"] = _rng.randi_range(TIMES[0], TIMES[1])


## 이 사람이 자리를 옮겨 다니는 사람이면 움직이고 true.
func tick(i: int, dt: float) -> bool:
	if not _all.has(i):
		return false
	var one: Dictionary = _all[i]
	var cm := view.npcs[i]
	var stop: Array = one["stops"][int(one["at"])]
	if view.clock() - float(one["seen"]) > 0.25:   # 끊겼다: 하던 동작을 처음부터, 걷던 길은 그 자리에서
		one["t"] = 0.0
		one["v"] = 0.0
	one["seen"] = view.clock()
	var t := float(one["t"])
	one["t"] = t + dt
	match str(one["state"]):
		"do":
			var clip := str(stop[0])
			if t == 0.0:
				cm.play(clip, 0.4)
				cm.pace(1.0)
			var once := cm.move_of(clip).loop_mode == Animation.LOOP_NONE
			if t >= (cm.move_of(clip).length - 0.1 if once else float(one["long"])):
				one["left"] = int(one["left"]) - 1 if once else 0
				one["state"] = "breath"
				one["t"] = 0.0
		"breath":
			if t == 0.0:
				cm.play("l_stand_calm", 0.4)
			if t >= BREATH:
				one["t"] = 0.0
				one["state"] = "do" if int(one["left"]) > 0 else "walk"
				if one["state"] == "walk":
					one["at"] = (int(one["at"]) + 1) % (one["stops"] as Array).size()
					one["v"] = 0.0
		"walk":
			_walk(i, cm, one, stop, dt)
	return true


func _walk(i: int, _cm: CharacterModel, one: Dictionary, stop: Array, dt: float) -> void:
	if step(i, one, Vector2(float(stop[1]), float(stop[2])), -deg_to_rad(float(stop[3])), dt):
		_start(one)


## 빈손으로 goal까지 걸어가 face로 돌아서면 true(npc_work.gd·npc_well.gd도 쓴다).
func step(i: int, one: Dictionary, goal: Vector2, face: float, dt: float) -> bool:
	var cm := view.npcs[i]
	var at := Vector2(cm.position.x, cm.position.z)
	var left := at.distance_to(goal)
	var who := LifeMoves.kind(view.npc_src(i))
	var pick := LifeMoves.seed_of(view.npc_src(i))
	var v := float(one["v"])
	if left < 0.03:
		return not LifeMoves.turn(cm, who, pick, face, dt) and absf(angle_difference(cm.rotation.y, face)) < 0.05
	var yaw := -(goal - at).angle()
	if v < 0.05 and LifeMoves.turn(cm, who, pick, yaw, dt):   # 먼저 돌아선 뒤에 걷는다
		return false
	cm.rotation.y = rotate_toward(cm.rotation.y, yaw, dt * 3.0)
	v = move_toward(v, minf(SPEED, maxf(left * 1.8, 0.3)), dt * 1.8)
	one["v"] = v
	var next := at.move_toward(goal, v * dt)
	cm.position = Vector3(next.x, cm.position.y, next.y)
	var g := LifeMoves.gait(who, pick, maxf(v, 0.4) / cm.scale.x, cm.current)
	cm.play_gait(g[0], 0.25, g[1], 0.0, CharacterModel.stride(cm.current) > 0.0)
	cm.pace(g[1])
	return false
