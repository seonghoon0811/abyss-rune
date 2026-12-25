class_name CaseView
extends Node3D
## 문서 지키는 파수장 곁의 문서함(FoeRules case). 위에 등 하나가 켜져 있다. 건드리면 서랍이 덜컹거리고, 그의 체력이 절반 아래로 가면 앞으로 넘어진다.
## 규칙은 정하지 않는다.

const WARM := Color(1.0, 0.72, 0.40)
const SIZE := 1.18

var _id := -1
var _vfx: VfxKit
var _fx: CombatFx
var _box: Node3D
var _lamp: Node3D
var _glow: OmniLight3D
var _tw: Tween


func setup(e: Enemy, rule: Dictionary, vfx: VfxKit, fx: CombatFx) -> void:
	_id = e.id
	_vfx = vfx
	_fx = fx
	var p := FoeRules.case_at(e, rule)
	var to := e.home - p
	transform = Transform3D(Basis(Vector3.UP, atan2(to.x, to.y)).scaled(Vector3.ONE * SIZE), Vector3(p.x, 0.0, p.y))   # 서랍이 싸움터를 본다
	_box = Node3D.new()
	add_child(_box)
	var kit := EnvKit.new()
	for m in RelicLook.dress(kit, "nm_t_deedcase"):
		var mi := MeshInstance3D.new()
		mi.mesh = m
		_box.add_child(mi)
	_lamp = CharacterModel.gk_model("res://assets/env/lk_lantern.glb", "sooty")
	_lamp.position = Vector3(-0.50, 2.17, 0.06)   # 등의 원점은 고리다
	_lamp.scale = Vector3.ONE * 0.62
	_box.add_child(_lamp)
	_glow = OmniLight3D.new()
	_glow.light_color = WARM
	_glow.omni_range = 4.2
	_glow.position = Vector3(-0.40, 2.05, 0.45)
	add_child(_glow)
	stand()


func owns(id: int) -> bool:
	return id == _id


func stand() -> void:
	if _tw != null:
		_tw.kill()
	_box.transform = Transform3D.IDENTITY
	_glow.light_energy = 2.0


## 손이 닿을 만큼 다가왔다: 서랍이 덜컹거린다.
func rattle() -> void:
	_tw = create_tween()
	for k in 5:
		_tw.tween_property(_box, ^"rotation:z", 0.028 * (1.0 if k % 2 == 0 else -1.0) * (1.0 - k * 0.18), 0.06)
	_tw.tween_property(_box, ^"rotation:z", 0.0, 0.06)


## 앞으로 넘어지며 낱장이 쏟아진다.
func fall() -> void:
	if _tw != null:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(_box, ^"rotation:x", 1.50, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tw.parallel().tween_property(_box, ^"position:y", 0.28, 0.62)
	_tw.parallel().tween_property(_glow, ^"light_energy", 0.0, 0.62)
	_tw.tween_callback(func() -> void:
		var at := global_transform * Vector3(0.0, 0.1, 1.0)
		_fx.shock(at, 2.2, 0.5, Color(0.74, 0.68, 0.56))
		_vfx.sparks(at + Vector3(0.0, 0.3, 0.0), Vector3.UP, WARM, 18, 3.4, 80.0, 0.6, 0.6, 9.0))
