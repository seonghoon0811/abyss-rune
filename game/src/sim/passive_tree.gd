class_name PassiveTree
extends RefCounted
## 패시브 나무가 싸움에서 하는 일(12-23 성훈 님 카드 「A 패시브 나무 하나」, 시트 03 패시브_나무·패시브_규칙, balance passive).
## 점수·고른 칸은 Growth(tree_pts·tree_node)가 가지고, 1점 몫 가운데 생명·룬빛·치명·회피 대기·기술 넓이는 Player가 읽는다.
## 여기 있는 것:
##  - 피해 자리(dmg_k): 힘 길 1점마다 +0.5% + 피해를 올리는 큰 칸을 한데 더한 뒤 한 번 곱함(무기 숙련과 같은 자리, 장비 룬 줄과는 곱).
##  - 터지는 적 · 큰 폭발 · 연쇄 폭발(힘 4·18·40 가): 쓰러진 적이 제 최대 생명의 몫으로 둘레를 친다. 단 = 고른 터짐 칸의 수.
##  - 몰아 베기(힘 9 가), 휩쓰는 기세(힘 28 가: 적을 쫓는 회오리), 물결(휩쓸기 첫 단·셋째 단: 스킬을 쓸 때 밀려 나감).
##  - 더 튀는 자동 룬(지능 4 가: 자동 룬 피해 + · 맞은 적 둘레 둘에게 같은 세기) · 물드는 자동 룬(지능 18 가: 기술을 쓴 뒤 몇 초 동안
##    자동 룬이 그 기술의 색으로 터짐). 빠른 맺음(28 가)·세 번째는 두 번(40 가)은 Player·World가 기술을 쓸 때.
## 큰 칸이 만든 피해(node_src가 빈 칸이 아님)는 다른 큰 칸을 켜지 않는다. 연쇄 폭발 하나만 예외(시트 no_chain).

var w: World
var cfg: Dictionary
## 지금 큰 칸이 주는 피해의 이름("burst" …). 이 동안 쓰러진 적은 다른 큰 칸을 켜지 않는다.
var node_src := ""
var _q: Array[Dictionary] = []      ## 늦게 터질 것 {t, pos, hp, chain, from}
var _chain_at: Array[float] = []    ## 연쇄로 터진 시각(1초 창 — chain_per_s)
var _fx_at: Array[float] = []       ## 그린 터짐 시각(burst_fx_t 창 — burst_fx개까지)
var _kills_at: Array[float] = []    ## 휩쓰는 기세: 최근 1초의 처치 시각
var _crowd: Dictionary = {}         ## 몰아 베기 센 값: 적 id(-1 = 나) → [센 시각, 마리 수]
var bursts := 0                     ## 이 판에서 터진 수(시험·봇)
var _jump_at := {}                  ## 더 튀는 자동 룬: 자동 룬 key → 마지막으로 튄 시각(같은 자동 룬은 auto_gap초에 한 번)
var _color_at := {}                 ## 물드는 자동 룬: 자동 룬 key → 마지막으로 물들어 터진 시각
var _cast_seen := -1                ## 마지막으로 본 Player.cast_n(기술을 쓴 순간 찾기)
var skill_t := -99.0                ## 마지막으로 기술을 쓴 시각(World.time) — 물드는 자동 룬
var skill_key: StringName = &""     ## 그 기술의 칸
var _free_ready := 0.0              ## 멈추지 않는 칼(민첩 40 가): 다시 켜질 수 있는 시각(cd초)
var arcs := 0                       ## 튄 치명타 수(시험·봇)
var _feast_n := 0                   ## 싸워서 낫기(체력 4 가): 지난 회복 뒤 처치 수
var _hit_seen := 0                  ## 되미는 힘(체력 9 가): 마지막으로 본 Player.hit_taken_n
var _push_ready := 0.0              ## 되미는 힘이 다시 켜질 수 있는 시각
var _near_t := -99.0                ## 둘러싸여도: 마지막으로 센 시각
var _cheat_seen := 0                ## 꺼지지 않는 숨: 마지막으로 본 Player.cheat_n
var fire_left := 0.0                ## 타오르는 숨등(체력 18 나): 남은 초
var _fire_tick := 0.0
var _shock_cast := -1               ## 땅울림(힘 28 나): 지금 세는 기술 쓰기(Player.cast_n, −1 = 없음)
var _shock_key: StringName = &""
var _shock_hit := {}                ## 그 쓰기에서 적마다 받은 피해(치명 배 뺀 값)
var _shock_at := Vector2.ZERO       ## 그 쓰기가 마지막으로 맞힌 자리
var _shock_q: Array[Dictionary] = []   ## 늦게 울릴 땅 {t, pos, amt, r}
var _echo_key: StringName = &""     ## 되치는 마무리(힘 40 나): 맺음을 뺀 마지막 기술과 그 시각
var _echo_t := -99.0
var _echo_ready := 0.0
var _dash_seen := 0                 ## 스치는 칼바람·지나간 자리의 폭풍(민첩 9·40 나): 마지막으로 본 Player.dash_n
var _dash_open := false             ## 그 회피가 아직 안 끝남(끝나면 지나간 길을 셈)
var _dash_from := Vector2.ZERO
var _storm_ready := 0.0
var _shock_big := false            ## 그 쓰기가 땅울림 몫(룬빛 cost 넘음)
var _shock_zoned := false           ## 그 쓰기가 장판(불·덫·문자)을 남김 — 오래 남는 빛의 끝자리 몫은 안 남긴 기술만
var _spent_seen := 0.0              ## 다 쏟아붓기(지능 40 나): 마지막으로 본 Player.rune_spent · 최근 5초 쓴 룬빛 (시각, 양)
var _spent_log: Array[Vector2] = []
var _rune_prev := 0.0
var _empty_ready := 0.0
var _waves: Array[Dictionary] = []  ## 밀려 나가는 물결 {from, dir, at 앞이 간 거리, nd 값, hit 맞은 적}
var waves := 0                      ## 내보낸 물결 수(시험·봇)
var gales: Array[Dictionary] = []   ## 휩쓰는 기세의 회오리 {id, pos, v, left, tick, nd} — 화면이 pos를 따라 그림
var _gale_n := 0
var _gale_ready := 0.0
var _ccd: Array[Vector2] = []       ## 날 선 손(민첩 18 나): 최근 1초의 (시각, 줄인 초)


func _init(world: World) -> void:
	w = world
	cfg = w.data.balance.get("passive", {})


func _g() -> Growth:
	return w.player.growth


# ------------------------------------------------------------------ 피해 자리

## 내가 주는 피해에 곱하는 나무 몫 = 1 + 힘 길 + 피해 큰 칸(이 적에게 켜진 것 · 자동 룬이면 더 튀는 자동 룬).
func dmg_k(e: Enemy, src := "", key: StringName = &"") -> float:
	var g := _g()
	var k := g.tree_stat("dmg")
	if src == "skill" and bool(w.player.full_cast.get(key, false)):   # 넘치는 룬빛(지능 9 나): 그 기술을 누를 때 룬빛이 가득했음
		k += float(g.tree_node("int.full_light").get("dmg", 0.0))
	var cr := g.tree_node("str.crowd")
	if not cr.is_empty() and crowd_n(e) > int(cr.get("n", 6)):
		k += float(cr.get("dmg", 0.15))
	if src == "auto":
		k += float(g.tree_node("int.auto_jump").get("dmg", 0.0))
	k += w.player.life_power_k()   # 몸이 곧 힘(체력 28 가)
	if e != null:
		var bk := g.tree_node("str.broken")
		if not bk.is_empty() and e.state == Enemy.State.GROGGY:   # 빈틈 노리기(힘 9 나): 무력화가 다 차 멈춘 적
			k += float(bk.get("dmg", 0.25))
		var bg := g.tree_node("str.big_game")
		if not bg.is_empty() and (e.rank == "elite" or e.rank == "named" or e.rank == "boss"):   # 큰 적 사냥(힘 18 나)
			k += float(bg.get("dmg", 0.12))
	var lpw := g.tree_node("vit.lamp_power")
	if not lpw.is_empty() and w.player.light >= w.player.light_cap * float(lpw.get("full", 0.9)):   # 가득한 숨등(체력 40 나): 부으면 바로 꺼짐
		k += float(lpw.get("dmg", 0.2))
	return 1.0 + k


## 몰아 베기의 마릿수: 파수꾼은 내 둘레, 길잡이·점등사는 맞은 적 둘레(시트 길잡이·점등사 칸). crowd_every초마다 셈, 쓰러진 적은 안 셈.
func crowd_n(e: Enemy) -> int:
	var cr := _g().tree_node("str.crowd")
	var mine := w.player.class_id == "berserker" or e == null
	var key := -1 if mine else e.id
	var at := w.player.pos if mine else e.pos
	var c: Array = _crowd.get(key, [])
	if not c.is_empty() and w.time - float(c[0]) < float(cfg.get("crowd_every", 0.25)):
		return int(c[1])
	var r := float(cr.get("r", 5.0))
	var n := 0
	for o in w.hash.query(at, r + 1.2, 1.2):
		var en := o as Enemy
		if en != null and en.targetable() and en.pos.distance_to(at) - en.radius <= r:
			n += 1
	if _crowd.size() > 256:
		_crowd.clear()
	_crowd[key] = [w.time, n]
	return n


# ------------------------------------------------------------------ 쓰러뜨림

## World._on_kill이 부른다(적 하나가 쓰러진 순간).
func on_kill(e: Enemy) -> void:
	var g := _g()
	var chain := g.tree_on("str.burst3")
	_spree(g, e.pos)   # 처치는 누가 했든 셈(12-23 기획서 스레드: 터짐 처치도 기세에 — 싸워서 낫기·이어 달리기도 같게, 시트 03 패시브_규칙 no_chain)
	var fe := g.tree_node("vit.feast")
	if not fe.is_empty():   # 싸워서 낫기: n마리마다 최대 생명의 heal(터짐 처치·보스가 부른 적도 셈)
		_feast_n += 1
		if _feast_n >= int(fe.get("n", 10)):
			_feast_n = 0
			var p := w.player
			if p.act != Player.Act.DOWN:
				var was := p.hp
				p.hp = minf(p.hp + p.hp_max * float(fe.get("heal", 0.05)), p.hp_max)
				w.events.push(&"tree_feast", {"pos": p.pos, "heal": p.hp - was})
	var kd := g.tree_node("agi.kill_dodge")
	if not kd.is_empty():   # 이어 달리기(민첩 9 가): 처치마다 회피 대기 −cut초(한 번 차는 대기에서 max초까지) — 터짐 처치도 셈
		w.player.dash_cut(float(kd.get("cut", 0.3)), float(kd.get("max", 1.5)))
	if burst_tier() > 0 and (node_src == "" or (node_src == "burst" and chain)):
		var mh := e.hp_max
		if e.rank == "named" or e.rank == "boss":   # 네임드·보스가 터질 때는 그곳 보통 적 셋의 생명까지만
			mh = minf(mh, normal_hp(e) * float(cfg.get("heavy_cap_n", 3)))
		_q.append({"t": w.time + float(cfg.get("chain_gap", 0.08)), "pos": e.pos, "hp": mh, "chain": node_src == "burst", "from": e.id})


## 터짐의 단 = 고른 터짐 칸(4·18·40 가)의 수. 4점에서 다른 것을 골랐으면 18점에서 첫 단.
func burst_tier() -> int:
	var g := _g()
	return int(g.tree_on("str.burst1")) + int(g.tree_on("str.burst2")) + int(g.tree_on("str.burst3"))


## 단마다 [반지름, 몫](시트 burst1·burst2·burst3의 값).
func burst_spec(tier: int) -> Array:
	var nodes: Dictionary = cfg.get("nodes", {})
	var nd: Dictionary = nodes.get(["", "str.burst1", "str.burst2", "str.burst3"][clampi(tier, 0, 3)], {})
	return [float(nd.get("r", 0.0)), float(nd.get("share", 0.0))]


## 그 적이 서 있던 곳의 보통 적 생명: 같은 지도의 보통·정예 적 최대 생명의 가운데 값(없으면 쓰러진 적의 1/5).
func normal_hp(e: Enemy) -> float:
	var hs: Array[float] = []
	for o: Enemy in w.enemies:
		if o != e and (o.rank == "normal" or o.rank == "elite") and o.pos.distance_to(e.pos) < 40.0:
			hs.append(o.hp_max)
	if hs.is_empty():
		return e.hp_max * 0.2
	hs.sort()
	return hs[hs.size() >> 1]


## 지도를 바꿀 때: 늦게 터질 것·센 값을 비움.
func reset() -> void:
	_jump_at.clear()
	_free_ready = 0.0
	arcs = 0
	_feast_n = 0
	_push_ready = 0.0
	fire_left = 0.0
	_shock_cast = -1
	_shock_hit.clear()
	_shock_q.clear()
	_echo_t = -99.0
	_echo_ready = 0.0
	_dash_seen = w.player.dash_n
	_dash_open = false
	_storm_ready = 0.0
	_ccd.clear()
	_spent_seen = w.player.rune_spent
	_spent_log.clear()
	_rune_prev = w.player.rune
	_empty_ready = 0.0
	_hit_seen = w.player.hit_taken_n
	_cheat_seen = w.player.cheat_n
	_color_at.clear()
	skill_t = -99.0
	_q.clear()
	_chain_at.clear()
	_kills_at.clear()
	_crowd.clear()
	w.player.spree_t = 0.0
	_waves.clear()
	gales.clear()
	_gale_ready = 0.0


func tick(dt: float) -> void:
	var p := w.player
	_tick_vit(dt)
	_tick_shock()
	_tick_dodge()
	_tick_empty()
	if p.cast_n != _cast_seen:   # 기술을 쓴 순간(물드는 자동 룬이 그 색을 씀)
		_cast_seen = p.cast_n
		if p.act == Player.Act.SKILL:
			skill_t = w.time
			skill_key = p.skill_key
			wave(p.skill_dir)   # 밀려가는 물결(휩쓸기)
	_tick_waves(dt)
	_tick_gales(dt)
	if p.spree_t > 0.0:
		p.spree_t = maxf(p.spree_t - dt, 0.0)
	if _q.is_empty():
		return
	var now := w.time
	var due: Array[Dictionary] = []
	var keep: Array[Dictionary] = []
	for it: Dictionary in _q:
		if float(it["t"]) <= now + 1e-6:
			due.append(it)
		else:
			keep.append(it)
	_q = keep
	for it: Dictionary in due:
		_explode(it)


func _explode(it: Dictionary) -> void:
	var tier := burst_tier()
	if tier <= 0:
		return
	var now := w.time
	if bool(it["chain"]):   # 한 번 시작한 연쇄는 1초에 chain_per_s번까지
		while not _chain_at.is_empty() and now - _chain_at[0] >= 1.0:
			_chain_at.pop_front()
		if _chain_at.size() >= int(cfg.get("chain_per_s", 40)):
			return
		_chain_at.append(now)
	var sp := burst_spec(tier)
	var r: float = sp[0]
	var amt := float(it["hp"]) * float(sp[1]) * _g().rune_dmg("burst")
	if bool(it["chain"]):
		var b3: Dictionary = (cfg.get("nodes", {}) as Dictionary).get("str.burst3", {})
		amt *= float(b3.get("chain_k", 0.5))
	var at: Vector2 = it["pos"]
	while not _fx_at.is_empty() and now - _fx_at[0] >= float(cfg.get("burst_fx_t", 0.6)):
		_fx_at.pop_front()
	var fx := _fx_at.size() < int(cfg.get("burst_fx", 12))   # 그림·소리는 한꺼번에 burst_fx개까지, 나머지는 피해만
	if fx:
		_fx_at.append(now)
	bursts += 1
	var hits := 0
	var prev := node_src
	node_src = "burst"
	for c in w.hash.query(at, r + 1.2, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable() or e.id == int(it["from"]) or e.pos.distance_to(at) - e.radius > r:
			continue
		var a := amt * (float(cfg.get("heavy_take", 0.5)) if e.rank == "named" or e.rank == "boss" else 1.0)
		var dir := (e.pos - at).normalized() if e.pos.distance_squared_to(at) > 0.01 else Vector2.RIGHT
		var died := e.take_hit(a, dir, 0.0, 0.0, 0.0, now)
		w.wake_pack(e)
		w.dmg_by["burst"] = float(w.dmg_by.get("burst", 0.0)) + e.last_dmg
		w.events.push(&"hit", {"id": e.id, "dmg": e.last_dmg, "block": e.last_blocked, "crit": false, "pos": e.pos, "dir": dir, "died": died,
			"combo": 2, "skill": &"", "src": "burst", "auto": &""})
		hits += 1
		if died:
			w._on_kill(e, dir)
	node_src = prev
	w.events.push(&"tree_burst", {"pos": at, "r": r, "tier": tier, "chain": bool(it["chain"]), "hits": hits, "fx": fx})


# ------------------------------------------------------------------ 휩쓰는 기세(힘 28 가)

func _spree(g: Growth, at: Vector2) -> void:
	var nd := g.tree_node("str.spree")
	if nd.is_empty():
		return
	var now := w.time
	_kills_at.append(now)
	while not _kills_at.is_empty() and now - _kills_at[0] > 1.0:
		_kills_at.pop_front()
	if _kills_at.size() >= int(nd.get("n", 10)):
		if w.player.spree_t <= 0.0:
			w.events.push(&"tree_spree", {"pos": w.player.pos, "t": float(nd.get("t", 3.0))})
		_gale(nd, at)
		w.player.spree_t = float(nd.get("t", 3.0))   # 켜진 동안 또 채우면 시간만 다시
		w.player.spree_k = float(nd.get("speed", 0.2))


## 마지막으로 쓰러진 적의 자리에서 회오리가 일어나 가까운 적을 찾아다니며 벤다(평타 바탕 mul배, 치명 없음). 한꺼번에 gales개까지, gale_gap초에 하나.
func _gale(nd: Dictionary, at: Vector2) -> void:
	if not nd.has("gales") or w.time < _gale_ready or gales.size() >= int(nd["gales"]):
		return
	_gale_ready = w.time + float(nd["gale_gap"])
	_gale_n += 1
	gales.append({"id": _gale_n, "pos": at, "v": Vector2.ZERO, "left": float(nd["gale_t"]), "tick": 0.0, "nd": nd})
	w.events.push(&"tree_gale", {"id": _gale_n, "pos": at, "r": float(nd["r"]), "t": float(nd["gale_t"])})


func _tick_gales(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for gl: Dictionary in gales:
		gl["left"] = float(gl["left"]) - dt
		if float(gl["left"]) <= 0.0:
			w.events.push(&"tree_gale_end", {"id": gl["id"], "pos": gl["pos"]})
			continue
		keep.append(gl)
		var nd: Dictionary = gl["nd"]
		var at: Vector2 = gl["pos"]
		var e := w.near_enemy(at, float(nd["seek"]), {})
		var want := Vector2.ZERO
		if e != null and e.pos.distance_to(at) > 0.4:
			want = (e.pos - at).normalized() * float(nd["speed_m"])
		gl["v"] = (gl["v"] as Vector2).lerp(want, minf(dt * 5.0, 1.0))
		var to: Vector2 = at + (gl["v"] as Vector2) * dt
		if w.nav == null or w.nav.walkable(to):
			gl["pos"] = to
		gl["tick"] = float(gl["tick"]) - dt
		if float(gl["tick"]) > 0.0:
			continue
		gl["tick"] = float(gl["tick"]) + float(nd["every"])
		var r := float(nd["r"])
		for c in w.hash.query(to, r + 1.2, 1.2):
			var o := c as Enemy
			if o != null and o.targetable() and o.pos.distance_to(to) - o.radius <= r:
				_deal(o, w.combo_amt(o, float(nd["mul"])), to, &"", "gale", "combo")
	gales = keep


# ------------------------------------------------------------------ 물결(휩쓸기 첫 단·셋째 단)

## 스킬을 쓰면 발밑에서 그 방향으로 물결이 밀려 나간다: 너비 width, 길이 length, 빠르기 speed. 셋째 단이면 n갈래로 fan도씩 벌어짐.
## 물결 앞이 닿는 순간 적마다 한 번 맞고(갈래가 겹쳐도 한 번) 뒤로 밀린다(보스·네임드는 안 밀림).
func wave(dir: Vector2) -> void:
	var nd := _g().tree_node("int.variety")
	if nd.is_empty():
		nd = _g().tree_node("str.wide_last")
	if nd.is_empty() or dir.length_squared() < 0.01:
		return
	var hit := {}
	var n := int(nd["n"])
	for i in n:
		var d := dir.normalized().rotated(deg_to_rad(float(nd["fan"])) * (float(i) - float(n - 1) * 0.5))
		_waves.append({"from": w.player.pos, "dir": d, "at": 0.0, "nd": nd, "hit": hit})
		w.events.push(&"tree_wave", {"pos": w.player.pos, "dir": d, "w": float(nd["width"]), "len": float(nd["length"]), "speed": float(nd["speed"]), "i": i, "n": n})
	waves += 1


func _tick_waves(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for wv: Dictionary in _waves:
		var nd: Dictionary = wv["nd"]
		var d: Vector2 = wv["dir"]
		var was: float = wv["at"]
		var now := minf(was + float(nd["speed"]) * dt, float(nd["length"]))
		var side := d.orthogonal()
		var half := float(nd["width"]) * 0.5
		var tip: Vector2 = wv["from"] + d * now
		if w.nav != null and not w.nav.walkable(tip) and not w.nav.walkable(tip + side * half * 0.5) and not w.nav.walkable(tip - side * half * 0.5):
			continue   # 벽에 부딪혀 스러짐
		wv["at"] = now
		var mid: Vector2 = wv["from"] + d * (was + now) * 0.5
		for c in w.hash.query(mid, half + (now - was) + 1.2, 1.2):
			var e := c as Enemy
			if e == null or not e.targetable() or (wv["hit"] as Dictionary).has(e.id):
				continue
			var o := e.pos - (wv["from"] as Vector2)
			var f := o.dot(d)
			if absf(o.dot(side)) > half + e.radius or f < was - e.radius or f > now + e.radius:
				continue
			wv["hit"][e.id] = true
			var heavy := e.rank == "boss" or e.rank == "named"   # 무리를 쓸어 내는 룬: 큰 적 하나에게는 heavy만큼만
			if not _deal(e, w.combo_amt(e, float(nd["mul"]) * (float(nd["heavy"]) if heavy else 1.0)), e.pos - d, &"", "wave", "combo") and not heavy and not e.poise:
				e.knock_v = d * float(nd.get("push", 0.0)) * Enemy.KNOCK_DECAY
		if now < float(nd["length"]):
			keep.append(wv)
	_waves = keep


# ------------------------------------------------------------------ 자동 룬(지능 4 가 · 18 가)

## 자동 룬이 적을 맞힌 순간(World._auto_hit · hit_enemy · strike_area — src "auto"). amount = 그 적이 받은 피해.
## 같은 자동 룬은 auto_gap초에 한 번만 튀고 물듦(칼날처럼 쉬지 않고 닿는 것이 맞을 때마다 세 배가 되지 않게 — 자동 룬마다 따로).
## 큰 칸이 만든 피해(튐·물든 터짐)는 다시 튀거나 물들지 않는다.
func on_auto_hit(e: Enemy, key: StringName, amount: float) -> void:
	if node_src != "" or amount <= 0.0:
		return
	var g := _g()
	var gap := float(cfg.get("auto_gap", 0.5))
	var jp := g.tree_node("int.auto_jump")
	if not jp.is_empty() and w.time - float(_jump_at.get(key, -99.0)) >= gap - 1e-6:
		_jump_at[key] = w.time
		var skip := {e.id: true}
		for i in int(jp.get("n", 2)):
			var nx := w.near_enemy(e.pos, 6.0, skip)
			if nx == null:
				break
			skip[nx.id] = true
			var amt := amount * float(jp.get("share", 1.0))
			if _deal(nx, amt, e.pos, key, "jump"):
				_relay(nx, amt, 6.0, int(jp.get("again", 0)), skip, key, "jump", "auto")
	var co := g.tree_node("int.auto_color")
	if not co.is_empty() and w.time - skill_t <= float(co.get("t", 5.0)) \
			and w.time - float(_color_at.get(key, -99.0)) >= gap - 1e-6:
		_color_at[key] = w.time
		var r := float(co.get("r", 2.6))
		var el := skill_elem()
		var amt := amount * float(co.get("mul", 1.0))
		var at := e.pos
		var hits := 0
		var hit_ids: Array[int] = []
		for c in w.hash.query(at, r + 1.2, 1.2):
			var o := c as Enemy
			if o == null or not o.targetable() or o.pos.distance_to(at) - o.radius > r:
				continue
			hit_ids.append(o.id)
		for id: int in hit_ids:
			var o := w.enemy_by_id(id)
			if o == null or not o.targetable():
				continue
			hits += 1
			if not _deal(o, amt, at, key, "color"):
				_stain(o, el, amt)
		w.events.push(&"tree_color", {"pos": at, "r": r, "elem": el, "hits": hits, "auto": key})


## 체력 길: 둘러싸여도(4m 안 적 수를 crowd_every초마다) · 되미는 힘(새 맞음) · 꺼지지 않는 숨(사건) · 타오르는 숨등(틱).
func _tick_vit(dt: float) -> void:
	var p := w.player
	var g := _g()
	var ts := g.tree_node("vit.thick_skin")
	if ts.is_empty():
		p.tree_near = 0
	elif w.time - _near_t >= float(cfg.get("crowd_every", 0.25)) or w.time < _near_t:
		_near_t = w.time
		var r := float(ts.get("r", 4.0))
		var n := 0
		for o in w.hash.query(p.pos, r + 1.2, 1.2):
			var en := o as Enemy
			if en != null and en.targetable() and en.pos.distance_to(p.pos) - en.radius <= r:
				n += int(ts.get("big", 1)) if en.rank == "named" or en.rank == "boss" else 1   # 큰 적은 혼자서 여럿 몫(보스 앞에서도 버팀이 듣게)
		p.tree_near = n
	if p.hit_taken_n != _hit_seen:
		_hit_seen = p.hit_taken_n
		var pb := g.tree_node("vit.push_back")
		if not pb.is_empty() and w.time >= _push_ready and p.act != Player.Act.DOWN:   # 되미는 힘: 맞으면 r m 안 적을 dist m 밀침(네임드·보스는 무력화만 조금)
			_push_ready = w.time + float(pb.get("cd", 6.0))
			var r2 := float(pb.get("r", 4.0))
			for e: Enemy in w.active:
				if not e.targetable() or e.pos.distance_to(p.pos) - e.radius > r2:
					continue
				if e.rank == "named" or e.rank == "boss" or e.poise:
					if e.stagger_max > 0.0:
						e.stagger = minf(e.stagger + e.stagger_max * 0.05, e.stagger_max * 0.99)
					continue
				var d := e.pos - p.pos
				e.knock_v = (d.normalized() if d.length() > 0.05 else Vector2.from_angle(p.facing)) * float(pb.get("dist", 2.5)) * Enemy.KNOCK_DECAY
			w.events.push(&"tree_push", {"pos": p.pos, "r": r2})
	if p.cheat_n != _cheat_seen:
		_cheat_seen = p.cheat_n
		w.events.push(&"tree_cheat", {"pos": p.pos, "cd": p.cheat_cd})
	if fire_left > 0.0:
		var lf := g.tree_node("vit.lamp_fire")
		if lf.is_empty() or fire_left <= 0.01:   # 틱은 0·tick·2tick… t초 「앞까지」(장판과 같게: 3초 0.5초 틱 = 여섯)
			fire_left = 0.0
		elif _fire_tick <= 0.0:
			var every := float(cfg.get("fire_tick", 0.5))
			_fire_tick += every
			var r3 := float(lf.get("r", 5.0))
			var ids: Array[int] = []
			for o in w.hash.query(p.pos, r3 + 1.2, 1.2):
				var en := o as Enemy
				if en != null and en.targetable() and en.pos.distance_to(p.pos) - en.radius <= r3:
					ids.append(en.id)
			for id: int in ids:
				var en := w.enemy_by_id(id)
				if en == null or not en.targetable():
					continue
				var amt := p.base_dmg * float(lf.get("mul", 0.6)) * every * p.dmg_mul() * w.out_k(en, "tree", &"")
				_deal(en, amt, p.pos, &"", "fire", "tree")
		fire_left -= dt
		_fire_tick -= dt


## 땅울림(힘 28 나): 룬빛 cost 넘는 기술이 끝나면 0.1초 뒤 그 자리(파수꾼 = 내 자리, 길잡이·점등사 = 마지막으로 맞힌 자리) r m가
## 한 번 더 울림 — 세기 = 그 기술이 한 적에게 준 피해 합(가장 많이 받은 적, 치명 뺌) × share. 치명 없고 다른 칸을 안 켬.
## 되치는 마무리(힘 40 나)를 위해 맺음을 뺀 마지막 기술도 여기서 적어 둠.
func _tick_shock() -> void:
	var p := w.player
	var on := p.act == Player.Act.SKILL
	if _shock_cast != -1 and (not on or p.cast_n != _shock_cast):
		_end_cast()
	if on:
		_note_cast()
	var i := 0
	while i < _shock_q.size():
		var q: Dictionary = _shock_q[i]
		if float(q["t"]) > w.time:
			i += 1
			continue
		var how := str(q["how"])
		var ids: Array[int] = []
		for o in w.hash.query(q["pos"], float(q["r"]) + 1.2, 1.2):
			var en := o as Enemy
			if en != null and en.targetable() and en.pos.distance_to(q["pos"]) - en.radius <= float(q["r"]):
				ids.append(en.id)
		for id: int in ids:
			var en := w.enemy_by_id(id)
			if en != null and en.targetable():
				if how == "linger":
					_deal(en, float(q["amt"]), q["pos"], q["key"], how, "skill")
				else:
					_deal(en, float(q["amt"]), q["pos"], &"", how, "tree")
		if how == "shock":
			w.events.push(&"tree_shock", {"pos": q["pos"], "r": q["r"], "hits": ids.size()})
		if int(q["n"]) > 1:
			q["n"] = int(q["n"]) - 1
			q["t"] = float(q["t"]) + float(q["every"])
			i += 1
		else:
			_shock_q.remove_at(i)
var _cast_shock_seen := -1


## 기술 쓰기 하나가 끝남: 땅울림(힘 28 나 — 룬빛 cost 넘는 기술, 0.1초 뒤 r m 한 번) ·
## 오래 남는 빛(지능 18 나 — 장판을 안 남긴 기술이면 끝자리 linger_r m가 1초 동안 share만큼, linger_tick초마다 나눠).
## 세기 = 그 쓰기가 한 적에게 준 피해 합의 가장 큰 값(치명 배 뺌).
func _end_cast() -> void:
	var p := w.player
	var g := _g()
	if not _shock_hit.is_empty():
		var top := 0.0
		for id: Variant in _shock_hit:
			top = maxf(top, float(_shock_hit[id]))
		var sh := g.tree_node("str.aftershock")
		if _shock_big and not sh.is_empty():
			var at := p.pos if p.class_id == "berserker" else _shock_at
			_shock_q.append({"t": w.time + 0.1, "pos": at, "amt": top * float(sh.get("share", 0.15)), "r": float(sh.get("r", 3.5)),
				"how": "shock", "n": 1, "every": 0.0, "key": &""})
		var ln := g.tree_node("int.linger")
		if not ln.is_empty() and not _shock_zoned:
			var every := maxf(float(cfg.get("linger_tick", 0.25)), 0.05)
			var n := maxi(int(round(1.0 / every)), 1)
			var r := float(cfg.get("linger_r", 3.0))
			_shock_q.append({"t": w.time + every, "pos": _shock_at, "amt": top * float(ln.get("share", 0.2)) / float(n), "r": r,
				"how": "linger", "n": n, "every": every, "key": _shock_key})
			w.events.push(&"tree_linger", {"pos": _shock_at, "r": r, "t": 1.0, "key": _shock_key})
	_shock_cast = -1
	_shock_hit.clear()


## 새 기술 쓰기를 알아봄(첫 판정이 나무 차례보다 먼저 맞을 수 있어 맞을 때·장판을 놓을 때도 부름).
func _note_cast() -> void:
	var p := w.player
	if _shock_cast != -1 or p.cast_n == _cast_shock_seen:
		return
	_cast_shock_seen = p.cast_n
	if p.skill_key != &"ult":
		_echo_key = p.skill_key
		_echo_t = w.time
	var sh2 := _g().tree_node("str.aftershock")
	var def: Dictionary = p.skills.get(p.skill_key, {})
	var big := not sh2.is_empty() and float(def.get("cost", 0.0)) >= float(sh2.get("cost", 24.0)) - 1e-4
	if big or not _g().tree_node("int.linger").is_empty():
		_shock_cast = p.cast_n
		_shock_key = p.skill_key
		_shock_big = big
		_shock_zoned = false
		_shock_at = p.pos


## 기술이 장판을 놓음(ClassCombat.add_zone, src skill): 오래 남는 빛(지능 18 나) — 불·덫·문자가 t초 더(놓을 수 있는 수는 그대로).
func on_zone(key: StringName, z: Dictionary) -> void:
	var ln := _g().tree_node("int.linger")
	if ln.is_empty():
		return
	if w.player.act == Player.Act.SKILL:
		_note_cast()
	var t := float(ln.get("t", 2.0))
	z["time"] = float(z["time"]) + t
	z["left"] = float(z["left"]) + t
	if _shock_cast != -1 and key == _shock_key:
		_shock_zoned = true


## 다 쏟아붓기(지능 40 나): 룬빛이 10 아래로 내려가는 순간 둘레 r m가 터짐 — 배 = 5초 안에 쓴 룬빛 × per, cd초에 한 번, 치명 없음.
func _tick_empty() -> void:
	var p := w.player
	var eb := _g().tree_node("int.empty_burst")
	if p.rune_spent > _spent_seen + 1e-6:
		_spent_log.append(Vector2(w.time, p.rune_spent - _spent_seen))
	_spent_seen = p.rune_spent
	while not _spent_log.is_empty() and w.time - _spent_log[0].x > 5.0:
		_spent_log.remove_at(0)
	var crossed := _rune_prev >= 10.0 and p.rune < 10.0
	_rune_prev = p.rune
	if eb.is_empty() or not crossed or w.time < _empty_ready:
		return
	var spent := 0.0
	for v: Vector2 in _spent_log:
		spent += v.y
	var mul := spent * float(eb.get("per", 0.06))
	if mul <= 0.0:
		return
	_empty_ready = w.time + float(eb.get("cd", 8.0))
	var r := float(eb.get("r", 8.0))
	var ids: Array[int] = []
	for o in w.hash.query(p.pos, r + 1.2, 1.2):
		var en := o as Enemy
		if en != null and en.targetable() and en.pos.distance_to(p.pos) - en.radius <= r:
			ids.append(en.id)
	for id: int in ids:
		var en := w.enemy_by_id(id)
		if en != null and en.targetable():
			_deal(en, w.tree_amt(en, mul), p.pos, &"", "empty", "tree")
	w.events.push(&"tree_empty", {"pos": p.pos, "r": r, "mul": mul, "hits": ids.size()})


## 회피가 끝나면 지나간 길(시작 → 끝 자리)을 셈: 스치는 칼바람(민첩 9 나) = 폭 w m 안 적마다 평타 한 대 × mul,
## 지나간 자리의 폭풍(민첩 40 나) = 폭 w m 안 적마다 평타 한 바퀴(세 타 배 합) × mul, cd초에 한 번. 둘 다 회피 한 번에 적 하나를 한 번만, 치명 없음.
func _tick_dodge() -> void:
	var p := w.player
	if p.dash_n != _dash_seen:
		if _dash_open:   # 회피가 끝나자마자 다음 회피 — 앞 회피는 새 회피를 시작한 자리까지
			_dodge_path(_dash_from, p.dash_from)
		_dash_seen = p.dash_n
		_dash_open = true
		_dash_from = p.dash_from
	if _dash_open and p.act != Player.Act.DASH:
		_dash_open = false
		_dodge_path(_dash_from, p.pos)


func _dodge_path(a: Vector2, b: Vector2) -> void:
	var g := _g()
	var dc := g.tree_node("agi.dodge_cut")
	var ds := g.tree_node("agi.dodge_storm")
	if ds.is_empty() or w.time < _storm_ready:
		ds = {}
	if dc.is_empty() and ds.is_empty():
		return
	var hw := maxf(float(dc.get("w", 0.0)), float(ds.get("w", 0.0))) * 0.5
	var mid := (a + b) * 0.5
	var ids: Array[int] = []
	var cut_ids: Array[int] = []
	for o in w.hash.query(mid, a.distance_to(b) * 0.5 + hw + 1.2, 1.2):
		var en := o as Enemy
		if en == null or not en.targetable():
			continue
		var d := Geometry2D.get_closest_point_to_segment(en.pos, a, b).distance_to(en.pos) - en.radius
		if not ds.is_empty() and d <= float(ds.get("w", 3.0)) * 0.5:
			ids.append(en.id)
		if not dc.is_empty() and d <= float(dc.get("w", 2.0)) * 0.5:
			cut_ids.append(en.id)
	var p := w.player
	var hits: Array = p.combo_hits
	if not dc.is_empty():
		var avg := 0.0
		for h: Dictionary in hits:
			avg += float(h.get("mul", 1.0))
		avg /= maxf(float(hits.size()), 1.0)
		for id: int in cut_ids:
			var en := w.enemy_by_id(id)
			if en != null and en.targetable():
				_deal(en, w.combo_amt(en, avg) * float(dc.get("mul", 1.5)), a, &"", "dodge_cut", "combo")
		w.events.push(&"tree_dodge_cut", {"from": a, "to": b, "w": float(dc.get("w", 2.0)), "hits": cut_ids.size()})
	if not ds.is_empty() and not ids.is_empty():
		_storm_ready = w.time + float(ds.get("cd", 3.0))
		for id: int in ids:
			for h: Dictionary in hits:   # 평타 한 바퀴: 타마다 따로(쓰러지면 멈춤)
				var en := w.enemy_by_id(id)
				if en == null or not en.targetable():
					break
				_deal(en, w.combo_amt(en, float(h.get("mul", 1.0))) * float(ds.get("mul", 1.0)), b, &"", "dodge_storm", "combo")
		w.events.push(&"tree_dodge_storm", {"from": a, "to": b, "ids": ids})


## 기술이 적을 맞혔다(World.hit_enemy · strike_area, src skill): 땅울림이 셀 피해. amount = 받은 피해(치명이면 치명 배 뺌).
func on_skill_hit(e: Enemy, amount: float, key: StringName, crit: bool) -> void:
	if w.player.act == Player.Act.SKILL:
		_note_cast()
	if _shock_cast == -1 or node_src != "" or key != _shock_key or w.player.cast_n != _shock_cast:
		return
	var ck := w.player.crit_k(e)
	var a := amount / (ck if crit and ck > 0.0 else 1.0)
	_shock_hit[e.id] = float(_shock_hit.get(e.id, 0.0)) + a
	_shock_at = e.pos


## 평타 마지막 타(World._resolve_player_strike): 되치는 마무리(힘 40 나) — 10초 안에 쓴 맺음 빼고 마지막 기술이 k배로 다시 나감(룬빛·대기 없음, cd초에 한 번).
func on_combo_last() -> void:
	var el := _g().tree_node("str.echo_last")
	if el.is_empty() or _echo_key == &"" or w.time - _echo_t > 10.0 or w.time < _echo_ready:
		return
	if not w.player.skills.has(_echo_key):
		return
	_echo_ready = w.time + float(el.get("cd", 6.0))
	w.echo_skill(_echo_key, float(el.get("k", 0.5)) * _g().rune_dmg("echo"))


## 숨등을 부었다(Player.tick): 타오르는 숨등(체력 18 나) — 내 둘레 r m가 t초 탐(1초에 mul배, 다시 부으면 시간만 다시). 색 = 자동 룬 공명.
func on_pour() -> void:
	var lf := _g().tree_node("vit.lamp_fire")
	if lf.is_empty():
		return
	if fire_left <= 0.0:
		_fire_tick = 0.0
	fire_left = float(lf.get("t", 3.0))
	w.events.push(&"tree_fire", {"pos": w.player.pos, "r": float(lf.get("r", 5.0)), "time": fire_left, "elem": w.reso_top()})


## 치명타 하나가 났다(평타·기술·자동 룬 — 큰 칸이 만든 피해는 치명이 없어 여기 안 옴). amount = 그 치명타의 피해(치명 배 든 값).
## 튀는 치명타(민첩 4 가 둘 · 28 가 셋): 맞은 적 둘레 r m의 가까운 n에게 amount × share — 튄 피해는 치명 없고 다시 안 튐.
## 멈추지 않는 칼(민첩 40 가): 기술 치명타로 쓰러뜨리면 그 기술 대기를 풀고 window초 안 한 번은 룬빛 없이(맺음 빼고, 거저 쓴 기술은 안 켬, cd초에 한 번).
func on_crit(e: Enemy, amount: float, src: String, key: StringName, died: bool) -> void:
	if node_src != "" or amount <= 0.0:
		return
	var g := _g()
	var a2 := g.tree_node("agi.arc2")
	var a1 := g.tree_node("agi.arc1")
	var an: Dictionary = a2 if not a2.is_empty() else a1
	if not an.is_empty():
		var skip := {e.id: true}
		var pts: Array = [e.pos]
		var r := float(an.get("r", 4.0))
		for i in int(an.get("n", 2)):
			var nx := w.near_enemy(e.pos, r, skip)
			if nx == null:
				break
			skip[nx.id] = true
			pts.append(nx.pos)
			var amt := amount * float(an.get("share", 0.7))
			if _deal(nx, amt, e.pos, key, "arc", src):
				_relay(nx, amt, r, int(an.get("again", 0)), skip, key, "arc", src)
		if pts.size() > 1:
			arcs += pts.size() - 1
			w.events.push(&"tree_arc", {"pts": pts, "src": src})
	var p := w.player
	var cc := g.tree_node("agi.crit_cd")
	if not cc.is_empty():   # 날 선 손(민첩 18 나): 치명타마다 맺음 뺀 기술 대기 cut초 — 1초에 per_s초까지
		var used := 0.0
		var keep: Array[Vector2] = []
		for v: Vector2 in _ccd:
			if w.time - v.x < 1.0:
				keep.append(v)
				used += v.y
		_ccd = keep
		var c := minf(float(cc.get("cut", 0.2)), maxf(float(cc.get("per_s", 0.6)) - used, 0.0))
		if c > 1e-6:
			_ccd.append(Vector2(w.time, c))
			for k: StringName in p.skill_cd:
				if k != &"ult":
					p.skill_cd[k] = maxf(float(p.skill_cd[k]) - c, 0.0)
	var fr := g.tree_node("agi.free_recast")
	if died and not fr.is_empty() and src == "skill" and key != &"ult" and p.skills.has(key) and w.time >= _free_ready \
			and not (p.cast_free and key == p.skill_key):
		_free_ready = w.time + float(fr.get("cd", 6.0))
		p.free_recast(key, float(fr.get("window", 3.0)))
		w.events.push(&"tree_free", {"key": key, "pos": p.pos, "window": float(fr.get("window", 3.0))})


## 큰 칸이 주는 피해 하나(치명·배수 없이 그 세기 그대로). src = 셈에 넣을 자리(자동 룬이 만든 튐·물듦 = auto, 튀는 치명타 = 처음 친 것). 쓰러뜨렸으면 true.
## 튄 것이 적을 쓰러뜨리면 그 자리에서 가까운 적 n에게 같은 세기로 또 튄다. 처음 쓰러진 적 하나마다 relay_cap번까지.
func _relay(from: Enemy, amt: float, r: float, n: int, skip: Dictionary, key: StringName, how: String, src: String) -> void:
	var left := int(cfg.get("relay_cap", 12))
	var q: Array[Enemy] = [from]
	while n > 0 and not q.is_empty() and left > 0:
		var at: Enemy = q.pop_front()
		var pts: Array = [at.pos]
		for i in n:
			var nx := w.near_enemy(at.pos, r, skip) if left > 0 else null
			if nx == null:
				break
			left -= 1
			skip[nx.id] = true
			pts.append(nx.pos)
			if _deal(nx, amt, at.pos, key, how, src):
				q.append(nx)
		if pts.size() > 1 and how == "arc":
			arcs += pts.size() - 1
			w.events.push(&"tree_arc", {"pts": pts, "src": src})


## 효과 이름 → 등불 룬(장비 「○○의 룬 피해」가 곱해지는 자리).
const HOW_RUNE := {"wave": "sweep", "gale": "gust", "fire": "lamp", "empty": "runelight", "arc": "chain", "shock": "echo", "dodge_cut": "bladewind", "dodge_storm": "bladewind"}


func _deal(o: Enemy, amt: float, from: Vector2, key: StringName, how: String, src := "auto") -> bool:
	var dir := (o.pos - from).normalized() if o.pos.distance_squared_to(from) > 0.01 else Vector2.RIGHT
	if HOW_RUNE.has(how):
		amt *= _g().rune_dmg(HOW_RUNE[how])
	var died := o.take_hit(amt, dir, 0.1, 0.0, 0.0, w.time)
	w.wake_pack(o)
	w.dmg_by[src] = float(w.dmg_by.get(src, 0.0)) + o.last_dmg
	w.events.push(&"hit", {"id": o.id, "dmg": o.last_dmg, "block": o.last_blocked, "crit": false, "pos": o.pos, "dir": dir, "died": died,
		"combo": 0, "skill": key if src == "skill" else &"", "src": src, "auto": key if src == "auto" else &"", "tree": how})
	if died:
		var prev := node_src
		node_src = how
		w._on_kill(o, dir)
		node_src = prev
	return died


## 방금 쓴 기술의 색: 그 기술의 속성 돌(가장 센 것) → 없으면 자동 룬 공명 색(World.reso_top, 가장 많이 모인 계열) → 없으면 "".
func skill_elem() -> String:
	var f := w.skill_fam(skill_key)
	return f if f != "" else w.reso_top()


## 그 색의 상태 한 겹(세기 stain_v — 속성 돌 기본 효과와 같은 꼴): 잿불 = 불탐 · 서리 = 느려짐 · 그림자 = 약해짐 · 번개 = 옆 적에게 튐 · 칼날 = 늦게 한 번 더.
func _stain(o: Enemy, el: String, amt: float) -> void:
	var v := float(cfg.get("stain_v", 0.3))
	match el:
		"ember":
			o.ignite(amt * v / 3.0, 3.0)
		"frost":
			o.slow(clampf(v, 0.0, 0.8), 2.0)
		"shadow":
			o.hex(minf(v, SkillMods.WEAKEN_CAP), 4.0)
		"bolt":
			var nb := w.near_enemy(o.pos, 5.0, {o.id: true})
			if nb != null:
				_deal(nb, amt * v, o.pos, &"", "color")
		"blade":
			w.schedule({"t": 0.25, "rider": amt * v, "follow": o.id, "key": skill_key, "how": "blade"})
