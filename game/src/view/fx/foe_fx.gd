class_name FoeFx
extends Node3D
## 적이 맞고 죽는 이펙트 — 몸의 재질마다 다르게. 시트 13 「이펙트」의 맞음 다섯 줄·쓰러짐 네 줄.
## 지금까지는 누구를 베어도 같은 주황 불꽃이 튀고, 누구든 같은 재로 부서졌다. 타격 빛(VfxKit)은 '내가 때렸다'를 말하고,
## 여기서 튀는 조각은 '무엇을 때렸나'를 말한다: 마른 몸은 껍질과 재, 돌 몸은 돌덩이와 불티, 결정은 맑은 조각, 기계는 쇠판과 번개 불티,
## 그늘진 몸은 튀었다가 몸으로 되돌아가는 어둠. 피는 그리지 않는다.
## 쓰러지면 몸에 묶여 있던 룬 빛이 풀려나 나에게 온다(경험치·빛 조각이 어디서 오는지 화면이 말해 준다).
##
## 무게: 조각은 모양 셋을 묶음 하나씩(그리기 최대 3번), 빛 조각은 묶음 하나, 눕는 그림자는 넷까지. 쉬는 동안은 그리지도 세지도 않는다.

const CHUNK_SHADER: Shader = preload("res://src/view/shaders/foe_chunk.gdshader")
const MOTE_SHADER: Shader = preload("res://src/view/shaders/fx_streak.gdshader")
const N_CHUNK := 84        ## 모양마다 한꺼번에 떠 있는 조각 수
const N_MOTE := 96
const N_SHADE := 4
const GRAV := 21.0
const RUNE_GOLD := Color(1.0, 0.72, 0.34)
const TWIST := Color(0.6, 0.36, 0.86)
const ICE := Color(0.62, 0.86, 1.0)

enum Shape { ROCK, SHARD, PLATE }

## 재질: shape 조각 모양 · col 조각 색 둘(사이에서 고름) · glow 조각이 내는 빛 · gloss 매끈함 · hit·die 조각 수 · size 조각 크기(m)
##   dust 먼지 짙기 · hold 굳은 채 버티는 초 · fall 부서지는 초 · body·ember·gloss·cell·circuit·melt = 굳은 몸(ash_dissolve)
const MATS := {
	"husk": {"shape": Shape.ROCK, "col": [Color(0.30, 0.27, 0.24), Color(0.16, 0.15, 0.14)], "glow": Color(0.9, 0.3, 0.06),
		"gloss": 0.0, "hit": 5, "die": 14, "size": [0.03, 0.075], "dust": 0.3, "hold": 0.35, "fall": 1.1},
	"flesh": {"shape": Shape.PLATE, "col": [Color(0.24, 0.17, 0.12), Color(0.13, 0.11, 0.1)], "glow": Color(0, 0, 0),
		"gloss": 0.0, "hit": 3, "die": 9, "size": [0.035, 0.08], "dust": 0.22, "hold": 0.35, "fall": 1.0},
	"stone": {"shape": Shape.ROCK, "col": [Color(0.42, 0.40, 0.37), Color(0.25, 0.24, 0.23)], "glow": Color(0, 0, 0),
		"gloss": 0.05, "hit": 6, "die": 26, "size": [0.05, 0.17], "dust": 0.42, "hold": 0.45, "fall": 0.7,
		"body": Color(0.26, 0.25, 0.235), "ember": Color(1.0, 0.72, 0.38), "cell": 5.0},
	"crystal": {"shape": Shape.SHARD, "col": [Color(0.16, 0.34, 0.42), Color(0.3, 0.52, 0.62)], "glow": Color(0.35, 0.75, 1.0),
		"gloss": 1.0, "hit": 8, "die": 40, "size": [0.05, 0.16], "dust": 0.0, "hold": 0.26, "fall": 0.24,
		"body": Color(0.07, 0.16, 0.2), "ember": Color(0.45, 0.85, 1.0), "cell": 7.0, "body_gloss": 1.0},
	"wood": {"shape": Shape.PLATE, "col": [Color(0.46, 0.34, 0.2), Color(0.3, 0.21, 0.13)], "glow": Color(0, 0, 0),
		"gloss": 0.0, "hit": 6, "die": 20, "size": [0.04, 0.12], "dust": 0.16, "hold": 0.2, "fall": 0.6, "cell": 6.0},
	"machine": {"shape": Shape.PLATE, "col": [Color(0.2, 0.2, 0.21), Color(0.36, 0.32, 0.24)], "glow": Color(0.16, 0.14, 0.24),
		"gloss": 0.6, "hit": 4, "die": 20, "size": [0.05, 0.14], "dust": 0.12, "hold": 0.75, "fall": 0.6,
		"body": Color(0.1, 0.1, 0.105), "ember": Color(0.82, 0.86, 1.0), "cell": 5.0, "circuit": 1.0},
	"shadow": {"shape": Shape.SHARD, "col": [Color(0.09, 0.06, 0.13), Color(0.18, 0.11, 0.25)], "glow": Color(0.34, 0.16, 0.55),
		"gloss": 0.5, "hit": 3, "die": 8, "size": [0.04, 0.1], "dust": 0.0, "hold": 0.2, "fall": 0.8,
		"body": Color(0.035, 0.028, 0.05), "ember": Color(0.55, 0.3, 0.85), "melt": 1.0},
}

## 적 종류 → 재질. 여기 없는 종류는 몸 모델 이름으로 어림하고, 그래도 모르면 마른 몸.
const KIND_MAT := {
	"husk": "husk", "lunger": "husk", "brute": "husk", "miner": "husk", "crawler": "husk", "husk_priest": "husk", "lamp_husk": "husk",
	"garrison_husk": "husk", "garrison_archer": "husk", "lampkeeper": "husk", "gatekeeper": "husk", "morc": "husk",
	"raider": "flesh", "slaver": "flesh", "thrall": "flesh", "xbow": "flesh",
	"beast": "flesh", "hound": "flesh", "chain_hound": "flesh", "beast_alpha": "flesh", "carrion_crow": "flesh",
	"warden": "stone", "faceless_shield": "stone", "gatebearer": "stone",
	"shardling": "crystal", "crystal_predator": "crystal", "resonant": "crystal", "rift_mother": "crystal",
	"colossus": "machine", "drone": "machine", "resonator": "machine",
	"rift_beast": "shadow", "rift_brute": "shadow",
	"dummy": "wood",
}

var vfx: VfxKit
var impact: GroundImpact
var target := Vector3.ZERO      ## 빛 조각이 돌아올 곳(주인공 발밑, WorldView가 매 프레임 넣음)
var quality := 2                ## 그래픽 단계(0 하 = 조각 절반)
var _rng := RandomNumberGenerator.new()

var _mm: Array[MultiMesh] = []
var _mi: Array[MultiMeshInstance3D] = []
var _live: Array = [[], [], []]   ## 모양마다 살아 있는 조각 [{p, v, ax, a, w, s, t, life, c, g, gl}]

var _motes: Array[Dictionary] = []
var _mote_mm: MultiMesh
var _mote_mi: MultiMeshInstance3D
var _arrive_t := 0.0

var _shade: Array[MeshInstance3D] = []
var _shade_t := PackedFloat32Array()
var _shade_r := PackedFloat32Array()
var _shade_i := 0
static var _shade_tex: GradientTexture2D


static func mat_of(kind: String, body := "") -> String:
	if KIND_MAT.has(kind):
		return KIND_MAT[kind]
	for k: String in ["crystal", "colossus", "drone", "beast", "hound"]:
		if body.contains(k):
			return KIND_MAT.get(k, "crystal")
	return "husk"


func _ready() -> void:
	_rng.seed = 77
	var cm := ShaderMaterial.new()
	cm.shader = CHUNK_SHADER
	for mesh: ArrayMesh in [_box_mesh(Vector3(1, 0.8, 0.9), 0.32), _shard_mesh(), _box_mesh(Vector3(1, 0.16, 0.6), 0.2)]:
		var pack := _multi(mesh, cm, N_CHUNK)
		_mm.append(pack.multimesh)
		_mi.append(pack)
	var sm := ShaderMaterial.new()
	sm.shader = MOTE_SHADER
	sm.set_shader_parameter(&"energy", 2.2)
	_mote_mi = _multi(_cross(), sm, N_MOTE)
	_mote_mm = _mote_mi.multimesh
	for i in N_SHADE:
		var mi := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(1, 1)
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = _radial()
		m.albedo_color = Color(0.02, 0.012, 0.03, 0.0)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_shade.append(mi)
		_shade_t.append(-1.0)
		_shade_r.append(1.0)


## 셰이더 미리 그리기 견본: 셋 다 잠깐 보이게 켠다(ShaderWarmup이 묶음의 메시·재질을 모은다).
func warm() -> void:
	var all: Array[MultiMesh] = [_mm[0], _mm[1], _mm[2], _mote_mm]
	for mm: MultiMesh in all:
		mm.visible_instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3.ZERO))


# ------------------------------------------------------------------ 맞음

## 맞은 자리에서 재질 조각이 튄다. dir = 베는 쪽(땅 평면), big = 치명타·마지막 타, light = 자주 맞히는 약한 타격(자동·회오리).
func hit(kind: String, body: String, at: Vector3, dir: Vector3, big: bool, light := false) -> void:
	var key := mat_of(kind, body)
	var m: Dictionary = MATS[key]
	var n := int(m["hit"])
	if light:
		n = maxi(1, n / 3)
	elif big:
		n = int(n * 1.8)
	_burst(m, at, dir, n, 2.4, 6.0 if big else 4.6, 1.2, 3.6, 0.09, 1.0)
	var dust := float(m["dust"])
	if dust > 0.0 and impact != null and not light:
		impact.dust(at - Vector3(0, 0.25, 0), 2 if big else 1, 0.12, 1.3, 1.15 if big else 0.8, dust, dir)
	match key:
		"stone":
			if vfx != null and not light:   # 칼끝이 돌에 긁히는 짧은 흰 불티
				vfx.sparks(at, -dir + Vector3.UP * 0.6, Color(1.0, 0.86, 0.6), 7, 7.0, 40.0, 0.3, 0.2)
		"crystal":
			if vfx != null and not light:
				vfx.star(at + Vector3(0, 0.1, 0), ICE, 1.3 if big else 0.85, 0.13, 3.0)
		"machine":
			if vfx != null:
				vfx.sparks(at, dir + Vector3.UP * 0.8, Color(0.78, 0.74, 1.0), 4 if light else 10, 6.0, 80.0, 0.26, 0.3)
		"shadow":   # 어둠이 튀었다가 몸으로 되돌아간다
			for i in 2 if light else (9 if big else 6):
				var out := (dir + _rand_dir() * 0.9).normalized()
				_mote(at, out * _rng.randf_range(3.0, 5.0), TWIST, 0.16, 0.5, at)


# ------------------------------------------------------------------ 쓰러짐

## 굳는 순간. model = 굳은 몸(재 셰이더가 이미 씌워진 뒤). 돌려주는 값 = [버티는 초, 부서지는 초].
func freeze(kind: String, body: String, model: CharacterModel, at: Vector3, height: float, k: float, fx: CombatFx) -> Vector2:
	var key := mat_of(kind, body)
	var m: Dictionary = MATS[key]
	model.petrify_look(m)
	match key:
		"husk", "flesh":
			fx.ash_burst(at, height, k)
		"crystal":
			if vfx != null:
				vfx.light(at + Vector3(0, height * 0.6, 0), ICE, 2.2, 4.5, 0.4)
		"shadow":
			_lay_shadow(at, 1.3 * k)
	return Vector2(float(m["hold"]), float(m["fall"]))


## 부서지기 시작하는 순간: 몸 높이만큼 조각이 쏟아지고, 묶여 있던 룬 빛이 풀려난다.
func shatter(kind: String, body: String, rank: String, at: Vector3, height: float, k: float) -> void:
	var key := mat_of(kind, body)
	var m: Dictionary = MATS[key]
	var n := int(float(m["die"]) * clampf(k, 0.6, 1.8))
	var mid := at + Vector3(0, height * 0.55, 0)
	var burst := key == "crystal"
	# 결정은 사방으로 터지고, 나머지는 제 무게로 무너져 내린다
	_burst(m, mid, Vector3.ZERO, n, 1.8 if burst else 0.3, 5.2 if burst else 1.5, 0.5 if burst else -0.4, 4.4 if burst else 1.2,
		height * 0.42, 1.25)
	match key:
		"stone":
			if impact != null:
				impact.dust(at + Vector3(0, 0.1, 0), 6, 0.5 * k, 1.7, 1.5 * k, 0.45)
		"crystal":
			if vfx != null:
				vfx.star(mid, ICE, 2.4 * k, 0.16, 3.6)
				vfx.ring_burst(mid, ICE * 0.8, 14, 7.0)
				vfx.light(mid, ICE, 3.6, 5.5, 0.22)
		"machine":
			if vfx != null:
				vfx.sparks(mid, Vector3.UP, Color(0.78, 0.74, 1.0), 16, 6.0, 85.0, 0.3, 0.4)
			if impact != null:
				impact.dust(at + Vector3(0, 0.1, 0), 3, 0.4 * k, 1.2, 1.2 * k, 0.3)
	var lights: int = {"elite": 9, "named": 18, "boss": 34}.get(rank, 3)
	if kind != "dummy":
		release(mid, lights, RUNE_GOLD)


## 룬 빛 n개가 at에서 떠올랐다가 나에게 모인다(쓰러뜨림·빛 조각 얻음).
func release(at: Vector3, n: int, color: Color) -> void:
	for i in n:
		var d := _rand_dir()
		_mote(at + d * 0.25, Vector3(d.x * 1.5, _rng.randf_range(1.6, 3.2), d.z * 1.5), color, _rng.randf_range(0.3, 0.55), 1.4, Vector3.INF)


## 그림자가 먼저 눕는다: 발밑에서 어둠이 번졌다가 땅에 스며든다.
func _lay_shadow(at: Vector3, r: float) -> void:
	var i := _shade_i
	_shade_i = (_shade_i + 1) % N_SHADE
	_shade[i].position = at + Vector3(0, 0.05, 0)
	_shade[i].visible = true
	_shade_t[i] = 0.0
	_shade_r[i] = r


# ------------------------------------------------------------------ 조각

func _burst(m: Dictionary, at: Vector3, dir: Vector3, n: int, sp0: float, sp1: float, up0: float, up1: float,
		spread_y: float, life_k: float) -> void:
	if quality <= 0:
		n = (n + 1) / 2
	var list: Array = _live[int(m["shape"])]
	var cols: Array = m["col"]
	var sz: Array = m["size"]
	for i in n:
		if list.size() >= N_CHUNK:
			list.pop_front()
		var d := _rand_dir()
		if dir != Vector3.ZERO:
			d = (d * 0.55 + dir).normalized()
		var s := lerpf(float(sz[0]), float(sz[1]), pow(_rng.randf(), 1.8))
		list.append({"p": at + Vector3(d.x * 0.18, _rng.randf_range(-spread_y, spread_y), d.z * 0.18),
			"v": d * _rng.randf_range(sp0, sp1) + Vector3(0, _rng.randf_range(up0, up1), 0),
			"ax": Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0.3).normalized(), "a": _rng.randf() * TAU,
			"w": _rng.randf_range(-16, 16), "s": s, "t": 0.0, "life": _rng.randf_range(0.7, 1.25) * life_k,
			"c": (cols[0] as Color).lerp(cols[1], _rng.randf()), "g": m["glow"], "gl": float(m["gloss"])})


func _tick_chunks(dt: float) -> void:
	for k in 3:
		var list: Array = _live[k]
		_mi[k].visible = not list.is_empty()
		if list.is_empty():
			continue
		var mm := _mm[k]
		var j := 0
		for i in range(list.size() - 1, -1, -1):
			var c: Dictionary = list[i]
			var t := float(c["t"]) + dt
			var life := float(c["life"])
			if t >= life:
				list.remove_at(i)
				continue
			c["t"] = t
			var v: Vector3 = c["v"]
			var p: Vector3 = c["p"]
			var s := float(c["s"])
			v.y -= GRAV * dt
			p += v * dt
			if p.y < s * 0.35 and v.y < 0.0:   # 땅에 튕기고 구르다 멎는다
				p.y = s * 0.35
				v = Vector3(v.x * 0.5, -v.y * 0.32 if v.y < -1.6 else 0.0, v.z * 0.5)
				c["w"] = float(c["w"]) * 0.45
			c["v"] = v
			c["p"] = p
			c["a"] = float(c["a"]) + float(c["w"]) * dt
			var out := s * (1.0 - smoothstep(life - 0.3, life, t))
			mm.set_instance_transform(j, Transform3D(Basis(c["ax"], float(c["a"])).scaled(Vector3.ONE * out), p))
			mm.set_instance_color(j, c["c"])
			var g: Color = c["g"]
			var cool := pow(1.0 - t / life, 2.0) if float(c["gl"]) < 0.9 else 1.0 - 0.6 * t / life
			mm.set_instance_custom_data(j, Color(g.r * cool, g.g * cool, g.b * cool, float(c["gl"])))
			j += 1
		mm.visible_instance_count = j


# ------------------------------------------------------------------ 빛 조각

## wait = 떠도는 초, life = 가장 길게 사는 초, home = 돌아갈 곳(INF = 주인공).
func _mote(at: Vector3, vel: Vector3, color: Color, wait: float, life: float, home: Vector3) -> void:
	if _motes.size() >= N_MOTE:
		_motes.pop_front()
	_motes.append({"p": at, "v": vel, "c": color, "w": wait, "t": 0.0, "life": life, "home": home,
		"s": _rng.randf_range(0.8, 1.3), "side": _rng.randf_range(-1.0, 1.0)})


func _tick_motes(dt: float) -> void:
	_arrive_t = maxf(_arrive_t - dt, 0.0)
	_mote_mi.visible = not _motes.is_empty()
	if _motes.is_empty():
		return
	var j := 0
	for i in range(_motes.size() - 1, -1, -1):
		var m: Dictionary = _motes[i]
		var t := float(m["t"]) + dt
		m["t"] = t
		var v: Vector3 = m["v"]
		var p: Vector3 = m["p"]
		var mine: bool = (m["home"] as Vector3) == Vector3.INF
		var home: Vector3 = target + Vector3(0, 1.1, 0) if mine else m["home"]
		var wait := float(m["w"])
		if t < wait:
			v *= exp(-3.2 * dt)
		else:
			var to := home - p
			var dist := to.length()
			var pull := (t - wait) * (46.0 if mine else 30.0) + 3.0
			var want := to / maxf(dist, 0.01) * pull
			# 처음엔 옆으로 휘었다가 곧게 빨려 든다
			want += Vector3(-to.z, 0, to.x) / maxf(dist, 0.01) * float(m["side"]) * 3.0 * clampf(dist / 3.0, 0.0, 1.0)
			v = v.lerp(want, 1.0 - exp(-9.0 * dt))
			if dist < maxf(0.3, v.length() * dt) or t > float(m["life"]):
				_motes.remove_at(i)
				if mine and dist < 1.0:
					_arrive(home, m["c"])
				continue
		p += v * dt
		m["v"] = v
		m["p"] = p
		var sp := v.length()
		var up := v / sp if sp > 0.05 else Vector3.UP
		var side := up.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		var w := 1.7 * float(m["s"])
		var l := clampf(sp * 0.055, 0.13, 0.75) * float(m["s"])
		_mote_mm.set_instance_transform(j, Transform3D(Basis(side * w, up * l, side.cross(up) * w), p))
		var c: Color = m["c"]
		c.a = smoothstep(0.0, 0.08, t)
		_mote_mm.set_instance_color(j, c)
		j += 1
	_mote_mm.visible_instance_count = j


## 빛 조각이 몸에 닿음: 가슴에서 작게 번쩍(여럿이 한꺼번에 와도 0.07초에 한 번).
func _arrive(at: Vector3, color: Color) -> void:
	if _arrive_t > 0.0 or vfx == null:
		return
	_arrive_t = 0.07
	vfx.star(at, color, 0.55, 0.14, 1.8)


func clear_all() -> void:
	for l: Array in _live:
		l.clear()
	_motes.clear()
	for i in N_SHADE:
		_shade_t[i] = -1.0
		_shade[i].visible = false


func _process(delta: float) -> void:
	_tick_chunks(delta)
	_tick_motes(delta)
	for i in N_SHADE:
		if _shade_t[i] < 0.0:
			continue
		_shade_t[i] += delta
		var t := _shade_t[i]
		var r := _shade_r[i] * (0.5 + 1.5 * smoothstep(0.0, 0.45, t))
		_shade[i].scale = Vector3(r * 2.0, 1, r * 2.0)
		(_shade[i].material_override as StandardMaterial3D).albedo_color.a = 0.9 * smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.8, 1.5, t))
		if t > 1.5:
			_shade_t[i] = -1.0
			_shade[i].visible = false


# ------------------------------------------------------------------ 모양

func _rand_dir() -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)


func _multi(mesh: Mesh, mat: Material, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-500, -5, -500), Vector3(1000, 30, 1000))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


## 모서리를 흔든 상자(돌·판). 면마다 제 법선이라 모난 조각으로 보인다.
func _box_mesh(size: Vector3, jitter: float) -> ArrayMesh:
	var v: Array[Vector3] = []
	for i in 8:
		var c := Vector3(-1 if i & 1 == 0 else 1, -1 if i & 2 == 0 else 1, -1 if i & 4 == 0 else 1) * 0.5
		v.append((c + Vector3(_rng.randf_range(-jitter, jitter), _rng.randf_range(-jitter, jitter), _rng.randf_range(-jitter, jitter)) * 0.6) * size)
	return _solid(v, [[0, 1, 3, 2], [5, 4, 6, 7], [4, 0, 2, 6], [1, 5, 7, 3], [2, 3, 7, 6], [4, 5, 1, 0]])


## 길쭉한 결정 조각: 허리가 네모난 뾰족한 뿔 둘.
func _shard_mesh() -> ArrayMesh:
	var v: Array[Vector3] = [Vector3(0.05, 1.0, 0.0), Vector3(-0.03, -0.55, 0.04)]
	for i in 4:
		v.append(Vector3(cos(TAU * i / 4.0) * (0.26 if i % 2 == 0 else 0.17), 0.12 * (1 if i % 2 == 0 else -1), sin(TAU * i / 4.0) * 0.2))
	var faces: Array = []
	for i in 4:
		var a := 2 + i
		var b := 2 + (i + 1) % 4
		faces.append([0, a, b])
		faces.append([1, b, a])
	return _solid(v, faces)


func _solid(v: Array[Vector3], faces: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in faces:
		var mid := Vector3.ZERO
		for i: int in f:
			mid += v[i]
		for k in range(1, f.size() - 1):
			var a: Vector3 = v[f[0]]
			var b: Vector3 = v[f[k]]
			var c: Vector3 = v[f[k + 1]]
			var n := (c - a).cross(b - a).normalized()   # Godot 앞면 = 시계 방향
			if n.dot(mid) < 0.0:
				var s := b
				b = c
				c = s
				n = -n
			for p: Vector3 in [a, b, c]:
				st.set_normal(n)
				st.add_vertex(p)
	return st.commit()


## 속도 축(+Y)을 함께 쓰는 십자 판(VfxKit 불티 줄과 같은 모양).
func _cross() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ax: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var w := ax * 0.03
		var q := [[-w - Vector3(0, 0.5, 0), Vector2(0, 0)], [w - Vector3(0, 0.5, 0), Vector2(1, 0)],
			[w + Vector3(0, 0.5, 0), Vector2(1, 1)], [-w + Vector3(0, 0.5, 0), Vector2(0, 1)]]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv(q[k][1])
			st.add_vertex(q[k][0])
	return st.commit()


static func _radial() -> GradientTexture2D:
	if _shade_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.55, Color(1, 1, 1, 0.75))
		_shade_tex = GradientTexture2D.new()
		_shade_tex.gradient = g
		_shade_tex.fill = GradientTexture2D.FILL_RADIAL
		_shade_tex.fill_from = Vector2(0.5, 0.5)
		_shade_tex.fill_to = Vector2(1.0, 0.5)
	return _shade_tex
