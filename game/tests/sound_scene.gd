extends SceneTree
## 소리 장면 기록(g1.3.502): 실제 게임을 켜 사람처럼 한 장면을 하고(마우스 하나로 차례로 누름),
## 그동안 울린 소리 전부와 귀(AudioListener3D) 자리를 적는다 → tools/audio/scene_mix.py가 게임과 같은 크기·거리로 섞어 장면 소리 파일을 만든다.
## 구름 컴퓨터엔 소리 장치가 없고 화면 녹화(--write-movie)는 켜기만 14분이라, 소리 감독이 내는 것을 그대로 다시 섞는다.
##   godot --headless --path game --fixed-fps 30 -s res://tests/sound_scene.gd -- --scene=fight --seconds=40 --out=/tmp/scene_fight.json
## scene: camp(야영지에 서 있다가 걸어 나감) · field(들판을 걸어 다니다 만나는 적과 싸움) · fight(무리와 싸움) · boss(보스와 싸움)
## --cls=berserker|hunter|mage · --boss=brute · --kit=지도 id(그 지도 보스 기술)

const MAIN_SCENE := "res://src/app/main.tscn"

var _scene := "fight"
var _seconds := 40.0
var _out := "/tmp/scene.json"
var _cls := "berserker"
var _boss := "brute"
var _kit := ""
var _main: Node
var _cmd := PlayerCmd.new()
var _world: World
var _sd: SoundDirector
var _ear: Array = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var v := arg.get_slice("=", 1)
		if arg.begins_with("--scene="):
			_scene = v
		elif arg.begins_with("--seconds="):
			_seconds = float(v)
		elif arg.begins_with("--out="):
			_out = v
		elif arg.begins_with("--cls="):
			_cls = v
		elif arg.begins_with("--boss="):
			_boss = v
		elif arg.begins_with("--kit="):
			_kit = v
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	(_main.get("router") as InputRouter).override_cmd = _cmd
	_world = _main.get("world")
	_sd = _main.get("sound")
	if _world.player.class_id != _cls:
		_world.set_class(_cls)
		(_main.get("view") as WorldView).rebuild_player()
	_world.player.hp_max = 99999.0
	_world.player.hp = 99999.0
	await _frames(30)
	if _scene == "field":
		await _go_field()
	_sd.trace_on = true
	_sd.trace.clear()
	var t0 := float(_sd.get("_now"))
	# 기록을 켜기 전부터 돌던 배경음·바탕도 적음(안 적으면 다시 섞을 때 빠짐)
	for slot: String in ["_music", "_bed"]:
		for p: AudioStreamPlayer in (_sd.get(slot) as Array):
			if p.playing and p.stream != null:
				_sd.trace.append([t0, "loop", slot, p.stream.resource_path, p.volume_db, 1.0, str(p.bus), null, 0.05, p.get_playback_position()])
	match _scene:
		"camp":
			await _camp()
		"field":
			await _field()
		"boss":
			await _boss_fight()
		_:
			await _fight()
	var f := FileAccess.open(_out, FileAccess.WRITE)
	f.store_string(JSON.stringify({"scene": _scene, "cls": _cls, "t0": t0, "t1": float(_sd.get("_now")), "trace": _sd.trace, "ear": _ear,
		"vol": {"master": Settings.vol_master, "music": Settings.vol_music, "amb": Settings.vol_amb, "sfx": Settings.vol_sfx, "voice": Settings.vol_voice}}))
	print("소리 장면 %s: %d개 울림 → %s" % [_scene, _sd.trace.size(), _out])
	quit(0)


func _tick() -> void:
	var l := _sd.listener
	if l != null and Engine.get_process_frames() % 3 == 0:
		var p := l.global_position
		var fwd := -l.global_transform.basis.z
		_ear.append([float(_sd.get("_now")), p.x, p.y, p.z, fwd.x, fwd.z])
	await process_frame


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _n() -> int:
	return int(_seconds * 30.0)


## 야영지: 처음 자리에서 둘레를 몇 걸음씩 걷다가(사람이 둘러보듯) 바깥쪽으로 걸어 나감.
func _camp() -> void:
	var home := _world.player.pos
	var n := _n()
	var dest := home
	for i in n:
		if i % 120 == 0:
			if i < n / 2:
				dest = home + Vector2.from_angle(float(i) * 0.7) * 6.0
			else:
				dest = _world.player.pos + Vector2(14, 8)
		_cmd.cursor = dest
		_cmd.move_held = _world.player.pos.distance_to(dest) > 1.0 and (i % 120) < 90
		_cmd.move_pressed = i % 120 == 0
		await _tick()
	_cmd.move_held = false


## 들판으로: 야영지(z0)에서 가장 먼 들판 구역 가운데로 옮김(사람이 걸어 나간 뒤처럼).
func _go_field() -> void:
	var best := Vector2.INF
	var bd := 0.0
	for z: Dictionary in _world.map.zones:
		if str(z.get("id", "")) in ["z0", ""]:
			continue
		for aid: String in z.get("areas", []):
			for a in _world.map.areas:
				if a.id == aid:
					var c: Vector2 = a.bbox.get_center()
					var d := c.distance_to(_world.player.pos)
					if d > bd and d < 400.0 and _world.nav.walkable(c):
						bd = d
						best = c
	if best != Vector2.INF:
		_world.player.place(best)
	await _frames(150)   # 구역 바뀜 → 바탕·곡이 바뀌어 자리 잡게


## 들판: 넓은 곳을 길게 걸어 다니다 가까이 온 적은 때림.
func _field() -> void:
	var n := _n()
	var dir := Vector2(1, 0.4).normalized()
	for i in n:
		var t := _nearest(_world.player.pos, 9.0)
		if t != null:
			_cmd.move_held = false
			_cmd.cursor = t.pos
			_cmd.target_id = t.id
			_cmd.attack_held = true
			_cmd.attack_pressed = i % 20 == 0
		else:
			_cmd.attack_held = false
			_cmd.target_id = -1
			if i % 150 == 0:
				dir = dir.rotated(0.9 if (i / 150) % 2 == 0 else -0.6)
			var dest := _world.player.pos + dir * 10.0
			if not _world.nav.walkable(dest):
				dir = dir.rotated(1.6)
			_cmd.cursor = _world.player.pos + dir * 10.0
			_cmd.move_held = true
			_cmd.move_pressed = i % 60 == 0
		await _tick()
	_cmd.move_held = false
	_cmd.attack_held = false


## 무리와 싸움: 가장 가까운 무리 곁(10m)으로 한 번 옮긴 뒤 평타·기술·대시를 사람처럼 하나씩.
func _fight() -> void:
	var e := _nearest(_world.player.pos, 9999.0)
	if e != null:
		_world.player.place(e.pos + Vector2(10.0, 0.0))
	await _frames(5)
	var keys := [&"skill_q", &"skill_w", &"dash", &"skill_e", &"skill_r", &"ult"]
	var n := _n()
	for i in n:
		_world.player.hp = _world.player.hp_max
		_world.player.rune = 100.0
		var t := _nearest(_world.player.pos, 40.0)
		if t != null:
			_cmd.cursor = t.pos
			_cmd.target_id = t.id
			_cmd.attack_held = (i % 90) < 70
			_cmd.attack_pressed = i % 20 == 0
			if i % 75 == 40:
				_cmd.presses[keys[(i / 75) % keys.size()]] = true
		else:
			_cmd.attack_held = false
			var o := _nearest(_world.player.pos, 9999.0)
			if o != null:
				_cmd.cursor = o.pos
				_cmd.move_held = true
		await _tick()
		_cmd.presses.clear()
		_cmd.attack_pressed = false
		_cmd.move_held = false
	_cmd.attack_held = false


## 보스: 앞 8m에 보스(그 종류 + 보스 등급)를 세우고 때리다 가끔 피함.
func _boss_fight() -> void:
	for en in _world.enemies:
		if en.pos.distance_to(_world.player.pos) < 40.0:
			en.state = Enemy.State.DEAD
			en.respawn = -1.0
	var e := _world.add_enemy(_boss, _world.player.pos + Vector2(8, 0))
	e.apply_rank("boss", _world.data.section("spawn"), "시험 보스")
	_world.give_moves(e)
	if _kit != "":
		var bb := _world.data.section("boss")
		e.set_moves(bb["moves"], bb["kits_by_map"][_kit], bb["boss_cfg"])
	e.hp_max *= 4.0
	e.hp = e.hp_max
	e.wake()
	var n := _n()
	for i in n:
		_world.player.hp = _world.player.hp_max
		_world.player.rune = 100.0
		_cmd.cursor = e.pos
		_cmd.target_id = e.id
		_cmd.attack_held = (i / 45) % 3 != 2
		_cmd.attack_pressed = i % 20 == 0
		if i % 75 == 60:
			_cmd.cursor = _world.player.pos + (_world.player.pos - e.pos).normalized().rotated(1.2) * 4.0
			_cmd.presses[&"dash"] = true
		if i == n / 2:
			e.hp = e.hp_max * 0.45   # 둘째 단계 곡까지
		await _tick()
		_cmd.presses.clear()
	_cmd.attack_held = false


func _nearest(p: Vector2, within: float) -> Enemy:
	var best: Enemy = null
	var bd := within
	for en in _world.enemies:
		if en.state == Enemy.State.DEAD:
			continue
		var d := en.pos.distance_to(p)
		if d < bd:
			bd = d
			best = en
	return best
