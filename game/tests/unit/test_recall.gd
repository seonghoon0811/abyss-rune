extends TestCase
## 귀환과 돌아가는 문(g1.3.102).


func _run(w: World, cmd: PlayerCmd, sec: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in int(sec / w.dt):
		w.step(cmd)
		cmd.clear_presses()
		out.append_array(w.events.drain())
	return out


func _has(evs: Array[Dictionary], kind: StringName) -> bool:
	for e in evs:
		if e["kind"] == kind:
			return true
	return false


func test_recall_to_camp_and_back() -> void:
	var w := World.new(default_data(), 1, "ash_01")
	w.spawn_enabled = false   # 귀환 규칙만 본다(g1.3.112 뒤 동쪽 들판 적이 와서 때리면 맞아서 끊겨 시험이 흔들렸다)
	w.enemies.clear()
	# 야영지 안에서는 못 씀
	var cmd := PlayerCmd.new()
	cmd.presses[&"recall"] = true
	var evs := _run(w, cmd, 0.2)
	check(_has(evs, &"recall_denied"), "야영지 안에서는 귀환 안 됨")
	# 동쪽 들판으로 옮겨 놓고 귀환
	var far := w.nav.nearest_walkable(Vector2(90, -60), 6.0)
	w.player.place(far)
	_run(w, PlayerCmd.new(), 0.3)
	cmd = PlayerCmd.new()
	cmd.presses[&"recall"] = true
	evs = _run(w, cmd, w.recall_time() * 0.5)
	check(_has(evs, &"recall_started"), "귀환 모으기 시작")
	check(w.player.pos.distance_to(far) < 0.5, "모으는 동안 제자리")
	# 움직이면 끊김
	var mv := PlayerCmd.new()
	mv.move_pressed = true
	mv.move_held = true
	mv.cursor = far + Vector2(3, 0)
	evs = _run(w, mv, 0.1)
	check(_has(evs, &"recall_cancelled"), "움직이면 귀환이 끊긴다")
	w.player.place(far)
	w.recall_cd = 0.0
	cmd = PlayerCmd.new()
	cmd.presses[&"recall"] = true
	evs = _run(w, cmd, w.recall_time() + 0.5)
	check(_has(evs, &"recall_done"), "다 모으면 귀환")
	check(w.in_camp(), "야영지로 돌아옴")
	check(not w.portal.is_empty(), "야영지에 돌아가는 문")
	# 문으로 들어가면 떠난 자리로
	_run(w, PlayerCmd.new(), 1.1)   # 지도에 막 들어온 1초는 출구·문이 안 먹는다(되돌아 튕김 방지)
	w.player.place(w.portal["at"])
	evs = _run(w, PlayerCmd.new(), 0.6)
	check(not _has(evs, &"portal_used"), "문 위에 서 있기만 해서는 안 넘어감(g1.3.193)")
	var gk := PlayerCmd.new()
	gk.presses[&"interact"] = true
	evs = _run(w, gk, 0.3)
	check(_has(evs, &"portal_used"), "G를 누르면 문에 들어감")
	check(w.player.pos.distance_to(far) < 1.5, "떠난 자리로 돌아감(%.1fm)" % w.player.pos.distance_to(far))
	check(w.portal.is_empty(), "문은 쓰면 닫힘")


func test_recall_keeps_dungeon_state() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 3, "dungeon_01")
	World.spawn_default = false
	w.spawn_enabled = false   # 들판(야영지) 쪽 몹은 이 시험과 무관
	var n0 := w.enemies.size()
	check(n0 > 0, "던전에 적이 있다")
	var victim := w.enemies[0]
	victim.alive = false
	victim.state = Enemy.State.DEAD
	var at := w.player.pos
	w.start_recall()
	_run(w, PlayerCmd.new(), w.recall_time() + 0.3)
	check(w.map.id == "ash_01", "귀환 → 들판(야영지)")
	_run(w, PlayerCmd.new(), 1.1)
	w.player.place(w.portal["at"])
	var gk := PlayerCmd.new()
	gk.presses[&"interact"] = true   # 문은 G로(g1.3.193)
	_run(w, gk, 0.3)
	check(w.map.id == "dungeon_01", "문으로 던전에 돌아옴")
	check(w.player.pos.distance_to(at) < 1.5, "떠난 자리")
	check(not w.enemies.has(victim), "쓰러뜨린 적은 그대로 없음")
	eq(w.enemies.size(), n0 - 1, "남은 적 수 그대로(다시 생기지 않음)")


## 화면이 불러오는 가림막을 먼저 띄울 때까지 이동이 기다린다(g1.3.399). 들판 장을 걸어 넘는 것은 기다리지 않는다.
func test_travel_waits_for_cover() -> void:
	var w := World.new(default_data(), 1, "ash_01")
	w.spawn_enabled = false
	w.enemies.clear()
	w.hold_travel = true
	w._pending_map = "dungeon_01"
	_run(w, PlayerCmd.new(), 0.2)
	check(w.travel_waiting() and w.map.id == "ash_01", "가림막이 뜰 때까지 넘어가지 않음")
	w.go_through()
	check(not w.travel_waiting() and w.map.id == "dungeon_01", "넘어감")
	w.enemies.clear()
	w.player.place(w.nav.nearest_walkable(w.map.spawn + Vector2(20, 0), 30.0))
	w.events.drain()
	w._recall_wait = true
	check(w.travel_waiting(), "귀환도 기다림")
	w.go_through()
	check(w.map.id == "ash_01" and _has(w.events.drain(), &"recall_done"), "귀환 마침")
	w._pending_map = "ash_02"
	w._pending_arrive = w.player.pos
	w._walked = true
	check(not w.travel_waiting(), "걸어 넘는 장은 바로")
