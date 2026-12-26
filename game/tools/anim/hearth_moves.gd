extends SceneTree
## 모닥불가에서 앉고 일어서는 동작(forge/hearth.py가 구운 glb)을 동작 묶음 파일로 옮긴다(g1.3.400).
## 옆의 json(무기가 손에 붙기 전까지의 길·뽑히는 때)은 동작의 meta로: rod = 장마다 Transform3D(몸 기준), held·fps, pull·slam·lamp = 때(초)
## 주인공 동작 묶음(hero_m.glb)과 따로 두어 여러 곳에서 동작을 구워도 서로 덮어쓰지 않는다.
##   godot --headless --path game -s res://tools/anim/hearth_moves.gd -- /tmp/hearth.glb

const OUT := "res://assets/characters/hearth_moves.res"


func _initialize() -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(OS.get_cmdline_user_args()[0], st)
	if err != OK:
		push_error("glb를 못 읽음 %d" % err)
		quit(1)
		return
	var made := doc.generate_scene(st)
	var src: AnimationPlayer = made.find_child("AnimationPlayer", true, false)
	var body := CharacterModel.new()
	root.add_child(body)
	body.setup(true, "hero")
	var want := str(body.anim.get_animation("sit_idle").track_get_path(0)).get_slice(":", 0)
	var extra: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0].replace(".glb", ".json")))
	var lib := AnimationLibrary.new()
	for n in src.get_animation_list():
		var a := src.get_animation(n).duplicate() as Animation
		for i in a.get_track_count():
			a.track_set_path(i, NodePath(want + ":" + str(a.track_get_path(i)).get_slice(":", 1)))
		a.loop_mode = Animation.LOOP_NONE if str(n).ends_with("_up") else Animation.LOOP_LINEAR
		_add_meta(a, extra[str(n)])
		lib.add_animation(n, a)
	(load("res://tools/anim/trim_keys.gd") as GDScript).call("trim", lib)   # 값이 그대로인 열쇠 걷기
	print("동작 ", lib.get_animation_list().size(), "개 → ", OUT, " ", ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS))
	made.free()
	body.free()
	quit()


func _add_meta(a: Animation, e: Dictionary) -> void:
	for k: String in e:
		if k != "rod":
			a.set_meta(k, float(e[k]))
	if not e.has("rod"):
		return
	var rod: Array[Transform3D] = []
	for v: Array in e["rod"]:
		var y := Vector3(v[3], v[4], v[5])
		var x := Vector3(v[6], v[7], v[8])
		x = (x - y * x.dot(y)).normalized()
		rod.append(Transform3D(Basis(x, y, x.cross(y)), Vector3(v[0], v[1], v[2])))
	a.set_meta("rod", rod)
