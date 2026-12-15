extends SceneTree
## 야영지 사람들 가까이 보기(g1.3.3): 사람마다 옆에 서서 카메라를 반쯤 당겨 찍는다(자세·손에 든 것·옷 색 점검).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://tests/npc_shots.gd -- --out=/tmp/npc [--near=0.5]

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "user://npc_shots"
var _near := 0.5
var _main: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--near="):
			_near = float(arg.substr(7))
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var rig: CameraRig = _main.get("rig")
	rig.set("_offset", (rig.get("_offset") as Vector3) * _near)
	var world: World = _main.get("world")
	var k := 0
	for pr in world.map.props:
		if str(pr["m"]) != "npc":
			continue
		var at := Vector2(float(pr["at"][0]), float(pr["at"][1]))
		world.player.place(at + Vector2(1.3, -1.3))   # 화면 오른쪽에 서서(사람은 화면 가운데 왼쪽)
		for i in 40:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := _out.path_join("n%02d_%s_%s.png" % [k, str(pr["body"]), str(pr["anim"])])
		root.get_texture().get_image().save_png(path)
		print("캡처 ", path)
		k += 1
	quit(0)
