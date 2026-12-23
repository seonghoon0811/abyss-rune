extends TestCase
## 게임 첫 5분: 서쪽 고갯길에서 야영지까지(Prologue, ash_10).


func _begin() -> World:
	var w := World.new(default_data(), 1)
	Prologue.begin(w)
	return w


func test_starts_far_west_and_camp_gate_ends_it() -> void:
	var w := _begin()
	eq(w.map.id, Prologue.MAP, "새 캐릭터는 서쪽 끝 장에서 시작")
	var road := w.nav.find_path(w.player.pos, Vector2(-74, -4))
	var len := 0.0
	var last := w.player.pos
	for p in road:
		len += last.distance_to(p)
		last = p
	check(len > 440.0 and len < 560.0, "이 장에서 걷는 길 %.0fm" % len)
	w.player.place(Vector2(-78, -4))
	for i in int(3.0 / w.dt):
		var c := PlayerCmd.new()
		c.move_held = true
		c.cursor = w.player.pos + Vector2(6, 0)
		w.step(c)
	eq(w.map.id, "ash_01", "걸어서 야영지가 있는 장으로 넘어온다")
	check(not Prologue.active(w) and w.flags.has(Prologue.DONE), "넘어오면 프롤로그가 끝난다")
	check(not w.nav.find_path(w.player.pos, w.map.spawn).is_empty(), "서쪽 문을 지나 야영지 안까지 길이 이어진다")
	w.release_made()


func test_every_spot_is_open_ground() -> void:
	var w := _begin()
	for id: String in ["pro_pass", "pro_inn", "pro_dark", "pro_yura", "pro_cart", "pro_hill"]:
		var hit := false
		for mk in w.map.markers_of("spot"):
			if str(mk["id"]) == id:
				hit = true
				var at := MapDef.marker_pos(mk)
				for k in 8:
					check(w.nav.walkable(at + Vector2.from_angle(k * TAU / 8.0) * 1.8), "%s 둘레는 사람이 누울 만큼 비었다" % id)
				check(not w.nav.find_path(w.player.pos, at).is_empty(), "%s까지 걸어갈 수 있다" % id)
		check(hit, "%s 표식" % id)
	w.release_made()


func test_dead_and_beasts_keep_apart_and_far_from_fire() -> void:
	World.spawn_default = true
	var w := _begin()
	World.spawn_default = false
	var dead: Array[Vector2] = []
	var beasts: Array[Vector2] = []
	for e in w.enemies:
		(dead if e.faction == "" else beasts).append(e.pos)
	eq(dead.size(), 35, "망자 서른다섯")
	eq(beasts.size(), 6, "밤짐승 여섯")
	for p in dead:
		check(p.distance_to(Vector2(-14, -12)) > 225.0, "망자는 야영지 불에서 225m 밖(%s)" % p)
		check(p.distance_to(w.map.spawn) > 45.0, "시작 자리 곁에는 적이 없다")
		for q in beasts:
			check(p.distance_to(q) > 70.0, "망자와 짐승은 떨어져 산다")
	w.release_made()


func test_no_lamp_no_recall_and_revive_on_the_road() -> void:
	var w := _begin()
	var lamp := MapDef.marker_pos(w.map.markers_of("lamp")[0])
	w.player.place(w.nav.nearest_walkable(lamp + Vector2(1, 1), 4.0))
	for i in 5:
		w.step(PlayerCmd.new())
	check(w.lit_lamps.is_empty(), "아직 등불이 켜지지 않는다")
	check(not w.start_recall(), "돌아갈 불이 없어 귀환도 안 된다")
	w.player.place(w.nav.nearest_walkable(Vector2(-262, 2), 4.0))
	w.player.hp = 0.0
	w.player.act = Player.Act.DOWN
	w.player.down_t = 99.0
	w.step(PlayerCmd.new())
	check(w.player.pos.distance_to(Vector2(-300, 22)) < 6.0, "쓰러지면 바로 앞에서 지나온 자리에서 일어난다(%s)" % w.player.pos)
	w.release_made()


func test_save_in_the_middle_and_old_saves() -> void:
	var w := _begin()
	w.player.place(Vector2(-372, -12))
	var d := w.save_state()
	var n := World.new(default_data(), 1)
	n.load_state(d)
	eq(n.map.id, Prologue.MAP, "도중에 껐다 켜면 그 길에서 이어 한다")
	check(Prologue.active(n) and n.player.pos.distance_to(Vector2(-372, -12)) < 6.0, "지나온 자리에서")
	var o := World.new(default_data(), 1)
	o.load_state({"map": "ash_01", "pos": [], "visited": ["ash_01"]})
	eq(o.map.id, "ash_01", "옛 저장은 야영지에서 그대로")
	check(not Prologue.active(o), "옛 저장은 프롤로그를 겪지 않는다")
	for v: World in [w, n, o]:
		v.release_made()


## 새 들판의 싸우는 구역에는 모두 적이 있다(12-23: 첫 구역 여섯 곳이 야영지로 잘못 읽혀 비어 있었다).
func test_no_fighting_zone_is_empty() -> void:
	for id: String in ["ash_04", "ash_05", "ash_06", "ash_07", "ash_08", "ash_09"]:
		World.spawn_default = true
		var w := World.new(default_data(), 1, id)
		World.spawn_default = false
		var z: Dictionary = w.map.zones[0]
		var c := 0
		for e in w.enemies:
			c += 1 if str(w.map.zone_at(e.pos).get("id", "")) == str(z["id"]) else 0
		check(c > 25, "%s %s 적 %d" % [id, z["name"], c])
		w.release_made()
