class_name WorkTool
extends Node3D
## 일하는 사람의 연장(12-23): 빗자루·갈퀴·삽·곡괭이·도끼, 한 손으로 쓰는 톱·물뿌리개. 두 손으로 일하는 동작에서는 두 주먹을 잇는 줄에 자루를 맞추고,
## 쉬는 동작에서는 오른손으로 짚고 선다.

## long 자루 길이(m), work 이 연장을 쓰는 동작(첫째가 바탕). 두 손 연장: at = 자루 끝에 가까운 손, far = 머리에서 그 손까지(m) — 동작은
## 자루의 길을 먼저 정하고 두 손을 그 위에 얹어 구웠으므로(tools/assets/work_moves.py) 두 주먹을 이은 줄이 곧 자루다. blade = 날이 휘두르는 쪽을 봄.
## one = 오른손에만 쥠(tilt = 일할 때 앞으로 기운 각°). 톱·도끼는 앞에 나무 받침·모탕을 놓는다
const KINDS := {
	"broom": {"long": 1.6, "work": ["l_sweep"], "at": "r", "far": 1.45},
	"rake": {"long": 1.66, "work": ["l_rake"], "at": "r", "far": 1.5},
	"shovel": {"long": 1.24, "work": ["l_shovel"], "at": "r", "far": 1.14},
	"pick": {"long": 1.04, "work": ["l_mine"], "at": "l", "far": 0.95, "blade": true},
	"axe": {"long": 0.88, "work": ["l_chop"], "at": "l", "far": 0.8, "blade": true},
	"saw": {"long": 0.62, "work": ["l_saw"], "one": true, "tilt": -18.0},
	"can": {"long": 0.3, "work": ["l_water"], "one": true, "tilt": -38.0},
}
const EASE := 5.0        ## 일하는 자세 ↔ 짚고 선 자세(1/초)
const LEAN := 25.0       ## 짚고 섰을 때 가장 많이 기우는 각(°)

var kind := ""
var _who: CharacterModel
var _r: Node3D
var _l: Node3D
var _side := 1.0
var _w := 1.0
var _bench: Node3D            ## 톱질 받침·모탕(처음 일할 때 그 자리에 놓는다)
var _water: CPUParticles3D


func setup(who: CharacterModel, item: String, right: Node3D, left: Node3D, side: float) -> void:
	_who = who
	kind = item
	_r = right
	_l = left
	_side = side
	top_level = true
	_build()
	who.skeleton.skeleton_updated.connect(_place)   # 그 프레임의 손 자세가 정해진 뒤에 놓는다(먼저 놓으면 빠르게 휘두를 때 손보다 한 장 늦다)


static func has_kind(item: String) -> bool:
	return KINDS.has(item)


func working() -> bool:
	return _who.current in KINDS[kind]["work"]


func tick(dt: float) -> void:
	_w = move_toward(_w, 1.0 if working() else 0.0, dt * EASE)
	var k := smoothstep(0.0, 1.0, _w)
	if _bench != null and not _bench.visible and working():
		_bench.global_transform = Transform3D(Basis(Vector3.UP, _who.global_rotation.y), _who.global_position)
		_bench.visible = true
	if _water != null:
		_water.emitting = k > 0.9 and _out() > 0.9   # 팔을 뻗어 기울였을 때만
	_place()


func _place() -> void:
	if not is_inside_tree() or not _who.visible:
		return
	var k := smoothstep(0.0, 1.0, _w)
	var a := _rest()
	global_transform = a if k <= 0.0 else a.interpolate_with(_at_work(), k)


func _frame(head: Vector3, up: Vector3) -> Transform3D:
	var ahead := _who.global_basis.x.normalized()
	var x := up.cross(ahead)
	x = x.normalized() if x.length() > 0.05 else _who.global_basis.z.normalized()
	return Transform3D(Basis(x, up, x.cross(up)), head)


func _rest() -> Transform3D:
	if KINDS[kind].has("one"):
		return _in_right(0.0 if kind == "can" else -72.0)
	var foot := _who.global_transform * Vector3(0.14, 0.0, _side * 0.3)
	var hand := _r.global_position
	var up := (hand - foot).normalized() if hand.y - foot.y > 0.2 else Vector3.UP
	var tilt := up.angle_to(Vector3.UP)
	if tilt > deg_to_rad(LEAN):
		up = Vector3.UP.slerp(up, deg_to_rad(LEAN) / tilt).normalized()
	var long := float(KINDS[kind]["long"])
	# 자루가 손을 지나게 하고, 짧은 연장은 손 밑으로 늘어뜨린다
	return _frame(hand - up * minf((hand.y - foot.y) / up.y, long - 0.08), up)


## 물뿌리개를 앞으로 내민 만큼(0~1). 톱은 늘 1.
func _out() -> float:
	return 1.0 if kind == "saw" else smoothstep(0.05, 0.32, (_r.global_position - _who.global_position).dot(_who.global_basis.x.normalized()) / _who.scale.x)


## 오른손에 쥔 것: 원점 = 주먹, +z = 사람 앞, tilt만큼 앞이 내려간다.
func _in_right(tilt: float) -> Transform3D:
	var ahead := (_who.global_basis.x * Vector3(1, 0, 1)).normalized()
	var side := Vector3.UP.cross(ahead)
	return Transform3D(Basis(side, Vector3.UP, ahead).rotated(side, deg_to_rad(-tilt)), _r.global_position)


func _at_work() -> Transform3D:
	if KINDS[kind].has("one"):
		return _in_right(float(KINDS[kind]["tilt"]) * _out())
	var k := _who.scale.x
	var near: Node3D = _l if KINDS[kind]["at"] == "l" else _r
	var up := (near.global_position - (_r if near == _l else _l).global_position).normalized()
	var head := near.global_position - up * float(KINDS[kind]["far"]) * k
	if not KINDS[kind].has("blade"):
		head.y = maxf(head.y, _who.global_position.y - 0.1 * k)
		return _frame(head, up)
	var side := Vector3.UP.cross((_who.global_basis.x * Vector3(1, 0, 1)).normalized())   # 날이 늘 휘두르는 쪽을 보게
	side = (side - up * side.dot(up)).normalized()
	return Transform3D(Basis(side, up, side.cross(up)), head)


func _wood() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.15, 0.105)
	m.roughness = 0.86
	return m


func _iron() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.13, 0.125, 0.12)
	m.metallic = 0.6
	m.roughness = 0.52
	return m


func _add(mesh: Mesh, mat: Material, at: Vector3, basis_in := Basis()) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(basis_in, at)
	add_child(mi)


func _rod(top: float, bottom: float, height: float, sides := 6) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	return c


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


## 원점 = 머리 끝(땅에 닿는 곳), +y = 자루가 뻗는 쪽, x = 사람의 옆, z = 자루의 앞뒤.
func _build() -> void:
	var long := float(KINDS[kind]["long"])
	var wood := _wood()
	var iron := _iron()
	var from := 0.3 if kind == "broom" else (0.2 if kind == "shovel" else 0.0)
	if KINDS[kind].has("one"):
		_build_one(wood, iron)
		return
	_add(_rod(0.014, 0.017, long - from), wood, Vector3(0, (long + from) * 0.5, 0))
	match kind:
		"broom":
			var straw := StandardMaterial3D.new()
			straw.albedo_color = Color(0.36, 0.29, 0.17)
			straw.roughness = 0.95
			for i in 7:   # 마른 가지를 부채꼴로 묶은 다발
				var a := deg_to_rad((i - 3) * 8.0)
				_add(_rod(0.02, 0.032, 0.4, 5), straw, Vector3(sin(a) * 0.19, 0.38 - cos(a) * 0.19, 0.012 * (i % 2)), Basis(Vector3.BACK, a))
			_add(_rod(0.034, 0.05, 0.06, 8), iron, Vector3(0, 0.36, 0))
		"rake":
			_add(_box(Vector3(0.44, 0.03, 0.03)), wood, Vector3(0, 0.05, 0))
			for i in 8:
				_add(_rod(0.008, 0.004, 0.1, 4), iron, Vector3(-0.196 + i * 0.056, 0.02, 0.05), Basis(Vector3.RIGHT, deg_to_rad(-60.0)))
		"shovel":
			_add(_box(Vector3(0.19, 0.2, 0.012)), iron, Vector3(0, 0.17, 0))
			var tip := PrismMesh.new()
			tip.size = Vector3(0.19, 0.08, 0.012)
			_add(tip, iron, Vector3(0, 0.03, 0), Basis(Vector3.BACK, PI))
			_add(_rod(0.02, 0.026, 0.12), iron, Vector3(0, 0.3, 0))
			_add(_box(Vector3(0.13, 0.025, 0.025)), wood, Vector3(0, long, 0))
		"axe":
			var blade := PrismMesh.new()   # 날은 자루 앞쪽으로(내려치는 쪽)
			blade.size = Vector3(0.19, 0.2, 0.026)
			_add(blade, iron, Vector3(0, 0.05, -0.075), Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)))
			_add(_box(Vector3(0.036, 0.075, 0.07)), iron, Vector3(0, 0.05, -0.01))
			_block(wood)
		"pick":
			_add(_box(Vector3(0.05, 0.07, 0.07)), iron, Vector3(0, 0.03, 0))
			for s: float in [-1.0, 1.0]:   # 앞뒤로 휘어 내려간 두 날
				_add(_rod(0.008, 0.024, 0.25, 4), iron, Vector3(0, 0.045, s * 0.14), Basis(Vector3.RIGHT, s * deg_to_rad(101.0)))


## 한 손 연장. 원점 = 주먹 가운데, +z = 앞.
func _build_one(wood: Material, iron: Material) -> void:
	if kind == "saw":
		_add(_box(Vector3(0.026, 0.12, 0.05)), wood, Vector3(0, 0, 0))
		_add(_box(Vector3(0.004, 0.075, 0.56)), iron, Vector3(0, -0.03, 0.3))
		_add(_box(Vector3(0.012, 0.014, 0.56)), iron, Vector3(0, 0.012, 0.3))
		_plank(wood)
		return
	# 물뿌리개: 고리 손잡이에 매달린 통과 앞으로 뻗은 주둥이
	_add(_rod(0.1, 0.125, 0.23, 10), iron, Vector3(0, -0.2, 0))
	for s: float in [-1.0, 1.0]:
		_add(_rod(0.007, 0.007, 0.13, 4), iron, Vector3(0, -0.045, s * 0.045), Basis(Vector3.RIGHT, s * deg_to_rad(44.0)))
	_add(_rod(0.012, 0.02, 0.3, 6), iron, Vector3(0, -0.17, 0.2), Basis(Vector3.RIGHT, deg_to_rad(52.0)))
	_add(_rod(0.034, 0.014, 0.05, 8), iron, Vector3(0, -0.075, 0.325), Basis(Vector3.RIGHT, deg_to_rad(52.0)))
	_water = water()
	_water.position = Vector3(0, -0.06, 0.35)
	add_child(_water)


## 쏟아지는 물방울(물뿌리개·물동이).
static func water() -> CPUParticles3D:
	var drop := SphereMesh.new()
	drop.radius = 0.013
	drop.height = 0.05
	drop.radial_segments = 4
	drop.rings = 2
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.72, 0.8, 0.86, 0.9)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.1
	drop.material = wet
	var p := CPUParticles3D.new()
	p.mesh = drop
	p.amount = 26
	p.lifetime = 0.42
	p.emitting = false
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.025
	p.direction = Vector3(0, 0.1, 1)
	p.spread = 9.0
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.1
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _bench_node() -> void:
	_bench = Node3D.new()
	_bench.top_level = true
	_bench.visible = false
	add_child(_bench)


func _put(mesh: Mesh, mat: Material, at: Vector3, turn := Basis()) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(turn, at)
	_bench.add_child(mi)


## 장작 패는 모탕: 굵은 토막 위에 걸친 통나무(도끼날이 닿는 곳)와 둘레에 떨어진 쪼갠 장작.
func _block(wood: Material) -> void:
	var pale := StandardMaterial3D.new()
	pale.albedo_color = Color(0.36, 0.28, 0.185)
	pale.roughness = 0.9
	_bench_node()
	_put(_rod(0.25, 0.28, 0.27, 11), wood, Vector3(0.88, 0.135, 0))
	_put(_rod(0.225, 0.225, 0.012, 11), pale, Vector3(0.88, 0.272, 0))
	_put(_rod(0.075, 0.08, 0.5, 9), wood, Vector3(0.86, 0.35, -0.02), Basis(Vector3.RIGHT, PI * 0.5))
	for s: float in [-1.0, 1.0]:
		_put(_rod(0.068, 0.068, 0.008, 9), pale, Vector3(0.86, 0.35, -0.02 + s * 0.251), Basis(Vector3.RIGHT, PI * 0.5))
	for c: Array in [[1.25, 0.32, 0.5], [1.12, -0.46, 2.1], [0.98, 0.56, 1.3], [1.42, -0.1, 2.7], [0.74, -0.6, 0.2]]:
		var half := PrismMesh.new()
		half.size = Vector3(0.13, 0.075, 0.42)
		_put(half, pale, Vector3(c[0] + 0.04, 0.036, c[1]), Basis(Vector3.UP, c[2]))


## 톱질 받침: 다리 벌린 틀 둘 위에 널빤지. 톱날이 널빤지 오른쪽 끝을 가로지른다(x = 사람 앞, z = 오른쪽).
func _plank(wood: Material) -> void:
	var pale := StandardMaterial3D.new()
	pale.albedo_color = Color(0.33, 0.255, 0.17)
	pale.roughness = 0.9
	_bench_node()
	_put(_box(Vector3(0.3, 0.045, 1.5)), pale, Vector3(0.7, 0.845, -0.4), Basis())
	for z: float in [-0.95, -0.12]:
		_put(_box(Vector3(0.56, 0.07, 0.08)), wood, Vector3(0.7, 0.787, z), Basis())
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_put(_rod(0.018, 0.022, 0.8), wood, Vector3(0.7 + sx * 0.24, 0.385, z + sz * 0.09), Basis(Vector3.RIGHT, -sz * 0.2) * Basis(Vector3.BACK, sx * 0.1))
