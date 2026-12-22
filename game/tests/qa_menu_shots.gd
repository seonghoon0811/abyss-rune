extends SceneTree
## QA 12-21 메뉴·설정 판(g1.3.171~175) 캡처: 일시 정지 메뉴(이어 하기 강조·직업 변경) · 설정 › 화면(그래픽 단계·화면·창 크기·프레임 표시) ·
## 처음부터 확인 창 · 직업 변경 뒤로 · 그래픽 단계 바꾸는 중 가림 화면 · 겹친 지도 펴 둔 채 Esc → 일시 정지 · F3 값이 메뉴에서 같이 바뀌는지.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --fixed-fps 60 \
##     --resolution 1600x900 -s res://tests/qa_menu_shots.gd -- --out=/tmp/qa
## 작은 창: --resolution 800x600 ... -- --small (UI 배율 밑한 확인, 그래픽 바꾸기·지도 장면은 건너뜀)

var _out := "/tmp/qa"
var _small := false
var _main: Node
var _hud: Hud


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg == "--small":
			_small = true
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _esc() -> void:
	var ev := InputEventAction.new()
	ev.action = &"pause"
	ev.pressed = true
	_main._input(ev)


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	print("불러오기 %d ms" % (Time.get_ticks_msec() - t0))
	_hud = _main.get("hud")
	Display.fit_ui(root)
	await _frames(30)
	var pre := "small_" if _small else ""
	print("창 ", root.size, " UI 배율 ", root.content_scale_factor)
	var m := _hud.menu

	# 1 일시 정지(Esc) — 이어 하기에 커서
	_esc()
	m.set("_hover", 0)
	m.queue_redraw()
	await _frames(3)
	await _shot(pre + "q1_pause")
	print("멈춤? ", _main.get("paused"))
	# 2 처음부터 확인 창 — Esc는 확인 창만 닫는다
	m.set("_confirm", "restart")
	m.set("_confirm_hover", 1)
	m.queue_redraw()
	await _frames(2)
	await _shot(pre + "q2_restart_confirm")
	_esc()
	await _frames(2)
	print("확인 창 Esc 뒤: 확인=", m.get("_confirm"), " 멈춤=", _main.get("paused"), " 메뉴=", m.visible)
	# 3 설정 › 화면 — F3 누른 뒤 값이 바뀌는지
	m.set("_page", "settings")
	m.set("_tab", "screen")
	var before := int(m.fps_mode)
	var f3 := InputEventAction.new()
	f3.action = &"fps"
	f3.pressed = true
	_main._unhandled_input(f3)
	await _frames(2)
	print("F3: 메뉴 값 ", before, " → ", m.fps_mode, " · HUD ", _hud.fps_mode())
	_main._unhandled_input(f3)
	_main._unhandled_input(f3)
	m.set("_row_hover", 1)
	m.queue_redraw()
	await _frames(3)
	await _shot(pre + "q3_settings_screen")
	if _small:
		quit()
		return
	# 4 그래픽 단계 ▶ — 가리는 화면이 먼저 뜨고 진행 글
	var lv0 := int((_main.get("view") as WorldView).graphics.level)
	m.call("_change", "graphics", 1)
	await _frames(2)
	await _shot("q4_graphics_changing")
	while bool(_main.get("_changing_gfx")):
		await process_frame
	await _frames(10)
	print("그래픽 %d → %d · 멈춤=%s · 메뉴=%s · 값=%s" % [lv0, (_main.get("view") as WorldView).graphics.level, _main.get("paused"), m.visible, m.graphics_label])
	await _shot("q5_after_graphics")
	m.call("_change", "graphics", -1)   # 되돌리기(◀)
	while bool(_main.get("_changing_gfx")):
		await process_frame
	print("◀ 뒤 단계 ", (_main.get("view") as WorldView).graphics.level)
	m.set("_page", "")
	_esc()   # 이어 하기
	await _frames(3)
	print("Esc(이어 하기) 뒤 멈춤=", _main.get("paused"))
	# 6 직업 변경(야영지) — 뒤로 단추
	_esc()
	m.chosen.emit("class")
	await _frames(3)
	_hud.class_select.set("_hover_back", true)
	await _frames(3)
	await _shot("q6_class_back")
	_esc()   # 뒤로 → 일시 정지 메뉴
	await _frames(3)
	print("직업 변경 Esc 뒤: 직업 창=", _hud.class_select.visible, " 메뉴=", m.visible, " 멈춤=", _main.get("paused"))
	_esc()
	await _frames(3)
	# 7 겹친 지도(Tab) 펴 둔 채 Esc → 일시 정지
	_hud.world_map.toggle()
	await _frames(6)
	_esc()
	await _frames(3)
	print("겹친 지도 + Esc: 멈춤=", _main.get("paused"), " 지도=", _hud.world_map.visible)
	await _shot("q7_overlay_map_pause")
	_esc()
	await _frames(3)
	_hud.world_map.close()
	# 8 전체 지도(M) 펴 둔 채 Esc → 지도만 닫힘
	_hud.world_map.toggle_full()
	await _frames(4)
	_esc()
	await _frames(3)
	print("전체 지도 + Esc: 멈춤=", _main.get("paused"), " 지도=", _hud.world_map.visible)
	print("끝 %d ms" % (Time.get_ticks_msec() - t0))
	quit()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join(name + ".png")
	img.save_png(path)
	print("캡처 ", path)
