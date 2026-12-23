class_name NpcWell
extends RefCounted
## 우물에서 물을 길어 물통에 붓는 사람(12-23, 지도 props 칸 water = [우물 x, y, 물통 앞 x, y, 보는 각]). 서 있는 자리 = 우물 앞.
## 쉬기 → 줄을 당겨 두레박 올리기 → 손잡이를 잡아 둘레돌 위로 넘기기 → 들고 걷기 → 붓기 → 빈 채로 돌아와 걸기 → 줄을 풀어 내리기.

const PULLEY := 1.97       ## 도르래 높이(m) — 지도 스크립트가 우물을 폭 3m로 놓았을 때(st_well)
const DRAW := 11.0         ## 끌어 올리는 시간(초)
const LOWER := 5.0
const DEEP := -0.45        ## 두레박 손잡이가 물에 잠겼을 때 높이
const TOP := Vector2(0.74, 1.30)       ## 다 올라온 두레박 손잡이: 사람에서 앞으로·높이(work_moves.py PAIL_TOP)
const TAKE := [0.35, 0.95] ## 잡는 동작에서 두레박이 도르래 밑에서 손까지 끌려오는 때
const POUR := [0.9, 1.5, 2.5, 3.1]     ## 붓는 동작: 기울이기 시작·다 기울임·되돌리기 시작·끝
const TILT := 82.0
const SPEED := 0.95
const REST := [5.0, 12.0]

var view: MapView
var _jobs: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _init(map_view: MapView) -> void:
	view = map_view


func add(i: int, pr: Dictionary) -> void:
	var cm := view.npcs[i]
	var c: Array = pr["water"]
	var pail := view.kit.instance("st_pail")
	view.add_child(pail)
	pail.visible = false
	var rope := []
	for k: int in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = _line()
		view.add_child(mi)
		mi.visible = false
		rope.append(mi)
	_rng.seed = hash(str(pr["at"]))
	_jobs[i] = {"well": Vector2(float(c[0]), float(c[1])), "home": Vector2(cm.position.x, cm.position.z), "yaw": cm.rotation.y,
		"to": Vector2(float(c[2]), float(c[3])), "face": -deg_to_rad(float(c[4])), "state": "rest", "t": 0.0, "v": 0.0, "seen": -1.0,
		"rest": _rng.randf_range(1.0, 5.0), "pail": pail, "rope": rope, "drops": _drops(pail), "r": cm.fist("r"), "l": cm.fist("l")}
	cm.skeleton.skeleton_updated.connect(place.bind(i))


func _line() -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.012
	m.bottom_radius = 0.012
	m.height = 1.0
	m.radial_segments = 5
	m.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.3, 0.22)
	mat.roughness = 0.95
	m.material = mat
	return m


func _drops(pail: Node3D) -> CPUParticles3D:
	var p := WorkTool.water()
	p.amount = 46
	p.lifetime = 0.34
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.05, 0.02, 0.02)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 0.8
	pail.add_child(p)
	return p


func loaded(i: int) -> bool:
	return _jobs.has(i) and _jobs[i]["state"] in ["walk", "pour", "back"]


func _go(job: Dictionary, state: String) -> void:
	job["state"] = state
	job["t"] = 0.0
	job["v"] = 0.0


## 이 사람을 여기서 움직였으면 true.
func tick(i: int, dt: float) -> bool:
	if not _jobs.has(i):
		return false
	var job: Dictionary = _jobs[i]
	var cm := view.npcs[i]
	if view.clock() - float(job["seen"]) > 0.25:   # 끊겼다: 잡거나 붓던 동작은 처음부터, 줄은 당기던 만큼에서
		if job["state"] not in ["draw", "lower", "rest"]:
			job["t"] = 0.0
		job["v"] = 0.0
	job["seen"] = view.clock()
	if job["state"] in ["draw", "take", "hang", "lower"] and Vector2(cm.position.x, cm.position.z).distance_to(job["home"]) > 0.06:   # 달아났다 옴
		view.rounds.step(i, job, job["home"], job["yaw"], dt)
		return true
	job["t"] = float(job["t"]) + dt
	var t := float(job["t"])
	match str(job["state"]):
		"rest":
			if t < float(job["rest"]):
				return false
			if view.rounds.step(i, job, job["home"], job["yaw"], dt):
				_go(job, "draw")
		"draw":
			cm.play("l_draw", 0.45)
			cm.pace(1.0)
			if t >= DRAW:
				_go(job, "take")
		"take":
			_once(cm, job, "l_take_pail", "walk")
		"walk":
			if NpcWork.haul(cm, job, job["to"], job["face"], "l_walk_pail", SPEED, dt):
				_go(job, "pour")
		"pour":
			_once(cm, job, "l_pour", "back")
		"back":
			if NpcWork.haul(cm, job, job["home"], job["yaw"], "l_walk_pail", SPEED, dt):
				_go(job, "hang")
		"hang":
			_once(cm, job, "l_hang_pail", "lower")
		"lower":
			cm.play("l_draw", 0.45, -1.0)
			cm.pace(-1.0)   # 줄을 손으로 되풀어 준다
			if t >= LOWER:
				job["rest"] = _rng.randf_range(REST[0], REST[1])
				_go(job, "rest")
				cm.pace(1.0)
				view.resume(i)
	return true


func _once(cm: CharacterModel, job: Dictionary, clip: String, then: String) -> void:
	cm.play(clip, 0.35)
	cm.pace(1.0)
	if float(job["t"]) >= cm.move_of(clip).length - 0.05:
		_go(job, then)


## 도르래 밑에 매달린 두레박 손잡이의 높이.
func _depth(job: Dictionary) -> float:
	var t := float(job["t"])
	match str(job["state"]):
		"draw":   # 한 번 당길 때마다 한 뼘씩: 손을 바꿔 쥐는 동안 멈칫한다
			var a := minf(t, DRAW)
			return lerpf(DEEP, TOP.y, clampf((a - 0.11 * sin(a * TAU)) / DRAW, 0.0, 1.0))
		"lower":
			return lerpf(TOP.y, DEEP, smoothstep(0.0, 1.0, t / LOWER))
		"rest":
			return DEEP
	return TOP.y


func place(i: int) -> void:
	var job: Dictionary = _jobs[i]
	var cm := view.npcs[i]
	var pail: Node3D = job["pail"]
	var rope: Array = job["rope"]
	pail.visible = cm.visible
	for r: MeshInstance3D in rope:
		r.visible = cm.visible
	if not cm.visible:
		return
	var state := str(job["state"])
	var t := float(job["t"])
	var well: Vector2 = job["well"]
	var pulley := Vector3(well.x, PULLEY, well.y)
	var hung := Vector3(well.x, _depth(job), well.y)
	var hand := (job["r"] as Node3D).global_position
	var held := 0.0
	var tilt := 0.0
	match state:
		"take":
			held = clampf(inverse_lerp(TAKE[0], TAKE[1], t), 0.0, 1.0)
		"hang":
			var long := cm.move_of("l_hang_pail").length
			held = clampf(inverse_lerp(long - TAKE[0], long - TAKE[1], t), 0.0, 1.0)
		"walk", "back":
			held = 1.0
		"pour":
			held = 1.0
			tilt = smoothstep(POUR[0], POUR[1], t) * (1.0 - smoothstep(POUR[2], POUR[3], t))
	held = smoothstep(0.0, 1.0, held)
	var ahead := (cm.global_basis.x * Vector3(1, 0, 1)).normalized()
	var side := Vector3.UP.cross(ahead)
	var sway := sin(t * 5.5) * 3.0 if state in ["walk", "back"] else 0.0
	pail.global_transform = Transform3D(Basis(side, Vector3.UP, ahead).rotated(side, deg_to_rad(tilt * TILT + sway)), hung.lerp(hand, held))
	var drops: CPUParticles3D = job["drops"]
	drops.emitting = state == "pour" and tilt > 0.75
	drops.position = Vector3(0, -0.2, 0.17)
	drops.direction = pail.global_basis.inverse() * (ahead * 0.5 - Vector3.UP)
	# 줄: 도르래 → 두레박, 도르래 → 위 손 → 아래 손 → 땅
	var out := (job["home"] as Vector2) - well
	var rim := pulley + Vector3(out.x, 0, out.y).normalized() * 0.86
	rim.y = 0.8
	var up := (job["l"] as Node3D).global_position
	var low := hand
	if low.y > up.y:
		up = hand
		low = (job["l"] as Node3D).global_position
	if state in ["take", "hang"]:
		up = (job["l"] as Node3D).global_position
		low = up
	var at_rope := state in ["draw", "lower", "take", "hang"] and cm.current in ["l_draw", "l_take_pail", "l_hang_pail"]
	_stretch(rope[0], pulley, pail.global_position if held < 1.0 else pulley + Vector3.DOWN * 0.3)
	_stretch(rope[1], pulley, up if at_rope else rim)
	_stretch(rope[2], up if at_rope else rim, low + Vector3.DOWN * 0.35 if at_rope else rim + Vector3.DOWN * 0.5)


func _stretch(line: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	if d.length() < 0.02:
		line.visible = false
		return
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	line.global_transform = Transform3D(Basis(x, d, x.cross(y)), (a + b) * 0.5)


func tick_pails() -> void:
	for i: int in _jobs:
		place(i)
