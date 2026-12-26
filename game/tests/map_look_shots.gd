extends SceneTree
## Tab 겹친 지도 찍기(12-23 「가 잿불 길」 확인): 지도 끈 화면·편 순간(ping)·편 뒤(look).
##   xvfb-run … -s res://tests/map_look_shots.gd -- --out=/tmp/look [--at=x,z] [--dark 바탕 절반 밝기] [--probe 퀘스트 표시·사람 자리만 찍고 끝]

const MAIN_SCENE := "res://src/app/main.tscn"
var _out := "/tmp/look"
var _at := Vector2.INF


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--at="):
			var p := arg.substr(5).split(",")
			_at = Vector2(float(p[0]), float(p[1]))
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	World.spawn_default = false
	var main: Node = (load(MAIN_SCENE) as PackedScene).instantiate()
	main.set("auto_graphics", false)
	main.set("skip_warm", true)
	root.add_child(main)
	while not bool(main.get("playing")):
		await process_frame
	var world: World = main.get("world")
	var hud: Hud = main.get("hud")
	world.spawn_enabled = false
	await _frames(8)
	print("start ", world.player.pos, " map ", world.map.id)
	var z0: Dictionary = world.map.zones[0]
	print("camp label_at ", z0.get("label_at", "none"), " name ", z0.get("name", ""))
	print("marks ", world.quests.marks(), " cur ", world.quests.cur)
	for it in world.inter.items:
		if str(it["what"]) == "npc":
			print("npc ", it["talk"], " ", it["pos"])
	if OS.get_cmdline_user_args().has("--probe"):
		quit()
		return
	var mm := hud.minimap
	var from := world.player.pos
	for mk in world.map.markers:
		if not (str(mk["type"]) in ["exit", "lamp"]):
			continue
		var goal := world.nav.resolve_target(MapDef.marker_pos(mk), from, 4.0)
		if goal == Vector2.INF:
			continue
		var path := world.nav.find_path(from, goal)
		var a := from
		for q in path:
			var n := int(a.distance_to(q) / 6.0) + 1
			for i in n + 1:
				mm.call("_reveal", a.lerp(q, float(i) / float(n)))
			a = q
	if OS.get_cmdline_user_args().has("--dark"):   # 맵 스레드 밝기 고침 전 흉내: 바탕만 어둡게(지도 겹침은 2D라 안 바뀜)
		for we in root.find_children("*", "WorldEnvironment", true, false):
			var env: Environment = (we as WorldEnvironment).environment
			env.adjustment_enabled = true
			env.adjustment_brightness = 0.5
	if _at != Vector2.INF:
		world.player.place(world.nav.nearest_walkable(_at, 6.0))
	await _frames(3)
	await _shot("none")
	for lk in 1:
		_key(KEY_TAB)
		await _frames(4)
		await _shot("ping")
		await create_timer(2.2).timeout
		await _frames(2)
		await _shot("look")
		_key(KEY_TAB)
		await _frames(3)
	quit()


func _key(k: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		Input.parse_input_event(ev)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("캡처 ", name)
