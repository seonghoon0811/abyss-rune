extends TestCase
## 강한 곳일수록 큰 무리(g1.3.376, spawn.pack_grow).


func _world(map_id: String, lv: int, from_lv: int) -> World:
	var base := GameData.load_default()
	var bal := base.balance.duplicate(true)
	bal["spawn"]["pack_grow"]["from_lv"] = from_lv
	var w := World.new(GameData.from_dicts(bal, base.input), 5)
	w.spawn_enabled = true
	w.player.set_level(lv, 0.0)
	w.load_map(map_id)
	return w


func _sizes(w: World) -> Array:
	return w._pack_specs.keys().map(func(pi: int) -> int: return (w._packs[pi] as Array).size())


## 무리는 커지고 수는 준다. 더 세운 적은 몫이 줄어, 다 쓰러뜨려 얻는 것은 그대로다.
func test_packs_grow_and_worth_stays() -> void:
	var a := _world("ash_05", 12, 999)
	var b := _world("ash_05", 12, 8)
	var worth := func(w: World) -> float: return w.enemies.reduce(func(s: float, e: Enemy) -> float: return s + e.share, 0.0)
	check(absf(worth.call(a) - worth.call(b)) <= worth.call(a) * 0.05, "몫의 합 %.0f → %.0f" % [worth.call(a), worth.call(b)])
	check(b.enemies.size() > a.enemies.size() * 1.15, "적 %d → %d" % [a.enemies.size(), b.enemies.size()])
	var small := _sizes(a)
	var big := _sizes(b)
	check(big.size() < small.size() * 0.7, "무리 수 %d → %d" % [small.size(), big.size()])
	check(big.filter(func(n: int) -> bool: return n >= 12).size() * 2 > big.size(), "절반 넘게 열두 마리 이상: %s" % [big])
	check(big.max() <= 15, "가장 큰 무리 %d" % big.max())
	for e: Enemy in b.enemies:
		if e.rank != "normal":
			check(e.share == 1.0, "정예·네임드의 몫은 그대로")


## 몫은 경험치와 숨등 빛에 곱한다.
func test_share_scales_reward() -> void:
	var gain := func(share: float) -> Array:
		var w := World.new(GameData.load_default(), 5)
		var e := w.add_enemy("husk", w.player.pos + Vector2(3, 0))
		e.share = share
		w.player.light = 0.0
		e.hp = 0.0
		var x0 := w.player.growth.xp
		w._on_kill(e, Vector2.RIGHT)
		return [w.player.growth.xp - x0, w.player.light]
	var full: Array = gain.call(1.0)
	var half: Array = gain.call(0.5)
	check(full[0] > 0.0 and absf(half[0] * 2.0 - full[0]) < 0.02, "경험치 %s · %s" % [full[0], half[0]])
	check(full[1] > 0.0 and absf(half[1] * 2.0 - full[1]) < 0.02, "빛 %s · %s" % [full[1], half[1]])


## 낮은 레벨로 들어온 주인공에게는 커지지 않는다. 낮은 구역(1막 들판 첫 장)도 그대로.
func test_low_level_keeps_small_packs() -> void:
	var top: int = _sizes(_world("ash_05", 5, 999)).max()   # 표식에 적힌 무리는 원래 크다
	var got: int = _sizes(_world("ash_05", 5, 8)).max()
	check(got <= maxi(top, 8), "레벨 5인데 무리 %d(커지기 전 %d)" % [got, top])
	check(_sizes(_world("ash_01", 12, 8)) == _sizes(_world("ash_01", 12, 999)), "첫 들판은 그대로")


## 한꺼번에 깨어 있는 적은 awake까지. 먼저 덤빈 무리는 언제나 깬다.
func test_awake_total_is_capped() -> void:
	var w := _world("ash_05", 12, 8)
	var ids := w._pack_specs.keys()
	w._grow = {"awake": 5}
	w._count_awake()
	check(w.can_wake(ids[0]), "아무도 안 깼으면 큰 무리라도 깬다")
	w.wake_pack((w._packs[ids[0]] as Array)[0])
	check(not w.can_wake(ids[1]), "합쳐 5마리를 넘으면 다음 무리는 알아채지 않는다")
	check(w.can_wake(ids[0]), "이미 깬 무리는 그대로")
