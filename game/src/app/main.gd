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
var loading: LoadingScreen
var playing := false   ## 불러오기가 끝나 규칙이 돌기 시작했나(시험 도구도 이것을 기다린다)
signal ready_to_play
var auto_graphics := true   ## 시험 도구는 끈다(소프트웨어 그리기라 fps가 늘 낮아 단계가 바뀌면 비교가 안 됨)
var _auto_time := -1.0   ## 자동 그래픽 낮춤용 측정(-1 = 측정 안 함)
var _auto_frames := 0


func _ready() -> void:
	loading = LoadingScreen.new()
	add_child(loading)
	loading.set_progress(0.0, "데이터")
	_boot()


## 불러오기: 화면부터 띄우고(한 프레임) → 데이터·세계 → 모든 지도 미리 짓기 → 셰이더 미리 굽기 → 시작.
func _boot() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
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
	hud.info = view.graphics.info(get_viewport())
	get_viewport().size_changed.connect(func() -> void:
		view.fit_render_scale()
		hud.info = view.graphics.info(get_viewport()))

	var probe := WebProbe.new()
	add_child(probe)
	probe.setup(self)

	var ids: Array = data.section("world").get("maps", [world.map.id])
	await view.prepare_maps(ids, hud.minimap, func(f: float, t: String) -> void: loading.set_progress(f * 0.35, t))
	rig.follow(view.focus_point(), 1.0)
	await view.warmup(func(f: float, t: String) -> void: loading.set_progress(0.35 + f * 0.65, t))
	clock.advance(0.0)
	playing = true
	ready_to_play.emit()
	await loading.finish()
	_auto_time = 0.0 if auto_graphics and not view.graphics.chosen else -1.0


func _process(delta: float) -> void:
	if world == null or view == null or hud == null:
		return
	if not playing:
		view.render(1.0)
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
	_auto_check(delta)


## 시작 뒤 몇 초 평균 fps가 낮으면 그래픽을 한 단계 내린다(사람이 F4로 고른 적이 없을 때만).
func _auto_check(delta: float) -> void:
	if _auto_time < 0.0:
		return
	_auto_time += delta
	_auto_frames += 1
	if _auto_time < Graphics.AUTO_SAMPLE_SEC:
		return
	var avg := _auto_frames / _auto_time
	_auto_time = 0.0
	_auto_frames = 0
	if not view.graphics.should_lower(avg):
		_auto_time = -1.0
		return
	_change_graphics(true, "fps %d → " % roundi(avg))


func _unhandled_input(event: InputEvent) -> void:
	if hud == null:
		return
	if event.is_action_pressed(&"fps"):
		hud.toggle_fps()
	elif event.is_action_pressed(&"graphics") and playing:
		_auto_time = -1.0
		_change_graphics(false, "")


## 그래픽 단계를 바꾸면 그림자 방식이 달라져 셰이더 조합이 새로 생긴다 → 잠깐 가리고 다시 미리 굽는다.
## auto = 자동 낮춤(한 단계 아래로, 저장 안 함, 다시 잰다).
func _change_graphics(auto: bool, prefix: String) -> void:
	playing = false
	loading.show_now("그래픽")
	var label := view.lower_graphics() if auto else view.cycle_graphics()
	await view.warmup(func(f: float, t: String) -> void: loading.set_progress(f, t))
	playing = true
	clock.advance(0.0)
	await loading.finish()
	hud.info = view.graphics.info(get_viewport())
	hud.show_banner(prefix + label + (" · 자동 · F4 변경" if auto else ""))
	if auto:
		_auto_time = 0.0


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
