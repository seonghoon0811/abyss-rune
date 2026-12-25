extends SceneTree
## 새 무기 동작(12-24): motion_forge.write(clips, out_path)가 구운 임시 glb → 무기마다 따로 된 동작 묶음(.res).
## 주인공 동작 묶음(hero_m.glb)을 고치지 않으니 여러 스레드가 동시에 굽고 합쳐도 부딪히지 않는다. 묶음은 KitView DATA moves에 적음.
## 이미 있는 묶음에 더하기: 같은 이름은 바꾸고 나머지는 둠(기술 하나만 다시 구워도 됨). --fresh = 새로.
##   godot --headless --path game -s res://tools/anim/kit_moves.gd -- /tmp/sns.glb res://assets/characters/moves_sns.res [--fresh]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("쓰는 법: -- <임시.glb> <res://…/moves_무기.res> [--fresh]")
		quit(1)
		return
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(args[0], st)
	if err != OK:
		push_error("glb를 못 읽음 %d" % err)
		quit(1)
		return
	var made := doc.generate_scene(st)
	var src: AnimationPlayer = made.find_child("AnimationPlayer", true, false)
	var body := CharacterModel.new()
	root.add_child(body)
	body.setup(true, "hero")
	var want := str(body.anim.get_animation("gs_idle").track_get_path(0)).get_slice(":", 0)
	var out := args[1]
	var lib: AnimationLibrary = null
	if not args.has("--fresh") and ResourceLoader.exists(out):
		lib = (load(out) as AnimationLibrary).duplicate(true) as AnimationLibrary
	if lib == null:
		lib = AnimationLibrary.new()
	for n in src.get_animation_list():
		if body.anim.get_animation_library("").has_animation(n) and not lib.has_animation(n):
			push_error("이름이 주인공 동작과 겹침(무기 앞머리를 붙일 것): " + n)
			continue
		var a := src.get_animation(n).duplicate() as Animation
		for i in a.get_track_count():
			a.track_set_path(i, NodePath(want + ":" + str(a.track_get_path(i)).get_slice(":", 1)))
		a.loop_mode = Animation.LOOP_NONE   # 되풀이는 KitView loops(CharacterModel._add_kits)
		if lib.has_animation(n):
			lib.remove_animation(n)
		lib.add_animation(n, a)
	(load("res://tools/anim/trim_keys.gd") as GDScript).call("trim", lib)   # 값이 그대로인 열쇠 걷기
	print("동작 ", lib.get_animation_list().size(), "개 → ", out, " ", ResourceSaver.save(lib, out, ResourceSaver.FLAG_COMPRESS))
	made.free()
	body.free()
	quit()
