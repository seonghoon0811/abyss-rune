extends Node
## 게임 흐름의 시작점. 데이터 → 규칙 세계 → 화면·입력을 잇고, 고정 간격 시계로 돌린다.
##
## 프레임 순서: 입력 읽기 → 규칙 n칸(고정 1/hz초) → 규칙 소식 전달 → 화면 보간 그리기 → 카메라 → HUD.
## 실행 인자(-- 뒤): --seed=123 (같은 판 다시 보기)

const STAGE_LABEL := "G1 1단계 · 지도·이동"

var data: GameData
var world: World
var clock: FixedClock
var router: InputRouter
var view: WorldView
var rig: CameraRig
var hud: Hud


func _ready() -> void:
	data = GameData.load_default()
	if not data.ok():
		_show_fatal("데이터 검사 실패\n" + data.describe_problems())
		return
	for w in data.warnings:
		push_warning("데이터 경고: " + w)

	world = World.new(data, _seed_from_args())
	clock = FixedClock.new(int(data.num("sim.hz")), int(data.num("sim.max_steps_per_frame")))

	view = WorldView.new()
	add_child(view)
	view.setup(world)

	rig = CameraRig.new()
	add_child(rig)
	rig.setup(data.section("camera"))

	router = InputRouter.new()
	add_child(router)
	for p in router.setup(rig, data.input):
		push_warning("키 설정: " + p)

	hud = Hud.new()
	add_child(hud)
	hud.setup(str(data.balance["version"]), STAGE_LABEL, world)

	var probe := WebProbe.new()
	add_child(probe)
	probe.setup(self)


func _process(delta: float) -> void:
	if world == null:
		return
	var cmd := router.sample()
	var steps := clock.advance(delta)
	for i in steps:
		world.step(cmd)
		cmd.clear_presses()
	if steps > 0:
		router.consume()
	var events := world.events.drain()
	if not events.is_empty():
		view.on_events(events)
		hud.on_events(events)
	view.render(clock.alpha)
	rig.follow(view.focus_point(), delta)
	hud.tick(delta)


func _unhandled_input(event: InputEvent) -> void:
	if hud == null:
		return
	if event.is_action_pressed(&"fps"):
		hud.toggle_fps()
	elif event.is_action_pressed(&"graphics"):
		hud.show_banner(view.cycle_graphics())


func _seed_from_args() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			return arg.substr(7).to_int()
	return randi()


func _show_fatal(message: String) -> void:
	push_error(message)
	var layer := CanvasLayer.new()
	var label := Label.new()
	label.text = message
	label.position = Vector2(24, 24)
	label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	layer.add_child(label)
	add_child(layer)
