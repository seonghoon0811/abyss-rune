class_name CrossbowRig
extends Node3D
## 쇠뇌 한 자루의 움직임(쌍석궁·대쇠뇌 모델에 붙음): 쏘면 활대가 앞으로 튕기고 시위가 떨리며, 룬 탄창이 한 칸 돌아 다음 살을 올리고
## 시위가 저절로 다시 당겨진다. 시위는 모델에 없어 활대 끝 — 걸쇠 — 활대 끝을 잇는 두 토막으로 그린다.
## 붙이는 곳 = CharacterModel._attach_kit, 쏘라고 부르는 곳 = BoltFx.

const SNAP := 0.26          ## 활대가 튕겨 나가는 각(rad)
const CELLS := 6            ## 탄창 한 바퀴의 칸

var cock_t := 0.12          ## 다시 당기는 초(대쇠뇌는 길다)
var hold_open := false      ## 당기지 않고 둠(광선·빈 쇠뇌)
var _limb: Array[Node3D] = []
var _tip: Array[Node3D] = []
var _rest: Array[Basis] = []
var _nut: Node3D
var _drum: Node3D
var _bolt: Node3D
var _lever: Node3D
var _seg: Array[MeshInstance3D] = []
var _t := 9.0               ## 쏜 뒤 지난 초
var _cell := 0
var _spin := 0.0
static var _line: ShaderMaterial


## 이 모델에 활대가 있으면 붙인다(없으면 null).
static func attach(w: Node3D, heavy := false) -> CrossbowRig:
	if w.find_child("limb_p", true, false) == null:
		return null
	var r := CrossbowRig.new()
	r.name = "rig"
	r.cock_t = 0.42 if heavy else 0.12
	w.add_child(r)
	r._bind(w)
	return r


static func of(w: Node3D) -> CrossbowRig:
	return w.get_node_or_null("rig") as CrossbowRig if w != null else null


func _bind(w: Node3D) -> void:
	for s: String in ["p", "n"]:
		var l := w.find_child("limb_" + s, true, false) as Node3D
		_limb.append(l)
		_rest.append(l.basis)
		_tip.append(w.find_child("tip_" + s, true, false) as Node3D)
	_nut = w.find_child("nut", true, false) as Node3D
	_drum = w.find_child("drum", true, false) as Node3D
	_bolt = w.find_child("bolt", true, false) as Node3D
	_lever = w.find_child("lever", true, false) as Node3D
	if _line == null:
		_line = ShaderMaterial.new()
		_line.shader = CharacterModel.THIN_LINE
		_line.set_shader_parameter(&"color", Color(0.5, 0.38, 0.24))
		_line.set_shader_parameter(&"energy", 0.3)
		_line.set_shader_parameter(&"radius", 0.004)
		_line.set_shader_parameter(&"min_px", 1.3)
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = CharacterModel.line_mesh()
		mi.material_override = _line
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_seg.append(mi)
	_place(1.0, 0.0)


func fire() -> void:
	_t = 0.0
	_cell += 1


func muzzle() -> Vector3:
	var m := get_parent().find_child("muzzle", true, false) as Node3D
	return m.global_position if m != null else global_position


func aim() -> Vector3:
	return global_basis.x.normalized()


func _process(dt: float) -> void:
	_t += dt
	var k := 0.0 if hold_open else smoothstep(0.04, cock_t, _t)
	_place(k, exp(-_t * 26.0) * sin(_t * 190.0) if _t < 0.2 else 0.0)
	_bolt.visible = k > 0.85
	_spin = lerpf(_spin, float(_cell) * TAU / CELLS, 1.0 - exp(-dt * 34.0))
	_drum.rotation.x = _spin
	if _lever != null:   # 당김쇠: 뒤로 젖혔다가 제자리
		_lever.rotation.z = 0.55 * sin(PI * clampf((_t - 0.06) / maxf(cock_t - 0.06, 0.01), 0.0, 1.0))


## k 1 = 당겨 걸림, 0 = 풀림. shiver = 놓인 시위의 떨림.
func _place(k: float, shiver: float) -> void:
	for i in 2:
		_limb[i].basis = _rest[i] * Basis(Vector3.UP, (-SNAP if i == 0 else SNAP) * (1.0 - k + shiver * 0.12))
	var a := to_local(_tip[0].global_position) if is_inside_tree() else _local(_tip[0])
	var b := to_local(_tip[1].global_position) if is_inside_tree() else _local(_tip[1])
	var nut := to_local(_nut.global_position) if is_inside_tree() else _local(_nut)
	var mid := (a + b) * 0.5
	var at := mid.lerp(nut, k) + Vector3(shiver * 0.03, 0, 0)
	_stretch(_seg[0], a, at)
	_stretch(_seg[1], at, b)


func _local(n: Node3D) -> Vector3:
	var t := n.transform
	var p := n.get_parent() as Node3D
	while p != null and p != get_parent():
		t = p.transform * t
		p = p.get_parent() as Node3D
	return t.origin


static func _stretch(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var ln := maxf(d.length(), 0.001)
	var y := d / ln
	var x := y.cross(Vector3(0, 0, 1))
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	mi.transform = Transform3D(Basis(x, y * ln, x.cross(y).normalized()), (a + b) * 0.5)
