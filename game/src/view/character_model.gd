class_name CharacterModel
extends Node3D
## 사람 모델(Quaternius 마네킹, CC0) + 동작 + 손에 든 무기.
## 모델 정면은 +Z라서 안쪽에서 90° 돌려 ActorView 규칙(정면 +X)에 맞춘다.
## 동작 이름은 tools/assets/sources.py ANIMS의 오른쪽 이름(idle, walk, heavy_a …).

const SCENE: PackedScene = preload("res://assets/characters/mannequin.glb")
const GREATSWORD: PackedScene = preload("res://assets/weapons/greatsword.glb")
const LOOPS := ["idle", "sword_idle", "gs_idle", "gs_run", "walk", "jog", "sprint", "z_idle", "z_walk", "z_run",
	"bow_aim"]
## 걷기·뛰기 동작이 원래 속도(1배)로 재생될 때 실제 이동 속도(m/s). 발이 미끄러지지 않게 재생 속도를 맞춘다.
## 잰 방법: 땅에 닿은 발(가장 낮은 발 1cm 안)이 뒤로 움직이는 속도의 중앙값(g1.1.4, 240Hz 샘플).
const STRIDE := {"walk": 0.98, "jog": 5.93, "gs_run": 3.87, "sprint": 9.26, "z_walk": 0.98, "z_run": 3.86}

var anim: AnimationPlayer
var skeleton: Skeleton3D
var body: MeshInstance3D
var weapon: Node3D
var current := ""
var _model: Node3D


func setup(tint: Color, accent: Color, with_sword: bool) -> void:
	_model = SCENE.instantiate()
	_model.rotation.y = PI * 0.5
	add_child(_model)
	anim = _model.find_child("AnimationPlayer", true, false)
	skeleton = _model.find_child("Skeleton3D", true, false)
	body = _model.find_child("Mannequin", true, false)
	for n: String in LOOPS:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_apply_look(tint, accent)
	if with_sword:
		_attach_sword()
	play("gs_idle" if with_sword else "idle", 0.0)


func _apply_look(tint: Color, accent: Color) -> void:
	# 원래 재질(흰 몸·검은 관절)을 어두운 옷감 느낌으로 바꾼다. 반실사 최종 모델은 아트 단계에서.
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = tint
	cloth.roughness = 0.78
	cloth.metallic = 0.05
	cloth.rim_enabled = true
	cloth.rim = 0.25
	cloth.rim_tint = 0.6
	var joint := StandardMaterial3D.new()
	joint.albedo_color = accent
	joint.roughness = 0.5
	joint.metallic = 0.6
	body.set_surface_override_material(0, cloth)
	if body.mesh.get_surface_count() > 1:
		body.set_surface_override_material(1, joint)


func _attach_sword() -> void:
	# 손 뼈의 쉬는 자세에서 손가락 위치를 읽어 쥐는 방향을 계산한다(다른 체형에도 그대로 맞음).
	var hand := skeleton.find_bone("hand_r")
	var inv := skeleton.get_bone_global_rest(hand).affine_inverse()
	var p_index := inv * skeleton.get_bone_global_rest(skeleton.find_bone("index_01_r")).origin
	var p_pinky := inv * skeleton.get_bone_global_rest(skeleton.find_bone("pinky_01_r")).origin
	var p_middle := inv * skeleton.get_bone_global_rest(skeleton.find_bone("middle_01_r")).origin
	var blade_dir := (p_index - p_pinky).normalized()  # 새끼 → 검지 쪽으로 날이 나온다
	var finger := p_middle.normalized()
	var width_dir := (finger - blade_dir * finger.dot(blade_dir)).normalized()  # 날의 폭 = 손가락 방향(칼날이 주먹 앞쪽)
	var flat_dir := width_dir.cross(blade_dir).normalized()
	var palm := p_middle * 0.62 - flat_dir * 0.035  # 손바닥 가운데에서 손바닥 쪽으로 조금
	var attach := BoneAttachment3D.new()
	attach.bone_name = "hand_r"
	skeleton.add_child(attach)
	weapon = GREATSWORD.instantiate()
	var b := Basis(width_dir, blade_dir, flat_dir)
	weapon.transform = Transform3D(b, palm - blade_dir * 0.1)  # 손잡이 위쪽(날밑 가까이)을 쥔다
	attach.add_child(weapon)


func play(anim_name: String, blend := 0.12, speed := 1.0) -> void:
	if not anim.has_animation(anim_name):
		return
	if anim_name == current and anim.is_playing():
		anim.speed_scale = speed
		return
	current = anim_name
	anim.play(anim_name, blend)
	anim.speed_scale = speed


## 이동 속도(m/s)에 맞춰 서기·걷기·뛰기를 고르고 재생 속도를 맞춘다.
## 대검을 든 사람은 두손으로 대검을 세워 든 서기(gs_idle)·비스듬히 든 달리기(gs_run)를 쓴다.
func locomote(speed: float, armed: bool) -> void:
	if speed < 0.25:
		play("gs_idle" if armed else "idle", 0.2)
	elif speed < 1.8:
		play("walk", 0.15, clampf(speed / STRIDE["walk"], 0.6, 1.8))
	elif armed:
		play("gs_run", 0.15, clampf(speed / STRIDE["gs_run"], 0.6, 1.75))
	elif speed < 7.5:
		play("jog", 0.15, clampf(speed / STRIDE["jog"], 0.55, 1.3))
	else:
		play("sprint", 0.15, clampf(speed / STRIDE["sprint"], 0.8, 1.3))
