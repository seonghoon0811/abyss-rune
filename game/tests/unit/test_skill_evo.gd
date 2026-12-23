extends TestCase
## 기술 진화 72줄·룬 변화 90줄(g1.3.195, 시트 02 「기술_진화」·「기술_룬변화」 → tools/skills/evo_import.py → balance arts.*.evo·fam)이
## 게임에서 실제로 도는지: 줄마다 써 보기(오류 없이 맞힘) · 한 대 배 = 시트 셈 · 기술마다 진화가 바꾸는 것(처형·얼음·다시 내닫기·
## 맞힌 만큼 늘어남·끝 내리찍기·퍼지는 고리·성벽·머무는 칼·매가 내린다·이어 터지는 덫·룬빛 돌려받기·맴도는 불기둥) ·
## 룬 변화 효과(옮겨붙는 불·얼음 깨짐·번개 튐·장판 안 얼음·늦은 한 번 더).

const CLASSES := ["berserker", "hunter", "mage"]
const KEYS := ["a", "b", "a2", "b2"]
const FAMS := ["ember", "blade", "frost", "bolt", "shadow"]


var _data := {}   ## 직업·무기 → 데이터. 아래 수백 번 써 보기가 판마다 지도를 다 다시 읽어 메모리 12GB를 넘겼다


func _world(cid := "berserker", wid := "") -> World:
	var key := cid + "/" + wid
	if not _data.has(key):
		var fresh := default_data()
		fresh.class_id = cid
		_data[key] = fresh
	var d: GameData = _data[key]
	var w := World.new(d, 1, "test_open")
	if wid != "":
		w.set_weapon(wid)   # 새 무기(검과 방패 등)의 기술
	w.player.rune_regen = 0.0
	w.player.rune = w.player.rune_max
	return w


## 직업마다 쥘 수 있는 무기 [직업, 무기(""= 첫 무기)] — 새 무기 아홉의 진화·룬 변화도 같은 시험을 받는다(g1.3.326).
func _sets() -> Array:
	var out: Array = []
	var d := default_data()
	for cid: String in CLASSES:
		out.append([cid, ""])
		for wid: String in d.kits(cid):
			if wid != d.default_weapon(cid):
				out.append([cid, wid])
	return out


func _cmd(cursor: Vector2, key: StringName = &"") -> PlayerCmd:
	var c := PlayerCmd.new()
	c.cursor = cursor
	if key != &"":
		c.presses[key] = true
	return c


func _run(w: World, cmd: PlayerCmd, seconds: float) -> Array[Dictionary]:
	var evs: Array[Dictionary] = []
	for i in int(seconds / w.dt):
		w.step(cmd)
		cmd.clear_presses()
		for e in w.events.drain():
			evs.append(e)
	return evs


func _dummy(w: World, at: Vector2, hp := 50000.0) -> Enemy:
	var e := w.add_enemy("dummy", at)
	e.aggro = 0.0
	e.hp_max = hp
	e.hp = hp
	return e


func _of(evs: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in evs:
		if e["kind"] == kind:
			out.append(e)
	return out


func _stone(kind: String, val: float) -> Dictionary:
	return {"id": "t_" + kind, "kind": "rune_mod", "mod": kind, "val": val, "lv": 40}


## 기술을 W에 끼우고 진화 key(a·b = 랭크 3, a2·b2 = 랭크 5)와 돌을 입힌다.
func _form(w: World, id: String, key: String, stones := []) -> void:
	var g := w.player.growth
	w.player.equip_skill(&"skill_w", id)
	if key != "":
		g.evo[id] = key.substr(0, 1)
		if key.length() == 1:
			g.set_open_all(false)
			var def: Dictionary = w.player.skills[&"skill_w"]
			g.level = maxi(40, int(def.get("lv", 1)))   # 전직 둘째 기술(g1.3.289)은 레벨 45 + 그 갈래로 전직한 뒤
			g.path = str(def.get("path", ""))
			g.learned[id] = 3
	g.mods[id] = stones
	w.player.rebuild_skills()


## 앞줄 넷 + 둘레 여덟(써 보기 과녁).
func _targets(w: World, n_ring := 8) -> Array[Enemy]:
	var p := w.player.pos
	var out: Array[Enemy] = []
	for i in 4:
		out.append(_dummy(w, p + Vector2(2.5 + i * 2.6, (i % 2) * 0.5)))
	for i in n_ring:
		out.append(_dummy(w, p + Vector2.RIGHT.rotated(TAU * i / n_ring + 0.3) * 3.0))
	for e in out:
		e.add_wound(5, 10, 6.0)   # 쌍도끼: 상처 난 적만 치는 기술(상흔 개화·마지막 황혼)도 써 볼 수 있게(다른 무기는 상처를 안 씀)
	return out


func _skill_hits(evs: Array[Dictionary]) -> int:
	return _of(evs, &"hit").filter(func(e: Dictionary) -> bool: return e["skill"] == &"skill_w").size()


func _arts(cid: String, wid := "") -> Dictionary:
	var out := {}
	var d := default_data()
	d.class_id = cid
	d.weapon_id = wid
	var pool := d.skill_pool(cid)
	for id: String in pool:
		if (pool[id] as Dictionary).has("evo"):
			out[id] = pool[id]
	return out


# ------------------------------------------------------------------ 자료

func test_rows_loaded_from_sheet() -> void:
	var n_evo := 0
	var n_fam := 0
	for cw: Array in _sets():
		var cid := str(cw[0])
		var arts := _arts(cid, str(cw[1]))
		for id: String in arts:
			var a: Dictionary = arts[id]
			for k: String in KEYS:
				var e: Dictionary = (a["evo"] as Dictionary).get(k, {})
				check(e.has("name") and e.has("hit_k") and int(e.get("rank", 0)) == (3 if k.length() == 1 else 5),
					"%s.%s %s: 이름·한 대 배·랭크" % [cid, id, k])
				var want := float(e["mul"]) * float(e["sum0"]) / float(e["sum1"])
				check(absf(float(e["hit_k"]) - want) < 0.002, "%s.%s %s: 한 대 배 = 시트 피해 × 원래 합 ÷ 새 합" % [cid, id, k])
				n_evo += 1
			for f: String in FAMS:
				var r: Dictionary = (a["fam"] as Dictionary).get(f, {})
				check(r.has("eff") and r.has("when") and r.has("v"), "%s.%s %s: 룬 변화 줄" % [cid, id, f])
				n_fam += 1
	check(n_evo == 288 and n_fam == 360, "진화 288줄 · 룬 변화 360줄(첫 무기 셋 12씩 + 검과 방패·양손도끼·쌍도끼 12씩, 전직 넷 포함)(%d · %d)" % [n_evo, n_fam])
	var mods: Dictionary = default_data().balance["mods"]
	check(mods.has("blade") and str(mods["blade"]["group"]) == "elem" and int(mods["blade"]["from_lv"]) == 7,
		"칼날 돌(시트 03 룬변형 19행) 17번째")


## 줄마다 써 보기: 진화 72줄 모두 오류 없이 맞히고, 입힌 한 대 배가 그 줄 값.
func test_every_evolution_casts() -> void:
	for cw: Array in _sets():
		var cid := str(cw[0])
		for id: String in _arts(cid, str(cw[1])):
			for k: String in KEYS:
				var w := _world(cid, str(cw[1]))
				_targets(w)
				_form(w, id, k)
				var sd: Dictionary = w.player.skills[&"skill_w"]
				var row: Dictionary = sd["evo"][k]
				check(absf(float(sd["dmg_k"]) - float(row["hit_k"])) < 1e-4 and sd["evo_name"] == row["name"],
					"%s.%s %s %s: 입힌 정의" % [cid, id, k, row["name"]])
				var evs := _run(w, _cmd(w.player.pos + Vector2(6.0, 0.0), &"skill_w"), _cast_t(sd))
				check(_skill_hits(evs) > 0, "%s.%s %s %s: 써서 맞힘(%d)" % [cid, id, k, row["name"], _skill_hits(evs)])
				World.release_made()   # 판 하나에 ~23MB — 줄이 240을 넘어 파일 끝까지 쥐고 있으면 메모리 한도를 넘음(g1.3.328)


## 룬 변화 90줄 모두: 그 계열 돌을 끼워 써 보면 오류 없이 맞힌다.
func test_every_rune_change_casts() -> void:
	var mid := {"ember": 0.15, "blade": 0.2, "frost": 0.2, "bolt": 0.22, "shadow": 0.08}
	for cw: Array in _sets():
		var cid := str(cw[0])
		for id: String in _arts(cid, str(cw[1])):
			for f: String in FAMS:
				var w := _world(cid, str(cw[1]))
				_targets(w)
				_form(w, id, "", [_stone(f, float(mid[f]))])
				var fr: Dictionary = w.player.skills[&"skill_w"]["fam_row"]
				check(str(fr.get("fam", "")) == f, "%s.%s %s: 룬 변화 줄 켜짐" % [cid, id, f])
				var evs := _run(w, _cmd(w.player.pos + Vector2(6.0, 0.0), &"skill_w"), _cast_t(w.player.skills[&"skill_w"]))
				check(_skill_hits(evs) > 0, "%s.%s %s %s: 써서 맞힘" % [cid, id, f, fr.get("name", "")])
				World.release_made()


## 써 보는 시간: 4초, 줄이 끝에 튕기는 기술(하늘을 매는 시위)은 줄이 풀릴 때까지, 만월 강림은 달이 내려앉을 때까지.
func _cast_t(sd: Dictionary) -> float:
	var t := 4.0
	for s: Dictionary in sd.get("strikes", []):
		if s.get("strings") is Dictionary:
			t = maxf(t, float(s.get("t", 0.5)) + float(s.get("time", 4.0)) + 0.4)
		if str(s.get("kind", "")) == "full_moon":   # 만월 강림: 달이 끝에 내려앉아야 크게 침(문자가 없으면 그 전엔 기둥 없음)
			t = maxf(t, float(s.get("t", 0.5)) + float(s.get("time", 8.0)) + 0.6)
	return t


# ------------------------------------------------------------------ 진화가 바꾸는 것

func test_execute_doubles_low_hp() -> void:
	var w := _world()
	var p := w.player.pos
	var full := _dummy(w, p + Vector2(2.0, 0.8))
	var low := _dummy(w, p + Vector2(2.0, -0.8))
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


func test_recast_dash() -> void:
	var w := _world()
	var p := w.player.pos
	_form(w, "chidaleum", "b")
	var r0 := w.player.rune
	_run(w, _cmd(p + Vector2(8.0, 0.0), &"skill_w"), 1.3)
	var r1 := w.player.rune
	check(r1 < r0 and w.player.recast_ready(&"skill_w"), "다시 내닫기: 처음엔 룬빛을 쓰고 3초 안 한 번 더 기다림")
	_run(w, _cmd(w.player.pos + Vector2(8.0, 0.0), &"skill_w"), 1.3)
	check(w.player.cast_n == 2 and absf(w.player.rune - r1) < 0.01, "두 번째는 룬빛 없이")
	check(float(w.player.skill_cd[&"skill_w"]) > 1.0 and not w.player.recast_ready(&"skill_w"), "다 쓰면 재사용 대기 시작")
	# b2: 세 번째는 뛰어올라 내리찍기
	w = _world()
	p = w.player.pos
	_dummy(w, p + Vector2(20.0, 0.0))
	_form(w, "chidaleum", "b2")
	for j in 3:
		_run(w, _cmd(w.player.pos + Vector2(7.0, 0.0), &"skill_w"), 1.1)
	check(w.player.cast_n == 3 and w.player.cast_final == true, "세 번의 돌격: 셋째가 마지막(도약)")
	_run(w, _cmd(w.player.pos, &""), 0.3)
	check(w.player.skills[&"skill_w"].has("dash"), "마지막 뒤엔 원래 꼴로")


## 질풍 연사「몰이비」 진화(g1.3.294): 걷는 질풍 열여섯 발 · 한곳에 꽂는 질풍 모두 한 적에게 · 마지막 살 맞힌 적마다 용오름.
func test_sonagi_evolutions() -> void:
	var w := _world("hunter")
	var p := w.player.pos
	_form(w, "sonagi", "a2")
	var evs := _run(w, _cmd(p + Vector2(10.0, 0.0), &"skill_w"), 2.6)
	var shots := _of(evs, &"proj_fire").filter(func(e: Dictionary) -> bool: return e["skey"] == &"skill_w").size()
	check(shots == 16, "걷는 질풍: 열여섯 발(%d)" % shots)
	w = _world("hunter")
	p = w.player.pos
	var tg := _dummy(w, p + Vector2(7.0, 4.0))
	_dummy(w, p + Vector2(9.0, -3.0))
	_form(w, "sonagi", "b")
	evs = _run(w, _cmd(tg.pos, &"skill_w"), 2.4)
	var on_tg := _of(evs, &"hit").filter(func(e: Dictionary) -> bool: return e["id"] == tg.id).size()
	check(on_tg == 10, "한곳에 꽂는 질풍: 열 발이 모두 커서 곁 적에게(%d)" % on_tg)
	w = _world("hunter")
	p = w.player.pos
	for i in 3:
		_dummy(w, p + Vector2(5.0 + 2.0 * i, 0.0))
	_form(w, "sonagi", "b2")
	evs = _run(w, _cmd(p + Vector2(10.0, 0.0), &"skill_w"), 2.4)
	check(_of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return e["sub"] == "spout").size() == 1,
		"마지막 살: 창이 처음 맞힌 자리에서 용오름 한 번(적마다 터지면 뭉친 무리에 여섯 번 겹쳐 8배, g1.3.302)")


func test_spin_end_slam_and_orbit() -> void:
	var w := _world()
	var p := w.player.pos
	_targets(w)
	_form(w, "hoeri", "b2")
	var evs := _run(w, _cmd(p, &"skill_w"), 3.2)
	check(_of(evs, &"skill_strike").filter(func(e: Dictionary) -> bool: return bool(e.get("spin_end", false))).size() == 1,
		"폭풍의 눈: 다 돌고 한 번 내리찍음")
	w = _world()
	p = w.player.pos
	_targets(w)
	_form(w, "hoeri", "a2")
	evs = _run(w, _cmd(p, &"skill_w"), 3.2)
	check(_of(evs, &"orbit_on").size() == 1, "잿불 태풍: 불기둥 넷이 몸 둘레를 돎")
	check(_of(evs, &"proj_fire").filter(func(e: Dictionary) -> bool: return e["style"] == "fire_pillar").size() == 4, "끝에 바깥으로 흩어짐")


func test_ring_wall_hold_drop() -> void:
	var w := _world()
	var p := w.player.pos
	var far := _dummy(w, p + Vector2(9.5, 0.0))
	_form(w, "gareum", "a2")
	var evs := _run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 2.2)
	check(_of(evs, &"hit").filter(func(e: Dictionary) -> bool: return e["id"] == far.id).size() == 1, "보름달: 빛 테가 9.5m 적을 한 번 침")
	w = _world()
	p = w.player.pos
	_form(w, "neoseol", "a2")
	evs = _run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 4.5)
	check(_of(evs, &"wall_add").size() == 3, "솟는 산줄기: 갈래 끝마다 바위 셋(%d)" % _of(evs, &"wall_add").size())
	check(_of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return e["sub"] == "wall_fall").size() == 3, "3초 뒤 무너지며 터짐")
	w = _world()
	p = w.player.pos
	_form(w, "paengi", "b")
	evs = _run(w, _cmd(p + Vector2(5.0, 0.0), &"skill_w"), 2.8)
	check(_of(evs, &"proj_grind").size() >= 4 and _of(evs, &"proj_turn").size() == 1, "맴도는 칼: 끝에서 1초 갈아 내고 돌아옴")
	w = _world("hunter")
	p = w.player.pos
	_dummy(w, p + Vector2(8.0, 0.0))
	_form(w, "maenun", "a2")
	evs = _run(w, _cmd(p + Vector2(8.0, 0.0), &"skill_w"), 2.6)
	check(_of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return e["sub"] == "sky_rain").size() == 6, "꿰뚫린 하늘: 지나온 줄에 하늘 살 여섯")


func test_trap_chain_and_kill_rune() -> void:
	var w := _world("hunter")
	var p := w.player.pos
	_form(w, "deot", "a")
	var aim := p + Vector2(6.0, 0.0)
	var evs := _run(w, _cmd(aim, &"skill_w"), 1.2)
	var traps := _of(evs, &"zone_add").filter(func(e: Dictionary) -> bool: return e["skey"] == &"skill_w")
	check(traps.size() == 3, "이어진 진: 문양 셋을 나란히(%d)" % traps.size())
	if traps.is_empty():
		return
	_dummy(w, traps[0]["pos"])
	evs = _run(w, _cmd(aim), 0.6)
	check(_of(evs, &"trap_snap").size() == 3 and _of(evs, &"trap_chain").size() == 2, "하나가 터지면 이어진 덫이 모두 터짐")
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
	_form(w, "sonagi", "b", [_stone("frost", 0.2)])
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


# ------------------------------------------------------------------ 기본 판정 합(tools/skills/evo_import.py strike_sum와 같은 셈)

const WOUND_REF := 5.0   ## 쌍도끼 상처 셈 기준 수(balance kits.da.wounds.ref — evo_import.WOUND_REF)

func _one_sum(s: Dictionary, glyph_burst: float) -> float:
	var sh := str(s.get("shape", "circle"))
	if sh == "proj":
		var m := float(s.get("mul", 1.0))
		var per := m
		var b := int(s.get("bounce", 0))
		if b > 0:
			var bm := float(s.get("bounce_mul", 1.0))
			per = 0.0
			for k in b + 1:
				per += m * pow(bm, k)
		if bool(s.get("back", false)):
			per += float(s.get("back_mul", m))
		var hd: Dictionary = s.get("hold", {})
		if not hd.is_empty():
			per += float(hd.get("mul", 0.0)) * floorf(float(hd["t"]) / float(hd["tick"]) + 1e-6) + float(hd.get("end_mul", 0.0))
		var tp: Dictionary = s.get("then_proj", {})
		if not tp.is_empty():
			per += float(tp.get("mul", 0.0)) + float(tp.get("explode_mul", 0.0))
		if s.get("on_hit_pop") is Dictionary:
			per += float(s["on_hit_pop"]["mul"])
		if s.get("sky_rain") is Dictionary:
			per += float(s["sky_rain"]["mul"])
		var stq: Variant = s.get("star")   # 샛별 터짐(+ 초신성)
		while stq is Dictionary:
			per += float((stq as Dictionary).get("mul", 1.0))
			stq = (stq as Dictionary).get("then")
		if s.get("hop_pop") is Dictionary:
			per += float(s["hop_pop"]["mul"]) * (b + 1)
		var tz: Dictionary = s.get("trail_z", {})
		if not tz.is_empty() and float(tz.get("mul", 0.0)) > 0.0:
			per += float(tz["mul"]) * floorf(float(tz["t"]) / float(tz.get("tick", 0.5)) + 1e-6)
		if s.has("retrace"):
			per *= 1.0 + float(s["retrace"])
		if s.has("rehit"):
			per *= 1.0 + float(s["rehit"])
		if s.has("split_hop"):
			per = m + 2.0 * (per - m)
		if s.get("catch") is Dictionary:
			per += float((s["catch"] as Dictionary).get("mul", 0.0))
		var cnt := float(s.get("count", 1))
		if s.get("seek_spread") is Dictionary:
			var ss: Dictionary = s["seek_spread"]
			cnt = cnt if bool(ss.get("one", false)) else minf(cnt, float(ss.get("max", 3)))
		return per * cnt
	if sh == "zone":
		if s.get("snap") is Dictionary:
			var sp: Dictionary = s["snap"]
			var t0 := float(sp.get("mul", 1.0))
			if sp.get("linger") is Dictionary:
				var lg: Dictionary = sp["linger"]
				t0 += float(lg["mul"]) * floorf(float(lg["t"]) / float(lg["tick"]) + 1e-6)
			if sp.get("then") is Dictionary:
				t0 += float(sp["then"].get("mul", 1.0))
			return t0
		var t := 0.0
		if float(s.get("tick", 0.0)) > 0.0 and float(s.get("mul", 0.0)) > 0.0:
			t += float(s["mul"]) * floorf(minf(float(s["time"]), float(s.get("burn", s["time"]))) / float(s["tick"]) + 1e-6)
		if str(s.get("glyph", "")) != "":
			t += glyph_burst
			var bu: Dictionary = s.get("burst", {})
			if bu.get("spike") is Dictionary:
				t += float(bu["spike"]["mul"])
			if bu.get("ring") is Dictionary:
				t += float(bu["ring"]["mul"])
			if bu.get("pillar") is Dictionary:
				var pl: Dictionary = bu["pillar"]
				t += float(pl["mul"]) * floorf(float(pl["t"]) / float(pl["tick"]) + 1e-6)
		if s.get("link_fire") is Dictionary and not bool((s["link_fire"] as Dictionary).get("ov", false)):
			var lf: Dictionary = s["link_fire"]
			t += float(lf["mul"]) * floorf(minf(float(s["time"]), float(s.get("burn", s["time"]))) / float(lf["tick"]) + 1e-6)
		if s.get("jolt") is Dictionary:
			t += float(s["jolt"]["mul"])
		if s.get("staff") is Dictionary:
			t += _staff_sum(s, s["staff"])
		if s.get("wall") is Dictionary:   # 천벽: 쏟아짐 n번
			t += float(((s["wall"] as Dictionary).get("shatter", {}) as Dictionary).get("mul", 0.0)) * float((s["wall"] as Dictionary).get("n", 3))
		if s.get("posts") is Dictionary:   # 돌기둥 처형장: 기둥마다 깨지며 한 번
			t += float(((s["posts"] as Dictionary).get("shatter", {}) as Dictionary).get("mul", 0.0)) * float(((s["posts"] as Dictionary).get("pts", []) as Array).size())
		if s.get("strings") is Dictionary:   # 하늘을 매는 시위
			var sg: Dictionary = s["strings"]
			t += float(sg["mul"]) * float(sg.get("max", 8))
			if float(sg.get("auto", 0.0)) > 0.0:
				t += float(sg["mul"]) * floorf(float(s["time"]) / float(sg["auto"]) + 1e-6)
			t += float((sg.get("snap", {}) as Dictionary).get("mul", 0.0))
			if sg.get("final") is Dictionary:
				t += float(sg["final"]["mul"])
		var ec: Dictionary = s.get("echo_combo", {})
		if int(ec.get("n_ref", 0)) > 0:   # 쌍도끼 광란의 장단: 평타 n_ref번(큰 울림은 big_every마다)
			var en := int(ec["n_ref"])
			var nb := en / int(ec.get("big_every", 9999))
			t += float(ec["mul"]) * float(en - nb) + float((ec.get("big", {}) as Dictionary).get("mul", 0.0)) * float(nb)
		t += float((s.get("tick_q", {}) as Dictionary).get("per_wound", 0.0)) * WOUND_REF   # 긴 저녁: 틱이 상처를 터뜨림
		if s.get("end_hit") is Dictionary:
			var eh: Dictionary = s["end_hit"]
			t += float(eh["mul"]) * (float(ec.get("n_ref", 1)) if bool(eh.get("per_beat", false)) else 1.0) + float(eh.get("per_wound", 0.0)) * WOUND_REF
			if eh.get("hand") is Dictionary:
				t += float(eh["hand"]["mul"])
		if s.get("end_zone") is Dictionary:
			var ez: Dictionary = s["end_zone"]
			if float(ez.get("tick", 0.0)) > 0.0:
				t += float(ez.get("mul", 0.0)) * floorf(minf(float(ez["time"]), float(ez.get("burn", ez["time"]))) / float(ez["tick"]) + 1e-6)
			if str(ez.get("glyph", "")) != "":
				t += glyph_burst
		if int(s.get("count", 1)) > 1:
			t *= float(s["count"])
		return t
	if sh == "ring_wave":
		return float(s.get("mul", 1.0))
	if sh == "lanterns":
		if s.get("merge") is Dictionary:
			return float(s["merge"].get("mul", 0.0)) + float(s["merge"].get("explode_mul", 0.0))
		var ln := float(s.get("n", 24))
		return float(s["mul"]) * (ln if bool(s.get("one", false)) else minf(ln, float(s.get("max", 8))))
	if sh == "beam":
		var bt := float(s.get("open_mul", 0.0)) + float(s["mul"]) * floorf(float(s["time"]) / float(s["tick"]) + 1e-6)
		if s.get("sun") is Dictionary:
			bt += float(s["sun"].get("mul", 0.0)) + float(s["sun"].get("explode_mul", 0.0))
		return bt
	if sh == "hops":
		var ht := float(s["mul"]) * float(s["n"]) + float((s.get("end", {}) as Dictionary).get("mul", 0.0))
		if s.get("linger") is Dictionary:
			ht += float(s["linger"]["mul"]) * floorf(float(s["linger"]["time"]) / float(s["linger"]["tick"]) + 1e-6)
		if s.get("rain") is Dictionary:
			ht += float(s["rain"]["mul"]) * float(s["n"])
		return ht
	if sh == "sentence":
		var stt := float(s["mul"]) * floorf(float(s["time"]) / float(s["cd"]) + 1e-6) + float((s.get("end", {}) as Dictionary).get("mul", 0.0))
		if s.get("slam") is Dictionary:
			stt += float(s["slam"]["mul"])
		return stt
	if sh == "letters":
		var lt := float(s["wave"]["mul"]) * float((s.get("waves", [1, 1, 1, 1]) as Array).size())
		if s.get("one") is Dictionary:
			return lt + float(s["one"]["mul"])
		var ld: Dictionary = s["letter"]
		return lt + float(ld["mul"]) * minf(float(s["n"]), float(ld.get("cap", 3))) * (2.0 if s.get("again") is Dictionary else 1.0)
	if sh == "storm":   # 멸망의 화살비
		var wv: Dictionary = s.get("wave", {})
		var pl2: Dictionary = s.get("pillars", {})
		var st2 := float(wv.get("mul", 0.0)) * float(wv.get("n", 1)) + float(pl2.get("mul", 0.0)) * float(pl2.get("n", 0))
		if s.get("linger") is Dictionary:
			var lg2: Dictionary = s["linger"]
			st2 += float(lg2["mul"]) * floorf(float(lg2["time"]) / float(lg2["tick"]) + 1e-6)
		if s.get("final") is Dictionary:
			st2 += float(s["final"]["mul"])
		return st2
	if sh == "wake_fires":
		var wm := float(s.get("mul", 3.0))
		if s.get("merge") is Dictionary:
			var mg: Dictionary = s["merge"]
			return wm * (1.0 + float(mg.get("per_fire", 0.35))) + float((mg.get("pop", {}) as Dictionary).get("mul", 0.0))
		var wt := wm * 2.0 + float((s.get("pillar", {}) as Dictionary).get("mul", 0.0))
		if bool(s.get("back", false)):
			wt += float(s.get("back_mul", wm)) * 2.0
		if s.get("scorch") is Dictionary:
			var sc: Dictionary = s["scorch"]
			wt += float(sc.get("mul", 0.0)) * floorf(float(sc["time"]) / float(sc.get("tick", 0.5)) + 1e-6)
		return wt
	var tt := float(s.get("mul", 1.0)) + float(s.get("per_wound", 0.0)) * WOUND_REF   # 쌍도끼 상처 터뜨림(셈 기준 상처 수)
	if s.get("crack") is Dictionary:   # 천 개의 상처: 남긴 상처마다 금이 한 번씩
		tt += float(s["crack"]["mul"]) * float(1 + int(s.get("wound_add", 0)))
	var q: Variant = s.get("then")
	while q is Dictionary:
		tt += float((q as Dictionary).get("mul", 1.0)) + float((q as Dictionary).get("per_wound", 0.0)) * WOUND_REF
		q = (q as Dictionary).get("then")
	return tt


## evo_import.staff_sum 옮김: 탑·달·벼락 문자.
func _staff_sum(z: Dictionary, st: Dictionary) -> float:
	var t := 0.0
	var tm := float(z.get("time", 8.0))
	if st.get("sweep") is Dictionary:
		var sw: Dictionary = st["sweep"]
		if bool(sw.get("aim", false)):
			t += float(sw["mul"]) * floorf(tm / float(sw.get("every", 1.0)) + 1e-6)
		else:
			t += float(sw["mul"]) * float(sw.get("n", 1)) * floorf(tm * float(sw.get("speed", 90.0)) / 360.0 + 1e-6)
	if st.get("echo") is Dictionary:
		t += float(st["echo"]["mul"]) * float(st["echo"].get("max", 6))
	if st.get("pulse") is Dictionary:
		t += float(st["pulse"]["mul"]) * floorf(tm / float(st["pulse"].get("every", 2.0)) + 1e-6)
	if st.get("moon") is Dictionary:
		var mo: Dictionary = st["moon"]
		t += float(mo["mul"]) * float(mo.get("max", 4))
		if float(mo.get("auto", 0.0)) > 0.0:
			t += float(mo["mul"]) * floorf(tm / float(mo["auto"]) + 1e-6)
	if st.get("jolts") is Dictionary:
		var jl: Dictionary = st["jolts"]
		t += float(jl["mul"]) * floorf(minf(tm, float(jl.get("time", tm))) / float(jl["every"]) + 1e-6)
	if st.get("fall") is Dictionary:
		t += float(st["fall"]["mul"])
	if st.get("shards") is Dictionary:
		var sh: Dictionary = st["shards"]
		t += float(sh["mul"]) * minf(float(sh.get("count", 8)), float((sh.get("seek_spread", {}) as Dictionary).get("max", 3)))
	return t


func _strike_sum(d: Dictionary, glyph_burst: float) -> float:
	var st: Array = d.get("strikes", [])
	if str(d.get("shape", "")) == "spin":
		var s0: Dictionary = st[0]
		var ticks := floorf((float(d["time"]) - float(d.get("first", 0.08))) / float(s0.get("gap", d["tick"])) + 1e-6) + 1.0   # gap = 한 적은 gap초마다 한 번
		var tot := ticks * float(s0.get("mul", 1.0))
		for i in range(1, st.size()):
			tot += float((st[i] as Dictionary).get("mul", 1.0))
		return tot
	var t := 0.0
	for s: Dictionary in st:
		if str(s.get("shape", "")) == "zig":   # 꺾어 달린 길: 마디마다 + 번개의 별
			var zn := float((d.get("zig", {}) as Dictionary).get("n", 3))
			t += float(s.get("mul", 1.0)) * zn + float((s.get("star", {}) as Dictionary).get("mul", 0.0)) * maxf(zn - 1.0, 0.0)
			continue
		t += _one_sum(s, glyph_burst)
	return t


## 기본 판정이 바뀌면(밸런스 스레드가 배수를 고치면) 진화 한 대 배도 다시 셈해야 한다 —
## 저장된 sum0 = 지금 기본 판정의 합이 아니면 떨어짐(g1.3.293, 12-23 진화 39줄이 시트 약속과 어긋났던 것).
## 고치는 법: game/에서 python3 tools/skills/evo_import.py
func test_sum0_matches_current_base() -> void:
	var gb := float((default_data().balance["classes"]["mage"] as Dictionary).get("glyph", {}).get("burst_mul", 2.4))
	for cid: String in CLASSES:
		var arts: Dictionary = default_data().balance["classes"][cid]["arts"]
		for id: String in arts:
			if id.begins_with("_") or not (arts[id] is Dictionary) or not (arts[id] as Dictionary).has("evo"):
				continue
			var base: Dictionary = (arts[id] as Dictionary).duplicate(true)
			var now := _strike_sum(base, gb)
			for k: String in KEYS:
				var e: Dictionary = (base["evo"] as Dictionary).get(k, {})
				check(absf(float(e.get("sum0", -1.0)) - now) < 0.01,
					"%s.%s %s: 저장된 원래 합 %.3f = 지금 기본 판정 합 %.3f (다르면 evo_import.py를 다시 돌릴 것)" % [cid, id, k, float(e.get("sum0", -1.0)), now])


## 머무는 탄은 커서 자리에서 멈춰 간다(g1.3.302): 예전엔 늘 사거리 끝(16m)이라 회오리가 겨눈 적을 지나쳐 혼자 돌았다.
func test_lingering_shot_stops_at_cursor() -> void:
	for far: float in [5.0, 9.0]:
		var w := _world("hunter")
		_form(w, "dolgae", "")
		var from := w.player.pos
		var evs := _run(w, _cmd(from + Vector2(far, 0.0), &"skill_w"), 3.0)
		var holds := _of(evs, &"proj_hold")
		check(holds.size() == 1 and absf((holds[0]["pos"] as Vector2).distance_to(from) - far) < 0.8, "돌개가 %.0fm 겨눈 자리에서 멈춤" % far)
