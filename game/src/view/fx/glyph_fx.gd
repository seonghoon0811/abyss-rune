class_name GlyphFx
extends Node3D
## 점등사 기술의 바뀐 모습 열두 갈래(패치 0027, 규칙 = GlyphForms). 갈래마다 손에 잡히는 물건 하나가 주인공이다:
## 눌린 발자국 · 번개 창 · 등불 떼 · 사람만 한 등 · 넘어지는 얼음벽 · 몸에 두른 눈보라 · 미끄러지는 그늘 · 검은 구슬 · 꺾이는 빛 · 빛칼 · 떼어 낸 글자 판.
## 번개·눈보라·불은 속이 찬 것(rune.volume)으로, 얼음은 깎인 덩이로. 얇은 원과 곧은 네온 막대는 쓰지 않는다.

const FORMS := ["thunder_steps", "thunder_spear", "lantern_tide", "great_lantern", "great_lantern_pop", "ice_wall", "snow_cloak", "snow_cloak_break",
	"moving_shade", "swallowed_light", "bent_ray", "light_blade", "glyph_swap", "glyph_hurl"]
const ZONES := ["thunder_steps", "thunder_rod", "lantern_tide", "great_lantern", "ice_wall", "snow_cloak", "moving_shade", "light_blade", "glyph_blade", "spit_glyphs"]
const STYLES := ["thunder_spear", "dark_orb", "ice_shard"]
const DEEP := 3.0          ## 연기에 더하면 보랏빛 불(fx_volume)
const FROST := 6.0         ## 연기에 더하면 눈보라(fx_volume)
const ICE_L := StaffFx.ICE_L
const SUN := StaffFx.SUN
const SUN_L := StaffFx.SUN_L
const SHADE := StaffFx.SHADE
const DARK_L := Color(0.62, 0.45, 1.0)
const FALL := 0.34         ## 얼음벽이 넘어지는 초

var world: World
var player_view: ActorView
var rune: RuneFx
var form: FormFx
var staff: StaffFx
var path: PathFx
var sh: ShieldFx
var quality := 1
var _rng := RandomNumberGenerator.new()
var _now := 0.0
var _zones: Dictionary = {}
var _shots: Dictionary = {}
var _stones: Array[Dictionary] = []   ## 떼어 낸 글자 판 {n, m, a, b, t, fly, kind}
var _drops: Array[Dictionary] = []    ## 내리꽂힐 자리와 글자 종류
var _surge: Array[Dictionary] = []    ## 되밀려오는 등불 {n, p, t}
var _step_n := 0


func setup(w: World, pv: ActorView, shield: ShieldFx, sf: StaffFx) -> void:
	world = w
	player_view = pv
	sh = shield
	staff = sf
	rune = shield.rune
	path = shield.path
	form = sf.form
	_rng.seed = 327


func _r(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


func _flat() -> Vector3:
	var a := _rng.randf() * TAU
	return Vector3(cos(a), 0, sin(a))


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


static func owns(z: Dictionary) -> bool:
	return str(z.get("form", "")) in ZONES


static func takes(style: String) -> bool:
	return style in STYLES


## 지팡이 끝.
func _tip() -> Vector3:
	var w := player_view.model.weapon if player_view.model != null else null
	return w.global_transform * Vector3(0, 0.55, 0) if w != null and w.is_inside_tree() else player_view.position + Vector3(0, 1.6, 0)


func _dust(at: Vector3, n: int, d := Vector3.ZERO, k := 1.0) -> void:
	rune.sfx._impact.dust(at, n, 0.5 * k, 3.0 * k, 1.5, 0.45, d, 0.3)


func _snow(at: Vector3, v: Vector3, size := 1.0) -> void:
	rune.fling(at, v, _r(0.025, 0.06) * size, _r(0.25, 0.6), Color(0.66, 0.84, 1.0, 1.1), 7.0, 1.4, 0.05)


# ------------------------------------------------------------------ 사건

func on_event(e: Dictionary) -> bool:
	match e["kind"]:
		&"skill_strike":
			var f := FormFx.form_of(world, e["key"])
			if not f in FORMS:
				return false
			_cast(f, e)
			return true
		&"form_step":
			_step(e)
			return true
		&"form_tether":
			if bool(e["on"]):
				_tether(int(e["id"]))
			return true
		&"form_chain":
			_chain_run(e)
			return true
		&"form_ray":
			_ray(e)
			return true
		&"form_hurl":
			_hurl(e)
			return true
		&"form_swallow":
			_swallow(e)
			return true
		&"form_tri":
			_tri(e)
			return true
		&"zone_tick":
			if not _zones.has(int(e["id"])):
				return false
			if str(_zones[int(e["id"])]["form"]) == "thunder_rod":
				var at := _v3(e["pos"])
				rune.sky_bolt(at, float(e["r"]) * 0.75, 0.9)
				rune.ground_forks(at, float(e["r"]), 5)
				_zones[int(e["id"])]["kick"] = 1.0
			return true
		&"proj_hit", &"proj_fire", &"proj_end":
			return takes(str(e.get("style", "")))
		&"proj_burst":
			if str(e.get("style", "")) != "dark_orb":
				return false
			staff._dark_pillar(_v3(e["pos"]), float(e["r"]) * 0.85)
			rune.volume(RuneFx.Vol.SPREAD, _v3(e["pos"]), _flat(), Vector3(1.0, 0.45, 1.0) * float(e["r"]), 0.7, 0.8, DEEP + 0.5)
			return true
		&"delayed_strike":
			return _late(e)
	return false


func _cast(f: String, e: Dictionary) -> void:
	var at := _v3(e["pos"])
	var d := _v3(e["dir"]).normalized()
	match f:
		"thunder_steps":
			rune.bolt_node(at + Vector3(0, 0.3, 0), 0.8)
			rune.ground_forks(at, 1.8, 5)
		"thunder_spear":
			rune.bolt_node(_tip(), 1.0)
			rune.light(at + d + Vector3(0, 1.4, 0), RuneFx.BOLT_L, 7.0, 7.0, 0.25, 0.4)
			rune._shake(0.25)
		"snow_cloak":
			for i in 26 if quality > 0 else 10:
				var o := _flat()
				_snow(at + o * _r(0.3, 1.0) + Vector3(0, _r(0.1, 1.6), 0), o.cross(Vector3.UP) * _r(4.0, 9.0) + o * _r(2.0, 7.0), 1.4)
			rune.light(at + Vector3(0, 1.4, 0), ICE_L, 6.0, 8.0, 0.4)
		"lantern_tide":
			_dust(at, 6, d)
		"moving_shade", "swallowed_light":
			rune._gloom_t = maxf(rune._gloom_t, 0.4)


func _late(e: Dictionary) -> bool:
	var c := _v3(e["center"])
	var r := float(e["radius"])
	var a := _v3(e["a"])
	var b := _v3(e["b"])
	var d := (b - a).normalized() if a.distance_to(b) > 0.1 else _v3(e["dir"]).normalized()
	match str(e.get("look", "")):
		"step_bolt":
			rune.sky_bolt(c, r * 0.8, 0.75)
			for i in 3:
				rune.boom.chunk(c + _flat() * 0.2, _flat() * _r(1.0, 4.0) + Vector3(0, _r(3.0, 7.0), 0), _r(0.07, 0.2), 1.5, RuneFx.VOLT, 0.5)
			return true
		"step_chain":   # 걸어온 길을 따라 번개가 땅을 타고 달린다
			rune.volume(RuneFx.Vol.RIFT, a.lerp(b, 0.5), d, Vector3(a.distance_to(b) * 0.5 + 0.7, 2.2, 1.4), 0.5, -1.0, 0.5)
			rune.bolt(a + Vector3(0, 0.35, 0), b + Vector3(0, 0.35, 0), 0.5, 0.34, 4, 2, 1.1, 0.0, 1.2, 0.02)
			_dust(b, 2)
			for i in 3:
				rune.boom.chunk(a.lerp(b, _rng.randf()), _flat() * _r(1.0, 5.0) + Vector3(0, _r(4.0, 9.0), 0), _r(0.08, 0.26), 1.7, RuneFx.VOLT, 0.6)
			rune.light(b + Vector3(0, 1.2, 0), RuneFx.BOLT_L, 8.0, 7.0, 0.25, 0.4)
			rune._shake(0.16)
			return true
		"tide_back":
			rune.volume(RuneFx.Vol.JET, a, d, Vector3(2.6, 1.7, 2.4), 0.5, 0.75, 0.5)
			for i in 5 if quality > 0 else 2:
				_lantern_run(a + d.cross(Vector3.UP) * _r(-2.2, 2.2) + Vector3(0, _r(0.3, 1.5), 0), b - a, _r(0.3, 0.45))
			rune.burn_bodies(a.lerp(b, 0.5), 2.6, 0.8, SUN)
			rune._shake(0.12)
			return true
		"great_lantern_pop":
			_great_pop(c, r)
			return true
		"ice_topple":
			_topple(a, b, _v3(e["dir"]).normalized(), r)
			return true
		"snow_cloak_break":
			_cloak_break(c, r)
			return true
		"dark_pillar":
			if FormFx.form_of(world, e["key"]) != "moving_shade":
				return false
			staff._dark_pillar(c, r * 0.8)
			return true
		"ray":
			return true
		"ray_corner":
			rune.blast(c, r * 0.6, 0.9)
			for i in 10 if quality > 0 else 4:
				rune.fling(c + Vector3(0, 0.8, 0), _flat() * _r(3.0, 10.0) + Vector3(0, _r(0.0, 5.0), 0), _r(0.04, 0.08), _r(0.2, 0.4), Color(1.0, 0.62, 0.24, 1.7), 9.0, 1.2, 0.06)
			return true
		"tri_burst":
			rune.blast(c, r * 0.55, 1.3)
			rune.burn_bodies(c, r, 1.2, SUN)
			rune.light(c + Vector3(0, 2.2, 0), SUN_L, 13.0, r * 2.0 + 5.0, 0.6)
			for i in 12 if quality > 0 else 5:
				var o := _flat()
				rune.boom.chunk(c + o * r * _r(0.1, 0.5), o * _r(1.0, 5.0) + Vector3(0, _r(6.0, 12.0), 0), _r(0.12, 0.4), _r(1.6, 2.4), SUN, 0.9)
			rune._shake(0.6)
			return true
		"glyph_drop":
			_drop_hit(c, r)
			return true
	return false


# ------------------------------------------------------------------ 뇌전 각인

## 걸은 자리: 발이 눌러 판 자국 하나(왼발·오른발 번갈아). 홈 바닥에서만 번개가 비치고, 떨어질 때까지 점점 튄다.
func _step(e: Dictionary) -> void:
	var at := _v3(e["pos"])
	if str(e["form"]) != "thunder_steps":
		if str(e["form"]) == "moving_shade":
			rune.boom.vein(at, float(e["r"]) * 0.8, SHADE, 0.4, 1.4, 0.6, 1.4, 0.05)
		return
	_step_n += 1
	var d := Vector3(cos(player_view.rotation.y), 0, -sin(player_view.rotation.y))
	var side := d.cross(Vector3.UP) * (0.2 if _step_n % 2 == 0 else -0.2)
	var p := at + side
	path.rift(PackedVector3Array([p - d * 0.08, p + d * 0.16, p + d * 0.46]), 0.17, 0.04, 2.6, RuneFx.VOLT)   # 앞꿈치
	path.rift(PackedVector3Array([p - d * 0.38, p - d * 0.28, p - d * 0.14]), 0.13, 0.04, 2.6, RuneFx.VOLT)   # 뒤꿈치
	_dust(p, 1)
	for i in 3:   # 벼락이 떨어지기 전에 자국에서 튀는 불똥
		rune._wait(float(e["delay"]) * (0.3 + 0.25 * i), rune.ground_forks.bind(at, 0.7 + 0.25 * i, 3))


## 손에 쥔 번개 창·땅에 꽂힌 번개 창: 검은 쇠 창날에 번개가 감긴다.
func _spear_tf(at: Vector3, d: Vector3, s: float) -> Transform3D:
	var y := d.normalized()
	var x := y.cross(Vector3.UP).normalized() if absf(y.y) < 0.98 else Vector3.RIGHT
	return Transform3D(Basis(y * s * 1.75, x * s, y.cross(x) * s), at)   # 창의 긴 쪽 = x


func _wrap_spear(at: Vector3, d: Vector3, len: float, k := 1.0) -> void:
	var a := at + d * len * _r(-0.5, 0.0)
	var b := at + d * len * _r(0.2, 0.6)
	rune.bolt(a + _flat() * 0.16, b + _flat() * 0.16, 0.26 * k, 0.12, 2, 1, 0.9, 0.0, 1.5, 0.0)


func _tether(id: int) -> void:
	if not _zones.has(id):
		return
	var top: Vector3 = (_zones[id]["pos"] as Vector3) + Vector3(0, 1.7, 0)
	var a := _tip()
	var mid := a.lerp(top, 0.5) + Vector3(0, -0.7, 0) + _flat() * 0.4   # 고삐는 제 무게로 처진다
	for q: Array in [[a, mid], [mid, top]]:
		rune.bolt(q[0], q[1], 0.42, 0.3, 3, 2, 1.0, 0.0, 0.9, 0.0)
	rune.ground_forks(Vector3(mid.x, 0, mid.z), 1.2, 2)
	rune.light(mid + Vector3(0, 0.8, 0), RuneFx.BOLT_L, 5.0, a.distance_to(top) * 0.5 + 3.0, 0.28, 0.5)


## 끝에 자국들이 이어짐 / 물결이 되돌아옴.
func _chain_run(e: Dictionary) -> void:
	var pts: Array = e["pts"]
	if pts.is_empty():
		return
	if str(e["form"]) == "thunder_steps":
		for p: Vector2 in pts:
			rune.bolt_node(_v3(p, 0.2), 0.5)
	else:
		_dust(_v3(pts[0]), 5)
		rune.light(_v3(pts[0], 1.4), SUN_L, 6.0, 8.0, 0.5)


# ------------------------------------------------------------------ 만등 유성

func _lamp(s: float) -> MeshInstance3D:
	var mi := form._mesh(self, staff._glass, staff._lamp_mat(), 0.0)
	mi.scale = Vector3.ONE * s
	return mi


## 물결에 실려 달리다 꺼지는 등불 하나.
func _lantern_run(at: Vector3, go: Vector3, life: float) -> void:
	var n := _lamp(_r(1.3, 1.9))
	n.position = at
	_surge.append({"n": n, "p": at, "v": go / 0.12, "t": 0.0, "life": life})


func _tick_surge(dt: float) -> void:
	for i in range(_surge.size() - 1, -1, -1):
		var s := _surge[i]
		s["t"] = float(s["t"]) + dt
		var n := s["n"] as MeshInstance3D
		if float(s["t"]) >= float(s["life"]):
			for k in 2:
				rune.fling(n.position, _flat() * _r(1.0, 4.0) + Vector3(0, _r(0.5, 3.0), 0), 0.05, 0.3, Color(1.0, 0.62, 0.24, 1.6), 6.0, 1.0, 0.05)
			n.queue_free()
			_surge.remove_at(i)
			continue
		s["v"] = (s["v"] as Vector3) * exp(-dt * 2.0)
		n.position += (s["v"] as Vector3) * dt
		n.position.y = maxf(0.3, (s["p"] as Vector3).y + 0.5 * sin(float(s["t"]) * 9.0 + i))
		n.rotation = Vector3(sin(_now * 6.0 + i) * 0.4, _now * 2.0 + i, 0.3)


## 큰 등이 터짐: 유리가 깨지며 속불이 쏟아지고, 쇠 갓이 돌며 날아간다.
func _great_pop(at: Vector3, r: float) -> void:
	rune.blast(at, r * 0.66, 1.4)
	rune._wait(0.05, rune.volume.bind(RuneFx.Vol.SPREAD, at, Vector3.RIGHT, Vector3(r, 1.7, r), 0.6, 0.9, 0.6))
	for i in 14 if quality > 0 else 6:
		var o := _flat()
		rune.boom.chunk(at + Vector3(0, 1.4, 0) + o * 0.5, o * _r(3.0, 9.0) + Vector3(0, _r(2.0, 9.0), 0), _r(0.12, 0.4), _r(1.4, 2.2), SUN, 1.0)
	for i in 5:
		path.crack(at, PathFx._flat_at(TAU * i / 5.0 + _r(-0.3, 0.3)), r * 0.8, 0.16, 2.6)
	rune.burn_bodies(at, r, 1.2, SUN)
	rune.light(at + Vector3(0, 2.0, 0), SUN_L, 14.0, r * 2.0 + 5.0, 0.6)
	rune._shake(0.55)


# ------------------------------------------------------------------ 빙결 파동

## 벽이 땅을 때리며 산산이 깨진다. a–b = 덮인 띠의 가운데 줄, d = 넘어간 쪽.
func _topple(a: Vector3, b: Vector3, d: Vector3, half: float) -> void:
	var n := maxi(int(a.distance_to(b) / 1.1), 4)
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		for k in 3 if quality > 0 else 1:
			var q := p + d * _r(-half, half)
			rune.ice(q, _r(0.4, 1.1), d * _r(0.4, 1.1) + _flat() * 0.4, 0.0, _r(0.7, 1.7), k == 0)
			_snow(q + Vector3(0, 0.3, 0), d * _r(1.0, 8.0) + _flat() * 3.0 + Vector3(0, _r(1.0, 6.0), 0), 1.7)
		if i % 2 == 0:
			rune.volume(RuneFx.Vol.BURST, p + d * half * 0.5, d, Vector3(half * 0.85, 1.9, half * 0.85), 0.9, 0.35, FROST + 0.7)
			_dust(p + d * half, 1, d, 1.2)
	rune.light(a.lerp(b, 0.5) + Vector3(0, 1.8, 0), ICE_L, 9.0, a.distance_to(b) * 0.6 + 4.0, 0.5, 0.1)
	rune._shake(0.55)


## 눈보라가 한순간 얼어붙었다가 깨진다.
func _cloak_break(at: Vector3, r: float) -> void:
	var n := 14 if quality > 0 else 7
	for i in n:
		var o := PathFx._flat_at(TAU * i / n + _r(-0.12, 0.12))
		rune.ice(at + o * r * _r(0.5, 0.78), _r(1.4, 2.6), o * _r(0.5, 0.95), 0.012 * i, _r(0.35, 0.8))
		_snow(at + o * r * 0.6 + Vector3(0, 1.0, 0), o * _r(6.0, 15.0) + Vector3(0, _r(0.0, 4.0), 0), 1.6)
	rune.volume(RuneFx.Vol.SPREAD, at, Vector3.RIGHT, Vector3(r * 1.15, 1.9, r * 1.15), 0.7, 0.3, FROST + 0.8)
	rune.light(at + Vector3(0, 1.8, 0), ICE_L, 10.0, r * 2.0 + 4.0, 0.5)
	_dust(at, 6)
	rune._shake(0.5)


# ------------------------------------------------------------------ 암흑 각인 · 태양의 창

## 땅의 글자가 뜯겨 지팡이로 빨려 든다.
func _swallow(e: Dictionary) -> void:
	var from: Array = e["from"]
	for j in from.size():
		var at := _v3(from[j])
		_stone_fly(at, func() -> Vector3: return _tip(), 0.24 + 0.05 * j, "shadow", 1.0, false)
		_dust(at, 2)
		for i in 12 if quality > 0 else 5:
			var life := _r(0.18, 0.32)
			var p := at + _flat() * _r(0.2, 1.6) + Vector3(0, 0.15, 0)
			rune.fling(p, (_tip() - p) / life, _r(0.04, 0.08), life, Color(0.55, 0.38, 0.7, 1.0), 0.0, 0.0, 0.06)
	rune._gloom_t = maxf(rune._gloom_t, 0.45)
	rune.light(_tip(), DARK_L, 1.6 + 0.5 * from.size(), 6.0, 0.35)
	rune._shake(0.2)


func _ray(e: Dictionary) -> void:
	var pts: Array = e["pts"]
	for j in pts.size() - 1:
		var a := _v3(pts[j])
		var b := _v3(pts[j + 1])
		rune._wait(float(e["gap"]) * j, _ray_leg.bind(a, b, float(e["width"]) * 0.5, j == 0))


## 빛 한 마디: 불꽃이 찢겨 흐르는 줄기 + 땅이 그을리고, 꺾인 모서리에서 깨진 빛이 튄다.
func _ray_leg(a: Vector3, b: Vector3, w: float, first: bool) -> void:
	var from := a
	if first:
		var t := _tip()
		from = Vector3(t.x, maxf(t.y - 0.9, 0.0), t.z)
	staff._ray(from, b, w, 0.42)
	var d := (b - a).normalized()
	var len := a.distance_to(b)
	for i in int(len * (2.4 if quality > 0 else 0.8)):
		var p := a + d * len * _rng.randf() + Vector3(0, _r(0.5, 1.2), 0)
		rune.fling(p, d * _r(3.0, 14.0) + _flat() * 2.0 + Vector3(0, _r(0.0, 3.0), 0), _r(0.03, 0.08), _r(0.18, 0.4), Color(1.0, 0.62, 0.24, 1.7), 6.0, 1.2, 0.07)
	for f: float in [0.3, 0.75]:
		rune.mark("scorch", a.lerp(b, f), 1.1, 2.0, Color(1.0, 0.42, 0.1), 1.8)
	rune.boom.shell(b + Vector3(0, 0.4, 0), 0.9, SUN, 0.26, 0.09, 0.8, 0.9, 1.5, 0.4, 0.2)
	for i in 3:
		rune.boom.chunk(b, _flat() * _r(1.0, 4.0) + Vector3(0, _r(3.0, 6.0), 0), _r(0.06, 0.18), 1.4, SUN, 0.9)
	rune.burn_bodies(a.lerp(b, 0.5), len * 0.5, 0.7, SUN)
	rune._shake(0.12)


# ------------------------------------------------------------------ 문자 도약

## 땅에서 떼어 낸 글자 판: 돌에 새긴 글자가 흙을 흘리며 떠올랐다 날아가 꽂힌다.
func _stone_fly(a: Vector3, to: Callable, fly: float, kind: String, s := 1.0, slam := true, wait := 0.0) -> void:
	var c := {"frost": ICE_L, "ember": SUN, "shadow": SHADE}.get(kind, RuneFx.VOLT) as Color
	var g := staff._letter(_rng.randi() % 12, c)
	var n := Node3D.new()
	add_child(n)
	(g["n"] as Node3D).reparent(n, false)
	(g["n"] as Node3D).scale = Vector3(0.85, 1.0, 0.85)
	(g["n"] as Node3D).position.y = 0.16
	var base := form._mesh(n, form._spike, staff._stone, 0.0)   # 글자를 물고 뜯겨 나온 땅덩이
	base.basis = Basis(Vector3.RIGHT, PI) * Basis.from_scale(Vector3(5.4, 1.0, 5.4))
	base.position.y = 0.06
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	n.position = a
	n.scale = Vector3.ONE * s
	_stones.append({"n": n, "m": g["m"], "a": a, "to": to, "t": -wait, "fly": fly, "s": s, "slam": slam, "yaw": _rng.randf() * TAU})


func _hurl(e: Dictionary) -> void:
	var from: Array = e["from"]
	var to: Array = e["to"]
	for j in from.size():
		var a := _v3(from[j])
		var b := _v3(to[j])
		var kind := str((e["glyphs"] as Array)[j])
		_stone_fly(a, func() -> Vector3: return b, float(e["fly"]) + float(e["gap"]) * j, kind, 1.15)
		_drops.append({"at": b, "kind": kind})
		_dust(a, 4)
		for i in 5:
			rune.boom.chunk(a + _flat() * 0.6, _flat() * _r(0.5, 2.0) + Vector3(0, _r(2.0, 5.0), 0), _r(0.07, 0.2), 1.3, SUN, 0.2)
	rune._shake(0.25)


func _tick_stones(dt: float) -> void:
	for i in range(_stones.size() - 1, -1, -1):
		var s := _stones[i]
		s["t"] = float(s["t"]) + dt
		var u := clampf(float(s["t"]) / float(s["fly"]), 0.0, 1.0)
		var n := s["n"] as Node3D
		(s["m"] as ShaderMaterial).set_shader_parameter(&"clock", _now)
		if u >= 1.0:
			n.queue_free()
			_stones.remove_at(i)
			continue
		var a: Vector3 = s["a"]
		var b: Vector3 = (s["to"] as Callable).call()
		var b0 := Basis(Vector3.UP, float(s["yaw"]))
		if bool(s["slam"]):   # 떠올라 겨눈 자리 위까지 간 뒤 곧게 내리꽂힌다
			var go := smoothstep(0.12, 0.8, u)
			var y := 4.2 * (1.0 - pow(1.0 - clampf(u / 0.55, 0.0, 1.0), 2.0)) * (1.0 - pow(clampf((u - 0.78) / 0.22, 0.0, 1.0), 2.0))
			n.position = Vector3(lerpf(a.x, b.x, go), y, lerpf(a.z, b.z, go))
			n.basis = (Basis(Vector3.RIGHT, 0.7 * sin(u * PI)) * b0).scaled(Vector3.ONE * float(s["s"]))
			(s["m"] as ShaderMaterial).set_shader_parameter(&"heat", 1.0 + 1.6 * u)
		else:                 # 빨려 드는 글자: 비틀려 오르며 작아진다
			var v := u * u
			n.position = a.lerp(b, v) + Vector3(0, sin(u * PI) * 0.9, 0)
			n.basis = (Basis(Vector3.UP, u * 5.0) * Basis(Vector3.RIGHT, u * 1.6) * b0).scaled(Vector3.ONE * float(s["s"]) * lerpf(1.0, 0.12, v))
		if quality > 0 and _rng.randf() < dt * 40.0:
			rune.fling(n.position, _flat() * _r(0.2, 1.2) + Vector3(0, -1.0, 0), _r(0.04, 0.08), _r(0.25, 0.5), Color(0.5, 0.36, 0.22, 0.7), 10.0, 0.6, 0.02)


func _drop_hit(at: Vector3, r: float) -> void:
	var kind := "bolt"
	for i in _drops.size():
		if (_drops[i]["at"] as Vector3).distance_to(at) < 1.0:
			kind = str(_drops[i]["kind"])
			_drops.remove_at(i)
			break
	match kind:
		"frost":
			form._ice_burst(at, r * 0.8, Vector3.ZERO, 3)
		"ember":
			rune.blast(at, r * 0.66, 1.2)
		"shadow":
			staff._dark_pillar(at, r * 0.7)
		_:
			rune.sky_bolt(at, r * 0.75, 1.0)
	for i in 5:
		path.crack(at, PathFx._flat_at(TAU * i / 5.0 + _r(-0.4, 0.4)), r * 0.85, 0.15, 2.0)
	for i in 7 if quality > 0 else 3:   # 꽂히며 부서진 판 조각
		var o := _flat()
		rune.boom.chunk(at + o * 0.4, o * _r(2.0, 6.0) + Vector3(0, _r(3.0, 8.0), 0), _r(0.12, 0.34), 1.8, SUN, 0.3)
	_dust(at, 5)
	rune._shake(0.35)


## 디딘 세 자리 사이가 갈라져 이어지고, 그 안이 솟는다(터짐 = tri_burst).
func _tri(e: Dictionary) -> void:
	var pts: Array = e["pts"]
	for k in 3:
		var a := _v3(pts[k])
		var b := _v3(pts[(k + 1) % 3])
		var len := a.distance_to(b)
		if len < 0.6:
			continue
		path.rift(path._line(a, b, 0.2), 0.5, float(e["delay"]), 3.0)
		rune._wait(float(e["delay"]) * 0.8, rune.volume.bind(RuneFx.Vol.RIFT, a.lerp(b, 0.5), (b - a).normalized(), Vector3(len * 0.5 + 0.6, 2.4, 1.3), 0.8, 0.95, 0.7))
		path.stone(a, 1.5, _flat() * 0.2, 1.6, float(e["delay"]) * 0.5)


# ------------------------------------------------------------------ 살아 있는 것

func _zone_on(z: Dictionary) -> Dictionary:
	var at := _v3(z["pos"])
	var r := float(z["r"])
	var f := str(z["form"])
	var rec := {"form": f, "t": 0.0, "acc": 0.0, "acc2": 0.0, "pos": at, "last": at, "kick": 0.0, "light": -1, "vols": [], "lamps": [], "mats": []}
	match f:
		"thunder_steps":
			rec["light"] = rune.light(at + Vector3(0, 0.6, 0), RuneFx.BOLT_L, 2.4, 4.5, 99.0, 0.5)
		"thunder_rod":
			var d := _v3(z["dir"]).normalized()
			var lean := (d * 0.42 - Vector3.UP).normalized()
			rec["lean"] = lean
			rec["prop"] = sh.kit.add("blade", -1.0, func(t: float) -> Transform3D:
				var push := 0.25 * exp(-t * 22.0) * sin(t * 60.0)
				return _spear_tf(at - lean * (2.35 + push), lean, 1.55), 1.1, 0.02)
			rec["light"] = rune.light(at + Vector3(0, 1.5, 0), RuneFx.BOLT_L, 5.0, 7.0, 99.0, 0.45)
			rune.sky_bolt(at, r * 0.6, 0.8)
			for i in 4:
				path.crack(at, PathFx._flat_at(TAU * i / 4.0 + _r(-0.4, 0.4)), r * 0.7, 0.12, float(z["time"]), RuneFx.VOLT)
			for i in 4:
				rune.boom.chunk(at, _flat() * _r(1.0, 4.0) + Vector3(0, _r(3.0, 6.0), 0), _r(0.08, 0.2), 1.5, RuneFx.VOLT, 0.3)
		"lantern_tide":
			for i in 26 if quality > 0 else 12:
				var row := i / 7
				(rec["lamps"] as Array).append({"n": _lamp(0.01), "s": _r(1.3, 2.0), "o": Vector3(-0.2 - 0.62 * row + _r(-0.25, 0.25), 0, (i % 7 - 3) * (0.62 + 0.06 * row) + _r(-0.2, 0.2)), "ph": _r(0, TAU), "p": at})
			rec["vols"] = [rune.volume(RuneFx.Vol.WALL, at, Vector3.RIGHT, Vector3(1.6, 1.0, 2.6), 99.0, 0.65, 0.4, 0.0, 0.0, true)]
			rec["light"] = rune.light(at + Vector3(0, 1.3, 0), SUN_L, 8.0, 9.0, 99.0, 0.15)
		"great_lantern":
			var n := _lamp(0.01)
			rec["big"] = n
			rec["light"] = rune.light(at + Vector3(0, 0.5, 0), SUN_L, 8.0, 12.0, 99.0, 0.14)   # 갓 밑에서: 갓 위가 하얗게 타지 않게
			rec["vols"] = [rune.volume(RuneFx.Vol.GROUND, at, Vector3.RIGHT, Vector3(r, 1.0, r), 99.0, 0.6, 0.5, 0.0, 0.0, true)]
			for i in 5:
				(rec["lamps"] as Array).append({"n": _lamp(0.01), "s": 1.2, "ph": TAU * i / 5.0})
		"ice_wall":
			_wall_on(rec, z)
		"snow_cloak":
			rec["vols"] = [rune.volume(RuneFx.Vol.RING, at, Vector3.RIGHT, Vector3(r * 1.15, 2.6, r * 1.15), 99.0, 0.35, FROST + 1.0, 5.2, r * 0.72, true),
				rune.volume(RuneFx.Vol.TORNADO, at, Vector3.RIGHT, Vector3(r * 0.9, 3.0, r * 0.9), 99.0, 0.25, FROST + 0.55, 0.0, 0.0, true)]
			for i in 11 if quality > 0 else 5:
				var m := form._mesh(self, form._spike, form._ice_mat, 0.0)
				(rec["lamps"] as Array).append({"n": m, "s": _r(0.55, 1.0), "ph": TAU * i / 11.0 + _r(-0.2, 0.2), "h": _r(0.5, 2.1), "far": r * _r(0.55, 0.85), "w": _r(4.4, 6.0)})
			rec["light"] = rune.light(at + Vector3(0, 1.8, 0), ICE_L, 5.0, r + 4.0, 99.0, 0.12)
		"moving_shade":
			var nd := Node3D.new()
			add_child(nd)
			nd.position = at + Vector3(0, 0.05, 0)
			var m := form._mat(StaffFx.DUSK)
			m.set_shader_parameter(&"size", r * 1.35)
			form._mesh(nd, staff._disc, m, 54.0).scale = Vector3(r * 1.35, 1.0, r * 1.35)
			rec["node"] = nd
			rec["mats"] = [m]
			rec["vols"] = [rune.volume(RuneFx.Vol.GROUND, at, Vector3.RIGHT, Vector3(r * 1.05, 1.5, r * 1.05), 99.0, 0.42, DEEP + 1.6, 0.0, 0.0, true)]
			rec["light"] = rune.light(at + Vector3(0, 1.0, 0), DARK_L, 1.0, r + 3.0, 99.0, 0.2)
		"light_blade", "glyph_blade":
			rec["ray"] = staff._make_ray()
			rec["ang"] = (z["dir"] as Vector2).angle()
			rec["light"] = rune.light(at + Vector3(0, 1.5, 0), SUN_L, 9.0 if f == "light_blade" else 5.0, 10.0, 99.0, 0.1)
	return rec


## 얼음벽: 굵은 얼음 기둥이 두 줄로 어긋나 서서 한 덩어리 벽이 된다. 통째로 한 축에 매달려 넘어간다.
func _wall_on(rec: Dictionary, z: Dictionary) -> void:
	var along := _v3(z["dir"]).normalized()
	var len := float((z["pos"] as Vector2).distance_to(world.combat.zone_end(z)))
	var tp: Dictionary = (z["mf"] as Dictionary).get("topple", {})
	var fwd := _v3((z["dir"] as Vector2).rotated(-PI * 0.5) * float(tp.get("side", 1.0))).normalized()
	var piv := Node3D.new()
	add_child(piv)
	piv.position = _v3(z["pos"]) + along * len * 0.5
	rec["node"] = piv
	rec["fwd"] = fwd
	rec["parts"] = []
	var n := maxi(int(len / 0.62), 6)
	for row in 2:
		for i in n:
			var f := (i + 0.5 + 0.5 * row) / n - 0.5
			var h := lerpf(4.0, 2.5, absf(f) * 2.0) * (_r(0.95, 1.25) if i % 3 == 0 else _r(0.45, 0.9)) * (1.0 if row == 0 else 0.72)
			var m := form._mesh(piv, form._spike, form._ice_mat, 0.0)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			m.position = along * f * len + fwd * (0.28 * row - 0.1 + _r(-0.08, 0.08))
			var up := (Vector3.UP + along * _r(-0.24, 0.24) + fwd * _r(-0.05, 0.2)).normalized()
			(rec["parts"] as Array).append({"n": m, "h": h, "w": _r(2.2, 4.4), "up": up, "yaw": _rng.randf() * TAU, "late": absf(f) * 0.16 + 0.05 * row})
	for i in n / 2:
		var p := piv.position + along * _r(-0.5, 0.5) * len
		_dust(p, 1, fwd)
		for k in 3:
			_snow(p, _flat() * _r(1.0, 4.0) + Vector3(0, _r(3.0, 8.0), 0), 1.5)
		rune.boom.chunk(p, _flat() * _r(1.0, 3.0) + Vector3(0, _r(3.0, 7.0), 0), _r(0.1, 0.28), 1.6, ICE_L, 0.15)
	rec["light"] = rune.light(piv.position + fwd * 1.5 + Vector3(0, 2.2, 0), ICE_L, 5.0, len * 0.6 + 4.0, 99.0, 0.05)
	rune._shake(0.35)


func _tick_zone(rec: Dictionary, z: Dictionary, dt: float) -> void:
	rec["t"] = float(rec["t"]) + dt
	var t := float(rec["t"])
	var at := _v3(z["pos"])
	var f := str(rec["form"])
	if f == "lantern_tide" or f == "snow_cloak" or f == "light_blade" or f == "thunder_steps":
		at = Vector3(player_view.position.x, 0, player_view.position.z)
	var r := float(z["r"])
	var go: Vector3 = (at - (rec["last"] as Vector3)) / maxf(dt, 0.001)
	rec["last"] = at
	rec["pos"] = at
	var li := int(rec["light"])
	var fresh := smoothstep(0.0, 0.22, t)
	rec["acc"] = float(rec["acc"]) + dt
	match f:
		"thunder_steps":
			if li >= 0:
				rune._lights[li].position = at + Vector3(0, 0.6, 0)
			if float(rec["acc"]) > 0.14:   # 발목에 번개가 튄다
				rec["acc"] = 0.0
				rune.ground_forks(at, 0.9, 2)
		"thunder_rod":
			var lean: Vector3 = rec["lean"]
			if float(rec["acc"]) > 0.07:
				rec["acc"] = 0.0
				_wrap_spear(at - lean * 1.5, lean, 2.6, 1.0 + float(rec["kick"]))
				if _rng.randf() < 0.3:
					rune.ground_forks(at, r * 0.5, 2)
			rec["kick"] = maxf(float(rec["kick"]) - dt * 3.0, 0.0)
		"lantern_tide":
			var d := go.normalized() if go.length() > 1.0 else (rec.get("d", Vector3.RIGHT) as Vector3)
			d = ((rec.get("d", d) as Vector3).lerp(d, 1.0 - exp(-dt * 9.0))).normalized()
			rec["d"] = d
			var side := d.cross(Vector3.UP)
			for l: Dictionary in rec["lamps"]:
				var o: Vector3 = l["o"]
				var goal := at + d * o.x + side * o.z
				l["p"] = (l["p"] as Vector3).lerp(goal, 1.0 - exp(-dt * (13.0 + o.x * 2.2)))
				var n := l["n"] as MeshInstance3D
				var wave := sin(_now * 7.0 + o.x * 2.1 + float(l["ph"]) * 0.25)
				n.position = (l["p"] as Vector3) + Vector3(0, 0.42 + 0.3 * wave - o.x * 0.12, 0)
				n.scale = Vector3.ONE * maxf(float(l["s"]) * fresh, 0.01)
				n.rotation = Vector3(0.35 * wave, _now + float(l["ph"]), 0.35 * cos(_now * 7.0 + float(l["ph"])))
			for v: int in rec["vols"]:
				rune.vol_move(v, at - d * 0.9, d)
			if li >= 0:
				rune._lights[li].position = at + Vector3(0, 1.4, 0)
			while float(rec["acc"]) > 0.02:
				rec["acc"] = float(rec["acc"]) - 0.02
				rune.fling(at - d * _r(0.4, 2.2) + side * _r(-2.0, 2.0) + Vector3(0, _r(0.1, 0.8), 0), -d * _r(1.0, 4.0) + Vector3(0, _r(1.0, 4.0), 0), _r(0.03, 0.07), _r(0.25, 0.55), Color(1.0, 0.6, 0.22, 1.7), 4.0, 1.0, 0.06)
			if fposmod(t, 0.16) < dt:
				rune.mark("scorch", at - d * 0.6, 1.5, 1.8, Color(1.0, 0.42, 0.1), 1.5)
		"great_lantern":
			var n := rec["big"] as MeshInstance3D
			n.position = at + Vector3(0, 1.55 + 0.16 * sin(t * 2.6), 0)
			n.scale = Vector3.ONE * maxf(6.4 * fresh * (1.0 + 0.04 * sin(t * 9.0)), 0.01)
			n.rotation = Vector3(0.09 * sin(t * 2.1), t * 0.5, 0.09 * cos(t * 1.7))
			for l: Dictionary in rec["lamps"]:   # 어미 등을 따르는 작은 등
				var a := float(l["ph"]) + t * 1.9
				var m := l["n"] as MeshInstance3D
				m.position = at + Vector3(cos(a) * 1.9, 1.5 + 0.5 * sin(t * 3.0 + a * 2.0), sin(a) * 1.9)
				m.scale = Vector3.ONE * maxf(float(l["s"]) * fresh, 0.01)
			for v: int in rec["vols"]:
				rune.vol_move(v, at)
			if li >= 0:
				rune._lights[li].position = at + Vector3(0, 2.4, 0)
			while float(rec["acc"]) > 0.03:
				rec["acc"] = float(rec["acc"]) - 0.03
				rune.fling(at + _flat() * _r(0.2, 0.8) + Vector3(0, 0.7, 0), _flat() * _r(0.2, 1.4) - go * 0.3 + Vector3(0, _r(-1.5, 1.0), 0), _r(0.04, 0.08), _r(0.35, 0.7), Color(1.0, 0.58, 0.2, 1.8), 5.0, 0.8, 0.05)
			if go.length() > 0.4 and fposmod(t, 0.3) < dt:
				rune.mark("scorch", at, r * 0.75, 2.6, Color(1.0, 0.4, 0.1), 1.8)
		"ice_wall":
			for q: Dictionary in rec["parts"]:
				var u := clampf((t - float(q["late"])) / 0.13, 0.0, 1.0)
				var g := maxf(smoothstep(0.0, 1.0, u) * (1.0 + 0.1 * sin(minf(u, 1.0) * PI)), 0.01)
				var b := Basis(Quaternion(Vector3.UP, q["up"])) * Basis(Vector3.UP, float(q["yaw"]))
				(q["n"] as Node3D).basis = b * Basis.from_scale(Vector3(float(q["w"]), float(q["h"]) * g, float(q["w"])))
			var fall := pow(clampf(1.0 - float(z["left"]) / FALL, 0.0, 1.0), 2.4)
			var ax := Vector3.UP.cross(rec["fwd"] as Vector3).normalized()
			(rec["node"] as Node3D).basis = Basis(ax, fall * PI * 0.47 + (0.012 * sin(t * 40.0) if fall <= 0.0 and float(z["left"]) < 0.6 else 0.0))
			if float(rec["acc"]) > 0.05:   # 벽에서 흘러내리는 냉기
				rec["acc"] = 0.0
				var e2 := _v3(world.combat.zone_end(z))
				_snow(at.lerp(e2, _rng.randf()) + Vector3(0, _r(0.2, 2.6), 0), (rec["fwd"] as Vector3) * _r(0.5, 2.5) + Vector3(0, _r(-1.5, 0.5), 0), 1.2)
		"snow_cloak":
			for v: int in rec["vols"]:
				rune.vol_move(v, at)
			for l: Dictionary in rec["lamps"]:
				var a := float(l["ph"]) + t * float(l["w"])
				var o := Vector3(cos(a), 0, sin(a))
				var y := (o.cross(Vector3.UP) * -1.0 + Vector3.UP * 0.25).normalized()
				var x := y.cross(o).normalized()
				var s := float(l["s"]) * fresh + 0.001
				(l["n"] as Node3D).transform = Transform3D(Basis(x * s * 0.9, y * s, x.cross(y) * s * 0.9), at + o * float(l["far"]) + Vector3(0, float(l["h"]) + 0.2 * sin(t * 4.0 + a), 0))
			if li >= 0:
				rune._lights[li].position = at + Vector3(0, 1.9, 0)
			while float(rec["acc"]) > (0.008 if quality > 0 else 0.03):
				rec["acc"] = float(rec["acc"]) - (0.008 if quality > 0 else 0.03)
				var o3 := _flat()
				_snow(at + o3 * r * _r(0.35, 1.0) + Vector3(0, _r(0.1, 2.4), 0), o3.cross(Vector3.UP) * -_r(7.0, 13.0) + Vector3(0, _r(-0.5, 1.5), 0), 0.9)
			if fposmod(t, 0.24) < dt:
				rune.ice(at + _flat() * r * _r(0.5, 0.95), _r(0.2, 0.45), _flat() * 0.5, 0.0, 1.0, false)
		"moving_shade":
			(rec["node"] as Node3D).position = at + Vector3(0, 0.05, 0)
			for m: ShaderMaterial in rec["mats"]:
				m.set_shader_parameter(&"clock", _now)
				m.set_shader_parameter(&"grow", smoothstep(0.0, 0.35, t))
				m.set_shader_parameter(&"pull", 0.9)
			for v: int in rec["vols"]:
				rune.vol_move(v, at)
			rune._gloom_t = maxf(rune._gloom_t, 0.2)
			if li >= 0:
				rune._lights[li].position = at + Vector3(0, 1.0, 0)
			while float(rec["acc"]) > (0.016 if quality > 0 else 0.05):   # 둘레의 빛이 뜯겨 빨려 든다
				rec["acc"] = float(rec["acc"]) - (0.016 if quality > 0 else 0.05)
				var o4 := _flat()
				var life := _r(0.3, 0.48)
				var p := at + o4 * r * _r(1.0, 1.6) + Vector3(0, _r(0.3, 2.2), 0)
				rune.fling(p, (at + go * life - p) / life, _r(0.03, 0.06), life, Color(1.0, 0.72, 0.42, 1.1) if _rng.randf() < 0.5 else Color(0.5, 0.33, 0.66, 1.0), 0.0, 0.0, 0.07)
			if fposmod(t, 0.2) < dt:
				rune.burn_bodies(at, r, 0.35, SHADE)
			if go.length() > 1.0 and fposmod(t, 0.22) < dt:
				_dust(at - go.normalized() * r * 0.8, 1, -go.normalized())
		"light_blade", "glyph_blade":
			var big := f == "light_blade"
			var len := float(((z["mf"] as Dictionary)["spin"] as Dictionary)["length"])
			var a2 := (z["dir"] as Vector2).angle()
			var d2 := Vector3(cos(a2), 0, sin(a2))
			var from := at + Vector3(0, 1.1 if big else 0.7, 0) + d2 * (0.7 if big else 0.3)
			staff._place_ray(rec["ray"], from, at + Vector3(0, 0.75, 0) + d2 * len * fresh, 0.85 if big else 0.45)
			if li >= 0:
				rune._lights[li].position = at + d2 * len * 0.5 + Vector3(0, 1.5, 0)
			var turned := wrapf(a2 - float(rec["ang"]), -PI, PI)
			if absf(turned) > 1.3:   # 칼이 지난 뒤에 끌리는 불
				var md := Vector3(cos(a2 - turned * 0.5), 0, sin(a2 - turned * 0.5))
				rec["ang"] = a2
				rune.volume(RuneFx.Vol.BLADE, at, md, Vector3(len * 1.2, 1.7, len * 1.2), 0.42, 0.7 if big else 0.5, 0.5, turned * 1.15, len * 0.92)
				for k: float in [0.45, 0.8]:
					rune.mark("scorch", at + md * len * k, 1.4, 2.2, Color(1.0, 0.42, 0.1), 1.7)
				if big:
					rune._shake(0.14)
			while float(rec["acc"]) > (0.012 if quality > 0 else 0.04):
				rec["acc"] = float(rec["acc"]) - (0.012 if quality > 0 else 0.04)
				var tan := Vector3(-d2.z, 0, d2.x) * signf(turned if absf(turned) > 0.01 else 1.0)
				rune.fling(at + d2 * len * sqrt(_rng.randf()) + Vector3(0, _r(0.4, 1.2), 0), tan * _r(2.0, 9.0) + d2 * _r(1.0, 6.0) + Vector3(0, _r(0.0, 3.0), 0), _r(0.03, 0.08), _r(0.2, 0.42), Color(1.0, 0.62, 0.24, 1.8), 6.0, 1.0, 0.07)


func _zone_off(rec: Dictionary) -> void:
	for v: int in rec["vols"]:
		rune._vol_end(v, 0.4)
	for l: Dictionary in rec["lamps"]:
		(l["n"] as Node3D).queue_free()
	if rec.has("big"):
		(rec["big"] as Node3D).queue_free()
	if rec.has("prop"):
		sh.kit.finish(rec["prop"], 0.3)
	if rec.has("ray"):
		staff._fades.append({"node": rec["ray"]["node"], "mats": rec["ray"]["mats"], "t": 0.0, "life": 0.3, "rise": 0.0, "arr": rec["ray"]["arr"]})
	if rec.has("node"):
		if str(rec["form"]) == "moving_shade":
			staff._fades.append({"node": rec["node"], "mats": rec["mats"], "t": 0.0, "life": 0.4, "rise": 0.0})
			(rec["node"] as Node3D).reparent(staff)
		else:
			(rec["node"] as Node3D).queue_free()
	staff._light_out(int(rec["light"]), 0.3)


# ------------------------------------------------------------------ 날아가는 것

func _tick_shots(dt: float) -> void:
	var seen := {}
	for pr: Dictionary in world.combat.projectiles:
		var st := str(pr["style"])
		if not takes(st):
			continue
		var id := int(pr["id"])
		seen[id] = true
		var at := _v3(pr["pos"], 1.15)
		var d := _v3(pr["dir"]).normalized()
		if not _shots.has(id):
			var rec0 := {"at": at, "d": d, "acc": 0.0, "style": st, "vol": -1, "light": -1, "t": 0.0}
			match st:
				"thunder_spear":
					rec0["p"] = sh.kit.add("blade", -1.0, func(_t: float) -> Transform3D:
						return _spear_tf((rec0["at"] as Vector3) - (rec0["d"] as Vector3) * 1.6, rec0["d"], 1.55), 1.2, 0.02)
					rec0["light"] = rune.light(at, RuneFx.BOLT_L, 9.0, 8.0, 99.0, 0.35)
				"dark_orb":
					rec0["vol"] = rune.volume(RuneFx.Vol.METEOR, at, Vector3.RIGHT, Vector3(1.5, 4.2, 1.5), 99.0, 0.85, DEEP + 1.0, 0.0, 0.0, true)
					rec0["light"] = rune.light(at, DARK_L, 2.2, 7.0, 99.0, 0.2)
				"ice_shard":
					rec0["n"] = form._mesh(self, form._spike, form._ice_mat, 0.0)
					rec0["roll"] = _rng.randf() * TAU
			_shots[id] = rec0
		var rec: Dictionary = _shots[id]
		rec["at"] = at
		rec["d"] = d
		rec["t"] = float(rec["t"]) + dt
		rec["acc"] = float(rec["acc"]) + dt
		if int(rec["light"]) >= 0:
			rune._lights[int(rec["light"])].position = at + Vector3(0, 0.6, 0)
		match st:
			"thunder_spear":
				if float(rec["acc"]) > 0.03:
					rec["acc"] = 0.0
					_wrap_spear(at, d, 2.6)
					rune.bolt(at - d * 1.2, at - d * 3.4 + _flat() * 0.6, 0.3, 0.16, 2, 1, 0.8, 0.0, 1.4, 0.0)
					_dust(Vector3(at.x, 0.05, at.z), 1, -d, 0.7)
			"dark_orb":
				var s := clampf(float(pr.get("width", 2.0)) * 0.62, 1.0, 2.4)
				var k := smoothstep(0.0, 0.15, float(rec["t"]))
				var y := (-d + Vector3(0, 0.22, 0)).normalized()   # 꼬리는 뒤로
				var x := y.cross(Vector3.UP).normalized()
				rune.vol_place(int(rec["vol"]), Transform3D(Basis(x * s * k, y * 4.4 * k, x.cross(y) * s * k), at - y * s * 0.8))
				rune._gloom_t = maxf(rune._gloom_t, 0.2)
				while float(rec["acc"]) > 0.02:
					rec["acc"] = float(rec["acc"]) - 0.02
					var o := _flat() + Vector3(0, _r(-0.6, 1.0), 0)
					rune.fling(at + o * s * 1.5, -o * s * 5.0 + d * 12.0, _r(0.03, 0.07), 0.24, Color(1.0, 0.66, 0.36, 1.1) if _rng.randf() < 0.5 else Color(0.5, 0.33, 0.66, 1.2), 0.0, 0.0, 0.06)
				if fposmod(float(rec["t"]), 0.1) < dt:
					rune.boom.vein(Vector3(at.x, 0, at.z), 1.4, SHADE, 0.08, 1.2, 0.6, 1.8)
			"ice_shard":
				var x2 := d.cross(Vector3.UP)
				var roll := float(rec["roll"]) + float(rec["t"]) * 14.0
				var b := Basis(d, roll) * Basis(x2, d, x2.cross(d))
				(rec["n"] as Node3D).transform = Transform3D(b * Basis.from_scale(Vector3(1.0, 1.7, 1.0)), at - d * 0.8)
				if float(rec["acc"]) > 0.03:
					rec["acc"] = 0.0
					_snow(at - d * 0.6, -d * _r(0.0, 3.0) + _flat(), 1.2)
	for id: int in _shots.keys():
		if seen.has(id):
			continue
		var rec: Dictionary = _shots[id]
		if rec.has("p"):
			sh.kit.finish(rec["p"], 0.05)
		if rec.has("n"):
			for i in 5:
				_snow(rec["at"], _flat() * _r(1.0, 5.0) + Vector3(0, _r(0.0, 4.0), 0), 1.4)
			(rec["n"] as Node3D).queue_free()
		rune._vol_end(int(rec["vol"]), 0.12)
		staff._light_out(int(rec["light"]), 0.2)
		_shots.erase(id)


func render(dt: float) -> void:
	_now += dt
	if world.combat == null:
		return
	var seen := {}
	for z: Dictionary in world.combat.zones:
		if not owns(z):
			continue
		var id := int(z["id"])
		seen[id] = true
		if not _zones.has(id):
			_zones[id] = _zone_on(z)
		_tick_zone(_zones[id], z, dt)
	for id: int in _zones.keys():
		if not seen.has(id):
			_zone_off(_zones[id])
			_zones.erase(id)
	_tick_shots(dt)
	_tick_stones(dt)
	_tick_surge(dt)


func clear_all() -> void:
	for id: int in _zones.keys():
		_zone_off(_zones[id])
	_zones.clear()
	for id: int in _shots.keys():
		var rec: Dictionary = _shots[id]
		if rec.has("n"):
			(rec["n"] as Node3D).queue_free()
		rune._vol_end(int(rec["vol"]), 0.05)
	_shots.clear()
	for s in _stones + _surge:
		(s["n"] as Node3D).queue_free()
	_stones.clear()
	_surge.clear()
	_drops.clear()
