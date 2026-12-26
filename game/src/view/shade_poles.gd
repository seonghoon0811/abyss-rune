class_name ShadePoles
extends Node3D
## 깃발 없는 기수의 발밑에 누운 깃대 그림자들(FoeRules shade). 깃대에는 없는 깃발이 그림자에는 달려 있다.
## 그가 몸을 돌려도 그림자는 땅의 같은 쪽을 가리킨다. 그림자를 따라가는 기술을 준비하는 동안 가장자리가 옅게 밝아진다.

const SHADE := preload("res://src/view/shade_pole.gdshader")
const WIDTH := 1.9

var _v: EnemyView
var _mats: Array[ShaderMaterial] = []


func setup(v: EnemyView, c: Dictionary) -> void:
	_v = v
	top_level = true
	var length := float(c["len"])
	var quad := PlaneMesh.new()
	quad.size = Vector2(length, WIDTH)
	quad.center_offset = Vector3(length * 0.5, 0.0, 0.0)
	var n := int(c["n"])
	for i in n:
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.rotation.y = -deg_to_rad(float(c["deg"]) + 360.0 / n * i)
		var m := ShaderMaterial.new()
		m.shader = SHADE
		m.set_shader_parameter(&"shift", i * 2.1)
		mi.material_override = m
		_mats.append(m)
		add_child(mi)


## 이 판정이 따라가는 그림자 번호. 비친 몸이 치는 판정은 shade가 사전이라 어느 그림자도 아니다(−1).
static func pole_of(st: Dictionary) -> int:
	var shade: Variant = st.get("shade", -1)
	return -1 if shade is Dictionary else int(shade)


func _process(_dt: float) -> void:
	var e := _v.enemy
	global_position = _v.global_position + Vector3(0.0, 0.045, 0.0)
	visible = _v.visible and e.alive and e.state != Enemy.State.DEAD
	for i in _mats.size():
		var hot := 0.0
		if e.state == Enemy.State.MOVE:
			for st: Dictionary in e.move["strikes"]:
				if pole_of(st) == i:
					var left := float(st["t"]) - e.state_t / e.tempo
					hot = maxf(hot, clampf(1.0 - left / 1.2, 0.0, 1.0) if left > 0.0 else clampf(1.0 + left * 2.5, 0.0, 1.0))
		_mats[i].set_shader_parameter(&"hot", hot)
