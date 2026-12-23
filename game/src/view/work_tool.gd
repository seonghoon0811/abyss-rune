class_name WorkTool
extends Node3D
## 일하는 사람의 연장(12-23): 빗자루·갈퀴·삽·곡괭이. 두 손으로 일하는 동작에서는 두 주먹을 잇는 줄에 자루를 맞추고,
## 쉬는 동작에서는 오른손으로 짚고 선다. 동작을 연장마다 따로 굽지 않아도 손과 자루가 맞는다.

## 자루 길이, 머리에서 두 손 가운데까지(m), 이 연장을 쓰는 동작(첫째가 바탕), way = ground 머리가 늘 땅에 닿음 · line 두 손을 이은 줄 · over 오른손 너머로 뻗음
const KINDS := {
	"broom": {"long": 1.58, "mid": 1.34, "work": ["l_sweep", "l_sweep_b"], "way": "ground"},
	"rake": {"long": 1.72, "mid": 1.48, "work": ["l_rake", "l_sweep_b"], "way": "ground"},
	"shovel": {"long": 1.3, "mid": 0.98, "work": ["l_shovel"], "way": "line"},
	"pick": {"long": 0.86, "mid": 0.6, "work": ["l_mine"], "way": "over"},
}
const EASE := 5.0        ## 일하는 자세 ↔ 짚고 선 자세(1/초)
const LEAN := 25.0       ## 짚고 섰을 때 가장 많이 기우는 각(°)

var kind := ""
var _who: CharacterModel
var _r: Node3D
var _l: Node3D
var _side := 1.0
var _w := 1.0
var _heading := Vector3.ZERO   ## 머리가 향한 쪽(떨림을 거른 것)


func setup(who: CharacterModel, item: String, right: Node3D, left: Node3D, side: float) -> void:
	_who = who
	kind = item
	_r = right
	_l = left
	_side = side
	top_level = true
	_build()


static func has_kind(item: String) -> bool:
	return KINDS.has(item)


func working() -> bool:
	return _who.current in KINDS[kind]["work"]


func tick(dt: float) -> void:
	_w = move_toward(_w, 1.0 if working() else 0.0, dt * EASE)
	var k := smoothstep(0.0, 1.0, _w)
	var a := _rest()
	global_transform = a if k <= 0.0 else a.interpolate_with(_at_work(dt), k)


func _frame(head: Vector3, up: Vector3) -> Transform3D:
	var ahead := _who.global_basis.x.normalized()
	var x := up.cross(ahead)
	x = x.normalized() if x.length() > 0.05 else _who.global_basis.z.normalized()
	return Transform3D(Basis(x, up, x.cross(up)), head)


func _rest() -> Transform3D:
	var foot := _who.global_transform * Vector3(0.14, 0.0, _side * 0.3)
	var hand := _r.global_position
	var up := (hand - foot).normalized() if hand.y - foot.y > 0.2 else Vector3.UP
	var tilt := up.angle_to(Vector3.UP)
	if tilt > deg_to_rad(LEAN):
		up = Vector3.UP.slerp(up, deg_to_rad(LEAN) / tilt).normalized()
	var long := float(KINDS[kind]["long"])
	# 자루가 손을 지나게 하고, 짧은 연장은 손 밑으로 늘어뜨린다
	return _frame(hand - up * minf((hand.y - foot.y) / up.y, long - 0.08), up)


func _at_work(dt: float) -> Transform3D:
	var r := _r.global_position
	var l := _l.global_position
	var mid := (r + l) * 0.5
	var d := float(KINDS[kind]["mid"])
	var floor_y := _who.global_position.y
	match str(KINDS[kind]["way"]):
		"ground":
			var ahead := _who.global_basis.x.normalized()
			var way := (l - r) * Vector3(1, 0, 1) * 3.0 + ahead * 0.45
			_heading = way.normalized() if _heading == Vector3.ZERO else _heading.lerp(way.normalized(), minf(dt * 12.0, 1.0)).normalized()
			var drop := minf(mid.y - floor_y, d * 0.98)
			var head := mid + _heading * sqrt(d * d - drop * drop) - Vector3.UP * drop
			# 두 손이 벌어져 있으면 두 손을 이은 줄이 땅에 닿는 곳으로(손에서 자루가 뜨지 않게)
			var line := r - l
			if line.y > 0.05:
				var out := -line * Vector3(1, 0, 1) / line.y * (mid.y - floor_y)
				out = out.limit_length(sqrt(d * d - drop * drop))   # 자루보다 멀리 뻗지 않게
				head = head.lerp(Vector3(mid.x + out.x, floor_y, mid.z + out.z), smoothstep(0.08, 0.22, line.length()))
			return _frame(head, (mid - head).normalized())
		"line":
			var up := (r - l).normalized()
			var head := mid - up * d
			if head.y < floor_y + 0.02 and up.y > 0.1:
				head += up * minf((floor_y + 0.02 - head.y) / up.y, 0.35)
			return _frame(head, up)
	var out := (r - l).normalized()
	return _frame(mid + out * d, -out)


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
		"pick":
			_add(_box(Vector3(0.05, 0.07, 0.07)), iron, Vector3(0, 0.03, 0))
			for s: float in [-1.0, 1.0]:   # 앞뒤로 휘어 내려간 두 날
				_add(_rod(0.008, 0.024, 0.25, 4), iron, Vector3(0, 0.045, s * 0.14), Basis(Vector3.RIGHT, s * deg_to_rad(101.0)))
