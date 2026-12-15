extends SceneTree
## 화면 캡처 시험. 실제 게임 장면을 띄워 정해진 명령으로 움직이고 PNG로 저장한다.
## 화면이 필요하다(클라우드에서는 xvfb):
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 \
##     -s res://tests/shots.gd -- --out=/tmp/shots
## 저장 파일: <out>/<이름>.png, 마지막에 프레임 시간 요약을 출력한다.

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "user://shots"


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var main: Node = (load(MAIN_SCENE) as PackedScene).instantiate()
	root.add_child(main)
	await _frames(10)
	await _shot("00_start")

	# 오른쪽 위로 클릭 이동 → 도착 후 캡처.
	var router: InputRouter = main.get("router")
	var cmd := PlayerCmd.new()
	cmd.cursor = Vector2(8.0, -5.0)
	cmd.move_pressed = true
	router.override_cmd = cmd
	await _frames(2)
	cmd.move_pressed = false
	await _frames(20)
	await _shot("01_moving")
	await _frames(60)
	await _shot("02_arrived")
	quit(0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join(name + ".png")
	img.save_png(path)
	print("캡처 ", path, " ", img.get_size())
