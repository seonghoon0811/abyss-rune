class_name FoeBow
extends Node3D
## 적이 쥔 활의 시위와 화살(g1.3.660). 활대는 몸 모델에 붙어 있고, 당기는 동안 꺾이는 시위와 걸린 화살만 여기서 그린다.
## 시위를 잡는 동작(HOLD)에서는 시위 가운데가 오른손 손가락을 따라가고, 놓으면 떨리다 멎는다.

## 몸 → 활고자 둘·줌통·살이 나가는 쪽(지은 자세의 몸 좌표. tools/assets/crown_foes.py가 활을 지을 때 찍어 준다. 수비대 궁수는 band_kit.py의 archer)
const BOWS := {"foe_crown_bow": {"top": Vector3(0.4782, 1.2242, 0.7185), "low": Vector3(0.6390, 0.9175, -0.5657), "grip": Vector3(0.6347, 0.9903, 0.1052), "aim": Vector3(0.6650, -0.7033, 0.2512)},
	"foe_garrison_archer": {"top": Vector3(0.6401, 1.4515, 0.6570), "low": Vector3(0.6401, 1.4515, -0.7800), "grip": Vector3(0.7450, 1.4515, -0.0615), "aim": Vector3(1.0, 0.0, 0.0)}}
## 동작 → [시위를 잡는 때, 놓는 때](초). 한 동작에 여러 대를 쏘면 그만큼 적는다
const HOLD := {"kb_draw": [[0.36, 9.0]], "kb_sky": [[0.42, 0.96]], "gq_draw": [[0.36, 9.0]],
	"li_count": [[0.62, 0.95], [1.18, 1.45], [1.68, 1.95], [2.6, 2.93]], "li_nock": [[0.4, 1.05], [1.24, 1.45]], "li_gap": [[0.74, 1.3]],
	"li_sky": [[0.48, 0.61], [0.78, 0.91], [1.08, 1.21]]}
const SHAFT := 0.80          ## 화살 길이(m)
const STRING := Color(0.46, 0.42, 0.36)
const WOOD := Color(0.50, 0.42, 0.32)

var _model: CharacterModel
var _finger := -1
var _seg: Array[MeshInstance3D] = []
var _arrow: MeshInstance3D
var _head: MeshInstance3D
var _top := Vector3.ZERO
var _low := Vector3.ZERO
var _grip := Vector3.ZERO
var _aim := Vector3.FORWARD
var _since := 9.0            ## 시위를 놓은 뒤 지난 시간


## 몸에 활이 있으면 시위를 매단다.
static func attach(model: CharacterModel, body: String) -> void:
	if not BOWS.has(body):
		return
	var inv := _bind(model.skeleton, "hand_l")
	var at := BoneAttachment3D.new()
	at.bone_name = "hand_l"
	model.skeleton.add_child(at)
	var bow := FoeBow.new()
	bow._model = model
	bow._finger = model.skeleton.find_bone("middle_02_r")
	var b: Dictionary = BOWS[body]
	bow._top = inv * (b["top"] as Vector3)
	bow._low = inv * (b["low"] as Vector3)
	bow._grip = inv * (b["grip"] as Vector3)
	bow._aim = (inv.basis * (b["aim"] as Vector3)).normalized()
	at.add_child(bow)


## 몸을 지은 자세(크게 벌린 팔)에서 그 뼈의 자리로 옮기는 변환. 뼈대의 쉬는 자세와 다르므로 살갗에 적힌 값을 쓴다.
static func _bind(sk: Skeleton3D, bone: String) -> Transform3D:
	for n: Node in sk.find_children("*", "MeshInstance3D", true, false):
		var skin := (n as MeshInstance3D).skin
		if skin == null:
			continue
		for i in skin.get_bind_count():
			if skin.get_bind_name(i) == bone or skin.get_bind_bone(i) == sk.find_bone(bone):
				return skin.get_bind_pose(i)
	return sk.get_bone_global_rest(sk.find_bone(bone)).affine_inverse()


func _ready() -> void:
	var string := CharacterModel.line_mat(STRING, 0.35, 0.003, 1.1)
	_seg = [_line(string), _line(string)]
	_arrow = _line(CharacterModel.line_mat(WOOD, 0.4, 0.006, 1.6))
	_head = _line(CharacterModel.line_mat(Color(0.62, 0.64, 0.68), 0.5, 0.011, 2.4))
	_string((_top + _low) * 0.5)


func _line(mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = CharacterModel.line_mesh()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _process(delta: float) -> void:
	var mid := (_top + _low) * 0.5
	var held := false
	var nock := mid
	var clip := _model.anim.current_animation
	if HOLD.has(clip):
		var t := _model.anim.current_animation_position
		if (HOLD[clip] as Array).any(func(span: Array) -> bool: return t >= float(span[0]) and t < float(span[1])):
			var p := global_transform.affine_inverse() * (_model.skeleton.global_transform * _model.skeleton.get_bone_global_pose(_finger)).origin
			held = (p - mid).dot(_aim) < 0.03 and (p - mid).length() < 1.1
			if held:
				nock = p
	_since = 0.0 if held else _since + delta
	if not held and _since < 0.35:
		nock += _aim * 0.05 * exp(-_since / 0.07) * sin(_since * TAU * 20.0)
	_string(nock)
	_arrow.visible = held
	_head.visible = held
	if held:
		var dir := (_grip + _aim * 0.02 - nock).normalized()
		CharacterModel.seg_between(_arrow, nock, nock + dir * SHAFT)
		CharacterModel.seg_between(_head, nock + dir * (SHAFT - 0.02), nock + dir * (SHAFT + 0.05))


func _string(nock: Vector3) -> void:
	CharacterModel.seg_between(_seg[0], _top, nock)
	CharacterModel.seg_between(_seg[1], nock, _low)
