extends SceneTree
## 소리 점검(g1.3.130): 실제 게임을 띄워 직업 셋으로 싸우고·걷고·물약 마시고·구역을 돌며
## 소리 감독(SoundDirector)이 무엇을 울렸는지, 목록에 없는 이름을 불렀는지 센다.
##   godot --headless --path game --fixed-fps 30 -s res://tests/sound_audit.gd -- [--out=/tmp/sound_audit.json]
## 결과: 울린 이름 수·없는 이름(0이어야 함)·한 번도 안 울린 이름(상황이 안 생긴 것 — 참고).

const MAIN_SCENE := "res://src/app/main.tscn"
const PRESS_ORDER := [&"skill_q", &"skill_w", &"skill_e", &"skill_r", &"ult", &"dash", &"flask"]

var _out := ""
var _main: Node
var _cmd := PlayerCmd.new()
var _world: World


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var router: InputRouter = _main.get("router")
	router.override_cmd = _cmd
	_world = _main.get("world")
	var sd: SoundDirector = _main.get("sound")
	var view: WorldView = _main.get("view")
	var per_class := {}
	for cls: String in ["berserker", "hunter", "mage"]:
		if _world.player.class_id != cls:
			_world.set_class(cls)
			view.rebuild_player()
		var before := sd.played.size()
		await _fight(cls)
		per_class[cls] = sd.played.size() - before
	await _walk_tour()
	# 멈춤 메뉴(소리 크기 줄·흐려짐)
	_main.call("_set_paused", true)
	await _frames(20)
	Settings.set_vol("vol_music", 0.0)
	_main.call("_on_menu", "sound")
	Settings.set_vol("vol_music", 0.7)
	_main.call("_on_menu", "sound")
	_main.call("_set_paused", false)
	await _frames(20)

	var never: Array = []
	for id: String in sd.bank:
		if not sd.played.has(id):
			never.append(id)
	never.sort()
	var report := {
		"bank_ids": sd.bank.size(),
		"played_ids": sd.played.size(),
		"played_total": _sum(sd.played),
		"missing": sd.missing.keys(),
		"per_class_new": per_class,
		"emitters": sd.emitter_count(),
		"bed": sd.bed_id(), "music": sd.music_id(),
		"never_played": never,
	}
	print("소리 점검: 목록 %d · 울린 이름 %d(%d번) · 없는 이름 %d · 소리 나는 곳 %d" % [
		report["bank_ids"], report["played_ids"], report["played_total"], (report["missing"] as Array).size(), report["emitters"]])
	if not (report["missing"] as Array).is_empty():
		print("없는 이름: ", report["missing"])
	if _out != "":
		var f := FileAccess.open(_out, FileAccess.WRITE)
		f.store_string(JSON.stringify(report, "  "))
	quit(1 if not (report["missing"] as Array).is_empty() else 0)


func _sum(d: Dictionary) -> int:
	var n := 0
	for k: String in d:
		n += int(d[k])
	return n


## 가장 가까운 살아 있는 적 곁에 서서 평타·스킬·대시·물약을 차례로 쓴다(약 20초).
func _fight(cls: String) -> void:
	var e := _nearest_alive(_world.player.pos)
	if e != null:
		_world.player.place(e.pos + Vector2(4.5, 0.0))
	await _frames(10)
	var n := 420
	for i in n:
		_world.player.hp = _world.player.hp_max
		_world.player.rune = 100.0
		var t := _nearest_alive(_world.player.pos)
		if t == null or t.pos.distance_to(_world.player.pos) > 25.0:
			for en in _world.enemies:
				if en.state != Enemy.State.DEAD and en.pos.distance_to(_world.player.pos) < 60.0:
					t = en
					break
			if t != null:
				_world.player.place(t.pos + Vector2(4.0, 1.0))
		if t != null:
			_cmd.cursor = t.pos
			_cmd.target_id = t.id
		_cmd.attack_held = (i / 50) % 2 == 0
		_cmd.attack_pressed = i % 25 == 0
		if i % 45 == 20:
			var k: StringName = PRESS_ORDER[(i / 45) % PRESS_ORDER.size()]
			if k == &"flask":
				_world.player.hp = _world.player.hp_max * 0.5
			_cmd.presses[k] = true
		if i == n - 60:
			_world.player.hp = 1.0   # 맞으면 쓰러짐 소리까지(쓰러져도 곧 일어남)
		await process_frame
		_cmd.attack_pressed = false
		_cmd.presses.clear()
	_cmd.attack_held = false
	print("  %s 싸움 끝" % cls)


func _nearest_alive(p: Vector2) -> Enemy:
	var best: Enemy = null
	var bd := INF
	for en in _world.enemies:
		if en.state == Enemy.State.DEAD:
			continue
		var d := en.pos.distance_to(p)
		if d < bd:
			bd = d
			best = en
	return best


## 지도 여러 곳을 걸어 다님(구역 바뀜·바닥 소리·바탕 소리·소리 나는 곳).
func _walk_tour() -> void:
	var spots: Array[Vector2] = []
	for z: Dictionary in _world.map.zones:
		for aid: String in z.get("areas", []):
			for a in _world.map.areas:
				if a.id == aid:
					spots.append(a.bbox.get_center())
					break
			break
	for to in spots:
		_world.player.place(to)
		var dest := to + Vector2(6, 4)
		for i in 45:
			_world.player.hp = _world.player.hp_max
			_cmd.cursor = dest
			_cmd.move_held = true
			_cmd.move_pressed = i == 0
			await process_frame
		_cmd.move_held = false
	print("  걷기 끝 · 구역 ", _world.zone_id)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
