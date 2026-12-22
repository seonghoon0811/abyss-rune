extends TestCase
## 입구 둘레(g1.3.203, 성훈 님 12-22 「나오자마자 몹이 확 몰려와 바로 죽음」「바로 입구 앞에 적이 와다다」):
## 모든 지도의 입구(시작점·출구·야영지·거점 문·쉼터·등불) 둘레엔 적이 없고, 조금 나가면 작은 무리부터,
## 낮은 레벨엔 들판 일반 무리에 우두머리가 없고, 적은 입구 둘레로 쫓아 들어오지 않는다.

const MAPS := ["field_01", "under_01", "dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02"]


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
	var w := _world("field_01")
	# 야영지 동문·북문·남쪽 쪽문(build_maps.py) — 셋 다 입구로 잡혀야 한다
	for gate: Vector2 in [Vector2(0.9, -12.0), Vector2(-4.0, -27.6), Vector2(-14.0, 2.0)]:
		var best := INF
		for at in w.entry_spots:
			best = minf(best, at.distance_to(gate))
		check(best < 12.0, "야영지 문 %s 곁에 입구 자리(가장 가까운 %.1fm)" % [gate, best])


func test_first_stretch_is_small_and_soft_at_level_1() -> void:
	var w := _world("field_01")
	var near_r := float(w.data.section("spawn").get("entrance_near", 64.0))
	var near_max := int(w.data.section("spawn").get("near_max", 3))
	var alphas := 0
	var biggest := 0
	var sizes: Dictionary = {}
	for e: Enemy in w.enemies:
		if e.pack < 0:
			continue
		var d := Spawner._dist_to(w.entry_spots, e.home)
		if e.kind == "beast_alpha" and e.rank != "named" and e.rank != "boss":
			alphas += 1
		if d < near_r - 5.0:
			sizes[e.pack] = int(sizes.get(e.pack, 0)) + 1
	for k: int in sizes:
		biggest = maxi(biggest, int(sizes[k]))
	check(alphas == 0, "레벨 1 들판 일반 무리에 밤짐승 우두머리 없음(%d)" % alphas)
	check(biggest <= near_max + 1, "입구 %.0fm 안 무리는 최대 %d마리(가장 큰 무리 %d)" % [near_r, near_max + 1, biggest])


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
