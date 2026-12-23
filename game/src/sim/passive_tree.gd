class_name PassiveTree
extends RefCounted
## 패시브 나무가 싸움에서 하는 일(12-23 성훈 님 카드 「A 패시브 나무 하나」, 시트 03 패시브_나무·패시브_규칙, balance passive).
## 점수·고른 칸은 Growth(tree_pts·tree_node)가 가지고, 1점 몫 가운데 생명·룬빛·치명·회피 대기·기술 넓이는 Player가 읽는다.
## 여기 있는 것:
##  - 피해 자리(dmg_k): 힘 길 1점마다 +0.5% + 피해를 올리는 큰 칸을 한데 더한 뒤 한 번 곱함(무기 숙련과 같은 자리, 장비 룬 줄과는 곱).
##  - 터지는 적 · 큰 폭발 · 연쇄 폭발(힘 4·18·40 가): 쓰러진 적이 제 최대 생명의 몫으로 둘레를 친다. 단 = 고른 터짐 칸의 수.
##  - 몰아 베기(힘 9 가), 휩쓰는 기세(힘 28 가).
##  - 더 튀는 자동 룬(지능 4 가: 자동 룬 피해 + · 맞은 적 둘레 둘에게 같은 세기) · 물드는 자동 룬(지능 18 가: 기술을 쓴 뒤 몇 초 동안
##    자동 룬이 그 기술의 색으로 터짐). 번갈아 쓰기(9 가)·빠른 맺음(28 가)·세 번째는 두 번(40 가)은 Player·World가 기술을 쓸 때.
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


func _init(world: World) -> void:
	w = world
	cfg = w.data.balance.get("passive", {})


func _g() -> Growth:
	return w.player.growth


# ------------------------------------------------------------------ 피해 자리

## 내가 주는 피해에 곱하는 나무 몫 = 1 + 힘 길 + 피해 큰 칸(이 적에게 켜진 것 · 자동 룬이면 더 튀는 자동 룬).
func dmg_k(e: Enemy, src := "") -> float:
	var g := _g()
	var k := g.tree_stat("dmg")
	var cr := g.tree_node("str.crowd")
	if not cr.is_empty() and crowd_n(e) > int(cr.get("n", 6)):
		k += float(cr.get("dmg", 0.15))
	if src == "auto":
		k += float(g.tree_node("int.auto_jump").get("dmg", 0.0))
	k += w.player.life_power_k()   # 몸이 곧 힘(체력 28 가)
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
	_spree(g)   # 처치는 누가 했든 셈(12-23 기획서 스레드: 터짐 처치도 기세에 — 싸워서 낫기·이어 달리기도 같게, 시트 03 패시브_규칙 no_chain)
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
	_hit_seen = w.player.hit_taken_n
	_cheat_seen = w.player.cheat_n
	_color_at.clear()
	skill_t = -99.0
	_q.clear()
	_chain_at.clear()
	_kills_at.clear()
	_crowd.clear()
	w.player.spree_t = 0.0


func tick(dt: float) -> void:
	var p := w.player
	_tick_vit(dt)
	if p.cast_n != _cast_seen:   # 기술을 쓴 순간(물드는 자동 룬이 그 색을 씀)
		_cast_seen = p.cast_n
		if p.act == Player.Act.SKILL:
			skill_t = w.time
			skill_key = p.skill_key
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
			_deal(nx, amount * float(jp.get("share", 1.0)), e.pos, key, "jump")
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
				n += 1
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
			_deal(nx, amount * float(an.get("share", 0.7)), e.pos, key, "arc", src)
		if pts.size() > 1:
			arcs += pts.size() - 1
			w.events.push(&"tree_arc", {"pts": pts, "src": src})
	var fr := g.tree_node("agi.free_recast")
	var p := w.player
	if died and not fr.is_empty() and src == "skill" and key != &"ult" and p.skills.has(key) and w.time >= _free_ready \
			and not (p.cast_free and key == p.skill_key):
		_free_ready = w.time + float(fr.get("cd", 6.0))
		p.free_recast(key, float(fr.get("window", 3.0)))
		w.events.push(&"tree_free", {"key": key, "pos": p.pos, "window": float(fr.get("window", 3.0))})


## 큰 칸이 주는 피해 하나(치명·배수 없이 그 세기 그대로). src = 셈에 넣을 자리(자동 룬이 만든 튐·물듦 = auto, 튀는 치명타 = 처음 친 것). 쓰러뜨렸으면 true.
func _deal(o: Enemy, amt: float, from: Vector2, key: StringName, how: String, src := "auto") -> bool:
	var dir := (o.pos - from).normalized() if o.pos.distance_squared_to(from) > 0.01 else Vector2.RIGHT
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
