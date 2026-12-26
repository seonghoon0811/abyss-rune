class_name TwinFx
extends Node3D
## 쌍도끼 기술 열둘의 모습. 불이나 바위가 아니라 빠르기와 상처다: 나는 이미 지나갔고, 어스름으로 굳은 내 그림자가 남고,
## 벌어진 자리(땅·몸)는 반 박자 뒤에 황혼빛으로 터진다. 빛깔 = 황혼(보랏빛 불 → 잿불). 하얀 줄·얇은 원은 쓰지 않는다.

const SKILLS := ["mulre", "gawi", "nanjang", "ssonsal", "jebi", "bongsunga", "ttakttaguri", "talchum", "bukchum", "sinbaram", "saengchaegi", "noeul"]
const ZONES := ["slash_line", "wing_vortex", "mask_dance", "drum", "trance"]
const SHADE: Shader = preload("res://src/view/shaders/fx_shade.gdshader")
const DUSK := Color(0.8, 0.28, 0.06)     ## 땅에 남는 금: 식어 가는 노을
const LIT := Color(0.85, 0.46, 0.3)       ## 둘레를 비추는 빛(보랏빛으로 비추면 온 땅이 형광으로 물든다)
const EMBER := Color(1.0, 0.5, 0.2)
const DEEP := 3.0          ## 연기 짙기에 더하면 보랏빛 불(fx_volume)
const N_SHADE := 6

var world: World
var player_view: ActorView
var rune: RuneFx
var path: PathFx
var sh: ShieldFx
var quality := 1
var _rng := RandomNumberGenerator.new()
var _now := 0.0
var _last_t := 99.0
var _last_key := &""
var _acc := 0.0
var _shades: Array[Dictionary] = []
var _next := 0
var _zones: Dictionary = {}
var _held: Array[Dictionary] = []


func setup(w: World, pv: ActorView, shield: ShieldFx) -> void:
	world = w
	player_view = pv
	sh = shield
	rune = shield.rune
	path = shield.path
	_rng.seed = 219


func _r(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


func _skill(key: Variant) -> String:
	return str((world.player.skills.get(StringName(str(key)), {}) as Dictionary).get("id", ""))


func owns(z: Dictionary) -> bool:
	return str(z["kind"]) in ZONES and _skill(z["key"]) in SKILLS


# ------------------------------------------------------------------ 부품

## 그림자 몸 여섯을 미리 지어 둔다(쌍도끼를 쥐고 있을 때만).
func _build() -> void:
	for i in N_SHADE:
		var m := ShaderMaterial.new()
		m.shader = SHADE
		m.set_shader_parameter(&"noise3", RuneFx.NOISE3)
		m.set_shader_parameter(&"seed", float(i) * 0.37)
		var g := CharacterModel.new()
		add_child(g)
		g.setup(false)
		for c: Node in g.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			mi.material_overlay = null
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visible = false
		g.process_mode = Node.PROCESS_MODE_DISABLED
		_shades.append({"g": g, "m": m, "t": -1.0, "life": 0.5, "go": Vector3.ZERO})


## 그 자리에 내 그림자가 남는다. go = 움직이는 쪽(초속 m). 자세 = 지금 하는 동작.
func shade(at: Vector3, d: Vector3, life := 0.55, go := Vector3.ZERO, phase := -1.0) -> void:
	if _shades.is_empty() or quality <= 0:
		return
	var s := _shades[_next]
	_next = (_next + 1) % N_SHADE
	var g: CharacterModel = s["g"]
	g.position = Vector3(at.x, 0, at.z)
	g.rotation.y = -atan2(d.z, d.x)
	g.visible = true
	g.process_mode = Node.PROCESS_MODE_INHERIT
	g.play_from("b_whirl", _r(0.6, 1.3) if phase < 0.0 else phase, 0.6, 0.0)
	s["t"] = 0.0
	s["life"] = life
	s["go"] = go
	(s["m"] as ShaderMaterial).set_shader_parameter(&"gone", 0.0)


## 도끼 두 자루가 그은 자국: 황혼빛 불의 호 하나 + 땅에 벌어진 상처.
func _cut(at: Vector3, d: Vector3, reach: float, ang: float, k := 1.0, ground := true) -> void:
	rune.volume(RuneFx.Vol.BLADE, at, d, Vector3(reach * 1.3, 1.7, reach * 1.3), 0.34, 0.75 * k, DEEP + 0.35, ang, reach)
	if ground:
		var o := d.rotated(Vector3.UP, _r(-0.5, 0.5))
		var side := o.cross(Vector3.UP)
		var c := at + o * reach * _r(0.55, 0.85)
		path.rift(PackedVector3Array([c - side * reach * 0.42, c + o * _r(0.1, 0.3), c + side * reach * 0.42]), 0.09, 0.05, 1.1, DUSK)


## 벌어지는 상처: 갈라진 틈이 확 열리고 황혼빛이 뿜는다.
func _open_line(a: Vector3, b: Vector3, half := 0.36, k := 1.0) -> void:
	var d := (b - a).normalized()
	var len := a.distance_to(b)
	if len < 0.3:
		return
	path.rift(path._line(a, b, 0.16), half, 0.05, 1.8, DUSK)
	var n := maxi(1, int(round(len / 5.0)))
	for i in n:
		rune.volume(RuneFx.Vol.RIFT, a + d * len * (i + 0.5) / n, d, Vector3(len * 0.5 / n + 0.4, 1.6 + 0.8 * k, 0.8 + 0.3 * k), 0.5, 0.9 * k, DEEP + 0.4)
	for i in int(len / 1.6):
		var p := a + d * len * (i + 0.5) / (len / 1.6)
		sh._rocks(p, Vector3.ZERO, 1, 5.0, 0.13, 0.1)
		if i % 2 == 0:
			sh._dust(p, 1)
	rune.light(a.lerp(b, 0.5) + Vector3(0, 1.0, 0), LIT, 4.2 * k, len * 0.6 + 3.0, 0.3)


## 몸에 난 상처가 피어난다: 벌어진 꽃잎 조각과 잿불로 식는 불티.
func _bloom(at: Vector3, n: int, out := Vector3.ZERO) -> void:
	var k := clampf(0.5 + 0.12 * n, 0.5, 1.6)
	rune.volume(RuneFx.Vol.BURST, at, _dir_or(out), Vector3(1.1, 1.8, 1.1) * k, 0.55, 0.9, DEEP + 0.45)
	var petals := clampi(3 + n, 4, 9)
	for i in petals if quality > 0 else 3:
		var o := PathFx._flat_at(TAU * i / petals + _r(-0.25, 0.25))
		var far := _r(0.9, 1.5) * k
		var s := _r(0.2, 0.32) * k
		var up := _r(0.7, 1.2)
		sh.kit.add("axe", 0.5, func(t: float) -> Transform3D:
			var u := 1.0 - exp(-t * 9.0)
			var lie := lerpf(0.2, 1.25, u)
			var y := (Vector3.UP * cos(lie) + o * sin(lie)).normalized()
			var x := o.cross(Vector3.UP)
			return Transform3D(Basis(y * s, x * s, y.cross(x) * s), at + o * far * u + Vector3(0, up, 0)), 1.0, 0.03, 0.3)
	for i in 6 + n if quality > 0 else 3:
		rune.fling(at + Vector3(0, 1.0, 0), sh._flat() * _r(1.5, 5.0) + Vector3(0, _r(1.0, 4.5), 0), _r(0.04, 0.08), _r(0.3, 0.6), Color(0.9, 0.42, 0.26, 1.0), 7.0, 1.4, 0.05)
	rune.light(at + Vector3(0, 1.1, 0), LIT, 3.6 * k, 5.0, 0.3)


func _dir_or(d: Vector3) -> Vector3:
	return d if d.length() > 0.1 else sh._flat()


## 날아가는 도끼 한 자루(자루 끝을 축으로 돈다).
func _axe(life: float, where: Callable, s := 0.55, spin := 26.0, heat := 1.2) -> void:
	sh.kit.add("real_twin", life, func(t: float) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, spin * t) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3.ONE * s), where.call(t)), heat, 0.03, 0.08)


func _let_go(out := 0.2) -> void:
	for p in _held:
		sh.kit.finish(p, out)
	_held.clear()


# ------------------------------------------------------------------ 사건

func on_event(e: Dictionary) -> bool:
	match e["kind"]:
		&"skill_strike":
			var id := _skill(e["key"])
			if not id in SKILLS:
				return false
			_strike(id, e)
			return true
		&"wound_burst":
			if not _skill(e["skill"]) in SKILLS:
				return false
			var at := _v3(e["pos"])
			if _skill(e["skill"]) == "noeul":   # 해가 지듯 위에서 아래로 차례로 꺼진다
				rune._wait(clampf((at.z - player_view.position.z + 14.0) / 28.0, 0.0, 1.0) * 0.34, _bloom.bind(at, int(e["n"])))
			else:
				_bloom(at, int(e["n"]), at - player_view.position)
			return true
		&"zone_tick":
			if not _zones.has(int(e["id"])):
				return false
			var one: Vector2 = e.get("one", Vector2.INF)
			if str(_zones[int(e["id"])]["kind"]) == "mask_dance" and one != Vector2.INF:
				_ghost_cut(_v3(one), _zones[int(e["id"])])
			elif str(_zones[int(e["id"])]["kind"]) == "wing_vortex":
				_cut(_v3(e["pos"]), sh._flat(), float(e["r"]) * 0.8, TAU * 0.6, 0.7, false)
				sh._rocks(_v3(e["pos"]), Vector3.ZERO, 3, 4.5, 0.12, 0.2)
			return true
		&"delayed_strike":
			if not _skill(e["key"]) in SKILLS:
				return false
			# 뒤따르는 판정은 모습 이름이 look에 온다. sub만 보면 회전의 그림자 베기가 「큰북」으로 그려져 발밑에 금이 쌓였다.
			_later("afterimage" if str(e.get("look", "")) == "afterimage" else str(e["sub"]), e)
			return true
	return false


func _later(sub: String, e: Dictionary) -> void:
	var at := _v3(e["pos"])
	var c := _v3(e.get("center", e["pos"]))
	var d := _v3(e["dir"]).normalized()
	var r := maxf(float(e["radius"]), 1.0)
	match sub:
		"afterimage":      # 반 박자 뒤 그림자가 똑같이 벤다
			_cut(c, sh._flat(), r, TAU * 0.55, 0.55, false)
		"line_open":
			var a: Vector2 = e.get("a", e["pos"])
			var b: Vector2 = e.get("b", e["pos"])
			if a.distance_to(b) > 0.5:
				_open_line(_v3(a), _v3(b), 0.42)
			else:
				_open_line(at - d * 4.0, at + d * 4.0, 0.42)
			rune._shake(0.3)
		"axe_return":
			var foot := player_view.position
			for s: float in [-1.0, 1.0]:
				var side := (foot - at).normalized().cross(Vector3.UP) * s * 0.7
				_axe(0.26, func(t: float) -> Vector3:
					var u := clampf(t / 0.22, 0.0, 1.0)
					return at.lerp(player_view.position, u) + side * sin(u * PI) + Vector3(0, 1.0, 0))
			_open_line(at, foot, 0.14, 0.6)
		"ghost_all":       # 남은 그림자가 한꺼번에 벤다
			for s in _shades:
				if float(s["t"]) >= 0.0:
					var g: CharacterModel = s["g"]
					_cut(g.position, -g.global_basis.z.rotated(Vector3.UP, -PI * 0.5), 2.6, TAU * 0.6, 1.0)
					s["t"] = float(s["life"]) * 0.55
			for i in 6:
				var o := PathFx._flat_at(TAU * i / 6.0 + _r(-0.3, 0.3))
				var a2 := c + o * r * _r(0.25, 0.45)
				rune._wait(0.02 * i, _open_line.bind(a2, a2 + o.rotated(Vector3.UP, _r(0.5, 1.2)) * _r(3.5, 6.0), 0.3))
			rune._shake(0.7)
		"gust":
			_gust(c, r)
		_:
			if str(e["shape"]) == "circle":   # 광란의 장단: 평타마다 울림
				_beat(c, r)
			else:
				_cut(at, d, r, 2.4, 0.8)


func _strike(id: String, e: Dictionary) -> void:
	var at := _v3(e["pos"])
	var c := _v3(e.get("center", e["pos"]))
	var d := _v3(e["dir"]).normalized()
	var side := d.cross(Vector3.UP)
	var i := int(e["i"])
	var r := float(e["radius"])
	var st := sh._strike_def(e["key"], i)
	var way := 1.0 if i % 2 == 0 else -1.0
	match id:
		"mulre":
			var o := PathFx._flat_at(atan2(d.z, d.x) + i * 2.1)
			_cut(at, o, r * (_r(0.72, 1.0) if i < 5 else 1.0), (TAU * _r(0.42, 0.62) if i < 5 else TAU * 0.9) * way, 1.0, i == 0 or i == 3)   # 돌 때마다 땅을 그으면 발밑에 금이 엉긴다
			shade(at, o, 0.42, -o * 0.6)
			sh._dust(at + o * r * 0.6, 1, o)
			rune.light(at + Vector3(0, 1.1, 0), LIT, 2.4, r + 2.0, 0.16)
			if i >= 5:
				path.shatter(at, r * 1.15, 4, 0.13, 1.4, DUSK, _r(0.0, TAU))
			rune._shake(0.08 if i < 5 else 0.3)
		"gawi":
			if i < 2:
				rune.volume(RuneFx.Vol.JET, at + d * 2.2, d.rotated(Vector3.UP, 0.45 * way), Vector3(2.7, 2.6, 0.9), 0.36, 0.95, DEEP + 0.3)
				_cut(at, d, r, 1.9 * way, 0.8)
				rune._shake(0.12)
			else:   # 엇갈린 두 날이 맞물린 채 날아간다
				var len := float(st.get("length", 9.0))
				for s: float in [-1.0, 1.0]:
					sh.kit.add("real_twin", 0.34, func(t: float) -> Transform3D:
						var u := 1.0 - pow(1.0 - clampf(t / 0.26, 0.0, 1.0), 2.0)
						var up := (Vector3.UP + side * s * 0.95).normalized()
						return Transform3D(Basis(d * 1.5, up * 1.5, d.cross(up) * 1.5), at + d * (1.6 + len * u) + Vector3(0, 1.15, 0)), 1.4, 0.03, 0.12)
				_open_line(at + d * 1.6 + side * 0.9, at + d * len * 0.95 - side * 0.7, 0.3)
				_open_line(at + d * 1.6 - side * 0.9, at + d * len * 0.95 + side * 0.7, 0.3)
				rune._shake(0.35)
		"nanjang":
			if i < 12:   # 왼손 오른손이 번갈아 찢는다: 땅에 짧은 상처가 쌓인다
				var o2 := d.rotated(Vector3.UP, 0.5 * way + _r(-0.15, 0.15))
				var p := at + o2 * _r(1.2, 2.6)
				var slant := (side * way + d * 0.7).normalized()
				path.rift(PackedVector3Array([p - slant * 1.3, p + d * 0.15, p + slant * 1.3]), 0.12, 0.03, 1.0, DUSK)
				if i % 2 == 0:
					rune.volume(RuneFx.Vol.JET, at + o2 * 1.9, slant, Vector3(1.8, 1.8, 0.7), 0.26, 0.8, DEEP + 0.25)
				if i % 4 == 0:
					shade(at - d * 0.5, d, 0.3)
				rune._shake(0.05)
			else:
				_cut(at, d, r * 1.1, 2.6, 1.2)
				path.shatter(at + d, r, 4, 0.15, 2.0, DUSK, atan2(d.z, d.x) - 0.8, 1.6)
				sh._rocks(at + d * 2.0, d, 8, 8.0, 0.2, 0.2)
				sh._dust(at + d * 2.0, 4, d)
				rune._shake(0.45)
		"ssonsal":
			var from := _v3(e.get("from", e["pos"]))
			if from.distance_to(at) < 0.5:
				from = at - d * 8.0
			var go := (at - from).normalized()
			for k in 3:   # 지나온 길에 멈춰 선 내 그림자
				shade(from.lerp(at, (k + 0.4) / 3.0), go, 0.5 + 0.12 * k, go * 1.2)
			path.rift(path._line(from, at, 0.06), 0.06, 0.05, 1.6, DUSK)
			for k in 5:
				sh._dust(from.lerp(at, (k + 0.5) / 5.0), 1, go)
			rune._shake(0.15)
		"jebi":
			var q: Array = st.get("a", [1.0, 2.5])
			var z: Array = st.get("b", [6.0, 0.5])
			var s2 := signf(float(q[1]))
			var meet := float(e.get("meet", z[0]))
			_axe(0.3, func(t: float) -> Vector3:
				var u := clampf(t / 0.2, 0.0, 1.0)
				return at + d * lerpf(0.6, meet, u) - side * s2 * sin(u * PI) * 2.6 + Vector3(0, 1.1, 0), 0.7)
			var a3 := at + d * 1.0 - side * s2 * 2.2
			var b3 := at + d * meet
			path.rift(PackedVector3Array([a3, a3.lerp(b3, 0.5) - side * s2 * 0.8, b3]), 0.1, 0.14, 1.3, DUSK)
			rune.volume(RuneFx.Vol.JET, a3.lerp(b3, 0.5), b3 - a3, Vector3(3.0, 1.7, 0.9), 0.4, 0.7, DEEP + 0.3)
		"bongsunga":   # 도끼 둘이 맞부딪친 자리. 꽃은 상처마다 핀다(wound_burst)
			_clash(at)
			rune._shake(0.4)
		"ttakttaguri":
			if i < 10:
				rune.fling(c + Vector3(0, 0.8 + 0.2 * i, 0), sh._flat() * _r(3.0, 6.0) + Vector3(0, 2.0, 0), 0.08, 0.35, Color(0.9, 0.42, 0.26, 1.0), 9.0, 1.0, 0.06)
				if i % 2 == 0:
					rune.volume(RuneFx.Vol.JET, c + Vector3(0, 0.25 * i, 0), sh._flat(), Vector3(1.5, 1.3, 0.6), 0.24, 0.8, DEEP + 0.2)
				if i % 3 == 0:
					shade(c + sh._flat() * 1.1, -sh._flat(), 0.32)
			else:
				_bloom(c, 9)
				_gust(c, r, 0.8)
				path.shatter(c, r, 6, 0.17, 2.2, DUSK, _r(0.0, TAU))
				rune._shake(0.8)
		"bukchum":
			_beat(at, r, 1.3)
			_clash(at)
		"sinbaram":
			_gust(at, r)
			for k in 4:
				shade(at + PathFx._flat_at(TAU * k / 4.0) * 1.2, PathFx._flat_at(TAU * k / 4.0), 0.7, PathFx._flat_at(TAU * k / 4.0) * 2.5)
		"saengchaegi":   # 둘레를 한 바퀴 돌아온 뒤, 도끼를 맞대는 순간 땅의 금이 한꺼번에 벌어진다
			_clash(at)
			for k in 12:
				var o3 := PathFx._flat_at(TAU * k / 12.0 + _r(-0.2, 0.2))
				var p3 := at + o3 * r * _r(0.35, 0.85)
				var s3 := o3.rotated(Vector3.UP, _r(0.7, 2.2))
				rune._wait(0.012 * k, path.rift.bind(PackedVector3Array([p3 - s3 * _r(1.0, 2.0), p3 + o3 * _r(-0.2, 0.2), p3 + s3 * _r(1.0, 2.0)]), _r(0.12, 0.26), 0.04, 2.4, DUSK))
				if k % 3 == 0:
					rune._wait(0.02 * k, rune.volume.bind(RuneFx.Vol.RIFT, p3, s3, Vector3(2.0, 2.1, 0.9), 0.5, 0.85, DEEP + 0.35))
			rune.light(at + Vector3(0, 2.0, 0), LIT, 6.6, r + 4.0, 0.45)
			rune._shake(0.6)
		"noeul":
			if i == 0:
				for k in 5:   # 그림자들이 한꺼번에 지나간다
					var o4 := d.rotated(Vector3.UP, (k - 2) * 0.5)
					shade(at + o4 * _r(2.0, 5.0), o4, 0.7, o4 * 7.0)
					path.rift(path._line(at + o4 * 1.5, at + o4 * r * _r(0.55, 0.8), 0.2), 0.12, 0.2, 2.2, DUSK)
				rune.light(at + Vector3(0, 5.0, 0), LIT, 7.2, r + 6.0, 0.6)
				rune._shake(0.35)
			else:   # 마지막 상처가 터지면 둘레가 환해진다
				rune.volume(RuneFx.Vol.SPREAD, at, d, Vector3(minf(r, 8.5), 2.2, minf(r, 8.5)), 0.7, 0.75, DEEP + 0.4)
				rune.light(at + Vector3(0, 2.4, 0), EMBER, 16.0, r * 2.4, 0.9)
				sh._cracks(at, r, 7, 0.18, 2.6)
				sh._dust(at, 7, Vector3.ZERO, 1.5)
				rune._shake(0.7)


## 두 도끼가 맞부딪친 자리: 가슴 앞에서 쇳불이 튄다.
func _clash(at: Vector3) -> void:
	var p := at + Vector3(0, 1.3, 0)
	for i in 14 if quality > 0 else 5:
		rune.fling(p, sh._flat() * _r(2.0, 7.0) + Vector3(0, _r(-0.5, 4.0), 0), _r(0.03, 0.06), _r(0.2, 0.4), Color(1.0, 0.6, 0.35, 1.3), 10.0, 1.0, 0.05)
	rune.light(p, EMBER, 9.0, 7.0, 0.2)


## 돌풍: 땅을 밀고 나가는 황혼빛 먼지와 뿌리째 들린 돌.
func _gust(at: Vector3, r: float, k := 1.0) -> void:
	rune.volume(RuneFx.Vol.SPREAD, at, Vector3.RIGHT, Vector3(r, 1.9 * k, r), 0.75, 0.75, DEEP + 0.8)
	for i in 10:
		var o := PathFx._flat_at(TAU * i / 10.0 + _r(-0.2, 0.2))
		sh._dust(at + o * r * 0.4, 1, o, 1.6)
		sh._rocks(at + o * r * 0.3, o, 2, 9.0 * k, 0.18, 0.1)
	path.shatter(at, r * 0.85, 5, 0.12, 1.8, DUSK, _r(0.0, TAU))
	rune.light(at + Vector3(0, 1.6, 0), LIT, 6.6 * k, r + 4.0, 0.4)
	rune._shake(0.5 * k)


## 큰북: 땅거죽이 들썩이며 돌조각이 튀어 오르고, 울림이 닿은 데까지 금이 간다.
func _beat(at: Vector3, r: float, k := 1.0) -> void:
	var n := 6 + int(r * 1.5)
	for i in n:
		var o := PathFx._flat_at(TAU * i / n + _r(-0.2, 0.2))
		var far := r * _r(0.5, 1.0)
		rune._wait(far * 0.022, func() -> void:
			sh._rocks(at + o * far, Vector3.ZERO, 2, 4.5 * k, 0.16, 0.15)
			if quality > 0:
				sh._dust(at + o * far, 1, o))
	if r < 6.0:   # 두드릴 때마다 한쪽씩 더 쪼개진다(매번 온 둘레를 가르면 금이 겹쳐 뿌리처럼 엉긴다)
		path.shatter(at, r * 0.9, 3, 0.1, 1.4, EMBER, _r(0.0, TAU), 2.2)
	else:
		path.shatter(at, r * 0.9, 7, 0.17, 1.4, EMBER, _r(0.0, TAU))
	if r >= 6.0:
		rune.volume(RuneFx.Vol.SPREAD, at, Vector3.RIGHT, Vector3(r * 0.9, 1.7, r * 0.9), 0.6, 0.8, 0.8)
	rune.light(at + Vector3(0, 0.8, 0), EMBER, 6.0 if r < 6.0 else 11.0, r + 3.0, 0.22)
	rune._shake(0.14 if r < 6.0 else 0.5)


## 귀신 난무: 적의 등 뒤에 나타나 베고 사라진다. 그림자는 춤이 끝날 때까지 남는다.
func _ghost_cut(at: Vector3, rec: Dictionary) -> void:
	var o := (at - player_view.position)
	o = o.normalized() if o.length() > 0.3 else sh._flat()
	o = o.rotated(Vector3.UP, _r(-0.8, 0.8))
	shade(at + o * 1.2, -o, 1.5)
	_cut(at + o * 1.0, -o, 2.2, 2.6 * (1.0 if _rng.randf() < 0.5 else -1.0), 0.9)
	rec["n"] = int(rec.get("n", 0)) + 1
	rune.light(at + Vector3(0, 1.0, 0), LIT, 2.7, 4.5, 0.16)


# ------------------------------------------------------------------ 기술을 쓰는 동안

func _tick_cast(dt: float) -> void:
	var pl := world.player
	if pl.act != Player.Act.SKILL or player_view == null:
		_last_t = 99.0
		return
	var id := _skill(pl.skill_key)
	if not id in SKILLS:
		return
	var t := pl.act_t
	var fresh := t < _last_t or pl.skill_key != _last_key
	_last_t = t
	_last_key = pl.skill_key
	_acc = 99.0 if fresh else _acc + dt
	var foot := player_view.position
	match id:
		"saengchaegi":   # 눈 깜짝할 새 둘레 9m를 한 바퀴
			if t < 0.5 and _acc > 0.075:
				_acc = 0.0
				var o := PathFx._flat_at(t / 0.5 * TAU)
				var go := Vector3(-o.z, 0, o.x)
				shade(foot + o * 6.5, go, 0.5, go * 6.0)
				path.rift(PackedVector3Array([foot + o * 6.6 - go * 1.4, foot + o * 6.8, foot + o * 6.4 + go * 1.4]), 0.05, 0.04, 1.2, DUSK)
				sh._dust(foot + o * 6.5, 1, -go)


func _zone_on(z: Dictionary) -> Dictionary:
	var at := _v3(z["pos"])
	var rec := {"kind": str(z["kind"]), "pos": at, "r": float(z["r"]), "props": [], "light": -1, "vol": -1, "acc": 0.0}
	match rec["kind"]:
		"wing_vortex":   # 두 도끼가 서로를 감싸고 돈다
			for s: float in [0.0, PI]:
				rec["props"].append(sh.kit.add("real_twin", -1.0, func(t: float) -> Transform3D:
					var a := t * 13.0 + s
					var o := PathFx._flat_at(a)
					return Transform3D(Basis(Vector3.UP, -a * 2.0) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3.ONE * 0.7), at + o * float(rec["r"]) * 0.62 + Vector3(0, 1.0 + 0.25 * sin(t * 9.0 + s), 0)), 1.3, 0.04))
			rec["vol"] = rune.volume(RuneFx.Vol.RING, at, Vector3.RIGHT, Vector3(rec["r"] * 1.05, 1.8, rec["r"] * 1.05), 99.0, 0.75, DEEP + 0.5, 13.0, rec["r"] * 0.72, true)   # 날 뒤에 끌리는 불만(도끼가 보이게)
			rec["light"] = rune.light(at + Vector3(0, 1.4, 0), LIT, 4.2, 7.0, 99.0, 0.2)
		"mask_dance":    # 어스름이 내린다
			rec["light"] = rune.light(at + Vector3(0, 4.0, 0), LIT, 2.1, 15.0, 99.0, 0.1)
		"trance":
			rec["light"] = rune.light(at + Vector3(0, 1.4, 0), LIT, 2.4, 6.0, 99.0, 0.2)
	return rec


func _tick_zone(rec: Dictionary, dt: float) -> void:
	var foot := player_view.position
	if str(rec["kind"]) in ["mask_dance", "trance", "drum"] and int(rec["light"]) >= 0:
		rune._lights[int(rec["light"])].position = foot + Vector3(0, 4.0 if str(rec["kind"]) == "mask_dance" else 1.4, 0)
	rec["acc"] = float(rec["acc"]) + dt
	if str(rec["kind"]) == "trance" and float(rec["acc"]) > 0.16:
		rec["acc"] = 0.0
		rune.fling(foot + sh._flat() * 0.5 + Vector3(0, 0.3, 0), Vector3(_r(-0.5, 0.5), _r(1.5, 3.2), _r(-0.5, 0.5)), 0.05, 0.6, Color(0.9, 0.42, 0.26, 1.0), -1.0, 1.0, 0.06)
		if world.player.vel.length() > 3.0 and _rng.randf() < 0.6:
			shade(foot, _v3(world.player.vel).normalized(), 0.35)


func _zone_off(rec: Dictionary) -> void:
	for p: Dictionary in rec["props"]:
		sh.kit.finish(p, 0.1)
	rune._vol_end(int(rec["vol"]), 0.3)
	if int(rec["light"]) >= 0:
		path.staff._light_out(int(rec["light"]), 0.3)


func render(dt: float) -> void:
	_now += dt
	if world.combat == null or player_view == null:
		return
	if _shades.is_empty() and str(world.player.growth.weapon) == "da" and quality > 0:
		_build()
	_tick_cast(dt)
	for s in _shades:
		if float(s["t"]) < 0.0:
			continue
		s["t"] = float(s["t"]) + dt
		var x := float(s["t"]) / float(s["life"])
		var g: CharacterModel = s["g"]
		g.position += (s["go"] as Vector3) * dt * (1.0 - clampf(x, 0.0, 1.0))
		(s["m"] as ShaderMaterial).set_shader_parameter(&"gone", smoothstep(0.35, 1.0, x))
		if x >= 1.0:
			s["t"] = -1.0
			g.visible = false
			g.process_mode = Node.PROCESS_MODE_DISABLED
	var seen := {}
	for z: Dictionary in world.combat.zones:
		if not owns(z):
			continue
		var id := int(z["id"])
		seen[id] = true
		if not _zones.has(id):
			_zones[id] = _zone_on(z)
		_tick_zone(_zones[id], dt)
	for id: int in _zones.keys():
		if not seen.has(id):
			_zone_off(_zones[id])
			_zones.erase(id)


func clear_all() -> void:
	for id: int in _zones.keys():
		_zone_off(_zones[id])
	_zones.clear()
	_held.clear()
	for s in _shades:
		s["t"] = -1.0
		(s["g"] as Node3D).visible = false
		(s["g"] as Node3D).process_mode = Node.PROCESS_MODE_DISABLED
