extends Node
## 게임 흐름의 시작점. 데이터 → 규칙 세계 → 화면·입력을 잇고, 고정 간격 시계로 돌린다.
##
## 프레임 순서: 입력 읽기 → 규칙 n칸(고정 1/hz초) → 규칙 소식 전달 → 화면 보간 그리기 → 카메라 → HUD.
## 실행 인자(-- 뒤): --seed=123 (같은 판 다시 보기)

const STAGE_LABEL := "G1 2단계 · 전투·크리처"   ## 단계 이름(g1.3.45부터 화면 위 줄에는 판 번호만)

var data: GameData
var world: World
var clock: FixedClock
var router: InputRouter
var view: WorldView
var rig: CameraRig
var hud: Hud
var loading: LoadingScreen
var sound: SoundDirector
var playing := false   ## 불러오기가 끝나 규칙이 돌기 시작했나(시험 도구도 이것을 기다린다)
var paused := false    ## Esc 메뉴가 열려 규칙이 멈춤
signal ready_to_play
var auto_graphics := true   ## 시험 도구는 끈다(소프트웨어 그리기라 fps가 늘 낮아 단계가 바뀌면 비교가 안 됨)
var _auto_time := -1.0   ## 자동 그래픽 낮춤용 측정(-1 = 측정 안 함)
var _auto_frames := 0
var _boot_ms := 0   ## 불러오기 단계별 시간(콘솔 [boot] 줄 — 웹은 브라우저 개발자 도구 콘솔에 찍힌다)


func _ready() -> void:
	loading = LoadingScreen.new()
	add_child(loading)
	# 프레임 시간 나눠 보기(HUD 오른쪽 위): 그리기 준비(CPU)·GPU 시간을 엔진이 재게 한다
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	loading.set_progress(0.0, "데이터")
	_boot()


## 불러오기: 화면부터 띄우고(한 프레임) → 데이터·세계 → 모든 지도 미리 짓기 → 셰이더 미리 굽기 → 시작.
func _boot() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_mark("엔진 시작~첫 화면")
	data = GameData.load_default()
	if not data.ok():
		_show_fatal("데이터 검사 실패\n" + data.describe_problems())
		return
	for w in data.warnings:
		push_warning("데이터 경고: " + w)

	world = World.new(data, _seed_from_args())
	var arg_class := _class_from_args()
	if arg_class != "":
		world.set_class(arg_class)   # 시험 도구·바로 시작: --class=hunter|mage|berserker
		world.events.drain()
	clock = FixedClock.new(int(data.num("sim.hz")), int(data.num("sim.max_steps_per_frame")))

	view = WorldView.new()
	add_child(view)
	view.setup(world)

	rig = CameraRig.new()
	add_child(rig)
	rig.setup(data.section("camera"))
	view.camera = rig.camera

	router = InputRouter.new()
	add_child(router)
	for p in router.setup(rig, data.input):
		push_warning("키 설정: " + p)

	hud = Hud.new()
	add_child(hud)
	hud.setup(str(data.balance["version"]), STAGE_LABEL, world)
	hud.menu.chosen.connect(_on_menu)
	hud.class_select.chosen.connect(_on_class_chosen)
	hud.class_select.closed.connect(func() -> void:
		hud.class_select.close()
		_set_paused(false))
	hud.menu_requested.connect(func() -> void:
		if not paused:
			_set_paused(true))
	hud.info = view.graphics.info(get_viewport())
	var adapter := Graphics.adapter()
	hud.set_adapter(adapter)
	print("[boot] 그리는 장치: ", adapter)
	get_viewport().size_changed.connect(func() -> void:
		view.fit_render_scale()
		hud.info = view.graphics.info(get_viewport()))

	sound = SoundDirector.new()
	add_child(sound)
	sound.setup(world, view, hud)

	var probe := WebProbe.new()
	add_child(probe)
	probe.setup(self)

	_mark("데이터·세계·화면 준비")
	var ids: Array = data.section("world").get("maps", [world.map.id])
	await view.prepare_maps(ids, hud.minimap, func(f: float, t: String) -> void: loading.set_progress(f * 0.35, t))
	_mark("지도 짓기")
	sound.refresh_place()
	sound.rebuild_emitters()
	rig.follow(view.focus_point(), 1.0)
	await view.warmup(func(f: float, t: String) -> void: loading.set_progress(0.35 + f * 0.65, t))
	_mark("셰이더 미리 그리기 %d" % view.warm_count)
	clock.advance(0.0)
	playing = true
	ready_to_play.emit()
	await loading.finish()
	_auto_time = 0.0 if auto_graphics and not view.graphics.chosen else -1.0
	if auto_graphics and arg_class == "":
		_open_class_select(false)   # 사람이 켤 때: 처음에 직업 고르기(시험 도구는 auto_graphics를 꺼서 건너뜀)


## 직업 고르기 열기(멈춤). closable = Esc로 닫을 수 있나(메뉴의 「직업 바꾸기」).
func _open_class_select(closable: bool) -> void:
	paused = true
	hud.menu.close()
	hud.class_select.open(world.player.class_id, closable)


func _on_class_chosen(cid: String) -> void:
	hud.class_select.close()
	if cid != world.player.class_id:
		world.set_class(cid)
		view.rebuild_player()
	paused = false
	clock.advance(0.0)


## 지금 직업의 조작표(Esc 메뉴 「조작」).
func _key_rows() -> Array:
	var pl := world.player
	var rows: Array = []
	var co: Dictionary = data.section("combo")
	var hits: Array = co["hits"]
	var first := str((hits[0] as Dictionary).get("name", "베기"))
	rows.append(["LMB", "%s · 적 누르면 다가가 공격 · 누르고 있으면 %d타" % [first, hits.size()]])
	rows.append(["RMB", "이동 · 누르고 있으면 따라 걷기"])
	for pair: Array in [["Q", &"skill_q"], ["W", &"skill_w"], ["E", &"skill_e"], ["R", &"skill_r"], ["F", &"ult"]]:
		var def: Dictionary = pl.skills.get(pair[1], {})
		var t := str(def.get("name", "-"))
		if float(def.get("cost", 0.0)) > 0.0:
			t += " · 룬빛 %d" % int(def["cost"])
		t += " · 대기 %s초" % str(snappedf(float(def.get("cd", 0.0)), 0.1))
		rows.append([pair[0], t])
	var da: Dictionary = data.section("dash")
	var dname := "점멸" if pl.dash_blink else ("구르기" if pl.class_id == "hunter" else "대시")
	rows.append(["Space", "%s · 무적 %s초 · 대기 %s초" % [dname, str(da["iframe"]), str(da["cd"])]])
	rows.append(["1", "물약"])
	rows.append(["Shift", "제자리 공격"])
	rows.append(["Tab · M", "큰 지도"])
	rows.append(["F3 · F4", "프레임 표시 · 그래픽 단계"])
	return rows


func _class_from_args() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--class="):
			return arg.substr(8)
	return ""


## 불러오기 단계 시간을 콘솔에 남긴다(엔진 시작부터 잰 시각 + 이 단계 걸린 시간).
func _mark(label: String) -> void:
	var now := Time.get_ticks_msec()
	print("[boot] %6d ms (+%5d) %s" % [now, now - _boot_ms, label])
	_boot_ms = now


func _process(delta: float) -> void:
	if world == null or view == null or hud == null:
		return
	if sound != null:
		sound.tick(delta, paused or not playing)
	if not playing:
		view.render(1.0)
		return
	if paused:
		view.render(clock.alpha)
		hud.tick(delta)
		return
	var t0 := Time.get_ticks_usec()
	var cmd := router.sample()
	if router.override_cmd == null:
		view.hovered_id = view.pick_enemy(get_viewport().get_mouse_position())   # 큰 지도는 겹쳐 보기라 펴 둔 채로도 싸운다
		cmd.target_id = view.hovered_id
		hud.target.hover_id = view.hovered_id
		_flash_presses(cmd)
	var steps := clock.advance(delta)
	for i in steps:
		world.step(cmd)
		cmd.clear_presses()
	if steps > 0:
		router.consume()
	var events := world.events.drain()
	if not events.is_empty():
		var unbuilt := _unbuilt_map(events)
		if unbuilt != "":
			_enter_new_map(unbuilt, events)   # 처음 가는 지도: 불러오는 화면 뒤에서 짓고 이어서 진행
			return
		view.on_events(events)
		hud.on_events(events)
		sound.on_events(events)
	view.render(clock.alpha)
	rig.shake(view.take_shake())
	rig.follow(view.focus_point(), delta)
	hud.tick(delta)
	_auto_check(delta)
	hud.add_script_time(Time.get_ticks_usec() - t0)


## 소식 중 아직 3D 그림이 없는 지도로 바뀐 것이 있으면 그 id.
func _unbuilt_map(events: Array[Dictionary]) -> String:
	for e in events:
		if e["kind"] == &"map_loaded" and not view.has_map(str(e["id"])):
			return str(e["id"])
	return ""


## 처음 들어가는 지도(던전 등): 불러오는 화면을 띄운 뒤 짓고 → 새 셰이더 조합만 미리 그리고 → 이어서 진행.
## 규칙 세계는 그동안 멈춰 있다(playing = false).
func _enter_new_map(id: String, events: Array[Dictionary]) -> void:
	playing = false
	loading.show_now(world.map.name)
	_mark("지도 바뀜 → %s" % id)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw   # 불러오는 화면이 실제로 그려진 다음 짓는다
	view.build_map(id)
	view.on_events(events)
	hud.on_events(events)
	sound.on_events(events)
	sound.rebuild_emitters()
	_mark("지도 짓기 %s" % id)
	rig.follow(view.focus_point(), 1.0)
	await view.warmup(func(f: float, t: String) -> void: loading.set_progress(f, t))
	_mark("셰이더 미리 그리기 %d" % view.warm_count)
	clock.advance(0.0)
	playing = true
	await loading.finish()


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


## 행동 칸 누름 번쩍(눌렀다는 손맛).
func _flash_presses(cmd: PlayerCmd) -> void:
	if cmd.attack_pressed:
		hud.bar.pressed("slash")
	if cmd.move_pressed:
		hud.bar.pressed("move")
	if cmd.pressed(&"dash"):
		hud.bar.pressed("dash")
	if cmd.pressed(&"flask"):
		hud.bar.pressed("flask")
	for k: StringName in Player.SKILL_KEYS:
		if cmd.pressed(k):
			hud.bar.pressed(str(k))


func _input(event: InputEvent) -> void:
	# 메뉴·큰 지도 키는 화면 위 조각(미니맵·메뉴)이 먼저 먹기 전에 받는다
	if hud == null or not playing or event.is_echo():
		return
	# 큰 지도가 펴져 있으면 마우스(끌기·휠)는 지도가 먼저 받는다(g1.3.103)
	if not paused and hud.world_map.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if hud.class_select.visible:   # 직업 고르기: Esc는 바꾸기로 열었을 때만 닫음(숫자 키·누르기는 ClassSelect)
		if event.is_action_pressed(&"pause"):
			if hud.class_select.can_close:
				hud.class_select.close()
				_set_paused(false)
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"pause"):
		if hud.window.visible and not paused:
			hud.window.close()
		elif hud.world_map.visible and not paused:
			hud.world_map.close()
		else:
			_set_paused(not paused)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"map") and not paused:
		hud.world_map.toggle()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"big_map") and not paused:
		hud.world_map.toggle_full()
		get_viewport().set_input_as_handled()
	elif not paused:
		for pair: Array in [[&"char_panel", "char"], [&"bag", "bag"], [&"skill_panel", "skills"]]:
			if event.is_action_pressed(pair[0] as StringName):
				hud.window.open(str(pair[1]))
				get_viewport().set_input_as_handled()


func _set_paused(on: bool) -> void:
	paused = on
	if on:
		hud.menu.graphics_label = view.graphics.label()
		hud.menu.class_label = str(data.class_info().get("name", ""))
		hud.menu.key_rows = _key_rows()
		hud.menu.sound_label = sound.level_name()
		hud.menu.music_label = "켬" if sound.music_on else "끔"
		hud.menu.open()
	else:
		hud.menu.close()
		clock.advance(0.0)


func _on_menu(action: String) -> void:
	match action:
		"resume":
			_set_paused(false)
		"graphics":
			_set_paused(false)
			_auto_time = -1.0
			_change_graphics(false, "")
		"fps":
			hud.toggle_fps()
		"sound":
			sound.cycle_level()
			hud.menu.sound_label = sound.level_name()
			hud.menu.queue_redraw()
		"music":
			sound.toggle_music()
			hud.menu.music_label = "켬" if sound.music_on else "끔"
			hud.menu.queue_redraw()
		"class":
			if world.map.id == data.str_of("world.start_map"):
				_open_class_select(true)
			else:
				_set_paused(false)
				hud.show_banner("직업은 잿불 야영지에서 바꿀 수 있다", 1)
		"restart":
			get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if hud == null:
		return
	if playing and not paused and event.is_action_pressed(&"zoom_in"):
		rig.zoom_by(-1)
	elif playing and not paused and event.is_action_pressed(&"zoom_out"):
		rig.zoom_by(1)
	elif event.is_action_pressed(&"fps"):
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
