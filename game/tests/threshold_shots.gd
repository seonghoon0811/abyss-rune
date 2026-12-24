extends SceneTree
## 레벨 문턱·지도 내 표시 캡처(g1.3.240·241).
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path game --rendering-driver opengl3 --fixed-fps 60 \
##     --resolution 1920x1080 -s res://tests/threshold_shots.gd -- --out=/tmp/thr

const MAIN_SCENE := "res://src/app/main.tscn"
var _out := "/tmp/thr"
var _main: Node
var _w: World
var _hud: Hud


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	_w = _main.get("world")
	_hud = _main.get("hud")
	await _frames(30)
	# 길을 따라 밝힌다
	var mm := _hud.minimap
	for mk in _w.map.markers:
		if not (str(mk["type"]) in ["exit", "lamp"]):
			continue
		var goal := _w.nav.resolve_target(MapDef.marker_pos(mk), _w.player.pos, 4.0)
		if goal == Vector2.INF:
			continue
		var a := _w.player.pos
		for q in _w.nav.find_path(_w.player.pos, goal):
			var n := int(a.distance_to(q) / 6.0) + 1
			for i in n + 1:
				mm.call("_reveal", a.lerp(q, float(i) / n))
			a = q
	# 작은 지도 · Tab · 전체 지도
	_place(Vector2(40, 22))
	await _frames(40)
	await _shot("1_minimap")
	_hud.show_banner("무너진 초소", 1)
	_hud.world_map.toggle()
	await _frames(25)
	await _shot("2_tab")
	_hud.world_map.close()
	_hud.world_map.toggle_full()
	await _frames(25)
	await _shot("3_full")
	_hud.world_map.close()
	# 묘소 문: 레벨 1(닫힘) · 레벨 6(경고)
	for lv: int in [1, 6]:
		_w.player.growth.level = lv
		_w.enemies.clear()
		for mk in _w.map.markers_of("exit"):
			if str(mk["id"]) == "entrance":
				_place(MapDef.marker_pos(mk) + Vector2(-1.0, 1.0))
		_w.thr.on_map()
		await _frames(70)
		await _shot("4_door_lv%d" % lv)
	# 닫힌 구역 / 위험한 구역
	_w.player.growth.level = 1
	for spot: Array in [["5_zone_closed", Vector2(200, -95)], ["6_zone_warn", Vector2(-27, 20)]]:
		_place(spot[1])
		_w.thr.on_map()
		_w.zone_id = ""
		_w.player.hp = _w.player.hp_max
		await _frames(100)
		print(spot[0], " ", _w.zone_id, " ", _w.thr.zone_state)
		await _shot(spot[0])
	# 세계 지도 장마다 + 정보 패널
	_w.player.place(_w.map.spawn)
	_w.player.growth.level = 12
	var wm := _hud.world_map
	wm.toggle_full()
	wm.tab = "world"
	wm.call("_open_world")
	await _frames(40)
	await _shot("7_world_surface")
	for it: Array in [["surface", "deep_shadow"], ["surface", "back_wall"], ["under", "vault"], ["under", "deep_oath"], ["rift", "rift_whisper"]]:
		wm.layer = str(it[0])
		wm.set("_sel", str(it[1]))
		await _frames(8)
		await _shot("8_%s_%s" % it)
	quit()


func _place(p: Vector2) -> void:
	for r: float in [2.0, 6.0, 14.0, 40.0]:
		var q := _w.nav.nearest_walkable(p, r)
		if q != Vector2.INF:
			_w.player.place(q)
			return
	push_error("자리 없음 %s" % p)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("shot ", nm)
