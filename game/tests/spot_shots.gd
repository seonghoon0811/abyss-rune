extends SceneTree
## 들판 아무 자리 찍기(g1.3.8): --at=x,y;x,y;... 자리마다 주인공을 세우고 찍는다(카메라는 게임 그대로, --near로 당김).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://tests/spot_shots.gd -- --out=/tmp/spots --at="146,-96;164,-104" [--near=1.0] [--map=field_01]

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "user://spot_shots"
var _near := 1.0
var _spots: Array[Vector2] = []
var _map := ""
var _main: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--near="):
			_near = float(arg.substr(7))
		elif arg.begins_with("--map="):
			_map = arg.substr(6)
		elif arg.begins_with("--at="):
			for s: String in arg.substr(5).split(";", false):
				var xy := s.split(",")
				_spots.append(Vector2(float(xy[0]), float(xy[1])))
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var world: World = _main.get("world")
	if _map != "" and world.map.id != _map:
		world.load_map(_map)
		var waited := 0
		while (world.map.id != _map or not bool(_main.get("playing"))) and waited < 600:
			await process_frame
			waited += 1
	var rig: CameraRig = _main.get("rig")
	rig.set("_offset", (rig.get("_offset") as Vector3) * _near)
	var k := 0
	for p in _spots:
		world.player.place(p)
		for i in 30:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := _out.path_join("s%02d_%d_%d.png" % [k, roundi(p.x), roundi(p.y)])
		root.get_texture().get_image().save_png(path)
		print("캡처 ", path)
		k += 1
	quit(0)
