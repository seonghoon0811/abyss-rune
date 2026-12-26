extends TestCase
## 입구 둘레(g1.3.203, 성훈 님 12-22 「나오자마자 몹이 확 몰려와 바로 죽음」「바로 입구 앞에 적이 와다다」):
## 모든 지도의 입구(시작점·출구·야영지·거점 문·쉼터·등불) 둘레엔 적이 없고, 조금 나가면 작은 무리부터,
## 낮은 레벨엔 들판 일반 무리에 우두머리가 없고, 적은 입구 둘레로 쫓아 들어오지 않는다.

const MAPS := ["ash_01", "under_01", "dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02"]


func _near_count(w: World, at: Vector2, r: float) -> int:
	var boss_packs: Dictionary = {}
	for e: Enemy in w.enemies:
		if e.rank == "boss":
			boss_packs[e.pack] = true
	var n := 0
	for e: Enemy in w.enemies:
		# 보스 방 무리는 뺀다 — 보스 방 앞 등불(밝히면 거기서 다시 시작)과 벽 하나 사이일 수 있다(벽이 막아 알아채지 않음)
		if e.state != Enemy.State.DEAD and not boss_packs.has(e.pack) and e.pos.distance_to(at) < r:
			n += 1
	return n


func _world(mid: String) -> World:
	World.spawn_default = true
	World.release_made()
	var w := World.new(default_data(), 7, mid)
	World.spawn_default = false
	return w


func test_no_enemy_right_at_any_entrance() -> void:
	for mid: String in MAPS:
		var w := _world(mid)
		check(w.enemies.size() > 0, "%s: 적이 놓임(%d)" % [mid, w.enemies.size()])
		var clear := float(w.data.section("spawn").get("entrance_clear", 32.0))
		check(not w.entry_spots.is_empty(), "%s: 입구 자리를 찾음" % mid)
		var worst := 0
		var where := Vector2.ZERO
		for at in w.entry_spots:
			# 무리 가운데는 clear 밖, 무리원은 가운데에서 최대 약 4.2m 퍼짐 → clear − 6m 안엔 아무도 없어야
			var n := _near_count(w, at, clear - 6.0)
			if n > worst:
				worst = n
				where = at
		check(worst == 0, "%s: 입구 %d곳 둘레 %.0fm 안 적 0(가장 많은 곳 %s에 %d)" % [mid, w.entry_spots.size(), clear - 6.0, where, worst])


func test_field_camp_gates_are_entrances() -> void:
	var w := _world("ash_01")
	# 야영지 동문·북문·남쪽 쪽문(build_maps.py) — 셋 다 입구로 잡혀야 한다
	for gate: Vector2 in [Vector2(0.9, -12.0), Vector2(-4.0, -27.6), Vector2(-14.0, 2.0)]:
		var best := INF
		for at in w.entry_spots:
			best = minf(best, at.distance_to(gate))
		check(best < 12.0, "야영지 문 %s 곁에 입구 자리(가장 가까운 %.1fm)" % [gate, best])


func test_first_stretch_is_small_and_soft_at_level_1() -> void:
	var w := _world("ash_01")
	var near_r := float(w.data.section("spawn").get("entrance_near", 64.0))
	var near_max := int(w.data.section("spawn").get("near_max", 3))
	var alphas := 0
	var biggest := 0
	var sizes: Dictionary = {}
	# 「첫 구간」은 배치 규칙(Spawner)과 같이 시작점 둘레 입구에서 잰다. 먼 약탈단 소굴 안 등불 곁은 첫 구간이 아니다.
	var first: Array[Vector2] = []
	for at in w.entry_spots:
		if at.distance_to(w.map.spawn) < Spawner.FIRST_R:
			first.append(at)
	check(not first.is_empty(), "시작점 둘레 입구를 찾음(%d)" % first.size())
	for e: Enemy in w.enemies:
		if e.pack < 0:
			continue
		var d := Spawner._dist_to(first, e.home)
		if d < float(w.data.section("spawn").get("reward_near", 90.0)) and e.kind == "beast_alpha" and e.rank != "named" and e.rank != "boss":
			alphas += 1
		if d < near_r - 5.0:
			sizes[e.pack] = int(sizes.get(e.pack, 0)) + 1
	for k: int in sizes:
		biggest = maxi(biggest, int(sizes[k]))
	check(alphas == 0, "레벨 1, 첫 구간 무리에 밤짐승 우두머리 없음(%d)" % alphas)
	check(biggest <= near_max + 1, "입구 %.0fm 안 무리는 최대 %d마리(가장 큰 무리 %d)" % [near_r, near_max + 1, biggest])


## g1.3.218 성훈 님 12-22 「왜 망자들이 바로 근처에 있고 바로 근처에 약탈꾼들이 있고」: 야영지 둘레는 약한 짐승만 드문드문.
## 레벨 1과 레벨 10 둘 다(세력 자리 규칙은 레벨과 상관없음).
func test_camp_surroundings_only_sparse_weak_beasts() -> void:
	for lv: int in [1, 10]:
		World.spawn_default = true
		var w := World.new(default_data(), 7, "ash_01")
		w.player.growth.level = lv
		w._spawn_enemies()
		World.spawn_default = false
		var s := w.data.section("spawn")
		var r := float(s.get("camp_calm_r", 100.0))
		var mx := int(s.get("camp_calm_max", 2))
		var kinds: Array = s.get("camp_calm_kinds", [])
		var bad: Array[String] = []
		var sizes: Dictionary = {}
		var homes: Dictionary = {}
		for e: Enemy in w.enemies:
			if e.pack < 0 or e.home.distance_to(w.map.spawn) > r - 6.0:
				continue
			if w.map.zone_at(w._packs[e.pack][0].home).has("hold"):
				continue   # (무리 앞 개체의 자리로 봄 — 큰 무리의 끝 개체는 목책 밖에 서기도 한다) 거점(목책·광산)은 제 세력 그대로 — 거점 자리는 지도(build_maps.py)가 야영지에서 떨어뜨린다
			if not kinds.has(e.kind) or e.rank != "normal":
				bad.append("%s/%s" % [e.kind, e.rank])
			sizes[e.pack] = int(sizes.get(e.pack, 0)) + 1
			homes[e.pack] = e.home
		var biggest := 0
		for k: int in sizes:
			biggest = maxi(biggest, int(sizes[k]))
		check(bad.is_empty(), "레벨 %d: 야영지 %.0fm 안엔 약한 짐승만(다른 것 %s)" % [lv, r, str(bad)])
		check(biggest <= mx, "레벨 %d: 야영지 둘레 무리는 최대 %d마리(가장 큰 무리 %d)" % [lv, mx, biggest])
		# 큰 들판(g1.3.305): 야영지 둘레 밭은 사람이 지키는 빈 땅이고, 그 바로 바깥 밭에서 짐승을 만난다
		var ring: Dictionary = {}
		for e: Enemy in w.enemies:
			if e.pack >= 0 and e.home.distance_to(w.map.spawn) < r + 50.0:
				ring[e.pack] = true
		check(ring.size() >= 3, "레벨 %d: 지키는 밭 바로 바깥엔 무리가 있음(%d)" % [lv, ring.size()])


func test_enemy_does_not_chase_into_entrance() -> void:
	var w := World.new(default_data(), 7, "test_open")
	w.entry_spots = [w.player.pos]
	var e := w.add_enemy("hound", w.player.pos + Vector2(22, 0))
	e.wake()
	var idle := PlayerCmd.new()
	idle.cursor = w.player.pos
	var closest := INF
	for i in int(4.0 / w.dt):
		w.step(idle)
		closest = minf(closest, e.pos.distance_to(w.player.pos))
	check(closest > w.entry_r - 2.0, "깨어난 들개가 입구 둘레(%.0fm) 안으로 쫓아오지 않음(가장 가까이 %.1fm)" % [w.entry_r, closest])
	check(w.player.hp >= w.player.hp_max, "입구에 선 주인공은 맞지 않음")


func test_wake_cap_limits_awake_packs() -> void:
	var w := World.new(default_data(), 7, "test_open")
	w._max_awake = 2
	w.entry_spots = []   # 시작점(입구)에 선 주인공은 알아채지 않으므로 이 시험에선 뺀다
	var p := w.player.pos
	var packs: Array[Enemy] = []
	for i in 4:
		packs.append(w.add_enemy("beast", p + Vector2.from_angle(TAU * i / 4.0) * 9.0))
	var idle := PlayerCmd.new()
	idle.cursor = p
	for i in int(0.5 / w.dt):
		w.step(idle)
	var awake := 0
	for e in packs:
		if e.state != Enemy.State.IDLE:
			awake += 1
	check(awake == 2, "곁에 무리 넷이 있어도 깨어나는 무리는 둘(%d)" % awake)


## 어느 지도에서도 적의 집이 안전 구역 안이면 안 된다 — 그 적은 깨어나자마자 돌아서서 끝내 싸우지 않는다(g1.3.267 수도원 네임드 둘).
func test_no_enemy_lives_inside_safe_light() -> void:
	for mid: String in MAPS + ["monastery_01", "monastery_02", "monastery_03", "bulwark_01", "bulwark_02", "bulwark_03"]:
		var w := _world(mid)
		var bad: PackedStringArray = []
		for e: Enemy in w.enemies:
			if w.in_safe(e.home):
				bad.append("%s(%.0f,%.0f)" % [e.name, e.home.x, e.home.y])
		check(bad.is_empty(), "%s: 안전 구역 안에 사는 적 없음 %s" % [mid, ",".join(bad)])
		check(w.in_safe(w.map.spawn), "%s: 시작점은 안전" % mid)


## 안전 구역 한가운데 사는 적도(떠돌이가 곁에 자리 잡으면 그렇게 된다) 맞으면 싸우고, 생명이 도로 차지 않는다(g1.3.279).
func test_enemy_living_in_safe_light_fights_back() -> void:
	var w := _world("ash_01")
	w.spawn_enabled = false
	w.enemies.clear()
	var at := w.nav.nearest_walkable(Vector2(79, -91), 4.0)
	w.safe_spots.append(at)
	w.player.place(w.nav.nearest_walkable(at + Vector2(3, 0), 3.0))
	w.player.hp_max = 1.0e6
	w.player.hp = 1.0e6
	var e := w.add_enemy("husk", at)
	e.hp_max = 1.0e6
	e.hp = 5.0e5
	e.wake()
	var turned := false
	for i in 300:
		w.step(PlayerCmd.new())
		turned = turned or e.state == Enemy.State.RETURN
	check(not turned and e.hp < e.hp_max, "안전 구역에 사는 적이 돌아서지 않고 싸운다(%s)" % Enemy.State.keys()[e.state])


## 보스 방 안은 안전 구역이 아니다: 방 문 쪽으로 밀려도 싸움을 이어 가고 생명을 되찾지 않는다(g1.3.311).
## 주인공까지 문밖 등불로 물러나면 그때는 보스도 돌아간다.
func test_boss_keeps_fighting_near_its_door() -> void:
	for mid: String in ["dungeon_01_f2", "dungeon_02_f2", "dungeon_03_f2", "rift_01_f2", "rift_02_f2"]:
		var w := _world(mid)
		var boss: Enemy = null
		for e: Enemy in w.enemies:
			if e.rank == "boss":
				boss = e
		var door := w.entry_spots[0]
		for c in w.entry_spots:
			if c.distance_to(boss.home) < door.distance_to(boss.home):
				door = c
		var out := (door - boss.home).normalized()
		var at := w.nav.nearest_walkable(boss.home + out * 18.5, 3.0)
		check(at != Vector2.INF and not w.in_safe(at), "%s: 집에서 18.5m 문 쪽은 안전 구역 밖" % mid)
		boss.wake()
		boss.hp = boss.hp_max * 0.3
		boss.pos = at
		w.player.place(w.nav.nearest_walkable(boss.home + out * 12.0, 3.0))
		w.player.hp_max = 1e6
		w.player.hp = 1e6
		var gave_up := false
		var cmd := PlayerCmd.new()
		for i in int(6.0 / w.dt):
			w.step(cmd)
			gave_up = gave_up or boss.state == Enemy.State.RETURN or boss.state == Enemy.State.IDLE
		check(not gave_up and boss.hp <= boss.hp_max * 0.31, "%s: 문 쪽에서도 싸움을 이어 감(생명 %.0f%%)" % [mid, 100.0 * boss.hp / boss.hp_max])
	var w2 := _world("dungeon_02_f2")
	for e: Enemy in w2.enemies:
		if e.rank == "boss":
			var gate := w2.entry_spots[0]
			for c in w2.entry_spots:
				if c.distance_to(e.home) < gate.distance_to(e.home):
					gate = c
			w2.player.place(gate)
			e.wake()
			e.pos = w2.nav.nearest_walkable(gate + (e.home - gate).normalized() * 4.0, 3.0)
			for i in int(8.0 / w2.dt):
				w2.step(PlayerCmd.new())
			check(e.state == Enemy.State.RETURN or e.state == Enemy.State.IDLE, "주인공이 문밖 등불 곁에 서면 보스는 돌아감")
			# 돌아간 보스는 한숨 돌린 뒤 천천히 되찾는다. 쓰러졌다 다시 오면 처음부터.
			e.hp = e.hp_max * 0.1
			while e.state != Enemy.State.IDLE:
				w2.step(PlayerCmd.new())
			for i in int((Enemy.REST_WAIT - 1.0) / w2.dt):
				w2.step(PlayerCmd.new())
			check(e.hp <= e.hp_max * 0.11, "돌아가고 9초까지는 생명 그대로(%.0f%%)" % (100.0 * e.hp / e.hp_max))
			for i in int(7.0 / w2.dt):
				w2.step(PlayerCmd.new())
			check(e.hp > e.hp_max * 0.3 and e.hp < e.hp_max * 0.6, "그 뒤 천천히 되찾음(%.0f%%)" % (100.0 * e.hp / e.hp_max))
			e.phase = 2
			e.go_home()
			w2.step(PlayerCmd.new())
			check(is_equal_approx(e.hp, e.hp_max) and e.phase == 1, "쓰러졌다 다시 오면 생명도 단계도 처음부터")


## 지도에 적은 보상 무리가 입구 규칙에 걸려 말없이 빠지지 않는다(12-24 — 묘소 제단지기·균열 문지기 등 여섯이 표식만 있고 서 있지 않았다)
func test_every_marked_pack_stands() -> void:
	for mid: String in ["dungeon_01", "dungeon_01_f2", "dungeon_02", "dungeon_02_f2", "dungeon_03", "dungeon_03_f2",
			"rift_01", "rift_01_f3", "rift_01_f4", "rift_01_f2", "rift_02", "rift_02_f3", "rift_02_f4", "rift_02_f2"]:
		var w := _world(mid)
		var lost: PackedStringArray = []
		for mk in w.map.markers_of("reward"):
			if mk.has("need") or mk.has("flag"):
				continue
			var at := MapDef.marker_pos(mk)
			var best := INF
			for e: Enemy in w.enemies:
				best = minf(best, e.pos.distance_to(at))
			if best > 14.0:
				lost.append("%s %s(가장 가까운 적 %.0fm)" % [mk.get("reward", ""), at, best])
		check(lost.is_empty(), "%s: 보상 표식마다 무리가 서 있음 — 빠진 것 %s" % [mid, ", ".join(lost)])
