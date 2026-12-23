class_name PassiveTree
extends RefCounted
## 패시브 나무가 싸움에서 하는 일(12-23 성훈 님 카드 「A 패시브 나무 하나」, 시트 03 패시브_나무·패시브_규칙, balance passive).
## 점수·고른 칸은 Growth(tree_pts·tree_node)가 가지고, 1점 몫 가운데 생명·룬빛·치명·회피 대기·기술 넓이는 Player가 읽는다.
## 여기 있는 것:
##  - 피해 자리(dmg_k): 힘 길 1점마다 +0.5% + 피해를 올리는 큰 칸을 한데 더한 뒤 한 번 곱함(무기 숙련과 같은 자리, 장비 룬 줄과는 곱).
##  - 터지는 적 · 큰 폭발 · 연쇄 폭발(힘 4·18·40 가): 쓰러진 적이 제 최대 생명의 몫으로 둘레를 친다. 단 = 고른 터짐 칸의 수.
##  - 몰아 베기(힘 9 가), 휩쓰는 기세(힘 28 가).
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


func _init(world: World) -> void:
	w = world
	cfg = w.data.balance.get("passive", {})


func _g() -> Growth:
	return w.player.growth


# ------------------------------------------------------------------ 피해 자리

## 내가 주는 피해에 곱하는 나무 몫 = 1 + 힘 길 + 피해 큰 칸(이 적에게 켜진 것).
func dmg_k(e: Enemy) -> float:
	var g := _g()
	var k := g.tree_stat("dmg")
	var cr := g.tree_node("str.crowd")
	if not cr.is_empty() and crowd_n(e) > int(cr.get("n", 6)):
		k += float(cr.get("dmg", 0.15))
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
	_spree(g)   # 처치는 누가 했든 셈(12-23 기획서 스레드: 터짐 처치도 기세에 — 싸워서 낫기·이어 달리기도 같게, 시트 03 패시브_규칙 no_chain)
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
	_q.clear()
	_chain_at.clear()
	_kills_at.clear()
	_crowd.clear()
	w.player.spree_t = 0.0


func tick(dt: float) -> void:
	var p := w.player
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
	var amt := float(it["hp"]) * float(sp[1])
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

func _spree(g: Growth) -> void:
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
		w.player.spree_t = float(nd.get("t", 3.0))   # 켜진 동안 또 채우면 시간만 다시
		w.player.spree_k = float(nd.get("speed", 0.2))
