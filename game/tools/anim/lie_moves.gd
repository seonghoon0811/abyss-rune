extends SceneTree
## 누워 자는 동작(「사슬 왕의 장부」 숨을 재는 방, 침상·들것 어디에나): 서 있는 자세를 등을 대고 눕히고 가슴이 오르내리게 한다.
##   godot --headless --path game -s res://tools/anim/lie_moves.gd
## lie_breath = 한 숨 6초(들숨 2.4초). 같은 때에 시작한 사람은 끝까지 같이 숨을 쉰다.

const OUT := "res://assets/characters/lie_moves.res"
const FROM := "l_stand_calm"
const LONG := 6.0
const FPS := 15
const HIGH := 0.13   ## 등이 닿는 높이에서 골반까지


func _initialize() -> void:
	var body := CharacterModel.new()
	root.add_child(body)
	body.setup(true, "hero")
	var src := body.anim.get_animation(FROM)
	var sk := body.skeleton
	var path := str(src.track_get_path(0)).get_slice(":", 0)
	var q := {}
	for i in src.get_track_count():
		if src.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			q[str(src.track_get_path(i)).get_slice(":", 1)] = src.rotation_track_interpolate(i, 0.0)
	var hip := "pelvis"
	var up := Transform3D.IDENTITY   # 골반 위의 뼈(root) 몫
	var p := sk.get_bone_parent(sk.find_bone(hip))
	while p >= 0:
		up = sk.get_bone_rest(p) * up
		p = sk.get_bone_parent(p)
	var stand := (up.basis.get_rotation_quaternion() * (q[hip] as Quaternion)).normalized()
	var lie := Quaternion(Vector3.RIGHT, -PI * 0.5) * stand   # 얼굴이 하늘로, 머리가 뒤(-z)로
	q[hip] = up.basis.get_rotation_quaternion().inverse() * lie
	q["Head"] = (q["Head"] as Quaternion) * Quaternion(Vector3.UP, 0.16)
	var a := Animation.new()
	a.length = LONG
	a.loop_mode = Animation.LOOP_LINEAR
	var pt := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(pt, NodePath(path + ":" + hip))
	a.position_track_insert_key(pt, 0.0, up.affine_inverse() * Vector3(0.0, HIGH, 0.0))
	for b: String in q:
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, NodePath(path + ":" + b))
		var amp: float = {"spine_02": 2.6, "spine_03": 3.4, "neck_01": -4.4, "clavicle_l": 1.6, "clavicle_r": -1.6}.get(b, 0.0)
		if amp == 0.0:
			a.rotation_track_insert_key(t, 0.0, q[b])
			continue
		var bone := sk.find_bone(b)
		var side := (sk.get_bone_global_rest(bone).basis.get_rotation_quaternion().inverse() * Vector3.RIGHT).normalized()
		for k in int(LONG * FPS) + 1:
			var s := float(k) / FPS
			a.rotation_track_insert_key(t, s, (q[b] as Quaternion) * Quaternion(side, -deg_to_rad(amp) * _lung(s)))
	var lib := AnimationLibrary.new()
	lib.add_animation("lie_breath", a)
	(load("res://tools/anim/trim_keys.gd") as GDScript).call("trim", lib)   # 값이 그대로인 열쇠 걷기
	print("저장 ", error_string(ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)))
	quit()


## 들숨 2.4초, 머묾, 날숨 2.6초
func _lung(s: float) -> float:
	if s < 2.4:
		return smoothstep(0.0, 1.0, s / 2.4)
	return 1.0 - smoothstep(0.0, 1.0, clampf((s - 2.7) / 2.6, 0.0, 1.0))
