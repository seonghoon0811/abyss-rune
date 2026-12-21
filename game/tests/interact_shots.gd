extends SceneTree
## 탐험 상호작용 찍기(g1.3.126): 항목마다 주인공을 오른쪽 아래에 세우고 커서를 올린(테두리·이름) 모습 → 하고 난 뒤 모습.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --resolution 1600x900 \
##     -s res://tests/interact_shots.gd -- --out=/tmp/ia --map=field_01 --ids=b1,f_rem1 [--near=0.55] [--after]
## --ids를 빼면 그 지도 항목 전부(숨은 것 빼고). --after = 마친 뒤 모습도 한 장 더.

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "user://interact_shots"
var _near := 0.75
var _map := ""
var _ids: PackedStringArray = []
var _after := false
var _main: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--near="):
			_near = float(arg.substr(7))
		elif arg.begins_with("--map="):
			_map = arg.substr(6)
		elif arg.begins_with("--ids="):
			_ids = arg.substr(6).split(",", false)
		elif arg == "--after":
			_after = true
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var world: World = _main.get("world")
	world.spawn_enabled = false
	if _map != "" and world.map.id != _map:
		world.load_map(_map)
		var waited := 0
		while (world.map.id != _map or not bool(_main.get("playing"))) and waited < 900:
			await process_frame
			waited += 1
	world.enemies.clear()
	_main.get("view").call("_clear_enemy_views")
	var router: InputRouter = _main.get("router")
	router.override_cmd = PlayerCmd.new()
	var view: WorldView = _main.get("view")
	var rig: CameraRig = _main.get("rig")
	rig.set("_offset", (rig.get("_offset") as Vector3) * _near)
	var k := 0
	for i in world.inter.items.size():
		var it: Dictionary = world.inter.items[i]
		if not _ids.is_empty() and not (str(it["id"]) in _ids):
			continue
		if _ids.is_empty() and str(it["hidden_by"]) != "":
			continue
		var at: Vector2 = it["pos"]
		var stand := world.nav.nearest_walkable(at + Vector2(1.9, 1.9), 3.0)
		if stand == Vector2.INF:
			stand = world.nav.nearest_walkable(at, 6.0)
		world.player.place(stand)
		world.player.face_to(at)
		view.hovered_use = i
		for f in 40:
			view.hovered_use = i
			await process_frame
		await RenderingServer.frame_post_draw
		var path := _out.path_join("%s_%02d_%s.png" % [world.map.id, k, str(it["id"])])
		root.get_texture().get_image().save_png(path)
		print("캡처 ", path)
		if _after:
			world.inter.finish_for_test(world, str(it["id"]))
			view.hovered_use = -1
			for f in 50:
				view.hovered_use = -1
				await process_frame
			await RenderingServer.frame_post_draw
			path = _out.path_join("%s_%02d_%s_after.png" % [world.map.id, k, str(it["id"])])
			root.get_texture().get_image().save_png(path)
			print("캡처 ", path)
		k += 1
	quit(0)
