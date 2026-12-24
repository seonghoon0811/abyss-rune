class_name GlyphForms
extends RefCounted
## 점등사 기술 변화 열두 갈래(12-24, 「컨셉 자체가 바뀌는」 변화 — def.form)의 규칙. 값은 balance arts.*.evo.
## 장판의 mf 칸(ClassCombat.add_zone → 여기 tick·ended):
##   steps  {every, still, n, delay, r, mul, stun, look, glyph {every, zone}} — 장판이 움직인 every m마다 자국, delay초 뒤 그 자리를 침
##   tether {length, width, tick, mul} — 나와 장판 사이를 잇는 줄(length m 안일 때만)
##   spin   {v, length, tick, mul, knock, read} — 초당 v° 도는 빛칼. 틱마다 그사이 훑은 부채꼴을 치므로 한 바퀴에 한 적은 한 번
##   topple {depth, side, mul, …} — 가로로 선 벽이 side(+1 앞, -1 내 쪽)로 넘어지며 depth m를 덮침
##   chain  {width, mul, delay, gap, back} — 끝날 때 자국을 이은 길 전체를 차례로 침(한 적은 한 번)
##   scatter {n, …탄} — 끝날 때 사방으로 탄 n발 · seeds {n, ring, zone} — 끝날 때 둘레에 글자를 새김
## 판정 꼴(World._resolve_skill_strike): ray 꺾이는 빛 · hurl 글자를 떼어 던짐 · swallow 글자를 삼켜 쏨 · glyph_blades 글자마다 빛칼 · end_mine 떠 있는 것을 끝냄.

const SHAPES := ["ray", "hurl", "swallow", "glyph_blades", "end_mine"]

var w: World
var _late: Array[Dictionary] = []      ## 늦게 새길 글자 {t, at, zone, key}
var _hop_pts: Dictionary = {}          ## 칸 → 이어 건너뛴 자리(세 자리 잇기)
var _hop_time: Dictionary = {}


func _init(world: World) -> void:
	w = world


func clear() -> void:
	_late.clear()
	_hop_pts.clear()
	_hop_time.clear()


func tick(dt: float) -> void:
	for j in range(_late.size() - 1, -1, -1):
		var l: Dictionary = _late[j]
		l["t"] = float(l["t"]) - dt
		if float(l["t"]) <= 0.0:
			_late.remove_at(j)
			w.combat.add_zone(l["zone"], l["at"], "skill", l["key"])


# ------------------------------------------------------------------ 장판

func tick_zone(z: Dictionary, dt: float) -> void:
	var mf: Dictionary = z["mf"]
	if mf.has("steps"):
		_steps(z, mf["steps"], dt)
	if mf.has("tether"):
		_tether(z, mf["tether"], dt)
	if mf.has("spin"):
		_spin(z, mf["spin"], dt)


func _steps(z: Dictionary, st: Dictionary, dt: float) -> void:
	var pts: Array = z["mf_pts"]
	if pts.size() >= int(st.get("n", 12)):
		return
	var at: Vector2 = z["pos"]
	z["mf_t"] = float(z["mf_t"]) + dt
	var moved := INF if pts.is_empty() else at.distance_to(pts.back())
	# 서 있어도 still초마다 하나(0이면 걸을 때만)
	var still := float(st.get("still", 0.0))
	if moved < float(st.get("every", 1.2)) and (still <= 0.0 or float(z["mf_t"]) < still):
		return
	z["mf_t"] = 0.0
	pts.append(at)
	var delay := float(st.get("delay", 0.5))
	if float(st.get("mul", 0.0)) > 0.0:
		w.schedule({"t": delay, "p": {"shape": "circle", "radius": float(st.get("r", 1.8)), "mul": float(st["mul"]),
			"knock": float(st.get("knock", 0.2)), "stun": float(st.get("stun", 0.0)), "launch": float(st.get("launch", 0.0)),
			"look": str(st.get("look", ""))}, "origin": at, "dir": z["dir"], "src": "skill", "key": z["key"],
			"kind": str(st.get("look", "form_step")), "last": false, "quiet": true})
	var gl: Dictionary = st.get("glyph", {})
	if not gl.is_empty() and pts.size() % maxi(int(gl.get("every", 3)), 1) == 0:
		_late.append({"t": delay, "at": at, "zone": gl["zone"], "key": z["key"]})
	w.events.push(&"form_step", {"id": z["id"], "form": z["form"], "pos": at, "delay": delay, "r": float(st.get("r", 1.8)), "n": pts.size(),
		"skey": z["key"]})


func _tether(z: Dictionary, th: Dictionary, dt: float) -> void:
	z["mf_t2"] = float(z["mf_t2"]) - dt
	if float(z["mf_t2"]) > ClassCombat.TICK_EPS:
		return
	z["mf_t2"] = maxf(float(z["mf_t2"]) + float(th.get("tick", 0.25)), 0.0)
	var a: Vector2 = w.player.pos
	var b: Vector2 = z["pos"]
	var on := a.distance_to(b) <= float(th.get("length", 14.0))
	var n := 0
	if on and a.distance_to(b) > 0.3:
		w.mods.ctx = {"zone": true, "tick": true}
		n = int(w.strike_area({"shape": "seg", "pa": a, "pb": b, "width": float(th.get("width", 1.4)), "mul": float(th.get("mul", 0.4)),
			"knock": 0.0}, a, (b - a).normalized(), "skill", z["key"], {}, false)["hits"])
		w.mods.ctx = {}
	w.events.push(&"form_tether", {"id": z["id"], "a": a, "b": b, "on": on, "hits": n, "skey": z["key"]})


func _spin(z: Dictionary, sp: Dictionary, dt: float) -> void:
	var v := deg_to_rad(float(sp.get("v", 300.0)))
	z["dir"] = (z["dir"] as Vector2).rotated(v * dt)
	z["mf_t2"] = float(z["mf_t2"]) + dt
	var tk := float(sp.get("tick", 0.1))
	if float(z["mf_t2"]) < tk - ClassCombat.TICK_EPS:
		return
	var turned := v * float(z["mf_t2"])
	z["mf_t2"] = 0.0
	var mid := (z["dir"] as Vector2).rotated(-turned * 0.5)
	w.mods.ctx = {"zone": true, "tick": true}
	w.strike_area({"shape": "cone", "length": float(sp.get("length", 8.0)), "angle": rad_to_deg(absf(turned)), "mul": float(sp.get("mul", 1.0)),
		"knock": float(sp.get("knock", 0.2))}, z["pos"], mid, "skill", z["key"], {}, false)
	w.mods.ctx = {}


## 장판이 끝난 뒤(제 시간이 다 됐거나 다시 눌러 끝냄).
func ended(z: Dictionary) -> void:
	var mf: Dictionary = z["mf"]
	var key: StringName = z["key"]
	if mf.has("topple"):
		_topple(z, mf["topple"])
	if mf.has("chain"):
		_chain(z, mf["chain"])
	if mf.has("scatter"):
		var sc: Dictionary = (mf["scatter"] as Dictionary).duplicate()
		var n := maxi(int(sc.get("n", 8)), 1)
		sc["is_last"] = true
		var skip := {}
		for j in n:
			var tid := -1
			if bool(sc.get("seek", false)):   # 저마다 다른 적으로, 모자라면 다시 처음부터
				var ne := w.near_enemy(z["pos"], float(sc.get("range", 12.0)), skip)
				if ne == null and not skip.is_empty():
					skip.clear()
					ne = w.near_enemy(z["pos"], float(sc.get("range", 12.0)), skip)
				if ne != null:
					skip[ne.id] = true
					tid = ne.id
			w.combat.fire(z["pos"], (z["dir"] as Vector2).rotated(TAU * float(j) / float(n)), sc, "skill", key, tid)
	if mf.has("seeds"):
		var se: Dictionary = mf["seeds"]
		var m := maxi(int(se.get("n", 3)), 1)
		for j in m:
			var at := (z["pos"] as Vector2) + (z["dir"] as Vector2).rotated(TAU * float(j) / float(m)) * float(se.get("ring", 2.6))
			_late.append({"t": 0.02, "at": _ground(at, z["pos"]), "zone": se["zone"], "key": key})


func _topple(z: Dictionary, tp: Dictionary) -> void:
	var along: Vector2 = z["dir"]
	var fwd := along.rotated(-PI * 0.5) * float(tp.get("side", 1.0))
	var depth := float(tp.get("depth", 5.0))
	var q := tp.duplicate()
	q["shape"] = "seg"
	q["pa"] = (z["pos"] as Vector2) + fwd * depth * 0.5
	q["pb"] = w.combat.zone_end(z) + fwd * depth * 0.5
	q["width"] = depth
	w.mods.ctx = {"snap": true, "last": true}
	var r := w.strike_area(q, q["pa"], fwd, "skill", z["key"], {}, true)
	w.mods.ctx = {}
	w.events.push(&"delayed_strike", {"key": z["key"], "sub": "form_topple", "src": "skill", "pos": z["pos"], "dir": fwd, "center": r["center"],
		"radius": depth * 0.5, "shape": "seg", "hits": r["hits"], "kills": r["kills"], "from": z["pos"], "elem": "",
		"look": str(tp.get("look", "ice_topple")), "a": q["pa"], "b": q["pb"]})


func _chain(z: Dictionary, ch: Dictionary) -> void:
	var pts: Array = (z["mf_pts"] as Array).duplicate()
	if pts.is_empty() or (pts.back() as Vector2).distance_to(z["pos"]) > 0.4:
		pts.append(z["pos"])
	if bool(ch.get("back", false)):
		pts.reverse()
	var shared := {}
	for j in range(pts.size() - 1):
		var a: Vector2 = pts[j]
		var b: Vector2 = pts[j + 1]
		w.schedule({"t": float(ch.get("delay", 0.2)) + float(ch.get("gap", 0.04)) * float(j), "p": {"shape": "seg", "pa": a, "pb": b,
			"width": float(ch.get("width", 2.0)), "mul": float(ch.get("mul", 2.0)), "knock": float(ch.get("knock", 0.6)),
			"stun": float(ch.get("stun", 0.0)), "launch": float(ch.get("launch", 0.0)), "look": str(ch.get("look", "form_chain"))},
			"origin": a, "dir": (b - a).normalized(), "src": "skill", "key": z["key"], "kind": str(ch.get("look", "form_chain")),
			"once": shared, "quiet": true, "last": j == pts.size() - 2})
	w.events.push(&"form_chain", {"id": z["id"], "form": z["form"], "pts": pts, "skey": z["key"], "width": float(ch.get("width", 2.0))})


# ------------------------------------------------------------------ 판정 꼴

func cast(p: Dictionary, key: StringName) -> void:
	match str(p.get("shape", "")):
		"ray":
			_ray(p, key)
		"hurl":
			_hurl(p, key)
		"swallow":
			_swallow(p, key)
		"glyph_blades":
			for z: Dictionary in w.combat.zones.duplicate():
				if str(z["glyph"]) != "":
					w.combat.add_zone({"kind": "form", "form": "glyph_blade", "r": float(p.get("r", 0.7)), "time": float(p.get("time", 1.8)),
						"light": true, "mf": {"spin": p["spin"]}}, z["pos"], "skill", key, w.player.skill_dir)
		"end_mine":
			for z: Dictionary in w.combat.zones:
				if z["key"] == key and not (z["mf"] as Dictionary).is_empty():
					z["left"] = minf(float(z["left"]), 0.001)


## 꺾이는 빛: 처음엔 겨눈 쪽 first m 안의 첫 글자·적까지, 그다음은 아직 안 닿은 가까운 글자(먼저)나 적으로 n번 꺾임. 닿은 글자는 읽힌다.
func _ray(p: Dictionary, key: StringName) -> void:
	var pl := w.player
	var at := pl.pos
	var dir := pl.skill_dir
	var seen := {}
	var used := {}
	var pts: Array = [at]
	var n := maxi(int(p.get("n", 5)), 1)
	for j in n:
		var got := _ray_next(at, dir if j == 0 else Vector2.ZERO, float(p.get("first", 14.0)) if j == 0 else float(p.get("hop", 9.0)), used, seen)
		if got == Vector2.INF:
			if j == 0:   # 닿을 것이 없으면 곧게 끝까지
				pts.append(at + dir * float(p.get("first", 14.0)))
			break
		pts.append(got)
		at = got
	var cor: Dictionary = p.get("corner", {})
	for j in range(pts.size() - 1):
		var a: Vector2 = pts[j]
		var b: Vector2 = pts[j + 1]
		var last := j == pts.size() - 2
		w.schedule({"t": 0.001 + float(p.get("gap", 0.06)) * float(j), "p": {"shape": "seg", "pa": a, "pb": b, "width": float(p.get("width", 1.2)),
			"mul": float(p.get("mul", 2.0)), "knock": float(p.get("knock", 0.3)), "break": float(p.get("break", 0.5)), "look": "ray"},
			"origin": a, "dir": (b - a).normalized(), "src": "skill", "key": key, "kind": "ray", "last": last})
		if not cor.is_empty():
			w.schedule({"t": 0.12 + float(p.get("gap", 0.06)) * float(j), "p": {"shape": "circle", "radius": float(cor.get("r", 2.6)),
				"mul": float(cor.get("mul", 1.5)), "knock": float(cor.get("knock", 0.6)), "look": "ray_corner"}, "origin": b,
				"dir": (b - a).normalized(), "src": "skill", "key": key, "kind": "ray_corner", "last": last, "quiet": true})
	w.events.push(&"form_ray", {"pts": pts, "gap": float(p.get("gap", 0.06)), "width": float(p.get("width", 1.2)), "skey": key})


func _ray_next(at: Vector2, dir: Vector2, reach: float, used: Dictionary, seen: Dictionary) -> Vector2:
	var best := INF
	var out := Vector2.INF
	var gid := -1
	for z: Dictionary in w.combat.zones:
		if str(z["glyph"]) == "" or used.has(z["id"]):
			continue
		var d: Vector2 = (z["pos"] as Vector2) - at
		if d.length() > reach or d.length() < 0.5 or (dir != Vector2.ZERO and absf(d.angle_to(dir)) > 0.35):
			continue
		if d.length() < best:
			best = d.length()
			out = z["pos"]
			gid = int(z["id"])
	if gid >= 0:
		used[gid] = true
		return out
	var eid := -1
	for c in w.hash.query(at + dir * reach * 0.5, reach, 1.2):
		var e := c as Enemy
		if e == null or not e.targetable() or seen.has(e.id):
			continue
		var d := e.pos - at
		if d.length() > reach or d.length() < 0.5 or (dir != Vector2.ZERO and absf(d.angle_to(dir)) > 0.2):
			continue
		if d.length() < best:
			best = d.length()
			out = e.pos
			eid = e.id
	if eid >= 0:
		seen[eid] = true
	return out


## 글자를 떼어 던짐: 내 둘레 reach m의 글자(많아야 max)를 들어 올려 겨눈 자리로 차례로 내리꽂음. 글자가 없으면 지팡이 끝의 하나만.
func _hurl(p: Dictionary, key: StringName) -> void:
	var pl := w.player
	var from: Array = []
	var kinds: Array = []
	for z: Dictionary in w.combat.zones.duplicate():
		if from.size() >= int(p.get("max", 4)):
			break
		if str(z["glyph"]) != "" and (z["pos"] as Vector2).distance_to(pl.pos) <= float(p.get("reach", 16.0)):
			from.append(z["pos"])
			kinds.append(str(z["glyph"]))
			w.combat.lift_glyph(z)
	while from.size() < int(p.get("min", 2)):
		from.append(pl.pos)
		kinds.append("bolt")
	var to := _ground(pl.pos + (pl.cursor - pl.pos).limit_length(float(p.get("range", 13.0))), pl.pos)
	var n := from.size()
	var spots: Array = []
	for j in n:
		var at := to if j == 0 else _ground(to + pl.skill_dir.rotated(TAU * float(j) / float(n)) * float(p.get("ring", 1.2)), to)
		spots.append(at)
		var t := float(p.get("fly", 0.45)) + float(p.get("gap", 0.14)) * float(j)
		var fk := str(kinds[j])
		w.schedule({"t": t, "p": {"shape": "circle", "radius": float(p.get("r", 3.4)), "mul": float(p.get("mul", 4.0)),
			"knock": float(p.get("knock", 0.8)) * (1.6 if fk == "ember" else 1.0), "launch": float(p.get("launch", 0.4)),
			"freeze": 0.8 if fk == "frost" else 0.0, "stun": 0.4 if fk == "bolt" else 0.0, "slow": 0.5 if fk == "shadow" else 0.0,
			"break": float(p.get("break", 1.0)), "look": "glyph_drop"}, "origin": at, "dir": pl.skill_dir, "from": from[j], "src": "skill",
			"key": key, "kind": "glyph_drop", "last": j == n - 1, "quiet": true})
		if p.get("leave") is Dictionary:
			var lv: Dictionary = (p["leave"] as Dictionary).duplicate()
			lv["glyph"] = fk
			_late.append({"t": t + 0.05, "at": at, "zone": lv, "key": key})
	w.events.push(&"form_hurl", {"from": from, "to": spots, "glyphs": kinds, "fly": float(p.get("fly", 0.45)), "gap": float(p.get("gap", 0.14)),
		"skey": key})


## 글자를 삼켜 쏨: 둘레 reach m의 글자(많아야 max)를 거두어, 하나마다 k배씩 세고 굵은 구슬 하나를 쏜다.
func _swallow(p: Dictionary, key: StringName) -> void:
	var pl := w.player
	var from: Array = []
	for z: Dictionary in w.combat.zones.duplicate():
		if from.size() < int(p.get("max", 3)) and str(z["glyph"]) != "" and (z["pos"] as Vector2).distance_to(pl.pos) <= float(p.get("reach", 16.0)):
			from.append(z["pos"])
			w.combat.lift_glyph(z)
	var n := from.size()
	var q: Dictionary = (p["orb"] as Dictionary).duplicate(true)
	var mk := 1.0 + float(p.get("k", 0.35)) * float(n)
	q["mul"] = float(q.get("mul", 2.0)) * mk
	q["explode_mul"] = float(q.get("explode_mul", 0.0)) * mk
	q["width"] = float(q.get("width", 1.6)) * (1.0 + 0.2 * float(n))
	q["is_last"] = true
	w.combat.fire(pl.pos, pl.skill_dir, q, "skill", key)
	w.events.push(&"form_swallow", {"from": from, "pos": pl.pos, "n": n, "skey": key})


# ------------------------------------------------------------------ 글자와 자리 바꾸기(StaffArts hops + no_end)

func hop_done(p: Dictionary, hp: Dictionary) -> void:
	var key: StringName = hp["key"]
	var first: Vector2 = hp["first"]
	if p.get("leave") is Dictionary:
		w.combat.add_zone(p["leave"], first, "skill", key)
	if w.time - float(_hop_time.get(key, -99.0)) > 6.0:
		_hop_pts[key] = []
	_hop_time[key] = w.time
	var pts: Array = _hop_pts[key]
	pts.append_array(hp["visited"])
	if not (p.get("tri") is Dictionary):
		return
	_hop_pts[key] = []
	if pts.size() < 3:
		return
	_tri(pts.slice(-3), p["tri"], key)


## 세 자리를 이은 안쪽이 통째로 터짐. 변에서 edge m까지는 바깥도 맞음(거의 한 줄로 선 세 자리도 헛되지 않게).
func _tri(pts: Array, tr: Dictionary, key: StringName) -> void:
	var c: Vector2 = ((pts[0] as Vector2) + (pts[1] as Vector2) + (pts[2] as Vector2)) / 3.0
	var edge := float(tr.get("edge", 1.6))
	var far := 0.0
	for v: Vector2 in pts:
		far = maxf(far, c.distance_to(v))
	var skip := {}
	var poly := PackedVector2Array([pts[0], pts[1], pts[2]])
	for ob in w.hash.query(c, far + edge + 3.0, 1.2):
		var e := ob as Enemy
		if e == null or Geometry2D.is_point_in_polygon(e.pos, poly):
			continue
		var d := INF
		for k in 3:
			d = minf(d, e.pos.distance_to(Geometry2D.get_closest_point_to_segment(e.pos, pts[k], pts[(k + 1) % 3])))
		if d > edge + e.radius:
			skip[e.id] = true
	w.schedule({"t": float(tr.get("delay", 0.2)), "p": {"shape": "circle", "radius": far + edge, "mul": float(tr.get("mul", 6.0)),
		"knock": float(tr.get("knock", 0.8)), "launch": float(tr.get("launch", 0.7)), "break": float(tr.get("break", 2.0)), "look": "tri_burst"},
		"origin": c, "dir": Vector2.RIGHT, "src": "skill", "key": key, "kind": "tri_burst", "last": true, "once": skip, "quiet": true})
	w.events.push(&"form_tri", {"pts": pts, "delay": float(tr.get("delay", 0.2)), "skey": key})


func _ground(at: Vector2, fallback: Vector2) -> Vector2:
	if w.nav == null or w.nav.walkable(at):
		return at
	var na := w.nav.nearest_walkable(at, 3.0)
	return na if na != Vector2.INF else fallback
