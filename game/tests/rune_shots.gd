extends SceneTree
## 켜진 룬·빛 끊기·타오름과 큰 무리 게임 안 캡처(g1.3.216~218). 들판 무너진 성벽에서 봇이 평타로 싸우는 동안 순간마다 찍는다.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver vulkan --resolution 1600x900 \
##     -s res://tests/rune_shots.gd -- --out=/tmp/runes [--only=turns,break,horde]

const MAIN_SCENE := "res://src/app/main.tscn"
var _out := "/tmp/runes"
var _only := ""
var _main: Node
var _cmd := PlayerCmd.new()
var _world: World
var _saw: Dictionary = {}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	(_main.get("router") as InputRouter).override_cmd = _cmd
	_world = _main.get("world")
	if _world.map.id != "field_01":
		_world.load_map("field_01")
		await _frames(30)
	var at := _open_spot(Vector2(81, -62))
	_world.player.place(at)
	_world.player.iframe_t = 9999.0
	await _frames(60)
	if _on("turns"):
		await _turns()
	if _on("break"):
		await _break()
	if _on("horde"):
		await _horde()
	quit()


## 성벽 안에서 둘레 7m가 가장 많이 트인 자리(담에 가리지 않게).
func _open_spot(c: Vector2) -> Vector2:
	var best := c
	var bs := -1
	for i in 600:
		var p := c + Vector2(float(i % 25) - 12.0, float(i / 25) - 12.0) * 2.0
		if not _world.nav.walkable(p) or str(_world.map.zone_at(p).get("id", "")) != "z3":
			continue
		var n := 0
		for a in 24:
			for r: float in [3.0, 5.0, 7.0]:
				if _world.nav.line_clear(p, p + Vector2.from_angle(TAU * a / 24.0) * r):
					n += 1
		if n > bs:
			bs = n
			best = p
	print("트인 자리 ", best, " ", bs, "/72")
	return best


func _on(k: String) -> bool:
	return _only == "" or k in _only.split(",")


func _clear() -> void:
	for e in _world.enemies:
		if e.pos.distance_to(_world.player.pos) < 45.0:
			e.crumble()
	await _frames(20)


func _ring(kinds: Array, r: float) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for i in kinds.size():
		var p := _world.nav.nearest_walkable(_world.player.pos + Vector2.from_angle(TAU * i / kinds.size() + 0.3) * r, 2.0)
		var e := _world.add_enemy(str(kinds[i]), p)
		_world.turns.enlist(e)
		e.hp_max = 400.0
		e.hp = 400.0
		e.aggro = 99.0
		out.append(e)
	return out


## 둘러싼 아홉 가운데 둘만 켜진 순간.
func _turns() -> void:
	await _clear()
	var foes := _ring(["husk", "husk", "lunger", "husk", "husk", "lunger", "husk", "husk", "husk"], 4.5)
	foes[0].wake()
	for e in foes:
		e.wake()
	var n := 0
	for i in 1200:
		await process_frame
		for e in foes:
			var f := e.state_t / e.windup
			if e.state == Enemy.State.WINDUP and _world.time > 5.0 and f > 0.35 and not _saw.has("mid%d" % n):
				await _shot("turns_mid_%d" % n)
				_saw["mid%d" % n] = true
			if e.state == Enemy.State.WINDUP and f > 0.85 and not _saw.has("full%d" % n) and _saw.has("mid%d" % n):
				await _shot("turns_full_%d" % n)
				_saw["full%d" % n] = true
				n += 1
				break
		if n >= 2:
			return


## 켜진 정예를 치기 전에 벤 순간: 빛이 이웃에게 건너간다.
func _break() -> void:
	for kind: String in ["husk", "brute"]:
		await _clear()
		var foes := _ring(["husk", "husk", "husk", "lunger", "husk"], 4.2)
		var a := _world.add_enemy(kind, _world.player.pos + Vector2(-0.4, 2.3))
		_world.turns.enlist(a)
		for e in foes:
			e.wake()
		a.wake()
		await _frames(30)
		a.attack_dir = (_world.player.pos - a.pos).normalized()
		_world.turns.light(a, _world)
		a._enter(Enemy.State.WINDUP)
		while a.state == Enemy.State.WINDUP and a.state_t < a.windup * 0.7:
			await process_frame
		for j in foes.size():   # 켜진 적 둘레에 셋이 모인 흔한 모습
			foes[j].teleport(a.pos + Vector2.from_angle(TAU * j / 5.0) * 2.0)
		await _frames(2)
		await _shot("break_%s_0" % kind)
		a.hp = 1.0
		_world.hit_enemy(a, 3.0, 0.0, (a.pos - _world.player.pos).normalized(), "combo", &"")
		for k in 4:
			await _frames(2)
			await _shot("break_%s_%d" % [kind, k + 1])


## 1단 → 2단 → 고요 → 일어남 → 한복판. 그동안 봇이 평타로 싸운다.
func _horde() -> void:
	await _clear()
	var k := _world.kindle
	k.reset(_world.player)
	await _frames(5)
	await _shot("horde_0_before")
	k.add(k.at_step(1), _world)
	await _frames(40)
	await _shot("horde_1_step1")
	k.add(k.at_step(2) - k.heat, _world)
	await _frames(60)
	await _shot("horde_2_step2")
	k.add(k.at_step(3) - k.heat, _world)
	await _frames(50)
	await _shot("horde_3_hush")
	while k.phase != Kindle.Phase.HORDE:
		await process_frame
	var t0 := _world.time
	var marks := [1.0, 1.7, 2.2, 3.5, 6.0, 9.0, 13.0, 18.0]
	var i := 0
	while i < marks.size() and k.phase == Kindle.Phase.HORDE:
		_fight()
		await process_frame
		if _world.time - t0 >= float(marks[i]):
			await _shot("horde_4_%02d" % int(float(marks[i]) * 10.0))
			i += 1
	print("함께 산 수 ", _world.enemies.filter(func(e: Enemy) -> bool: return e.called and e.state != Enemy.State.DEAD).size())


func _fight() -> void:
	var p := _world.player
	var best: Enemy = null
	for e in _world.enemies:
		if e.targetable() and (best == null or e.pos.distance_squared_to(p.pos) < best.pos.distance_squared_to(p.pos)):
			best = e
	_cmd.clear_presses()
	_cmd.attack_held = best != null
	if best != null:
		_cmd.cursor = best.pos
		_cmd.target_id = best.id
		_cmd.attack_pressed = p.attack_target != best.id


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_jpg(_out.path_join(name + ".jpg"), 0.9)
	print("캡처 ", name)
