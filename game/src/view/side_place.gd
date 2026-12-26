class_name SidePlace
extends MeshInstance3D
## 셋째 줄 방패의 비어 있는 왼쪽 자리(FoeRules beside): 땅에 옅게 새겨진 줄 칸과 두 발자국.
## 서 있으면 칸이 차오르고, 동료로 알아본 동안 환해졌다가 쉬는 동안엔 꺼진다.

const LOOK := preload("res://src/view/side_place.gdshader")

var _v: EnemyView
var _w: World
var _c: Dictionary
var _mat := ShaderMaterial.new()
var _glow := 0.0


func setup(v: EnemyView, w: World, c: Dictionary) -> void:
	_v = v
	_w = w
	_c = c
	top_level = true
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.5, 1.7)
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat.shader = LOOK
	material_override = _mat


func _process(dt: float) -> void:
	var e := _v.enemy
	var rules := _w.foe_rules
	var on := rules.foe == e
	visible = on and _v.visible and e.alive and e.state != Enemy.State.DEAD and rules.beside_n < int(_c["max"])
	if not visible:
		return
	var side := Vector2.from_angle(e.facing - PI * 0.5) * 1.7
	global_position = _v.global_position + Vector3(side.x, 0.045, side.y)
	rotation.y = -e.facing - PI * 0.5
	var held := e.state == Enemy.State.GROGGY and e.daze_why == "beside"
	var want := 1.0 if held else clampf(rules.beside_t / float(_c["t"]), 0.0, 1.0) * 0.8
	_glow = lerpf(_glow, want, minf(dt * 10.0, 1.0))
	_mat.set_shader_parameter(&"fill", _glow)
	_mat.set_shader_parameter(&"awake", 1.0 if held or rules.beside_ready() else 0.25)
