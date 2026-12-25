extends "res://tests/unit/skill_evo_base.gd"
## 기술 진화·룬 변화(g1.3.195, 시트 02 「기술_진화」·「기술_룬변화」 → tools/skills/evo_import.py → balance arts.*.evo·fam) —
## 첫 무기 셋(대검·장궁·지팡이, 진화 144·룬 변화 180)과 진화가 바꾸는 것(처형·얼음·다시 내닫기·맞힌 만큼 늘어남·끝 내리찍기·
## 퍼지는 고리·성벽·머무는 칼·매가 내린다·이어 터지는 덫·룬빛 돌려받기·맴도는 불기둥) · 룬 변화 효과(옮겨붙는 불·얼음 깨짐·번개 튐·
## 장판 안 얼음·늦은 한 번 더). 새 무기 아홉은 test_skill_evo_<무기>(g1.3.353에 나눔 — 공용 칸 skill_evo_base.gd).


func _sets() -> Array:
	return _sets_of(["first"])


# ------------------------------------------------------------------ 자료

func test_rows_loaded_from_sheet() -> void:
	var n: Array = _check_rows(_sets())
	check(int(n[0]) == 144 and int(n[1]) == 180, "첫 무기 셋: 진화 144줄 · 룬 변화 180줄(직업마다 12, 전직 넷 포함)(%d · %d)" % [n[0], n[1]])
	var all: Array = _check_rows(_sets_of(["first"] + _new_weapons()))
	check(int(all[0]) == 336 and int(all[1]) == 420,
		"모두: 진화 336줄 · 룬 변화 420줄(첫 무기 셋 + 검과 방패·양손도끼·쌍도끼·쌍석궁)(%d · %d)" % [all[0], all[1]])
	var mods: Dictionary = default_data().balance["mods"]
	check(mods.has("blade") and str(mods["blade"]["group"]) == "elem" and int(mods["blade"]["from_lv"]) == 7,
		"칼날 돌(시트 03 룬변형 19행) 17번째")


## 진화가 들어간 새 무기(무기별 시험 파일이 있는 것).
func _new_weapons() -> Array:
	return ["sns", "ga", "da", "hx"]


func test_every_evolution_casts() -> void:
	_cast_every_evo(_sets())


func test_sum0_matches_current_base() -> void:
	_check_sum0(_sets())


# ------------------------------------------------------------------ 진화가 바꾸는 것

func test_execute_doubles_low_hp() -> void:
	var w := _world()
	var p := w.player.pos
	var full := _dummy(w, p + Vector2(6.0, 1.2))
	var low := _dummy(w, p + Vector2(6.0, -1.2))
	low.hp = low.hp_max * 0.3
	_form(w, "gareum", "b")
	var evs := _run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 1.2)
	var d_full := 0.0
	var d_low := 0.0
	for e in _of(evs, &"hit"):
		if e["id"] == full.id and not bool(e["crit"]):
			d_full = float(e["dmg"])
		if e["id"] == low.id and not bool(e["crit"]):
			d_low = float(e["dmg"])
	check(d_full > 0.0 and d_low > 0.0 and absf(d_low / d_full - 2.0) < 0.05, "처형: 생명 1/3 아래는 두 배(%.1f / %.1f)" % [d_low, d_full])


func test_freeze_by_rank() -> void:
	var w := _world()
	var p := w.player.pos
	var a := _dummy(w, p + Vector2(5.0, 0.0))
	var b := _dummy(w, p + Vector2(5.0, 2.0))
	b.rank = "elite"
	var c := _dummy(w, p + Vector2(5.0, -2.0))
	c.rank = "boss"
	check(a.freeze(1.0) and absf(a.frozen_t - 1.0) < 1e-4, "보통 적: 1초 꽁꽁")
	check(b.freeze(1.0) and absf(b.frozen_t - 0.5) < 1e-4, "정예: 절반")
	check(not c.freeze(1.0) and c.frozen_t == 0.0 and absf(c.slow_k - 0.2) < 1e-4, "보스: 얼지 않고 20% 느려짐")
	var at := a.pos
	a.knock_v = Vector2(10, 0)
	a.tick(0.1, w)
	check(a.pos == at and a.frozen(), "언 적은 움직이지 않음")


## 세 박자 난무(잿불 난무 b): 누를 때마다 한 동작씩, 셋째는 뛰어올라 내리찍고 그때 재사용 대기가 시작.
func test_recast_three_beats() -> void:
	var w := _world()
	var p := w.player.pos
	_dummy(w, p + Vector2(9.0, 0.0))
	_form(w, "dorikkae", "b")
	var r0 := w.player.rune
	_run(w, _cmd(p + Vector2(8.0, 0.0), &"skill_w"), 0.8)
	var r1 := w.player.rune
	check(r1 < r0 and w.player.recast_ready(&"skill_w"), "첫 박자: 룬빛을 쓰고 다음 박자를 기다림")
	_run(w, _cmd(w.player.pos + Vector2(6.0, 0.0), &"skill_w"), 0.8)
	check(w.player.cast_n == 2 and absf(w.player.rune - r1) < 0.01, "둘째 박자는 룬빛 없이")
	var from := w.player.pos
	var evs := _run(w, _cmd(from + Vector2(4.0, 0.0), &"skill_w"), 1.2)
	check(w.player.cast_n == 3 and w.player.cast_final == true and w.player.pos.distance_to(from) > 2.0, "셋째 박자는 뛰어올라 내리찍기")
	check(_skill_hits(evs) > 0, "내리찍기가 맞음")
	check(float(w.player.skill_cd[&"skill_w"]) > 1.0 and not w.player.recast_ready(&"skill_w"), "다 쓰면 재사용 대기 시작")
	_run(w, _cmd(w.player.pos), 0.3)
	check(w.player.skills[&"skill_w"].has("dash"), "마지막 뒤엔 첫 박자로")


## 꺾어 달리기(성문 돌파 b·b2): 세 번·다섯 번 꺾어 달리며 길 옆 적을 베고, 달리는 동안은 안 맞음.
func test_zigzag_run() -> void:
	for k: String in ["b", "b2"]:
		var w := _world()
		var p := w.player.pos
		_targets(w)
		_form(w, "chidaleum", k)
		var c := _cmd(p + Vector2(12.0, 0.0), &"skill_w")
		var turns := 0
		var last := Vector2.ZERO
		var prev := p
		var safe := false
		for i in int(1.4 / w.dt):
			w.step(c)
			c.clear_presses()
			safe = safe or w.player.iframe_t > 0.0
			var d := w.player.pos - prev
			prev = w.player.pos
			if d.length() < 0.05:
				continue
			if last != Vector2.ZERO and absf(last.angle_to(d)) > deg_to_rad(18.0):   # 첫 마디는 겨눈 쪽으로 곧아 첫 꺾임은 반만 꺾임(g1.3.607)
				turns += 1
			last = d
		var want := 2 if k == "b" else 4
		check(turns == want, "%s: 꺾인 자리 %d곳(%d)" % [k, want, turns])
		check(safe and _skill_hits(w.events.drain()) > 0, "%s: 달리는 동안 안 맞고 길 옆 적을 벰" % k)


## 질풍 연사「몰이비」 진화(g1.3.294): 쫓는 화살비 · 제 빠르기로 달리며 쏟아붓기 · 불붙은 질주는 맞은 자리에서 터짐.
func test_sonagi_evolutions() -> void:
	var w := _world("hunter")
	var p := w.player.pos
	var under := _dummy(w, p + Vector2(8.0, 0.0))
	_form(w, "sonagi", "a2")
	var evs := _run(w, _cmd(p + Vector2(8.0, 0.0), &"skill_w"), 5.2)
	var rained := _of(evs, &"hit").filter(func(e: Dictionary) -> bool: return e["id"] == under.id).size()
	check(_forms(evs) == ["rain"] and rained >= 10, "쫓는 화살비: 커서 자리에 비가 한 번 서고 그 아래 적이 여러 번 맞음(%d)" % rained)
	check(_of(evs, &"proj_fire").filter(func(e: Dictionary) -> bool: return e["skey"] == &"skill_w").is_empty(), "원래의 연사는 안 나감")
	for k: String in ["b", "b2"]:
		w = _world("hunter")
		p = w.player.pos
		for i in 3:
			_dummy(w, p + Vector2(9.0, -2.0 + 2.0 * i))
		_form(w, "sonagi", k)
		var c := _cmd(p + Vector2(9.0, 0.0), &"skill_w")
		evs = _run(w, c, 0.1)
		c.cursor = p + Vector2(0.0, 12.0)   # 옆으로 달리면서
		c.move_held = true
		evs.append_array(_run(w, c, 2.8))
		var shots := _of(evs, &"proj_fire").filter(func(e: Dictionary) -> bool: return e["skey"] == &"skill_w").size()
		check(shots == (16 if k == "b" else 18) and w.player.pos.distance_to(p) > 6.0, "%s: 달리며 쏨(%d발, %.1fm)" % [k, shots, w.player.pos.distance_to(p)])
	w = _world("hunter")
	p = w.player.pos
	var hit := _dummy(w, p + Vector2(7.0, 0.0))
	var beside := _dummy(w, p + Vector2(8.6, 0.6))
	_form(w, "sonagi", "b2")
	_run(w, _cmd(p + Vector2(7.0, 0.0), &"skill_w"), 2.9)
	check(hit.hp < hit.hp_max and beside.hp < beside.hp_max, "불붙은 질주: 맞은 자리에서 터져 뒤의 적도 맞음")


func test_gather_ring_and_tornado() -> void:
	var w := _world()
	var p := w.player.pos
	var dmg := []
	for hold: bool in [false, true]:
		w = _world()
		p = w.player.pos
		w.player.crit = 0.0
		var far := _dummy(w, p + Vector2(9.5, 0.0))
		_form(w, "hoeri", "b")
		var c := _cmd(p, &"skill_w")
		if hold:
			c.holds[&"skill_w"] = true
		_run(w, c, 3.4)
		dmg.append(far.hp_max - far.hp)
	check(float(dmg[0]) > 0.0 and float(dmg[1]) > float(dmg[0]) * 1.4, "모아 터뜨리는 불: 9.5m까지 고리가 닿고 오래 모으면 더 셈(%.0f → %.0f)" % dmg)
	w = _world()
	_targets(w)
	_form(w, "hoeri", "b2")
	check(_forms(_run(w, _cmd(w.player.pos, &"skill_w"), 3.2)) == ["ember_sea"], "불바다: 고리 뒤에 불바다가 남음")
	w = _world()
	p = w.player.pos
	_targets(w)
	_form(w, "hoeri", "a2")
	var evs := _run(w, _cmd(p, &"skill_w"), 7.5)
	check(_forms(evs) == ["tornado", "tornado", "tornado"], "불회오리 떼: 떠도는 회오리 셋(%s)" % str(_forms(evs)))
	check(_of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return str(e.get("look", "")) == "twist_pop").size() == 3, "저마다 끝에 한 번씩 터짐")


func test_ring_wall_hold_drop() -> void:
	var w := _world()
	var p := w.player.pos
	var far := _dummy(w, p + Vector2(9.5, 0.0))
	_form(w, "gareum", "a2")
	var evs := _run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 3.2)
	check(_of(evs, &"hit").filter(func(e: Dictionary) -> bool: return e["id"] == far.id).size() >= 2, "마지막 심판: 9.5m 적에게 대검과 마지막 큰 대검이 떨어짐")
	check(w.player.pos.distance_to(p) < 1.0, "단죄의 내닫기는 하지 않음")
	w = _world()
	p = w.player.pos
	_form(w, "neoseol", "a2")
	evs = _run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 1.4)
	var posts := _of(evs, &"zone_add").filter(func(e: Dictionary) -> bool: return e.get("form", "") == "pillars")
	check(posts.size() == 1 and (posts[0]["posts"] as Array).size() == 9, "거석 숲: 돌기둥 아홉")
	var back := _dummy(w, p + Vector2(10.5, 0.0))
	var hp0 := back.hp
	var c := _cmd(p + Vector2(3.0, 0.0))
	c.attack_held = true
	c.stand_held = true
	evs = _run(w, c, 2.5)
	var broken := _of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return e["sub"] == "post_shatter").size()
	check(broken == 9 and back.hp < hp0, "평타로 치면 기둥이 차례로 다 깨지고 파편이 뒤쪽 적을 맞힘(%d)" % broken)
	w = _world()
	p = w.player.pos
	var near := _dummy(w, p + Vector2(3.0, 0.0))
	_form(w, "paengi", "b")
	evs = _run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 7.0)
	check(_forms(evs) == ["orbit"] and _of(evs, &"hit").filter(func(e: Dictionary) -> bool: return e["id"] == near.id).size() >= 12, "몸을 도는 대검: 곁의 적을 6초 동안 벰")
	w = _world("hunter")
	p = w.player.pos
	_dummy(w, p + Vector2(8.0, 0.0))
	_form(w, "maenun", "a2")
	evs = _run(w, _cmd(p + Vector2(8.0, 0.0), &"skill_w"), 3.0)
	var looks := _of(evs, &"delayed_strike").map(func(e: Dictionary) -> String: return str(e.get("look", "")))
	check(looks.count("bomb") == 1 and looks.count("bomb_small") == 6, "줄줄이 터지는 화살: 큰 폭발 하나 뒤 작은 폭발 여섯(%s)" % str(looks))


## 터지며 튕기는 대검(선회검 a2)·다섯 발의 심판(하늘눈의 일격 b2): 맞을 때마다 터지고도 사라지지 않음(첫 적에게서 터지고 끝나던 것을 고침).
func test_bursts_keep_going() -> void:
	var w := _world()
	var p := w.player.pos
	var row: Array[Enemy] = []
	for i in 6:
		row.append(_dummy(w, p + Vector2(4.0 + 4.0 * i, 0.0)))
	_form(w, "paengi", "a2")
	var evs := _run(w, _cmd(row[0].pos, &"skill_w"), 3.0)
	check(_of(evs, &"proj_bounce").size() == 5 and _of(evs, &"proj_burst").size() == 6, "대검: 여섯 적에게 튕기며 저마다 터짐(%d · %d)" % [_of(evs, &"proj_bounce").size(), _of(evs, &"proj_burst").size()])
	w = _world("hunter")
	p = w.player.pos
	for i in 3:
		_dummy(w, p + Vector2(6.0 + 5.0 * i, 0.0))
	_form(w, "maenun", "b2")
	for i in 5:
		evs = _run(w, _cmd(p + Vector2(6.0, 0.0), &"skill_w"), 0.85 if i < 4 else 1.6)
	check(_of(evs, &"proj_burst").size() >= 3, "마지막 발: 꿰뚫은 셋에게서 모두 터짐(%d)" % _of(evs, &"proj_burst").size())


func test_net_traps_and_kill_rune() -> void:
	var w := _world("hunter")
	var p := w.player.pos
	var aim := p + Vector2(6.0, 0.0)
	var one := _dummy(w, aim + Vector2(-1.0, 0.0))
	var two := _dummy(w, aim + Vector2(2.5, 2.5))
	w.player.crit = 0.0
	_form(w, "deot", "a")
	_run(w, _cmd(aim, &"skill_w"), 1.0)
	var h2 := two.hp
	var h1 := one.hp
	var shot := _cmd(one.pos)
	shot.attack_held = true
	var evs := _run(w, shot, 1.5)
	check(h1 - one.hp > h2 - two.hp and h2 - two.hp > (h1 - one.hp) * 0.3 and _of(evs, &"net_spread").size() >= 1, "아픔을 나누는 그물: 하나를 때리면 나머지도 함께 입음(%.0f · %.0f)" % [h1 - one.hp, h2 - two.hp])
	w = _world("hunter")
	p = w.player.pos
	_dummy(w, p + Vector2(7.0, 4.0))
	_dummy(w, p + Vector2(7.0, -4.0))
	_form(w, "deot", "b")
	evs = _run(w, _cmd(p + Vector2(4.0, 0.0), &"skill_w"), 3.0)
	check(_of(evs, &"trap_snap").size() == 2, "찾아가는 덫: 매듭 둘이 기어가 터짐(%d)" % _of(evs, &"trap_snap").size())
	w = _world()
	p = w.player.pos
	_dummy(w, p + Vector2(2.0, 0.0), 5.0)
	_form(w, "gareum", "b2")
	w.player.rune = 30.0
	evs = _run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 1.3)
	check(_of(evs, &"rune_refund").size() == 1 and w.player.rune > 30.0 - 18.0 + 9.0, "마지막 선고: 쓰러뜨리면 룬빛 10을 돌려받음")


# ------------------------------------------------------------------ 룬 변화 효과

func test_rune_change_effects() -> void:
	# 서릿발 베기(가름 서리 — 마지막 = 벤 적이 얼고, 언 적을 쓰러뜨리면 얼음이 튐)
	var w := _world()
	var p := w.player.pos
	var a := _dummy(w, p + Vector2(2.0, 0.0))
	_form(w, "gareum", "", [_stone("frost", 0.2)])
	_run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 0.7)
	check(a.frozen() and a.shatter_amt > 0.0, "서릿발 베기: 벤 적이 얾")
	var nb := _dummy(w, a.pos + Vector2(0.0, 1.5))
	var h0 := nb.hp
	a.hp = 1.0
	var evs := _run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 0.1)
	w.hit_enemy(a, 1.0, 0.0, Vector2.RIGHT, "combo", &"")
	evs = _run(w, _cmd(p), 0.1)
	check(nb.hp < h0, "언 적이 쓰러지면 얼음이 둘레로 튐")
	# 옮겨붙는 불(회리 잿불)
	w = _world()
	p = w.player.pos
	var t1 := _dummy(w, p + Vector2(2.6, 0.0), 40.0)
	var t2 := _dummy(w, p + Vector2(3.2, 2.9))
	_form(w, "hoeri", "", [_stone("ember", 0.2)])
	_run(w, _cmd(p, &"skill_w"), 0.5)
	check(t1.burn_t > 0.0 and t1.burn_spread > 0.0, "옮겨붙는 불: 돌며 태움")
	t1.hp = 1.0
	_run(w, _cmd(p), 1.0)
	check(t1.state == Enemy.State.DEAD and t2.burn_t > 0.0, "타다 쓰러지면 3m 안 적에게 불이 옮음")
	# 도리깨 번개: 두 번 칠 때마다 옆 적에게
	w = _world()
	p = w.player.pos
	_dummy(w, p + Vector2(2.0, 0.0))
	_dummy(w, p + Vector2(2.0, 3.6))
	_form(w, "dorikkae", "", [_stone("bolt", 0.2)])
	evs = _run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 1.5)
	check(_of(evs, &"skill_link").filter(func(e: Dictionary) -> bool: return e["how"] == "bolt").size() >= 2, "마른번개: 번개가 옆 적에게 튐")
	# 소나기 서리: 맞을수록 느려지다 여덟째에 언다
	w = _world("hunter")
	p = w.player.pos
	var s1 := _dummy(w, p + Vector2(6.0, 0.0))
	_form(w, "sonagi", "", [_stone("frost", 0.2)])
	_run(w, _cmd(p + Vector2(6.0, 0.0), &"skill_w"), 0.75)
	check(s1.slow_t > 0.0 and not s1.frozen(), "진눈깨비: 맞을수록 느려짐")
	_run(w, _cmd(p + Vector2(6.0, 0.0)), 0.7)
	check(s1.frozen() or s1.frozen_t > 0.0, "여덟째에 얾")
	# 봉화 서리: 3초 머물면 언다
	w = _world("hunter")
	p = w.player.pos
	var f1 := _dummy(w, p + Vector2(8.0, 0.0))
	_form(w, "hwae", "", [_stone("frost", 0.2)])
	_run(w, _cmd(p + Vector2(8.0, 0.0), &"skill_w"), 3.8)
	check(f1.frozen(), "서릿빛 봉화: 안에서 3초 머문 적이 얾")
	# 가름 그림자: 2초 뒤 제 그림자에 한 번 더
	w = _world()
	p = w.player.pos
	var g1 := _dummy(w, p + Vector2(2.0, 0.0))
	_form(w, "gareum", "", [_stone("shadow", 0.08)])
	evs = _run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 2.8)
	check(_of(evs, &"hit").filter(func(e: Dictionary) -> bool: return e["id"] == g1.id and str(e.get("rider", "")) == "shadow").size() == 1,
		"숨은 칼: 2초 뒤 한 번 더 베임")
	# 칼날 돌 기본: 반 박자 뒤 다시 베기
	w = _world()
	p = w.player.pos
	var b1 := _dummy(w, p + Vector2(2.0, 0.0))
	_form(w, "neoseol", "", [_stone("frost", 0.2), _stone("blade", 0.2)])
	evs = _run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 1.4)
	check(_of(evs, &"hit").filter(func(e: Dictionary) -> bool: return e["id"] == b1.id and str(e.get("rider", "")) == "blade").size() > 0,
		"칼날 돌(둘째·다른 계열): 기본 효과 다시 베기만 붙음")


## 머무는 탄은 커서 자리에서 멈춰 간다(g1.3.302): 예전엔 늘 사거리 끝(16m)이라 회오리가 겨눈 적을 지나쳐 혼자 돌았다.
func test_lingering_shot_stops_at_cursor() -> void:
	for far: float in [5.0, 9.0]:
		var w := _world("hunter")
		_form(w, "dolgae", "")
		var from := w.player.pos
		var evs := _run(w, _cmd(from + Vector2(far, 0.0), &"skill_w"), 3.0)
		var holds := _of(evs, &"proj_hold")
		check(holds.size() == 1 and absf((holds[0]["pos"] as Vector2).distance_to(from) - far) < 0.8, "돌개가 %.0fm 겨눈 자리에서 멈춤" % far)
