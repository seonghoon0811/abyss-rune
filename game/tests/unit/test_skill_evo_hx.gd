extends "res://tests/unit/skill_evo_base.gd"
## 쌍석궁(hx) 진화 48·룬 변화 60 — 줄이 다 들어왔나 · 줄마다 써 보기 · 저장된 원래 합(g1.3.353에 test_skill_evo에서 나눔).


func _sets() -> Array:
	return _sets_of(["hx"])


## 뇌관(연쇄 뇌관)은 밟아야 터지는데 과녁은 서 있음 → 뒤로 뛰며 놓는 길(0.9·7.5·14m 뒤)에도 과녁 하나씩.
func _targets(w: World, n_ring := 8) -> Array[Enemy]:
	var out := super(w, n_ring)
	var p := w.player.pos
	for x: float in [-1.0, -7.5, -14.0]:
		out.append(_dummy(w, p + Vector2(x, 0.8)))
	return out


func test_hx_rows() -> void:
	var n: Array = _check_rows(_sets())
	check(_sets().size() == 1 and int(n[0]) == 48 and int(n[1]) == 60, "쌍석궁: 진화 48줄 · 룬 변화 60줄(%d · %d)" % [n[0], n[1]])


func test_hx_every_evolution_casts() -> void:
	_cast_every_evo(_sets())


func test_hx_every_rune_change_casts() -> void:
	_cast_every_fam(_sets())


func test_hx_sum0_matches_current_base() -> void:
	_check_sum0(_sets())


## 성좌 난사 a(g1.3.353): 별을 박는 빛 살 열여덟이 별 자리를 지나가도 별을 안 터뜨림 — 전엔 탄이 no_pop을 안 받아 별이 다 터졌음(봇 네 배).
func test_hx_geomijul_bolts_dont_pop_stars() -> void:
	var w := _world("hunter", "hx")
	_form(w, "geomijul", "a")
	var p := w.player.pos
	_dummy(w, p + Vector2(3, 0))
	var evs := _run(w, _cmd(p + Vector2(3, 0), &"skill_w"), 2.0)
	var pops := _of(evs, &"star_pop").size()
	check(_skill_hits(evs) > 0 and pops == 0, "성좌 난사 a: 맞힘 %d, 빛 살이 터뜨린 별 %d(0이어야)" % [_skill_hits(evs), pops])
	World.release_made()


## 유령 보법 a: 잔상마다 아직 안 겨눈 적부터 돌아가며 쏨 — 둘레 세 적이 모두 맞음(전엔 가장 가까운 적만).
func test_hx_jaengeoleum_ghosts_spread() -> void:
	var w := _world("hunter", "hx")
	_form(w, "jaengeoleum", "a")
	var p := w.player.pos
	var es: Array[Enemy] = [_dummy(w, p + Vector2(4.5, 0)), _dummy(w, p + Vector2(0, 5.0)), _dummy(w, p + Vector2(-5.5, 0))]
	var evs := _run(w, _cmd(p, &"skill_w"), 4.0)
	var hit_ids := {}
	for e in _of(evs, &"hit"):
		if e["skill"] == &"skill_w":
			hit_ids[e["id"]] = true
	var n := 0
	for e in es:
		if hit_ids.has(e.id):
			n += 1
	check(n == 3, "유령 보법 a: 둘레 세 적 가운데 맞은 적 %d(셋이어야)" % n)
	World.release_made()


## 작열 유탄 a2: 함께 튀는 유탄끼리는 서로 안 터뜨림(쏘아 맞혀 터진 유탄만 옮겨 붙음) — 전엔 첫 튐에서 모두 터져 6m 적엔 0.2배.
func test_hx_bulttong_chain_only_from_pop() -> void:
	var w := _world("hunter", "hx")
	_form(w, "bulttong", "a2")
	var p := w.player.pos
	_dummy(w, p + Vector2(6, 0))
	var evs := _run(w, _cmd(p + Vector2(6, 0), &"skill_w"), 3.0)
	var hops := _of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return e["sub"] == "grenade_hop").size()
	check(_of(evs, &"grenade_chain").is_empty() and hops == 18, "작열 유탄 a2: 옮겨 붙음 %d(0) · 튐 %d(여섯 × 셋)" % [
		_of(evs, &"grenade_chain").size(), hops])
	World.release_made()


## 룬 과충전포 a2: 지나간 자리가 줄기 전체로 뒤늦게 터짐 — 2m 앞 적도 맞음(전엔 줄기 0.6배 자리 한 점).
## b2: 다 뿜은 뒤 줄기 위 커서 거리에서 터짐(7m 커서 → 7m 안팎, 30m 커서 → 줄기 끝 18m까지).
func test_hx_jangdaebi_sweep_line_and_far_at_cursor() -> void:
	var w := _world("hunter", "hx")
	_form(w, "jangdaebi", "a2")
	var p := w.player.pos
	_dummy(w, p + Vector2(2, 0))
	var evs := _run(w, _cmd(p + Vector2(8, 0), &"skill_w"), 4.0)
	var sw := _of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return e["sub"] == "sweep_pop")
	var sw_hit := sw.filter(func(e: Dictionary) -> bool: return int(e["hits"]) > 0).size()
	check(sw.size() == 10 and sw_hit >= 5, "룬 과충전포 a2: 지나간 자리 터짐 %d(줄기 둘 × 다섯) · 2m 적이 맞은 터짐 %d" % [sw.size(), sw_hit])
	World.release_made()
	for c: Array in [[7.0, 6.0, 8.0], [30.0, 16.0, 19.0]]:
		var w2 := _world("hunter", "hx")
		_form(w2, "jangdaebi", "b2")
		var p2 := w2.player.pos
		var ev2 := _run(w2, _cmd(p2 + Vector2(float(c[0]), 0), &"skill_w"), 4.0)
		var far := _of(ev2, &"delayed_strike").filter(func(e: Dictionary) -> bool: return e["sub"] == "overload")
		var d := (far[0]["pos"] as Vector2).distance_to(p2) if far.size() == 1 else -1.0
		check(d >= float(c[1]) and d <= float(c[2]), "룬 과충전포 b2: 커서 %.0fm → 터진 자리 %.1fm" % [c[0], d])
	World.release_made()
