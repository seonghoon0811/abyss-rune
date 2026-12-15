class_name CharacterModel
extends Node3D
## 주인공 모델(광전사·남: Quaternius 옷·머리 CC0 + 직접 만든 망토·방패) + 동작 + 손에 든 대검.
## 몸·질감은 tools/assets/build_assets.py build --only hero 로 굽는다(옷 색은 잿빛·흙빛으로 바꿔 둠).
## 모델 정면은 +Z라서 안쪽에서 90° 돌려 ActorView 규칙(정면 +X)에 맞춘다.
## 동작 이름은 tools/assets/sources.py ANIMS의 오른쪽 이름(idle, walk, heavy_a …).

const SCENE: PackedScene = preload("res://assets/characters/hero_m.glb")
const GREATSWORD: PackedScene = preload("res://assets/weapons/greatsword.glb")
const RIM_SHADER: Shader = preload("res://src/view/shaders/rim.gdshader")
const LOOPS := ["idle", "sword_idle", "gs_idle", "gs_run", "walk", "jog", "sprint", "z_idle", "z_walk", "z_run",
	"bow_aim"]
## 걷기·뛰기 동작이 원래 속도(1배)로 재생될 때 실제 이동 속도(m/s). 발이 미끄러지지 않게 재생 속도를 맞춘다.
## 잰 방법: 땅에 닿은 발(가장 낮은 발 1cm 안)이 뒤로 움직이는 속도의 중앙값(240Hz 샘플).
## 주인공 몸(g1.2.0)에서 다시 잼. 망자 동작(z_*)은 옛 마네킹에서 잰 값 — 망자 몸을 만들 때 다시 잰다.
const STRIDE := {"walk": 1.03, "jog": 6.14, "gs_run": 3.56, "sprint": 9.75, "z_walk": 0.98, "z_run": 3.86}
## 대검을 든 채라도 왼손을 손잡이에서 떼는 동작(구르기·쓰러짐·줍기·물약 등). 나머지는 두 손으로 쥔다(GripIK).
const ONE_HAND := ["roll", "death_a", "death_b", "chest_open", "consume", "knockback", "hit_chest", "hit_head",
	"dodge_left", "dodge_right", "bow_aim", "bow_notch", "bow_shoot", "z_bite", "z_idle", "z_run", "z_scratch",
	"z_spawn", "z_walk", "idle", "jog", "sprint"]
const GRIP_BLEND := 0.15   ## 왼손을 쥐고 놓는 데 걸리는 시간(초)

var anim: AnimationPlayer
var skeleton: Skeleton3D
var weapon: Node3D
var current := ""
var grip: GripIK
var _model: Node3D
var _grip_goal := 0.0


func setup(with_sword: bool) -> void:
	_model = SCENE.instantiate()
	_model.rotation.y = PI * 0.5
	add_child(_model)
	anim = _model.find_child("AnimationPlayer", true, false)
	skeleton = _model.find_child("Skeleton3D", true, false)
	for n: String in LOOPS:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	if with_sword:
		_attach_sword()
		_add_rim()
	play("gs_idle" if with_sword else "idle", 0.0)


## 주인공 외곽 테두리 빛(rim.gdshader): 몸·옷·검 메시마다 덧그리기 재질 하나를 같이 쓴다.
func _add_rim() -> void:
	var rim := ShaderMaterial.new()
	rim.shader = RIM_SHADER
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_overlay = rim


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
	grip = GripIK.new()
	if grip.setup(skeleton):
		skeleton.add_child(grip)
		grip.influence = 0.0
	else:
		grip = null


func _process(delta: float) -> void:
	if grip != null:
		grip.influence = move_toward(grip.influence, _grip_goal, delta / GRIP_BLEND)


func play(anim_name: String, blend := 0.12, speed := 1.0) -> void:
	if not anim.has_animation(anim_name):
		return
	if anim_name == current and anim.is_playing():
		anim.speed_scale = speed
		return
	current = anim_name
	anim.play(anim_name, blend)
	anim.speed_scale = speed
	_grip_goal = 0.0 if anim_name in ONE_HAND else 1.0
	if blend <= 0.0 and grip != null:
		grip.influence = _grip_goal   # 섞지 않고 바로 바꾸는 재생(시험 캡처 등)이면 손도 바로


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
