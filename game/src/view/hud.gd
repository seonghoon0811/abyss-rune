class_name Hud
extends CanvasLayer
## 화면 위 글자·막대. 규칙을 읽기만 한다. 이름·버전, 프레임 표시(Q3 1-7, F3로 끔/켬), 구역 이름, 미니맵.

var _title := Label.new()
var _fps := Label.new()
var _banner := Label.new()
var _banner_pri := 0
var _zone := Label.new()   ## 작은 지도 아래 지금 구역 이름(늘 보임, g1.3.22 — 디아블로4·POE 지도 머리말)
var _zone_flash: float = 0.0
var _script_us := 0      ## 0.5초 동안 우리 스크립트(main._process 전체)에 쓴 시간 합(µs)
var cpu_ms := 0.0        ## 마지막 0.5초 평균: 우리 스크립트 / 그리기 준비(CPU) / GPU (ms) — 시험 도구도 읽는다
var draw_ms := 0.0
var gpu_ms := 0.0
var draws := 0           ## 마지막 프레임 그리기 호출 수(웹은 호출마다 브라우저 비용이 커서 fps를 좌우한다)
var _banner_t: float = 0.0
var minimap: Minimap
var bar: ActionBar
var target: TargetFrame
var world_map: WorldMap
var menu: GameMenu
var _world: World
var _down := ColorRect.new()
var _down_label := Label.new()
var _low := TextureRect.new()
var _fps_time: float = 0.0
var _fps_frames: int = 0
var _fps_low: float = 999.0
var gpu := ""    ## 그리는 장치 짧은 이름(Graphics.short_adapter)
var _warn := Label.new()
var info := ""   ## fps 옆 설정 요약(그래픽 단계·3D 해상도). main이 그래픽을 바꿀 때 채운다


func setup(version: String, stage: String, world: World) -> void:
	_title.text = "심연의 룬  ·  %s  ·  %s" % [version, stage]
	_title.position = Vector2(16, 10)
	_title.add_theme_font_size_override("font_size", 18)
	_title.add_theme_color_override("font_color", Color(0.85, 0.78, 0.62))
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)

	_fps.anchor_left = 1.0
	_fps.anchor_right = 1.0
	_fps.offset_left = -560
	_fps.offset_right = -16
	_fps.offset_top = 10
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps.add_theme_font_size_override("font_size", 16)
	_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fps)

	# 구역 이름: 들어갈 때 화면 위쪽 가운데에 잠깐(디아블로·로아식). 싸우는 중엔 띄우지 않음(g1.3.22)
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.offset_left = -400
	_banner.offset_right = 400
	_banner.offset_top = 90
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_override("font", load("res://assets/fonts/NotoSansKR-Bold.ttf") as Font)
	_banner.add_theme_font_size_override("font_size", 30)
	_banner.add_theme_color_override("font_color", Color(0.92, 0.82, 0.6))
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_banner.add_theme_constant_override("outline_size", 6)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	add_child(_banner)

	# 지금 구역 이름: 작은 지도 바로 아래 오른쪽 맞춤. 새 구역에 들어서면 잠깐 밝아진다.
	_zone.anchor_left = 1.0
	_zone.anchor_right = 1.0
	_zone.offset_left = -Minimap.SIZE.x - 16
	_zone.offset_right = -18
	_zone.offset_top = 78 + Minimap.SIZE.y + 4
	_zone.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_zone.add_theme_font_override("font", load("res://assets/fonts/NotoSansKR-Bold.ttf") as Font)
	_zone.add_theme_font_size_override("font_size", 17)
	_zone.add_theme_color_override("font_color", Color(0.85, 0.77, 0.6))
	_zone.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_zone.add_theme_constant_override("outline_size", 4)
	_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_zone)

	# 소프트웨어 그리기 경고(그래픽 카드를 안 쓰면 fps·불러오기가 몇 배 느리다) — set_adapter가 켠다
	_warn.anchor_left = 0.5
	_warn.anchor_right = 0.5
	_warn.anchor_top = 1.0
	_warn.anchor_bottom = 1.0
	_warn.offset_left = -480
	_warn.offset_right = 480
	_warn.offset_top = -250
	_warn.offset_bottom = -190
	_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warn.add_theme_font_size_override("font_size", 17)
	_warn.add_theme_color_override("font_color", Color(1.0, 0.5, 0.42))
	_warn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_warn.add_theme_constant_override("outline_size", 5)
	_warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warn.visible = false
	add_child(_warn)

	minimap = Minimap.new()
	add_child(minimap)
	minimap.setup(world, world.data.num("world.reveal"))
	_world = world

	# 체력이 낮을 때 화면 가장자리 검붉은 그늘(맞은 순간·낮은 체력)
	var g := Gradient.new()
	g.set_color(0, Color(0.25, 0.02, 0.02, 0.0))
	g.set_color(1, Color(0.25, 0.02, 0.02, 0.85))
	g.add_point(0.55, Color(0.25, 0.02, 0.02, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	gt.width = 256
	gt.height = 256
	_low.texture = gt
	_low.stretch_mode = TextureRect.STRETCH_SCALE
	_low.set_anchors_preset(Control.PRESET_FULL_RECT)
	_low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low.modulate.a = 0.0
	add_child(_low)
	move_child(_low, 0)

	bar = ActionBar.new()
	add_child(bar)
	bar.setup(world)
	target = TargetFrame.new()
	add_child(target)
	target.setup(world)

	# 쓰러짐: 화면이 어두워지고 가운데 태그 한 줄 + 남은 초
	_down.set_anchors_preset(Control.PRESET_FULL_RECT)
	_down.color = Color(0.0, 0.0, 0.0, 0.0)
	_down.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_down)
	_down_label.set_anchors_preset(Control.PRESET_CENTER)
	_down_label.offset_left = -400
	_down_label.offset_right = 400
	_down_label.offset_top = -40
	_down_label.offset_bottom = 40
	_down_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_down_label.add_theme_font_override("font", load("res://assets/fonts/NotoSansKR-Bold.ttf") as Font)
	_down_label.add_theme_font_size_override("font_size", 34)
	_down_label.add_theme_color_override("font_color", Color(0.9, 0.82, 0.66))
	_down_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_down_label.add_theme_constant_override("outline_size", 6)
	_down_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_down.add_child(_down_label)

	world_map = WorldMap.new()
	add_child(world_map)
	world_map.setup(world, minimap)
	minimap.clicked.connect(world_map.toggle)
	menu = GameMenu.new()
	add_child(menu)
	menu.setup()


func on_events(list: Array[Dictionary]) -> void:
	for e in list:
		match e["kind"]:
			&"map_loaded":
				minimap.rebuild()
				show_banner(str(e["name"]))
				_set_zone(str(e["name"]))
			&"zone_entered":
				# 싸우는 중이면 가운데 띠는 띄우지 않는다(화면 위쪽 적 이름·피해 숫자와 겹침) — 지도 아래 이름만 바뀜.
				# g1.3.26: 이름표가 뜨는 적(정예·네임드·보스)이 화면 안에 있어도 생략(머리 위 이름과 겹침)
				if not target.engaged() and not _named_on_screen():
					show_banner(str(e["name"]))
				else:
					_fade_zone_banner()
				_set_zone(str(e["name"]))
			&"lamp_lit":
				show_banner("귀환 등불 · %s · 물약 채움" % str(e["name"]), 1)
			&"hit":
				target.on_hit(int(e["id"]))
			&"player_revived":
				show_banner("귀환 등불에서 일어남", 1)


func _set_zone(text: String) -> void:
	_zone.text = text
	_zone_flash = 1.0


## 알림 띠. 우선순위가 높은 띠(등불 켜짐 = 1)가 떠 있는 동안 낮은 띠(구역 이름 = 0)는 덮어쓰지 않는다.
## g1.3.31: 새 구역 띠를 생략할 때 지난 구역 이름이 아직 떠 있으면 지금 밝기에서 바로 사라지게
## (쉼터 이름이 보스방 안에서 남아 틀린 곳을 가리키지 않게). 등불 소식 같은 높은 순위 띠는 그대로.
func _fade_zone_banner() -> void:
	if _banner_t > 0.0 and _banner_pri == 0:
		_banner_t = minf(_banner_t, _banner.modulate.a / 2.5)


func show_banner(text: String, priority: int = 0) -> void:
	if _banner_t > 0.0 and priority < _banner_pri:
		return
	_banner.text = text
	_banner_t = 2.6
	_banner_pri = priority


## 그리는 장치 이름을 받아 fps 줄에 붙이고, 소프트웨어 그리기면 경고를 띄운다.
func set_adapter(full_name: String) -> void:
	gpu = Graphics.short_adapter(full_name)
	if Graphics.is_software(full_name):
		_warn.text = "그래픽 카드 미사용 · 소프트웨어 그리기(%s)\n크롬 설정 › 시스템 › 가능한 경우 그래픽 가속 사용 · 켬 → 크롬 다시 시작" % gpu
		_warn.visible = true


## 쓰러짐 화면 + 낮은 체력 그늘.
func _tick_vitals(delta: float) -> void:
	var pl := _world.player
	var down := pl.act == Player.Act.DOWN
	_down.color.a = move_toward(_down.color.a, 0.55 if down else 0.0, delta * 1.5)
	_down_label.visible = down
	if down:
		var left := maxf(World.REVIVE_TIME - pl.down_t, 0.0)
		_down_label.text = "쓰러짐 · 귀환 등불 %d" % ceili(left)
	var k := pl.hp / maxf(pl.hp_max, 1.0)
	var want := clampf((0.4 - k) / 0.4, 0.0, 1.0) * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006))
	if pl.hurt_flash < 0.25:
		want = maxf(want, 0.55 * (1.0 - pl.hurt_flash / 0.25))
	_low.modulate.a = move_toward(_low.modulate.a, want, delta * 4.0)


func add_script_time(us: int) -> void:
	_script_us += us


func toggle_fps() -> void:
	_fps.visible = not _fps.visible


## 0.5초마다 평균 프레임 수와 그 사이 최저를 표시. 60 아래면 노랑, 40 아래면 빨강.
func tick(delta: float) -> void:
	minimap.tick()
	bar.tick(delta)
	target.tick(delta)
	world_map.tick(delta)
	minimap.visible = not world_map.visible   # 큰 지도를 펴면 작은 지도는 접는다
	target.visible = not world_map.visible and not menu.visible
	_zone.visible = minimap.visible
	if _zone_flash > 0.0:
		_zone_flash = maxf(_zone_flash - delta * 0.5, 0.0)
	_zone.modulate = Color(1, 1, 1).lerp(Color(1.35, 1.25, 1.05), _zone_flash)
	_tick_vitals(delta)
	if _banner_t > 0.0:
		if target.engaged():
			_fade_zone_banner()   # g1.3.32: 구역 이름이 떠 있는 사이 싸움이 붙으면 이름 띠는 걷는다(대상 띠와 겹침)
		_banner_t -= delta
		_banner.modulate.a = clampf(minf(_banner_t, 2.6 - _banner_t) * 2.5, 0.0, 1.0)
	_fps_time += delta
	_fps_frames += 1
	if delta > 0.0:
		_fps_low = minf(_fps_low, 1.0 / delta)
	if _fps_time < 0.5:
		return
	var avg := float(_fps_frames) / _fps_time
	var vp := get_viewport().get_viewport_rid()
	cpu_ms = float(_script_us) / 1000.0 / float(_fps_frames)
	draw_ms = RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	gpu_ms = RenderingServer.viewport_get_measured_render_time_gpu(vp)
	_script_us = 0
	# 프레임 시간 나눔: 스크립트(규칙·화면 갱신) · 그리기 준비(CPU) · GPU. GPU가 0이면 브라우저가 GPU 시간 재기를 막은 것
	draws = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var split := "프레임 %.1fms = 스크립트 %.1f · 그리기 준비 %.1f · GPU %s · 호출 %d" % [
		1000.0 / maxf(avg, 1.0), cpu_ms, draw_ms, ("%.1f" % gpu_ms) if gpu_ms > 0.0 else "-", draws]
	_fps.text = "%d fps · 최저 %d%s\n%s\n%s" % [roundi(avg), roundi(_fps_low), ("  ·  " + info) if info != "" else "", split, gpu]
	var col := Color(0.6, 0.85, 0.6)
	if avg < 40.0:
		col = Color(0.95, 0.4, 0.35)
	elif avg < 58.0:
		col = Color(0.95, 0.8, 0.35)
	_fps.add_theme_color_override("font_color", col)
	_fps_time = 0.0
	_fps_frames = 0
	_fps_low = 999.0


## 머리 위 이름표가 뜨는 적(정예·네임드·보스)이 화면 안(20m)에 살아 있나 — 구역 이름 띠와 겹치지 않게(g1.3.26).
func _named_on_screen() -> bool:
	if _world == null:
		return false
	for en: Enemy in _world.enemies:
		if en.rank != "normal" and en.state != Enemy.State.DEAD and en.pos.distance_to(_world.player.pos) < 20.0:
			return true
	return false
