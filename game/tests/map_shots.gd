extends SceneTree
## 지도·이동 편의 캡처(g1.3.100~105): 작은 지도 이름 · Tab 겹친 지도(끌기·휠) · M 전체 지도 · 세계 지도 네 장 · 귀환 모으기·돌아가는 문.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --fixed-fps 60 \
##     --resolution 1600x900 -s res://tests/map_shots.gd -- --out=/tmp/maps
## 입력은 실제 이벤트(Input.parse_input_event)로 넣어 main → 지도까지 이어졌는지 본다.

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "/tmp/maps"
var _only := ""   ## recall = 귀환·룬 귀환문만 · world = 세계 지도만 (빈칸 = 전부)
var _main: Node
var _world: World
var _hud: Hud


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	World.spawn_default = false
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	_world = _main.get("world")
	_hud = _main.get("hud")
	_world.spawn_enabled = false
	_world.enemies.clear()
	await _frames(60)
	if _only == "recall":
		await _recall_only()
		quit()
		return
	if _only == "world":
		await _world_only()
		quit()
		return
	await _shot("m1_camp_minimap")
	# 탐험한 것처럼: 시작점에서 입구·등불 몇 곳까지 실제 길을 따라 밝힌다
	var mm := _hud.minimap
	var from := _world.player.pos
	for mk in _world.map.markers:
		if not (str(mk["type"]) in ["exit", "lamp"]):
			continue
		var goal := _world.nav.resolve_target(MapDef.marker_pos(mk), from, 4.0)
		if goal == Vector2.INF:
			continue
		var path := _world.nav.find_path(from, goal)
		var a := from
		for q in path:
			var n := int(a.distance_to(q) / 6.0) + 1
			for i in n + 1:
				mm.call("_reveal", a.lerp(q, float(i) / float(n)))
			a = q
	# 들판 동쪽 성벽 근처로 옮겨 Tab
	var spot := _world.nav.nearest_walkable(Vector2(70, -40), 6.0)
	_world.player.place(spot)
	await _frames(20)
	_key(KEY_TAB)
	await _frames(10)
	await _shot("m2_tab_overlay")
	# 좌클릭 끌기: 아래 → 위로 300px 끌기(지도가 위로 올라감 = 아래쪽 탐험한 곳이 보임)
	_mouse_button(MOUSE_BUTTON_LEFT, true, Vector2(800, 650))
	for i in 15:
		_motion(Vector2(800, 650 - i * 20), Vector2(0, -20))
		await _frames(1)
	_mouse_button(MOUSE_BUTTON_LEFT, false, Vector2(800, 350))
	await _frames(6)
	await _shot("m3_tab_dragged")
	for i in 4:
		_wheel(MOUSE_BUTTON_WHEEL_DOWN, Vector2(800, 450))
		await _frames(2)
	await _frames(6)
	await _shot("m4_tab_zoom_out")
	print("Tab 배율 ", _hud.world_map.zoom, " 옮김 ", _hud.world_map.pan)
	_key(KEY_TAB)
	await _frames(4)
	# M 전체 지도
	_key(KEY_M)
	await _frames(10)
	await _shot("m5_full_area")
	# 세계 지도 탭
	_click(Vector2(800 - 250 + 260 + 120, 45))
	await _frames(6)
	await _shot("m6_world_surface")
	for ly: Array in [["under", 1], ["rift", 2], ["abyss", 3]]:
		var lx := 800.0 - 4.0 * 85.0 + float(ly[1]) * 170.0 + 80.0
		_click(Vector2(lx, 103))
		await _frames(6)
		await _shot("m7_world_" + str(ly[0]))
	_key(KEY_M)
	await _frames(4)
	# 귀환: 동쪽에서 T
	_key(KEY_T)
	await _frames(int(60 * 1.6))
	await _shot("m8_recall_casting")
	await _frames(int(60 * 2.0))
	await _frames(30)
	await _shot("m9_camp_portal")
	print("귀환 뒤 지도 ", _world.map.id, " 야영지 ", _world.in_camp(), " 문 ", _world.portal)
	_key(KEY_TAB)
	await _frames(8)
	await _shot("m10_camp_tab")
	_key(KEY_TAB)
	# 가라앉은 마을 수레 옆(막힘을 모델대로 고친 곳)
	_world.player.place(_world.nav.nearest_walkable(Vector2(-12.5, 30.5), 3.0))
	await _frames(30)
	await _shot("m11_village_cart")
	quit()


## 귀환 모으기(1초·2.4초)·도착·룬 귀환문(멀리·가까이).
func _recall_only() -> void:
	_world.player.place(_world.nav.nearest_walkable(Vector2(70, -40), 6.0))
	await _frames(20)
	_key(KEY_T)
	await _frames(60)
	await _shot("r1_recall_1s")
	await _frames(int(60 * 1.4))
	await _shot("r2_recall_2s4")
	await _frames(int(60 * 0.75))
	await _shot("r3_arrive")
	await _frames(int(60 * 1.5))
	await _shot("r4_gate")
	for i in 6:
		_wheel(MOUSE_BUTTON_WHEEL_UP, Vector2(800, 450))
		await _frames(2)
	var at: Vector2 = _world.portal.get("at", _world.player.pos)
	_world.player.place(_world.nav.nearest_walkable(at + Vector2(-1.8, 1.8), 3.0))
	await _frames(40)
	await _shot("r5_gate_close")


## 세계 지도 장마다(가 본 곳을 늘려서).
func _world_only() -> void:
	for id: String in ["dungeon_01", "dungeon_02"]:
		_world.visited[id] = true
	_key(KEY_M)
	await _frames(6)
	_click(Vector2(1000, 47))   # [세계 지도] 탭
	await _frames(8)
	await _shot("w1_world_surface")
	var hud_wm: Control = _hud.world_map
	# 마우스 올리기(무너진 나라의 터) → 이름 풍선
	var p4: Vector2 = hud_wm.call("_w2s", Vector2(820, 300))
	_motion(p4, Vector2(2, 0))
	await _frames(6)
	await _shot("w2_hover")
	# 잿빛 들판 누르기 → 그 지역으로 다가감
	var p1: Vector2 = hud_wm.call("_w2s", Vector2(470, 300))
	_motion(p1, Vector2(2, 0))
	_click(p1)
	await _frames(50)
	await _shot("w3_zoom_region")
	_click(p1 + Vector2(0, 0))
	await _frames(4)
	for ly: String in ["under", "rift", "abyss"]:
		hud_wm.set("layer", ly)
		await _frames(6)
		await _shot("w_world_" + ly)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)


func _mouse_button(b: MouseButton, pressed: bool, at: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.pressed = pressed
	ev.position = at
	ev.global_position = at
	Input.parse_input_event(ev)


func _click(at: Vector2) -> void:
	_mouse_button(MOUSE_BUTTON_LEFT, true, at)
	_mouse_button(MOUSE_BUTTON_LEFT, false, at)


func _motion(at: Vector2, rel: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	ev.relative = rel
	Input.parse_input_event(ev)


func _wheel(button: MouseButton, at: Vector2) -> void:
	for pressed: bool in [true, false]:
		_mouse_button(button, pressed, at)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join(name + ".png")
	img.save_png(path)
	print("캡처 ", path)
