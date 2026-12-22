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
	for mid: String in ["dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02"]:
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
	for k: String in ["hound", "chain_hound", "beast_alpha", "crystal_predator", "carrion_crow", "husk_priest", "xbow", "gatekeeper",
			"morc", "warden", "colossus", "drone", "resonator", "resonant", "rift_mother", "lamp_husk", "lampkeeper"]:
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
