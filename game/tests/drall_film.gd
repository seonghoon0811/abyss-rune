extends SceneTree
## 드랄 싸움을 장면 차례대로 찍는다(g1.3.231, 기획서 18 · 6.3): 규칙은 그대로 돌리고, 주인공 자리와 보스의 다음 기술만 정해 준다.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 --fixed-fps 30 \
##     -s res://tests/drall_film.gd -- --out=/tmp/drall [--only=wedge,fall]
## 장면: enter 들어서다 · bar 첫 바퀴 · wedge 담에 박힘 · relay 교대 나팔 · fall 옥탑이 기울다 · plant 문짝을 세우다 · whirl 평생 지킨 쪽 · end 끝

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "/tmp/drall"
var _only: PackedStringArray = []
var _main: Node
var _cmd := PlayerCmd.new()
var w: World
var e: Enemy


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _on(n: String) -> bool:
	return _only.is_empty() or _only.has(n)


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	(_main.get("router") as InputRouter).override_cmd = _cmd
	w = _main.get("world")
	w.auto_on = false
	w.player.set_level(9, 0.0)
	w.load_map("bulwark_top")
	await _frames(40)
	e = null
	for x in w.enemies:
		if x.kind == "gatebearer":
			e = x
	w.player.iframe_t = 9999.0
	if _on("enter"):
		_stand(w.map.spawn.normalized() * 9.5)
		await _frames(24)
		await _shot("1_enter")
	e.wake()
	if _on("bar"):
		_stand(e.pos + Vector2(2.2, 2.2))
		await _move("gate_shove", 0.75, "2_bar_a")
		await _until(1.05)
		await _shot("2_bar_b")
		await _move("gate_bar", 1.0, "2_bar_c")
		await _until(1.75)
		await _shot("2_bar_d")
	if _on("wedge"):
		var c: Dictionary = w.rules.covers[2]
		var p: Vector2 = c["pos"]
		var out := p.normalized()
		e.pos = p - out * 6.0
		e.prev_pos = e.pos
		_stand(p + out * 1.7)
		await _frames(10)
		e.facing = out.angle()
		await _move("gate_rush", 1.1, "3_wedge_a")
		await _groggy()
		await _frames(2)
		await _shot("3_wedge_b")
		await _frames(16)
		await _shot("3_wedge_c")
	if _on("relay"):
		e.pos = Vector2(-1.5, -1.0)
		e.prev_pos = e.pos
		w.rules.fight_t = 36.9
		_stand(w.rules.relay + Vector2(2.6, 0.4))
		e.state = Enemy.State.CHASE
		await _frames(26)
		await _shot("4_relay_a")
		_stand(w.rules.relay)
		await _groggy()
		await _frames(10)
		await _shot("4_relay_b")
		await _frames(40)
	if _on("fall"):
		e.pos = Vector2.ZERO
		e.prev_pos = e.pos
		_stand(Vector2(4.6, -1.5))
		e.state = Enemy.State.CHASE
		e.hp = e.hp_max * 0.69
		while e.phase < 2:
			await process_frame
		await _until(1.3)
		await _shot("5_fall_a")
		while not w.rules.fallen:
			await process_frame
		await _frames(14)
		await _shot("5_fall_b")
		await _frames(12)
		await _shot("5_fall_c")
		await _frames(50)
		await _shot("5_fall_d")
	if _on("plant"):
		e.state = Enemy.State.CHASE
		e.phase = maxi(e.phase, 2)
		e.pos = Vector2(-1.0, 0.5)
		e.prev_pos = e.pos
		_stand(Vector2(3.0, 0.5))
		e.hp = e.hp_max * 0.39
		while e.phase < 3:
			await process_frame
		await _until(1.1)
		await _shot("6_plant_a")
		await _until(1.6)
		await _shot("6_plant_b")
		await _until(3.2)
		await _shot("6_plant_c")
	if _on("whirl"):
		if w.rules.leaf == Vector2.INF:
			e.phase = 3
			e.guard = {}
			w.rules._plant(e, {"center": Vector2(1.5, 0.5), "dir": Vector2.RIGHT})
		var to := (w.rules.leaf - e.pos).normalized()
		_stand(w.rules.leaf + to * 1.5)
		e.phase = 3
		await _move("bar_whirl", 1.5, "7_whirl_a")
		await _until(2.05)
		await _shot("7_whirl_b")
	if _on("end"):
		_stand(e.pos + Vector2(1.6, 1.6))
		e.state = Enemy.State.CHASE
		e.hp = 1.0
		w.hit_enemy(e, 50.0, 0.0, Vector2(-1, -1).normalized(), "combo", &"")
		await _frames(26)
		await _shot("8_end")
	quit()


func _stand(p: Vector2) -> void:
	w.player.place(p)
	w.player.face_to(e.pos if e != null else Vector2.ZERO)
	w.player.prev_facing = w.player.facing


func _move(id: String, at: float, name: String) -> void:
	e.state = Enemy.State.CHASE
	e._start_move(e._move_def(id), w)
	await _until(at)
	await _shot(name)


func _until(t: float) -> void:
	var guard := 0
	while e.state == Enemy.State.MOVE and e.state_t < t and guard < 400:
		guard += 1
		await process_frame


func _groggy() -> void:
	for i in 400:
		if e.state == Enemy.State.GROGGY:
			return
		await process_frame


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out.path_join(name + ".jpg"), 0.9)
	print("캡처 ", name, " ", e.state, " ", e.pos)
