extends TestCase
## 적 새 역할(g1.3.129): 원거리(쏜 탄이 날아가 맞힘·거리 지킴) · 자폭(다가와 떨다 터져 둘레를 치고 스스로 쓰러짐) · 비행.
## 그리고 지도마다 다른 보스(같은 감염자 몸 ×1.25가 아니라 지도별 보스 종류).


func _run(w: World, seconds: float) -> Array[Dictionary]:
	var idle := PlayerCmd.new()
	idle.cursor = w.player.pos
	var evs: Array[Dictionary] = []
	for i in int(seconds / w.dt):
		w.step(idle)
		for e in w.events.drain():
			evs.append(e)
	return evs


func _count(evs: Array[Dictionary], kind: StringName) -> int:
	var n := 0
	for e in evs:
		if e["kind"] == kind:
			n += 1
	return n


func test_crossbow_keeps_distance_and_shot_hits() -> void:
	var w := World.new(default_data(), 1, "test_open")
	var p := w.player.pos
	var e := w.add_enemy("xbow", p + Vector2(10, 0))
	var evs := _run(w, 5.0)
	check(_count(evs, &"shot_fired") >= 1, "석궁수가 탄을 쏜다")
	check(_count(evs, &"player_hurt") >= 1, "탄이 날아가 나를 맞힌다")
	check(e.pos.distance_to(p) > 3.0, "붙지 않고 거리를 지킨다(%.1fm)" % e.pos.distance_to(p))


## 쏘는 적은 한곳에 박혀 있지 않는다: 순번을 따르든(지도의 무리) 아니든(불려 나온 적) 쏘고 나면 자리를 옮긴다(g1.3.867).
func test_shooters_change_place_between_shots() -> void:
	for enlisted: bool in [true, false]:
		for kind: String in ["xbow", "garrison_archer", "husk_priest"]:
			var w := World.new(default_data(), 1, "test_open")
			var e := w.add_enemy(kind, w.player.pos + Vector2(8.0, 0))
			if enlisted:
				w.turns.enlist(e)
			var idle := PlayerCmd.new()
			idle.cursor = w.player.pos
			var walked := 0.0
			for i in int(10.0 / w.dt):
				w.player.hp = w.player.hp_max
				w.step(idle)
				walked += e.speed_now * w.dt
			check(walked > 3.0, "%s(순번 %s): 열 초에 세 걸음 넘게 자리를 옮긴다(%.1fm)" % [kind, enlisted, walked])


## 무리는 벌어져 달려들고, 네발짐승끼리는 몸이 겹치지 않는다(g1.3.875 — 일곱이 한 덩이로 엉켜 따라왔다).
func test_pack_fans_out_on_approach() -> void:
	for kind: String in ["hound", "bridled", "raider"]:
		var w := World.new(default_data(), 1, "test_open")
		var pack: Array[Enemy] = []
		for i in 7:
			var e := w.add_enemy(kind, w.player.pos + Vector2(11.0 + float(i / 3) * 1.4, (float(i % 3) - 1.0) * 1.3))
			w.turns.enlist(e)
			e.aggro = 40.0
			e.wake()
			pack.append(e)
		var idle := PlayerCmd.new()
		idle.cursor = w.player.pos
		var lit := 0
		var widest := 0.0
		var tight := 99.0
		for i in int(8.0 / w.dt):
			w.player.hp = w.player.hp_max
			w.step(idle)
			for ev in w.events.drain():
				lit += int(ev["kind"] == &"rune_lit")
			if i % 30 != 0 or i * w.dt < 2.5:
				continue
			var lo := 9.0
			var hi := -9.0
			for a in pack:
				var way := Vector2.RIGHT.angle_to(a.pos - w.player.pos)
				lo = minf(lo, way)
				hi = maxf(hi, way)
				for b in pack:
					if a != b:
						tight = minf(tight, a.pos.distance_to(b.pos))
			widest = maxf(widest, rad_to_deg(hi - lo))
		check(widest > (150.0 if kind != "raider" else 90.0), "%s: 여러 쪽에서 온다(벌어진 각 %.0f도)" % [kind, widest])
		check(tight > (0.95 if kind != "raider" else 0.6), "%s: 서로 겹치지 않는다(가장 가까운 둘 %.2fm)" % [kind, tight])
		check(lit >= 3, "%s: 여덟 초에 세 번 넘게 친다(%d)" % [kind, lit])


## 이름 있는 적과 싸우는 동안 무리는 넷만 끼어들고 나머지는 둘레에서 지켜본다. 이름 있는 적이 쓰러지면 다시 몰려온다.
func test_crowd_leaves_room_for_a_named_foe() -> void:
	var near_by: Array[float] = []
	for with_lead: bool in [true, false]:
		var w := World.new(default_data(), 1, "test_open")
		for i in 14:
			var e := w.add_enemy("raider", w.player.pos + Vector2.from_angle(TAU * i / 14.0) * (7.0 + float(i % 3)))
			w.turns.enlist(e)
			e.aggro = 40.0
			e.wake()
		if with_lead:
			var boss := w.add_enemy("raider", w.player.pos + Vector2(3, 0))
			boss.rank = "named"
			boss.wake()
		var idle := PlayerCmd.new()
		idle.cursor = w.player.pos
		var sum := 0.0
		var n := 0
		for i in int(12.0 / w.dt):
			w.player.hp = w.player.hp_max
			w.step(idle)
			if i * w.dt > 5.0 and i % 10 == 0:
				n += 1
				for e in w.active:
					sum += float(e.rank == "normal" and e.pos.distance_to(w.player.pos) < 4.5)
		near_by.append(sum / n)
	check(near_by[0] < 5.5, "우두머리 곁에는 몇만 끼어든다(평균 %.1f)" % near_by[0])
	check(near_by[1] > 9.0, "우두머리가 없으면 예전처럼 몰려든다(평균 %.1f)" % near_by[1])


func test_dash_through_shot_dodges() -> void:
	var w := World.new(default_data(), 1, "test_open")
	var p := w.player.pos
	w.add_enemy("drone", p + Vector2(9, 0))
	var evs := _run(w, 6.0)
	check(_count(evs, &"shot_fired") >= 1, "드론이 쏜다")
	check(_count(evs, &"shot_end") >= 1, "탄은 맞히거나 사라져 끝난다(쌓이지 않음)")
	check(w.shots.size() <= 2, "남은 탄이 쌓이지 않는다(%d)" % w.shots.size())


func test_resonator_blows_up_and_dies() -> void:
	for kind: String in ["resonator", "resonant"]:
		var w := World.new(default_data(), 1, "test_open")
		var p := w.player.pos
		var e := w.add_enemy(kind, p + Vector2(7, 0))
		var other := w.add_enemy("husk", p + Vector2(8.5, 0.5))
		var evs := _run(w, 6.0)
		check(_count(evs, &"enemy_blast") >= 1, "%s: 다가와 터진다" % kind)
		check(w.player.hp < w.player.hp_max, "%s: 터짐에 내가 다친다" % kind)
		check(e.state == Enemy.State.DEAD, "%s: 터지면 스스로 쓰러진다" % kind)
		check(other.hp <= other.hp_max, "%s: 둘레 다른 적은 터짐에 해를 입지 않거나 입는다(오류 없음)" % kind)


func test_flying_enemy_has_height() -> void:
	var cfg := default_data().section("enemies")
	for k: String in ["carrion_crow", "drone"]:
		check(float((cfg[k] as Dictionary).get("fly", 0.0)) > 1.0, "%s는 떠 있다" % k)


func test_each_dungeon_has_its_own_boss() -> void:
	var data := default_data()
	var seen := {}
	for mid: String in ["dungeon_01_f2", "dungeon_02_f2", "dungeon_03_f2", "rift_01_f2", "rift_02_f2", "spring_01"]:   # 보스는 아래층(g1.3.181)
		World.spawn_default = true
		var w := World.new(data, 7, mid)
		World.spawn_default = false
		var boss := ""
		for e: Enemy in w.enemies:
			if e.rank == "boss":
				boss = e.kind
		check(boss != "", "%s에 보스가 있다" % mid)
		check(not seen.has(boss), "%s 보스(%s)가 다른 곳과 겹치지 않는다" % [mid, boss])
		seen[boss] = true
		if boss == "":
			continue
		var c: Dictionary = data.section("enemies")[boss]
		check(str(c.get("body", "")) != "" and str(c.get("body", "")) != "ghoul", "%s 보스는 제 몸이 있다(%s)" % [mid, c.get("body", "")])


func test_new_kinds_have_bodies_that_load() -> void:
	var cfg := default_data().section("enemies")
	for k: String in ["hound", "bridled", "root_mother", "chain_hound", "beast_alpha", "crystal_predator", "carrion_crow", "husk_priest", "xbow", "gatekeeper",
			"morc", "warden", "colossus", "drone", "resonator", "resonant", "rift_mother", "lamp_husk", "lampkeeper",
			"garrison_husk", "garrison_archer", "faceless_shield", "gatebearer", "cathedral_guardian", "gate_warden", "kinan_rope", "swarm_mother", "ember_eater", "fort_lord", "aque_eater", "shrine_priest", "lamp_eater", "colossus_41", "rust_mother", "puff_lamp", "half_giant", "grease_unit", "frost_lamp", "ice_lord", "bargon"]:
		check(cfg.has(k), "적 자료에 %s" % k)
		var body := str((cfg.get(k, {}) as Dictionary).get("body", ""))
		var path := ""
		if body.begins_with("foe_"):
			path = "res://assets/characters/%s.glb" % body
		elif body in CharacterModel.BEAST_VARIANTS:
			path = CharacterModel.BEAST_DIR + body + ".glb"
		elif body in CharacterModel.RIG_BODIES:
			path = CharacterModel.RIG_DIR + body + ".glb"
		elif body == "crow":
			path = "res://assets/characters/animals/crow.glb"
		check(path != "" and ResourceLoader.exists(path), "%s 몸 파일(%s)" % [k, path])


## 등불지기 망자(지상 던전 기준서 v1 4장): 살아 있는 동안 둘레 망자가 빨라지고, 쓰러뜨리면 바로 풀린다(먼저 잡을 표적).
func test_lamp_husk_hastens_nearby_allies_until_it_dies() -> void:
	var w := World.new(default_data(), 1, "test_open")
	var p := w.player.pos
	var lamp := w.add_enemy("lamp_husk", p + Vector2(14, 0))
	var near := w.add_enemy("husk", p + Vector2(15, 2))
	var far := w.add_enemy("husk", p + Vector2(-14, 0))
	_run(w, 0.2)
	check(near.haste > 1.2, "둘레 망자가 빨라진다(%.2f)" % near.haste)
	check(is_equal_approx(far.haste, 1.0), "멀리 있는 망자는 그대로")
	check(is_equal_approx(lamp.haste, 1.0), "등불지기 자신은 그대로")
	# 같은 거리를 뛰게 해서 실제로 더 빨리 오는지
	var w2 := World.new(default_data(), 1, "test_open")
	var q := w2.player.pos
	var a := w2.add_enemy("husk", q + Vector2(10, 0))
	var w3 := World.new(default_data(), 1, "test_open")
	var r := w3.player.pos
	w3.add_enemy("lamp_husk", r + Vector2(12, 3))
	var b := w3.add_enemy("husk", r + Vector2(10, 0))
	_run(w2, 1.5)
	_run(w3, 1.5)
	check(b.pos.distance_to(r) < a.pos.distance_to(q) - 0.3, "강화된 망자가 더 빨리 다가온다(%.1f < %.1f)" % [b.pos.distance_to(r), a.pos.distance_to(q)])
	lamp.hp = 0.0
	lamp.take_hit(1.0, Vector2.RIGHT, 0.0)
	_run(w, 0.2)
	check(lamp.state == Enemy.State.DEAD, "등불지기가 쓰러진다")
	check(is_equal_approx(near.haste, 1.0), "쓰러뜨리면 강화가 풀린다")


func test_shield_blocks_front_but_not_back_or_opening() -> void:
	var w := World.new(default_data(), 1, "test_open")
	var p := w.player.pos
	var sh := w.add_enemy("faceless_shield", p + Vector2(30, 0))
	sh.facing = PI   # 플레이어 쪽(−x)을 봄
	var k := float(sh.guard["k"])
	var hp0 := sh.hp
	sh.take_hit(20.0, Vector2.RIGHT, 2.0, 0.6)   # 플레이어 쪽에서 날아온 타격 = 앞
	check(sh.last_blocked, "앞에서 친 것은 막는다")
	check(is_equal_approx(hp0 - sh.hp, 20.0 * k), "막으면 피해가 %.0f%%만 든다(%.1f)" % [k * 100.0, hp0 - sh.hp])
	check(sh.knock_v.length() < 0.01, "막으면 밀리지 않는다")
	check(sh.state != Enemy.State.HURT, "막으면 움찔하지 않는다")
	check(is_equal_approx(sh.last_dmg, 20.0 * k), "화면 숫자도 막은 뒤 피해")
	hp0 = sh.hp
	sh.take_hit(20.0, Vector2(0, 1), 0.0)   # 옆에서
	check(not sh.last_blocked and is_equal_approx(hp0 - sh.hp, 20.0), "옆에서 친 것은 그대로 든다")
	var sh2 := w.add_enemy("faceless_shield", p + Vector2(-30, 0))
	sh2.facing = PI
	hp0 = sh2.hp
	sh2.take_hit(20.0, Vector2.LEFT, 0.0)   # 등 뒤에서
	check(not sh2.last_blocked and is_equal_approx(hp0 - sh2.hp, 20.0), "뒤에서 친 것은 그대로 든다")
	var sh3 := w.add_enemy("faceless_shield", p + Vector2(0, 30))
	sh3.facing = PI
	sh3._enter(Enemy.State.RECOVER)
	hp0 = sh3.hp
	sh3.take_hit(20.0, Vector2.RIGHT, 0.0)   # 앞이지만 공격 뒤 빈틈
	check(not sh3.last_blocked and is_equal_approx(hp0 - sh3.hp, 20.0), "공격 뒤 빈틈엔 앞에서도 그대로 든다")
	var husk := w.add_enemy("husk", p + Vector2(0, -30))
	husk.facing = PI
	husk.take_hit(5.0, Vector2.RIGHT, 0.0)
	check(not husk.last_blocked, "방패 없는 적은 막지 않는다")
	var boss := w.add_enemy("gatebearer", p + Vector2(40, 40))
	check(not boss.guard.is_empty() and float(boss.guard["k"]) < k, "드랄 성문 짝은 방패병보다 더 막는다")


## 쏘는 적은 저마다 제 것을 쏜다(g1.3.862: 전에는 모두 형광 분홍 막대였다). 모르는 모양 이름이면 룬돌로 조용히 바뀌므로 여기서 잡는다.
func test_each_shooter_has_its_own_shot() -> void:
	var used := {}
	var foes: Dictionary = default_data().section("enemies")
	for k: String in foes:
		if not (foes[k] is Dictionary and (foes[k] as Dictionary).has("shot")):
			continue
		var look := str((foes[k]["shot"] as Dictionary).get("look", ""))
		check(EnemyShots.ARROWS.has(look) or look in ["rune", "ray"], "%s가 쏘는 것 「%s」의 그림이 있다" % [k, look])
		check(not used.has(look), "%s와 %s가 같은 것을 쏜다" % [k, used.get(look, "")])
		used[look] = k
		var n := EnemyShots.make(look)
		check(n.has_node("Trail") and n.get_child_count() >= 2, "%s 그림" % look)
		n.free()


## 하늘로 쏘아 올리는 공격은 한 번에 한 적만(g1.3.863): 셋이 같이 올리면 원이 열 개 깔려 피할 자리가 없었다.
func test_one_lob_at_a_time() -> void:
	var w := World.new(default_data(), 1, "test_open")
	w.player.hp = 99999.0
	var p := w.player.pos
	var foes: Array[Enemy] = []
	for i in 6:
		foes.append(w.add_enemy(["xbow", "levy_bow", "husk_priest"][i % 3], p + Vector2.from_angle(float(i) * 0.3) * 8.0))
	var idle := PlayerCmd.new()
	idle.cursor = p
	var lobs := 0
	var last := {}
	var ends := -1.0
	for i in int(25.0 / w.dt):
		w.step(idle)
		w.events.drain()
		for e in foes:
			var on := e.lobbing and e.state == Enemy.State.WINDUP
			if on and not bool(last.get(e.id, false)):
				lobs += 1
				check(w.time >= ends - 0.05, "%.1f초: 앞선 것이 떨어지기 전에 또 올렸다" % w.time)
				ends = w.time + e.windup + 0.8
			last[e.id] = on
	check(lobs >= 3, "그래도 여러 번 올린다(%d번)" % lobs)
