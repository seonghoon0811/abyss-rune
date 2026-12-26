class_name RoeView
extends Node3D
## 녹물 어미의 물알 넷(FoeRules roe): 터진 물알은 몸에서 사라지고 막 조각과 녹물이 튄다. 녹물 속에 들어갔다 나오면 다시 차 있다. 규칙은 정하지 않는다.

const AMBER := Color(1.0, 0.55, 0.18)
const POP_AT := [["sac_0", 1.0], ["sac_1", -1.0], ["sac_2", 1.0], ["sac_3", -1.0]]

var _v: EnemyView
var _vfx: VfxKit
var _fx: CombatFx


func setup(v: EnemyView, vfx: VfxKit, fx: CombatFx) -> void:
	_v = v
	_vfx = vfx
	_fx = fx


func owns(id: int) -> bool:
	return is_instance_valid(_v) and _v.enemy.id == id


func _sac(i: int) -> Array[Node]:
	return _v.model.find_children("Rust_Sac_%d*" % i, "MeshInstance3D", true, false)


func pop(i: int) -> void:
	for n in _sac(i):
		(n as MeshInstance3D).visible = false
	var sk := _v.model.skeleton
	var b := sk.find_bone(str(POP_AT[i][0]))
	if b < 0:
		return
	var at := (sk.global_transform * sk.get_bone_global_pose(b)).origin + Vector3(0.0, 0.25, 0.0)
	var out := (at - _v.global_position)
	out.y = 0.6
	_vfx.sparks(at, out.normalized(), AMBER, 22, 5.0, 45.0, 0.55, 0.6, 11.0)
	_vfx.sparks(at, Vector3.UP, WaveCrest.RUST, 16, 3.4, 70.0, 0.6, 0.7, 11.0)
	_fx.shock(Vector3(at.x, 0.08, at.z), 1.7, 0.45, WaveCrest.RUST.lightened(0.2))


func fill() -> void:
	for i in 4:
		for n in _sac(i):
			(n as MeshInstance3D).visible = true


## 녹물 속으로 드나드는 자리: 물이 둥글게 솟는다.
func dip(at: Vector3) -> void:
	_vfx.sparks(at + Vector3(0, 0.1, 0), Vector3.UP, WaveCrest.RUST.lightened(0.15), 34, 5.0, 38.0, 0.6, 0.7, 10.0)
	for r: float in [1.4, 2.6]:
		_fx.shock(at + Vector3(0, 0.07, 0), r, 0.4 + r * 0.12, WaveCrest.RUST.lightened(0.25))
