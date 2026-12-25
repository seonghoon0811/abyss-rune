class_name RelicFx
extends Node3D
## 입체 룬: 기술이 터지는 자리에 그 기술의 룬이 한 번 또렷이 솟아 켜지고, 조각조각 갈라져 날아간다. 땅에는 그 룬 꼴로 눌린 자국이 남아 식는다.
## 룬 열둘의 모양 = assets/fx/rune/<이름>.res(tools/fx/rune_mesh_pack.py). 규칙 세계를 모른다 — 이름·자리·크기만 받는다.

const RELIC: Shader = preload("res://src/view/shaders/fx_relic.gdshader")
const PRESS: Shader = preload("res://src/view/shaders/fx_press.gdshader")
const SHEET: Texture2D = preload("res://assets/fx/rune_press.png")
const IDS := ["burst", "sweep", "gust", "chain", "endure", "hunt", "riposte", "lamp", "echo", "awaken", "bladewind", "runelight"]
const N := 10

## 기술 → 바탕 룬(룬이-하는-일.md의 표). 룬을 건 기술은 건 룬이 이긴다(RuneFx.rune_of).
const BASE := {
	"hoeri": "sweep", "gareum": "sweep", "neoseol": "burst", "chidaleum": "gust", "paengi": "riposte", "kalbaram": "bladewind", "me": "endure", "dorikkae": "chain",
	"hwatotbul": "endure", "deulbul": "sweep", "hankal": "bladewind", "gareuma": "burst",
	"hwimori": "bladewind", "dolpalmae": "riposte", "doechigi": "riposte", "milmul": "gust", "barammaki": "endure", "songgot": "hunt", "dadeumi": "burst", "moli": "awaken",
	"doldam": "endure", "bitjang": "chain", "bitgil": "gust", "mulkko": "echo",
	"baramgaebi": "sweep", "jangjak": "burst", "gorang": "gust", "seongkeum": "burst", "maetdol": "awaken", "geuruteogi": "riposte", "byeorang": "burst", "ure": "echo",
	"areumdeuri": "sweep", "supgil": "endure", "neodeol": "endure", "goljjagi": "runelight",
	"mulre": "sweep", "gawi": "bladewind", "nanjang": "chain", "ssonsal": "gust", "jebi": "riposte", "bongsunga": "runelight", "ttakttaguri": "hunt", "talchum": "echo",
	"bukchum": "echo", "sinbaram": "awaken", "saengchaegi": "bladewind", "noeul": "lamp",
	"dolgae": "gust", "bitsal": "bladewind", "sonagi": "echo", "hwae": "lamp", "deot": "endure", "mulsujebi": "chain", "maenun": "hunt", "jachwi": "burst",
	"saetbyeol": "hunt", "oejul": "chain", "yeoubi": "lamp", "eoksu": "runelight",
	"byeorak": "chain", "doenseori": "endure", "ingeol": "burst", "bandi": "lamp", "sareoreum": "sweep", "geuneul": "runelight", "haetgwi": "hunt", "jinggeomdari": "gust",
	"deungdae": "awaken", "boreumdal": "runelight", "ieumjul": "riposte", "siltarae": "bladewind",
}

var clock := 0.0
var _rng := RandomNumberGenerator.new()
var _mesh: Dictionary = {}
var _quad := PlaneMesh.new()
var _r: Array[Dictionary] = []
var _p: Array[Dictionary] = []


func _init() -> void:
	_rng.seed = 12
	_quad.size = Vector2(1, 1)
	for id: String in IDS:
		_mesh[id] = load("res://assets/fx/rune/%s.res" % id)
	for i in N:
		_r.append(_make(RELIC, 0.0))
		_p.append(_make(PRESS, -30.0))
	for d in _r:
		(d["m"] as ShaderMaterial).set_shader_parameter(&"rock", GroundImpact.ROCK_ALB)
	for d in _p:
		(d["n"] as MeshInstance3D).mesh = _quad
		(d["m"] as ShaderMaterial).set_shader_parameter(&"press", SHEET)


func _make(sh: Shader, order: float) -> Dictionary:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter(&"noise3", BoomFx.NOISE3)
	var n := MeshInstance3D.new()
	n.material_override = m
	n.visible = false
	n.sorting_offset = order
	n.extra_cull_margin = 3.0
	if order < 0.0:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return {"n": n, "m": m, "t": -1.0, "life": 0.0}


func _free_one(pool: Array[Dictionary]) -> Dictionary:
	var best := pool[0]
	for d in pool:
		if float(d["t"]) < 0.0:
			return d
		if float(d["life"]) - float(d["t"]) < float(best["life"]) - float(best["t"]):
			best = d
	return best


## 룬 하나가 솟는다. size = 반지름 m, hold = 또렷이 서 있는 초, burst = 끝에 조각이 날아가는 세기(0이면 제자리에서 부서짐), rise = 솟는 높이 m.
func show_rune(id: String, at: Vector3, size: float, hold := 0.16, burst := 1.0, rise := 0.6, yaw := INF) -> Dictionary:
	if not _mesh.has(id):
		return {}
	var d := _free_one(_r)
	var n: MeshInstance3D = d["n"]
	n.mesh = _mesh[id]
	d.merge({"t": 0.0, "hold": hold, "life": hold + 0.62, "at": at, "size": size, "burst": burst, "rise": rise,
		"yaw": _rng.randf_range(-0.25, 0.25) if yaw == INF else yaw, "held": false, "follow": Callable(), "v": Vector3.ZERO}, true)
	(d["m"] as ShaderMaterial).set_shader_parameter(&"seed", _rng.randf() * 5.0)
	_pose(d)
	n.visible = true
	return d


## 땅에 룬 꼴로 눌린 자국. size = 반지름 m.
func press(id: String, at: Vector3, size: float, life := 3.2, yaw := INF) -> void:
	var k := IDS.find(id)
	if k < 0:
		return
	for o in _p:   # 겹친 자리에 남아 있던 자국은 곧 식는다(잇달아 쓰면 홈끼리 엉겨 노란 그물이 된다)
		if float(o["t"]) >= 0.0 and Vector2(at.x, at.z).distance_to(o.get("spot", Vector2.INF)) < size + float(o.get("size", 0.0)):
			o["t"] = maxf(float(o["t"]), float(o["life"]) * 0.8)
	var d := _free_one(_p)
	var n: MeshInstance3D = d["n"]
	var m: ShaderMaterial = d["m"]
	d["spot"] = Vector2(at.x, at.z)
	d["size"] = size
	n.transform = Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4) if yaw == INF else yaw).scaled(Vector3(size * 2.2, 1, size * 2.2)), Vector3(at.x, 0.06, at.z))
	m.set_shader_parameter(&"cell", Vector2(k % 4, k / 4))
	m.set_shader_parameter(&"seed", _rng.randf() * 5.0)
	m.set_shader_parameter(&"size", size * 2.2)
	d["t"] = 0.0
	d["life"] = life
	n.visible = true


func _pose(d: Dictionary) -> void:
	var t := float(d["t"])
	var up := 1.0 - pow(1.0 - clampf(t / 0.11, 0.0, 1.0), 3.0)
	var late := maxf(t - float(d["hold"]) - 0.08, 0.0)
	var s := float(d["size"]) * (0.45 + 0.55 * up)
	var at: Vector3 = (d["at"] as Vector3) + Vector3(0, float(d["rise"]) * up, 0) + (d["v"] as Vector3) * t
	# 45도로 내려다보는 카메라 쪽으로 눕혀 앞면이 보이게
	var b := Basis(Vector3.UP, float(d["yaw"]) + _face()) * Basis(Vector3.RIGHT, -0.62 + 0.25 * (1.0 - up))
	(d["n"] as MeshInstance3D).transform = Transform3D(b.scaled(Vector3(s, s, s)), at)
	var m: ShaderMaterial = d["m"]
	m.set_shader_parameter(&"lit", clampf(t / 0.13, 0.0, 1.0) * 1.05)
	m.set_shader_parameter(&"open", (1.0 - exp(-late * 5.0)) * 1.5 * float(d["burst"]))
	m.set_shader_parameter(&"melt", smoothstep(0.1, 0.54, late))
	m.set_shader_parameter(&"heat", 1.0 + 0.9 * exp(-absf(t - float(d["hold"]) - 0.06) * 16.0) - 0.75 * smoothstep(0.05, 0.4, late))


func _face() -> float:
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	return atan2(c.global_basis.z.x, c.global_basis.z.z) if c != null else 0.0


func tick(dt: float) -> void:
	clock += dt
	for d in _r:
		if float(d["t"]) < 0.0:
			continue
		d["t"] = float(d["t"]) + dt
		if bool(d["held"]):
			d["t"] = minf(float(d["t"]), float(d["hold"]))
		if float(d["t"]) > float(d["life"]):
			_off(d)
			continue
		if float(d["t"]) < float(d["hold"]) and (d["follow"] as Callable).is_valid():
			d["at"] = (d["follow"] as Callable).call()
		_pose(d)
	for d in _p:
		if float(d["t"]) < 0.0:
			continue
		d["t"] = float(d["t"]) + dt
		var t := float(d["t"])
		var life := float(d["life"])
		if t > life:
			_off(d)
			continue
		var m: ShaderMaterial = d["m"]
		m.set_shader_parameter(&"lit", clampf(t / 0.16, 0.0, 1.0) * 1.05)
		m.set_shader_parameter(&"heat", 0.2 + 0.72 * exp(-t * 2.2 / maxf(life * 0.45, 0.2)))
		m.set_shader_parameter(&"cool", smoothstep(life * 0.2, life * 0.7, t))
		m.set_shader_parameter(&"gain", smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(life * 0.72, life, t)))


func _off(d: Dictionary) -> void:
	d["t"] = -1.0
	(d["n"] as MeshInstance3D).visible = false


func clear_all() -> void:
	for d in _r:
		_off(d)
	for d in _p:
		_off(d)
