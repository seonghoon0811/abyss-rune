class_name IceLordView
extends Node3D
## 저수조의 얼음 군주 싸움의 바닥(g1.3.676): 얼음 한 장과 한가운데의 금. 금이 벌어지면 가장자리가 떨어져 나가 검은 물이 된다.
## 규칙은 정하지 않는다(BossRules, balance boss.rules.ice_lord).

const FLOOR: Shader = preload("res://src/view/shaders/cistern_ice.gdshader")
const COLD := Color(0.62, 0.86, 1.0)

var view: EnemyView
var world: World
var _vfx: VfxKit
var _mat: ShaderMaterial
var _sheet: MeshInstance3D
var _body: OmniLight3D
var _seam: OmniLight3D
var _rim := 13.0
var _gape := 0.0
var _warm := 0.0


func setup(v: EnemyView, w: World, vfx: VfxKit) -> void:
	view = v
	world = w
	_vfx = vfx
	var cfg: Dictionary = (w.data.section("boss")["rules"] as Dictionary)[v.enemy.kind]["crack"]
	var reach := float(cfg["floor"])
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_mat = ShaderMaterial.new()
	_mat.shader = FLOOR
	_mat.render_priority = 1   # 바닥에 새긴 무늬(반투명)가 얼음 위로 비치지 않게. 공격 예고(6)보다는 아래
	_mat.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
	_mat.set_shader_parameter(&"reach", reach)
	_sheet = MeshInstance3D.new()
	_sheet.mesh = quad
	_sheet.material_override = _mat
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.custom_aabb = AABB(Vector3(-reach * 1.2, -0.5, -reach * 1.2), Vector3(reach * 2.4, 1.0, reach * 2.4))
	add_child(_sheet)
	_body = _light(Color(0.88, 0.94, 1.0), 12.0)
	_body.light_energy = 3.0
	_body.light_cull_mask = CharacterModel.ACTOR_LAYER
	_seam = _light(COLD, 8.0)
	_rim = reach
	_place()


func _light(c: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = reach
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = 0.0
	add_child(l)
	return l


func _place() -> void:
	var hub := world.rules.hub if world.rules.hub != Vector2.INF else view.enemy.home
	_sheet.position = Vector3(hub.x, view.position.y + 0.03, hub.y)
	_seam.position = _sheet.position + Vector3.UP * 1.1


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"ice_set", &"arena_reset":
			_place()
		&"crack_open":
			_warm = 1.0
			if _vfx == null:
				return
			_vfx.sparks(_seam.position, Vector3.UP, COLD, 34, 6.0, 70.0, 0.9, 0.8, 9.0)
			for i in 16:   # 가장자리 얼음이 둘러가며 떨어져 나간다
				var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0 + 0.2)
				_vfx.sparks(_sheet.position + d * float(e["rim"]) + Vector3.UP * 0.2, Vector3.UP, COLD, 6, 3.4, 50.0, 0.7, 0.6, 9.0)


func _process(delta: float) -> void:
	if not is_instance_valid(view):   # 지도를 떠났거나 몸이 치워졌다
		queue_free()
		return
	if view.enemy == null:
		return
	var e := view.enemy
	var fwd := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_body.position = view.global_position + fwd * 2.2 + Vector3(1.0, 5.2, 1.0)
	var r := world.rules
	var at_work := e.state == Enemy.State.MOVE and e.move.has("mend")
	var want := 1.0 if at_work or r.mending else 0.18 * r.crack_n
	if e.state == Enemy.State.DEAD:   # 팔백 년 만에 금이 다 붙는다
		want = maxf(1.0 - e.dead_t * 0.2, 0.0)
		_gape = lerpf(_gape, 0.0, 1.0 - exp(-delta * 0.9))
	else:
		_gape = lerpf(_gape, float(r.crack_n) + (0.0 if not at_work else -0.35), 1.0 - exp(-delta * 5.0))
	_warm = lerpf(_warm, want, 1.0 - exp(-delta * 3.0))
	if r.rim > 0.0:
		_rim = lerpf(_rim, r.rim, 1.0 - exp(-delta * 3.5))
	_mat.set_shader_parameter(&"rim", _rim)
	_mat.set_shader_parameter(&"gape", _gape)
	_mat.set_shader_parameter(&"warm", _warm)
	_seam.light_energy = _warm * 1.6
