class_name ArtFx
extends Node3D
## 바탕 기술의 모습(변화를 안 건 처음 모습): 얇은 룬 동그라미·네온 고리·실선으로 남아 있던 옛 그림을 물건과 불·흙·얼음·번개로 바꾼다.
## 길잡이 = 폭풍을 꿰는 살 · 갈래바람 · 질풍 연사 · 봉화 · 바람 묶는 진 · 연쇄 번개살 · 하늘눈의 일격 · 별의 추격자(와 보통 화살),
## 점등사 = 서리 각인, 파수꾼 = 검풍 일섬. 규칙은 안 건드리고 사건·장판·탄만 읽는다.

const FIRE := RuneFx.FIRE
const FIRE_L := RuneFx.FIRE_L
const GOLD := EvoFx.GOLD
const WIND := EvoFx.WIND
const ICE := Color(0.55, 0.82, 1.0)
const ARROW: Shader = preload("res://src/view/shaders/fx_arrow.gdshader")
const HUNT: Shader = preload("res://src/view/shaders/fx_huntmark.gdshader")
## 화살마다 [길이 m, 뒤에 끌리는 빛의 굵기, 빛]
const SHOT := {
	"arrow": [0.95, 0.06, Color(1.0, 0.68, 0.32, 1.3)],
	"arrow_heavy": [1.2, 0.09, Color(1.0, 0.7, 0.34, 1.6)],
	"arrow_pierce": [1.7, 0.14, Color(1.0, 0.7, 0.34, 2.0)],
	"arrow_rapid": [0.95, 0.07, Color(1.0, 0.76, 0.46, 1.5)],
	"arrow_spear": [3.0, 0.24, Color(1.0, 0.74, 0.4, 2.2)],
	"arrow_whirl": [1.7, 0.08, Color(0.86, 0.84, 0.74, 1.3)],
	"arrow_skip": [1.2, 0.08, Color(0.5, 0.72, 1.0, 1.8)],
	"arrow_seek": [1.15, 0.08, Color(1.0, 0.8, 0.48, 1.8)],
	"arrow_hawk": [2.8, 0.3, Color(1.0, 0.74, 0.4, 2.4)],
}

var world: World
var player_view: ActorView
var rune: RuneFx
var form: FormFx
var staff: StaffFx
var path: PathFx
var evo: EvoFx
var shield: ShieldFx
var olds: ClassFx            ## 활에서 떠나는 자리·솟는 높이 셈만 빌린다
var bolt_fx: BoltFx           ## 쇠뇌를 들었으면 덫은 그쪽이 그린다
var quality := 1
var _rng := RandomNumberGenerator.new()
var _now := 0.0
var _zones: Dictionary = {}
var _shots: Dictionary = {}
var _spins: Dictionary = {}
var _binds: Array[Dictionary] = []
var _arrow: ArrayMesh
var _mats: Dictionary = {}
var _hunt: ShaderMaterial
var _fired := -1.0           ## 한꺼번에 나간 화살은 놓는 모습을 한 번만
var _run := 0                ## 질풍 연사 몇째 발


func setup(w: World, pv: ActorView, ef: EvoFx, old: ClassFx) -> void:
	world = w
	player_view = pv
	evo = ef
	rune = ef.rune
	form = ef.form
	staff = ef.staff
	path = ef.path
	olds = old
	_rng.seed = 1301
	_arrow = RuneFx.arrow_mesh(1.0)
	_hunt = ShaderMaterial.new()
	_hunt.shader = HUNT
	_hunt.set_shader_parameter(&"noise3", RuneFx.NOISE3)


func _r(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


func _flat() -> Vector3:
	var a := _rng.randf() * TAU
	return Vector3(cos(a), 0, sin(a))


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


func _skill(key: Variant) -> String:
	return str((world.player.skills.get(key, {}) as Dictionary).get("id", ""))


## 이 장판은 여기서 그린다(룬 동그라미를 끈다).
static func owns(z: Dictionary) -> bool:
	if str(z.get("form", "")) != "":
		return false
	return str(z["kind"]) in ["flare", "trap", "bolt_line", "star_river"] or str(z.get("glyph", "")) == "frost"


## 날아가는 것 가운데 여기서 그리는 것.
func takes(style: String) -> bool:
	return SHOT.has(style) or (style.begins_with("crescent") and rune.solid())


## 선회검: 도는 대검은 ClassFx가 그리고, 둘레의 불바람만 여기서.
func _tick_spin(pr: Dictionary, dt: float) -> void:
	var id := int(pr["id"])
	var at := _v3(pr["pos"])
	if not _spins.has(id):
		_spins[id] = {"n": null, "acc": 0.0, "acc2": 0.0, "at": at, "seen": true, "light": rune.light(at + Vector3(0, 1.4, 0), FIRE_L, 7.0, 7.0, 99.0, 0.2),
			"vol": rune.volume(RuneFx.Vol.RING, at, Vector3.RIGHT, Vector3(1.9, 1.7, 1.9), 1.0, 0.7, 0.5, 21.0, 1.4, true)}   # 칼이 보이게: 날 끝에서만 불이 끌린다
	var rec: Dictionary = _spins[id]
	rec["seen"] = true
	var v := (at - (rec["at"] as Vector3)) / maxf(dt, 0.001)
	rec["at"] = at
	rune.vol_move(int(rec["vol"]), at, Vector3.RIGHT)
	if int(rec["light"]) >= 0:
		rune._lights[int(rec["light"])].position = at + Vector3(0, 1.4, 0)
	rec["acc"] = float(rec["acc"]) + dt
	rec["acc2"] = float(rec["acc2"]) + dt
	while float(rec["acc"]) > (0.005 if quality > 0 else 0.02):   # 날에서 뜯겨 나가는 불똥
		rec["acc"] = float(rec["acc"]) - (0.005 if quality > 0 else 0.02)
		var o := _flat()
		rune.fling(at + o * _r(0.7, 1.3) + Vector3(0, _r(0.75, 1.05), 0), o.cross(Vector3.UP) * -_r(7.0, 13.0) + o * _r(1.0, 5.0) + v * 0.4, _r(0.04, 0.09), _r(0.12, 0.3), Color(1.0, 0.56, 0.2, 2.0), 5.0, 0.8, 0.1, 0.0, 0.05, 0.6)
	if float(rec["acc2"]) > 0.07:
		rec["acc2"] = 0.0
		evo._dust(at, 1, _flat(), 0.9)
		if _rng.randf() < 0.5:
			evo._rocks(at, 1, 3.5, FIRE, 0.6, _flat())


func _spin_out(id: int) -> void:
	staff._light_out(int(_spins[id]["light"]), 0.15)
	rune._vol_end(int(_spins[id]["vol"]), 0.25)
	_spins.erase(id)


# ------------------------------------------------------------------ 사건

func on_event(e: Dictionary) -> bool:
	var style := str(e.get("style", ""))
	match e["kind"]:
		&"proj_fire":
			if not takes(style):
				return false
			if style.begins_with("crescent"):
				_swing(style, _v3(e["pos"]), e["dir"])
			else:
				_loose(style, _v3(e["pos"], 1.25), _v3(e["dir"]).normalized())
			return true
		&"proj_hit":
			if not SHOT.has(style):
				return false
			_hit(style, _v3(e["pos"], 1.1), _v3(e["dir"]).normalized())
			return true
		&"proj_end":
			if not takes(style):
				return false
			var p := _v3(e["pos"])
			if style.begins_with("crescent"):
				rune.boom.shell(p, 1.5 if style == "crescent_big" else 0.9, FIRE, 0.32, 0.12, 0.7, 0.9, 1.5, 0.8, 0.4)
				evo._dust(p, 2)
			elif bool(e.get("hit", true)):
				_hit("arrow", p + Vector3(0, 1.05, 0), _v3(e.get("dir", Vector2.RIGHT)).normalized())
			return true
		&"proj_bounce":
			if style != "arrow_skip":
				return false
			var a := _v3(e["pos"], 1.1)
			var b := _v3(e["to"], 1.1)
			rune.bolt(a, b, 0.62, 0.36, 5, 2, 1.2, 0.0, 1.0, 0.03)
			rune.bolt_node(a, 1.0 + 0.06 * int(e["n"]))
			rune.ground_forks(_v3(e["pos"]), 1.5, 4)
			rune.light(a, RuneFx.BOLT_L, 8.0, 8.0, 0.2, 0.4)
			rune._shake(0.12)
			return true
		&"trap_snap":
			_snap(e)
			return true
		&"ember_flare":
			_flare(_v3(e["pos"]), float(e["r"]), int(e["n"]))
			return true
		&"chase_line":
			_chase(_v3(e["from"]), _v3(e["to"]), int(e["n"]))
			return true
		&"glyph_link":
			_link(e["pts"], float(e["gap"]))
			return true
		&"glyph_read":
			if str(e["glyph"]) != "frost":
				return false
			_frost(_v3(e["pos"]), float(e["r"]), 1.5)
			return true
		&"skill_strike":
			match _skill(e["key"]):
				"hwae":
					if str(e["shape"]) == "circle":
						return true   # 꽂히는 순간은 장판(flare)이 그린다
				"doenseori":
					if str(e["shape"]) == "circle":
						_frost(_v3(e["center"]), float(e["radius"]), 1.0)
						return true
				"dorikkae":
					_flurry(e)
					return true
	return false


# ------------------------------------------------------------------ 직업 장치(불씨 태우기 · 이어 쫓기 · 이어 읽기)

## 불씨를 태움: 몸에서 터져 나온 낮은 불이 땅을 핥으며 번지고, 지나간 자리가 그을린다. 태운 수만큼 두껍고 빠르다.
func _flare(at: Vector3, r: float, n: int) -> void:
	n = mini(n, 5)
	var k := 0.6 + 0.08 * n
	rune.boom.shell(at, r * 0.5, FIRE, 0.3, 0.12, 0.45 * k, 0.3, 2.2, 1.2, 0.3)
	rune.mark("scorch", at, r * 0.95, 2.6, Color(1.0, 0.32, 0.06), 1.2 + 0.1 * n)
	for i in (9 + 3 * n if quality > 0 else 6):
		var o := _flat()
		rune.fling(at + o * _r(1.1, r * 0.8) + Vector3(0, _r(0.08, 0.3), 0), o * r * _r(1.0, 2.6) + Vector3(0, _r(0.4, 2.6), 0), _r(0.05, 0.11) * k, _r(0.24, 0.6), Color(1.0, 0.42, 0.1, _r(0.8, 1.3)), 4.0, 2.4, 0.07, 0.0, 0.2, 0.6)
	for i in 3 + n:
		var o := _flat()
		evo._dust(at + o * r * 0.5, 1, o, 1.0)
	rune.light(at + Vector3(0, 0.8, 0), FIRE_L, 4.0 + 1.6 * n, r + 4.0, 0.42)
	rune._shake(0.05 * n)


## 이어 쫓기: 쓰러진 사냥감에서 다음 사냥감까지 낮은 돌풍이 흙과 검불을 끌고 내닫는다.
func _chase(a: Vector3, b: Vector3, n: int) -> void:
	var len := a.distance_to(b)
	if len < 0.3:
		return
	var d := (b - a) / len
	var side := d.cross(Vector3.UP)
	rune.volume(RuneFx.Vol.BREATH, (a + b) * 0.5, d, Vector3(len * 0.5 + 0.5, 0.9 + 0.1 * n, 1.1 + 0.1 * n), 0.5, 2.22, 1.0, 1.0)
	for i in mini(int(len / 0.7) + 1, 16) if quality > 0 else 4:
		var f := (i + _rng.randf()) * 0.7 / len
		var p := a.lerp(b, minf(f, 1.0))
		evo._dust(p, 1, d + side * _r(-0.8, 0.8), 0.9)
		if _rng.randf() < 0.4:
			evo._rocks(p, 1, 3.4, GOLD, 0.1, d)
		rune.fling(p + side * _r(-0.6, 0.6) + Vector3(0, _r(0.1, 0.9), 0), d * _r(9.0, 18.0) + side * _r(-1.5, 1.5), _r(0.03, 0.07), _r(0.16, 0.34), Color(WIND, 0.8 + 0.1 * n), 1.0, 1.4, 0.07, f * 0.08, 0.15)
	rune.light(b + Vector3(0, 1.0, 0), FIRE_L, 3.0 + 0.6 * n, 5.0, 0.25)


## 이어 읽기: 문자에서 문자로 땅이 갈라져 불이 달린다. 셋이면 안쪽 땅이 통째로 들썩인다.
func _link(pts: Array, gap: float) -> void:
	for j in pts.size() - 1:
		var a := _v3(pts[j])
		var b := _v3(pts[j + 1])
		var len := maxf(a.distance_to(b), 0.3)
		path.rift(path._line(a, b, 0.3), 0.17, maxf(gap, 0.08), 1.5, EvoFx.GOLD_RIFT, gap * j)
		var m := mini(int(len / 0.45) + 1, 24) if quality > 0 else 4
		for i in m:
			var f := float(i) / m
			rune.fling(a.lerp(b, f) + _flat() * 0.15 + Vector3(0, 0.1, 0), _flat() * _r(0.4, 2.0) + Vector3(0, _r(2.0, 6.5), 0), _r(0.03, 0.08), _r(0.25, 0.55), Color(1.0, 0.62, 0.26, 1.7), 11.0, 1.0, 0.07, gap * (j + f), 0.0, 0.5)
		rune.burn_bodies((a + b) * 0.5, len * 0.5, 0.5, GOLD)
		rune.light((a + b) * 0.5 + Vector3(0, 0.9, 0), GOLD, 5.0, len * 0.6 + 3.0, 0.4 + gap * j)
	if pts.size() >= 3:
		var mid := (_v3(pts[0]) + _v3(pts[1]) + _v3(pts[2])) / 3.0
		var rr := minf(maxf(maxf(mid.distance_to(_v3(pts[0])), mid.distance_to(_v3(pts[1]))), mid.distance_to(_v3(pts[2]))), 5.0)
		rune.boom.shell(mid, rr * 0.7, Color(1.0, 0.74, 0.4), 0.42, 0.12, 0.9, 0.7, 1.7, 0.9, 0.3, Vector3.ZERO, 0.0, gap * 3.0)
		for i in 9 if quality > 0 else 3:
			var o := _flat()
			rune.boom.chunk(mid + o * rr * _r(0.1, 0.8), o * _r(0.5, 2.5) + Vector3(0, _r(3.0, 7.0), 0), _r(0.08, 0.26), _r(1.2, 2.0), GOLD, 0.8, gap * 3.0)
		rune._shake(0.22)


# ------------------------------------------------------------------ 놓는 순간

func _loose(style: String, at: Vector3, d: Vector3) -> void:
	var again := absf(_now - _fired) < 0.02   # 같은 순간에 나간 둘째 살부터
	_fired = _now
	var sk := str(world.player.look_id()) if world.player.act == Player.Act.SKILL else ""
	var foot := Vector3(at.x, 0, at.z)
	var n := 1.0 if quality > 0 else 0.4
	match style:
		"arrow_whirl":
			evo._dust(foot + d * 0.8, 9, d, 1.3)
			evo._rocks(foot + d, 8, 4.5, GOLD, 0.1, d)
			for i in int(8 * n):
				var o := (d.cross(Vector3.UP) * _r(-1, 1) + Vector3.UP * _r(-1, 1)).normalized()
				rune.fling(at + d * _r(0.2, 1.0) + o * 0.4, d * _r(6.0, 16.0) + o * _r(2.0, 7.0), _r(0.03, 0.06), _r(0.16, 0.36), Color(WIND, 0.7), 2.0, 1.6, 0.07)
			rune.light(at, Color(0.95, 0.88, 0.74), 5.0, 8.0, 0.25)
			rune._shake(0.3)
		"arrow_hawk":
			var far := 28.0
			staff._ray(foot + d * 0.8 + Vector3(0, 0.25, 0), foot + d * far + Vector3(0, 0.4, 0), 0.9, 0.34)
			path.rift(path._line(foot + d * 1.4, foot + d * (far - 3.0), 0.16), 0.3, 0.1, 2.4, EvoFx.GOLD_RIFT)
			for i in 7:
				evo._dust(foot + d * (1.5 + 3.6 * i), 2, d.cross(Vector3.UP) * (1.0 if i % 2 == 0 else -1.0), 1.2)
				evo._rocks(foot + d * (1.5 + 3.6 * i), 2, 4.5, GOLD, 0.5, d)
			for i in int(40 * n):
				var f := _rng.randf()
				rune.fling(at + d * f * far + _flat() * 0.3, _flat() * _r(1.0, 5.0) + d * _r(4.0, 16.0) + Vector3(0, _r(0.0, 5.0), 0), _r(0.03, 0.08), _r(0.2, 0.5), Color(GOLD, 2.2), 7.0, 1.6, 0.09, f * 0.06, 0.0, 0.5)
			rune.light(at + d * 2.0, FIRE_L, 13.0, 12.0, 0.35)
			rune.light(at + d * 12.0, FIRE_L, 10.0, 12.0, 0.35)
			rune._shake(0.6)
		"arrow_skip":
			rune.bolt_node(at + d * 0.5, 1.1)
			rune.ground_forks(foot + d * 0.5, 1.6, 5)
			rune.light(at, RuneFx.BOLT_L, 7.0, 8.0, 0.2, 0.4)
			rune._shake(0.12)
		"arrow_seek":
			if again:
				return
			for i in int(14 * n):
				rune.fling(at, (Vector3.UP * _r(0.7, 1.6) + d * _r(0.1, 0.9) + _flat() * 0.5).normalized() * _r(7.0, 18.0), _r(0.03, 0.07), _r(0.2, 0.45), Color(1.0, 0.6, 0.24, 1.4), 9.0, 1.2, 0.05, 0.0, 0.0, 0.5)
			evo._dust(foot, 4)
			rune.light(at + Vector3(0, 0.8, 0), GOLD, 8.0, 9.0, 0.35)
			rune._shake(0.18)
		"arrow_rapid", "arrow_spear":
			_run = _run + 1 if sk == "sonagi" else 0
			var k := 0.6 + 0.1 * _run + (1.4 if style == "arrow_spear" else 0.0)   # 뒤로 갈수록 세게 밀린다
			for i in int((5 + 2 * _run + (20 if style == "arrow_spear" else 0)) * n):
				var o := d.rotated(Vector3.UP, _r(-0.28, 0.28))
				rune.fling(at + o * 0.5 + Vector3(0, _r(-0.2, 0.2), 0), o * _r(5.0, 14.0) * k + Vector3(0, _r(-1.0, 2.5), 0), _r(0.03, 0.06) * (0.8 + k * 0.4), _r(0.08, 0.22), Color(1.0, 0.54, 0.2, 1.4), 6.0, 2.4, 0.05, 0.0, 0.0, 0.5)
			evo._dust(foot + d * 0.7, 1 if style == "arrow_rapid" else 7, d, 0.6 + 0.4 * k)
			rune.light(at + d * 0.6, FIRE_L, 2.0 + 2.0 * k, 4.0 + 1.5 * k, 0.09)
			if style == "arrow_spear":
				staff._ray(foot + d * 0.8 + Vector3(0, 0.25, 0), foot + d * 15.0 + Vector3(0, 0.4, 0), 0.6, 0.26)
				path.rift(path._line(foot + d * 1.4, foot + d * 13.0, 0.16), 0.24, 0.08, 1.8, EvoFx.GOLD_RIFT)
				evo._rocks(foot + d * 1.5, 7, 4.5, GOLD, 0.4, d)
				rune._shake(0.35)
			else:
				rune._shake(0.03 + 0.012 * _run)
		_:
			if sk == "bitsal":
				if again:
					return
				rune.volume(RuneFx.Vol.BREATH, foot + d * 3.6, d, Vector3(3.2, 1.5, 2.9), 0.55, 2.22, 1.0)
				for i in int(16 * n):   # 다섯 갈래로 밀려 나가는 바람: 흙과 검불이 부채꼴로 쓸린다
					var a := deg_to_rad(12.5) * float(i % 5 - 2) + _r(-0.09, 0.09)
					var o := d.rotated(Vector3.UP, a)
					rune.fling(foot + o * _r(0.6, 2.6) + Vector3(0, _r(0.1, 1.3), 0), o * _r(13.0, 28.0), _r(0.03, 0.07), _r(0.14, 0.34), Color(WIND, _r(0.5, 0.9)), 0.0, 2.0, 0.06, 0.0, 0.1)
				for i in 5:
					var o := d.rotated(Vector3.UP, deg_to_rad(12.5) * float(i - 2))
					evo._dust(foot + o * 1.6, 2, o, 1.3)
					evo._rocks(foot + o * 1.2, 2, 4.0, GOLD, 0.1, o)
				rune.light(at + d, FIRE_L, 6.0, 7.0, 0.18)
				rune._shake(0.25)
				return
			for i in int(5 * n):
				rune.fling(at + d * 0.4, d.rotated(Vector3.UP, _r(-0.4, 0.4)) * _r(5.0, 12.0) + Vector3(0, _r(-0.5, 1.5), 0), _r(0.025, 0.045), _r(0.08, 0.16), Color(1.0, 0.72, 0.38, 1.7), 3.0, 1.6, 0.08)
			if style != "arrow":
				evo._dust(foot + d * 0.8, 3, d)
				rune.light(at + d * 0.6, FIRE_L, 5.0, 6.0, 0.14)
				rune._shake(0.14)


## 맞은 자리.
func _hit(style: String, at: Vector3, d: Vector3) -> void:
	var foot := Vector3(at.x, 0, at.z)
	match style:
		"arrow_whirl":
			evo._dust(foot, 3, d.cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0), 1.1)
			evo._rocks(foot, 3, 4.0, GOLD, 0.1, d)
		"arrow_skip":
			rune.bolt_node(at, 0.8)
			rune.wrap_body(-1, foot, 0.4)
		"arrow_seek":   # 하늘에서 내리꽂힌 별 조각: 작은 틈이 벌어지고 별가루가 튄다
			rune.boom.shell(foot + Vector3(0, 0.2, 0), 1.0, Color(1.0, 0.74, 0.4), 0.3, 0.1, 0.9, 1.3, 1.7, 0.9, 0.15)
			rune.mark("scorch", foot, 0.9, 2.6, Color(1.0, 0.55, 0.16), 1.8)
			path.crack(foot, _flat(), _r(1.0, 1.7), 0.1, 1.8, EvoFx.GOLD_RIFT)
			for i in 9 if quality > 0 else 4:
				rune.fling(foot + Vector3(0, 0.4, 0), _flat() * _r(2.0, 8.0) + Vector3(0, _r(3.0, 9.0), 0), _r(0.03, 0.07), _r(0.25, 0.5), Color(GOLD, 2.2), 15.0, 1.0, 0.08, 0.0, 0.0, 0.4)
			rune.light(foot + Vector3(0, 1.0, 0), GOLD, 7.0, 5.5, 0.25)
			rune._shake(0.12)
		"arrow_hawk", "arrow_spear":
			rune.boom.shell(foot + Vector3(0, 0.2, 0), 1.3, FIRE, 0.3, 0.1, 1.0, 1.4, 1.6, 0.9, 0.3, d, 0.6)
			evo._rocks(foot, 4, 5.0, FIRE, 0.7, d)
			rune.burn_bodies(foot, 0.8, 0.9)
		_:
			if style == "arrow_rapid":   # 뒤로 갈수록 맞은 자리가 크게 터진다
				rune.boom.shell(at - Vector3(0, 0.35, 0), 0.3 + 0.09 * _run, FIRE, 0.2, 0.06, 0.9, 1.0, 1.7, 0.9, 0.2, d, 0.5)
				if _run >= 4:
					evo._rocks(foot, 1, 4.0, FIRE, 0.7, d)
			for i in 7 if quality > 0 else 3:
				rune.fling(at, (d * _r(-0.3, 1.0) + _flat() * 0.7 + Vector3(0, _r(0.0, 0.9), 0)).normalized() * _r(4.0, 11.0), _r(0.03, 0.06), _r(0.12, 0.28), Color(1.0, 0.52, 0.18, 1.3), 13.0, 1.4, 0.045, 0.0, 0.0, 0.5)
			rune.light(at, FIRE_L, 2.6, 3.0, 0.1)


## 검풍 일섬: 칼이 그은 자리에서 불벽이 떨어져 나가 달린다.
func _swing(style: String, at: Vector3, dir: Vector2) -> void:
	var big := style == "crescent_big"
	var s := -1.0 if style == "crescent_r" else 1.0
	var h := at + Vector3(0, 1.0, 0)
	var d := _v3(dir).normalized()
	rune.boom.arc(h, dir, 4.8 if big else 3.6, 1.4, deg_to_rad(170.0) * s, FIRE, 0.07, 0.32, 1.25 if big else 1.0, 0.5, -1.2 if big else 0.2 * s)
	evo._rocks(at + d, 7 if big else 3, 4.5, FIRE, 0.7, d)
	evo._dust(at + d, 4 if big else 2, d)
	rune.light(h + d, FIRE_L, 11.0 if big else 6.5, 9.0, 0.28)
	rune._shake(0.35 if big else 0.16)


## 잿불 난무: 때릴수록 뜨거워진다 — 좌우로 번갈아 기운 불칼 넷(뒤로 갈수록 희고 큼), 다섯째는 둘레를 통째로 휩쓴다.
func _flurry(e: Dictionary) -> void:
	var strikes: Array = (world.player.skills.get(e["key"], {}) as Dictionary).get("strikes", [{}])
	var i := int(e["i"])
	var p: Dictionary = strikes[clampi(i, 0, strikes.size() - 1)]
	var at := _v3(e["pos"])
	var dir: Vector2 = e["dir"]
	var d := _v3(dir).normalized()
	var hit := int(e["hits"]) > 0
	var n := 1.0 if quality > 0 else 0.35
	if i < 4:
		var s := 1.0 if i % 2 == 0 else -1.0
		var heat := float(i) / 3.0
		var c := Color(1.0, 0.42 + 0.26 * heat, 0.13 + 0.3 * heat)
		var reach := float(p.get("length", 3.2))
		rune.boom.arc(at + Vector3(0, 1.15, 0), dir, reach + 0.5, 1.2, deg_to_rad(float(p.get("angle", 150.0))) * s, c, 0.05, 0.22, 0.95 + 0.25 * heat, 0.42 + 0.14 * heat, (0.75 - 0.25 * heat) * s)
		var side := d.cross(Vector3.UP) * s
		for k in int((14 + 5 * i) * n):   # 칼이 지나간 쪽으로 쓸려 나가는 불똥
			var o := (d * _r(0.3, 1.0) + side * _r(-0.3, 1.0)).normalized()
			rune.fling(at + o * _r(0.8, reach) + Vector3(0, _r(0.4, 1.5), 0), o * _r(4.0, 11.0) + side * _r(2.0, 7.0) + Vector3(0, _r(-1.0, 3.0), 0), _r(0.03, 0.07), _r(0.16, 0.4), Color(c, 2.0), 9.0, 1.2, 0.09, 0.0, 0.0, 0.6)
		if hit:
			evo._rocks(at + d * 1.8, 2, 4.0, FIRE, 0.7, d)
			rune.burn_bodies(at + d * 1.8, 1.2, 0.5)
		rune.light(at + d * 1.4 + Vector3(0, 1.2, 0), FIRE_L, 4.0 + 1.5 * i, 7.0, 0.16)
		rune._shake(0.12 + 0.03 * i if hit else 0.05)
		return
	var r := float(p.get("radius", 3.4))
	var c5 := at + d * float(p.get("at", 1.0))
	for k in 3:   # 저마다 높이·크기·기울기가 다른 불칼 셋이 뒤따라 돌아 하나의 소용돌이가 된다
		rune.boom.arc(c5 + Vector3(0, 0.6 + 0.45 * k, 0), dir.rotated(TAU * k / 3.0), r * (1.1 - 0.14 * k), 0.9, deg_to_rad(190.0), Color(1.0, 0.56 + 0.05 * k, 0.24), 0.13, 0.32, 1.15, 0.7, 0.5 - 0.35 * k, 0.03 * k)
	rune.volume(RuneFx.Vol.TORNADO, c5, Vector3.RIGHT, Vector3(r * 0.8, 2.6, r * 0.8), 0.6, 1.0, 1.0)
	rune.boom.shell(c5, r * 0.45, FIRE, 0.36, 0.1, 0.8, 0.8, 1.6, 0.8, 0.5)
	rune.mark("scorch", c5, r * 1.05, 4.0, Color(1.0, 0.34, 0.06), 2.0)
	for k in 9:
		var o := PathFx._flat_at(TAU * k / 9.0 + _r(-0.2, 0.2))
		evo._dust(c5 + o * r * 0.7, 1, o, 1.3)
		evo._rocks(c5 + o * r * 0.6, 2, 5.0, FIRE, 0.7, o)
	for k in int(60 * n):
		var o := _flat()
		rune.fling(c5 + o * _r(0.8, r) + Vector3(0, _r(0.2, 1.4), 0), o.cross(Vector3.DOWN) * _r(5.0, 12.0) + o * _r(2.0, 7.0) + Vector3(0, _r(0.0, 6.0), 0), _r(0.04, 0.09), _r(0.25, 0.6), Color(1.0, 0.58, 0.2, 2.1), 11.0, 1.2, 0.1, 0.0, 0.0, 0.5)
	if hit:
		rune.burn_bodies(c5, r, 1.2)
	rune.light(c5 + Vector3(0, 1.4, 0), FIRE_L, 13.0, r * 2.8, 0.42)
	rune._shake(0.5 if hit else 0.25)


## 서리: 땅에서 결정이 바깥으로 기울어 솟고, 사이로 서릿발이 깔린다.
func _frost(at: Vector3, r: float, k: float) -> void:
	for i in int(13 * k) if quality > 0 else 6:
		var o := PathFx._flat_at(TAU * i / (13.0 * k) + _r(-0.2, 0.2))
		var f := _r(0.25, 0.95)
		rune.ice(at + o * r * f, _r(1.1, 2.3) * (1.15 - 0.5 * f) * sqrt(k), o * _r(0.35, 0.8), 0.08 * f + _r(0.0, 0.03), _r(0.9, 1.5))
	rune.ice(at, 2.4 * sqrt(k), _flat() * 0.1, 0.0, 1.3)
	evo._dust(at, 5, Vector3.ZERO, 1.3)
	for i in int(30 * k) if quality > 0 else 10:
		var o := _flat()
		rune.fling(at + o * r * 0.3 + Vector3(0, 0.4, 0), o * _r(4.0, 13.0) + Vector3(0, _r(1.0, 7.0), 0), _r(0.025, 0.07), _r(0.25, 0.6), Color(0.7, 0.88, 1.0, 1.7), 11.0, 1.8, 0.08)
	rune.light(at + Vector3(0, 1.5, 0), StaffFx.ICE_L, 10.0 * k, r * 2.4 + 3.0, 0.5, 0.1)
	rune._shake(0.3 * k)


# ------------------------------------------------------------------ 바람 묶는 진

func _rope(parent: Node3D, pts: PackedVector3Array, w: float) -> void:
	for i in pts.size() - 1:
		evo._bar(evo._part(parent, evo._cord, evo._rope), pts[i], pts[i + 1], w)


## 덫이 채임: 땅에 감겨 있던 줄이 튀어 올라 저마다 한 몸씩 감는다.
func _snap(e: Dictionary) -> void:
	var at := _v3(e["pos"])
	var r := float(e["r"])
	evo._knot_snap(at, r)
	rune.boom.shell(at, r * 0.42, Color(1.0, 0.72, 0.36), 0.32, 0.1, 1.0, 1.9, 1.7, 0.8, 0.2)
	path.shatter(at, r * 0.6, 4, 0.12, 2.4, EvoFx.GOLD_RIFT, _r(0.0, TAU))
	for id: int in e.get("held", []):
		var en := world.enemy_by_id(id)
		if en == null:
			continue
		var n := Node3D.new()
		add_child(n)
		n.position = _v3(en.pos)
		var w := en.radius * 1.05 + 0.02
		var coil := PackedVector3Array()
		for i in 27:   # 발목에서 가슴까지 감아 오른 밧줄
			var f := float(i) / 26.0
			var o := PathFx._flat_at(TAU * 2.6 * f)
			coil.append(o * w * (1.15 - 0.3 * f + 0.05 * sin(f * 21.0)) + Vector3(0, 0.12 + 1.05 * f, 0))
		_rope(n, coil, 0.04)
		var peg := at - n.position
		var lash := PackedVector3Array()
		for i in 7:   # 덫에서 몸까지 팽팽한 줄
			var f := float(i) / 6.0
			lash.append(peg.lerp(coil[0], f) + Vector3(0, 0.06 + 0.12 * sin(PI * f), 0))
		_rope(n, lash, 0.045)
		_binds.append({"n": n, "id": id, "t": 0.0, "home": n.position})


func _tick_binds(dt: float) -> void:
	for b: Dictionary in _binds.duplicate():
		var en := world.enemy_by_id(int(b["id"]))
		var n := b["n"] as Node3D
		b["t"] = float(b["t"]) + dt
		if en == null or en.state == Enemy.State.DEAD or en.root_t <= 0.0 or n.position.distance_to(_v3(en.pos)) > 1.2:
			for i in 8:   # 끊어져 튀는 줄 토막
				rune.boom.chunk(n.position + Vector3(0, _r(0.2, 1.1), 0), _flat() * _r(1.5, 4.0) + Vector3(0, _r(1.0, 4.0), 0), _r(0.04, 0.08), 0.7, GOLD, 0.0)
			n.queue_free()
			_binds.erase(b)
			continue
		var g := smoothstep(0.0, 0.1, float(b["t"]))
		var tug := 0.05 * exp(-fposmod(float(b["t"]), 0.5) * 9.0)
		n.position = (b["home"] as Vector3) + Vector3(sin(_now * 61.0), 0, cos(_now * 53.0)) * tug
		n.scale = Vector3(1.0, maxf(g, 0.05), 1.0)


# ------------------------------------------------------------------ 장판

func _on(z: Dictionary) -> Dictionary:
	var at := _v3(z["pos"])
	var r := float(z["r"])
	var time := float(z["time"])
	var n := Node3D.new()
	add_child(n)
	n.position = at
	var kind := "frost" if str(z.get("glyph", "")) == "frost" else str(z["kind"])
	var rec := {"kind": kind, "n": n, "at": at, "r": r, "t": 0.0, "acc": 0.0, "acc2": 0.0, "light": -1, "vol": -1, "down": false}
	match kind:
		"flare":
			rune.arrow_fall(at, Vector3(7.0, -52.0, 5.0), 3.3, 0.09, time, Color(1.0, 0.5, 0.16), 1.3, true)
			for k in 11:   # 불빛이 닿는 끝: 튀어 나간 숯이 거기서 탄다
				var c := evo._part(n, form._ember, evo._star_mat)
				c.position = PathFx._flat_at(TAU * k / 11.0 + _r(-0.12, 0.12)) * r * _r(0.92, 1.0) + Vector3(0, 0.06, 0)
				c.scale = Vector3.ONE * _r(0.1, 0.2)
				c.visible = false
		"trap":
			var pm := PlaneMesh.new()
			pm.size = Vector2.ONE * r * 2.3
			var mk := form._mesh(n, pm, _hunt, -18.0)
			mk.position.y = 0.05
			var coil := PackedVector3Array()
			for i in 34:   # 땅에 감겨 누운 줄
				var f := float(i) / 33.0
				coil.append(PathFx._flat_at(TAU * 2.7 * f) * lerpf(0.2, r * 0.6, f) * (1.0 + 0.24 * sin(f * 23.0 + 1.0)) + PathFx._flat_at(f * 9.0) * 0.16 + Vector3(0, 0.05 + 0.05 * absf(sin(f * 31.0)), 0))
			var spool := Node3D.new()
			n.add_child(spool)
			_rope(spool, coil, 0.042)
			rec["spool"] = spool
			form._shaft(at, Vector3(_r(-0.3, 0.3), 1, _r(0.1, 0.4)), 1.55, time)
			rec["light"] = rune.light(at + Vector3(0, 0.9, 0), FIRE_L, 2.4, r * 1.8, 99.0, 0.3)
			evo._dust(at, 4)
			evo._rocks(at, 5, 3.0, GOLD, 0.3)
		"star_river":   # 별이 지나간 길: 떨어져 박힌 달군 별 조각들
			for k in 5:
				var c := evo._part(n, form._ember, evo._star_mat)
				c.position = _flat() * r * _r(0.15, 0.95) + Vector3(0, 0.04, 0)
				c.scale = Vector3.ONE * _r(0.09, 0.24)
				c.rotation = Vector3(_r(0, 3), _r(0, 3), 0)
			path.crack(at, _flat(), r * _r(0.9, 1.3), 0.12, time, EvoFx.GOLD_RIFT)
			rec["light"] = rune.light(at + Vector3(0, 0.8, 0), GOLD, 2.6, r * 2.4, 99.0, 0.2)
		"frost":
			var turn := _rng.randf() * TAU   # 룬 꼴로 얼어붙는다: 휘어 드는 세 갈래를 따라 얼음이 돋는다
			for arm in 3:
				for j in 9 if quality > 0 else 4:
					var f := (j + 0.5) / (9.0 if quality > 0 else 4.0)
					var o := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * arm / 3.0 + 1.5 * f) * r * lerpf(0.2, 0.86, f)
					rune.ice(at + o, r * _r(0.14, 0.2) * (1.25 - 0.7 * f), o.normalized() * 0.5 + _flat() * 0.25, 0.05 + 0.16 * f, time - _r(0.0, 0.5), false)
			for i in 34 if quality > 0 else 12:
				rune.ice(at + _flat() * r * sqrt(_r(0.08, 1.0)), _r(0.16, 0.42), _flat() * _r(0.2, 1.0), _r(0.05, 0.3), time - _r(0.0, 0.8), false)
			rec["light"] = rune.light(at + Vector3(0, 1.0, 0), StaffFx.ICE_L, 3.4, r * 2.0, 99.0, 0.1)
	return rec


func _tick(rec: Dictionary, z: Dictionary, dt: float) -> void:
	rec["t"] = float(rec["t"]) + dt
	rec["acc"] = float(rec["acc"]) + dt
	rec["acc2"] = float(rec["acc2"]) + dt
	var t := float(rec["t"])
	var at: Vector3 = rec["at"]
	var r := float(rec["r"])
	var thin := 1.0 if quality > 0 else 4.0
	match str(rec["kind"]):
		"flare":
			if t < 0.09:
				return
			if not bool(rec["down"]):
				rec["down"] = true
				rune.boom.burst(at, 2.0, FIRE, 1.1)
				path.shatter(at, r * 0.65, 5, 0.15, float(z["time"]), Color(1.0, 0.42, 0.1), _r(0.0, TAU))
				for c: Node in (rec["n"] as Node3D).get_children():
					(c as Node3D).visible = true
					rune.fling(at + Vector3(0, 0.6, 0), ((c as Node3D).position - Vector3(0, 0.6, 0)) / 0.3 + Vector3(0, 2.4, 0), 0.1, 0.3, Color(1.0, 0.56, 0.18, 2.2), 14.0, 0.0, 0.08)
				rec["vol"] = rune.volume(RuneFx.Vol.GROUND, at, Vector3.RIGHT, Vector3(1.05, 2.5, 1.05), 1.0, 1.0, 1.0, 0.0, 0.0, true)
				if int(rec["vol"]) < 0:
					(rec["n"] as Node3D).add_child(FireFx.flame(Vector3.ZERO, 0.6, 2.2, "ember", "bonfire", true))
				rec["light"] = rune.light(at + Vector3(0, 2.6, 0), FIRE_L, 11.0, r * 2.1, 99.0, 0.25)
				rune.burn_bodies(at, 2.2, 1.0)
				rune._shake(0.4)
			while float(rec["acc"]) > 0.016 * thin:   # 높이 솟는 불티: 멀리서도 보이는 신호
				rec["acc"] = float(rec["acc"]) - 0.016 * thin
				rune.fling(at + _flat() * 0.4 + Vector3(0, _r(0.4, 1.6), 0), _flat() * _r(0.2, 1.1) + Vector3(0, _r(3.0, 7.5), 0), _r(0.03, 0.07), _r(0.6, 1.3), Color(1.0, 0.56, 0.18, 2.1), -1.0, 0.5, 0.06, 0.0, 0.5, 0.5)
		"trap":
			var sp := rec["spool"] as Node3D
			sp.scale = Vector3.ONE * smoothstep(0.0, 0.16, t)
			sp.rotation.y = -0.6 * (1.0 - smoothstep(0.0, 0.3, t))
			while float(rec["acc"]) > 0.03 * thin:   # 줄 위를 낮게 도는 바람
				rec["acc"] = float(rec["acc"]) - 0.03 * thin
				var o := _flat()
				rune.fling(at + o * r * _r(0.2, 0.8) + Vector3(0, _r(0.05, 0.3), 0), o.cross(Vector3.UP) * _r(3.0, 5.5) - o, _r(0.02, 0.045), _r(0.18, 0.4), Color(WIND, 0.6), 0.0, 0.6, 0.07, 0.0, 0.1)
		"bolt_line":
			if float(rec["acc2"]) > 0.09 * thin:
				rec["acc2"] = _r(-0.08, 0.0)
				var a := at + _flat() * _r(0.2, 0.9) + Vector3(0, 0.08, 0)
				rune._one_bolt(a, at + _flat() * _r(0.6, 1.2) + Vector3(0, 0.1, 0), _r(0.2, 0.34), 1.4, _r(1, 90), 0.0, _r(0.1, 0.2), 0.02, Color(RuneFx.BOLT, 0.9))
				if _rng.randf() < 0.3:
					rune.fling(a, _flat() * _r(1.0, 3.0) + Vector3(0, _r(1.0, 4.0), 0), 0.035, _r(0.2, 0.4), Color(0.55, 0.75, 1.0, 2.0), 12.0, 1.0, 0.05)
		"star_river":   # 조각에서 피어 길을 따라 낮게 흐르는 불티
			while float(rec["acc"]) > 0.045 * thin:
				rec["acc"] = float(rec["acc"]) - 0.045 * thin
				rune.fling(at + _flat() * r * sqrt(_rng.randf()) + Vector3(0, 0.06, 0), _flat() * _r(0.2, 0.7) + Vector3(0, _r(0.5, 1.7), 0), _r(0.025, 0.055), _r(0.5, 1.1), Color(1.0, 0.66, 0.28, 1.6), -0.4, 0.5, 0.05, 0.0, 0.5, 0.5)
		"frost":
			while float(rec["acc"]) > 0.05 * thin:   # 땅에 붙어 흐르는 냉기
				rec["acc"] = float(rec["acc"]) - 0.05 * thin
				var o := _flat() * r * sqrt(_rng.randf())
				rune.fling(at + o + Vector3(0, _r(0.2, 1.0), 0), _flat() * 0.5 + Vector3(0, _r(-0.6, 0.2), 0), _r(0.02, 0.04), _r(0.5, 1.0), Color(0.7, 0.88, 1.0, 1.3), 0.2, 0.4, 0.05, 0.0, 0.5)
			if float(rec["acc2"]) > 0.3:
				rec["acc2"] = 0.0
				evo._dust(at + _flat() * r * 0.7, 1, Vector3.ZERO, 0.5)


func _off(rec: Dictionary) -> void:
	(rec["n"] as Node3D).queue_free()
	staff._light_out(int(rec["light"]), 0.3)
	rune._vol_end(int(rec["vol"]), 0.6)


# ------------------------------------------------------------------ 날아가는 것

func _mat(style: String) -> ShaderMaterial:
	if not _mats.has(style):
		var m := ShaderMaterial.new()
		m.shader = ARROW
		var c: Color = SHOT[style][2]
		m.set_shader_parameter(&"glow", Vector3(c.r, c.g, c.b))
		m.set_shader_parameter(&"hot", c.a * 0.7)
		_mats[style] = m
	return _mats[style]


func _new_shot(style: String, pr: Dictionary, at: Vector3, d: Vector3) -> Dictionary:
	var rec := {"style": style, "n": null, "last": at, "t": 0.0, "acc": 0.0, "acc2": 0.0, "light": -1, "vol": -1, "off": Vector3.ZERO, "held": false}
	if style.begins_with("crescent"):
		var hw := float(pr["width"]) * 0.5
		var big := style == "crescent_big"
		rec["half"] = Vector3(2.2 if big else 1.6, 2.5 if big else 1.6, hw * 1.12)
		rec["vol"] = rune.volume(RuneFx.Vol.WALL, at, d, rec["half"], 1.0, 1.0, 0.8, 0.0, 0.0, true)
		rec["light"] = rune.light(at + Vector3(0, 1.3, 0), FIRE_L, 8.0 if big else 5.0, 6.0 + hw, 99.0, 0.3)
		return rec
	var n := form._mesh(self, _arrow, _mat(style), 0.0)
	n.scale = Vector3.ONE * float(SHOT[style][0])
	rec["n"] = n
	rec["off"] = olds._launch_off(pr)
	if style == "arrow_whirl":
		rec["vol"] = rune.volume(RuneFx.Vol.BREATH, at, -d, Vector3(2.6, 2.7, 2.0), 1.0, 2.22, 1.0, 0.0, 0.0, true)
		rec["light"] = rune.light(at, Color(0.95, 0.88, 0.72), 4.0, 7.0, 99.0, 0.1)
	elif style in ["arrow_skip", "arrow_hawk", "arrow_spear"]:
		rec["light"] = rune.light(at, RuneFx.BOLT_L if style == "arrow_skip" else FIRE_L, 6.0, 7.0, 99.0, 0.3)
	return rec


func _tick_shots(dt: float) -> void:
	var seen := {}
	for s: Dictionary in _spins.values():
		s["seen"] = false
	for pr: Dictionary in world.combat.projectiles:
		var style := str(pr["style"])
		if style == "spin_blade" and not (shield != null and (shield.takes(pr) or AxeFx.SKILLS.has(shield._skill(pr.get("key", &""))))) and FormFx.form_of(world, pr.get("key", &"")) != "ricochet":
			_tick_spin(pr, dt)
		if not takes(style):
			continue
		var id := int(pr["id"])
		seen[id] = true
		var d := _v3(pr["dir"]).normalized()
		var cut := style.begins_with("crescent")
		var at := _v3(pr["pos"], 0.0 if cut else 1.25)
		if not _shots.has(id):
			_shots[id] = _new_shot(style, pr, at, d)
		var rec: Dictionary = _shots[id]
		rec["t"] = float(rec["t"]) + dt
		rec["acc"] = float(rec["acc"]) + dt
		rec["acc2"] = float(rec["acc2"]) + dt
		if cut:
			_run_cut(rec, at, d)
			continue
		var off: Vector3 = rec["off"]
		if off != Vector3.ZERO:
			at += off * (1.0 - smoothstep(0.0, ClassFx.LAUNCH_BLEND, (pr["from"] as Vector2).distance_to(pr["pos"])))
		if style == "arrow_seek":
			at.y += olds._seek_lift(pr)
		var n := rec["n"] as MeshInstance3D
		var last: Vector3 = rec["last"]
		var go := at - last if at.distance_to(last) > 0.02 else d
		var x := go.normalized()
		var s := float(SHOT[style][0])
		var zv := x.cross(Vector3.UP).normalized() if absf(x.y) < 0.99 else Vector3.RIGHT
		n.global_transform = Transform3D(Basis(x * s, zv.cross(x) * s, zv * s), at + x * s * 0.4)
		if int(rec["light"]) >= 0:
			rune._lights[int(rec["light"])].position = at + Vector3(0, 0.5, 0)
		var held := float(pr.get("hold_t", 0.0)) > 0.0
		if style == "arrow_whirl":
			_run_whirl(rec, pr, at, d, held, dt)
		if not held:
			_streak(style, last, at, x)
		rec["last"] = at
	for id: int in _shots.keys():
		if not seen.has(id):
			_drop(_shots[id])
			_shots.erase(id)
	for id: int in _spins.keys():
		if not bool(_spins[id]["seen"]):
			_spin_out(id)


func _drop(rec: Dictionary) -> void:
	if rec["n"] != null:
		(rec["n"] as Node3D).queue_free()
	staff._light_out(int(rec["light"]), 0.15)
	rune._vol_end(int(rec["vol"]), 0.3)


## 살 뒤에 끌리는 빛: 이어진 띠가 아니라 찢겨 흩어지는 짧은 불살.
func _streak(style: String, a: Vector3, b: Vector3, x: Vector3) -> void:
	var len := a.distance_to(b)
	if len < 0.05:
		return
	var c: Color = SHOT[style][2]
	var w := float(SHOT[style][1])
	rune.fling(b, x * minf(len / 0.034, 60.0), w * 1.4, 0.07, c, 0.0, 0.0, 0.045)
	for i in clampi(int(len / 0.45), 1, 5) if quality > 0 else 1:
		var p := a.lerp(b, _rng.randf())
		rune.fling(p + _flat() * w * 0.6, x * _r(3.0, 9.0) + _flat() * 0.5 + Vector3(0, _r(-0.4, 0.5), 0), w * _r(0.4, 0.8), _r(0.1, 0.24), Color(c.r, c.g, c.b, c.a * 0.8), 1.0, 1.6, 0.08, 0.0, 0.1, 0.5)
	match style:
		"arrow_seek":   # 별가루가 떨어진다
			for i in 2 if quality > 0 else 1:
				rune.fling(a.lerp(b, _rng.randf()), _flat() * _r(0.1, 0.9) + Vector3(0, _r(-0.5, 0.3), 0), _r(0.025, 0.055), _r(0.25, 0.55), Color(GOLD, 2.0), 2.5, 0.8, 0.04, 0.0, 0.2)
		"arrow_skip":
			rune._one_bolt(b + x * 0.4, b - x * _r(1.4, 2.6), 0.36, 1.5, _r(1, 90), 0.0, 0.09, 0.0, Color(RuneFx.BOLT, 1.3))
			rune._one_bolt(b, Vector3(b.x, 0.05, b.z) + _flat() * _r(0.2, 0.9), 0.22, 1.6, _r(1, 90), 0.0, 0.1, 0.0, Color(RuneFx.BOLT, 0.8))


## 폭풍을 꿰는 살: 살 뒤로 땅을 훑으며 벌어지는 흙 회오리. 끝에 닿으면 곧추서서 머문다.
func _run_whirl(rec: Dictionary, pr: Dictionary, at: Vector3, d: Vector3, held: bool, dt: float) -> void:
	var foot := Vector3(at.x, 0, at.z)
	var side := d.cross(Vector3.UP)
	if held and not bool(rec["held"]):
		rec["held"] = true
		rune._vol_end(int(rec["vol"]), 0.25)
		rec["vol"] = rune.volume(RuneFx.Vol.TORNADO, foot, d, Vector3(2.3, 4.2, 2.3), 1.0, 2.22, 1.0, 0.0, 0.0, true)
		(rec["n"] as Node3D).visible = false
		evo._dust(foot, 7, Vector3.ZERO, 1.4)
		rune._shake(0.3)
	if held:
		while float(rec["acc"]) > 0.018:
			rec["acc"] = float(rec["acc"]) - 0.018
			var o := _flat()
			var y := _rng.randf()
			var rr := lerpf(0.5, 1.9, y * y)
			if _rng.randf() < 0.55:
				rune.boom.chunk(foot + o * rr + Vector3(0, y * 2.6, 0), o.cross(Vector3.UP) * _r(6.0, 10.0) + Vector3(0, _r(1.0, 5.0), 0), _r(0.05, 0.14), _r(0.4, 0.8), GOLD, 0.05)
			else:
				rune.fling(foot + o * rr + Vector3(0, 0.1 + y * 3.0, 0), o.cross(Vector3.UP) * _r(8.0, 13.0) + Vector3(0, _r(0.5, 2.5), 0) - o * 2.0, _r(0.03, 0.06), _r(0.14, 0.3), Color(WIND, 0.6), 0.0, 0.4, 0.06, 0.0, 0.1)
		return
	rune.vol_move(int(rec["vol"]), foot - d * 2.2, -d)
	while float(rec["acc"]) > 0.016:
		rec["acc"] = float(rec["acc"]) - 0.016
		var back := _r(0.0, 4.0)
		var a := _rng.randf() * TAU
		var rr := 0.25 + 0.42 * back
		var o := side * cos(a) + Vector3.UP * sin(a)
		var p := foot - d * back + Vector3(0, 1.15, 0) + o * rr
		p.y = maxf(p.y, 0.05)
		rune.fling(p, o.cross(d) * _r(8.0, 13.0) + d * _r(5.0, 12.0) + o * 1.5, _r(0.03, 0.06), _r(0.12, 0.28), Color(WIND, 0.6), 0.0, 0.6, 0.06, 0.0, 0.1)
	if float(rec["acc2"]) > 0.03:
		rec["acc2"] = 0.0
		for k in 2:
			evo._dust(foot - d * _r(0.4, 2.2), 1, side * (1.0 if k == 0 else -1.0), 1.5)
		evo._rocks(foot - d * 0.5, 2, 3.6, GOLD, 0.05, side * _r(-1.0, 1.0))


## 검풍: 칼에서 떨어져 나온 불벽이 활꼴로 달리며 땅을 그을린다.
func _run_cut(rec: Dictionary, at: Vector3, d: Vector3) -> void:
	var half: Vector3 = rec["half"]
	rune.vol_move(int(rec["vol"]), at - d * half.x * 0.5, d)
	if int(rec["light"]) >= 0:
		rune._lights[int(rec["light"])].position = at + Vector3(0, 1.3, 0)
	var side := d.cross(Vector3.UP)
	while float(rec["acc"]) > 0.008:
		rec["acc"] = float(rec["acc"]) - 0.008
		var x := _r(-1.0, 1.0)
		rune.fling(at + side * x * half.z * 0.9 - d * half.x * x * x * 0.7 + Vector3(0, _r(0.0, 0.9), 0), d * _r(5.0, 14.0) + Vector3(0, _r(0.5, 4.0), 0), _r(0.04, 0.1), _r(0.16, 0.36), Color(1.0, 0.54, 0.17, 2.0), 5.0, 1.0, 0.1, 0.0, 0.05, 0.6)
	if float(rec["acc2"]) > 0.09:
		rec["acc2"] = 0.0
		rune.mark("scorch", at, half.z * 0.75, 1.8, Color(1.0, 0.32, 0.06), 1.8)
		evo._rocks(at, 1, 3.0, FIRE, 0.7, d)


# ------------------------------------------------------------------ 매 프레임

func render(dt: float) -> void:
	_now += dt
	if world.combat == null or player_view == null:
		return
	_tick_shots(dt)
	_tick_binds(dt)
	var seen := {}
	for z: Dictionary in world.combat.zones:
		if not owns(z) or (bolt_fx != null and bolt_fx.owns(z)):
			continue
		var id := int(z["id"])
		seen[id] = true
		if not _zones.has(id):
			_zones[id] = _on(z)
		_tick(_zones[id], z, dt)
	for id: int in _zones.keys():
		if not seen.has(id):
			_off(_zones[id])
			_zones.erase(id)


func clear_all() -> void:
	for id: int in _zones.keys():
		_off(_zones[id])
	_zones.clear()
	for id: int in _shots.keys():
		_drop(_shots[id])
	_shots.clear()
	for id: int in _spins.keys():
		_spin_out(id)
	for b: Dictionary in _binds:
		(b["n"] as Node3D).queue_free()
	_binds.clear()
