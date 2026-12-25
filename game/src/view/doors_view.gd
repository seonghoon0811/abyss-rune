class_name DoorsView
extends Node3D
## 잿빛 왕 오슬란을 둘러싼 문 넷(FoeRules doors). 벽 없이 문틀만 선 문이고, 열린 문 너머에서 등불 빛이 문턱으로 새어 나온다.
## 그가 닫으러 가는 문은 빛이 떨리고, 닫힌 문은 문짝이 맞물리고 빗장이 떨어지며 어두워진다. 규칙은 정하지 않는다.

const WARM := Color(1.0, 0.70, 0.36)
const LIT := 2.6
const SIZE := 1.36                  ## 문틀 크기: 문 사이가 2.7m
const OPEN := 1.85                  ## 열린 문짝이 젖혀진 각
const BAR_Y := 1.16                 ## 걸쇠 높이(문틀 치수, 크기 곱하기 전)

var _id := -1
var _vfx: VfxKit
var _fx: CombatFx
var _rows: Array[Dictionary] = []
var _call := -1
var _t := 0.0


func setup(e: Enemy, rule: Dictionary, vfx: VfxKit, fx: CombatFx) -> void:
	_id = e.id
	_vfx = vfx
	_fx = fx
	var kit := EnvKit.new()
	for i in (rule["doors"]["deg"] as Array).size():
		var p := FoeRules.door_at(e, rule, i)
		var to := e.home - p
		var spot := Node3D.new()
		spot.transform = Transform3D(Basis(Vector3.UP, atan2(to.x, to.y)).scaled(Vector3.ONE * SIZE), Vector3(p.x, 0.0, p.y))   # 앞(+Z)이 싸움터를 본다
		add_child(spot)
		_dress(kit, "nm_t_kingframe", spot)
		var leaves: Array[Node3D] = []
		for side: float in [-1.0, 1.0]:
			var leaf := Node3D.new()
			leaf.position = Vector3(1.01 * side, 0.0, 0.0)
			_dress(kit, "nm_t_kingleaf", leaf)
			spot.add_child(leaf)
			leaves.append(leaf)
		var beam := Node3D.new()
		_dress(kit, "nm_t_kingbar", beam)
		spot.add_child(beam)
		var glow := OmniLight3D.new()
		glow.light_color = WARM
		glow.omni_range = 4.6
		glow.position = Vector3(0.0, 1.3, -0.9)   # 문 너머
		spot.add_child(glow)
		var row := {"spot": spot, "leaves": leaves, "beam": beam, "glow": glow, "shut": false}
		_rows.append(row)
		_stand_open(row)


static func _dress(kit: EnvKit, mesh: String, to: Node3D) -> void:
	for m in RelicLook.dress(kit, mesh):
		var mi := MeshInstance3D.new()
		mi.mesh = m
		to.add_child(mi)


## 문짝은 바깥으로 젖혀져 있고 빗장은 설주에 기대어 있다.
func _stand_open(row: Dictionary) -> void:
	row["shut"] = false
	_swing(1.0, row)
	(row["beam"] as Node3D).transform = Transform3D(Basis(Vector3.BACK, 1.36), Vector3(1.62, 1.16, 0.34))
	(row["glow"] as OmniLight3D).light_energy = LIT


## k = 1이면 다 열림, 0이면 맞물림. 왼짝의 널은 +X로, 오른짝은 뒤집혀 −X로 뻗는다.
func _swing(k: float, row: Dictionary) -> void:
	var leaves: Array[Node3D] = row["leaves"]
	leaves[0].rotation.y = OPEN * k
	leaves[1].rotation.y = PI - OPEN * k


func owns(id: int) -> bool:
	return id == _id


## 싸움이 물러나면 문이 도로 열린다. 그가 쓰러졌으면(done) 다시 다 열린 채 빛만 남는다.
func reset(done: bool) -> void:
	_call = -1
	for row in _rows:
		if done and bool(row["shut"]):
			var tw := create_tween()
			tw.tween_interval(1.2)
			tw.tween_property(row["beam"], ^"position:y", 0.10, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(row["beam"], ^"position:z", 0.62, 0.4)
			tw.tween_method(_swing.bind(row), 0.0, 1.0, 1.6).set_trans(Tween.TRANS_SINE)
			tw.parallel().tween_property(row["glow"], ^"light_energy", LIT, 1.6)
			row["shut"] = false
		elif not done:
			_stand_open(row)


## i번째 문턱을 밟아 그가 닫으러 온다.
func call_to(i: int) -> void:
	_call = i
	_t = 0.0


func _process(dt: float) -> void:
	if _call < 0:
		return
	_t += dt
	(_rows[_call]["glow"] as OmniLight3D).light_energy = LIT * (1.35 + 0.45 * sin(_t * 17.0) + 0.2 * sin(_t * 41.0))


## 문짝이 맞물리고(0.6초) 빗장이 걸쇠에 떨어진다(1.3초). os_shut의 때와 같다.
func shut(i: int) -> void:
	_call = -1
	var row := _rows[i]
	row["shut"] = true
	var beam := row["beam"] as Node3D
	var tw := create_tween()
	tw.tween_interval(0.26)
	tw.tween_method(_swing.bind(row), 1.0, 0.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(row["glow"], ^"light_energy", 0.0, 0.34)
	tw.tween_callback(_bang.bind(row, 0.3, 1.6))
	tw.tween_property(beam, ^"transform", Transform3D(Basis.IDENTITY, Vector3(0.0, BAR_Y + 0.55, 0.24)), 0.46).set_trans(Tween.TRANS_SINE)
	tw.tween_property(beam, ^"position:y", BAR_Y, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_bang.bind(row, BAR_Y, 1.1))


func _bang(row: Dictionary, y: float, wide: float) -> void:
	var at := (row["spot"] as Node3D).global_position
	_fx.shock(at + Vector3(0.0, 0.08, 0.0), wide, 0.4, Color(0.72, 0.64, 0.52))
	_vfx.sparks(at + Vector3(0.0, y * SIZE, 0.0), Vector3.UP, WARM, 12, 2.6, 80.0, 0.45, 0.5, 9.0)
