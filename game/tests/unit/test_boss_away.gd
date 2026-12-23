extends TestCase
## 자리를 비웠다 돌아오는 기술(g1.3.353 away: 하늘·땅속)과 차례로 치는 분신(g1.3.354 Shades).

const SKY := {"id": "t_sky", "time": 3.4, "cd": 1.0, "away": [{"by": "sky", "out": [0.6, 1.0], "in": [2.3, 2.6], "until": 1.6, "follow": 7.0, "h": 18.0}],
	"strikes": [{"t": 2.6, "lead": 1.0, "shape": "circle", "r": 3.5, "at": 0, "dmg": 1.0, "fx": "slam"}], "anim": []}
const GROUND := {"id": "t_ground", "time": 5.0, "cd": 1.0, "away": [
		{"by": "ground", "out": [0.5, 0.9], "in": [2.2, 2.5], "until": 1.5, "follow": 6.0},
		{"by": "ground", "out": [2.8, 3.0], "in": [4.0, 4.3], "until": 3.3, "follow": 6.0}],
	"strikes": [{"t": 2.4, "lead": 0.9, "shape": "circle", "r": 3.0, "at": 0, "dmg": 1.0, "fx": "slam"},
		{"t": 4.2, "lead": 0.9, "shape": "circle", "r": 3.0, "at": 0, "dmg": 1.0, "fx": "slam"}], "anim": []}


func _fight() -> Array:
	World.spawn_default = true
	var w := World.new(default_data(), 7, "dungeon_01_f2")
	World.spawn_default = false
	w.auto_on = false
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	var e: Enemy = null
	for x in w.enemies:
		if x.rank == "boss":
			e = x
	w.player.place(w.nav.nearest_walkable(e.pos + (e.pos - e.manner.post).normalized() * 7.0, 4.0))
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.events.drain()
	return [w, e]


func _go(e: Enemy, w: World, def: Dictionary) -> void:
	e._enter(Enemy.State.CHASE)
	e._start_move(def, w)


func test_away_marks_where_it_lands() -> void:
	for def: Dictionary in [SKY, GROUND]:
		var f := _fight()
		var w: World = f[0]
		var e: Enemy = f[1]
		_go(e, w, def)
		var from := e.pos
		var marks: Array[Vector2] = []
		var lands: Array[Vector2] = []
		var gone_t := 0.0
		var longest := 0.0
		var hit_gone := false
		while e.state == Enemy.State.MOVE:
			w.step(PlayerCmd.new())
			gone_t = gone_t + w.dt if e.gone else 0.0
			longest = maxf(longest, gone_t)
			if e.gone:
				var hp := e.hp
				e.take_hit(50.0, Vector2.RIGHT, 0.0)
				hit_gone = hit_gone or e.hp < hp
				check(not e.targetable() and absf(e.air) > e.height, "%s: 사라진 몸은 땅 위에 없다" % def["id"])
			for ev: Dictionary in w.events.drain():
				if ev["kind"] == &"enemy_tele":
					marks.append((ev["o"] as Dictionary)["center"])
					check(e.gone, "%s: 예고는 아직 안 보일 때 나온다" % def["id"])
				elif ev["kind"] == &"boss_away" and bool(ev["back"]):
					lands.append(ev["pos"])
		var n := (def["away"] as Array).size()
		check(marks.size() == n and lands.size() == n, "%s: 예고 %d번, 돌아옴 %d번" % [def["id"], marks.size(), lands.size()])
		for i in mini(marks.size(), lands.size()):
			check(marks[i].distance_to(lands[i]) < 0.6, "%s: 표시된 자리로 돌아온다 %.2f" % [def["id"], marks[i].distance_to(lands[i])])
		check(not hit_gone, "%s: 사라진 동안은 안 맞는다" % def["id"])
		check(longest < 2.5, "%s: 오래 숨지 않는다 %.1f초" % [def["id"], longest])
		check(from.distance_to(e.pos) > 2.0 and e.air == 0.0 and not e.gone and e.targetable(), "%s: 따라와서 땅에 선다" % def["id"])


func test_away_ends_with_the_move() -> void:
	var f := _fight()
	var w: World = f[0]
	var e: Enemy = f[1]
	_go(e, w, SKY)
	while not e.gone:
		w.step(PlayerCmd.new())
	e.go_home()
	check(not e.gone and e.air == 0.0, "싸움이 끊기면 바로 땅에 선다")


## 새 기술마다(g1.3.354~357): 예고가 0.75초보다 짧지 않고, 하늘·땅속에 있는 시간이 3초를 넘지 않고, 차례표에 들어 있다.
func test_new_moves_are_fair_and_used() -> void:
	var b := default_data().section("boss")
	var used := {}
	for k: String in b["seqs"]:
		if not b["seqs"][k] is Dictionary:
			continue
		for ph: Dictionary in b["seqs"][k]["phases"]:
			for slot: Array in ph["bar"]:
				for c: Array in slot:
					used[c[0]] = true
	for id: String in ["gk_roof", "gk_knock_rev", "mr_lanes", "mr_lanes3", "cl_cut", "cl_plan", "rm_three", "rm_drum4", "cp_dive", "cp_dive2",
			"lk_shelter", "lk_shelter2", "gate_rows", "gate_rush2"]:
		var m: Dictionary = b["moves"][id]
		check(used.has(id), "%s: 보스의 차례표에 있다" % id)
		for st: Dictionary in m["strikes"]:
			check(float(st["lead"]) >= 0.75 and float(st["t"]) >= float(st["lead"]), "%s: 예고 %.2f초" % [id, float(st["lead"])])
		for aw: Dictionary in m.get("away", []):
			check(float(aw["in"][0]) - float(aw["out"][1]) <= 3.0, "%s: 짧게 사라진다" % id)


func test_lit_lamps_are_shelter() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 7, "monastery_01")
	World.spawn_default = false
	w.auto_on = false
	w.set_flag("abbey_ember")
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	var e: Enemy = null
	for x in w.enemies:
		if x.rank == "boss":
			e = x
	check(e != null, "오르엔이 뜰에 선다")
	w.player.place(w.nav.nearest_walkable(e.pos + Vector2(4, 0), 5.0))
	e.wake()
	e.manner.rouse = 0.0
	w.step(PlayerCmd.new())
	w.step(PlayerCmd.new())
	check(w.rules.lamps.size() > 1 and w.rules.warm.size() == w.rules.lamps.size(), "처음엔 등이 모두 켜져 있다")
	_go(e, w, e._move_def("lk_shelter"))
	var o: Dictionary = {}
	while o.is_empty() and e.state == Enemy.State.MOVE:
		w.step(PlayerCmd.new())
		for pd: Dictionary in w._enemy_pending:
			if (pd["o"] as Dictionary).has("safe"):
				o = pd["o"]
	check(not o.is_empty(), "예고가 나온다")
	if o.is_empty():
		return
	var far := 0
	for i in w.rules.lamps.size():
		if w.rules.lamps[i].distance_to(o["center"]) > float(o["r0"]) + 1.0:
			far = i
	var at := w.rules.lamps[far] + Vector2(1.5, 0)
	check(not World.order_hits(o, at, 0.4), "켜진 등 곁은 안전하다")
	w.rules._set_lamp(far, false, "snuff")
	check(World.order_hits(o, at, 0.4), "꺼진 등 곁은 안전하지 않다")
	w.rules._set_lamp(far, true, "relight")
	check(not World.order_hits(o, at, 0.4), "예고 중에 다시 켜도 안전해진다")
	check(not World.order_hits(o, o["center"], 0.4), "그가 든 큰 등 곁도 안전하다")
