class_name ClassCombat
extends RefCounted
## 직업 전투 장치(g1.3.113, knowledge/claude/직업-3종-스킬-기준서-v1.md): 날아가는 판정(화살·룬 탄) · 바닥에 남는 것
## (신호 화살 빛 기둥 · 새벽 화살비 · 새긴 문자 · 등불 결계 · 불길) · 사냥감 표식 · 문자 읽기(겹치면 터짐).
## World가 하나 갖고 매 칸 tick()을 부른다. 피해 계산·사건은 World의 것을 그대로 쓴다(strike_area · hit_enemy).
## 위치는 땅 평면 Vector2(3D x, z), 시간은 초.

var w: World
var projectiles: Array[Dictionary] = []   ## {id, pos, prev, dir, speed, left, width, pierce, hit, mul, knock, stun, slow, mark, rune, src, key, style, explode_r, explode_mul, target}
var zones: Array[Dictionary] = []         ## {id, kind, key, src, pos, r, left, time, tick, tick_t, burn, mul, knock, stun, slow, light, vuln, ward_k, glyph}
var mark_id: int = -1                     ## 사냥감 표식이 붙은 적(-1 = 없음)
var mark_t: float = 0.0
## 쌍석궁(12-23): 달리며 표식 적을 맞혀 옆 적으로 번진 표식(적 id → 남은 초, kits.hx.mark_spread) — 표식과 같은 피해 배 ·
## 가시에 꿰인 적(찔레, 적 id → {t, q, key, src}) — 쏘아 맞히면 가시가 한 번 더 자라 둘레를 꿰뚫음
var marks2: Dictionary = {}
var thorns: Dictionary = {}
## 되풀이 시계(장판 틱·머무는 탄·잔상 등) 견줌 여유(g1.3.350): 0.1을 1/60씩 여섯 번 빼면 0이 아니라 1e-17쯤 남아 한 칸 늦던 것.
const TICK_EPS := 1e-6
## 쌍석궁 진화(g1.3.353): volleys = 잔상이 한 번 더 쏠 차례 [{t, z, en}](두 번째 신호) · revives = 다시 켜질 덫 [{t, p, pos, src, key, dir}]
## (되살아나는 덫) · rewind_pts = 기술마다 이어 터진 뇌관 자리(되감기는 불꽃 — 마지막이 터지면 거꾸로 한 번 더)
var volleys: Array[Dictionary] = []
var revives: Array[Dictionary] = []
var rewind_pts: Dictionary = {}
var _next: int = 1
var _last_dash_n: int = 0
var forms: GlyphForms                     ## 점등사 기술 변화의 규칙(12-24 — 자국·줄·빛칼·넘어지는 벽·글자 던지기)
var staff: StaffArts                      ## 점등사 지팡이 기술 장치(g1.3.308 — 등불·빛 줄기·문자 건너뛰기·문장·글자 물결·탑·달)

const HOMING_TURN := 7.0      ## 휘어 날아가는 화살·탄이 도는 빠르기(라디안/초)


func _init(world: World) -> void:
	w = world
	staff = StaffArts.new(world)
	forms = GlyphForms.new(world)


func clear() -> void:
	projectiles.clear()
	zones.clear()
	staff.clear()
	forms.clear()
	mark_id = -1
	mark_t = 0.0
	marks2.clear()
	thorns.clear()
	volleys.clear()
	revives.clear()
	rewind_pts.clear()
	_last_dash_n = w.player.dash_n if w.player != null else 0


func tick(dt: float) -> void:
	if mark_id >= 0:
		mark_t -= dt
		var me := w.enemy_by_id(mark_id)
		if mark_t <= 0.0 or me == null or not me.targetable():
			_drop_mark()
	for id: int in marks2.keys():
		marks2[id] = float(marks2[id]) - dt
		var m2 := w.enemy_by_id(id)
		if float(marks2[id]) <= 0.0 or m2 == null or not m2.targetable():
			marks2.erase(id)
			w.events.push(&"mark_clear", {"id": id, "spread": true})
	for id: int in thorns.keys():
		var th: Dictionary = thorns[id]
		th["t"] = float(th["t"]) - dt
		if float(th["t"]) <= 0.0:
			thorns.erase(id)
	for i in range(volleys.size() - 1, -1, -1):
		var vo: Dictionary = volleys[i]
		vo["t"] = float(vo["t"]) - dt
		if float(vo["t"]) <= 0.0:
			volleys.remove_at(i)
			_volley(vo["z"], vo["en"], vo["pts"])
	for i in range(revives.size() - 1, -1, -1):
		var rv: Dictionary = revives[i]
		rv["t"] = float(rv["t"]) - dt
		if float(rv["t"]) <= 0.0:
			revives.remove_at(i)
			add_zone(rv["p"], rv["pos"], str(rv["src"]), rv["key"], rv["dir"])
			w.events.push(&"trap_revive", {"pos": rv["pos"], "skey": rv["key"]})
	_tick_projectiles(dt)
	_tick_zones(dt)
	staff.tick(dt)
	forms.tick(dt)
	# 등불 결계 안이면 등불막이 빨리 찬다
	var wk := 1.0
	for z: Dictionary in zones:
		if float(z.get("ward_k", 0.0)) > 0.0 and w.player.pos.distance_to(z["pos"]) <= float(z["r"]):
			wk = maxf(wk, float(z["ward_k"]))
	w.player.ward_k = wk
	if w.player.dash_n != _last_dash_n:
		_last_dash_n = w.player.dash_n
		_on_dash()


# ------------------------------------------------------------------ 날아가는 판정

const HOLD_MIN := 3.0   ## 머무는 탄이 멈추는 가장 가까운 자리(m)

## 화살·탄 하나를 쏜다. p = {speed, range, width, pierce, mul, knock, stun, slow, mark, rune, style, explode_r, explode_mul, homing}.
func fire(from: Vector2, dir: Vector2, p: Dictionary, src: String, key: StringName, target := -1) -> Dictionary:
	var pr := {
		"id": _next, "pos": from, "prev": from, "dir": dir.normalized(), "speed": float(p.get("speed", 30.0)),
		"left": float(p.get("range", 15.0)), "width": float(p.get("width", 0.5)), "pierce": int(p.get("pierce", 0)),
		"hit": {}, "mul": float(p.get("mul", 1.0)), "knock": float(p.get("knock", 0.0)), "stun": float(p.get("stun", 0.0)),
		"slow": float(p.get("slow", 0.0)), "mark": bool(p.get("mark", false)), "rune": float(p.get("rune", 0.0)),
		"src": src, "key": key, "style": str(p.get("style", "arrow")), "explode_r": float(p.get("explode_r", 0.0)),
		"explode_mul": float(p.get("explode_mul", 0.0)), "target": target, "gave_rune": false,
		"explode_delay": float(p.get("explode_delay", 0.0)),   # 룬 터짐 화살: 박히고 반 박자 뒤 터짐(g1.3.387 룬 엮기 1판)
		# 되돌아오는 것(g1.3.181 선회검「팽이」): 사거리 끝(또는 벽)에서 몸 쪽으로 꺾어 돌아오며 다시 벤다, 손에 닿으면 끝
		"back": bool(p.get("back", false)), "back_mul": float(p.get("back_mul", p.get("mul", 1.0))), "returning": false, "age": 0.0,
		"back_stop": bool(p.get("back_stop", false)),   # 꿰뚫기가 다한 적에서도 돌아옴(고유 「일곱 갈래 바람길 깃」)
		# 길잡이 몸 기술(g1.3.189): 튕김(물수제비 — 맞힌 적에서 bounce_r m 안 다음 적으로 꺾임, 한 번마다 bounce_mul배),
		# 옆으로 밀침(돌개 — 길 밖으로 쳐냄), 꼭 치명타(매눈), 쫓음(자취 — 표식 적을 따라 휘고, 놓치면 다음 표식·가까운 적)
		"bounce": int(p.get("bounce", 0)), "bounce_r": float(p.get("bounce_r", 8.0)), "bounce_mul": float(p.get("bounce_mul", 1.0)),
		"bounce_n": 0, "side_knock": bool(p.get("side_knock", false)), "crit": bool(p.get("crit", false)),
		"seek": bool(p.get("seek", false)), "turn_rate": float(p.get("turn_rate", HOMING_TURN)),
		"seek_delay": float(p.get("seek_delay", 0.0)),   # 이 초 동안은 쏜 쪽으로 곧게(하늘로 솟는 동안) — 그 뒤 휘어 쫓음
		"leave": float(p.get("leave", 0.0)),   # 룬 변형 남김(g1.3.194): 끝난 자리에 장판이 leave초
		"flown": str(p.get("flown", "")),     # 룬 변형 날림: 근접 판정이 탄이 된 것(화면이 칼 기운 탄으로 그림)
		# 기술 진화(g1.3.195): hold 끝에서 머물며 갈아 냄 · then_proj 머문 뒤 이어 나가는 탄 · on_hit_pop 박힌 뒤 터짐 ·
		# hop_pop 튈 때마다 작게 터짐 · split_hop 처음 튈 때 둘로 · retrace 다 튄 뒤 거꾸로 되짚음 · rehit 돌아 나와 다시 박힘 ·
		# kill_seek 쓰러뜨리면 다음 적 · far_k 멀수록 아픔 · trail_z 지난 길에 장판
		"hold": p.get("hold", {}), "held": false, "hold_t": 0.0, "hold_tick": 0.0, "then_proj": p.get("then_proj", {}),
		"on_hit_pop": p.get("on_hit_pop", {}), "hop_pop": p.get("hop_pop", {}), "split_hop": int(p.get("split_hop", 0)),
		"retrace": float(p.get("retrace", 0.0)), "rehit": int(p.get("rehit", 0)), "kill_seek": int(p.get("kill_seek", 0)),
		"far_k": float(p.get("far_k", 0.0)), "trail_z": p.get("trail_z", {}), "trail_d": 0.0, "fam_d": 0.0,
		"from": from, "range0": float(p.get("range", 15.0)), "mul0": float(p.get("mul", 1.0)), "path": [],
		"is_last": bool(p.get("is_last", true)), "outer": bool(p.get("outer", true)), "si": int(p.get("si", -1)),
		"explode_keep": bool(p.get("explode_keep", false)),
		"explode_once": bool(p.get("explode_once", false)),   # 룬 터짐: 처음 맞힌 자리에서 한 번 터지고 계속 날아감
		"explode_all": bool(p.get("explode_all", false)),   # 직접 맞은 적도 터짐에 맞음(등불의 새벽·작은 태양 — 한 덩이가 닿아 터짐)
		# 활 몸 기술 고침(g1.3.294): retrace_step 되짚는 벼락 사이 초(0 = 한 번에) · mark_split 표식 적에서 튈 때 둘로 ·
		# sky_rain 끝난 뒤 지나온 길에 하늘 살이 n개 떨어짐
		"retrace_step": float(p.get("retrace_step", 0.07)), "mark_split": bool(p.get("mark_split", false)),
		"sky_rain": p.get("sky_rain", {}),
		"no_pop": bool(p.get("no_pop", false)),   # 쌍석궁: 쏘면 터지는 것(별·유탄·뇌관)을 지나가도 안 터뜨림(별을 박는 빛 살·잔상 살·받는 두 발) — g1.3.353 전엔 탄에 안 옮겨 늘 터뜨렸음
		# 활 전직(g1.3.297): grow_w 날아간 만큼 굵어짐(끝에서 1 + grow_w배) · star 끝에 맞힌 적 가운데 가장 단단한 적에게서 별이 터짐(샛별 저격)
		"grow_w": float(p.get("grow_w", 0.0)), "star": p.get("star", {}),
		# 검과 방패(12-23): catch = 다 튀고(또는 꽂히고) 손으로 돌아온 방패를 받는 순간 몸 둘레 충격 {r, mul, knock}
		"catch": p.get("catch", {}),
		# 대쇠뇌(12-23): stick 끝난 자리에 남는 장판(박힌 쇠못·쇳물 못) · lob 날아가는 동안 안 맞힘(쏘아 올린 포탄 — 떨어진 자리에서만
		# 터짐) · pulses 처음 맞힌 적 몸속의 고동 [{delay, r, mul, knock, stun, break, look}](심장 파쇄탄) · root 맞힌 적을 묶음(보스는
		# 느려짐) · bind 맞힌 적에 붙어 다니는 장판(거수 포박 사슬 — zone.bound) · carry 꿴 보통 적을 n까지 매달고 감(carry_m m까지 —
		# 더 끌면 적이 제 집 24m 밖으로 나가 물러나며 안 맞게 됨) ·
		# pierced_pop 끝난 뒤 꿴 적마다 한 번 터짐(한 적은 한 번 — 신살의 창)
		"stick": p.get("stick", {}), "lob": bool(p.get("lob", false)), "pulses": p.get("pulses", []), "root": float(p.get("root", 0.0)),
		"bind": p.get("bind", {}), "carry": int(p.get("carry", 0)), "carried": [], "carry_from": {}, "carry_m": float(p.get("carry_m", 8.0)),
		"pierced_pop": p.get("pierced_pop", {}),
	}
	if src == "skill" and float(p.get("aim_stop", 0.0)) > 0.0:
		# 대쇠뇌: 커서 자리에서 멈춰 박힘(관통 철추 쇠못·용광로 포탄) — aim_stop m보다 가까이는 안 멈춤, 사거리까지
		pr["left"] = clampf(from.distance_to(w.player.skill_cursor), minf(float(p["aim_stop"]), float(pr["left"])), float(pr["left"]))
		pr["range0"] = pr["left"]
	if src == "skill" and not (pr["hold"] as Dictionary).is_empty():
		# 머무는 것(폭풍을 꿰는 살·맴도는 칼·굴러가는 태양)은 커서 자리에서 멈춰 간다(g1.3.302). 예전엔 늘 사거리 끝(16m·8.5m)에서 멈춰
		# 회오리가 겨눈 적을 지나쳐 화면 밖에서 혼자 돌았다. 더 멀리 꿰려면 더 멀리 겨눈다.
		pr["left"] = clampf(from.distance_to(w.player.skill_cursor), minf(HOLD_MIN, float(pr["left"])), float(pr["left"]))
		pr["range0"] = pr["left"]
	_next += 1
	projectiles.append(pr)
	if (src == "combo" or src == "skill") and not bool(p.get("no_pluck", false)):   # 하늘을 매는 시위: 내가 쏠 때마다 줄이 떨림
		for z: Dictionary in zones:
			if not (z["strings"] as Dictionary).is_empty():
				z["plucks"] = int(z["plucks"]) + 1
	w.events.push(&"proj_fire", {"id": pr["id"], "pos": from, "dir": pr["dir"], "style": pr["style"], "src": src, "skey": key})
	return pr


## count발을 spread° 부채꼴로 고르게.
## turn(°) = 한 판정만 옆으로 틀어 쏨(소나기 연사의 흩어짐·자취 셋의 좌우). seek이면 표식 적(없으면 커서 둘레 적)을 쫓는다.
func fire_fan(from: Vector2, dir: Vector2, p: Dictionary, src: String, key: StringName) -> void:
	var n := maxi(int(p.get("count", 1)), 1)
	var spread := deg_to_rad(float(p.get("spread", 0.0)))
	var turn := deg_to_rad(float(p.get("turn", 0.0)))
	var tgt := -1
	if bool(p.get("seek", false)) and float(p.get("seek_strong", 0.0)) > 0.0:   # 거수 포박: 겨눈 자리 둘레에서 가장 센(큰) 적
		var st := pick_strong(w.player.skill_to, float(p["seek_strong"]), 1)
		tgt = st[0].id if not st.is_empty() else seek_target(w.player.skill_to, from)
	elif bool(p.get("seek", false)):
		var skip: Dictionary = w.mods.claimed if bool(p.get("seek_apart", false)) else {}
		tgt = aimed_target(w.player.skill_to, from) if bool(p.get("aimed", false)) else seek_target(w.player.skill_to, from, skip)   # 흩어진 자취: 저마다 다른 적
		if bool(p.get("seek_apart", false)) and tgt >= 0:
			w.mods.claimed[tgt] = true
	if bool(p.get("aimed", false)) and tgt >= 0:   # 한 적을 겨눈 큰 한 발(심장 파쇄탄·작살): 처음부터 그 적 쪽으로 — 빠른 탄은 휘어도 비껴가 버렸다
		var te := w.enemy_by_id(tgt)
		if te != null and te.pos.distance_to(from) > 0.3:
			dir = (te.pos - from).normalized()
	var spread_t: Array = []
	if p.get("seek_spread") is Dictionary:   # 별찌: 둘레 적에게 나눠 쫓음(표식 적은 셋, 나머지 하나씩, 남으면 한 적에 최대 max)
		spread_t = spread_targets(p["seek_spread"], n, from)
		spread_t.sort_custom(func(a: int, b: int) -> bool:   # 왼쪽 별은 왼쪽 적에게(엇갈려 가다 다른 적에 꽂히지 않게)
			var ea := w.enemy_by_id(a)
			var eb := w.enemy_by_id(b)
			return dir.angle_to(ea.pos - from) < dir.angle_to(eb.pos - from))
	var volley := {}   # 나눠 쫓는 한 묶음이 함께 세는 것: 적 id → 꽂힌 별 수
	var volley_max := maxi(int((p["seek_spread"] as Dictionary).get("max", 3)), int((p["seek_spread"] as Dictionary).get("mark", 3))) if p.has("seek_spread") else 0
	var q := p
	var styles: Array = p.get("styles", [])   # 쌍팽이·칼의 숲: 하나는 쇠, 나머지는 빛 칼(화면 모양만)
	if n > 2 or not styles.is_empty() or p.has("seek_spread"):
		q = p.duplicate()
	for i in n:
		var a := 0.0 if n == 1 else lerpf(-spread * 0.5, spread * 0.5, float(i) / float(n - 1))
		if n > 2:
			q["outer"] = i == 0 or i == n - 1
		if not styles.is_empty():
			q["style"] = str(styles[i % styles.size()])
		if p.has("seek_spread"):   # 받을 적이 없는 별은 쫓지 않고 겨눈 쪽으로 흩어짐
			q["seek"] = i < spread_t.size()
		var pr := fire(from + dir * 0.5, dir.rotated(a + turn), q, src, key, int(spread_t[i]) if i < spread_t.size() else (-1 if p.has("seek_spread") else tgt))
		if volley_max > 0:   # 받을 적이 없어 곧게 나는 별도 앞의 적을 맞힌다 → 묶음이 함께 세어 한 적에 max발까지(g1.3.578: 적 하나에 일곱 발쯤 꽂혔다)
			pr["volley"] = volley
			pr["volley_max"] = volley_max


## 쫓을 적: 사냥감 표식 → 커서 9m 안 가장 가까운 적 → 몸 16m 안 가장 가까운 적. 없으면 -1(곧게 날아감).
## 별찌(g1.3.294): n발을 둘레 r m 안 적에게 나눠 준다. 표식 적 mark발 → 커서에 가까운 차례로 하나씩 → 남으면 다시 돌며 한 적에 max발까지.
## one = 모두 한 적(한 별). 받을 적이 없는 화살은 -1(겨눈 쪽으로 날아감).
func spread_targets(sp: Dictionary, n: int, from: Vector2) -> Array:
	var aim := w.player.skill_to if w.player.skill_to != from else from + w.player.skill_dir * 6.0
	var cand: Array = []
	for c in w.hash.query(from, float(sp.get("r", 15.0)), 1.2):
		var e := c as Enemy
		if e != null and e.targetable() and e.pos.distance_to(from) <= float(sp.get("r", 15.0)):
			cand.append(e)
	cand.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.pos.distance_squared_to(aim) < b.pos.distance_squared_to(aim))
	var me := w.enemy_by_id(mark_id) if mark_id >= 0 else null
	if me != null and me.targetable() and cand.has(me):
		cand.erase(me)
		cand.push_front(me)
	var out: Array = []
	if cand.is_empty():
		return out
	if bool(sp.get("one", false)):
		for i in n:
			out.append((cand[0] as Enemy).id)
		return out
	var cnt := {}
	if me != null and cand[0] == me:
		for i in mini(int(sp.get("mark", 3)), n):
			out.append(me.id)
		cnt[me.id] = out.size()
	var cap := int(sp.get("max", 3))
	while out.size() < n:
		var added := false
		for e: Enemy in cand:
			if out.size() >= n:
				break
			if int(cnt.get(e.id, 0)) >= cap:
				continue
			out.append(e.id)
			cnt[e.id] = int(cnt.get(e.id, 0)) + 1
			added = true
		if not added:
			break
	return out


func seek_target(aim: Vector2, from: Vector2, skip := {}) -> int:
	var me := w.enemy_by_id(mark_id) if mark_id >= 0 else null
	if me != null and me.targetable() and not skip.has(me.id):
		return me.id
	for pair: Array in [[aim, 9.0], [from, 16.0]]:
		var best: Enemy = null
		var best_d := float(pair[1])
		for c in w.hash.query(pair[0], best_d, 1.2):
			var e := c as Enemy
			if e == null or not e.targetable() or skip.has(e.id):
				continue
			var d := e.pos.distance_to(pair[0])
			if d < best_d:
				best_d = d
				best = e
		if best != null:
			return best.id
	return -1


## 한 적을 겨눈 큰 한 발(심장 파쇄탄)이 고를 적: 쫓을 적을 고르되, 나무·벽에 가려 못 맞힐 적은 건너뛰고 커서에서 다음으로 가까운 적.
## 모두 가렸으면 그대로 가장 가까운 적(벽에 꽂힘). 화면의 과녁도 이것을 따른다.
func aimed_target(aim: Vector2, from: Vector2) -> int:
	var skip := {}
	var first := -1
	for i in 12:
		var id := seek_target(aim, from, skip)
		if id < 0:
			break
		if first < 0:
			first = id
		if w.nav == null or w.nav.line_clear(from, w.enemy_by_id(id).pos):
			return id
		skip[id] = true
	return first


func _tick_projectiles(dt: float) -> void:
	if not _bursts.is_empty():
		_tick_bursts(dt)
	for j in range(projectiles.size() - 1, -1, -1):
		var pr: Dictionary = projectiles[j]
		var dir: Vector2 = pr["dir"]
		pr["age"] = float(pr["age"]) + dt
		if float(pr["hold_t"]) > 0.0:   # 머묾(팽이 b·돌개 b·칼바람 a2): 제자리에서 tick마다 갈아 냄
			if _tick_hold(pr, dt):
				projectiles.remove_at(j)
			continue
		if bool(pr["returning"]):   # 돌아오는 칼: 주인공 쪽으로 곧게(벽은 넘어 옴), 손에 닿거나 너무 오래면 끝
			var to: Vector2 = w.player.pos - (pr["pos"] as Vector2)
			if to.length() <= 0.9 or float(pr["age"]) > 4.0:
				w.events.push(&"proj_end", {"id": pr["id"], "pos": pr["pos"], "style": pr["style"], "caught": true})
				projectiles.remove_at(j)
				if not (pr["catch"] as Dictionary).is_empty() and to.length() <= 0.9:
					_catch_burst(pr)
				continue
			dir = to.normalized()
			pr["dir"] = dir
			pr["left"] = maxf(to.length(), 0.5)
		var tid := int(pr["target"])
		if bool(pr["seek"]) and (tid < 0 or w.enemy_by_id(tid) == null or not w.enemy_by_id(tid).targetable()):
			tid = seek_target(pr["pos"], pr["pos"], pr["hit"])   # 쫓던 적이 쓰러짐 → 옮아간 표식·가까운 적으로
			pr["target"] = tid
			if tid >= 0:
				pr["left"] = maxf(float(pr["left"]), 12.0)
		if tid >= 0 and float(pr["age"]) >= float(pr["seek_delay"]):   # 휘어 날아감(추적 깃·떠도는 책·자취)
			var te := w.enemy_by_id(tid)
			if te != null and te.targetable():
				var want := (te.pos - (pr["pos"] as Vector2)).angle()
				dir = Vector2.from_angle(rotate_toward(dir.angle(), want, float(pr["turn_rate"]) * dt))
				pr["dir"] = dir
		var step := minf(float(pr["speed"]) * dt, float(pr["left"]))
		var a: Vector2 = pr["pos"]
		var b := a + dir * step
		pr["prev"] = a
		var lob := bool(pr["lob"])   # 쏘아 올린 포탄: 날아가는 동안 아무것도 안 맞힘
		if not lob:
			_shot_zones(pr, a, b)   # 쌍석궁: 지나가며 유탄·뇌관·별을 맞혀 터뜨림
		var ended := false if lob else _sweep(pr, a, b)
		if pr.has("hop_at"):   # 튕김: 맞힌 적 자리에서 다음 적 쪽으로 다시 날아감
			pr["pos"] = pr["hop_at"]
			pr["prev"] = pr["hop_at"]
			pr.erase("hop_at")
			continue
		pr["pos"] = b
		pr["left"] = float(pr["left"]) - step
		if not (pr["carried"] as Array).is_empty():
			_carry(pr, b)
		_trail_drops(pr, step)
		var hd: Dictionary = pr["hold"]
		if not hd.is_empty() and not bool(pr["held"]) and not ended and (float(pr["left"]) <= 0.0 or _walled(pr, b, dir)):
			pr["held"] = true   # 사거리 끝에서 머묾 시작
			pr["hold_t"] = float(hd.get("t", 1.0))
			pr["hold_tick"] = 0.0
			w.events.push(&"proj_hold", {"id": pr["id"], "pos": b, "t": float(hd.get("t", 1.0)), "r": float(hd.get("r", 2.0)),
				"style": pr["style"], "look": str(hd.get("look", "")), "skey": pr["key"]})
			continue
		if bool(pr["back"]) and not bool(pr["returning"]) and (float(pr["left"]) <= 0.0 or _walled(pr, b, dir)):
			_turn_back(pr)   # 사거리 끝·벽에서 꺾어 돌아옴(끝나지 않음)
			continue
		if bool(pr["returning"]):
			continue
		if not ended and _walled(pr, b, dir):
			w.laws.struck(w, b, 0.6, StringName(pr["key"]))
			ended = true   # 벽·바위에 꽂힘
			_explode(pr, b, null)
		if not ended and float(pr["left"]) <= 0.0:
			ended = true
			if float(pr["explode_r"]) > 0.0:
				_explode(pr, b, null)   # 사거리 끝에서도 터짐(룬 탄)
		var hd2: Dictionary = pr["hold"]
		if ended and bool(hd2.get("on_hit", false)) and not bool(pr["held"]) and float(pr["left"]) > 0.0 and (pr["hit"] as Dictionary).size() > 0:
			pr["held"] = true   # 박힌 톱날(파쇄 원반 b): 첫 적에게 박혀 갈아 낸 뒤 돌아옴
			pr["hold_t"] = float(hd2.get("t", 1.0))
			pr["hold_tick"] = float(hd2.get("tick", 0.25))
			if not (pr["catch"] as Dictionary).is_empty():
				pr["back"] = true
			w.events.push(&"proj_hold", {"id": pr["id"], "pos": pr["pos"], "t": float(hd2.get("t", 1.0)), "r": float(hd2.get("r", 2.0)),
				"style": pr["style"], "look": str(hd2.get("look", "")), "skey": pr["key"]})
			continue
		if ended and not (pr["catch"] as Dictionary).is_empty() and not bool(pr["returning"]):
			_turn_back(pr)   # 파쇄 원반: 다 튀거나 꽂히면 손으로 돌아옴
			continue
		if ended:
			_proj_finish(pr)
			projectiles.remove_at(j)


## 탄이 벽에 막혔나. 너비가 WIDE_SHOT m 넘는 탄(불의 성벽·물결처럼 넓게 밀려가는 것)은 가운데 한 곳이 아니라 너비를 가로질러 다섯 곳을
## 보고 셋 넘게 막혀야 막힘 — 작은 말뚝·통 하나에 7m 성벽이 통째로 사라지던 것(이펙트 스레드 12-24 알림)을 고침. 좁은 탄은 예전처럼 가운데.
const WIDE_SHOT := 2.5


func _walled(pr: Dictionary, b: Vector2, dir: Vector2) -> bool:
	if w.nav == null:
		return false
	var wd := cur_width(pr)
	if wd < WIDE_SHOT:
		return not w.nav.walkable(b)
	var side := dir.orthogonal() * (wd * 0.5)
	var n := 0
	for k in 5:
		if not w.nav.walkable(b + side * (-1.0 + 0.5 * k)):
			n += 1
	return n >= 3


## 탄이 끝남: 끝 사건 · 남김 장판 · 이어 나가는 탄 · 되짚기 · 룬 변화 끝 효과.
func _proj_finish(pr: Dictionary) -> void:
	# hit = 사거리 끝까지 날지 않고 끝남(적·벽에 꽂힘) — 화면이 꽂힌 순간을 터뜨림(g1.3.217)
	w.events.push(&"proj_end", {"id": pr["id"], "pos": pr["pos"], "style": pr["style"], "dir": pr["dir"], "hit": float(pr["left"]) > 0.0})
	if str(pr["src"]) != "skill":
		return
	if float(pr["leave"]) > 0.0:
		w.leave_zone(pr["pos"], 1.8, float(pr["leave"]), pr["key"])
	var tp: Dictionary = pr["then_proj"]
	if not tp.is_empty():   # 굴러가는 태양: 머문 자리에서 불덩이가 앞으로 굴러가 끝에서 터짐
		var np := fire(pr["pos"], pr["dir"], tp, str(pr["src"]), pr["key"])
		np["is_last"] = bool(pr["is_last"])
	if float(pr["retrace"]) > 0.0 and (pr["path"] as Array).size() > 0:   # 돌아온 물수제비: 맞힌 자리를 거꾸로 되짚음
		var pts: Array = (pr["path"] as Array).duplicate()
		pts.reverse()
		var at: Vector2 = pr["pos"]
		var n := 0
		for pt: Vector2 in pts:
			if pt.distance_to(at) < 0.2:
				continue
			var q := {"shape": "seg", "pa": at, "pb": pt, "width": maxf(float(pr["width"]), 1.0),
				"mul": float(pr["mul0"]) * float(pr["retrace"]), "knock": 0.4}
			w.schedule({"t": 0.25 + float(pr["retrace_step"]) * n, "p": q, "origin": at, "dir": (pt - at).normalized(), "src": "skill",
				"key": pr["key"], "kind": "retrace", "elem": ""})
			at = pt
			n += 1
		w.events.push(&"proj_retrace", {"pts": [pr["pos"]] + pts, "style": pr["style"], "skey": pr["key"]})
	var sr: Dictionary = pr["sky_rain"]
	if not sr.is_empty():   # 꿰뚫린 하늘: 지나온 줄을 따라 하늘의 살이 차례로 떨어짐
		var a0: Vector2 = pr["from"]
		var b0: Vector2 = pr["pos"]
		var n2 := int(sr.get("n", 6))
		for j in n2:
			var q2 := {"shape": "circle", "radius": float(sr.get("r", 1.6)), "mul": float(sr.get("mul", 1.0)), "knock": 0.5, "stun": 0.2,
				"look": str(sr.get("look", "sky_arrow"))}
			w.schedule({"t": float(sr.get("delay", 0.3)) + float(sr.get("step", 0.08)) * j, "p": q2,
				"origin": a0.lerp(b0, (float(j) + 0.5) / float(n2)), "dir": pr["dir"], "src": "skill", "key": pr["key"], "kind": "sky_rain"})
	var stk: Dictionary = pr["stick"]
	if not stk.is_empty():   # 박힌 쇠못·쇳물 못: 끝난 자리에 남음(포격이 닿으면 터짐 — zone.struck)
		add_zone(stk, pr["pos"], str(pr["src"]), pr["key"], pr["dir"])
	var ppp: Dictionary = pr["pierced_pop"]
	if not ppp.is_empty() and not (pr["hit"] as Dictionary).is_empty():   # 신살의 창: 꿴 적마다 그 자리에서 한 번(한 적은 한 번만 — 함께 쓰는 once)
		var shared := {}
		var q3: Dictionary = ppp.duplicate()
		q3["shape"] = "circle"
		for id: Variant in (pr["hit"] as Dictionary):
			var pe := w.enemy_by_id(int(id))
			var pd3 := {"t": float(ppp.get("delay", 0.25)), "p": q3, "origin": pe.pos if pe != null else pr["pos"], "dir": pr["dir"],
				"src": "skill", "key": pr["key"], "kind": str(ppp.get("look", "pierced_pop")), "last": true, "once": shared}
			if pe != null:
				pd3["follow"] = pe.id
			w.schedule(pd3)
	var end_at: Vector2 = pr["pos"]
	if not (pr["star"] as Dictionary).is_empty():
		end_at = _star_burst(pr)
	w.mods.on_proj_end(pr, end_at)


## 꿴 적을 매달고 감(관통 철추·신살의 창): 탄 바로 뒤에 줄지어. 벽 속이면 그대로 둠(탄이 거기서 꽂힘).
func _carry(pr: Dictionary, at: Vector2) -> void:
	if w.nav != null and not w.nav.walkable(at):
		return
	var dir: Vector2 = pr["dir"]
	var k := 0
	for id: Variant in pr["carried"]:
		var e := w.enemy_by_id(int(id))
		if e == null or not e.targetable():
			continue
		var to := at - dir * (0.5 + 0.6 * float(k))
		var from: Vector2 = (pr["carry_from"] as Dictionary).get(id, e.pos)
		if from.distance_to(to) > float(pr["carry_m"]):   # 끌 만큼 끌었으면 떨어져 그 자리에 남음
			continue
		if w.nav == null or w.nav.walkable(to):
			e.pos = to
		e.knock_v = Vector2.ZERO
		e.root_t = maxf(e.root_t, 0.25)   # 매달린 동안 걷지 않음
		k += 1


## 맞힌 적에게 붙는 장판(거수 포박): 같은 기술이 이미 그 적에 붙인 것이 있으면 시간만 다시 채움.
func _bind(pr: Dictionary, e: Enemy) -> void:
	for z: Dictionary in zones:
		if z["key"] == pr["key"] and not (z["bound"] as Dictionary).is_empty() and int(z["chase_id"]) == e.id:
			z["left"] = maxf(float(z["left"]), float(z["time"]))
			return
	var bp: Dictionary = (pr["bind"] as Dictionary).duplicate()
	bp["chase"] = "enemy"
	var bz := add_zone(bp, e.pos, str(pr["src"]), pr["key"], pr["dir"])
	bz["chase_id"] = e.id
	w.events.push(&"bind", {"id": e.id, "pos": e.pos, "zone": bz["id"], "skey": pr["key"]})


## 세쌍별(샛별 저격 a): 나란히 난 별들이 이 시간(초) 안에는 서로 다른 적을 고른다. 적이 모자라면 같은 적에게 겹친다.
const STAR_SHARE := 1.0
var _star_took := {}

## 샛별 저격: 꿰뚫은 적 가운데 가장 단단한 적(생명 최대가 가장 큰 적, 같으면 나중에 맞은 적)에게서 별이 터진다.
## 아무도 못 맞혔으면 끝난 자리. then이 있으면(초신성) 그 판정이 마지막. 돌려줌: 터진 자리.
func _star_burst(pr: Dictionary) -> Vector2:
	var st: Dictionary = pr["star"]
	var best: Enemy = null
	var best_free := false
	for id: Variant in (pr["hit"] as Dictionary):
		var e := w.enemy_by_id(int(id))
		if e == null or not e.targetable():
			continue
		var free: bool = w.time - float(_star_took.get(e.id, -99.0)) > STAR_SHARE   # 나란히 난 다른 별이 아직 안 고른 적부터
		if best == null or (free and not best_free) or (free == best_free and e.hp_max >= best.hp_max):
			best = e
			best_free = free
	if best != null:
		_star_took[best.id] = w.time
	var at: Vector2 = best.pos if best != null else pr["pos"]
	var q: Dictionary = st.duplicate(true)
	q["shape"] = "circle"
	var pd := {"t": float(st.get("delay", 0.15)), "p": q, "origin": at, "dir": pr["dir"], "src": "skill", "key": pr["key"],
		"kind": str(st.get("look", "star_burst")), "last": not q.has("then"), "then_last": true}
	if best != null:
		pd["follow"] = best.id
	w.schedule(pd)
	w.events.push(&"star_mark", {"pos": at, "id": best.id if best != null else -1, "skey": pr["key"], "delay": float(st.get("delay", 0.15))})
	return at


## 머무는 탄 한 칸. 돌려줌: 탄이 끝났나.
func _tick_hold(pr: Dictionary, dt: float) -> bool:
	var hd: Dictionary = pr["hold"]
	pr["hold_t"] = float(pr["hold_t"]) - dt
	pr["hold_tick"] = float(pr["hold_tick"]) - dt
	if float(pr["hold_tick"]) <= TICK_EPS:
		pr["hold_tick"] = maxf(float(pr["hold_tick"]) + float(hd.get("tick", 0.25)), 0.0)   # g1.3.350 남은 몫을 이어 더함
		var q := {"shape": "circle", "radius": float(hd.get("r", 2.0)), "mul": float(hd.get("mul", 0.3)), "knock": 0.2,
			"launch": float(hd.get("launch", 0.0))}
		var res := w.strike_area(q, pr["pos"], pr["dir"], str(pr["src"]), pr["key"], {}, false)
		w.events.push(&"proj_grind", {"id": pr["id"], "pos": pr["pos"], "r": float(hd.get("r", 2.0)), "hits": res["hits"], "style": pr["style"]})
	if float(pr["hold_t"]) > 0.0:
		return false
	pr["hold_t"] = 0.0
	if float(hd.get("end_mul", 0.0)) > 0.0:   # 하늘 돌개: 띄운 적을 떨어뜨림
		var q2 := {"shape": "circle", "radius": float(hd.get("r", 2.0)), "mul": float(hd["end_mul"]), "knock": 0.8,
			"stun": float(hd.get("end_stun", 0.3))}
		w.strike_area(q2, pr["pos"], pr["dir"], str(pr["src"]), pr["key"], {})
		w.events.push(&"proj_burst", {"pos": pr["pos"], "r": float(hd.get("r", 2.0)), "style": pr["style"], "hits": 0})
	if bool(pr["back"]):
		_turn_back(pr)
		return false
	_proj_finish(pr)
	return true


## 지난 길에 남기기: 진화 trail_z(바람길·하늘길·갈라진 땅) · 룬 변화 「장판 안」(불팽이·불회오리·불자취).
func _trail_drops(pr: Dictionary, step: float) -> void:
	if str(pr["src"]) != "skill":
		return
	var tz: Dictionary = pr["trail_z"]
	if not tz.is_empty():
		pr["trail_d"] = float(pr["trail_d"]) + step
		if float(pr["trail_d"]) >= float(tz.get("every", 1.5)):
			pr["trail_d"] = 0.0
			var z := {"kind": str(tz.get("kind", "wind")), "r": float(tz.get("r", 1.2)), "time": float(tz.get("t", 3.0)),
				"tick": float(tz.get("tick", 0.5)), "burn": float(tz.get("t", 3.0)), "mul": float(tz.get("mul", 0.0)),
				"haste": float(tz.get("haste", 0.0)), "slow": float(tz.get("slow", 0.0)), "light": true,
				"elem": str(w.player.skills.get(pr["key"], {}).get("elem", ""))}
			add_zone(z, pr["pos"], "skill", pr["key"])
	pr["fam_d"] = float(pr["fam_d"]) + step
	if float(pr["fam_d"]) >= 1.4:
		pr["fam_d"] = 0.0
		w.mods.drop_zone(pr["pos"], pr["key"], float(pr["mul0"]))


## 되돌아오는 것이 꺾인다: 맞은 적 기록을 비워 돌아오는 길에 다시 벤다(배수 back_mul).
## 돌아온 방패를 받는 순간: 몸 둘레 충격(파쇄 원반).
func _catch_burst(pr: Dictionary) -> void:
	var q: Dictionary = (pr["catch"] as Dictionary).duplicate()
	q["shape"] = "circle"
	q["radius"] = float(q.get("r", 3.0))
	w.mods.ctx = {"last": true, "i": -1}
	var res := w.strike_area(q, w.player.pos, pr["dir"], str(pr["src"]), pr["key"], {})
	w.mods.ctx = {}
	w.events.push(&"delayed_strike", {"key": pr["key"], "sub": "catch", "src": str(pr["src"]), "pos": w.player.pos, "dir": pr["dir"],
		"center": res["center"], "radius": res["r"], "shape": "circle", "hits": res["hits"], "kills": res["kills"], "from": w.player.pos,
		"elem": "", "look": str(q.get("look", "")), "a": res["a"], "b": res["b"]})


## 빛의 벽(천벽, 12-23): zone.wall = {w 너비, shatter {length, angle, mul, knock}, n 쏟아지는 최대 수, gap 초}.
## 벽 = 장판 자리에서 바라보는 쪽(dir)에 수직인 선분. 적 탄이 이 선분을 지나면 막힘.
## 벽 마디들 [[a, b], ...]. 곧은 벽은 한 마디(z.dir에 수직, 너비 w). arc°가 있으면 휜 벽(둘러선 벽): 벽 가운데(z.pos)에서
## 뒤로 arc_r m 떨어진 점을 중심으로 ±arc/2°를 여섯 마디로 — 나를 감싸듯 앞을 두른다.
func wall_segs(z: Dictionary) -> Array:
	var wl: Dictionary = z["wall"]
	var d: Vector2 = z["dir"]
	var pos: Vector2 = z["pos"]
	if float(wl.get("arc", 0.0)) <= 0.0:
		var side := Vector2(-d.y, d.x) * float(wl.get("w", 8.0)) * 0.5
		return [[pos - side, pos + side]]
	var rr := float(wl.get("arc_r", 4.0))
	var c := pos - d * rr
	var half := deg_to_rad(float(wl["arc"])) * 0.5
	var out: Array = []
	var n := 6
	for k in n:
		var a0 := lerpf(-half, half, float(k) / n)
		var a1 := lerpf(-half, half, float(k + 1) / n)
		out.append([c + d.rotated(a0) * rr, c + d.rotated(a1) * rr])
	return out


## 이 기술의 벽을 거둠(천벽 b2 — 넘어뜨림).
func end_walls(key: StringName) -> void:
	for z: Dictionary in zones:
		if not (z["wall"] as Dictionary).is_empty() and z["key"] == key:
			z["left"] = 0.0


func wall_stops(a: Vector2, b: Vector2) -> bool:
	for z: Dictionary in zones:
		if (z["wall"] as Dictionary).is_empty():
			continue
		for sg: Array in wall_segs(z):
			if Geometry2D.segment_intersects_segment(a, b, sg[0], sg[1]) != null:
				z["blocked"] = int(z.get("blocked", 0)) + 1
				w.events.push(&"wall_block", {"id": z["id"], "pos": b})
				return true
	return false


## 내 공격(평타·기술)이 벽에 닿음: 그 부분이 앞으로 산탄처럼 쏟아짐(벽마다 n번까지, gap초 사이). 벽을 세운 그 판정은 빼려고 0.2초 뒤부터.
var _shattering := false
func wall_struck(center: Vector2, reach: float, _key: StringName) -> void:
	if _shattering:
		return
	posts_struck(center, reach)
	zones_struck(center, reach, _key)
	for z: Dictionary in zones:
		var wl: Dictionary = z["wall"]
		if wl.is_empty() or float(z["time"]) - float(z["left"]) < 0.2 or int(z.get("wall_n", 0)) >= int(wl.get("n", 3)):
			continue
		if w.time - float(z.get("wall_at", -9.0)) < float(wl.get("gap", 0.3)):
			continue
		var near := Vector2.INF
		for sg: Array in wall_segs(z):
			var np := Geometry2D.get_closest_point_to_segment(center, sg[0], sg[1])
			if near == Vector2.INF or np.distance_to(center) < near.distance_to(center):
				near = np
		if near.distance_to(center) > reach + 0.5:
			continue
		var out_dir: Vector2 = z["dir"]
		if float(wl.get("arc", 0.0)) > 0.0:   # 휜 벽은 그 자리에서 바깥으로 쏟아짐
			var cc: Vector2 = (z["pos"] as Vector2) - (z["dir"] as Vector2) * float(wl.get("arc_r", 4.0))
			out_dir = (near - cc).normalized() if near.distance_to(cc) > 0.1 else out_dir
		z["wall_n"] = int(z.get("wall_n", 0)) + 1
		z["wall_at"] = w.time
		var q: Dictionary = (wl.get("shatter", {}) as Dictionary).duplicate()
		q["shape"] = "cone"
		_shattering = true
		w.mods.ctx = {"last": int(z["wall_n"]) >= int(wl.get("n", 3)), "i": -1}
		var res := w.strike_area(q, near, out_dir, str(z["src"]), z["key"], {})
		w.mods.ctx = {}
		_shattering = false
		w.events.push(&"delayed_strike", {"key": z["key"], "sub": "wall_shatter", "src": str(z["src"]), "pos": near, "dir": out_dir,
			"center": res["center"], "radius": res["r"], "shape": "cone", "hits": res["hits"], "kills": res["kills"], "from": near,
			"elem": "", "look": "", "a": res["a"], "b": res["b"]})


func _turn_back(pr: Dictionary) -> void:
	pr["returning"] = true
	pr["hit"] = {}
	pr["mul"] = float(pr["back_mul"])
	pr["pierce"] = -1
	w.events.push(&"proj_turn", {"id": pr["id"], "pos": pr["pos"], "style": pr["style"]})
	if str(pr["src"]) == "skill":
		w.mods.on_proj_turn(pr)


## a → b 사이에 닿은 적을 가까운 차례로 맞힌다. 돌려줌: 이 탄이 끝났나.
## 지금 굵기 — 샛별: 날아간 만큼 굵어짐.
func cur_width(pr: Dictionary) -> float:
	var g := float(pr["grow_w"])
	if g <= 0.0:
		return float(pr["width"])
	return float(pr["width"]) * (1.0 + g * clampf((float(pr["range0"]) - float(pr["left"])) / maxf(float(pr["range0"]), 1.0), 0.0, 1.0))


func _sweep(pr: Dictionary, a: Vector2, b: Vector2) -> bool:
	if bool(pr["returning"]) and float(pr["mul"]) <= 0.0:   # 돌아오는 길엔 치지 않음(파쇄 원반 — 받는 순간 충격만)
		return false
	var width := cur_width(pr) * 0.5
	var hits: Array = []
	var hit: Dictionary = pr["hit"]
	for c in w.hash.query((a + b) * 0.5, a.distance_to(b) * 0.5 + width + 1.2, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable() or hit.has(e.id):
			continue
		if pr.has("volley") and int((pr["volley"] as Dictionary).get(e.id, 0)) >= int(pr["volley_max"]):
			continue   # 이 묶음에서 이미 맞을 만큼 맞음 → 지나간다
		var q := Geometry2D.get_closest_point_to_segment(e.pos, a, b)
		if e.pos.distance_to(q) - e.radius > width:
			continue
		hits.append([a.distance_squared_to(q), e])
	hits.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	# 지나가며 문자를 덮치면 읽힘(평타 탄·화살도 문장을 잇는다)
	if pr["key"] != &"combo" or bool(pr.get("reads", true)):
		_read_glyphs_on_segment(a, b, width, pr["key"])
	for h: Array in hits:
		var e: Enemy = h[1]
		hit[e.id] = true
		if pr.has("volley"):
			pr["volley"][e.id] = int((pr["volley"] as Dictionary).get(e.id, 0)) + 1
		var dir: Vector2 = pr["dir"]
		var kdir := dir
		if bool(pr["side_knock"]):   # 회오리 화살: 길 밖으로 쳐냄(길 가운데 적은 오른쪽으로)
			var off := e.pos - a
			off -= dir * off.dot(dir)   # 날아가는 줄에서 옆으로 떨어진 만큼(줄 앞·뒤는 빼고)
			var side := off.normalized() if off.length() > 0.05 else dir.orthogonal()
			kdir = (side + dir * 0.45).normalized()
		var mul := float(pr["mul"])
		if float(pr["far_k"]) > 0.0:   # 숨은 급소: 멀리 날아간 만큼 아픔
			mul *= 1.0 + float(pr["far_k"]) * clampf((float(pr["range0"]) - float(pr["left"])) / maxf(float(pr["range0"]), 1.0), 0.0, 1.0)
		var off := e.pos.distance_to(Geometry2D.get_closest_point_to_segment(e.pos, a, b))
		var last_bounce := int(pr["bounce"]) > 0 and _nearest(e.pos, float(pr["bounce_r"]), hit) == null or int(pr["bounce_n"]) > 0 and int(pr["bounce"]) == 0
		w.mods.ctx = {"proj": true, "last": bool(pr["is_last"]) and (pr["star"] as Dictionary).is_empty() and (int(pr["bounce"]) == 0 or last_bounce),
			"returning": bool(pr["returning"]),
			"off": off, "i": int(pr["si"])}
		var died := w.hit_enemy(e, mul, float(pr["knock"]), kdir, str(pr["src"]), pr["key"], float(pr["stun"]), bool(pr["crit"]))
		w.mods.ctx = {}
		(pr["path"] as Array).append(e.pos)
		w.events.push(&"proj_hit", {"id": pr["id"], "pos": e.pos, "dir": dir, "style": pr["style"], "n": int(pr["bounce_n"])})
		_bolt_hit(pr, e)
		if str(pr["src"]) == "skill":   # 대쇠뇌(12-23): 묶음 · 붙는 사슬 · 매달기 · 몸속 고동
			if float(pr["root"]) > 0.0 and not died:
				if e.rank == "boss":   # 보스는 묶이지 않고 느려짐
					e.slow(0.5, float(pr["root"]))
				else:
					e.root(float(pr["root"]))
			if not died and not (pr["bind"] as Dictionary).is_empty():
				_bind(pr, e)
			if not died and int(pr["carry"]) > 0 and not e.heavy() and (pr["carried"] as Array).size() < int(pr["carry"]):
				(pr["carried"] as Array).append(e.id)
				(pr["carry_from"] as Dictionary)[e.id] = e.pos
			if not (pr["pulses"] as Array).is_empty() and not bool(pr.get("pulsed", false)):
				pr["pulsed"] = true
				for pv: Variant in pr["pulses"]:
					var pq: Dictionary = (pv as Dictionary).duplicate()
					pq["shape"] = "circle"
					pq["radius"] = float(pq.get("r", 0.6))
					w.schedule({"t": float(pq.get("delay", 0.3)), "p": pq, "origin": e.pos, "dir": dir, "src": "skill", "key": pr["key"],
						"kind": str(pq.get("look", "pulse")), "follow": e.id, "last": pv == (pr["pulses"] as Array).back()})
				w.events.push(&"pulse_set", {"id": e.id, "pos": e.pos, "n": (pr["pulses"] as Array).size(), "skey": pr["key"]})
		net_spread([e.pos], float(pr["mul"]), str(pr["src"]), pr["key"], {e.id: true})   # 그물 위의 적을 맞히면 그물 안 모두에게 번짐
		var hp: Dictionary = pr["on_hit_pop"]
		if not hp.is_empty() and str(pr["src"]) == "skill" and not (bool(hp.get("first", false)) and bool(pr.get("popped", false))):
			pr["popped"] = true   # first = 처음 맞힌 자리에서 한 번만(마지막 살의 용오름)   # 박힌 화살이 터짐(벌집) · 매가 내린다
			var q := {"shape": "circle", "radius": float(hp.get("r", 1.6)), "mul": float(hp.get("mul", 0.5)), "knock": float(hp.get("knock", 0.4))}
			if hp.has("sync"):   # 별의 무덤: 이 기술의 화살이 다 꽂힌 뒤(늦어도 쓴 뒤 sync초) 모두 한꺼번에 터짐
				w.mods.grave_add({"p": q, "origin": e.pos, "dir": dir, "src": "skill", "key": pr["key"],
					"kind": str(hp.get("look", "pop")), "follow": e.id}, float(hp["sync"]))
			else:
				w.schedule({"t": float(hp.get("delay", 0.6)), "p": q, "origin": e.pos, "dir": dir, "src": "skill", "key": pr["key"],
					"kind": str(hp.get("look", "pop")), "follow": e.id})
		if died and int(pr["kill_seek"]) > 0:   # 자취의 무리: 쓰러뜨린 화살은 다음 적을 찾음
			pr["kill_seek"] = int(pr["kill_seek"]) - 1
			pr["target"] = -1
			pr["seek"] = true
			pr["left"] = maxf(float(pr["left"]), 12.0)
			w.events.push(&"proj_seek", {"id": pr["id"], "pos": e.pos, "style": pr["style"]})
			continue
		if float(pr["slow"]) > 0.0:
			e.slow(float(pr["slow"]), 1.5)
		if bool(pr["mark"]):
			set_mark(e)
			pr["mark"] = false
		if not bool(pr["gave_rune"]) and float(pr["rune"]) > 0.0:
			w.player.add_rune(float(pr["rune"]) * (w.player.refill_k() if pr["src"] == "combo" else 1.0))   # 채우는 손(지능 4 나)
			pr["gave_rune"] = true
		if float(pr["explode_r"]) > 0.0:
			_explode(pr, e.pos, e)
			if bool(pr.get("explode_once", false)):
				pr["explode_r"] = 0.0
			elif not bool(pr.get("explode_keep", false)):   # 고유 「끝을 본 화살촉」: 꿰뚫으며 맞힐 때마다 터짐
				return true
		var hop: Dictionary = pr["hop_pop"]
		if not hop.is_empty() and str(pr["src"]) == "skill":   # 물보라: 맞을 때(튈 때)마다 작게 터짐
			var hq := {"shape": "circle", "radius": float(hop.get("r", 2.0)), "mul": float(hop.get("mul", 0.5)), "knock": 0.4}
			w.strike_area(hq, e.pos, dir, str(pr["src"]), pr["key"], {e.id: true}, false)
			w.events.push(&"proj_burst", {"pos": e.pos, "r": float(hop.get("r", 2.0)), "style": pr["style"], "hits": 0})
		if int(pr["bounce"]) > 0:   # 물수제비: 맞힌 적 둘레 bounce_r m 안의 아직 안 맞힌 적에게로 꺾임
			var nxt := _nearest(e.pos, float(pr["bounce_r"]), hit)
			if nxt == null:
				pr["pos"] = e.pos
				return true
			var mark_sp := bool(pr["mark_split"]) and e.id == mark_id   # 번개살: 표식 적을 지날 때는 둘로 뜀
			if int(pr["split_hop"]) > 0 or mark_sp:   # 두 물결·갈래 뇌시: 튈 때 둘로 갈라짐
				if not mark_sp:
					pr["split_hop"] = int(pr["split_hop"]) - 1
				var skip2 := hit.duplicate()
				skip2[nxt.id] = true
				var nx2 := _nearest(e.pos, float(pr["bounce_r"]), skip2)
				if nx2 != null:
					var cp := fire(e.pos, (nx2.pos - e.pos).normalized(), {}, str(pr["src"]), pr["key"], nx2.id)
					for kk: String in ["speed", "width", "pierce", "mul", "knock", "stun", "style", "bounce_r", "bounce_mul", "mul0", "is_last", "si",
							"trail_z", "mark_split"]:
						cp[kk] = pr[kk]
					cp["bounce"] = int(pr["bounce"]) - 1
					cp["bounce_n"] = int(pr["bounce_n"]) + 1
					cp["hit"] = hit.duplicate()
					cp["left"] = float(pr["bounce_r"]) + 2.0
			pr["bounce"] = int(pr["bounce"]) - 1
			pr["bounce_n"] = int(pr["bounce_n"]) + 1
			pr["mul"] = float(pr["mul"]) * float(pr["bounce_mul"])
			pr["dir"] = (nxt.pos - e.pos).normalized()
			pr["target"] = nxt.id
			pr["left"] = float(pr["bounce_r"]) + 2.0
			pr["hop_at"] = e.pos
			w.events.push(&"proj_bounce", {"id": pr["id"], "pos": e.pos, "to": nxt.pos, "n": int(pr["bounce_n"]), "style": pr["style"]})
			return false
		var left := int(pr["pierce"])
		if left == 0 and bool(pr["back"]) and bool(pr["back_stop"]) and not bool(pr["returning"]):
			pr["pos"] = e.pos
			_turn_back(pr)
			return false
		if left == 0:
			if int(pr["rehit"]) > 0 and e.targetable():   # 끝까지 쫓는 살: 돌아 나와 같은 적에게 다시 박힘
				pr["rehit"] = int(pr["rehit"]) - 1
				pr["hit"] = {}
				pr["dir"] = dir.rotated(PI * 0.8 if (int(pr["rehit"]) % 2) == 0 else -PI * 0.8)
				pr["target"] = e.id
				pr["seek"] = true
				pr["seek_delay"] = float(pr["age"]) + 0.18
				pr["left"] = 10.0
				pr["hop_at"] = e.pos + (pr["dir"] as Vector2) * 0.6
				w.events.push(&"proj_turn", {"id": pr["id"], "pos": e.pos, "style": pr["style"]})
				return false
			pr["pos"] = e.pos
			return true
		if left > 0:
			pr["pierce"] = left - 1
	return false


func _nearest(at: Vector2, r: float, skip: Dictionary) -> Enemy:
	var best: Enemy = null
	var best_d := r
	for c in w.hash.query(at, r, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable() or skip.has(e.id):
			continue
		var d := e.pos.distance_to(at)
		if d < best_d:
			best_d = d
			best = e
	return best


## 맞은 자리 폭발(룬 탄): 직접 맞은 적은 빼고 둘레만(explode_all이면 직접 맞은 적도).
## explode_delay가 있으면 박힌 자리(맞은 적이 있으면 그 적을 따라감)에서 그 초 뒤 터진다(_tick_bursts).
func _explode(pr: Dictionary, at: Vector2, direct: Enemy) -> void:
	if float(pr["explode_r"]) <= 0.0:
		return
	if float(pr.get("explode_delay", 0.0)) > 0.0:
		_bursts.append({"t": float(pr["explode_delay"]), "pr": pr.duplicate(), "at": at, "direct": direct})
		w.events.push(&"proj_stick", {"pos": at, "r": float(pr["explode_r"]), "style": pr["style"], "t": float(pr["explode_delay"]),
			"follow": direct.id if direct != null else -1})
		return
	_explode_now(pr, at, direct)


var _bursts: Array[Dictionary] = []   ## 늦게 터질 박힌 탄 {t, pr, at, direct}


func _tick_bursts(dt: float) -> void:
	var j := 0
	while j < _bursts.size():
		var b: Dictionary = _bursts[j]
		b["t"] = float(b["t"]) - dt
		if float(b["t"]) > 0.0:
			j += 1
			continue
		_bursts.remove_at(j)
		var d: Enemy = b["direct"]
		var at: Vector2 = d.pos if d != null and d.targetable() else b["at"]
		_explode_now(b["pr"], at, d)


func _explode_now(pr: Dictionary, at: Vector2, direct: Enemy) -> void:
	var once := {}
	if direct != null and not bool(pr.get("explode_all", false)):
		once[direct.id] = true
	var q := {"shape": "circle", "radius": float(pr["explode_r"]), "mul": float(pr["explode_mul"]), "knock": float(pr["knock"]) * 0.6}
	var res := w.strike_area(q, at, pr["dir"], str(pr["src"]), pr["key"], once)
	w.events.push(&"proj_burst", {"pos": at, "r": float(pr["explode_r"]), "style": pr["style"], "hits": res["hits"]})


# ------------------------------------------------------------------ 바닥에 남는 것

## p = balance 스킬 판정(shape zone). at = 놓을 자리.
## 주인공이 서 있는 잿불 제단(없으면 {}).
func altar_at(p: Vector2) -> Dictionary:
	for z: Dictionary in zones:
		if bool(z["altar"]) and p.distance_to(z["pos"]) <= float(z["r"]):
			return z
	return {}


## 내가 땅에 놓은 불(겁화가 깨우는 불): 기술이 남긴 불길·제단, 가까운 차례로 최대 n.
func my_fires(at: Vector2, reach: float, n: int) -> Array:
	var out: Array = []
	for z: Dictionary in zones:
		if str(z["src"]) in ["skill", "auto"] and str(z["kind"]) == "fire" and at.distance_to(z["pos"]) <= reach:
			out.append(z)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return at.distance_squared_to(a["pos"]) < at.distance_squared_to(b["pos"]))
	return out.slice(0, n)


func add_zone(p: Dictionary, at: Vector2, src: String, key: StringName, dir := Vector2.RIGHT) -> Dictionary:
	if float(p.get("across", 0.0)) > 0.0:   # 가로로 선 벽(넘어지는 얼음벽): 겨눈 쪽을 막고 length m로 섬
		dir = dir.rotated(PI * 0.5)
		at -= dir * float(p["across"]) * 0.5
		p = p.duplicate()
		p["length"] = float(p["across"])
	var z := {
		"id": _next, "kind": str(p.get("kind", "fire")), "key": key, "src": src, "pos": at, "r": float(p.get("r", 3.0)),
		"time": float(p.get("time", 4.0)), "left": float(p.get("time", 4.0)), "tick": float(p.get("tick", 0.0)), "tick_t": 0.0,
		"burn": float(p.get("burn", p.get("time", 4.0))), "mul": float(p.get("mul", 0.0)), "knock": float(p.get("knock", 0.0)),
		"stun": float(p.get("stun", 0.0)), "slow": float(p.get("slow", 0.0)), "light": bool(p.get("light", false)),
		"vuln": float(p.get("vuln", 0.0)), "ward_k": float(p.get("ward_k", 0.0)), "glyph": str(p.get("glyph", "")),
		# 덫(g1.3.189 바람 덫): arm초 뒤부터 적이 r m 안에 들면 터져 snap 판정(둘레 피해 + 묶음) 하고 사라짐. max = 같은 종류 최대 수
		"snap": p.get("snap", {}), "arm": float(p.get("arm", 0.0)),
		"form": str(p.get("form", "")),   # 「다른 기술」이 된 변화의 장판(FormFx가 그림)
		"elem": str(p.get("elem", "")),   # 룬 변형 속성(g1.3.194): 장판 빛 색
		# 기술 진화·룬 변화(g1.3.195): main 기술의 주 장판 · ref_mul 룬 변화 기준 배 · fam_zone 룬 변화가 남긴 장판 ·
		# rune_ps 안에 서면 초당 룬빛(큰 봉화) · haste 안에서 빨라짐(바람길) · chain 하나가 터지면 이어진 덫 모두 ·
		# grow 시간이 갈수록 넓어짐(번지는 잉걸) · auto_burst 끝에 저절로 터짐 · link_fire 같은 문자끼리 불길 · burst 문자 터짐 덧
		"main": bool(p.get("main", false)), "ref_mul": float(p.get("ref_mul", 1.0)), "fam_zone": bool(p.get("fam_zone", false)),
		"rune_ps": float(p.get("rune_ps", 0.0)), "haste": float(p.get("haste", 0.0)), "chain": bool(p.get("chain", false)),
		"grow": float(p.get("grow", 0.0)), "r0": float(p.get("r", 3.0)), "auto_burst": bool(p.get("auto_burst", false)),
		"link_fire": p.get("link_fire", {}), "link_t": 0.0, "burst": p.get("burst", {}), "small": bool(p.get("small", false)),
		"launch": float(p.get("launch", 0.0)),
		# 잿불 제단(g1.3.289 대검 전직 화톳지기): altar = 안에서 쓰는 대검 기술이 불길을 끌고 나감(World._resolve_skill_strike),
		# ember_ps = 안에 서면 초당 불씨
		"altar": bool(p.get("altar", false)), "ember_ps": float(p.get("ember_ps", 0.0)), "ember_acc": 0.0,
		"drag_t": float(p.get("drag_t", 2.5)), "drag_mul": float(p.get("drag_mul", 0.12)),
		"drag": bool(p.get("drag", false)),   # 제단 안에서 끌고 나간 불길(그 기술의 룬 변화 끝 효과를 내지 않음)
		"follow": bool(p.get("follow", false)), "drift": float(p.get("drift", 0.0)), "dir": dir,
		"drift_left": float(p.get("drift_m", 6.0)),
		# 활 전직(g1.3.297): chase = 커서(cursor)·적(enemy)을 초당 chase_v m로 따라감(광휘의 비) · end_hit 끝날 때 한 번 크게(마지막 한 줄기) ·
		# end_zone 끝난 자리에 이어지는 바닥(하늘 문) · strings 하늘을 매는 시위의 빛 줄(내가 쏘면 떨림, 끝에 한꺼번에 튕김)
		"chase": str(p.get("chase", "")), "chase_v": float(p.get("chase_v", 7.0)), "chase_id": -1,
		"end_hit": p.get("end_hit", {}), "end_zone": p.get("end_zone", {}),
		"strings": p.get("strings", {}), "plucks": 0, "pluck_cd": 0.0, "pluck_n": 0, "auto_t": 0.0,
		# 지팡이(g1.3.308): tick_one = 틱마다 tick_one m 안 가장 가까운 적 하나만(벼락 문자) · staff = 탑·달(StaffArts.tick_zone)
		"tick_one": float(p.get("tick_one", 0.0)), "staff": p.get("staff", {}), "sw_a": 0.0, "sw_cd": {},
		# 쌍도끼 탈춤(12-23 g1.3.334): tick_spread = tick_one이 아직 안 맞은 적부터 돌아가며(모두 맞으면 다시)
		"tick_spread": bool(p.get("tick_spread", false)), "spread_seen": {},
		"tick_q": p.get("tick_q", {}),   # 틱 판정에 더 얹는 칸(긴 저녁: 상처 난 적만·터뜨림)
		"cast_seen": w.player.cast_n if w.player != null else 0, "echo_n": 0, "pulse_t": 0.0, "moon_n": 0,
		"wall": p.get("wall", {}),   # 빛의 벽(천벽) — wall_stops·wall_struck
		# 양손도끼(12-23): length = 긴 띠 장판(pos에서 dir로 length m, 반너비 r — 심연 개방의 틈) · fall {below} 틱마다 틈 위의
		# 보통 적이 생명 below 아래면 떨어져 사라짐 · posts 돌기둥(돌기둥 처형장 — posts_struck)
		"length": float(p.get("length", 0.0)), "fall": p.get("fall", {}), "posts": p.get("posts", {}),
		"echo_combo": p.get("echo_combo", {}),   # 남은 거신의 팔: 이 장판이 있는 동안 내 평타마다 {length, angle, mul, knock} 부채꼴 한 번 더
		"post_at": [], "post_up": [], "post_q": [],
		# 쌍석궁(12-23): shot = 내 화살·탄이 r m 안을 지나면 터짐(유탄·뇌관·별) · ghosts 걷는 동안 잔상을 남기고 잔상이 쏨(바람발·온바람) ·
		# hops 튀며 터지는 유탄(불똥) · stars 별자리(별줄 — 별끼리 빛 줄, 줄에 닿으면 벰, 별을 쏘면 터지며 줄 전체가 번쩍) ·
		# steer 따라오는 줄기가 커서 쪽으로 초당 steer°(벼림) · wind 달릴수록 세 단계로 커지는 바람(줄달음) · end_proj 끝에 몸에서 쏘는 탄
		# (미친바람 — press 받는 순간 누르면 터짐) · chain_gap 이어 터지는 덫 사이 초 · last_k 마지막 덫이 크게(올무) ·
		# pop_grow 하나 터질 때마다 같은 기술의 남은 덫이 커짐 · end_pop 끝날 때 가운데(home) 쪽으로 조여 와 터짐(몰아넣기)
		"shot": p.get("shot", {}), "ghosts": p.get("ghosts", {}), "ghost_pts": [], "ghost_t": 0.0,
		"hops": p.get("hops", {}), "hop_i": 0, "hop_t": float((p.get("hops", {}) as Dictionary).get("first", 0.15)), "hop_base": at,
		"stars": p.get("stars", {}), "star_pts": [], "star_out": {},
		"steer": float(p.get("steer", 0.0)), "wind": p.get("wind", {}), "run_t": 0.0, "still_t": 0.0, "stage": 1,
		"end_proj": p.get("end_proj", {}), "chain_gap": float(p.get("chain_gap", 0.0)), "last_k": float(p.get("last_k", 0.0)),
		"last_r": float(p.get("last_r", 1.0)), "pop_grow": p.get("pop_grow", {}), "end_pop": p.get("end_pop", {}),
		"home": p.get("home", at), "fuse_t": 0.0,
		# 쌍석궁 진화(g1.3.353): steer_off 커서에서 비낀 채 따라 돎(두 갈래 포 — 처음 turn°) · sweep_pop 줄기가 훑은 자리가 뒤늦게 터짐
		# (지나간 자리) · rewind 이어 터진 뇌관이 마지막 뒤 거꾸로 한 번 더 · revived 다시 켜진 덫(또 켜지지 않음)
		"steer_off": float(p.get("turn", 0.0)), "sweep_pop": p.get("sweep_pop", {}), "sweep_t": 0.0, "sweep_n": 0,
		"rewind": p.get("rewind", {}), "revived": bool(p.get("revived", false)), "trail_last": Vector2.INF,
		# 대쇠뇌(12-23): struck = 내 다른 포격(평타 탄·기술 판정)이 r m 안에 닿으면 터짐 {r, radius, mul, knock, stun, break, n, gap, end}
		# (박힌 쇠못·쇳물 못) · net = 그물 위의 적을 맞히면 그물 안 다른 적 모두가 그 배의 share배(전격 봉쇄망) · bound = 붙은 적을
		# 칠 때마다 둘레로 번개 {r, mul, gap, max}(거수 포박) · melt = 줄기가 every초마다 훑은 쪽을 적어 두었다가 끝에 그 줄들이 한꺼번에
		# 솟구침(한 적은 한 번 — 여명포)
		"struck": p.get("struck", {}), "struck_n": 0, "struck_at": -99.0, "net": p.get("net", {}),
		"bound": p.get("bound", {}), "bound_n": 0, "bound_at": -99.0, "melt": p.get("melt", {}), "melt_dirs": [], "melt_t": 0.0,
		"mf": p.get("mf", {}), "mf_pts": [], "mf_t": 0.0, "mf_t2": 0.0,   # 점등사 기술 변화(GlyphForms)
	}
	if not (z["stars"] as Dictionary).is_empty():   # 별줄: 쓴 자리 둘레 r m에 n개(쏜 빛 살과 같은 방향 — 앞에서 반 칸씩 비낌)
		var st: Dictionary = z["stars"]
		var sn := maxi(int(st.get("n", 12)), 3)
		for k in sn:
			var ang := deg_to_rad(lerpf(-float(st.get("spread", 330.0)) * 0.5, float(st.get("spread", 330.0)) * 0.5, float(k) / float(sn - 1))
				+ float(st.get("turn", 0.0)))   # turn: 쏜 빛 살과 같이 틀어 별 하나가 커서 쪽에 박힘(g1.3.351)
			var sp := at + dir.rotated(ang) * float(st.get("r", 7.0))
			if w.nav != null and not w.nav.walkable(sp):
				var ns := w.nav.nearest_walkable(sp, 3.0)
				sp = ns if ns != Vector2.INF else at
			(z["star_pts"] as Array).append(sp)
	if not (z["posts"] as Dictionary).is_empty():
		var side := Vector2(-dir.y, dir.x)
		for pt: Array in (z["posts"] as Dictionary).get("pts", []):
			var pa := at + dir * float(pt[0]) + side * float(pt[1])
			(z["post_at"] as Array).append(pa)
			(z["post_up"] as Array).append(w.nav == null or w.nav.walkable(pa))   # 벽 속에는 기둥이 서지 않음
	if z["glyph"] != "" and staff.absorb(str(z["glyph"])):   # 글월: 문장이 떠 있으면 새 문자는 문장에 붙음
		return z
	_next += 1
	var cap := int(p.get("max", 0))
	if cap > 0:
		var same := zones.filter(func(o: Dictionary) -> bool: return str(o["kind"]) == str(z["kind"]) and o["key"] == key)
		while same.size() >= cap:   # 오래된 덫부터 거둠
			var old: Dictionary = same.pop_front()
			zones.erase(old)
			w.events.push(&"zone_end", {"id": old["id"], "kind": old["kind"], "read": false})
	if z["glyph"] != "":
		z["r"] = float(z["r"]) * (1.0 + w.player.growth.gear("letter_r"))   # 점등사 무기 옵션 「여백」
		var mx := int(w.data.section("glyph").get("max", 3)) + int(p.get("max_add", 0))
		var sd: Dictionary = w.player.skills.get(key, {})
		var fr: Dictionary = sd.get("fam_row", {})
		if bool(fr.get("same_spot", false)):   # 겹잉걸: 같은 자리에 두 번 새기면 더 뜨겁게
			for o: Dictionary in zones:
				if o["key"] == key and str(o["glyph"]) != "" and (o["pos"] as Vector2).distance_to(at) < float(o["r"]):
					z["mul"] = float(z["mul"]) * (1.0 + float(fr.get("v", 0.4)))
					w.events.push(&"glyph_stack", {"pos": at, "skey": key})
					break
		var glyphs := zones.filter(func(o: Dictionary) -> bool: return str(o["glyph"]) != "")
		if glyphs.size() >= mx and w.device.two_beat():   # 넷째를 새기면 앞의 셋이 이어 읽힘(직업 장치)
			_burst_glyph(glyphs[0], at)
			glyphs = zones.filter(func(o: Dictionary) -> bool: return str(o["glyph"]) != "")
		while glyphs.size() >= mx:   # 오래된 문자부터 지움
			var old: Dictionary = glyphs.pop_front()
			zones.erase(old)
			w.events.push(&"zone_end", {"id": old["id"], "kind": old["kind"], "read": false})
	if src == "skill" and w.tree != null:
		w.tree.on_zone(key, z)   # 오래 남는 빛(지능 18 나)
	zones.append(z)
	w.events.push(&"zone_add", {"id": z["id"], "zkind": z["kind"], "glyph": z["glyph"], "pos": at, "r": z["r"], "time": z["time"],
		"skey": key, "elem": z["elem"], "small": z["small"], "haste": z["haste"] > 0.0, "fam": z["fam_zone"],
		"length": z["length"], "dir": dir, "posts": (z["post_at"] as Array).duplicate(), "form": str(z.get("form", ""))})   # 긴 틈 · 돌기둥(양손도끼)
	if p.get("jolt") is Dictionary:   # 벼락: 새긴 문자에서 번개가 둘레 적에게 뜀
		staff.jolt(at, p["jolt"], key, src)
	return z


## 문자를 터뜨리지 않고 걷는다(징검다리가 딛음 · 글월이 들어 올림).
func lift_glyph(z: Dictionary) -> void:
	if not zones.has(z):
		return
	zones.erase(z)
	w.events.push(&"zone_end", {"id": z["id"], "kind": z["kind"], "read": false, "lift": true})


## 바람길(돌개 a2) 위면 빨라짐 비율.
func haste_at(p: Vector2) -> float:
	var h := 0.0
	for z: Dictionary in zones:
		var on := z["pos"] as Vector2
		if float(z["length"]) > 0.0:   # 긴 띠(바람길): 띠에서 가장 가까운 곳까지
			on = Geometry2D.get_closest_point_to_segment(p, on, on + (z["dir"] as Vector2) * float(z["length"]))
		if float(z["haste"]) > 0.0 and p.distance_squared_to(on) <= float(z["r"]) * float(z["r"]):
			h = maxf(h, float(z["haste"]))
	return h


## 이 기술의 주 장판 안인가(봉화 비추는 칼 — 밝은 자리 안의 적에게 치명타).
func in_zone_of(p: Vector2, key: StringName) -> bool:
	for z: Dictionary in zones:
		if z["key"] == key and bool(z["main"]) and zone_dist(z, p) <= float(z["r"]):
			return true
	return false


## 장판 모양(12-23): 보통은 pos 둘레 원, length가 있으면 pos → pos + dir × length 띠(반너비 r).
func zone_end(z: Dictionary) -> Vector2:
	return (z["pos"] as Vector2) + (z["dir"] as Vector2) * float(z.get("length", 0.0))


func zone_dist(z: Dictionary, p: Vector2) -> float:
	if float(z.get("length", 0.0)) <= 0.0:
		return p.distance_to(z["pos"])
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, z["pos"], zone_end(z)))


func zone_mid(z: Dictionary) -> Vector2:
	return ((z["pos"] as Vector2) + zone_end(z)) * 0.5


func zone_reach(z: Dictionary) -> float:
	return float(z["r"]) + float(z.get("length", 0.0)) * 0.5


## 심연 개방: 틈 위 보통 적 가운데 생명이 below 아래인 적은 떨어져 사라짐(틱마다).
func _fall_in(z: Dictionary) -> void:
	var below := float((z["fall"] as Dictionary).get("below", 0.15))
	for c in w.hash.query(zone_mid(z), zone_reach(z) + 1.0, 1.2):
		var e := c as Enemy
		if e != null and e.targetable() and e.rank == "normal" and e.hp <= e.hp_max * below and zone_dist(z, e.pos) - e.radius <= float(z["r"]):
			w.fall_kill(e, z["key"])


## 돌기둥(돌기둥 처형장, 12-23): zone.posts = {pts [[앞, 오른쪽]...], r 기둥 굵기, arm 서고 나서 깨질 수 있기까지(초),
## shatter {length, angle, mul, knock} 깨지며 나(내 자리)에게서 먼 쪽으로 쏟아지는 돌 산탄, chain_r 옆 기둥까지 이어 깨짐(m), chain_t 그 사이 초}.
## 내 평타·기술이 선 기둥에 닿으면 깨짐(wall_struck에서). 깨진 기둥 둘레 chain_r 안의 선 기둥은 chain_t 뒤 차례로 깨짐.
func posts_struck(center: Vector2, reach: float) -> void:
	for z: Dictionary in zones:
		var ps: Dictionary = z["posts"]
		if ps.is_empty() or float(z["time"]) - float(z["left"]) < float(ps.get("arm", 0.4)):
			continue
		var ups: Array = z["post_up"]
		for k in ups.size():
			if bool(ups[k]) and ((z["post_at"] as Array)[k] as Vector2).distance_to(center) <= reach + float(ps.get("r", 1.0)):
				_break_post(z, k)


func _break_post(z: Dictionary, k: int) -> void:
	var ps: Dictionary = z["posts"]
	var ups: Array = z["post_up"]
	if not bool(ups[k]):
		return
	ups[k] = false
	var at: Vector2 = (z["post_at"] as Array)[k]
	var out := at - w.player.pos
	var odir: Vector2 = out.normalized() if out.length_squared() > 0.01 else z["dir"]
	var q: Dictionary = (ps.get("shatter", {}) as Dictionary).duplicate()
	q["shape"] = "cone"
	_shattering = true
	w.mods.ctx = {"last": not ups.has(true), "i": -1}
	var res := w.strike_area(q, at, odir, str(z["src"]), z["key"], {})
	w.mods.ctx = {}
	_shattering = false
	w.events.push(&"delayed_strike", {"key": z["key"], "sub": "post_shatter", "src": str(z["src"]), "pos": at, "dir": odir,
		"center": res["center"], "radius": res["r"], "shape": "cone", "hits": res["hits"], "kills": res["kills"], "from": at,
		"elem": "", "look": "post_shatter", "a": res["a"], "b": res["b"]})
	var cr := float(ps.get("chain_r", 3.2))
	for j in ups.size():
		if bool(ups[j]) and ((z["post_at"] as Array)[j] as Vector2).distance_to(at) <= cr:
			var queued := false
			for pq: Array in z["post_q"]:
				if int(pq[0]) == j:
					queued = true
			if not queued:
				(z["post_q"] as Array).append([j, float(ps.get("chain_t", 0.12))])


func _tick_posts(z: Dictionary, dt: float) -> void:
	var q: Array = z["post_q"]
	var due: Array = []
	for j in range(q.size() - 1, -1, -1):
		q[j][1] = float(q[j][1]) - dt
		if float(q[j][1]) <= 0.0:
			due.append(int(q[j][0]))
			q.remove_at(j)
	for k: int in due:
		_break_post(z, k)


## 남은 거신의 팔(양손도끼 거신의 팔 a2, 12-23): echo_combo 장판(나를 따라다님)이 있는 동안 평타를 휘두를 때마다 거신의 팔이
## 같은 쪽으로 크게 한 번 더 휩쓺. 평타가 아무도 못 맞혀도 휘두르면 나감.
func combo_echo(at: Vector2, dir: Vector2) -> void:
	for z: Dictionary in zones:
		var ec: Dictionary = z.get("echo_combo", {})
		if ec.is_empty():
			continue
		var q: Dictionary = ec.duplicate()
		q["shape"] = str(ec.get("shape", "cone"))
		z["ec_n"] = int(z.get("ec_n", 0)) + 1
		if int(ec.get("big_every", 0)) > 0 and int(z["ec_n"]) % int(ec["big_every"]) == 0:   # 쌍도끼 광란의 장단: 다섯 박자마다 큰 울림
			q.merge(ec.get("big", {}), true)
		var res := w.strike_area(q, at, dir, str(z["src"]), z["key"], {})
		if float(ec.get("ext", 0.0)) > 0.0 and int(res["hits"]) > 0:   # 맞힐수록 조금씩 길어짐(ext_max초까지)
			var add := minf(float(ec["ext"]), maxf(float(ec.get("ext_max", 2.0)) - float(z.get("ext_sum", 0.0)), 0.0))
			z["ext_sum"] = float(z.get("ext_sum", 0.0)) + add
			z["left"] = float(z["left"]) + add
		if float(ec.get("quick", 0.0)) > 0.0:   # 박자가 점점 빨라짐: 울림마다 평타 빠르기 +quick(quick_max까지), 장판이 남은 동안 · quick0 = 처음부터(b)
			w.player.drum_k = minf(float(ec.get("quick0", 0.0)) + float(ec["quick"]) * float(z["ec_n"]), float(ec.get("quick_max", 0.3)))
			w.player.drum_t = float(z["left"])
		w.events.push(&"delayed_strike", {"key": z["key"], "sub": "arm_echo", "src": str(z["src"]), "pos": at, "dir": dir,
			"center": res["center"], "radius": res["r"], "shape": "cone", "hits": res["hits"], "kills": res["kills"], "from": at,
			"elem": "", "look": "giant_arm", "a": res["a"], "b": res["b"]})


## 선 돌기둥 자리들(화면·시험).
func posts_up(z: Dictionary) -> Array:
	var out: Array = []
	for k in (z["post_up"] as Array).size():
		if bool(z["post_up"][k]):
			out.append(z["post_at"][k])
	return out


func _tick_zones(dt: float) -> void:
	for j in range(zones.size() - 1, -1, -1):
		if j >= zones.size():
			continue
		var z: Dictionary = zones[j]
		z["left"] = float(z["left"]) - dt
		_move_zone(z, dt)
		if not (z["mf"] as Dictionary).is_empty():
			forms.tick_zone(z, dt)
		if not (z["melt"] as Dictionary).is_empty():   # 여명포: 훑은 쪽을 적어 둠(끝에 솟구침)
			z["melt_t"] = float(z["melt_t"]) - dt
			if float(z["melt_t"]) <= TICK_EPS:
				z["melt_t"] = maxf(float(z["melt_t"]) + float((z["melt"] as Dictionary).get("every", 0.15)), 0.0)
				var ds: Array = z["melt_dirs"]
				if ds.is_empty() or absf(angle_difference((ds.back() as Vector2).angle(), (z["dir"] as Vector2).angle())) > deg_to_rad(2.0):
					ds.append(z["dir"])
		if not (z["wall"] as Dictionary).is_empty():
			_wall_hold(z)
		var age := float(z["time"]) - float(z["left"])
		if float(z["grow"]) > 0.0:   # 번지는 잉걸: 가장자리로 번짐
			z["r"] = float(z["r0"]) * (1.0 + float(z["grow"]) * clampf(age / maxf(float(z["time"]), 0.1), 0.0, 1.0))
		if float(z["rune_ps"]) > 0.0 and w.player.pos.distance_to(z["pos"]) <= float(z["r"]):   # 큰 봉화: 안에서 룬빛이 빨리 참
			w.player.add_rune(float(z["rune_ps"]) * dt)
		if float(z["ember_ps"]) > 0.0 and w.player.pos.distance_to(z["pos"]) <= float(z["r"]):   # 잿불 제단: 안에서 불씨가 저절로 참
			z["ember_acc"] = float(z["ember_acc"]) + float(z["ember_ps"]) * dt
			while float(z["ember_acc"]) >= 1.0:
				z["ember_acc"] = float(z["ember_acc"]) - 1.0
				w.player.add_ember(1)
		if not (z["link_fire"] as Dictionary).is_empty():
			_tick_link_fire(z, dt)
		if not (z["strings"] as Dictionary).is_empty():
			_tick_strings(z, dt)
		if float(z["slow"]) > 0.0:
			for c in w.hash.query(zone_mid(z), zone_reach(z) + 1.0, 1.2):
				var e := c as Enemy
				if e != null and e.targetable() and zone_dist(z, e.pos) - e.radius <= float(z["r"]):
					e.slow(float(z["slow"]), 0.3)
		if not (z["post_q"] as Array).is_empty():
			_tick_posts(z, dt)
		if float(z["fuse_t"]) > 0.0:   # 올무: 도화선을 따라 차례로
			z["fuse_t"] = float(z["fuse_t"]) - dt
			if float(z["fuse_t"]) <= 0.0:
				_fire_trap(z)
			continue
		if not (z["ghosts"] as Dictionary).is_empty():
			_tick_ghosts(z, dt)
		if not (z["hops"] as Dictionary).is_empty():
			if _tick_hops(z, dt):
				continue
		if not (z["wind"] as Dictionary).is_empty():
			_tick_wind(z, dt)
		if not (z["stars"] as Dictionary).is_empty():
			_tick_stars(z, dt)
		if not (z["snap"] as Dictionary).is_empty() and age >= float(z["arm"]):
			if bool((z["snap"] as Dictionary).get("flare_pop", false)) and _in_flare(z["pos"]):   # 봉화 빛 안의 매듭: 기다리지 않고 터짐
				_fire_trap(z)
				continue
			if _snap_trap(z):
				continue
		# 틱은 나이 0·tick·2tick…에 맞고 burn초 「앞까지」(g1.3.350 — 끝 칸을 넣으면 2초 0.1초 틱이 스물하나가 됨: 셈은 burn ÷ tick)
		if float(z["tick"]) > 0.0 and float(z["mul"]) > 0.0 and age < float(z["burn"]) - TICK_EPS and (z["stars"] as Dictionary).is_empty():
			z["tick_t"] = float(z["tick_t"]) - dt
			if float(z["tick_t"]) <= TICK_EPS:
				# g1.3.350: 남은 몫을 이어 더함 — 예전엔 tick으로 다시 놓아 1/60초 눈금만큼 늦어져 0.1초 틱이 0.117초(2초에 열일곱~열여덟)였다
				z["tick_t"] = maxf(float(z["tick_t"]) + float(z["tick"]), 0.0)
				var q := {"shape": "circle", "radius": float(z["r"]), "mul": float(z["mul"]), "knock": float(z["knock"]),
					"stun": float(z["stun"]), "launch": float(z["launch"])}
				if float(z["length"]) > 0.0:   # 긴 틈: 띠 판정
					q = {"shape": "seg", "pa": z["pos"], "pb": zone_end(z), "width": float(z["r"]) * 2.0, "mul": float(z["mul"]),
						"knock": float(z["knock"]), "stun": float(z["stun"]), "launch": float(z["launch"])}
				if not (z["tick_q"] as Dictionary).is_empty():
					q.merge(z["tick_q"], true)
				if not (z["fall"] as Dictionary).is_empty():
					_fall_in(z)
				var tat: Vector2 = z["pos"]
				var tdir := Vector2.RIGHT
				if not (z["wall"] as Dictionary).is_empty():   # 걸어가는 벽: 벽 앞 띠만
					var band := _wall_band(z)
					q = band[0]
					tat = band[1]
					tdir = band[2]
				var tone := float(z["tick_one"]) > 0.0
				var tone_e: Enemy = null
				if tone:   # 벼락 문자: 가장 가까운 적 하나에게만 작은 번개
					var seen: Dictionary = z["spread_seen"] if bool(z["tick_spread"]) else {}
					var ne := w.near_enemy(z["pos"], float(z["tick_one"]), seen)
					if ne == null and not seen.is_empty():   # 탈춤: 모두 한 번씩 맞았으면 다시 처음부터
						seen.clear()
						ne = w.near_enemy(z["pos"], float(z["tick_one"]), seen)
					if ne != null and bool(z["tick_spread"]):
						seen[ne.id] = true
					tone_e = ne
					tat = ne.pos if ne != null else Vector2.INF
					q["radius"] = 0.7
				if tat != Vector2.INF:
					w.mods.ctx = {"zone": bool(z["main"]), "tick": true}
					var tskip := {}
					if tone_e != null and bool(z["tick_spread"]):   # 탈춤은 한 적만: 옆에 붙은 적은 맞지 않게
						for c2 in w.hash.query(tat, tone_e.radius + 1.5, 1.2):
							if c2 != tone_e and c2 is Enemy:
								tskip[(c2 as Enemy).id] = true
					var res := w.strike_area(q, tat, tdir, str(z["src"]), z["key"], tskip, false)
					w.mods.ctx = {}
					w.events.push(&"zone_tick", {"id": z["id"], "kind": z["kind"], "pos": z["pos"], "r": z["r"], "hits": res["hits"],
						"one": tat if tone else Vector2.INF})
		if not (z["staff"] as Dictionary).is_empty():
			staff.tick_zone(z, dt)
		if float(z["left"]) <= 0.0:
			if bool(z["auto_burst"]) and str(z["glyph"]) != "":   # 터지는 잉걸: 끝에 저절로 크게 터짐
				_burst_glyph(z)
				continue
			if not (z["strings"] as Dictionary).is_empty():
				_strings_end(z)
			if not (z["end_pop"] as Dictionary).is_empty() and not (z["snap"] as Dictionary).is_empty():   # 몰아넣기: 조여 와 터짐
				var hm: Vector2 = z["home"]
				z["pos"] = (z["pos"] as Vector2).lerp(hm, float((z["end_pop"] as Dictionary).get("k", 0.5)))
				_fire_trap(z)
				continue
			if not (z["ghosts"] as Dictionary).is_empty():
				_ghosts_end(z)
			if not (z["stars"] as Dictionary).is_empty() and (z["stars"] as Dictionary).get("fall") is Dictionary:
				_stars_fall(z)
			if not (z["wind"] as Dictionary).is_empty():
				_wind_burst(z, true)
			if not (z["end_proj"] as Dictionary).is_empty():
				_end_proj(z)
			if not (z["melt"] as Dictionary).is_empty():
				_melt_end(z)
			if not (z["mf"] as Dictionary).is_empty():
				forms.ended(z)
			if not (z["end_hit"] as Dictionary).is_empty():
				_zone_end_hit(z)
			zones.remove_at(j)
			w.events.push(&"zone_end", {"id": z["id"], "kind": z["kind"], "read": false})
			w.mods.on_zone_end(z)
			w.uniq.on_zone_end(z)   # 고유 「꺼지지 않는 결계 등심」: 등이 꺼질 때
			if not (z["staff"] as Dictionary).is_empty():
				staff.zone_end(z)
			if not (z["end_zone"] as Dictionary).is_empty():   # 하늘 문: 마지막에 큰 빛이 이어서 쏟아짐
				var ez: Dictionary = (z["end_zone"] as Dictionary).duplicate()
				ez["burn"] = float(ez.get("time", 1.0))
				ez["ref_mul"] = float(z["ref_mul"])
				add_zone(ez, z["pos"], str(z["src"]), z["key"], z["dir"])


## 이 기술이 깐 장판을 모두 다음 틱에 끝냄(끝 판정 end_hit이 남). 쌍도끼 쏜살 둘째 돌진.
func end_zones_of(key: StringName) -> Array[Vector2]:
	var mids: Array[Vector2] = []   # 끝낸 장판의 가운데(이어진 살기: 줄들이 두른 안쪽)
	for z: Dictionary in zones:
		if z["key"] == key and not (z["end_hit"] as Dictionary).is_empty():
			z["left"] = minf(float(z["left"]), 0.001)
			mids.append(zone_mid(z))
	return mids


## 불의 길(잉걸 a2): 같은 기술의 다른 문자까지(range m 안) 불길이 이어져 tick마다 그 사이를 친다.
func _tick_link_fire(z: Dictionary, dt: float) -> void:
	var lf: Dictionary = z["link_fire"]
	z["link_t"] = float(z["link_t"]) - dt
	if float(z["link_t"]) > TICK_EPS:
		return
	z["link_t"] = maxf(float(z["link_t"]) + float(lf.get("tick", 0.5)), 0.0)   # g1.3.350 남은 몫을 이어 더함
	for o: Dictionary in zones:
		if o == z or o["key"] != z["key"] or str(o["glyph"]) == "" or int(o["id"]) < int(z["id"]):
			continue
		if (o["pos"] as Vector2).distance_to(z["pos"]) > float(lf.get("range", 12.0)):
			continue
		var q := {"shape": "seg", "pa": z["pos"], "pb": o["pos"], "width": float(lf.get("width", 1.4)), "mul": float(lf.get("mul", 0.3))}
		var res := w.strike_area(q, z["pos"], Vector2.RIGHT, str(z["src"]), z["key"], {}, false)
		w.events.push(&"fire_link", {"from": z["pos"], "to": o["pos"], "hits": res["hits"], "skey": z["key"]})


## 덫: 적이 r m 안에 들었나 → 터져 둘레를 치고 묶는다. 돌려줌: 터졌나.
func _snap_trap(z: Dictionary) -> bool:
	var r := float(z["r"])
	var who: Enemy = null
	for c in w.hash.query(z["pos"], r + 1.0, 1.2):
		var e := c as Enemy
		if e != null and e.targetable() and e.pos.distance_to(z["pos"]) - e.radius <= r:
			who = e
			break
	if who == null:
		return false
	_fire_trap(z)
	return true


## 봉화(홰) 빛 안인가 — 매듭이 기다리지 않고 터진다.
func _in_flare(p: Vector2) -> bool:
	for z: Dictionary in zones:
		if str(z["kind"]) == "flare" and p.distance_to(z["pos"]) <= float(z["r"]):
			return true
	return false


## 덫이 터짐(밟힘 · 이어 터짐). 룬 변화: 살얼음(묶는 대신 얼림) · 그늘(묶임 길어짐) · 불씨·번개(끝).
func _fire_trap(z: Dictionary) -> void:
	if not zones.has(z):
		return
	var sp: Dictionary = z["snap"]
	var r := float(z["r"])
	var q := {"shape": "circle", "radius": float(sp.get("radius", r)), "mul": float(sp.get("mul", 1.0)),
		"knock": float(sp.get("knock", 0.0)), "stun": float(sp.get("stun", 0.0)), "launch": float(sp.get("launch", 0.0))}
	var is_last := false
	if float(z["last_k"]) > 0.0 and bool(z["chain"]):   # 올무: 도화선의 마지막 뇌관이 가장 크게
		is_last = zones.filter(func(o: Dictionary) -> bool:
			return o != z and o["key"] == z["key"] and str(o["kind"]) == "trap" and bool(o["chain"])).is_empty()
		if is_last:
			q["mul"] = float(q["mul"]) * float(z["last_k"])
			q["radius"] = float(q["radius"]) * float(z["last_r"])
	z["ref_mul"] = float(sp.get("mul", 1.0))
	var fr: Dictionary = (w.player.skills.get(z["key"], {}) as Dictionary).get("fam_row", {})
	w.mods.ctx = {"snap": true, "last": true}
	var res := w.strike_area(q, z["pos"], Vector2.RIGHT, str(z["src"]), z["key"], {}, false)
	w.mods.ctx = {}
	var held: Array = []
	var root := float(sp.get("root", 0.0))
	if bool(fr.get("no_root", false)):
		root = 0.0
	elif str(fr.get("eff", "")) == "root" and str(fr.get("when", "")) == "hit":
		root += float(fr.get("v", 0.0))
	if root > 0.0:
		for c in w.hash.query(z["pos"], float(q["radius"]) + 1.0, 1.2):
			var e := c as Enemy
			if e != null and e.targetable() and e.pos.distance_to(z["pos"]) - e.radius <= float(q["radius"]):
				if bool(sp.get("root_heavy", false)) and e.heavy():   # 큰 덫: 정예도 온전히 묶음
					e.root_t = maxf(e.root_t, root)
				else:
					e.root(root)
				held.append(e.id)
	if sp.get("thorn") is Dictionary:   # 찔레: 꿰인 적 — 쏘아 맞히면 가시가 한 번 더 자람(_bolt_hit)
		var th: Dictionary = sp["thorn"]
		for c in w.hash.query(z["pos"], float(q["radius"]) + 1.0, 1.2):
			var e := c as Enemy
			if e != null and e.targetable() and e.pos.distance_to(z["pos"]) - e.radius <= float(q["radius"]):
				thorns[e.id] = {"t": float(th.get("t", 2.0)), "key": z["key"], "src": str(z["src"]), "spread": th.get("spread", {}),
					"q": {"shape": "circle", "radius": float(th.get("r", 3.0)), "mul": float(th.get("mul", 1.0)), "knock": float(th.get("knock", 0.3))}}
	zones.erase(z)
	var rw: Dictionary = z["rewind"]
	if not rw.is_empty():   # 되감기는 불꽃(연쇄 뇌관 a2): 터진 자리를 모아 두었다가 마지막 뒤 거꾸로 gap초마다 한 번 더
		var rp: Array = rewind_pts.get(z["key"], [])
		rp.append(z["pos"])
		rewind_pts[z["key"]] = rp
		if is_last:
			rewind_pts.erase(z["key"])
			var k := 0
			for i in range(rp.size() - 2, -1, -1):
				k += 1
				w.schedule({"t": float(rw.get("gap", 0.12)) * float(k), "origin": rp[i], "dir": Vector2.RIGHT, "src": str(z["src"]),
					"key": z["key"], "kind": "fuse_rewind", "last": i == 0,
					"p": {"shape": "circle", "radius": float(rw.get("r", 3.0)), "mul": float(rw.get("mul", 0.5)), "knock": 0.4}})
	var rv: Dictionary = sp.get("revive", {})
	if not rv.is_empty() and not bool(z["revived"]):   # 되살아나는 덫(사냥터 붕괴 a2): 터진 문양이 t초 뒤 한 번 다시 켜짐(처음 크기)
		var s0: Dictionary = z.get("snap0", sp)
		revives.append({"t": float(rv.get("t", 2.0)), "pos": z["pos"], "src": str(z["src"]), "key": z["key"], "dir": z["dir"],
			"p": {"kind": "trap", "r": float(z.get("r0", z["r"])), "time": float(rv.get("life", 3.0)), "arm": float(rv.get("arm", 0.3)),
				"light": true, "shot": z["shot"], "snap": s0, "revived": true}})
	w.events.push(&"zone_end", {"id": z["id"], "kind": z["kind"], "read": true})
	w.events.push(&"trap_snap", {"pos": z["pos"], "r": float(q["radius"]), "hits": res["hits"], "held": held, "root": root,
		"skey": z["key"], "elem": str(fr.get("fam", "")), "last": is_last, "shot": bool(z.get("shot_hit", false))})
	var pg: Dictionary = z["pop_grow"]
	if not pg.is_empty():   # 몰아넣기: 하나 터질 때마다 남은 문양이 커짐 — 처음 크기에 터진 수만큼 더함(곱해 쌓으면 스물셋째에 6배가 됨), cap까지
		for o: Dictionary in zones:
			if o["key"] == z["key"] and not (o["snap"] as Dictionary).is_empty() and not (o["pop_grow"] as Dictionary).is_empty():
				if not o.has("snap0"):
					o["snap0"] = (o["snap"] as Dictionary).duplicate()
					o["r0"] = float(o["r"])
				o["pop_n"] = int(o.get("pop_n", 0)) + 1
				var s0: Dictionary = o["snap0"]
				var gk := 1.0 + minf(float(pg.get("r", 0.08)) * int(o["pop_n"]), float(pg.get("cap", 0.8)))
				var osp: Dictionary = s0.duplicate()
				osp["radius"] = float(s0.get("radius", o["r0"])) * gk
				osp["mul"] = float(s0.get("mul", 0.3)) + minf(float(pg.get("mul", 0.02)) * int(o["pop_n"]), float(pg.get("mul_cap", 0.2)))
				o["snap"] = osp
				o["r"] = float(o["r0"]) * gk
	if sp.get("linger") is Dictionary:   # 바람 구덩이: 터진 자리에 바람이 남아 묶인 적을 계속 벰
		var lg: Dictionary = sp["linger"]
		add_zone({"kind": "wind_pit", "r": float(lg.get("r", 2.8)), "time": float(lg.get("t", 4.0)), "tick": float(lg.get("tick", 0.4)),
			"burn": float(lg.get("t", 4.0)), "mul": float(lg.get("mul", 0.25)), "light": true}, z["pos"], str(z["src"]), z["key"])
	if sp.get("then") is Dictionary:   # 하늘 매듭: 띄운 뒤 빛 화살 하나가 그 자리를 꿰뚫음
		var tq: Dictionary = (sp["then"] as Dictionary).duplicate()
		w.schedule({"t": float(tq.get("delay", 0.6)), "p": tq, "origin": z["pos"], "dir": ((z["pos"] as Vector2) - w.player.pos).normalized(),
			"src": "skill", "key": z["key"], "kind": str(tq.get("look", "trap_then")), "last": true})
	w.mods.on_zone_end(z)
	if bool(z["chain"]):   # 이어 터지는 덫: 같은 기술의 다른 덫이 빛 줄을 따라 차례로 터짐
		var next: Array = zones.filter(func(o: Dictionary) -> bool: return o["key"] == z["key"] and str(o["kind"]) == "trap" and bool(o["chain"]))
		next.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (a["pos"] as Vector2).distance_squared_to(z["pos"]) < (b["pos"] as Vector2).distance_squared_to(z["pos"]))
		if not next.is_empty():
			var nz: Dictionary = next[0]
			w.events.push(&"trap_chain", {"from": z["pos"], "to": nz["pos"], "skey": z["key"], "gap": float(z["chain_gap"])})
			if float(z["chain_gap"]) > 0.0:   # 올무: 도화선을 타고 gap초 뒤에
				if float(nz["fuse_t"]) <= 0.0:
					nz["fuse_t"] = float(z["chain_gap"])
			else:
				_fire_trap(nz)


## 움직이는 바닥(고유 룬 g1.3.222): follow = 나를 따라옴(새벽을 데려가는 자·마지막 등심), drift = 놓은 쪽으로 초당 m씩 drift_m까지(걸어가는 각인).
func _move_zone(z: Dictionary, dt: float) -> void:
	var ch := str(z["chase"])
	if ch != "":   # 광휘의 비: 빛기둥이 커서(세 갈래 볕은 저마다 다른 적)를 따라감
		var to: Vector2 = w.player.cursor
		if ch == "enemy" and not (z["bound"] as Dictionary).is_empty():   # 거수 포박: 묶인 적에게만 붙어 있음(쓰러지면 사슬도 끝)
			var be := w.enemy_by_id(int(z["chase_id"]))
			if be == null or not be.targetable():
				z["left"] = minf(float(z["left"]), 0.0)
				return
			z["pos"] = be.pos
			return
		if ch == "enemy":
			var te := _chase_target(z)
			if te != null:
				to = te.pos
		if to == Vector2.ZERO and ch == "cursor":
			return
		var d: Vector2 = to - (z["pos"] as Vector2)
		var step := float(z["chase_v"]) * dt
		z["pos"] = to if d.length() <= step else (z["pos"] as Vector2) + d.normalized() * step
		return
	if bool(z.get("follow", false)):
		z["pos"] = w.player.pos
		if float(z["steer"]) > 0.0:   # 벼림: 줄기가 커서 쪽으로 돈다(초당 steer°)
			var want: Vector2 = w.player.cursor - w.player.pos
			if want.length_squared() > 0.04:
				var da := deg_to_rad(float(z["steer"])) * dt
				var wa := want.angle() + deg_to_rad(float(z["steer_off"]))
				z["dir"] = Vector2.from_angle(rotate_toward((z["dir"] as Vector2).angle(), wa, da))
		if not (z["sweep_pop"] as Dictionary).is_empty():
			_tick_sweep(z, dt)
	elif float(z["steer"]) > 0.0:   # 여명포: 땅에 박아 둔 포의 줄기가 그 자리에서 커서 쪽으로 돈다(초당 steer°)
		var want2: Vector2 = w.player.cursor - (z["pos"] as Vector2)
		if want2.length_squared() > 0.04:
			z["dir"] = Vector2.from_angle(rotate_toward((z["dir"] as Vector2).angle(), want2.angle(), deg_to_rad(float(z["steer"])) * dt))
	elif float(z.get("drift", 0.0)) > 0.0 and float(z["drift_left"]) > 0.0:
		var step := minf(float(z["drift"]) * dt, float(z["drift_left"]))
		var to: Vector2 = (z["pos"] as Vector2) + (z["dir"] as Vector2) * step
		if w.nav != null and not w.nav.walkable(to):
			z["drift_left"] = 0.0
			return
		if not (z["wall"] as Dictionary).is_empty() and not _wall_carry(z, (z["dir"] as Vector2) * step):
			z["drift_left"] = 0.0   # 무거운 몸·막힌 땅에 걸리면 벽이 그 자리에 서서 짓누름
			return
		z["pos"] = to
		z["drift_left"] = float(z["drift_left"]) - step


## 걸어가는 벽(천벽 a2, 밸런스 12-23 「밀리는 적은 벽과 가는 동안 계속 맞게」): 벽이 mv만큼 나아갈 때 벽 앞에 닿은 적을 함께 밀고 감.
## 휜 벽은 벽 둘레(arc_r) 바깥에 닿은 적을 둘레 밖으로, 곧은 벽은 벽 앞으로. 안쪽(나와 벽 사이)의 적은 밀지 않는다.
## 무거운 몸(정예·네임드·보스)이나 밀려날 자리가 막혔으면 false — 벽이 그 자리에 선다(적은 그대로 벽 앞에서 계속 맞음).
func _wall_carry(z: Dictionary, mv: Vector2) -> bool:
	var wl: Dictionary = z["wall"]
	var d: Vector2 = z["dir"]
	var pos: Vector2 = z["pos"]
	var arc := float(wl.get("arc", 0.0))
	var rr := float(wl.get("arc_r", 4.0))
	var half_w := float(wl.get("w", 8.0)) * 0.5
	var side := Vector2(-d.y, d.x)
	var cc := pos - d * rr
	var moves: Array = []
	for c in w.hash.query(cc if arc > 0.0 else pos, (rr if arc > 0.0 else half_w) + 3.0, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable():
			continue
		var to := Vector2.INF
		if arc > 0.0:
			var v := e.pos - cc
			var dist := v.length()
			if dist < rr - 0.3 or dist > rr + e.radius + 0.6:
				continue
			if absf(angle_difference(d.angle(), v.angle())) > deg_to_rad(arc) * 0.5 + atan2(e.radius, maxf(dist, 0.1)):
				continue
			var vn := e.pos - (cc + mv)
			var need := rr + e.radius + 0.1
			if vn.length() >= need:
				continue
			to = cc + mv + (vn.normalized() if vn.length_squared() > 1e-6 else d) * need
		else:
			var ahead := (e.pos - pos).dot(d)
			if ahead < -0.3 or ahead > e.radius + 0.6 or absf((e.pos - pos).dot(side)) > half_w + e.radius:
				continue
			var ahead_new := ahead - mv.dot(d)
			if ahead_new >= e.radius + 0.1:
				continue
			to = e.pos + d * (e.radius + 0.1 - ahead_new)
		if e.heavy() or (w.nav != null and not w.nav.walkable(to)):
			return false
		moves.append([e, to])
	for m: Array in moves:
		(m[0] as Enemy).pos = m[1]
	return true


## 빛의 벽은 몸도 막는다(천벽 「4초 동안 탄과 적을 막는다」, g1.3.330): 벽 앞(바깥)에 있던 적은 벽을 넘어 들어오지 못하고,
## 안쪽(나와 벽 사이)에 있던 적은 벽을 넘어 나가지 못한다. 처음 본 자리의 쪽을 z.sides에 적어 두고 그쪽으로 되밀어 냄.
## 휜 벽은 벽이 두른 각 안에서만, 곧은 벽은 벽 너비 안에서만 — 옆으로 돌아가면 지나감.
func _wall_hold(z: Dictionary) -> void:
	var wl: Dictionary = z["wall"]
	var d: Vector2 = z["dir"]
	var pos: Vector2 = z["pos"]
	var arc := float(wl.get("arc", 0.0))
	var rr := float(wl.get("arc_r", 4.0))
	var half_w := float(wl.get("w", 8.0)) * 0.5
	var side := Vector2(-d.y, d.x)
	var cc := pos - d * rr
	if not z.has("sides"):
		z["sides"] = {}
	var sides: Dictionary = z["sides"]
	for c in w.hash.query(cc if arc > 0.0 else pos, (rr if arc > 0.0 else half_w) + 2.5, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable():
			continue
		var sd := 0.0
		var v := e.pos - cc
		if arc > 0.0:
			if absf(angle_difference(d.angle(), v.angle())) > deg_to_rad(arc) * 0.5 + atan2(e.radius, maxf(v.length(), 0.1)):
				sides.erase(e.id)
				continue
			sd = v.length() - rr
		else:
			if absf((e.pos - pos).dot(side)) > half_w + e.radius:
				sides.erase(e.id)
				continue
			sd = (e.pos - pos).dot(d)
		if not sides.has(e.id):
			sides[e.id] = 1 if sd >= 0.0 else -1
			continue
		var want := 0.0
		if int(sides[e.id]) > 0 and sd < e.radius:
			want = e.radius + 0.02
		elif int(sides[e.id]) < 0 and sd > -e.radius:
			want = -e.radius - 0.02
		else:
			continue
		var to := e.pos + d * (want - sd)
		if arc > 0.0:
			to = cc + (v.normalized() if v.length_squared() > 1e-6 else d) * (rr + want)
		if w.nav == null or w.nav.walkable(to):
			e.pos = to


## 벽 장판의 틱 판정: 벽 앞 띠(휜 벽 = 둘레 바깥 고리 한 겹, 곧은 벽 = 벽 앞 띠). 제 벽을 쏟지 않음(no_shatter).
func _wall_band(z: Dictionary) -> Array:
	var wl: Dictionary = z["wall"]
	var d: Vector2 = z["dir"]
	var q := {"mul": float(z["mul"]), "knock": float(z["knock"]), "stun": float(z["stun"]), "launch": float(z["launch"]), "no_shatter": true}
	if float(wl.get("arc", 0.0)) > 0.0:
		var rr := float(wl.get("arc_r", 4.0))
		q.merge({"shape": "ring", "at": 0.0, "radius": rr + 0.7, "width": 2.0, "angle": float(wl["arc"]) + 10.0})
		return [q, (z["pos"] as Vector2) - d * rr, d]
	var side := Vector2(-d.y, d.x) * float(wl.get("w", 8.0)) * 0.5
	var c: Vector2 = (z["pos"] as Vector2) + d * 0.7
	q.merge({"shape": "seg", "pa": c - side, "pb": c + side, "width": 2.0})
	return [q, c, d]


## 세 갈래 볕: 이 빛기둥이 따라갈 적 — 쫓던 적이 살아 18m 안이면 그대로, 아니면 다른 빛기둥이 쫓지 않는 가장 가까운 적(모두 쫓기면 아무나 가까운 적).
func _chase_target(z: Dictionary) -> Enemy:
	var cur := w.enemy_by_id(int(z["chase_id"]))
	if cur != null and cur.targetable() and cur.pos.distance_to(z["pos"]) < 18.0:
		return cur
	var taken := {}
	for o: Dictionary in zones:
		if o != z and o["key"] == z["key"] and str(o["chase"]) == "enemy":
			taken[int(o["chase_id"])] = true
	var best: Enemy = null
	var any: Enemy = null
	var bd := 18.0
	var ad := 18.0
	for c in w.hash.query(z["pos"], 18.0, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable():
			continue
		var d := e.pos.distance_to(z["pos"])
		if d < ad:
			ad = d
			any = e
		if d < bd and not taken.has(e.id):
			bd = d
			best = e
	if best == null:
		best = any
	z["chase_id"] = best.id if best != null else -1
	return best


## 빛 줄 끝점들(하늘을 매는 시위): 놓은 쪽(dir)으로 len m 줄 n개를 옆으로 gap m씩 나란히. 돌려줌: [[a, b], ...].
func string_segs(z: Dictionary) -> Array:
	var sg: Dictionary = z["strings"]
	var dir: Vector2 = z["dir"]
	var side := Vector2(-dir.y, dir.x)
	var n := maxi(int(sg.get("n", 8)), 1)
	var half := float(sg.get("len", 26.0)) * 0.5
	var out: Array = []
	for j in n:
		var o := (float(j) - float(n - 1) * 0.5) * float(sg.get("gap", 2.6))
		var c: Vector2 = (z["pos"] as Vector2) + side * o
		out.append([c - dir * half, c + dir * half])
	return out


## 줄에 닿은 적을 한 번씩(줄 여럿에 걸쳐도 한 번). ctx = 떨림은 장판 틱, 튕김은 마지막.
func _strike_strings(z: Dictionary, p: Dictionary, ctx: Dictionary) -> int:
	var sg: Dictionary = z["strings"]
	var once := {}
	var hits := 0
	for seg: Array in string_segs(z):
		var q := {"shape": "seg", "pa": seg[0], "pb": seg[1], "width": float(sg.get("width", 1.4)), "mul": float(p.get("mul", 0.5)),
			"knock": float(p.get("knock", 0.2)), "stun": float(p.get("stun", 0.0)), "break": float(p.get("break", 1.0))}
		w.mods.ctx = ctx
		hits += int(w.strike_area(q, z["pos"], z["dir"], str(z["src"]), z["key"], once, false)["hits"])
		w.mods.ctx = {}
	return hits


## 내가 쏜 만큼 줄이 떨림(한 장면에 여러 발이면 한 번, every초 사이, 많아야 max번) + 스스로 우는 줄(auto초마다, max와 따로).
func _tick_strings(z: Dictionary, dt: float) -> void:
	var sg: Dictionary = z["strings"]
	z["pluck_cd"] = float(z["pluck_cd"]) - dt
	var whys: Array[String] = []
	if int(z["pluck_n"]) >= int(sg.get("max", 8)):
		z["plucks"] = 0
	elif int(z["plucks"]) > 0 and float(z["pluck_cd"]) <= 0.0:
		z["plucks"] = 0
		z["pluck_cd"] = float(sg.get("every", 0.15))
		z["pluck_n"] = int(z["pluck_n"]) + 1
		whys.append("shot")
	if float(sg.get("auto", 0.0)) > 0.0:
		z["auto_t"] = float(z["auto_t"]) + dt
		if float(z["auto_t"]) >= float(sg["auto"]) - 1e-4:
			z["auto_t"] = float(z["auto_t"]) - float(sg["auto"])
			whys.append("auto")
	for why: String in whys:
		var hits := _strike_strings(z, sg, {"zone": true, "tick": true})
		w.events.push(&"strings_pluck", {"id": z["id"], "pos": z["pos"], "dir": z["dir"], "hits": hits, "why": why, "skey": z["key"]})


## 4초 끝: 줄을 한꺼번에 튕김(snap) — 마지막 활(final)이면 줄을 모아 하늘만 한 화살 하나를 줄 끝에서 쏜다.
func _strings_end(z: Dictionary) -> void:
	var sg: Dictionary = z["strings"]
	var sn: Dictionary = sg.get("snap", {})
	if float(sn.get("mul", 0.0)) > 0.0:
		var hits := _strike_strings(z, sn, {"snap": true, "last": true})
		w.events.push(&"strings_snap", {"id": z["id"], "pos": z["pos"], "dir": z["dir"], "hits": hits, "skey": z["key"]})
	if sg.get("final") is Dictionary:
		var fp: Dictionary = (sg["final"] as Dictionary).duplicate()
		fp["no_pluck"] = true
		fp["is_last"] = true
		var dir: Vector2 = z["dir"]
		fire((z["pos"] as Vector2) - dir * float(sg.get("len", 26.0)) * 0.5, dir, fp, str(z["src"]), z["key"])


## 장판 끝에 한 번 크게(광휘의 비 — 구름이 닫히며 마지막 한 줄기).
func _zone_end_hit(z: Dictionary) -> void:
	var q: Dictionary = (z["end_hit"] as Dictionary).duplicate()
	q["shape"] = "circle"
	if bool(q.get("per_beat", false)):   # 마지막 북(광란의 장단 b2): 그동안 친 박자를 한 번에(박자마다 mul)
		q["mul"] = float(q.get("mul", 0.1)) * float(maxi(int(z.get("ec_n", 0)), 1))
	if bool(q.get("far", false)) and float(z["length"]) > 0.0:   # 임계(룬 과충전포 b2): 다 뿜은 뒤 줄기 위 커서 거리(줄기 끝까지)에서 크게 터짐
		var fat: Vector2 = (z["pos"] as Vector2) + (z["dir"] as Vector2) * clampf((w.player.cursor - (z["pos"] as Vector2)).length(),
			float(q.get("radius", 3.0)), float(z["length"]))
		w.mods.ctx = {"snap": true, "last": true}
		var rf := w.strike_area(q, fat, z["dir"], str(z["src"]), z["key"], {}, false)
		w.mods.ctx = {}
		w.events.push(&"delayed_strike", {"key": z["key"], "sub": str(q.get("look", "zone_end_hit")), "src": str(z["src"]), "pos": fat,
			"dir": z["dir"], "center": fat, "radius": float(q.get("radius", 3.0)), "shape": "circle", "hits": rf["hits"], "kills": rf["kills"],
			"from": z["pos"], "elem": "", "look": str(q.get("look", "")), "a": fat, "b": fat})
		return
	var to_hand := bool(q.get("to_hand", false))   # 쌍익 투척: 도끼가 손으로 돌아오며 그 길을 벰(장판 자리 → 지금 내 자리)
	if float(z["length"]) > 0.0 or to_hand:   # 긴 틈이 닫히며 씹어 부숨: 띠 전체
		q["shape"] = "seg"
		q["pa"] = z["pos"]
		q["pb"] = w.player.pos if to_hand else zone_end(z)
		q["width"] = float(q.get("width", float(z["r"]) * 2.0))
		w.mods.ctx = {"snap": true, "last": true}
		var r2 := w.strike_area(q, z["pos"], z["dir"], str(z["src"]), z["key"], {}, false)
		w.mods.ctx = {}
		w.events.push(&"delayed_strike", {"key": z["key"], "sub": str(q.get("look", "zone_end_hit")), "src": str(z["src"]), "pos": z["pos"],
			"dir": z["dir"], "center": r2["center"], "radius": r2["r"], "shape": "seg", "hits": r2["hits"], "kills": r2["kills"],
			"from": z["pos"], "elem": "", "look": str(q.get("look", "")), "a": r2["a"], "b": r2["b"]})
		return
	if float(q.get("per_glyph", 0.0)) > 0.0:   # 그믐: 둘레에 문자가 많이 겹칠수록 기둥이 굵어짐(셋까지)
		var ng := 0
		for o: Dictionary in zones:
			if o != z and str(o["glyph"]) != "" and (o["pos"] as Vector2).distance_to(z["pos"]) <= float(q.get("radius", 2.0)) + 3.0:
				ng += 1
		q["radius"] = float(q.get("radius", 2.0)) * (1.0 + float(q["per_glyph"]) * float(mini(ng, 3)))
	if q.get("hand") is Dictionary:   # 빛을 삼킨 손: 어둠에서 솟은 손이 그 안의 가장 센 적을 움켜쥠
		var hd: Dictionary = (q["hand"] as Dictionary).duplicate()
		hd["shape"] = "circle"
		var tg := pick_strong(z["pos"], float(q.get("radius", 2.0)), 1)
		var pd := {"t": float(hd.get("delay", 0.5)), "p": hd, "origin": z["pos"], "dir": Vector2.RIGHT, "src": str(z["src"]),
			"key": z["key"], "kind": "dark_hand", "last": true}
		if not tg.is_empty():
			pd["origin"] = tg[0].pos
			pd["follow"] = tg[0].id
		w.schedule(pd)
	w.mods.ctx = {"snap": true, "last": true}
	var res := w.strike_area(q, z["pos"], Vector2.RIGHT, str(z["src"]), z["key"], {}, false)
	w.mods.ctx = {}
	w.events.push(&"delayed_strike", {"key": z["key"], "sub": str(q.get("look", "zone_end_hit")), "src": str(z["src"]), "pos": z["pos"],
		"dir": Vector2.RIGHT, "center": z["pos"], "radius": float(q.get("radius", 2.0)), "shape": "circle", "hits": res["hits"],
		"kills": res["kills"], "from": z["pos"], "elem": "", "look": str(q.get("look", "")), "a": z["pos"], "b": z["pos"]})


## 가장 센 적 n(멸망의 화살비 기둥 화살): center r m 안을 생명 최대 → 지금 생명 순으로. 적이 n보다 적으면 다시 처음부터(한 적이 여럿 맞음).
func pick_strong(center: Vector2, r: float, n: int) -> Array[Enemy]:
	var cands: Array[Enemy] = []
	for c in w.hash.query(center, r + 1.0, 1.2):
		var e := c as Enemy
		if e != null and e.targetable() and e.pos.distance_to(center) - e.radius <= r:
			cands.append(e)
	cands.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.hp_max > b.hp_max or (is_equal_approx(a.hp_max, b.hp_max) and a.hp > b.hp))
	var out: Array[Enemy] = []
	if cands.is_empty():
		return out
	for j in n:
		out.append(cands[j % cands.size()])
	return out


## 빛을 내는 바닥(신호 화살·새벽 화살비·등불 결계·대일몰 불길) 안인가 — World.in_light가 묻는다.
func lit(p: Vector2) -> bool:
	for z: Dictionary in zones:
		if bool(z["light"]) and p.distance_squared_to(z["pos"]) <= float(z["r"]) * float(z["r"]):
			return true
	return false


## 이 적이 받는 피해 배수(사냥감 표식 + 신호 화살 빛 기둥 안).
func dmg_k(e: Enemy) -> float:
	var k := 1.0
	if e.id == mark_id or marks2.has(e.id):   # 번진 표식(쌍석궁)도 같은 배
		k += float(w.data.section("mark").get("bonus", 0.25)) + w.player.growth.gear("mark_dmg")   # 장궁 옵션 「표식」
		if e.id != mark_id:
			k += w.player.growth.gear("spread_dmg")   # 쌍석궁 옵션 「번짐」
	var v := 0.0
	for z: Dictionary in zones:
		if float(z["vuln"]) > 0.0 and e.pos.distance_to(z["pos"]) - e.radius <= float(z["r"]):
			v = maxf(v, float(z["vuln"]))
	if e.hex_t > 0.0:   # 룬 변형 그림자(g1.3.194): 약해져 피해를 더 받음
		k += e.hex_k
	if e.frozen():   # 점등사: 언 적은 다음 피해를 더 받음(얼려 깨기)
		k += float(w.data.section("glyph").get("frozen_bonus", 0.0))
	return k + v


# ------------------------------------------------------------------ 새긴 문자(마법사)

## 판정 하나가 문자를 덮치면 그 문자가 읽혀 터진다(문자를 새긴 기술 자신은 빼고).
## center·reach = 판정 모양을 둘러싼 원(부채꼴·띠는 World.strike_area가 넘겨줌).
func read_glyphs_in(center: Vector2, reach: float, key: StringName) -> void:
	if not w.device.reads(key):
		return
	for z: Dictionary in zones.duplicate():
		if str(z["glyph"]) == "" or z["key"] == key:
			continue
		if center.distance_to(z["pos"]) <= reach + float(z["r"]) * 0.6:
			_burst_glyph(z)


func _read_glyphs_on_segment(a: Vector2, b: Vector2, width: float, key: StringName) -> void:
	if not w.device.reads(key):
		return
	for z: Dictionary in zones.duplicate():
		if str(z["glyph"]) == "" or z["key"] == key:
			continue
		var q := Geometry2D.get_closest_point_to_segment(z["pos"], a, b)
		if q.distance_to(z["pos"]) <= width + float(z["r"]) * 0.5:
			_burst_glyph(z)


## 서리 낭독: radius m 안 문자를 모두 읽음.
func read_all(center: Vector2, radius: float) -> int:
	var n := 0
	for z: Dictionary in zones.duplicate():
		if str(z["glyph"]) != "" and center.distance_to(z["pos"]) <= radius:
			_burst_glyph(z, center)
			n += 1
	return n


## from = 읊어서 한꺼번에 읽은 자리(연쇄 점화) — 화면이 그 자리에서 문자까지 불길이 댕겨 가는 호를 그린다. 아니면 INF.
func _burst_glyph(z: Dictionary, from := Vector2.INF) -> void:
	if not zones.has(z):
		return
	w.device.on_read(z)
	zones.erase(z)
	var g := w.data.section("glyph")
	var gk := str(z["glyph"])
	var frost := gk == "frost"
	var sd: Dictionary = w.player.skills.get(z["key"], {}) if str(z["src"]) == "skill" else {}
	var q := {"shape": "circle", "radius": float(z["r"]) + 0.4, "mul": float(g.get("burst_mul", 2.4)) * (1.0 + w.player.growth.gear("letter_dmg")) * float(sd.get("dmg_k", 1.0)),
		"knock": float(g.get("ember_knock", 1.6)) if not frost else 0.4,
		"stun": float(g.get("frost_stun", 1.0)) if frost else 0.0}
	if gk == "bolt":   # 벼락 문자: 덜 밀고 잠깐 멈칫(g1.3.308)
		q["knock"] = 0.6
		q["stun"] = 0.3
	elif gk == "shadow":   # 그믐 문자: 밀지 않고 발을 무겁게
		q["knock"] = 0.2
		q["slow"] = 0.5
	if not sd.is_empty():
		w.mods.ctx = {"glyph": z["key"], "last": true}
	var res := w.strike_area(q, z["pos"], Vector2.RIGHT, "glyph", &"glyph", {}, false)
	w.mods.ctx = {}
	if not sd.is_empty():
		_glyph_extra(z, sd)
	w.events.push(&"zone_end", {"id": z["id"], "kind": z["kind"], "read": true})
	w.events.push(&"glyph_read", {"pos": z["pos"], "r": float(z["r"]) + 0.4, "glyph": z["glyph"], "hits": res["hits"],
		"kills": res["kills"], "from": from})
	w.uniq.on_spread(z["pos"])   # 고유 「낭독자의 울림 관」: 연쇄 점화를 쓰는 동안 불길이 옮겨붙은 문자 자리
	if not sd.is_empty():
		w.mods.on_glyph_burst(z)
	staff.on_glyph_burst(z)


## 문자 터짐 덧(된서리·잉걸 진화): 서리 들판 · 서리 가시 · 온통 서리(둘레 문자도) · 얼음 성 · 땅속의 해.
func _glyph_extra(z: Dictionary, sd: Dictionary) -> void:
	var bu: Dictionary = z["burst"]
	if bu.is_empty():
		return
	var key: StringName = z["key"]
	var at: Vector2 = z["pos"]
	if bu.get("field") is Dictionary:
		var f: Dictionary = bu["field"]
		add_zone({"kind": str(f.get("kind", "frost_field")), "elem": "frost", "r": float(f.get("r", 4.0)), "time": float(f.get("time", 3.0)),
			"slow": float(f.get("slow", 0.5)), "light": true}, at, "skill", key)
	if bu.get("spike") is Dictionary:
		var sp: Dictionary = bu["spike"]
		var q := {"shape": "circle", "radius": float(sp.get("radius", 1.4)), "mul": float(sp.get("mul", 1.6)), "launch": float(sp.get("launch", 1.0)), "knock": 0.4}
		w.schedule({"t": 0.12, "p": q, "origin": at, "dir": Vector2.RIGHT, "src": "skill", "key": key, "kind": "ice_spike"})
	if bu.get("ring") is Dictionary:
		var rg: Dictionary = bu["ring"]
		w.events.push(&"ice_ring", {"pos": at, "n": int(rg.get("n", 6)), "r": float(rg.get("r", 3.4)), "t": float(rg.get("t", 1.0)), "skey": key})
		var q2 := {"shape": "circle", "radius": float(rg.get("radius", 3.8)), "mul": float(rg.get("mul", 1.2)), "knock": 0.2, "stun": 0.4}
		w.schedule({"t": float(rg.get("t", 1.0)), "p": q2, "origin": at, "dir": Vector2.RIGHT, "src": "skill", "key": key, "kind": "ice_shatter"})
	if bu.get("pillar") is Dictionary:
		var pl: Dictionary = bu["pillar"]
		add_zone({"kind": "fire_pillar", "elem": "ember", "r": float(pl.get("r", 2.2)), "time": float(pl.get("t", 2.0)),
			"tick": float(pl.get("tick", 0.25)), "burn": float(pl.get("t", 2.0)), "mul": float(pl.get("mul", 0.3)), "light": true}, at, "skill", key)
	if float(bu.get("chain_r", 0.0)) > 0.0:   # 온통 서리: 둘레 같은 기술 문자로 번져 함께 터짐
		for o: Dictionary in zones.duplicate():
			if o["key"] == key and str(o["glyph"]) != "" and (o["pos"] as Vector2).distance_to(at) <= float(bu["chain_r"]):
				w.events.push(&"glyph_chain", {"from": at, "to": o["pos"], "skey": key})
				_burst_glyph(o, at)


# ------------------------------------------------------------------ 쌍석궁(12-23 hx — 연출 전)

## 내 화살·탄이 적에게 맞은 뒤: 달리며(run_age) 표식 적을 맞히면 표식이 r m 안 가장 가까운 다른 적에게 번짐(많아야 max, t초) ·
## 가시에 꿰인 적이면 가시가 한 번 더 자라 둘레를 꿰뚫음(그 적에게 한 번).
func _bolt_hit(pr: Dictionary, e: Enemy) -> void:
	var src := str(pr["src"])
	if src != "combo" and src != "skill":
		return
	var ms: Dictionary = w.data.kit().get("mark_spread", {})
	if not ms.is_empty() and w.player.run_age <= float(ms.get("run", 0.35)) and (e.id == mark_id or marks2.has(e.id)) \
			and marks2.size() < int(ms.get("max", 3)):
		var best: Enemy = null
		var bd := float(ms.get("r", 5.0))
		for c in w.hash.query(e.pos, bd, 1.2):
			var o := c as Enemy
			if o == null or o == e or not o.targetable() or o.id == mark_id or marks2.has(o.id):
				continue
			var dd := o.pos.distance_to(e.pos)
			if dd < bd:
				bd = dd
				best = o
		if best != null:
			marks2[best.id] = float(ms.get("t", 4.0))
			w.events.push(&"mark_spread", {"from": e.pos, "to": best.pos, "id": best.id})
	if thorns.has(e.id) and e.targetable():
		var th: Dictionary = thorns[e.id]
		thorns.erase(e.id)
		var res := w.strike_area(th["q"], e.pos, pr["dir"], str(th["src"]), th["key"], {}, false)
		w.events.push(&"delayed_strike", {"key": th["key"], "sub": "thorn_grow", "src": str(th["src"]), "pos": e.pos, "dir": pr["dir"],
			"center": e.pos, "radius": float((th["q"] as Dictionary)["radius"]), "shape": "circle", "hits": res["hits"], "kills": res["kills"],
			"from": e.pos, "elem": "", "look": "thorn_grow", "a": e.pos, "b": e.pos})
		var spd: Dictionary = th.get("spread", {})
		if not spd.is_empty():   # 번지는 가시밭(가시 지옥 a2): 자란 가시 둘레 r m 안 적 n에게 새 가시(가시는 cap까지)
			var ns := 0
			for c in w.hash.query(e.pos, float(spd.get("r", 4.0)) + 1.0, 1.2):
				var o := c as Enemy
				if o == null or o == e or not o.targetable() or thorns.has(o.id) or o.pos.distance_to(e.pos) > float(spd.get("r", 4.0)):
					continue
				if ns >= int(spd.get("n", 2)) or thorns.size() >= int(spd.get("cap", 12)):
					break
				thorns[o.id] = {"t": float(spd.get("t", 2.0)), "key": th["key"], "src": th["src"], "spread": spd, "q": th["q"]}
				w.events.push(&"thorn_spread", {"from": e.pos, "to": o.pos, "id": o.id, "skey": th["key"]})
				ns += 1


## 탄이 a→b를 지나며 「쏘면 터지는」 것(장판 shot)을 맞혔나: 별(가장 가까운 별 하나) · 유탄 · 뇌관.
func _shot_zones(pr: Dictionary, a: Vector2, b: Vector2) -> void:
	var src := str(pr["src"])
	if (src != "combo" and src != "skill") or bool(pr.get("no_pop", false)):
		return
	for z: Dictionary in zones.duplicate():
		var stk: Dictionary = z["struck"]
		if not stk.is_empty() and zones.has(z) and z["key"] != pr.get("key", &"") \
				and (z["pos"] as Vector2).distance_to(Geometry2D.get_closest_point_to_segment(z["pos"], a, b)) <= float(stk.get("r", 1.5)):
			_struck_pop(z)
		var sh: Dictionary = z["shot"]
		if sh.is_empty() or not zones.has(z):
			continue
		var hr := float(sh.get("r", 1.2))
		if not (z["stars"] as Dictionary).is_empty():
			var pts: Array = z["star_pts"]
			for k in pts.size():
				if not (z["star_out"] as Dictionary).has(k) and (pts[k] as Vector2).distance_to(Geometry2D.get_closest_point_to_segment(pts[k], a, b)) <= hr:
					_star_pop(z, k)
					break
			continue
		var zp: Vector2 = z["pos"]
		if zp.distance_to(Geometry2D.get_closest_point_to_segment(zp, a, b)) > hr:
			continue
		if not (z["hops"] as Dictionary).is_empty():
			_hop_pop(z)
		elif not (z["snap"] as Dictionary).is_empty():
			z["shot_hit"] = true
			_fire_trap(z)


## 잔상(바람발·온바람): every초마다(처음은 바로) 지금 내 자리에 하나(많아야 max) — 놓이는 순간 r m 안 가장 가까운 적에게 한 발(shot).
func _tick_ghosts(z: Dictionary, dt: float) -> void:
	var gh: Dictionary = z["ghosts"]
	var pts: Array = z["ghost_pts"]
	z["ghost_t"] = float(z["ghost_t"]) - dt
	if float(z["ghost_t"]) > TICK_EPS or pts.size() >= int(gh.get("max", 6)):
		return
	z["ghost_t"] = maxf(float(z["ghost_t"]) + float(gh.get("every", 0.5)), 0.0)   # g1.3.350 남은 몫을 이어 더함
	var at := w.player.pos
	if str(gh.get("place", "")) == "near":   # 한 놈 둘러싸기(온바람 b): 가장 가까운 적 하나의 둘레 ring m에 돌아가며
		var tg := w.near_enemy(w.player.pos, float(gh.get("r", 14.0)), {})
		if tg != null:
			at = tg.pos + Vector2.from_angle(2.39996 * float(pts.size())) * float(gh.get("ring", 4.0))
			if w.nav != null and not w.nav.walkable(at):
				at = tg.pos.lerp(at, 0.5)
	pts.append(at)
	w.events.push(&"ghost_drop", {"id": z["id"], "pos": at, "n": pts.size(), "skey": z["key"], "kind": z["kind"]})
	var shp: Dictionary = gh.get("shot", {})
	if float(shp.get("mul", 0.0)) > 0.0:
		_ghost_fire(z, at, shp, "near")


func _ghost_fire(z: Dictionary, at: Vector2, shp: Dictionary, to: String, fallback := "") -> void:
	var gh: Dictionary = z["ghosts"]
	var dir := Vector2.ZERO
	var tid := -1
	var q: Dictionary = shp.duplicate()
	q["no_pluck"] = true
	q["no_pop"] = true
	if to == "center" or to == "cursor":   # 온바람: 모든 잔상이 한 자리로(사이의 적을 꿰뚫음) — center 내 쪽 · cursor 끝날 때 커서 자리(z.pos)
		var d: Vector2 = (w.player.pos if to == "center" else z["pos"] as Vector2) - at
		if d.length() < 0.5:
			d = Vector2.from_angle(w.player.facing) * 0.5
		dir = d.normalized()
		q["range"] = d.length() + float(shp.get("over", 2.0))
	else:
		# 긴 잔상(a) · 흩어 쏘는 끝(백 개의 그림자 a, g1.3.365 shp.spread): 아직 안 겨눈 적부터 돌아가며
		var spread := bool(gh.get("spread", false)) or bool(shp.get("spread", false))
		var seen: Dictionary = z["spread_seen"] if spread else {}
		var ne := w.near_enemy(at, float(gh.get("r", 9.0)), seen)
		if ne == null and not seen.is_empty():
			seen.clear()
			ne = w.near_enemy(at, float(gh.get("r", 9.0)), seen)
		if ne == null:
			if fallback != "":
				_ghost_fire(z, at, shp, fallback)   # 둘레에 적이 없으면 원래 쏘던 곳(커서 자리)으로
			return
		if spread:
			seen[ne.id] = true
		dir = (ne.pos - at).normalized() if ne.pos.distance_to(at) > 0.05 else Vector2.from_angle(w.player.facing)
		if shp.has("over"):
			q["range"] = ne.pos.distance_to(at) + float(shp["over"])
		tid = ne.id
	fire(at, dir, q, str(z["src"]), z["key"], tid)


## 끝: 잔상 모두가 한꺼번에 쏘고 사라짐(end.to = near 저마다 가까운 적 · center 내 쪽 · cursor 끝날 때 커서 자리, 351).
## 진화(g1.3.353): to = surround 잔상들이 가장 가까운 적을 둘러싸고 쏨(에워싸기) · swap 쏜 뒤 가장 먼 잔상 자리로 옮겨 가 잔상 모두가
## 한 번 더(자리 바꿈) · again 초 뒤 한 번 더(두 번째 신호) · end_dash 다 쏜 뒤 잔상들 가운데를 가르며 지나감(바람의 처형).
func _ghosts_end(z: Dictionary) -> void:
	var gh: Dictionary = z["ghosts"]
	var en: Dictionary = gh.get("end", {})
	if float(en.get("mul", 0.0)) <= 0.0:
		return
	if str(en.get("to", "near")) == "cursor":   # 백 개의 그림자(g1.3.351): 일제 사격과 끝 터짐이 커서 자리(지금 내 자리에서 최대 reach m)로
		var sp: Vector2 = w.player.pos + (w.player.cursor - w.player.pos).limit_length(float(en.get("reach", 10.0)))
		if w.nav != null and not w.nav.walkable(sp):
			var ns := w.nav.nearest_walkable(sp, 3.0)
			sp = ns if ns != Vector2.INF else w.player.pos
		z["pos"] = sp
	var pts: Array = (z["ghost_pts"] as Array).duplicate()
	if str(en.get("to", "")) == "surround":
		var tg := w.near_enemy(w.player.pos, float(gh.get("r", 9.0)) + 3.0, {})
		if tg != null:
			for i in pts.size():
				var sp := tg.pos + Vector2.from_angle(TAU * float(i) / float(maxi(pts.size(), 1))) * float(en.get("ring", 3.0))
				pts[i] = sp if w.nav == null or w.nav.walkable(sp) else tg.pos.lerp(sp, 0.5)
	_volley(z, en, pts)
	if bool(en.get("swap", false)) and not pts.is_empty():
		var far: Vector2 = pts[0]
		for q: Vector2 in pts:
			if q.distance_to(w.player.pos) > far.distance_to(w.player.pos):
				far = q
		w.events.push(&"ghost_swap", {"from": w.player.pos, "to": far, "skey": z["key"]})
		w.player.pos = far
		_volley(z, en, pts)
	if float(en.get("again", 0.0)) > 0.0:
		volleys.append({"t": float(en["again"]), "z": z, "en": en, "pts": pts})
	if gh.get("end_dash") is Dictionary and not pts.is_empty():
		var ed: Dictionary = gh["end_dash"]
		var mid := Vector2.ZERO
		for q: Vector2 in pts:
			mid += q
		mid /= float(pts.size())
		var from := w.player.pos
		var go := mid - from
		var dir := go.normalized() if go.length() > 0.3 else Vector2.from_angle(w.player.facing)
		var to := mid + dir * float(ed.get("over", 3.0))
		if w.nav != null and not w.nav.line_clear(from, to):
			to = mid if w.nav.walkable(mid) else from
		w.player.pos = to
		var q2 := {"shape": "seg", "pa": from, "pb": to, "width": float(ed.get("width", 2.0)), "mul": float(ed.get("mul", 1.0)),
			"knock": float(ed.get("knock", 0.6))}
		w.mods.ctx = {"snap": true, "last": true}
		var res := w.strike_area(q2, from, dir, str(z["src"]), z["key"], {}, false)
		w.mods.ctx = {}
		w.events.push(&"delayed_strike", {"key": z["key"], "sub": "ghost_cut", "src": str(z["src"]), "pos": from, "dir": dir,
			"center": from.lerp(to, 0.5), "radius": from.distance_to(to), "shape": "seg", "hits": res["hits"], "kills": res["kills"],
			"from": from, "elem": "", "look": "ghost_cut", "a": from, "b": to})


## en.spread(g1.3.365 백 개의 그림자 a, 밸런스 스레드 12-23): 잔상마다 아직 안 겨눈 가까운 적을 하나씩(없으면 원래 to) — 흩어진 적에게도 닿게.
func _volley(z: Dictionary, en: Dictionary, pts: Array) -> void:
	var to := str(en.get("to", "near"))
	var spread := bool(en.get("spread", false))
	if spread:
		(z["spread_seen"] as Dictionary).clear()
	for at: Vector2 in pts:
		if spread:
			_ghost_fire(z, at, en, "near", "" if to == "near" or to == "surround" else to)
		else:
			_ghost_fire(z, at, en, "near" if to == "surround" else to)
	w.events.push(&"ghost_volley", {"id": z["id"], "pts": pts.duplicate(), "to": to, "pos": z["pos"] if to == "cursor" else w.player.pos,
		"skey": z["key"], "kind": z["kind"]})


## 유탄(불똥): first초 뒤부터 gap초마다 pts의 다음 자리로 튀어 rs[i] m · muls[i]로 터짐. 다 튀면 끝. 돌려줌: 끝났나.
func _tick_hops(z: Dictionary, dt: float) -> bool:
	var hp: Dictionary = z["hops"]
	z["hop_t"] = float(z["hop_t"]) - dt
	if float(z["hop_t"]) > 0.0:
		return false
	var pts: Array = hp.get("pts", [])
	var i := int(z["hop_i"])
	if i >= pts.size():
		return false
	var dir: Vector2 = z["dir"]
	var pt: Array = pts[i]
	var at: Vector2 = (z["hop_base"] as Vector2) + dir * float(pt[0]) + Vector2(-dir.y, dir.x) * float(pt[1])
	if w.nav != null and not w.nav.walkable(at):   # 벽에 부딪힘: 그 앞에서 튐
		var na := w.nav.nearest_walkable(at, 3.0)
		at = na if na != Vector2.INF else z["pos"]
	z["pos"] = at
	var rs: Array = hp.get("rs", [3.0])
	var ms: Array = hp.get("muls", [0.4])
	var q := {"shape": "circle", "radius": float(rs[mini(i, rs.size() - 1)]), "mul": float(ms[mini(i, ms.size() - 1)]),
		"knock": float(hp.get("knock", 0.3))}
	w.mods.ctx = {"zone": true, "last": i == pts.size() - 1}
	var res := w.strike_area(q, at, dir, str(z["src"]), z["key"], {}, false)
	w.mods.ctx = {}
	w.events.push(&"delayed_strike", {"key": z["key"], "sub": "grenade_hop", "src": str(z["src"]), "pos": at, "dir": dir, "center": at,
		"radius": float(q["radius"]), "shape": "circle", "hits": res["hits"], "kills": res["kills"], "from": at, "elem": "",
		"look": "grenade_hop", "a": at, "b": at, "n": i})
	z["hop_i"] = i + 1
	z["hop_t"] = float(hp.get("gap", 0.25))
	var done := i + 1 >= pts.size()
	if done:
		zones.erase(z)
		w.events.push(&"zone_end", {"id": z["id"], "kind": z["kind"], "read": false})
	# 불꽃 연쇄(작열 유탄 a2)는 쏘아 맞혀 크게 터진 유탄(_hop_pop)에서만 옮겨 붙음 — 함께 튀는 유탄끼리 첫 튐에서 서로 터뜨리면
	# 남은 몫이 모두 가까운 자리에서 터져 6m 적엔 0.2배였음(g1.3.353 봇).
	return done


## 불꽃 연쇄(작열 유탄 a2): 터진 불꽃 안의 같은 기술 다른 유탄이 남은 터짐 몫 그대로(chain.k) 함께 터짐 — 그 불꽃이 또 다른 것을.
func _hop_chain(z: Dictionary, at: Vector2, r: float) -> void:
	var ch: Dictionary = (z["hops"] as Dictionary).get("chain", {})
	if ch.is_empty():
		return
	for o: Dictionary in zones.duplicate():
		if o == z or not zones.has(o) or o["key"] != z["key"] or (o["hops"] as Dictionary).is_empty():
			continue
		if (o["pos"] as Vector2).distance_to(at) <= r + float(ch.get("reach", 0.5)):
			w.events.push(&"grenade_chain", {"from": at, "to": o["pos"], "skey": z["key"]})
			_hop_pop(o, float(ch.get("k", 1.0)))


## 유탄을 쏘아 맞힘: 공중에서 바로 크게(남은 터짐 몫 × pop.k, pop.r m) 터지고 끝.
func _hop_pop(z: Dictionary, k_over := -1.0) -> void:
	if not zones.has(z):
		return
	var hp: Dictionary = z["hops"]
	var pop: Dictionary = hp.get("pop", {})
	var ms: Array = hp.get("muls", [0.4])
	var left := 0.0
	for k in range(int(z["hop_i"]), (hp.get("pts", []) as Array).size()):
		left += float(ms[mini(k, ms.size() - 1)])
	var q := {"shape": "circle", "radius": float(pop.get("r", 4.5)), "mul": left * (k_over if k_over > 0.0 else float(pop.get("k", 1.2))),
		"knock": float(pop.get("knock", 0.8))}
	var at: Vector2 = z["pos"]
	zones.erase(z)
	w.mods.ctx = {"snap": true, "last": true}
	var res := w.strike_area(q, at, z["dir"], str(z["src"]), z["key"], {}, false)
	w.mods.ctx = {}
	w.events.push(&"zone_end", {"id": z["id"], "kind": z["kind"], "read": true})
	w.events.push(&"delayed_strike", {"key": z["key"], "sub": "grenade_pop", "src": str(z["src"]), "pos": at, "dir": z["dir"], "center": at,
		"radius": float(q["radius"]), "shape": "circle", "hits": res["hits"], "kills": res["kills"], "from": at, "elem": "",
		"look": "grenade_pop", "a": at, "b": at})
	_hop_chain(z, at, float(q["radius"]))


## 별자리 줄(별 k → k + link): 띠 판정 목록. link가 목록이면 칸마다(성좌 난사 [5, 6] = 다섯 칸 건너 + 가운데를 지나는 맞은편).
func star_segs(z: Dictionary) -> Array:
	var st: Dictionary = z["stars"]
	var pts: Array = z["star_pts"]
	var n := pts.size()
	var lks: Array = st["link"] if st.get("link") is Array else [st.get("link", 5)]
	var out: Array = []
	for lv: Variant in lks:
		var lk := int(lv)
		for k in n:
			if lk * 2 == n and k >= n / 2:   # 맞은편끼리면 같은 줄을 두 번 긋지 않음
				break
			out.append([pts[k], pts[(k + lk) % n]])
	return out


func _strike_stars(z: Dictionary, mul: float, ctx: Dictionary) -> int:
	var st: Dictionary = z["stars"]
	var once := {}
	var hits := 0
	for sg: Array in star_segs(z):
		var q := {"shape": "seg", "pa": sg[0], "pb": sg[1], "width": float(st.get("width", 1.2)), "mul": mul, "knock": 0.0}
		w.mods.ctx = ctx
		hits += int(w.strike_area(q, z["pos"], z["dir"], str(z["src"]), z["key"], once, false)["hits"])
		w.mods.ctx = {}
	return hits


## 별줄: tick초마다 줄에 닿은 적을 한 번씩.
func _tick_stars(z: Dictionary, dt: float) -> void:
	var spin := float((z["stars"] as Dictionary).get("spin", 0.0))
	if spin != 0.0:   # 도는 별자리(성좌 난사 a2): 별이 쓴 자리를 두고 초당 spin°
		var c: Vector2 = z["pos"]
		var pts: Array = z["star_pts"]
		for k in pts.size():
			pts[k] = c + ((pts[k] as Vector2) - c).rotated(deg_to_rad(spin) * dt)
	z["tick_t"] = float(z["tick_t"]) - dt
	if float(z["tick_t"]) > TICK_EPS or float(z["mul"]) <= 0.0:
		return
	z["tick_t"] = maxf(float(z["tick_t"]) + float(z["tick"]), 0.0)   # g1.3.350 남은 몫을 이어 더함
	var hits := _strike_stars(z, float(z["mul"]), {"zone": true, "tick": true})
	w.events.push(&"zone_tick", {"id": z["id"], "kind": z["kind"], "pos": z["pos"], "r": z["r"], "hits": hits, "one": Vector2.INF})


## 별을 쏘아 맞힘: 그 별이 터지고(pop) 줄 전체가 번쩍(flash — 줄에 닿은 적을 한 번 더). 별마다 한 번.
func _star_pop(z: Dictionary, k: int) -> void:
	var st: Dictionary = z["stars"]
	(z["star_out"] as Dictionary)[k] = true
	var at: Vector2 = (z["star_pts"] as Array)[k]
	var pop: Dictionary = st.get("pop", {})
	var q := {"shape": "circle", "radius": float(pop.get("r", 2.5)), "mul": float(pop.get("mul", 0.8)), "knock": float(pop.get("knock", 0.6))}
	w.mods.ctx = {"snap": true}
	var res := w.strike_area(q, at, z["dir"], str(z["src"]), z["key"], {}, false)
	w.mods.ctx = {}
	var fl := float((st.get("flash", {}) as Dictionary).get("mul", 0.0))
	var fh := _strike_stars(z, fl, {"snap": true, "last": true}) if fl > 0.0 else 0
	w.events.push(&"star_pop", {"id": z["id"], "pos": at, "k": k, "hits": res["hits"], "flash": fh, "skey": z["key"]})


## 줄달음: 달린(run_age) 시간이 stage_t초 쌓일 때마다 바람이 한 단계 커짐(셋까지 — 틱 배·반지름·빨라짐, 셋째는 스치면 날아가고 회피가
## 번개 이동). stop초 멈추면 쌓인 바람이 앞으로 터지고(burst) 첫 단계로.
func _tick_wind(z: Dictionary, dt: float) -> void:
	var wd: Dictionary = z["wind"]
	if w.player.run_age <= 0.12:
		z["run_t"] = float(z["run_t"]) + dt
		z["still_t"] = 0.0
	else:
		z["still_t"] = float(z["still_t"]) + dt
		if float(z["still_t"]) >= float(wd.get("stop", 0.3)) and float(z["run_t"]) > 0.0:
			_wind_burst(z, false)
			z["run_t"] = 0.0
	var st := 1 + mini(int(float(z["run_t"]) / maxf(float(wd.get("stage_t", 1.4)), 0.1)), 2)
	if st != int(z["stage"]):
		w.events.push(&"wind_stage", {"id": z["id"], "stage": st, "pos": z["pos"], "skey": z["key"]})
	z["stage"] = st
	var ms: Array = wd.get("muls", [z["mul"]])
	var rs: Array = wd.get("rs", [z["r"]])
	var hs: Array = wd.get("haste", [0.0])
	z["mul"] = float(ms[mini(st - 1, ms.size() - 1)])
	z["r"] = float(rs[mini(st - 1, rs.size() - 1)])
	z["haste"] = float(hs[mini(st - 1, hs.size() - 1)])
	z["knock"] = float(wd.get("knock3", 1.5)) if st >= 3 else float(wd.get("knock", 0.1))
	w.player.wind_blink = st >= 3 and bool(wd.get("blink", true))
	var tr: Dictionary = wd.get("trail", {})
	if not tr.is_empty() and w.player.run_age <= 0.12:   # 폭풍 길(a2): 달린 길에 every m마다 바람이 t초 남아 벰
		if z["trail_last"] == Vector2.INF:
			z["trail_last"] = w.player.pos
		elif w.player.pos.distance_to(z["trail_last"]) >= float(tr.get("every", 1.5)):
			z["trail_last"] = w.player.pos
			add_zone({"kind": "wind_trail", "r": float(tr.get("r", 2.0)), "time": float(tr.get("t", 2.0)), "tick": float(tr.get("tick", 0.5)),
				"burn": float(tr.get("t", 2.0)), "mul": float(tr.get("mul", 0.1)), "light": true}, w.player.pos, str(z["src"]), z["key"])


## 쌓인 바람이 앞(바라보는 쪽)으로 터짐 — 단계마다 burst.muls. 끝(last)이면 번개 이동도 거둠.
func _wind_burst(z: Dictionary, last: bool) -> void:
	var wd: Dictionary = z["wind"]
	var bs: Dictionary = wd.get("burst", {})
	var ms: Array = bs.get("muls", [0.5])
	var st := int(z["stage"])
	var dir := Vector2.from_angle(w.player.facing)
	var q := {"shape": "cone", "length": float(bs.get("length", 7.0)), "angle": float(bs.get("angle", 100.0)),
		"mul": float(ms[mini(st - 1, ms.size() - 1)]), "knock": float(bs.get("knock", 1.0))}
	w.mods.ctx = {"snap": true, "last": last}
	var res := w.strike_area(q, w.player.pos, dir, str(z["src"]), z["key"], {}, false)
	w.mods.ctx = {}
	w.events.push(&"delayed_strike", {"key": z["key"], "sub": "wind_burst", "src": str(z["src"]), "pos": w.player.pos, "dir": dir,
		"center": w.player.pos + dir * float(q["length"]) * 0.5, "radius": float(q["length"]), "shape": "cone", "hits": res["hits"],
		"kills": res["kills"], "from": w.player.pos, "elem": "", "look": "wind_burst", "a": w.player.pos, "b": w.player.pos + dir * float(q["length"]),
		"stage": st})
	z["stage"] = 1
	if last:
		w.player.wind_blink = false


## 미친바람: 끝에 떨어지는 두 석궁을 받아 몸에서 count발(가장 가까운 적 쪽, 없으면 바라보는 쪽). 받는 순간(press.window초 안) 그 칸을
## 눌렀으면 탄이 터짐(explode_r · explode_mul).
func _end_proj(z: Dictionary) -> void:
	var ep: Dictionary = (z["end_proj"] as Dictionary).duplicate()
	var from := w.player.pos
	var ne := w.near_enemy(from, float(ep.get("range", 12.0)), {})
	var dir := (ne.pos - from).normalized() if ne != null and ne.pos.distance_to(from) > 0.05 else Vector2.from_angle(w.player.facing)
	var pr_: Dictionary = ep.get("press", {})
	var pressed := not pr_.is_empty() and float(w.player.press_age.get(z["key"], 99.0)) <= float(pr_.get("window", 0.3))
	if pressed:
		ep["explode_r"] = float(pr_.get("explode_r", 3.0))
		ep["explode_mul"] = float(pr_.get("explode_mul", 0.5))
	ep["no_pluck"] = true
	ep["no_pop"] = true
	fire_fan(from, dir, ep, str(z["src"]), z["key"])
	w.events.push(&"catch_shots", {"pos": from, "dir": dir, "pressed": pressed, "skey": z["key"]})


## 지나간 자리(룬 과충전포 a2): 줄기가 every초마다 지금 훑는 자리(길이의 at배)에 표를 남기고, delay초 뒤 그 자리가 터짐(max번).
func _tick_sweep(z: Dictionary, dt: float) -> void:
	var sw: Dictionary = z["sweep_pop"]
	z["sweep_t"] = float(z["sweep_t"]) - dt
	if float(z["sweep_t"]) > TICK_EPS or int(z["sweep_n"]) >= int(sw.get("max", 5)):
		return
	z["sweep_t"] = maxf(float(z["sweep_t"]) + float(sw.get("every", 0.3)), 0.0)
	z["sweep_n"] = int(z["sweep_n"]) + 1
	var at: Vector2 = (z["pos"] as Vector2) + (z["dir"] as Vector2) * float(z["length"]) * float(sw.get("at", 0.6))
	var q := {"shape": "circle", "radius": float(sw.get("r", 2.2)), "mul": float(sw.get("mul", 0.3)), "knock": 0.3}
	if bool(sw.get("line", false)):   # 줄 따라 이어지는 폭발: 그때 훑던 줄기 전체가 뒤늦게 터짐(너비 r×2)
		q = {"shape": "seg", "pa": z["pos"], "pb": zone_end(z), "width": float(sw.get("r", 1.5)) * 2.0, "mul": float(sw.get("mul", 0.3)),
			"knock": 0.3}
	w.schedule({"t": float(sw.get("delay", 0.8)), "origin": at, "dir": z["dir"], "src": str(z["src"]), "key": z["key"], "kind": "sweep_pop",
		"last": false, "p": q})
	w.events.push(&"sweep_mark", {"pos": at, "delay": float(sw.get("delay", 0.8)), "skey": z["key"]})


## 떨어지는 별자리(성좌 난사 b2): 끝에 아직 남은 별이 모두 한꺼번에 제자리로 떨어짐(별마다 fall.r m).
func _stars_fall(z: Dictionary) -> void:
	var fl: Dictionary = (z["stars"] as Dictionary)["fall"]
	var pts: Array = z["star_pts"]
	var hits := 0
	for k in pts.size():
		if (z["star_out"] as Dictionary).has(k):
			continue
		var q := {"shape": "circle", "radius": float(fl.get("r", 2.0)), "mul": float(fl.get("mul", 0.4)), "knock": float(fl.get("knock", 0.6))}
		w.mods.ctx = {"snap": true, "last": true}
		hits += int(w.strike_area(q, pts[k], z["dir"], str(z["src"]), z["key"], {}, false)["hits"])
		w.mods.ctx = {}
	w.events.push(&"stars_fall", {"id": z["id"], "pts": pts.duplicate(), "r": float(fl.get("r", 2.0)), "hits": hits, "skey": z["key"]})


# ------------------------------------------------------------------ 대쇠뇌(12-23)

var _netting := false
var _binding := false


## 포격이 닿으면 터지는 장판(박힌 쇠못·쇳물 못): 내 평타·기술 판정(center·reach)이 struck.r 안에 닿으면. 같은 기술·장판 틱은 빼고.
func zones_struck(center: Vector2, reach: float, key: StringName) -> void:
	if bool(w.mods.ctx.get("tick", false)):
		return
	for z: Dictionary in zones.duplicate():
		var st: Dictionary = z["struck"]
		if st.is_empty() or z["key"] == key or not zones.has(z):
			continue
		if zone_dist(z, center) > reach + float(st.get("r", 1.5)):
			continue
		_struck_pop(z)


## 터짐 한 번: 장판 자리 둘레 radius. n번 다 터지면(end) 장판이 끝남. gap초 안에는 다시 안 터짐.
func _struck_pop(z: Dictionary) -> void:
	var st: Dictionary = z["struck"]
	if float(z["time"]) - float(z["left"]) < float(st.get("arm", 0.1)) or int(z["struck_n"]) >= int(st.get("n", 1)):
		return
	if w.time - float(z["struck_at"]) < float(st.get("gap", 0.3)):
		return
	z["struck_n"] = int(z["struck_n"]) + 1
	z["struck_at"] = w.time
	var q := {"shape": "circle", "radius": float(st.get("radius", 3.0)), "mul": float(st.get("mul", 1.0)), "knock": float(st.get("knock", 0.8)),
		"stun": float(st.get("stun", 0.0)), "break": float(st.get("break", 1.0))}
	var last := int(z["struck_n"]) >= int(st.get("n", 1))
	w.mods.ctx = {"snap": true, "last": last}
	var res := w.strike_area(q, z["pos"], z["dir"], str(z["src"]), z["key"], {}, false)
	w.mods.ctx = {}
	w.events.push(&"delayed_strike", {"key": z["key"], "sub": str(st.get("look", "struck")), "src": str(z["src"]), "pos": z["pos"],
		"dir": z["dir"], "center": z["pos"], "radius": float(q["radius"]), "shape": "circle", "hits": res["hits"], "kills": res["kills"],
		"from": z["pos"], "elem": "", "look": str(st.get("look", "struck")), "a": z["pos"], "b": z["pos"]})
	if last and bool(st.get("end", true)):
		z["left"] = minf(float(z["left"]), 0.0)


## 그물(전격 봉쇄망): 내 판정이 그물 안의 적(at 가운데 하나라도)을 맞히면 그물 안 다른 적 모두가 mul × share. 그물 자신·장판 틱은 빼고.
func net_spread(at: Array, mul: float, src: String, key: StringName, once: Dictionary) -> void:
	if _netting or (src != "skill" and src != "combo") or mul <= 0.0 or bool(w.mods.ctx.get("tick", false)):
		return
	for z: Dictionary in zones.duplicate():
		var nt: Dictionary = z["net"]
		if nt.is_empty() or z["key"] == key or not zones.has(z):
			continue
		var inside := false
		for p: Vector2 in at:
			if p.distance_to(z["pos"]) <= float(z["r"]):
				inside = true
				break
		if not inside:
			continue
		var share := float(nt.get("share", 0.35))
		if bool(nt.get("real", false)):   # 적힌 몫 그대로: 그물 기술의 랭크·진화 배를 다시 곱하지 않음(때린 쪽 배로 바꿈)
			for e: Enemy in w.enemies:
				if e.targetable() and e.pos.distance_to(z["pos"]) <= float(z["r"]):
					share *= w.out_k(e, src, key) / maxf(w.out_k(e, "skill", z["key"]), 0.01)
					break
		_netting = true
		var q := {"shape": "circle", "radius": float(z["r"]), "mul": mul * share, "knock": 0.1, "no_shatter": true}
		var res := w.strike_area(q, z["pos"], Vector2.RIGHT, "skill", z["key"], once.duplicate(), false)
		_netting = false
		w.events.push(&"net_spread", {"id": z["id"], "pos": z["pos"], "r": z["r"], "hits": res["hits"], "skey": z["key"]})


## 사슬에 묶인 적을 칠 때마다(거수 포박): 그 적 둘레 r m에 번개(gap초에 한 번, max번까지). 장판 틱·번개 자신은 빼고.
func bound_hit(e: Enemy, src: String) -> void:
	if _binding or (src != "skill" and src != "combo") or bool(w.mods.ctx.get("tick", false)):
		return
	for z: Dictionary in zones:
		var bd: Dictionary = z["bound"]
		if bd.is_empty() or int(z["chase_id"]) != e.id:
			continue
		if w.time - float(z["bound_at"]) < float(bd.get("gap", 0.4)) or int(z["bound_n"]) >= int(bd.get("max", 3)):
			return
		z["bound_at"] = w.time
		z["bound_n"] = int(z["bound_n"]) + 1
		_binding = true
		var q := {"shape": "circle", "radius": float(bd.get("r", 5.0)), "mul": float(bd.get("mul", 0.9)), "knock": 0.3, "no_shatter": true}
		w.mods.ctx = {"snap": true, "last": int(z["bound_n"]) >= int(bd.get("max", 3))}
		var res := w.strike_area(q, e.pos, Vector2.RIGHT, str(z["src"]), z["key"], {}, false)
		w.mods.ctx = {}
		_binding = false
		w.events.push(&"delayed_strike", {"key": z["key"], "sub": "bound_bolt", "src": str(z["src"]), "pos": e.pos, "dir": Vector2.RIGHT,
			"center": e.pos, "radius": float(q["radius"]), "shape": "circle", "hits": res["hits"], "kills": res["kills"], "from": e.pos,
			"elem": "", "look": "bound_bolt", "a": e.pos, "b": e.pos})
		return


## 여명포 끝: 훑은 줄들이 한꺼번에 솟구침(한 적은 한 번 — once를 함께 씀).
func _melt_end(z: Dictionary) -> void:
	var ml: Dictionary = z["melt"]
	var once := {}
	var hits := 0
	var kills := 0
	var dirs: Array = (z["melt_dirs"] as Array).duplicate()
	if dirs.is_empty():
		dirs.append(z["dir"])
	w.mods.ctx = {"snap": true, "last": true}
	for d: Vector2 in dirs:
		var q := {"shape": "seg", "pa": z["pos"], "pb": (z["pos"] as Vector2) + d * float(z["length"]), "width": float(ml.get("width", float(z["r"]) * 2.0)),
			"mul": float(ml.get("mul", 1.0)), "knock": float(ml.get("knock", 1.0)), "stun": float(ml.get("stun", 0.0)), "break": float(ml.get("break", 1.0))}
		var res := w.strike_area(q, z["pos"], d, str(z["src"]), z["key"], once, false)
		hits += int(res["hits"])
		kills += int(res["kills"])
	w.mods.ctx = {}
	w.events.push(&"melt_burst", {"id": z["id"], "pos": z["pos"], "dirs": dirs, "length": z["length"], "hits": hits, "kills": kills,
		"skey": z["key"]})


## 표식 적이 쓰러지면 둘레에 표식(대쇠뇌 — kits.hvx.mark_burst {r, max, t, cap}): r m 안 가까운 적 max에게 t초 번진 표식(같은 +25%).
func _mark_burst(e: Enemy, mb: Dictionary) -> void:
	var cand: Array = []
	var mr := float(mb.get("r", 5.0)) * (1.0 + w.player.growth.gear("scatter"))   # 대쇠뇌 옵션 「흩뿌림」
	for c in w.hash.query(e.pos, mr, 1.2):
		var o := c as Enemy
		if o == null or o == e or not o.targetable() or o.id == mark_id or marks2.has(o.id) or o.pos.distance_to(e.pos) > mr:
			continue
		cand.append(o)
	cand.sort_custom(func(x: Enemy, y: Enemy) -> bool: return x.pos.distance_squared_to(e.pos) < y.pos.distance_squared_to(e.pos))
	var to: Array = []
	for o: Enemy in cand:
		if to.size() >= int(mb.get("max", 3)) or marks2.size() >= int(mb.get("cap", 6)):
			break
		marks2[o.id] = float(mb.get("t", 4.0))
		to.append(o.pos)
	if not to.is_empty():
		w.events.push(&"mark_burst", {"from": e.pos, "to": to, "id": e.id})


# ------------------------------------------------------------------ 사냥감 표식(사냥꾼)

func set_mark(e: Enemy) -> void:
	var mk := w.data.section("mark")
	if mk.is_empty() or e == null or not e.targetable():
		return
	var changed := e.id != mark_id
	var old := w.enemy_by_id(mark_id) if mark_id >= 0 else null
	if changed and old != null and old.targetable():
		w.mods.on_mark_move(old.pos, e)
	mark_id = e.id
	mark_t = float(mk.get("time", 10.0))
	if changed:
		w.events.push(&"mark_set", {"id": e.id, "pos": e.pos})


func _drop_mark() -> void:
	if mark_id >= 0:
		w.events.push(&"mark_clear", {"id": mark_id})
	mark_id = -1
	mark_t = 0.0


## 표식 적이 쓰러지면 가까운 적에게 옮아가고 룬빛이 찬다(사냥감을 바꿔 끝까지 쫓음).
func on_kill(e: Enemy) -> void:
	var mb: Dictionary = w.data.kit().get("mark_burst", {})
	if not mb.is_empty() and (e.id == mark_id or marks2.has(e.id)):   # 대쇠뇌: 표식 적이 터지면 둘레에 표식
		_mark_burst(e, mb)
	if e.id != mark_id:
		return
	var mk := w.data.section("mark")
	w.player.add_rune(float(mk.get("rune", 12.0)) + w.player.growth.gear("prey_rune"))   # 길잡이 무기 옵션 「몰이」
	var best: Enemy = null
	var best_d := float(mk.get("hop", 11.0))
	for c in w.hash.query(e.pos, best_d, 1.2):
		var o := c as Enemy
		if o == null or o == e or not o.targetable():
			continue
		var d := o.pos.distance_to(e.pos)
		if d < best_d:
			best_d = d
			best = o
	var from := e.pos
	_drop_mark()
	if best != null:
		set_mark(best)
		w.events.push(&"mark_hop", {"from": from, "to": best.pos, "id": best.id})
		w.device.on_hop(from, best.pos)


# ------------------------------------------------------------------ 대시 자리 룬(덫 룬 · 서린 발자국 룬)

func _on_dash() -> void:
	if not w.auto_ready("dash_mark"):   # 그릇에 담긴 룬만 터진다(성장 v2)
		return
	var au := w.data.section("auto")
	if not au.has("dash_mark"):
		return
	var dm: Dictionary = au["dash_mark"]
	var at := w.player.dash_from
	if str(dm.get("glyph", "")) != "":
		add_zone({"kind": "glyph", "glyph": str(dm["glyph"]), "r": float(dm.get("glyph_r", 2.2)),
			"time": float(dm.get("glyph_time", 6.0)), "slow": 0.2}, at, "auto", &"dash_mark")
	var q := {"shape": "circle", "radius": float(dm["radius"]), "mul": float(dm["mul"]), "knock": float(dm.get("knock", 0.0)),
		"stun": float(dm.get("stun", 0.0))}
	w.add_pending(float(dm["delay"]), q, at, w.player.dash_dir, "auto", &"dash_mark", "dash_mark")
	w.events.push(&"auto_dash_mark", {"pos": at, "delay": float(dm["delay"]), "r": float(dm["radius"]),
		"glyph": str(dm.get("glyph", ""))})
