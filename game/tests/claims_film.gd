extends SceneTree
## 「됐다」고 보고한 것을 켜진 게임에서 진짜 마우스로 눌러 보고 찍는다(g1.3.495):
## 빈 땅 왼쪽 누름 = 제자리 · 문 = 밟기만 해선 안 넘어가고 눌러야 넘어감(불러오는 화면) · 도착 둘레 빈 땅 · 보스 첫 처치 유물 · 세계 지도
##   xvfb-run … godot --path game --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 -s res://tests/claims_film.gd -- --out=/tmp/claims
const Mouse := preload("res://tests/human_mouse.gd")
var _out := "/tmp/claims"
var _main: Node
var _m: Mouse


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _w() -> World:
	return _main.get("world")


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out.path_join(name + ".jpg"), 0.9)


func _frames(n: int) -> void:
	for i in n:
		_m._feed(_m.hand.raw(_w(), _still(), 1.0 / 30.0), 1.0 / 30.0)
		await process_frame


func _still() -> PlayerCmd:
	var c := PlayerCmd.new()
	c.cursor = _w().player.pos + Vector2(2, 0)
	return c


## 진짜 단추로 at을 sec초 누른다.
func _press(b: String, at: Vector2, sec: float) -> void:
	for i in 60:   # 손이 닿을 때까지
		if i == 0:
			_m.hand.point(at)
		var c := PlayerCmd.new()
		c.cursor = at
		if _m.hand.there():
			c.attack_held = b == "attack"
			c.move_held = b == "move"
			sec -= 1.0 / 30.0
		_m._feed(_m.hand.raw(_w(), c, 1.0 / 30.0), 1.0 / 30.0)
		await process_frame
		if sec <= 0.0:
			break


func _go(id: String) -> void:
	_w()._pending_map = id
	await _arrive(id)


func _arrive(id: String) -> void:
	for i in 3000:
		await process_frame
		if _w().map.id == id and bool(_main.get("playing")):
			return
	print("안 넘어감 ", id)


func _run() -> void:
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	_w().player.set_level(30, 0.0)
	_m = Mouse.new(_main, 3)
	var pl := _w().player
	await _frames(20)
	# 1) 빈 땅 왼쪽 누르고 있기
	var from := pl.pos
	await _press("attack", from + Vector2(4, 3), 1.2)
	print("빈 땅 왼쪽 1.2초: 옮겨 간 거리 %.2fm, 하는 일 %s" % [from.distance_to(pl.pos), pl.act])
	await _shot("1_empty_left")
	await _frames(20)
	# 2) 세계 지도
	var hud: Hud = _main.get("hud")
	hud.world_map.toggle_full()
	await _frames(4)
	await _shot("2_area_map")
	hud.world_map.tab = "world"
	hud.world_map.call("_open_world") if hud.world_map.has_method("_open_world") else null
	hud.world_map.queue_redraw()
	await _frames(4)
	await _shot("2_world_map")
	hud.world_map.close()
	# 3) 문: 묘소 입구
	await _go("ash_05")
	pl = _w().player
	var gate := Vector2.ZERO
	for sp: Dictionary in _w().exit_spots():
		if str(sp["name"]).contains("묘소"):
			gate = sp["at"]
	pl.place(_w().nav.nearest_walkable(gate + Vector2(5, 5), 4.0))
	await _frames(30)
	var close := _w().enemies.filter(func(e: Enemy) -> bool: return e.alive and e.pos.distance_to(gate) < 14.0).size()
	print("묘소 입구 14m 안 적 ", close)
	await _shot("3_gate_before")
	pl.place(_w().nav.nearest_walkable(gate, 3.0))   # 문 위에 서 있기만
	await _frames(60)
	print("문 위에 2초 서 있음: 지도 ", _w().map.id)
	await _shot("3_gate_stand")
	pl.place(_w().nav.nearest_walkable(gate + Vector2(4, 4), 4.0))
	await _frames(10)
	await _press("move", gate, 0.15)
	var load_shown := 0
	for i in 2000:
		await process_frame
		if (_main.get("loading") as LoadingScreen).visible:
			load_shown += 1
			if load_shown == 6:
				await _shot("3_loading")
		if _w().map.id == "dungeon_01" and bool(_main.get("playing")):
			break
	print("문을 누름: 지도 ", _w().map.id, " 불러오는 화면 장 수 ", load_shown)
	await _frames(40)
	pl = _w().player
	print("도착 둘레 12m 적 ", _w().enemies.filter(func(e: Enemy) -> bool: return e.alive and e.pos.distance_to(pl.pos) < 12.0).size())
	await _shot("3_arrived")
	# 4) 보스 첫 처치 유물
	await _go("dungeon_01_f2")
	pl = _w().player
	var boss: Enemy = null
	for e in _w().enemies:
		if e.rank == "boss":
			boss = e
	if boss == null:
		print("보스 없음")
		quit()
		return
	pl.place(_w().nav.nearest_walkable(boss.pos + Vector2(3, 3), 5.0))
	boss.hp = 1.0
	for i in 8:
		if not boss.alive:
			break
		await _press("attack", boss.pos, 0.5)
	await _frames(75)
	print("보스 쓰러짐 ", not boss.alive, " 떨어진 것 ", _w().loot.items.map(func(d: Dictionary) -> String: return str((d.get("item", d) as Dictionary).get("name", d.get("kind", "?")))) if "items" in _w().loot else "?")
	await _shot("4_boss_drop")
	quit()
