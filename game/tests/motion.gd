extends SceneTree
## 움직임 캡처 시험: 실제 게임에서 주인공을 달리게·꺾게·멈추게 하고 가까운 카메라로 프레임을 찍는다.
## 망토 흔들림(스프링 뼈)·이동 기울임·윗몸 먼저 돌기를 눈으로 확인하는 용도. 프레임 간격을 고정해야 한다(--fixed-fps 60):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --fixed-fps 60 \
##     --resolution 1280x720 -s res://tests/motion.gd -- --out=/tmp/motion
## 결과: 01_run_a.png … 09_stop_c.png (이름 순서 = 시간 순서)

const MAIN_SCENE := "res://src/app/main.tscn"
const START := Vector2(12, -20)

var _out := "user://motion"
var _main: Node
var _cmd := PlayerCmd.new()
var _cam: Camera3D


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var router: InputRouter = _main.get("router")
	router.override_cmd = _cmd
	var world: World = _main.get("world")
	world.player.place(START)
	world.player.facing = 0.0
	world.player.prev_facing = 0.0
	_cam = Camera3D.new()
	_cam.fov = 40.0
	root.add_child(_cam)
	_cam.current = true
	await _frames(20)
	await _shot("00_idle")
	# 동쪽으로 출발 → 가속 중 · 달리는 중
	await _press(START + Vector2(28, -2))
	await _frames(3)
	await _shot("01_run_start")
	await _frames(20)
	await _shot("02_run")
	# 달리는 중에 뒤쪽 북서로 크게 꺾기(약 135°)
	var p := world.player.pos
	await _press(p + Vector2(-10, -10))
	await _shot("03_turn_a")
	await _frames(4)
	await _shot("04_turn_b")
	await _frames(8)
	await _shot("05_turn_c")
	# 짧게 가서 멈춤 → 망토가 앞으로 한 번 흔들렸다 가라앉음
	p = world.player.pos
	await _press(p + Vector2(-2.5, -2.5))
	var waited := 0
	while world.player.has_target and waited < 120:
		await _frames(1)
		waited += 1
	await _shot("06_stop_a")
	await _frames(8)
	await _shot("07_stop_b")
	await _frames(20)
	await _shot("08_stop_c")
	await _frames(40)
	await _shot("09_settled")
	quit(0)


func _press(target: Vector2) -> void:
	_cmd.cursor = target
	_cmd.move_pressed = true
	await _frames(2)
	_cmd.move_pressed = false


func _frames(n: int) -> void:
	for i in n:
		await process_frame
		_follow()


## 카메라: 주인공 남동쪽 위에서(게임 시점 방향) 가깝게 따라간다.
func _follow() -> void:
	var world: World = _main.get("world")
	var pv: Vector3 = (_main.get("view") as WorldView).player_view.position
	_cam.position = pv + Vector3(3.6, 3.0, 3.6)
	_cam.look_at(pv + Vector3(0, 1.0, 0))
	if world == null:
		return


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join(name + ".png")
	img.save_png(path)
	var world: World = _main.get("world")
	print("캡처 ", path, " 위치 ", world.player.pos, " 속도 ", world.player.cur_speed)
