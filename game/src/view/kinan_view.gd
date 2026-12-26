class_name KinanView
extends Node3D
## 줄을 쥔 키난 싸움의 것들(g1.3.749): 손목의 줄로 부리는 큰 두 손 · 실뜨기 말뚝 여덟과 걸린 줄 · 자는 사람들 앞의 울타리.
##  큰 손은 판정이 나는 바로 그 자리로 내려온다: 예고가 뜨면 가까운 손이 자리를 맡아 치켜들고, 판정 순간에 닿는다. 할 일이 없으면 그의 어깨 위에 떠 있다.
##  줄이 벗겨져 멍해지면 두 손도 축 늘어지고, 싸움이 끝나면 매듭이 풀려 내려앉는다.
## 규칙은 정하지 않는다(BossRules, balance boss.rules.kinan_rope).

const GOLD := Color(1.0, 0.80, 0.46)
const K := 1.22                             ## 손의 크기
const HIT := 0.15                           ## 내려치는 데 걸리는 초
const REST := 0.24                          ## 친 자리에 머무는 초
const PEG_Y := 0.92                         ## 말뚝 고리의 높이

var view: EnemyView
var world: World
var _vfx: VfxKit
var _hands: Array[RopeHand] = []
var _at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _vel: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _rot: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _jobs: Array[Array] = [[], []]          ## 손마다 할 일 {how, o, t(판정까지), s(쪽), from}
var _arms: Array[Array] = [[], []]          ## 손목에서 그의 손까지 이어진 줄
var _pegs: Array[Node3D] = []
var _peg_light: Array[OmniLight3D] = []
var _cords: Dictionary = {}                 ## Vector2i → {node, t, off(벗겨진 뒤 초, 음수 = 걸려 있다), pull}
var _fence: Array[MeshInstance3D] = []
var _slaps: Array[Dictionary] = []          ## 내리치는 줄 {node, o, t}
var _whip: MeshInstance3D
var _whips: Array[Dictionary] = []
var _bone: Array[int] = [-1, -1]
var _body: OmniLight3D
var _glow: Array[OmniLight3D] = []
var _flow := 0.0
var _limp := 0.0                            ## 손이 늘어진 정도
var _gone := 0.0                            ## 풀려 내려앉은 초


func setup(v: EnemyView, w: World, vfx: VfxKit) -> void:
	view = v
	world = w
	_vfx = vfx
	_bone = [v.model.skeleton.find_bone("hand_l"), v.model.skeleton.find_bone("hand_r")]
	_body = _light(Color(0.98, 0.93, 0.84), 11.0)
	_body.light_energy = 2.4
	_body.light_cull_mask = CharacterModel.ACTOR_LAYER
	for i in 2:
		var h := RopeHand.new()
		add_child(h)
		h.build(1.0 if i == 0 else -1.0)
		_hands.append(h)
		_at[i] = _home(i)
		_rot[i] = _face(Vector3.DOWN, _fwd())
		for k in 3:
			_arms[i].append(_rope(0.055 - 0.012 * k))
		_glow.append(_light(GOLD, 6.5))
	_whip = _rope(0.05)
	_whip.visible = false
	_place()


func _light(c: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = reach
	l.light_energy = 0.0
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = 0.0
	add_child(l)
	return l


func _rope(thick: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = RopeHand.span_mesh()
	var m := RopeHand.rope_mat()
	m.set_shader_parameter(&"span", 1.0)
	m.set_shader_parameter(&"thick", thick)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	return mi


func _lay(mi: MeshInstance3D, a: Vector3, b: Vector3, sag := 0.0, shake := 0.0) -> void:
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter(&"a", a)
	m.set_shader_parameter(&"b", b)
	m.set_shader_parameter(&"sag", sag)
	m.set_shader_parameter(&"shake", shake)
	m.set_shader_parameter(&"len", a.distance_to(b))
	m.set_shader_parameter(&"flow", _flow)
	var lo := a.min(b) - Vector3.ONE * (absf(sag) + 0.5)
	mi.custom_aabb = AABB(lo, a.max(b) + Vector3.ONE * (absf(sag) + 0.5) - lo)


# ------------------------------------------------------------------ 말뚝과 울타리

func _place() -> void:
	for n: Node in _pegs + _peg_light + _fence:
		n.queue_free()
	for c: Dictionary in _cords.values():
		(c["node"] as Node).queue_free()
	_pegs.clear()
	_peg_light.clear()
	_fence.clear()
	_cords.clear()
	var r := world.rules
	var y := view.position.y
	for p in r.pegs:
		var n := _stake(1.0)
		n.position = Vector3(p.x, y, p.y)
		n.rotation.y = -(r.hub - p).angle()
		_pegs.append(n)
		var l := _light(GOLD, 3.6)
		l.position = n.position + Vector3.UP * 1.3
		_peg_light.append(l)
	for i in r.fence.size():
		var p := r.fence[i]
		var n := _stake(1.35)
		n.position = Vector3(p.x, y, p.y)
		_pegs.append(n)
		if i == 0:
			continue
		var q := r.fence[i - 1]
		for h: float in [0.45, 0.82, 1.18]:
			var rope := _rope(0.045)
			_lay(rope, Vector3(q.x, y + h, q.y), Vector3(p.x, y + h, p.y), 0.10)
			_fence.append(rope)


## 말뚝: 땅에 박은 쇠 심지 꽂이. 위에 줄을 거는 고리가 있다.
static func _stake(tall: float) -> Node3D:
	var root := Node3D.new()
	var bits: Array = [[0.050, 0.075, 0.95 * tall, 0.475 * tall, Color(0.20, 0.17, 0.14)], [0.11, 0.13, 0.10, 0.05, Color(0.24, 0.21, 0.18)], [0.085, 0.085, 0.07, 0.66 * tall, Color(0.40, 0.28, 0.13)], [0.10, 0.07, 0.10, 0.97 * tall, Color(0.40, 0.28, 0.13)]]
	for b: Array in bits:
		var c := CylinderMesh.new()
		c.top_radius = b[0]
		c.bottom_radius = b[1]
		c.height = b[2]
		c.radial_segments = 7
		c.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.position.y = b[3]
		mi.material_override = _metal(b[4])
		root.add_child(mi)
	var t := TorusMesh.new()
	t.inner_radius = 0.09
	t.outer_radius = 0.15
	t.rings = 14
	t.ring_segments = 7
	var eye := MeshInstance3D.new()
	eye.mesh = t
	eye.position.y = 1.12 * tall
	eye.rotation.x = PI * 0.5
	eye.material_override = _metal(Color(0.46, 0.33, 0.15))
	root.add_child(eye)
	return root


static func _metal(c: Color) -> ShaderMaterial:
	var m := RelicLook.painted()
	m.set_shader_parameter(&"painted", 0.0)
	m.set_shader_parameter(&"base", EnvKit.albedo_tint("stone_floor", c.linear_to_srgb(), 255.0 * c.linear_to_srgb().get_luminance()))
	m.set_shader_parameter(&"stain", Color(0.12, 0.08, 0.05))
	m.set_shader_parameter(&"metal", 0.45)
	m.set_shader_parameter(&"rough", 0.46)
	return m


func _peg_at(i: int, h := PEG_Y) -> Vector3:
	return _pegs[i].position + Vector3.UP * h


# ------------------------------------------------------------------ 소식

func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"pegs_set", &"arena_reset":
			_place()
		&"peg_weave":
			var k := Vector2i(int(e["a"]), int(e["b"]))
			_drop_cord(k)
			_cords[k] = {"node": _rope(0.052), "t": 0.0, "off": -1.0, "loose": -1, "pull": -1.0}
		&"peg_off":
			var i := int(e["i"])
			for k: Vector2i in _cords:
				if (k.x == i or k.y == i) and float(_cords[k]["off"]) < 0.0:
					_cords[k]["off"] = 0.0
					_cords[k]["loose"] = i
			_spark(_peg_at(i, 1.2), 16)
		&"peg_pull":
			var ks: Array = e["cords"]
			for i in ks.size():
				if _cords.has(ks[i]):
					_cords[ks[i]]["pull"] = float(e["t"][0 if i * 2 < ks.size() else 1])
		&"enemy_tele":
			if view.enemy != null and int(e["id"]) == view.enemy.id:
				_take(e["o"])
		&"enemy_tele_cancel":
			if view.enemy != null and int(e["id"]) == view.enemy.id:
				_jobs = [[], []]
				for s in _slaps:
					(s["node"] as Node).queue_free()
				_slaps.clear()
				_whips.clear()


func _spark(at: Vector3, n: int) -> void:
	if _vfx != null:
		_vfx.sparks(at, Vector3.UP, GOLD, n, 3.2)


func _drop_cord(k: Vector2i) -> void:
	if _cords.has(k):
		(_cords[k]["node"] as Node).queue_free()
		_cords.erase(k)


## 예고 하나를 손에 맡긴다.
func _take(o: Dictionary) -> void:
	var how := str(o.get("tag", ""))
	var t := float(o["delay"])
	match how:
		"palm", "pin", "wipe", "nine":
			var i := _freer(o)
			_jobs[i].append({"how": how, "o": o, "t": t, "s": 0.0})
		"clap", "ring_out", "ring_in":
			for i in 2:
				_jobs[i].append({"how": how, "o": o, "t": t, "s": 1.0 if i == 0 else -1.0})
		"knot":
			var first := _slaps.filter(func(s: Dictionary) -> bool: return absf(float(s["t"]) - t) < 0.05).is_empty()
			_slaps.append({"node": _rope(0.085), "o": o, "t": t})
			if first:
				for i in 2:
					_jobs[i].append({"how": how, "o": o, "t": t, "s": 1.0 if i == 0 else -1.0})
		"lash":
			_whips.append({"o": o, "t": t, "s": -1.0 if _whips.size() % 2 == 0 else 1.0})
		_:
			if how.begins_with("cord"):
				for i in 2:
					if _jobs[i].filter(func(j: Dictionary) -> bool: return absf(float(j["t"]) - t) < 0.05).is_empty():
						_jobs[i].append({"how": "cord", "o": o, "t": t, "s": 1.0 if i == 0 else -1.0})


## 더 일찍 손이 비는 쪽, 같으면 가까운 쪽.
func _freer(o: Dictionary) -> int:
	var c: Vector2 = o["center"]
	var score := [0.0, 0.0]
	for i in 2:
		for j: Dictionary in _jobs[i]:
			score[i] = maxf(score[i], float(j["t"]))
		score[i] = score[i] * 40.0 + Vector2(_at[i].x, _at[i].z).distance_to(c)
	return 0 if score[0] <= score[1] else 1


# ------------------------------------------------------------------ 매 프레임

func _fwd() -> Vector3:
	return Vector3(sin(view.rotation.y), 0.0, cos(view.rotation.y))


func _left() -> Vector3:
	return Vector3.UP.cross(_fwd())


func _home(i: int) -> Vector3:
	var s := 1.0 if i == 0 else -1.0
	var now := Time.get_ticks_msec() * 0.001
	return view.global_position + _left() * s * 3.1 - _fwd() * 0.5 + Vector3.UP * (3.5 + 0.22 * sin(now * 1.3 + i * 1.7)) + _fwd() * 0.25 * sin(now * 0.9 + i)


static func _face(z: Vector3, y: Vector3) -> Quaternion:
	z = z.normalized()
	var x := y.cross(z).normalized()
	return Basis(x, z.cross(x), z).orthonormalized().get_rotation_quaternion()


## 할 일이 바라는 자리: [치켜든 자리, 닿는 자리, 그때의 방향(치켜듦, 닿음), 굽힘(치켜듦, 닿음), 벌림]
func _aim(j: Dictionary) -> Array:
	var o: Dictionary = j["o"]
	var y := view.position.y
	var c2: Vector2 = o["center"]
	var d2: Vector2 = o["dir"]
	var c := Vector3(c2.x, y, c2.y)
	var d := Vector3(d2.x, 0, d2.y)
	var f := c - view.global_position
	f.y = 0.0
	f = f.normalized() if f.length() > 0.8 else _fwd()
	var s := float(j["s"])
	var left := Vector3.UP.cross(f)
	match str(j["how"]):
		"pin":
			var q := _face(Vector3.DOWN + f * 0.25, f)
			return [c + Vector3.UP * 5.2 - f * 0.6, c + Vector3.UP * 2.35 - f * 0.45, q, q, 0.42, 0.34, -1.0]
		"wipe":   # 줄 한가운데를 쓸고 지나간다
			c += d * float(o["length"]) * 0.5
			return [c + Vector3.UP * 0.9, c + Vector3.UP * 0.34, _face(f, Vector3.UP), _face(f, Vector3.UP), 0.12, 0.05, 0.5]
		"nine":
			c += d * float(o["length"]) * 0.55
			return [c + Vector3.UP * 6.0 - d, c + Vector3.UP * 0.40, _face(d + Vector3.UP * 0.8, Vector3.UP - d * 0.8), _face(d, Vector3.UP), 0.05, 0.0, 1.2]
		"clap":
			var q := _face(f + Vector3.UP * 0.35, left * s)
			return [c + left * s * 5.0 + Vector3.UP * 1.7, c + left * s * 0.30 + Vector3.UP * 1.3, _face(f + Vector3.UP * 0.35, (left * s + Vector3.UP * 0.4)), q, 0.08, 0.02, 0.6]
		"ring_out":   # 손끝으로 둘레를 훑어 돈다
			var ang := (1.0 - clampf(float(j["t"]) / 1.3, 0.0, 1.0)) * 2.6 + (0.0 if s > 0.0 else PI)
			var w := left.rotated(Vector3.UP, ang)
			var at := c + w * (float(o["r0"]) + float(o["r"])) * 0.5 + Vector3.UP * 2.2
			var q := _face(Vector3.DOWN + w * 0.2, w)
			return [at + Vector3.UP * 0.8, at, q, q, 0.30, 0.16, 0.8]
		"ring_in":
			return [c + left * s * 3.6 + Vector3.UP * 4.0, c + left * s * 0.95 + Vector3.UP * 1.0, _face(f, left * s), _face(f, left * s), 0.25, 0.85, 0.0]
		"knot":
			var end := c + d * float(o["length"]) * (0.5 + 0.5 * s)
			return [end + Vector3.UP * 5.0, end + Vector3.UP * 0.75, _face(d * -s, Vector3.UP), _face(d * -s, Vector3.UP), 0.8, 0.9, 0.0]
		"cord":
			var h := Vector3(world.rules.hub.x, y, world.rules.hub.y)
			return [h + left * s * 2.2 + Vector3.UP * 2.4, h + left * s * 3.4 + Vector3.UP * 5.2, _face(Vector3.DOWN, f), _face(Vector3.DOWN + left * s * 0.5, f), 0.75, 1.0, 0.0]
	var up := _face(f + Vector3.UP * 0.9, Vector3.UP - f * 0.9)
	return [c + Vector3.UP * 5.4 - f * 1.2, c + Vector3.UP * 0.40 - f * 0.2, up, _face(f, Vector3.UP), 0.10, 0.0, 0.9]


func _process(delta: float) -> void:
	if not is_instance_valid(view):   # 지도를 떠났거나 몸이 치워졌다
		queue_free()
		return
	var e := view.enemy
	if e == null:
		return
	delta = minf(delta, 0.1)
	var now := Time.get_ticks_msec() * 0.001
	var dead := e.state == Enemy.State.DEAD
	var fighting := not dead and e.state != Enemy.State.IDLE and e.state != Enemy.State.RETURN
	_flow += delta * (0.5 if not fighting else 1.1 + 0.6 * e.phase)
	_limp = move_toward(_limp, 1.0 if dead or e.state == Enemy.State.GROGGY else 0.0, delta * 3.0)
	_gone += delta if dead else 0.0
	_body.position = view.global_position + Vector3(1.6, 5.0, 2.0)
	for i in 2:
		_tick_hand(i, delta, now, dead, fighting)
	_tick_cords(delta, now, dead)
	_tick_slaps(delta)
	_tick_whip(delta)


func _tick_hand(i: int, delta: float, now: float, dead: bool, fighting: bool) -> void:
	var e := view.enemy
	var h := _hands[i]
	var s := 1.0 if i == 0 else -1.0
	var jobs := _jobs[i]
	for j: Dictionary in jobs:
		j["t"] = float(j["t"]) - delta
	while not jobs.is_empty() and float(jobs[0]["t"]) < -(REST if jobs.size() == 1 else minf(REST, 0.4 * (float(jobs[1]["t"]) - float(jobs[0]["t"])))):
		jobs.pop_front()
	jobs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	var curl := 0.34 + 0.08 * sin(now * 1.1 + i)
	var thumb := 0.4
	var spread := 0.3
	var hot := 0.0
	var lifting := e.state == Enemy.State.MOVE and str(e.move.get("id", "")) == "kr_lift" and e.state_t < 2.0 * e.tempo
	var want := _home(i)
	var rot := _face(Vector3.DOWN + _fwd() * 0.55, _fwd() + Vector3.UP * 0.5)
	var pull := 5.0
	if lifting:   # 제 몸을 들어 옮긴다
		want = view.model.global_position + _left() * s * 0.9 + Vector3.UP * 5.0
		curl = 0.9
		pull = 14.0
	elif _limp > 0.0:
		var low := view.global_position + _left() * s * 2.6 + _fwd() * 0.8
		want = want.lerp(low + Vector3.UP * (0.45 if dead else 1.9 + 0.2 * sin(now * 3.0 + i)), _limp)
		rot = rot.slerp(_face(_fwd() + Vector3.DOWN * (0.05 if dead else 0.9), Vector3.UP), _limp)
		curl = 0.22
		pull = 4.0
	elif not fighting:
		want = view.global_position + _left() * s * 2.0 + Vector3.UP * 2.7 - _fwd() * 0.8
		curl = 0.55
	elif not jobs.is_empty():
		var j: Dictionary = jobs[0]
		var a := _aim(j)
		var t := float(j["t"])
		if t > HIT:
			want = a[0]
			rot = a[2]
			curl = a[4]
			pull = 9.0
			hot = 1.0 - clampf(t / 1.0, 0.0, 1.0)
		else:
			if not j.has("from"):
				j["from"] = _at[i]
				j["turn"] = _rot[i]
			var u := clampf(1.0 - t / HIT, 0.0, 1.0)
			_at[i] = (j["from"] as Vector3).lerp(a[1], u * u)
			_rot[i] = (j["turn"] as Quaternion).slerp(a[3], u)
			_vel[i] = Vector3.ZERO
			want = a[1]
			rot = a[3]
			curl = a[5]
			pull = 30.0
			hot = 1.0
			if t <= 0.0 and not j.has("done"):
				j["done"] = true
				_spark((a[1] as Vector3) * Vector3(1, 0, 1) + Vector3.UP * (view.position.y + 0.3), 14)
		thumb = curl * 0.8 + 0.1
		spread = a[6]
	# 줄에 매달린 무게: 용수철처럼 따라가며 살짝 지나쳤다 돌아온다
	var acc := (want - _at[i]) * pull * pull - _vel[i] * pull * 1.55
	_vel[i] += acc * delta
	_vel[i] = _vel[i].limit_length(46.0)
	_at[i] += _vel[i] * delta
	_rot[i] = _rot[i].slerp(rot, 1.0 - exp(-pull * 1.1 * delta))
	var melt := clampf((_gone - 1.4) / 1.6, 0.0, 1.0)   # 매듭이 풀려 납작하게 내려앉는다
	h.visible = melt < 1.0
	h.transform = Transform3D(Basis(_rot[i]).scaled_local(Vector3(K * (1.0 + 0.25 * melt), K * maxf(1.0 - melt, 0.02), K * (1.0 + 0.1 * melt))), _at[i] - Vector3.UP * 0.25 * melt)
	h.pose(curl, thumb, spread, 1.0 - exp(-14.0 * delta), now)
	var power := 0.10 if not fighting else 0.28 + 0.16 * e.phase + 0.9 * hot
	h.mat.set_shader_parameter(&"flow", _flow)
	h.mat.set_shader_parameter(&"glow", power * (1.0 - _limp * 0.7))
	_glow[i].position = _at[i] + Vector3.UP * 0.5
	_glow[i].light_energy = lerpf(_glow[i].light_energy, (0.5 + 1.5 * hot) * (1.0 - _limp), minf(delta * 6.0, 1.0)) if fighting else 0.0
	var sk := view.model.skeleton
	var mine: Vector3 = sk.global_transform * sk.get_bone_global_pose(_bone[i]).origin
	var wrist: Vector3 = h.transform * Vector3(0.0, 0.0, -1.2)
	for k in 3:
		var rope: MeshInstance3D = _arms[i][k]
		rope.visible = h.visible
		_lay(rope, mine, wrist + _left() * (k - 1) * 0.10, (0.5 + 0.35 * k) * (1.0 - 0.9 * hot) + 0.8 * _limp, 0.03 * hot)


func _tick_cords(delta: float, now: float, dead: bool) -> void:
	var r := world.rules
	var n := mini(_peg_light.size(), r.pegs.size())
	var load := PackedInt32Array()
	load.resize(n)
	for k: Vector2i in _cords.keys():
		var c: Dictionary = _cords[k]
		c["t"] = float(c["t"]) + delta
		var a := _peg_at(k.x)
		var b := _peg_at(k.y)
		if dead and float(c["off"]) < 0.0:
			c["off"] = 0.0
			c["loose"] = k.y
		if float(c["pull"]) >= 0.0:   # 튕겨 오른다
			c["pull"] = float(c["pull"]) - delta
			var t := float(c["pull"])
			if t < 0.0:
				_spark(a.lerp(b, 0.3), 8)
				_spark(a.lerp(b, 0.7), 8)
				c["pull"] = -1.0
				c["off"] = 0.0
				c["loose"] = k.x
			else:
				_lay(c["node"], a, b, 0.55 - 0.7 * clampf(1.0 - t / 1.1, 0.0, 1.0), 0.05 * clampf(1.0 - t / 1.1, 0.0, 1.0))
			continue
		if float(c["off"]) >= 0.0:   # 벗겨진 끝이 튕겨 나가 땅에 늘어진다
			c["off"] = float(c["off"]) + delta
			var u := float(c["off"])
			if u > 1.5:
				_drop_cord(k)
				continue
			var fixed := b if int(c["loose"]) == k.x else a
			var free := a if int(c["loose"]) == k.x else b
			var tip := free.lerp(fixed, 0.55 * smoothstep(0.0, 0.5, u))
			tip.y = lerpf(free.y + 1.6 * sin(minf(u * 6.0, PI)), view.position.y + 0.05, smoothstep(0.1, 0.6, u)) - 0.3 * smoothstep(1.0, 1.5, u)
			var hold := fixed - Vector3.UP * (PEG_Y - 0.04) * smoothstep(0.2, 0.7, u) - Vector3.UP * 0.3 * smoothstep(1.0, 1.5, u)
			_lay(c["node"], hold, tip, 0.35 * (1.0 - smoothstep(0.2, 0.7, u)))
			continue
		load[k.x] += 1
		load[k.y] += 1
		var go := smoothstep(0.0, 0.5, float(c["t"]))   # 걸리는 중: 한쪽 말뚝에서 날아가 감긴다
		var near := r.peg_i == k.x or r.peg_i == k.y
		_lay(c["node"], a, a.lerp(b, go) + Vector3.UP * 1.6 * sin(go * PI), 0.62 * go, 0.05 if near else 0.0)
		(c["node"].material_override as ShaderMaterial).set_shader_parameter(&"glow", 0.9 if near else 0.45)
	for i in n:
		var want := 0.0 if load[i] == 0 else 0.7 + 0.25 * load[i]
		if r.peg_i == i:
			want = 2.0 + 1.2 * sin(now * 14.0)
		_peg_light[i].light_energy = lerpf(_peg_light[i].light_energy, want, minf(delta * 7.0, 1.0))
	for f in _fence:
		f.visible = _gone < 1.0


## 판정 줄 위로 내리치는 굵은 줄.
func _tick_slaps(delta: float) -> void:
	for i in range(_slaps.size() - 1, -1, -1):
		var s := _slaps[i]
		s["t"] = float(s["t"]) - delta
		var t := float(s["t"])
		var node: MeshInstance3D = s["node"]
		if t < -0.55:
			node.queue_free()
			_slaps.remove_at(i)
			continue
		var o: Dictionary = s["o"]
		var c: Vector2 = o["center"]
		var d: Vector2 = o["dir"]
		var up := view.position.y + (5.0 if t > HIT else lerpf(0.12, 5.0, pow(clampf(t / HIT, 0.0, 1.0), 0.6))) - 0.5 * clampf(-t - 0.25, 0.0, 0.3)
		node.visible = t < 0.75
		_lay(node, Vector3(c.x, up, c.y), Vector3(c.x + d.x * float(o["length"]), up, c.y + d.y * float(o["length"])), 0.5 if t > HIT else 0.0, 0.10 * clampf(1.0 + t * 3.0, 0.0, 1.0) if t < 0.0 else 0.0)


## 손목의 줄을 휘두른다: 부채꼴 끝을 훑는다.
func _tick_whip(delta: float) -> void:
	_whip.visible = false
	for w in _whips:
		w["t"] = float(w["t"]) - delta
	while not _whips.is_empty() and float(_whips[0]["t"]) < -0.22:
		_whips.pop_front()
	if _whips.is_empty() or float(_whips[0]["t"]) > 0.22:
		return
	var o: Dictionary = _whips[0]["o"]
	var u := clampf(0.5 - float(_whips[0]["t"]) / 0.44, 0.0, 1.0)
	var d: Vector2 = (o["dir"] as Vector2).rotated(deg_to_rad(float(o["angle"]) * (u - 0.5)) * float(_whips[0]["s"]) * -1.0)
	var sk := view.model.skeleton
	var hand: Vector3 = sk.global_transform * sk.get_bone_global_pose(_bone[1]).origin
	var c: Vector2 = o["center"]
	var far := float(o["length"]) * (0.45 + 0.55 * sin(u * PI))
	_whip.visible = true
	_lay(_whip, hand, Vector3(c.x + d.x * far, view.position.y + 0.35, c.y + d.y * far), -0.5 * sin(u * PI), 0.0)


## 떨어지는 등(TossFx): 놋쇠 테에 유리, 속에 불씨.
static func lamp_mesh() -> ArrayMesh:
	var out := ArrayMesh.new()
	var glass := CharacterModel.pent_light(Color(1.0, 0.82, 0.50), Color(0.62, 0.28, 0.06))
	glass.set_shader_parameter(&"barrel", 1.0)
	for b: Array in [[0.22, 0.30, 0.42, 0.42, glass], [0.32, 0.36, 0.10, 0.16, _metal(Color(0.42, 0.29, 0.13))], [0.10, 0.31, 0.20, 0.72, _metal(Color(0.42, 0.29, 0.13))], [0.05, 0.05, 0.24, 0.92, _metal(Color(0.20, 0.17, 0.14))]]:
		var c := CylinderMesh.new()
		c.top_radius = b[0]
		c.bottom_radius = b[1]
		c.height = b[2]
		c.radial_segments = 8
		c.rings = 1
		var st := SurfaceTool.new()
		st.append_from(c, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, float(b[3]), 0.0)))
		st.set_material(b[4])
		st.commit(out)
	return out
