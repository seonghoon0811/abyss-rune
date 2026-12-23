class_name Troops
extends RefCounted
## 여섯째 징발군의 싸움(g1.3.434, 성훈 님 12-23 「마릿수는 구체적으로 정하는 것보다 정말 군대 느낌으로 만들어줘」). 숫자는 balance.json의 troops.
## 망자는 저마다 달려들지만 징발군은 조로 움직인다. 적 종류에 post(맡은 자리)가 적힌 적이 있는 무리가 한 조다.
##  순찰: 두 줄로 발을 맞춰 걷고, 끝에 닿으면 멈춰 섰다가 돌아온다. 흩어져 서 있는 병사가 없다.
##  줄 세우기: 나를 보면 form초 동안 방패를 앞줄에 세우고 석궁과 추출병은 그 뒤로 든다. 이때 덤비면 줄이 서기 전에 깰 수 있다.
##  밀고 오기: 줄은 함께 천천히 다가오고 천천히 돈다 → 옆이나 뒤로 돌아 들어가면 방패가 소용없다.
##  나팔: 조장이 끝까지 불면 가까운 다른 조가 달려온다. 부는 동안 조장을 묶거나 크게 다치게 하면 끊긴다.
##  물러남: 조장이 쓰러지거나 반으로 줄면 한 번, 가까운 조에게 물러나 합친다. 합칠 조가 없으면 끝까지 싸운다.
##  추출병은 쓰러진 병사에게 룬을 넣어 일으키고, 기록병은 싸우지 않고 옆 조로 달아나 알린다.
## 참고: Gears of War 계열 분대 AI·배틀리언(moddb Battalions and Shamans — 조장이 자리를 정하고, 조장이 쓰러지면 흐트러지고, 남은 병사는 가까운 조로 물러난다),
## Halo 3(조마다 한 가지 할 일을 함께 맡는다).

enum Phase { POST, FORM, LINE, CALLED, FALL }

class Squad:
	var pack := 0
	var phase := Phase.POST
	var t := 0.0
	var at := Vector2.ZERO              ## 줄의 가운데(앞줄)
	var dir := Vector2.RIGHT            ## 줄이 보는 쪽
	var size0 := 0
	var fresh := true                   ## 아직 자리에 서 본 적이 없다
	var wary := false                   ## 싸우는 소리를 듣고 방패를 세워 이쪽을 보고 있다(깨어 싸우는 조의 수에는 끝이 있다)
	var still := false                  ## 순찰하지 않고 선 자리를 지키다가, 멀리서 깨면 뛰어온다(수레를 지키는 병사)
	var fell := false                   ## 이미 한 번 물러났다
	var blown := false                  ## 나팔을 끝까지 불었다
	var horn_cd := 0.0
	var fought := 0.0
	var route: Array[Vector2] = []      ## 순찰길
	var leg := 0
	var rest := 0.0
	var goal: Squad = null              ## 물러나 합칠 조
	var row: Array[Enemy] = []          ## 살아 있는 병사(자리 차례)
	var slot := {}                      ## 적 번호 → 줄에서의 자리 [옆으로, 뒤로]


var squads := {}                        ## 무리 번호 → Squad
var _seen := -1


func cfg(w: World) -> Dictionary:
	return w.data.section("troops")


static func of(e: Enemy) -> bool:
	return e.post != ""


func reset() -> void:
	squads.clear()


func squad_of(e: Enemy) -> Squad:
	return squads.get(e.pack) if e.post != "" else null


## 한 칸에 한 번(적들이 움직이기 전).
func tick(w: World) -> void:
	for sq: Squad in squads.values():
		sq.row.clear()
	for e in w.active:
		if e.post == "" or e.state == Enemy.State.DEAD:
			continue
		var sq: Squad = squads.get(e.pack)
		if sq == null:
			sq = _found(e, w)
		sq.row.append(e)
	for sq: Squad in squads.values():
		_keep_bodies(sq, w)
		if not sq.row.is_empty():
			_tick_squad(sq, w)


## 유리통이 남은 추출병이 살아 있는 동안은 쓰러진 병사의 몸이 keep_body초까지 남는다.
func _keep_bodies(sq: Squad, w: World) -> void:
	var able := false
	for e in sq.row:
		able = able or (e.post == "draw" and e.vials > 0)
	for o: Enemy in w.pack_of(sq.pack):
		if o.state != Enemy.State.DEAD or not o.alive:
			o.kept = false
			o.lain = 0.0
			continue
		o.kept = able and can_raise(o) and o.lain < float(cfg(w)["keep_body"])
		o.lain += w.dt
		if o.kept:
			o.dead_t = minf(o.dead_t, 1.4)


static func can_raise(o: Enemy) -> bool:
	return o.post in ["shield", "bow", "catch"] and o.rank == "normal" and not o.raised


func _found(e: Enemy, w: World) -> Squad:
	var sq := Squad.new()
	sq.pack = e.pack
	sq.at = Watch._middle(w.pack_of(e.pack))
	sq.dir = Vector2.from_angle(e.home_facing)
	sq.size0 = w.pack_of(e.pack).size()
	squads[e.pack] = sq
	return sq


## 정해진 자리를 지키는 한 조로 묶는다(프롤로그의 수레): 나를 볼 때까지 저마다 선 자리에 있다가 함께 줄을 세운다.
func stand(row: Array[Enemy], w: World) -> void:
	for i in range(1, row.size()):
		w.join_pack(row[i], row[0].pack)
	_found(row[0], w).still = true


func _tick_squad(sq: Squad, w: World) -> void:
	var c := cfg(w)
	sq.t += w.dt
	sq.horn_cd = maxf(sq.horn_cd - w.dt, 0.0)
	var up := false
	var home := 0
	for e in sq.row:
		if (e.state == Enemy.State.IDLE and e.duty == "") or e.duty == "feud" or e.duty == "stand":   # 수비대와 싸우거나 나팔 소리에 멈춰 선 병사는 나를 본 것이 아니다
			home += 1
		elif e.state != Enemy.State.RETURN:
			up = true
	match sq.phase:
		Phase.POST:
			if up:
				_form(sq, w)
			else:
				_patrol(sq, w)
		Phase.FORM, Phase.LINE:
			if home == sq.row.size():
				_stand_easy(sq)
				return
			sq.fought += w.dt
			_steer(sq, w)
			if sq.phase == Phase.FORM and sq.t >= float(c["form"]):
				sq.phase = Phase.LINE
				sq.t = 0.0
			if not _fall_back(sq, w):
				_horn(sq, w)
		Phase.CALLED:
			_arrive(sq, w)
		Phase.FALL:
			_merge(sq, w)


func _stand_easy(sq: Squad) -> void:
	sq.phase = Phase.POST
	sq.t = 0.0
	sq.fought = 0.0
	sq.route.clear()
	sq.at = Watch._middle(sq.row)
	for e in sq.row:
		e.stance = "drill"


# ------------------------------------------------------------------ 순찰

## 두 줄 종대로 순찰길을 오간다. 자리 = 조장이 맨 앞, 방패, 석궁, 나머지 차례.
func _patrol(sq: Squad, w: World) -> void:
	if sq.still:
		return
	if sq.route.is_empty():
		_find_route(sq, w)
		_seat(sq, true)
		for e in sq.row:
			e.stance = "drill"
			var g := spot(sq, e)
			g = g if w.nav.walkable(g) else w.nav.nearest_walkable(g, 3.0)
			if sq.fresh and g != Vector2.INF and g.distance_to(w.player.pos) > 16.0:   # 지도에 처음 설 때부터 줄지어 있다
				e.teleport(g)
				e.home = g
				e.facing = sq.dir.angle()
				e.prev_facing = e.facing
		sq.fresh = false
	var wary := w.player.alive and sq.at.distance_to(w.player.pos) < float(cfg(w)["wary"]) and not w.can_wake(sq.pack)
	if wary != sq.wary:
		sq.wary = wary
		if wary:
			sq.dir = (w.player.pos - sq.at).normalized()
		_seat(sq, not wary)
		for e in sq.row:
			e.stance = "" if wary else "drill"
	if sq.slot.size() != sq.row.size():
		_seat(sq, not wary)
	if wary:   # 앞 조가 싸우는 동안 멀뚱히 걸어 다니지 않는다: 줄을 세우고 지켜본다
		sq.dir = _swing(sq.dir, (w.player.pos - sq.at).normalized(), float(cfg(w)["wheel"]) * w.dt)
		return
	if sq.route.size() < 2:
		return
	if sq.rest > 0.0:
		sq.rest -= w.dt
		return
	var to: Vector2 = sq.route[sq.leg]
	var d := to - sq.at
	if d.length() < 0.3:
		sq.leg = (sq.leg + 1) % sq.route.size()
		sq.rest = float(cfg(w)["halt"])
		_about(sq)
		return
	var want := d.normalized()
	sq.dir = _swing(sq.dir, want, 1.6 * w.dt)
	if sq.dir.dot(want) > 0.7:   # 뒤처진 병사를 기다리며 간다
		var late := 0.0
		for e in sq.row:
			late = maxf(late, e.pos.distance_to(spot(sq, e)))
		sq.at += want * minf(float(cfg(w)["march"]) * w.dt * clampf(1.6 - late * 0.4, 0.25, 1.0), d.length())


## 뒤로 돌아: 줄을 빙 돌리지 않고 선 자리에서 저마다 돌아서고, 조장만 새 앞으로 걸어 나온다.
func _about(sq: Squad) -> void:
	var deep := 0.0
	for id: int in sq.slot:
		deep = maxf(deep, (sq.slot[id] as Vector2).y)
	sq.at -= sq.dir * deep
	sq.dir = -sq.dir
	for e in sq.row:
		if e.post != "chief" and sq.slot.has(e.id):   # 막 합친 병사는 아직 자리가 없다
			var s: Vector2 = sq.slot[e.id]
			sq.slot[e.id] = Vector2(-s.x, deep - s.y)


## 순찰길: 선 자리에서 곧게 갈 수 있는 두 자리. 방이 좁으면 하나도 없을 수 있다(그러면 선 채로 지킨다).
func _find_route(sq: Squad, w: World) -> void:
	sq.route = [sq.at]
	sq.leg = 0
	var far := float(cfg(w)["patrol"])
	for i in 8:
		var a := sq.dir.angle() + TAU * float((i * 3) % 8) / 8.0
		for r: float in [far, far * 0.6]:
			var p := sq.at + Vector2.from_angle(a) * r
			var side := Vector2.from_angle(a + PI / 2.0) * 1.2
			if w.nav.walkable(p) and w.nav.line_clear(sq.at + side, p + side) and w.nav.line_clear(sq.at - side, p - side) and not w.in_safe(p):
				sq.route.append(p)
				sq.leg = 1
				if sq.fresh:
					sq.dir = Vector2.from_angle(a)
				return


func drill(e: Enemy, dt: float, w: World) -> void:
	var sq := squad_of(e)
	if sq == null or not sq.slot.has(e.id):
		return
	var g := spot(sq, e)
	var off := e.pos.distance_to(g)
	if off > (0.12 if sq.rest <= 0.0 and sq.route.size() > 1 else 0.35) and w.nav.walkable(g):
		e._go_toward(g, float(cfg(w)["march"]) * clampf(0.7 + off * 0.8, 0.6, 1.8), dt, w.nav, w, (w.tick + e.id) % Enemy.LOOK_EVERY == 0)
	else:
		e._turn(sq.dir.angle(), dt, 4.0)
	e.home = e.pos


# ------------------------------------------------------------------ 자리

const ORDER := {"chief": 0, "shield": 1, "bow": 2, "catch": 3, "draw": 4, "clerk": 5}


## 자리를 나눈다. march = 두 줄 종대, 아니면 싸우는 줄(방패 앞줄 · 석궁 뒷줄 · 포획병 두 끝 · 조장과 추출병은 맨 뒤).
func _seat(sq: Squad, march: bool) -> void:
	sq.slot.clear()
	if march:
		var by := sq.row.duplicate()
		by.sort_custom(func(a: Enemy, b: Enemy) -> bool: return int(ORDER.get(a.post, 9)) * 1000 + a.id % 1000 < int(ORDER.get(b.post, 9)) * 1000 + b.id % 1000)
		for i in by.size():
			var e: Enemy = by[i]
			if e.post == "chief" and i == 0:
				sq.slot[e.id] = Vector2(0.0, -1.7)
				continue
			var k := i - (1 if (by[0] as Enemy).post == "chief" else 0)
			sq.slot[e.id] = Vector2(0.62 if k % 2 == 0 else -0.62, 1.55 * float(k / 2))
		return
	var ranks := {"front": [], "back": [], "wing": [], "rear": []}
	for e in sq.row:
		(ranks[{"shield": "front", "bow": "back", "catch": "wing"}.get(e.post, "rear")] as Array).append(e)
	if (ranks["front"] as Array).is_empty() and (ranks["wing"] as Array).is_empty():
		ranks["front"] = ranks["rear"]
		ranks["rear"] = []
	var side := Vector2(-sq.dir.y, sq.dir.x)
	for name: String in ranks:   # 서로 엇갈려 뛰지 않게: 지금 왼쪽에 선 병사가 왼쪽 자리로
		(ranks[name] as Array).sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.pos.dot(side) < b.pos.dot(side))
	var put := func(list: Array, gap: float, back: float) -> void:
		for i in list.size():
			sq.slot[(list[i] as Enemy).id] = Vector2((float(i) - float(list.size() - 1) * 0.5) * gap, back)
	put.call(ranks["front"], 1.02, 0.0)
	put.call(ranks["back"], 1.7, 2.6)
	put.call(ranks["rear"], 2.2, 4.4)
	var half := 0.51 * float((ranks["front"] as Array).size()) + 1.5
	for i in (ranks["wing"] as Array).size():
		sq.slot[((ranks["wing"] as Array)[i] as Enemy).id] = Vector2((half + 1.3 * float(i / 2)) * (1.0 if i % 2 == 0 else -1.0), 0.8)


func spot(sq: Squad, e: Enemy) -> Vector2:
	var s: Vector2 = sq.slot.get(e.id, Vector2.ZERO)
	return sq.at - sq.dir * s.y + Vector2(-sq.dir.y, sq.dir.x) * s.x


static func _swing(d: Vector2, to: Vector2, most: float) -> Vector2:
	return d.rotated(clampf(d.angle_to(to), -most, most))


# ------------------------------------------------------------------ 줄

func _form(sq: Squad, w: World) -> void:
	sq.phase = Phase.FORM
	sq.wary = false
	sq.t = 0.0
	sq.rest = 0.0
	var mid := Watch._middle(sq.row)
	var d := w.player.pos - mid
	sq.dir = d.normalized() if d.length_squared() > 0.01 else sq.dir
	sq.at = mid + sq.dir * 1.2
	_seat(sq, false)
	for e in sq.row:
		e.stance = ""
		e.stowed = false
		if e.post == "chief":
			w.events.push(&"foe_cue", {"id": e.id, "cue": "order", "t": 1.3})
	w.events.push(&"troop_form", {"pack": sq.pack, "pos": sq.at, "n": sq.row.size()})


## 줄을 돌리고 민다: 도는 빠르기가 주인공이 둘레를 도는 것보다 느려서 옆을 내준다.
func _steer(sq: Squad, w: World) -> void:
	var c := cfg(w)
	var shields := 0
	for e in sq.row:
		if e.post == "shield":
			shields += 1
	if sq.slot.size() != sq.row.size():   # 쓰러진 자리를 메운다
		_seat(sq, false)
	var d := w.player.pos - sq.at
	var gap := d.length()
	if _running(sq, w):   # 자리를 지키던 조는 저마다 길을 찾아 뛰어온 다음 가까이서 줄을 세운다(줄째 곧게 가면 벽에 걸려 돌아섰다)
		sq.phase = Phase.FORM
		sq.t = 0.0
		sq.at = Watch._middle(sq.row)
		sq.dir = d / gap
		for e in sq.row:
			e.stance = ""
		return
	if gap > 0.5:
		sq.dir = _swing(sq.dir, d / gap, float(c["wheel"]) * w.dt)
	if sq.phase == Phase.LINE and shields > 0:
		var keep := float(c["keep"])
		var step := clampf(gap - keep, -0.6, 1.0) * float(c["push"]) * w.dt
		var to := sq.at + sq.dir * step
		if w.nav.walkable(to):
			sq.at = to
	if gap > float(c["loose"]):   # 멀리 달아나면 줄째 뛰어 쫓는다
		var to := sq.at + d / gap * float(c["chase"]) * w.dt
		if w.nav.walkable(to):
			sq.at = to
		else:
			sq.at = Watch._middle(sq.row)


func _running(sq: Squad, w: World) -> bool:
	return sq.still and sq.at.distance_to(w.player.pos) > float(cfg(w)["loose"])


## 싸우는 병사 하나의 이번 칸. 돌려줌 = 줄이 움직였다(제멋대로 쫓지 않는다).
func lead(e: Enemy, dist: float, to_pl: Vector2, dt: float, w: World) -> bool:
	var sq := squad_of(e)
	if sq == null or not (sq.phase == Phase.FORM or sq.phase == Phase.LINE) or _running(sq, w):
		return false
	if e.post == "clerk":
		_flee(e, sq, dt, w)
		return true
	if e.post == "draw" and _tend(e, sq, dt, w):
		return true
	if not sq.slot.has(e.id):
		return false
	var g := spot(sq, e)
	var off := e.pos.distance_to(g)
	var look := (w.tick + e.id) % Enemy.LOOK_EVERY == 0
	if sq.phase == Phase.LINE:
		match e.post:
			"shield":
				if dist < e.near_d + 0.9 and e.cd_t <= 0.0:
					return false   # 닿는 곳에 왔으면 찌른다(차례는 RuneTurns)
			"bow":
				if e.cd_t <= 0.0 and dist < w.turns.shot_range() and off < 3.0:
					return false
			"catch":
				if e.cd_t <= 0.0 and dist < 9.0:
					return false   # 줄을 벗어나 옆으로 파고든다
			"chief", "draw":
				if dist < 3.2:
					return false
		if sq.slot.size() <= 1:
			return false
	if not w.nav.walkable(g):
		return false
	if off > 1.6:
		e._go_toward(g, e.run_speed, dt, w.nav, w, look)
	elif e.stance == "braced" and e.brace_t > 0.0:   # 방패를 땅에 찍어 세우는 동안은 버틴다
		e.brace_t -= dt
		e._turn(sq.dir.angle(), dt, 5.0)
	elif e.post == "shield" and e.stance == "" and off < 0.35:   # 제자리에 닿은 병사부터 차례로 찍는다
		e.stance = "braced"
		e.brace_t = 0.7
		w.events.push(&"foe_cue", {"id": e.id, "cue": "form", "t": 0.7})
	elif off > 0.15:
		e.sidestep(g, clampf(off * 2.4, 0.5, e.run_speed), sq.dir, dt, w.nav)
	else:
		var face := sq.dir if e.post == "shield" else to_pl
		e._turn(face.angle(), dt, 5.0)
	return true


# ------------------------------------------------------------------ 나팔

func _chief(sq: Squad) -> Enemy:
	for e in sq.row:
		if e.post == "chief":
			return e
	return null


## 불러올 수 있는(물러나 합칠 수 있는) 가장 가까운 조: 아직 쉬고 있고 걸어서 닿는 곳.
func _near(sq: Squad, w: World, far: float) -> Squad:
	var best: Squad = null
	var bd := far
	for o: Squad in squads.values():
		if o == sq or o.phase != Phase.POST or o.row.is_empty():
			continue
		var d := o.at.distance_to(sq.at)
		if d < bd:
			var way := w.nav.path_length(sq.at, o.at)
			if way > 0.0 and way < far * 1.6:
				bd = d
				best = o
	return best


func _horn(sq: Squad, w: World) -> void:
	if sq.blown or sq.horn_cd > 0.0 or sq.phase != Phase.LINE:
		return
	var c := cfg(w)
	var lost := 1.0 - float(sq.row.size()) / float(maxi(sq.size0, 1))
	if sq.fought < float(c["horn_after"]) and lost < 0.25:
		return
	var ch := _chief(sq)
	if ch == null or ch.state != Enemy.State.CHASE or ch.duty != "" or _near(sq, w, float(c["call_r"])) == null:
		return
	ch.set_duty("horn", float(c["horn"]))
	ch.duty_hp = ch.hp - ch.hp_max * float(c["horn_break"])
	w.events.push(&"foe_cue", {"id": ch.id, "cue": "horn", "t": float(c["horn"]) + 0.3})
	w.events.push(&"troop_horn", {"id": ch.id, "pos": ch.pos, "time": float(c["horn"])})


## 조장의 나팔 한 칸(Enemy._tick_duty가 부른다). 묶이거나 크게 다치면 끊긴다.
func horn_tick(e: Enemy, dt: float, w: World) -> void:
	var sq := squad_of(e)
	var c := cfg(w)
	if e.hp < e.duty_hp or (e.state == Enemy.State.HURT and e.hurt_t > Enemy.HURT_TIME):
		e.duty = ""
		if sq != null:
			sq.horn_cd = float(c["horn_cd"])
		w.events.push(&"foe_cue", {"id": e.id, "cue": "", "t": 0.0})
		w.events.push(&"troop_horn_cut", {"id": e.id, "pos": e.pos})
		return
	if e.state == Enemy.State.HURT:
		e.hurt_t -= dt
		if e.hurt_t <= 0.0:
			e._enter(Enemy.State.CHASE)
	e._turn((w.player.pos - e.pos).angle(), dt, 4.0)
	e.duty_t -= dt
	if e.duty_t > 0.0:
		return
	e.duty = ""
	if sq == null:
		return
	sq.blown = true
	var o := _near(sq, w, float(c["call_r"]))
	if o != null:
		call_up(o, sq.at, w)


## 조 하나가 부름을 받아 달려온다.
func call_up(o: Squad, to: Vector2, w: World) -> void:
	o.phase = Phase.CALLED
	o.t = 0.0
	o.blown = true   # 불려 온 조는 또 부르지 않는다
	var way := w.nav.find_path(o.at, to)
	for i in o.row.size():
		var e := o.row[i]
		e.leash = maxf(e.leash, 70.0)
		e.stance = ""
		e.stowed = true
		e.set_duty("march", 60.0, to, 0.12 * float(i / 2))
		e.duty_pace = float(cfg(w)["rush"])
		e.follow_path(way)
	w.events.push(&"troop_called", {"pos": o.at, "n": o.row.size()})


func _arrive(sq: Squad, w: World) -> void:
	var mid := Watch._middle(sq.row)
	if mid.distance_to(w.player.pos) > float(cfg(w)["join"]) and sq.t < 25.0:
		return
	for e in sq.row:
		e.stowed = false
		e.duty = ""
		e.home = e.pos
		if e.state != Enemy.State.HURT:
			e._enter(Enemy.State.CHASE)
	_form(sq, w)


# ------------------------------------------------------------------ 물러남

func _fall_back(sq: Squad, w: World) -> bool:
	if sq.fell or sq.size0 < 4:
		return false
	for e in sq.row:
		if e.rank == "named" or e.rank == "boss":
			return false   # 이름 있는 이가 선 조는 물러나 다른 조에 섞이지 않는다(베르한이 싸우다 사라졌다, g1.3.541)
	var c := cfg(w)
	var led := false
	for e: Enemy in w.pack_of(sq.pack):
		led = led or e.post == "chief"
	if not (led and _chief(sq) == null) and sq.row.size() > floori(float(sq.size0) * float(c["break_at"])):
		return false
	var o := _near(sq, w, float(c["fall_r"]))
	sq.fell = true
	if o == null:
		return false
	sq.phase = Phase.FALL
	sq.t = 0.0
	sq.goal = o
	var way := w.nav.find_path(sq.at, o.at)
	for i in sq.row.size():
		var e := sq.row[i]
		e.stowed = true
		e.leash = maxf(e.leash, 70.0)
		e.set_duty("march", 40.0, o.at, 0.0)
		e.duty_pace = float(c["rush"])
		e.follow_path(way)
	w.events.push(&"troop_fall", {"pack": sq.pack, "pos": sq.at, "n": sq.row.size()})
	return true


## 물러난 병사는 닿는 대로 그 조의 사람이 된다.
func _merge(sq: Squad, w: World) -> void:
	var o := sq.goal
	if o == null or o.row.is_empty():
		for e in sq.row:
			e.stowed = false
			e.end_duty()
		_stand_easy(sq)
		return
	for e: Enemy in sq.row.duplicate():
		if e.pos.distance_to(o.at) > 4.0 and sq.t < 30.0 and e.duty == "march":
			continue
		sq.row.erase(e)
		e.stowed = false
		e.duty = ""
		e.home = e.pos
		w.join_pack(e, o.pack, false)
		e._enter(Enemy.State.IDLE if o.phase == Phase.POST else Enemy.State.CHASE)
		o.row.append(e)
		o.size0 += 1
		o.fell = true   # 합친 조는 다시 물러나지 않는다
		_seat(o, o.phase == Phase.POST)
		e.stance = "drill" if o.phase == Phase.POST else ""


# ------------------------------------------------------------------ 기록병 · 추출병

## 기록병: 가까운 조가 있으면 달려가 알리고, 없으면 멀어지기만 한다.
func _flee(e: Enemy, sq: Squad, dt: float, w: World) -> void:
	var look := (w.tick + e.id) % Enemy.LOOK_EVERY == 0
	if e.run_to == null and look:
		e.run_to = _near(sq, w, float(cfg(w)["call_r"]))
	var o := e.run_to as Squad
	if o != null and o.phase == Phase.POST and not o.row.is_empty():
		if e.pos.distance_to(o.at) < 5.0:
			call_up(o, w.player.pos, w)
			e.run_to = null
			return
		e._go_toward(o.at, e.run_speed, dt, w.nav, w, look)
		return
	e.run_to = null
	var away := e.pos - w.player.pos
	if away.length() > 11.0:
		e._turn((-away).angle(), dt, 5.0)
		return
	for a: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var g := e.pos + away.normalized().rotated(a) * 3.0
		if w.nav.line_clear(e.pos, g):
			e._go_toward(g, e.run_speed, dt, w.nav, w, look)
			return
	e._turn((-away).angle(), dt, 5.0)


## 추출병: 쓰러진 병사 곁으로 가 draw초 동안 룬을 넣는다. 유리통 수(vials)만큼. 돌려줌 = 그 일을 하고 있다.
func _tend(e: Enemy, sq: Squad, dt: float, w: World) -> bool:
	if e.vials <= 0 or w.player.pos.distance_to(e.pos) < 2.6:
		return false
	var body := _fallen(e, w)
	if body == null:
		return false
	if e.pos.distance_to(body.pos) > 1.5:
		e._go_toward(body.pos, e.run_speed, dt, w.nav, w, (w.tick + e.id) % Enemy.LOOK_EVERY == 0)
		return true
	e.foe = body
	e.set_duty("draw", float(cfg(w)["draw"]))
	w.events.push(&"foe_cue", {"id": e.id, "cue": "draw", "t": float(cfg(w)["draw"]) + 0.35})
	w.events.push(&"troop_draw", {"id": e.id, "to": body.id, "pos": body.pos, "time": float(cfg(w)["draw"])})
	return true


func _fallen(e: Enemy, w: World) -> Enemy:
	var best: Enemy = null
	var bd := float(cfg(w)["draw_r"])
	for o: Enemy in w.pack_of(e.pack):
		if o.state != Enemy.State.DEAD or not o.kept or o.lain < 0.8:
			continue
		var d := o.pos.distance_to(e.pos)
		if d < bd:
			bd = d
			best = o
	return best


## 추출병의 한 칸(Enemy._tick_duty가 부른다). 맞으면 끊긴다.
func draw_tick(e: Enemy, dt: float, w: World) -> void:
	var body := e.foe
	if e.state == Enemy.State.HURT or body == null or not body.alive or body.state != Enemy.State.DEAD:
		e.duty = ""
		e.foe = null
		e.cd_t = maxf(e.cd_t, 1.0)
		w.events.push(&"foe_cue", {"id": e.id, "cue": "", "t": 0.0})
		if e.state != Enemy.State.HURT:
			e._enter(Enemy.State.CHASE)
		return
	body.lain = 0.0   # 룬을 넣는 동안은 몸이 스러지지 않는다
	e._turn((body.pos - e.pos).angle(), dt, 6.0)
	e.duty_t -= dt
	if e.duty_t > 0.0:
		return
	e.duty = ""
	e.foe = null
	e.vials -= 1
	body.stand_up(float(cfg(w)["draw_hp"]))
	w.events.push(&"troop_raised", {"id": body.id, "pos": body.pos})
