extends SceneTree
## 들판 소품 가까이 보기(g1.3.6): 고른 모델의 소품마다 옆에 서서 카메라를 당겨 찍는다(모양·질감·크기·길과 어울림 점검).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://tests/prop_shots.gd -- --out=/tmp/props --models=cart_wreck,cairn [--near=0.6] [--max=12]
## --models를 빼면 사람(npc)을 뺀 모든 소품. 주인공은 소품 오른쪽 아래(화면 오른쪽)에 선다.

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "user://prop_shots"
var _near := 0.6
var _max := 20
var _models: PackedStringArray = []
var _main: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--near="):
			_near = float(arg.substr(7))
		elif arg.begins_with("--max="):
			_max = int(arg.substr(6))
		elif arg.begins_with("--models="):
			_models = arg.substr(9).split(",", false)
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
		var m := str(pr["m"])
		if m == "npc" or (not _models.is_empty() and not (m in _models)):
			continue
		var at := Vector2(float(pr["at"][0]), float(pr["at"][1]))
		var r := float(pr.get("r", 0.8))
		world.player.place(at + Vector2(1.0, -1.0) * (r + 1.2))
		for i in 30:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := _out.path_join("p%02d_%s.png" % [k, m])
		root.get_texture().get_image().save_png(path)
		print("캡처 ", path)
		k += 1
		if k >= _max:
			break
	quit(0)
