class_name FoeRules
extends RefCounted
## 이름 있는 적의 그 싸움에만 있는 규칙(기획서 18 7·8장, 시트 05 「보스_고유규칙」). 수치 = balance named.rules.<적>. 보스의 것은 BossRules.
##  사냥개 다루는 가스(chain_gas, names): 부른 이름 — 둘레의 개는 이름이 불릴 때까지 물지 않고 돈다. every초마다 한 마리를 부르고,
##    불린 개만 hold초 동안 덤빈다. 개마다 이름과 목줄 색이 정해져 있다. 불린 개를 그사이 쓰러뜨리면 그는 stun초 말을 잃는다.
##  값 매기는 보른(chain_tally, debt): 빚 장부 — 그에게 맞을 때마다 한 줄이 적힌다. full줄이면 장부 넘기기(move)가 다음 차례를 제치고 온다
##    (한 싸움에 max번, again초에 한 번). 차례표 한 바퀴를 안 맞고 넘기면 off줄이 지워지고, 장부를 넘기는 동안 tear번 치면 한 줄이 찢긴다.
##    줄이 많을수록 다 넘긴 뒤에도 오래 들여다본다(한 줄에 slow초) — 그때가 틈이다.
##  깃발 없는 기수(hama_flagless, shade): 깃대 그림자 — 그림자 n줄이 늘 땅의 같은 쪽(deg부터 고르게)으로 누워 그를 따라다닌다.
##    기술의 shade 칸이 붙은 판정은 그 그림자를 따라 나온다(줄은 그쪽으로, 원은 그쪽 at m 앞에).
##  셋째 줄 방패(glim_row, beside): 옆자리 — 그의 왼쪽 빈자리에 t초 서 있으면 동료로 알고, 하던 기술을 마친 뒤 hold초 동안
##    방패를 앞으로만 든다(그동안은 덤비지 않는다). cd초마다, 한 싸움에 max번.
##  녹물 어미(rust_mother, roe): 물알 넷 — 물알이 붙은 쪽에서 때린 피해가 share만큼 쌓이면 그 물알이 터진다(왼앞·오른앞·왼뒤·오른뒤).
##    기술의 roe 칸이 붙은 판정은 그 물알이 남아 있을 때만 나온다. 녹물 속에 들어갔다 나오면 넷이 다시 찬다.
##  깨다 만 거상(cog_half, bales): 작은 것은 밟지 않도록 깎였다 — 둘레의 등짐 셋 곁은 손이 비켜 간다. 그 때문에 못 치면 비틀거리고 짐 하나가 넘어진다.
##  서리 등(cis_frost, rime): 제가 얼린 테두리가 남은 동안 그 위로 뛰어내리면 미끄러져 넘어간다.
##  얼음 낚는 자(cis_angler, holes): 뚫어 둔 구멍 곁에서 기술을 쓰면 입질로 알고 돌아서서 줄을 당긴다. 구멍 하나에 한 번.
##  기름칠하는 기계(cog_grease, stuck): 미끄러져 들이받다 담에 막히면 박혀서 스스로 못 나온다.
##  방패 든 맹세꾼 할베르(hama_halb, grave): 무덤을 등지지 않는다 — 방패를 든 동안 사람이 무덤 near 안에 서 있으면 only 하나만 쓴다.
##    단계가 넘어가면 방패가 깨지고(broken초 틈) 무덤도 지켜 주지 않는다. 쓰러지면 방패가 무덤에 기대어 선다.
##  하층 승강로 파수병(post_lift, rope): 추를 매단 줄을 쥔 동안(moves) 체력의 share만큼 맞으면 줄을 놓쳐 남은 추가 제 머리로 떨어진다.
##  명령을 기다리는 기관(post_order, wait): 기술 every개를 마칠 때마다 다음 명령을 기다리며 t초 멈춰 선다.
##    피리 부는 이벤은 피리(only)를 세 번 불 때마다 숨을 고르고, 태엽을 감는 이는 태엽이 다 풀려 굳는다(cue = 그 틈의 이름).
##  잿빛 왕 오슬란(oslan, doors): 문 넷 — 둘레에 열린 문 넷이 서 있다. 사람이 열린 문턱을 밟으면 하던 것을 버리고 걸어가 빗장을 지른다.
##    그동안(shut초) 등이 빈다. 닫힌 문은 다시 열리지 않고 길을 막는다. 둘째 단계의 문 넷 닫기(from)는 아직 열려 있는 문에서도 빗장이 뻗는다.
##  문서 지키는 파수장(bw_deed, case): 문서함 — 사람이 문서함 near 안에 들면 달려가 함을 감싸고 선다(move). 막는 앞이 함을 보고 굳으니 등이 빈다.
##    한 싸움에 max번. 절반 아래에서는 문서함이 넘어져 더는 지킬 것이 없다.
##  공방의 파수병 제7호(vt_seven, ticket): 대기 번호 — 싸움이 시작될 때 번호 하나를 받는다. 번호 부르기(move)에서는 둘레에 번호판 셋이 올라오고,
##    제 번호판 near 안에 서 있으면 내리찍기가 비켜 간다. 자리는 부를 때마다 섞인다.
##  곡괭이를 놓지 못한 톨(mn_tol, ear): 듣는 귀 — 귀를 댄 동안(move) 발소리가 나는 자리에 바위를 떨어뜨린다. 멈춰 서면(판정의 ear초)
##    못 듣고 제 등 너머를 무너뜨린다. 한 번에 need번 못 들으면 그쪽에 귀를 대고 t초 엎드려 있어 등이 빈다.
##  불 끄는 마딘(madin, wet): 젖은 땅 — 던진 물자루(from)가 터진 자리는 life초 젖어 있다. 굴린 장작(on)이 그 위(near m)를 지나려 하면 거기서 꺼지고,
##    제가 뒤집어쓴 김에 눈이 매워 t초 비틀거린다.

var _w: World
var foe: Enemy = null                ## 지금 싸우는 규칙 가진 적
var cfg: Dictionary = {}
var called: Enemy = null             ## 이름이 불린 개
var lines := 0                       ## 적힌 빚
var reads := 0                       ## 빚이 차서 장부를 넘긴 횟수
var _pack: Array[Enemy] = []
var _names: Dictionary = {}          ## 개의 id → 이름 번호. 쓰러진 개의 이름은 새로 온 개가 물려받는다(같은 이름 둘이 함께 서지 않게)
var _call_t := 0.0
var _hold_t := 0.0
var _call_i := -1
var _again := 0.0
var _lap := 0
var _lap_hit := false
var _reading := false
var _tear_at := 0
var _due := false
var grave := Vector2.INF             ## 할베르가 지키는 무덤
var _warned := false
var beside_t := 0.0                  ## 셋째 줄 방패의 옆자리에 서 있은 시간
var beside_n := 0
var _beside_cd := 0.0
var roe: Array[bool] = []            ## 녹물 어미의 물알마다 남아 있는가
var _roe_hurt: Array[float] = []
var _roe_hp := 0.0
var rime := {}                       ## 서리 등이 얼린 테두리 {pos, r0, r, t}
var holes: Array[Dictionary] = []    ## 얼음 낚는 자가 뚫은 구멍 {id, pos, t}
var _hole_n := 0
var _skilled := INF                  ## 지난 틱에 쓰던 기술이 얼마나 지났나(안 쓰면 INF): 줄었으면 새 기술이다
var bales: Array[Vector2] = []       ## 깨다 만 거상이 밟지 않으려는 등짐(아직 터지지 않은 것)
var _rope_hp := -1.0                 ## 줄을 쥐기 시작할 때의 체력(안 쥐었으면 음수)
var _done := 0                       ## 지난번 기다린 뒤로 마친 기술
var _busy := false                   ## 지난 틱에 기술을 쓰고 있었나
var spared: Array[Vector2] = []      ## 지금 그의 손이 비켜 가는 자리. World가 예고와 판정에서 비운다

var doors: Array[bool] = []          ## 오슬란의 문마다 아직 열려 있는가
var _to_door := -1                   ## 지금 닫으러 가는 문
var _to_t := 0.0
var case_on := false                 ## 문서함이 서 있다
var _hugs := 0                       ## 감싼 횟수
var _to_case := false
var wets: Array[Dictionary] = []     ## 마딘의 물자루가 적신 자리 {id, pos, t}
var _wet_n := 0
var _sink_t := 0.0                   ## 굴러가던 장작이 꺼지기까지
var _sink_at := Vector2.ZERO
var number := -1                     ## 받은 대기 번호(0부터)
var plates: Array[Vector2] = []      ## 올라온 번호판(번호 차례)


func load_map(w: World) -> void:
	_w = w
	foe = null   # 앞 지도의 적은 화면에도 없다
	_forget()


func _forget() -> void:   # 싸움이 끝나거나 물러났다
	if foe != null and foe.alive and lines > 0:
		_w.events.push(&"debt_line", {"id": foe.id, "n": 0, "how": "reset", "pos": foe.pos})
	if not rime.is_empty():
		_w.events.push(&"rime_gone", {"id": foe.id if foe != null else -1})
	while not holes.is_empty():
		_close_hole(holes.size() - 1)
	if not doors.is_empty() and foe != null:   # 닫힌 문은 싸움이 끝나면 치워진다(문틀만 남는다)
		for i in doors.size():
			_w.nav.set_gate("king_%d" % i, _leaf(foe, i), false)
		var done := not foe.alive or foe.state == Enemy.State.DEAD
		_w.events.push(&"king_doors", {"id": foe.id, "done": done})
		if done and doors.has(false):
			_w.events.push(&"king_door_open", {"id": foe.id, "pos": foe.pos})
	if case_on:
		_drop_case(false)
	doors.clear()
	_to_door = -1
	_to_case = false
	_hugs = 0
	number = -1
	plates.clear()
	_sink_t = 0.0
	for i in range(wets.size() - 1, -1, -1):
		_dry(i)
	foe = null
	cfg = {}
	called = null
	_pack.clear()
	_names.clear()
	lines = 0
	reads = 0
	_call_i = -1
	_again = 0.0
	_lap = 0
	_lap_hit = false
	_reading = false
	_due = false
	grave = Vector2.INF
	_warned = false
	beside_t = 0.0
	beside_n = 0
	_beside_cd = 0.0
	roe.clear()
	bales.clear()
	spared.clear()
	rime.clear()
	_skilled = INF
	_rope_hp = -1.0
	_done = 0
	_busy = false


func tick(dt: float) -> void:
	if foe == null:
		_find()
		return
	if cfg.has("grave") and (not foe.alive or foe.state == Enemy.State.DEAD):
		_w.events.push(&"shield_laid", {"pos": grave})
	if not foe.alive or foe.state in [Enemy.State.DEAD, Enemy.State.IDLE, Enemy.State.RETURN]:
		_forget()
		return
	if cfg.has("names"):
		_tick_names(cfg["names"], dt)
	if cfg.has("debt"):
		_tick_debt(cfg["debt"], dt)
	if cfg.has("beside"):
		_tick_beside(cfg["beside"], dt)
	if cfg.has("roe"):
		_tick_roe(cfg["roe"])
	if cfg.has("rime") and not rime.is_empty():
		rime["t"] = float(rime["t"]) - dt
		if float(rime["t"]) <= 0.0:
			_melt()
	if cfg.has("holes"):
		_tick_holes(cfg["holes"], dt)
	if cfg.has("rope"):
		_tick_rope(cfg["rope"], dt)
	if cfg.has("wait"):
		_tick_wait(cfg["wait"])
	if cfg.has("wet"):
		_tick_wet(cfg["wet"], dt)
	if cfg.has("ear"):
		_tick_ear(cfg["ear"])
	if cfg.has("doors"):
		_tick_doors(cfg["doors"], dt)
	if cfg.has("case"):
		_tick_case(cfg["case"], dt)
	if cfg.has("bales") and _again > 0.0:
		_again -= dt
		if _again <= 0.0:
			spared.assign(bales)
			_w.events.push(&"bales_lit", {"id": foe.id})


func _find() -> void:
	var rules: Dictionary = _w.data.section("named").get("rules", {})
	for e in _w.active:
		if e.named_id != "" and rules.has(e.named_id) and not e.state in [Enemy.State.DEAD, Enemy.State.IDLE, Enemy.State.RETURN]:
			foe = e
			cfg = rules[e.named_id]
			_lap = e.laps
			_call_t = float((cfg.get("names", {}) as Dictionary).get("first", 2.0))
			if cfg.has("grave"):
				grave = grave_of(e, cfg)
				_w.events.push(&"off_back", {"id": e.id})   # 물러났다 다시 온 그는 방패를 도로 들고 있다
			if cfg.has("roe"):
				_fill_roe()
			if cfg.has("bales"):
				bales = bales_of(e, cfg)
				spared.assign(bales)
				_w.events.push(&"bales_set", {"id": e.id})
			if cfg.has("ticket"):
				number = e.id % 3
				_w.events.push(&"ticket_given", {"id": e.id, "n": number, "pos": e.pos, "text": str(cfg["ticket"]["give"]) % str(cfg["ticket"]["words"][number])})
			if cfg.has("case"):
				case_on = true
				_again = float(cfg["case"]["first"])
				_w.nav.set_gate("deed_case", _case_shape(), true)
				_w.events.push(&"case_set", {"id": e.id})
			if cfg.has("doors"):
				doors.resize((cfg["doors"]["deg"] as Array).size())
				doors.fill(true)
				_again = float(cfg["doors"]["first"])
			return


## 단계가 넘어가는 때. 참 = 규칙이 그를 멈춰 세웠으니 여는 기술을 미룬다.
func at_phase(e: Enemy) -> bool:
	if e != foe or not cfg.has("grave"):
		return false
	e.daze("break", float(cfg["grave"]["broken"]))
	_w.events.push(&"off_broken", {"id": e.id, "pos": e.pos})
	return true


static func bales_of(e: Enemy, c: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for deg: float in c["bales"]["deg"]:
		out.append(e.home + Vector2.from_angle(deg_to_rad(deg)) * float(c["bales"]["r"]))
	return out


## 이 적의 판정이 비켜 갈 자리가 있나.
func spares(e: Enemy) -> bool:
	return e == foe and (cfg.has("bales") or cfg.has("ticket"))


func spare_r() -> float:
	return float((cfg.get("bales", cfg.get("ticket", {})) as Dictionary)["near"])


## 짐 곁에 선 이를 칠 뻔했다: 손을 비키다 비틀거린다. 그 짐은 터져 다시 지켜 주지 않는다.
func _spare(e: Enemy, o: Dictionary) -> void:
	var p := _w.player.pos
	var near := spared.filter(func(b: Vector2) -> bool: return b.distance_to(p) <= spare_r())
	if near.is_empty():
		return
	var bare := o.duplicate()
	bare.erase("safe")
	if not World.order_hits(bare, p, _w.player.radius):
		return
	var at: Vector2 = near[0]
	var c: Dictionary = cfg["bales"]
	_w.events.push(&"bale_spared", {"id": e.id, "i": bales_of(e, cfg).find(at), "pos": at})
	bales.erase(at)
	spared.clear()
	_again = float(c["again"])
	e.daze("spare", float(c["reel"]))



static func door_at(e: Enemy, c: Dictionary, i: int) -> Vector2:
	return e.home + Vector2.from_angle(deg_to_rad(float(c["doors"]["deg"][i]))) * float(c["doors"]["r"])


## 닫힌 문짝이 막는 자리(문에서 싸움터를 보는 쪽을 앞으로 한 얇은 네모).
func _leaf(e: Enemy, i: int) -> MapShape:
	var n := Vector2.from_angle(deg_to_rad(float(cfg["doors"]["deg"][i])))
	var s := n.orthogonal() * float(cfg["doors"]["half"])
	var p := door_at(e, cfg, i)
	return MapShape.make_poly(PackedVector2Array([p - s - n * 0.2, p + s - n * 0.2, p + s + n * 0.2, p - s + n * 0.2]), "door", 3.0)


## 열린 문턱을 밟으면 그가 닫으러 온다. 닿으면 빗장을 지르는 동안 등이 빈다.
func _tick_doors(c: Dictionary, dt: float) -> void:
	_again = maxf(_again - dt, 0.0)
	if _to_door < 0:
		if _again > 0.0 or foe.manner == null:
			return
		for i in doors.size():
			if doors[i] and _w.player.pos.distance_to(door_at(foe, cfg, i)) < float(c["near"]):
				_to_door = i
				_to_t = float(c["go"])
				var at := door_at(foe, cfg, i)
				foe.manner.errand = _w.nav.nearest_walkable(at + (foe.home - at).normalized() * float(c["stand"]), 1.5)
				var say: Array = c["say"]
				_w.events.push(&"king_door_go", {"id": foe.id, "i": i, "pos": at, "text": str(say[doors.count(false) % say.size()])})
				return
		return
	_to_t -= dt
	if foe.state != Enemy.State.CHASE:   # 쓰던 기술은 마저 쓴다
		return
	var door := door_at(foe, cfg, _to_door)
	if foe.manner.errand != Vector2.INF:
		if _to_t <= 0.0:   # 길이 막혀 못 갔다
			foe.manner.errand = Vector2.INF
			_to_door = -1
			_again = float(c["again"])
		return
	doors[_to_door] = false
	foe.facing = (door - foe.pos).angle()
	foe.daze("shut", float(c["shut"]))
	_w.nav.set_gate("king_%d" % _to_door, _leaf(foe, _to_door), true)
	if not _w.nav.walkable(_w.player.pos):   # 문턱에 선 이는 문짝에 밀려난다
		var out := _w.nav.nearest_walkable(_w.player.pos, 2.5)
		if out != Vector2.INF:
			_w.player.pos = out
	_w.events.push(&"king_door_shut", {"id": foe.id, "i": _to_door, "pos": door, "n": doors.count(false)})
	_to_door = -1
	_again = float(c["again"])


static func case_at(e: Enemy, c: Dictionary) -> Vector2:
	var at: Array = c["case"]["at"]
	return e.home + Vector2(float(at[0]), float(at[1]))


func _case_shape() -> MapShape:
	return MapShape.make_circle(case_at(foe, cfg), 0.55, "case", 1.9)


func _drop_case(fell: bool) -> void:
	case_on = false
	_w.nav.set_gate("deed_case", _case_shape(), false)
	_w.events.push(&"case_fell" if fell else &"case_set", {"id": foe.id, "pos": case_at(foe, cfg)})


## 문서함 곁에 들면 달려와 감싼다. 절반 아래로 넘어가면 함이 넘어진다.
func _tick_case(c: Dictionary, dt: float) -> void:
	_again = maxf(_again - dt, 0.0)
	if not case_on:
		return
	if foe.phase >= 2:
		foe.manner.errand = Vector2.INF
		_drop_case(true)
		return
	var box := case_at(foe, cfg)
	if not _to_case:
		if _again <= 0.0 and _hugs < int(c["max"]) and _w.player.pos.distance_to(box) < float(c["near"]):
			_to_case = true
			_to_t = float(c["go"])
			var from := (foe.pos - box).normalized() if foe.pos.distance_to(box) > 0.1 else Vector2.RIGHT
			foe.manner.errand = _w.nav.nearest_walkable(box + from * float(c["stand"]), 1.5)
			_w.events.push(&"case_touched", {"id": foe.id, "pos": box, "text": str((c["say"] as Array)[_hugs % (c["say"] as Array).size()])})
		return
	_to_t -= dt
	if foe.state != Enemy.State.CHASE or (foe.manner.errand != Vector2.INF and _to_t > 0.0):
		return
	_to_case = false
	_again = float(c["again"])
	if foe.manner.errand != Vector2.INF:   # 길이 막혀 못 갔다
		foe.manner.errand = Vector2.INF
		return
	_hugs += 1
	foe.facing = (box - foe.pos).angle()
	foe._start_move(foe._move_def(str(c["move"])), _w)


## 톨이 귀를 댔다: 듣기 시작할 때 한마디, 못 들을 때마다 알림, 끝까지 못 들었으면 두드리는 소리 쪽에 엎드린다.
func _tick_ear(c: Dictionary) -> void:
	var on := foe.state == Enemy.State.MOVE and str(foe.move.get("id", "")) == str(c["move"])
	if on and not _busy:
		lines = 0
		var say: Array = c["say"]
		_w.events.push(&"ear_listen", {"id": foe.id, "pos": foe.pos, "text": str(say[reads % say.size()])})
		reads += 1
	elif on and foe.unheard > lines:
		lines = foe.unheard
		_w.events.push(&"ear_miss", {"id": foe.id, "pos": foe.pos})
	elif _busy and not on and foe.state == Enemy.State.CHASE and lines >= int(c["need"]):
		_w.events.push(&"ear_fooled", {"id": foe.id, "pos": foe.pos, "text": str(c["found"])})
		foe.daze("hush", float(c["t"]))
	_busy = on


func _tick_wet(c: Dictionary, dt: float) -> void:
	for i in range(wets.size() - 1, -1, -1):
		wets[i]["t"] = float(wets[i]["t"]) - dt
		if float(wets[i]["t"]) <= 0.0:
			_dry(i)
	if _sink_t <= 0.0:
		return
	if foe.state != Enemy.State.MOVE:   # 굴리기 전에 끊겼다
		_sink_t = 0.0
		return
	_sink_t -= dt
	if _sink_t <= 0.0:
		var say: Array = c["say"]
		_w.events.push(&"log_doused", {"id": foe.id, "pos": _sink_at, "text": str(say[reads % say.size()])})
		reads += 1
		foe.daze("steam", float(c["t"]))


func _dry(i: int) -> void:
	_w.events.push(&"wet_gone", {"n": wets[i]["id"]})
	wets.remove_at(i)


## 굴릴 길에 젖은 땅이 있으면 장작은 거기까지만 간다. 겨눈 쪽은 그때 굳힌다.
func _roll_into_wet(e: Enemy, m: Dictionary, c: Dictionary) -> Dictionary:
	var to := (_w.player.pos - e.pos).normalized()
	var stop := INF
	for wet in wets:
		var off: Vector2 = wet["pos"] - e.pos
		var ahead := off.dot(to)
		if ahead > 0.0 and absf(off.cross(to)) <= float(c["near"]):
			stop = minf(stop, ahead)
	var sts: Array = m["strikes"]
	if stop > float(sts[-1]["at"]) + float(sts[-1]["r"]):
		return m
	var d := m.duplicate(true)
	d["turn"] = 0.0
	e.attack_dir = to
	var keep: Array = [d["strikes"][0]]
	for i in range(1, sts.size()):
		if float(sts[i]["at"]) + float(sts[i]["r"]) * 0.5 < stop:
			keep.append(d["strikes"][i])
	d["strikes"] = keep
	var roll: Dictionary = keep[0]["toss"]
	var way: Array = []
	var last := 0.0
	for p: Array in roll["path"]:
		if float(p[1]) >= stop:
			var gap := float((roll["path"] as Array)[1][0]) / (float((roll["path"] as Array)[1][1]) - float((roll["path"] as Array)[0][1]))
			last += maxf(stop - (float(way[-1][1]) if not way.is_empty() else 0.5), 0.0) * gap
			way.append([last, stop])
			break
		way.append(p)
		last = float(p[0])
	roll["path"] = way
	_sink_at = e.pos + to * stop
	_sink_t = (float(sts[0]["t"]) + last) * e.tempo + 0.05
	return d


## 번호판 셋을 사람이 선 쪽에 부채꼴로 깐다. 어느 자리에 어느 번호가 오는지는 부를 때마다 다르다.
func _lay_plates(e: Enemy, c: Dictionary, m: Dictionary) -> void:
	var to := (_w.player.pos - e.pos).angle()
	plates.clear()
	reads += 1
	for i in 3:
		var deg := float(c["deg"][(i * (1 + reads % 2) + e.id + reads) % 3])
		plates.append(_w.nav.nearest_walkable(e.pos + Vector2.from_angle(to + deg_to_rad(deg)) * float(c["r"]), 3.0))
	spared.assign([plates[number]])
	_w.events.push(&"ticket_call", {"id": e.id, "n": number, "pts": plates.duplicate(), "pos": plates[number], "t": float((m["strikes"] as Array)[0]["t"]) * e.tempo,
		"text": str(c["call"]) % str(c["words"][number])})


## 문 넷 닫기의 첫 박자: 제 앞의 한 줄에, 아직 열린 문마다 안쪽으로 뻗는 한 줄이 더해진다.
func _from_doors(m: Dictionary, c: Dictionary) -> Dictionary:
	var d := m.duplicate(true)
	var rows: Array = d["strikes"]
	var first := float(rows[0]["t"])
	var line: Dictionary = (rows[0] as Dictionary).duplicate()
	rows = rows.filter(func(s: Dictionary) -> bool: return float(s["t"]) > first)
	rows.push_front(line)
	for i in doors.size():
		if doors[i]:
			var bar := line.duplicate()
			bar.erase("ang")
			bar["hub"] = door_at(foe, cfg, i)
			bar["deg"] = float(c["deg"][i]) + 180.0
			bar["length"] = float(c["reach"])
			rows.push_front(bar)
	d["strikes"] = rows
	return d


func _melt() -> void:
	rime.clear()
	_w.events.push(&"rime_gone", {"id": foe.id})


## 서리 등의 판정: 테두리를 얼리면 자리를 적어 두고, 뛰어내린 자리가 그 위면 미끄러진다.
func _slip(e: Enemy, o: Dictionary) -> void:
	var c: Dictionary = cfg["rime"]
	var id := str(o.get("move", ""))
	if id == str(c["from"]):
		rime = {"pos": o["center"], "r0": float(o["r0"]), "r": float(o["r"]), "t": float(c["life"])}
		_w.events.push(&"rime_set", {"id": e.id, "pos": rime["pos"], "r0": rime["r0"], "r": rime["r"]})
	elif id == str(c["on"]) and not rime.is_empty() and e.state == Enemy.State.MOVE:
		var d := e.pos.distance_to(rime["pos"])
		if d >= float(rime["r0"]) - e.radius * 0.5 and d <= float(rime["r"]) + e.radius * 0.5:
			_w.events.push(&"foe_slipped", {"id": e.id, "pos": e.pos})
			_melt()
			e.daze("slip", float(c["t"]))


func _tick_holes(c: Dictionary, dt: float) -> void:
	_again = maxf(_again - dt, 0.0)
	for i in range(holes.size() - 1, -1, -1):
		holes[i]["t"] = float(holes[i]["t"]) - dt
		if float(holes[i]["t"]) <= 0.0:
			_close_hole(i)
	var p := _w.player
	var spent := p.act_t if p.act == Player.Act.SKILL else INF
	var began := spent < _skilled   # 기술을 잇달아 써도 하나하나 센다
	_skilled = spent
	if not began or _again > 0.0 or foe.state in [Enemy.State.GROGGY, Enemy.State.DEAD]:
		return
	for i in holes.size():
		var at: Vector2 = holes[i]["pos"]
		if minf(p.pos.distance_to(at), p.skill_spot.distance_to(at)) <= float(c["near"]):
			_again = float(c["again"])
			_w.events.push(&"hole_bite", {"id": foe.id, "pos": at})
			_close_hole(i)
			foe.daze("bite", float(c["t"]))
			return


func _close_hole(i: int) -> void:
	_w.events.push(&"hole_shut", {"n": holes[i]["id"]})
	holes.remove_at(i)


## 줄을 쥔 동안 세게 맞으면 놓친다: 아직 안 떨어진 추는 제 머리로 온다(판정은 daze가 거둔다).
func _tick_rope(c: Dictionary, dt: float) -> void:
	_again = maxf(_again - dt, 0.0)
	if foe.state != Enemy.State.MOVE or _again > 0.0 or not str(foe.move.get("id", "")) in (c["moves"] as Array):
		_rope_hp = -1.0
		return
	if _rope_hp < 0.0:
		_rope_hp = foe.hp
	if _rope_hp - foe.hp < foe.hp_max * float(c["share"]):
		return
	_rope_hp = -1.0
	_again = float(c["again"])
	_w.events.push(&"rope_lost", {"id": foe.id, "pos": foe.pos})
	foe.daze("rope", float(c["t"]))


## 기술을 every개 마칠 때마다 다음 명령을 기다린다. 끊긴 기술과, only가 있으면 거기 없는 기술은 세지 않는다.
func _tick_wait(c: Dictionary) -> void:
	var on := foe.state == Enemy.State.MOVE and (not c.has("only") or str(foe.move.get("id", "")) in (c["only"] as Array))
	if _busy and foe.state == Enemy.State.CHASE:
		_done += 1
		if _done >= int(c["every"]):
			_done = 0
			var say: Array = c["say"]
			_w.events.push(&"order_wait", {"id": foe.id, "pos": foe.pos, "text": str(say[reads % say.size()])})
			reads += 1
			foe.daze(str(c.get("cue", "wait")), float(c["t"]))
	_busy = on


## 내닫다 담에 막혔다(Enemy._tick_move). 참 = 박혔다.
func try_wedge(e: Enemy) -> bool:
	if e != foe or not cfg.has("stuck") or str(e.move.get("id", "")) != str(cfg["stuck"]["move"]):
		return false
	_w.events.push(&"foe_stuck", {"id": e.id, "pos": e.pos + e.attack_dir * e.radius, "dir": e.attack_dir})
	e.daze("stuck", float(cfg["stuck"]["t"]))
	return true


static func grave_of(e: Enemy, c: Dictionary) -> Vector2:
	var at: Array = c["grave"]["at"]
	return e.home + Vector2(float(at[0]), float(at[1]))


## p가 그의 왼쪽 옆자리인가.
static func beside(e: Enemy, p: Vector2, c: Dictionary) -> bool:
	var d := p - e.pos
	if d.length() > float(c["r"]):
		return false
	var left := -rad_to_deg(angle_difference(e.facing, d.angle()))
	return left >= float(c["arc"][0]) and left <= float(c["arc"][1])


## 옆자리가 지금 통하는가(쉬는 동안엔 화면의 칸도 흐리다).
func beside_ready() -> bool:
	return _beside_cd <= 0.0


func _tick_beside(c: Dictionary, dt: float) -> void:
	_beside_cd -= dt
	if foe.state == Enemy.State.GROGGY or _beside_cd > 0.0 or beside_n >= int(c["max"]):
		beside_t = 0.0
		return
	if beside(foe, _w.player.pos, c):
		beside_t += dt
	elif foe.state != Enemy.State.MOVE or foe.state_t < 0.5:
		beside_t = 0.0   # 기술 도중에 채운 자리는 그 기술이 끝날 때까지 기억한다
	if beside_t >= float(c["t"]) and foe.state == Enemy.State.CHASE:
		beside_t = 0.0
		_beside_cd = float(c["cd"])
		_w.events.push(&"enemy_say", {"id": foe.id, "text": str((c["say"] as Array)[beside_n % (c["say"] as Array).size()])})
		beside_n += 1
		foe.daze("beside", float(c["hold"]))
		foe.groggy_new = false   # 무력화가 아니다
		_w.events.push(&"row_joined", {"id": foe.id, "pos": foe.pos})


# ------------------------------------------------------------------ 물알 넷

func _fill_roe() -> void:
	roe.assign([true, true, true, true])
	_roe_hurt.assign([0.0, 0.0, 0.0, 0.0])
	_roe_hp = foe.hp
	_w.events.push(&"roe_full", {"id": foe.id, "pos": foe.pos})


## p에서 그를 때리면 닿는 물알(0 왼앞 · 1 오른앞 · 2 왼뒤 · 3 오른뒤).
static func roe_at(e: Enemy, p: Vector2) -> int:
	var d := p - e.pos
	var ang := angle_difference(e.facing, d.angle())
	return (0 if ang < 0.0 else 1) + (0 if absf(ang) < PI * 0.5 else 2)


func _tick_roe(c: Dictionary) -> void:
	if foe.gone:   # 녹물 속에서 다시 찬다
		if roe.has(false):
			_fill_roe()
		_roe_hp = foe.hp
		return
	var lost := _roe_hp - foe.hp
	_roe_hp = foe.hp
	if lost <= 0.0:
		return
	var i := roe_at(foe, _w.player.pos)
	if not roe[i]:
		return
	_roe_hurt[i] += lost
	if _roe_hurt[i] < foe.hp_max * float(c["share"]):
		return
	roe[i] = false
	_w.events.push(&"roe_burst", {"id": foe.id, "i": i, "pos": foe.pos})
	if foe.state == Enemy.State.CHASE:   # 기술을 하던 중이면 끝까지 한다
		foe.daze("pop", float(c["flinch"]))
		foe.groggy_new = false


## 터진 물알의 물결은 나오지 않는다.
func _with_roe(m: Dictionary) -> Dictionary:
	var gone := func(st: Dictionary) -> bool: return st.has("roe") and not roe[int(st["roe"])]
	if not (m["strikes"] as Array).any(gone):
		return m
	var d := m.duplicate(true)
	d["strikes"] = (d["strikes"] as Array).filter(func(st: Dictionary) -> bool: return not gone.call(st))
	return d


# ------------------------------------------------------------------ 부른 이름

## 이 적이 지금 덤벼도 되나(RuneTurns.ask).
func may(e: Enemy) -> bool:
	return foe == null or not cfg.has("names") or e == called or not e in _pack


## 개의 이름과 목줄 색 번호(-1 = 그의 개가 아니다).
func name_of(e: Enemy) -> int:
	return int(_names.get(e.id, -1))


func _free_name(c: Dictionary) -> int:
	var used := {}
	for o in _pack:
		if o.alive and o.state != Enemy.State.DEAD:
			used[name_of(o)] = true
	var most := (c["list"] as Array).size()
	for i in most:
		if not used.has(i):
			return i
	return _pack.size() % most


func _tick_names(c: Dictionary, dt: float) -> void:
	for o in _w.active:
		if o.kind == str(c["kind"]) and o.state != Enemy.State.DEAD and not o in _pack and o.pos.distance_to(foe.pos) < float(c["r"]):
			_names[o.id] = _free_name(c)
			_pack.append(o)
			_w.events.push(&"hound_named", {"id": o.id, "n": name_of(o)})
	if called != null:
		_hold_t -= dt
		if called.state == Enemy.State.DEAD or not called.alive:
			_w.events.push(&"hound_lost", {"id": foe.id})
			_call_t = float(c["stun"])
			called = null
		elif _hold_t <= 0.0:
			called = null
		return
	_call_t -= dt
	if _call_t > 0.0 or foe.state == Enemy.State.MOVE:   # 때리는 동안에는 부르지 않는다: 목소리가 난 뒤에는 개만 보면 된다
		return
	for k in _pack.size():
		var i := (_call_i + 1 + k) % _pack.size()
		var o := _pack[i]
		if o.alive and o.state != Enemy.State.DEAD:
			_call_i = i
			called = o
			_hold_t = float(c["hold"])
			_call_t = float(c["every"])
			o.wake()
			_w.events.push(&"hound_called", {"id": o.id, "by": foe.id, "n": name_of(o), "text": str((c["list"] as Array)[name_of(o)][0]) + str(c["cry"])})
			return


# ------------------------------------------------------------------ 빚 장부

func _tick_debt(c: Dictionary, dt: float) -> void:
	_again -= dt
	if foe.laps != _lap:   # 차례표 한 바퀴
		_lap = foe.laps
		if not _lap_hit and lines > 0:
			_write(maxi(lines - int(c["off"]), 0), "clear")
		_lap_hit = false
	var now := foe.state == Enemy.State.MOVE and str(foe.move.get("id", "")) == str(c["move"])
	if now and not _reading:
		_tear_at = foe.hits_taken + int(c["tear"])
	elif now and lines > 0 and foe.hits_taken >= _tear_at:
		_tear_at = foe.hits_taken + 999
		_write(lines - 1, "torn")
	elif _reading and not now and _due:   # 다 받아 냈다: 새 장을 편다
		_due = false
		_write(0, "read")
	_reading = now


func _write(n: int, how: String) -> void:
	lines = n
	_w.events.push(&"debt_line", {"id": foe.id, "n": n, "how": how, "pos": foe.pos})


## 적의 판정이 떨어졌다(World._resolve_order).
func struck(e: Enemy, o: Dictionary, landed: bool) -> void:
	if e != null and e == foe and o.has("safe") and cfg.has("bales") and not landed and e.state == Enemy.State.MOVE:
		_spare(e, o)
	if e != null and e == foe and cfg.has("rime") and not o.has("lingering"):
		_slip(e, o)
	if e != null and e == foe and cfg.has("holes") and str(o.get("move", "")) == str(cfg["holes"]["move"]):
		_hole_n += 1
		holes.append({"id": _hole_n, "pos": o["center"], "t": float(cfg["holes"]["life"])})
		_w.events.push(&"hole_open", {"id": e.id, "n": _hole_n, "pos": o["center"]})
	if e != null and e == foe and cfg.has("wet") and str(o.get("move", "")) == str(cfg["wet"]["from"]) and not o.has("lingering"):
		_wet_n += 1
		wets.append({"id": _wet_n, "pos": o["center"], "t": float(cfg["wet"]["life"])})
		_w.events.push(&"wet_set", {"id": e.id, "n": _wet_n, "pos": o["center"], "r": float(o["r"]), "life": float(cfg["wet"]["life"])})
	if not landed or e == null or e != foe or not cfg.has("debt") or o.has("lingering"):
		return
	_lap_hit = true
	var full := int(cfg["debt"]["full"])
	if lines < full:
		_write(lines + 1, "full" if lines + 1 == full else "add")


## 차례표보다 먼저 할 기술(없으면 빈 것).
func lure(e: Enemy) -> Dictionary:
	if e != foe:
		return {}
	if cfg.has("grave"):
		var g: Dictionary = cfg["grave"]
		if e.phase >= 2 or _w.player.pos.distance_to(grave) >= float(g["near"]):
			return {}
		if not _warned:
			_warned = true
			_w.events.push(&"enemy_say", {"id": e.id, "text": str(g["say"])})
		return e._move_def(str(g["only"]))
	if not cfg.has("debt"):
		return {}
	var c: Dictionary = cfg["debt"]
	if lines < int(c["full"]) or reads >= int(c["max"]) or _again > 0.0:
		return {}
	return e._move_def(str(c["move"]))


## 기술을 시작할 때: 적힌 줄만큼 장부를 더 오래 들여다본다.
func shape_move(e: Enemy, m: Dictionary) -> Dictionary:
	if e == foe and cfg.has("shade"):
		return _along_shade(e, m, cfg["shade"])
	if e == foe and cfg.has("roe") and roe.size() == 4:
		return _with_roe(m)
	if e == foe and cfg.has("ticket") and str(m.get("id", "")) == str(cfg["ticket"]["move"]):
		_lay_plates(e, cfg["ticket"], m)
		return m
	if e == foe and cfg.has("wet") and str(m.get("id", "")) == str(cfg["wet"]["on"]):
		return _roll_into_wet(e, m, cfg["wet"])
	if e == foe and cfg.has("case") and str(m.get("id", "")) == str(cfg["case"]["move"]):   # 낱장은 그가 아니라 문서함 둘레로 쏟아진다
		var h := m.duplicate(true)
		for st: Dictionary in h["strikes"]:
			st["hub"] = case_at(e, cfg)
			st["deg"] = 0.0
		return h
	if e == foe and cfg.has("doors") and str(m.get("id", "")) == str(cfg["doors"]["from"]):
		return _from_doors(m, cfg["doors"])
	if e != foe or not cfg.has("debt") or str(m.get("id", "")) != str(cfg["debt"]["move"]):
		return m
	var c: Dictionary = cfg["debt"]
	if lines >= int(c["full"]) and reads < int(c["max"]) and _again <= 0.0:
		reads += 1
		_again = float(c["again"])
		_due = true
	var d := m.duplicate(true)
	d["time"] = float(m["time"]) + float(c["slow"]) * float(lines)
	return d


func _along_shade(e: Enemy, m: Dictionary, c: Dictionary) -> Dictionary:
	if not (m["strikes"] as Array).any(func(st: Dictionary) -> bool: return st.has("shade") and not st["shade"] is Dictionary):   # 사전 shade는 화면의 몸이다(ShadeView)
		return m
	var d := m.duplicate(true)
	for st: Dictionary in d["strikes"]:
		if st.has("shade") and not st["shade"] is Dictionary:
			var deg := float(c["deg"]) + 360.0 / float(c["n"]) * float(st["shade"])
			st["deg"] = deg
			st["hub"] = e.pos + Vector2.from_angle(deg_to_rad(deg)) * float(st.get("at", 0.0))
	return d
