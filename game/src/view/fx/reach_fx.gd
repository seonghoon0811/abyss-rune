class_name ReachFx
extends Node3D
## 적 공격이 닿는 길(g1.3.235, 성훈 님 12-22 「적 기준으로 퍼지는 거 외에 공중으로 쏴서 떨어지는 패턴은 왜 없어?」).
## 판정 칸(balance boss.moves.*.strikes[])이 그대로 모습을 정한다:
##   sky {what, up, size}   적이 하늘로 쏘아 올림 → 사라짐 → 땅에 그림자가 짙어짐 → 떨어져 박힘
##   under {}               적 발밑에서 그 자리까지 흙이 부풀며 달려가 판정 순간에 솟음
##   fuse 초                던진 것이 land초에 박히고, 점점 빠르게 깜박이다 터짐(폭약 blast는 BossFx의 심지가 날아감)
##   shape wall             가시·돌 물마루가 빈틈을 두고 밀려옴(World._enemy_walls와 같은 속력)
## 판정은 모두 World가 하고 여기는 그리기만 한다. 바닥 표시는 TelegraphFx.

const UP_Y := 17.0      ## 이만큼 올라가 화면 밖으로
const FALL := 0.42      ## 떨어지는 데 걸리는 초(판정 순간에 닿음)
const DUST := Color(0.40, 0.36, 0.31)   ## 돌·화살·뼈가 끌고 오는 먼지. 예고의 붉은빛을 그대로 써서 네온 막대가 내려왔다(g1.3.874)
const STEP := 0.5       ## 벽 가시 사이(m)

var boss: BossFx
var leaf: Array[Mesh] = []   ## 문짝 줄에 서는 문짝(WorldView가 넣음)
var kit := EnvKit.new()      ## 지도와 같은 돌감(맨 모델을 띄우면 허연 석고로 보였다)
var _live: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 23


func _tint(fx: String) -> Array:
	return TelegraphFx.MATTER[TelegraphFx.matter_of(fx)]


## 예고가 뜰 때. delay초 뒤 판정.
func pre(owner: int, o: Dictionary, delay: float) -> void:
	if bool(o.get("lingering", false)):
		return
	var c: Vector2 = o["center"]
	var from: Vector2 = o.get("from", c)
	if o.has("sky"):
		_sky(owner, o, Vector3(from.x, 2.0, from.y), Vector3(c.x, 0.0, c.y), delay)
	elif o.has("under"):
		_under(owner, Vector3(from.x, 0.0, from.y), Vector3(c.x, 0.0, c.y), float(o["r"]), delay)
	elif o.has("fuse"):
		_fuse(owner, o, Vector3(from.x, 1.8, from.y), Vector3(c.x, 0.0, c.y), delay)


## 판정 순간. 이 길의 모습을 다 맡았으면 true(BossFx·옛 연출이 겹쳐 그리지 않게).
func strike(owner: int, o: Dictionary) -> bool:
	var c: Vector2 = o["center"]
	var at := Vector3(c.x, 0.0, c.y)
	var r := float(o.get("r", 2.0))
	if str(o["shape"]) == "wall":
		_wall(owner, o)
		return true
	if o.has("sky"):
		var what := str((o["sky"] as Dictionary).get("what", "rock"))
		if what in SpikeMesh.PROFILE:
			boss._spike_cluster(what, at, r, 0.9, 1.5)
		if what in SpikeMesh.PROFILE and what != "bone":
			_land(at, r, _tint(str(o["fx"]))[1])
		else:
			_thud(at, r, what)
		return true
	if o.has("under"):
		boss._spike_cluster("tendril", at, r, 1.5, 2.6)
		boss._spike_ring("tendril", at, r * 0.7, 9, 0.8, 1.7)
		_land(at, r, _tint(str(o["fx"]))[1])
		return true
	return false


func cancel(owner: int) -> void:
	for it in _live:
		if int(it["owner"]) == owner and float(it["t"]) < float(it["hit"]):
			it["end"] = float(it["t"])


func clear_all() -> void:
	for it in _live:
		(it["node"] as Node).queue_free()
	_live.clear()
	for n in get_tree().get_nodes_in_group(&"reach_wall"):
		n.queue_free()


func _land(at: Vector3, r: float, col: Color) -> void:
	if boss.impact != null:
		boss.impact.dust(at, 7, r * 0.6, 2.8, 1.4, 0.55, Vector3.UP, 0.05)
	boss.combat.shock(at + Vector3(0, 0.08, 0), r, 0.3, Color(col.r, col.g, col.b) * 0.6)
	boss._flash_light(at + Vector3(0, 0.9, 0), col, 5.0, 0.25)


## 돌이나 화살이 박힘: 빛은 없고, 무거운 것은 땅이 패며 조각과 먼지가 튄다. 등에서 뽑은 룬 조각만 제 열을 남긴다.
func _thud(at: Vector3, r: float, what: String) -> void:
	if boss.impact == null:
		return
	if what == "arrow":
		boss.impact.dust(at, 4, 0.25, 1.6, 0.7, 0.5, Vector3.UP, 0.0)
		return
	boss.impact.slam(at, Vector2.RIGHT.rotated(_rng.randf() * TAU), r * 0.8, what == "ember")
	boss.impact.dust(at, 7, r * 0.6, 2.8, 1.4, 0.55, Vector3.UP, 0.0)
	if what == "ember":
		boss._flash_light(at + Vector3(0, 0.9, 0), Color(1.0, 0.45, 0.16), 3.5, 0.25)


# ───────────────────────────── 짓기 ─────────────────────────────

func _body(what: String, size: float, col: Color, arrow := "reed") -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	if what in SpikeMesh.PROFILE:
		mi.mesh = SpikeMesh.mesh("splinter" if what == "crystal" else what)
		mi.material_override = SpikeMesh.material(what)
		mi.scale = Vector3(size * 0.32, size * 2.3, size * 0.32)
		mi.rotation.z = PI            # 뾰족한 끝이 아래
	elif what == "ember":             # 제 등에서 뽑은 붉은 룬 조각
		mi.mesh = SpikeMesh.mesh("splinter")
		mi.material_override = _hot_shard()
		mi.scale = Vector3(size * 0.26, size * 1.5, size * 0.26)
		mi.rotation.z = PI
	elif what == "rune":              # 새긴 돌판(룬 벽과 같은 것)
		mi.mesh = _slab_mesh()
		mi.scale = Vector3.ONE * size * 0.75
		mi.position.y = -0.4 * size
	elif what == "column":            # 하늘에서 끌려 내려온 기둥 토막(기단의 수호자)
		var stone := kit.instance("rk_stone")
		stone.scale = Vector3.ONE * size
		n.add_child(stone)
		mi.visible = false
	elif what == "arrow":             # 쏘는 화살과 같은 것이 촉을 아래로(g1.3.863)
		mi.mesh = EnemyShots.arrow_mesh(arrow)
		mi.rotation.z = -PI * 0.5
		mi.position.y = -0.95 * size   # 촉이 땅에 조금 박힌다
		mi.scale = Vector3.ONE * size * 1.15
	elif what == "runestone":         # 룬 사제가 쏘는 깨진 룬돌을 크게
		mi.mesh = EnemyShots.stone_mesh()
		mi.position.y = -0.6 * size
		mi.scale = Vector3.ONE * size * 2.0
	else:
		mi.mesh = boss._rock_meshes[_rng.randi() % boss._rock_meshes.size()]
		var fit := size * 0.8 / maxf(mi.mesh.get_aabb().get_longest_axis_size(), 0.01)
		mi.scale = Vector3.ONE * fit
		mi.material_override = boss._mats["rock"]
	n.add_child(mi)
	var tail := boss._breath(0, boss._quad, Color(0.36, 0.17, 0.12) if what == "ember" else col if what in SpikeMesh.PROFILE and what != "bone" else DUST)
	(tail.material_override as ShaderMaterial).set_shader_parameter(&"power", 0.45 if what == "arrow" else 0.8)
	tail.name = "tail"
	n.add_child(tail)
	add_child(n)
	return n


func _sky(owner: int, o: Dictionary, from: Vector3, to: Vector3, delay: float) -> void:
	var sk: Dictionary = o["sky"]
	var col: Color = _tint(str(o["fx"]))[1]
	var size := float(sk.get("size", 1.0))
	var what := str(sk.get("what", "rock"))
	_live.append({"owner": owner, "kind": "sky", "node": _body(what, size, col, str(sk.get("arrow", "reed"))), "t": 0.0, "hit": delay, "end": delay + 0.9,
		"from": from, "to": to, "up": float(sk.get("up", 0.35)), "size": size, "what": what,
		"yaw": _rng.randf() * TAU, "tilt": _rng.randf_range(-0.22, 0.22)})


func _fuse(owner: int, o: Dictionary, from: Vector3, to: Vector3, delay: float) -> void:
	var col: Color = _tint(str(o["fx"]))[1]
	var spark := boss._glow_node(boss._plane, boss._disc_tex, Color(col.r, col.g, col.b, 0.0))
	spark.position = to + Vector3(0, 0.07, 0)
	add_child(spark)
	_live.append({"owner": owner, "kind": "blink", "node": spark, "t": 0.0, "hit": delay, "end": delay + 0.05,
		"land": float(o["land"]), "col": col, "r": float(o["r"])})
	if str(o["fx"]) == "blast":
		return
	var what := str({"crystal": "crystal", "bone": "bone", "void": "tendril"}.get(TelegraphFx.matter_of(str(o["fx"])), "rock"))
	_live.append({"owner": owner, "kind": "stuck", "node": _body(what, 0.8, col), "t": 0.0, "hit": delay, "end": delay + 0.05,
		"from": from, "to": to, "land": float(o["land"]), "yaw": _rng.randf() * TAU})


## 땅속을 달려오는 흙더미: 길을 따라 놓은 흙덩이가 앞머리가 지날 때 솟았다 가라앉는다.
func _under(owner: int, from: Vector3, to: Vector3, r: float, delay: float) -> void:
	var v := to - from
	var n := clampi(int(v.length() / 0.32) * 2, 6, 110)
	var side := Vector3(-v.z, 0, v.x).normalized()
	var rows: Array[Dictionary] = []
	for i in n:
		var u := float(i) / float(n)
		var wob := sin(u * v.length() * 1.3) * 0.35 * (1.0 - u)
		rows.append({"u": u, "p": from + v * u + side * (wob + _rng.randf_range(-0.55, 0.55)),
			"b": Basis.from_euler(Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf() * TAU, _rng.randf_range(-0.7, 0.7))),
			"s": _rng.randf_range(0.55, 1.15)})
	var mm := _many(boss._rock_meshes[0], boss._mats["rock"], n, from, to)
	_live.append({"owner": owner, "kind": "under", "node": mm, "t": 0.0, "hit": delay, "end": delay + 0.8, "rows": rows, "from": from,
		"to": to, "r": r, "puff": 0.0})


func _wall(owner: int, o: Dictionary) -> void:
	var c: Vector2 = o["center"]
	var d: Vector2 = o["dir"]
	var at := Vector3(c.x, 0.0, c.y)
	var fwd := Vector3(d.x, 0.0, d.y)
	var side := Vector3(-d.y, 0.0, d.x)
	var tint := _tint(str(o["fx"]))
	var what := str({"bone": "bone", "crystal": "crystal", "tendril": "tendril"}.get(str(tint[4]), "rock"))
	var ground := str(o.get("ground", ""))
	if ground in ["wax", "gate"]:   # 촛농은 말려 오고, 문지기의 문짝은 서서 밀려온다
		for seg: Array in TelegraphFx.wall_parts(o):
			var from := at + side * float(seg[0])
			if ground == "wax":
				var roll := WaxRoll.new()
				add_child(roll)
				roll.setup(from, fwd, float(seg[1]), float(o["length"]), float(o["speed"]))
				roll.add_to_group(&"reach_wall")
				continue
			var row := DoorRow.new()
			add_child(row)
			row.setup(from, fwd, float(seg[1]), float(o["length"]), float(o["speed"]), leaf)
			row.add_to_group(&"reach_wall")
		if ground == "gate":
			_live.append({"owner": owner, "kind": "scrape", "node": Node3D.new(), "t": 0.0, "hit": 1e9, "end": float(o["length"]) / float(o["speed"]),
				"speed": float(o["speed"]), "puff": 0.0, "at": at, "fwd": fwd, "side": side, "o": o})
			add_child(_live[-1]["node"] as Node3D)
		return
	if TelegraphFx.matter_of(str(o["fx"])) == "rune":   # 룬 벽: 땅에서 차례로 일어서는 새긴 돌판
		_slabs(owner, o, at, fwd, side)
		return
	var rows: Array[Dictionary] = []
	for seg: Array in TelegraphFx.wall_parts(o):
		var w := float(seg[1])
		var m := maxi(int(w / STEP), 1)
		for i in m:
			var s := float(seg[0]) - w * 0.5 + (float(i) + 0.5) * w / float(m)
			var a := 0.0
			while a < float(o["length"]):
				rows.append({"a": a, "p": at + fwd * (a + _rng.randf_range(-0.2, 0.2)) + side * (s + _rng.randf_range(-0.14, 0.14)),
					"b": Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))),
					"s": _rng.randf_range(0.75, 1.25)})
				a += 0.62
		var glow := boss._glow_node(boss._plane, boss._beam_tex, tint[1])   # 물마루 밑 빛
		glow.basis = Basis(Vector3.UP, -d.angle() + PI * 0.5).scaled(Vector3(w, 1.0, 2.2))
		add_child(glow)
		_live.append({"owner": owner, "kind": "crest", "node": glow, "t": 0.0, "hit": 1e9, "end": float(o["length"]) / float(o["speed"]),
			"at": at + side * float(seg[0]) + Vector3(0, 0.09, 0), "fwd": fwd, "speed": float(o["speed"]), "col": tint[1]})
	var mesh: Mesh = SpikeMesh.mesh(what) if what != "rock" else boss._rock_meshes[0]
	var mat: Material = SpikeMesh.material(what) if what != "rock" else _lit_rock(tint[1])
	var mm := _many(mesh, mat, rows.size(), at - side * float(o["width"]) * 0.5, at + fwd * float(o["length"]) + side * float(o["width"]) * 0.5)
	_live.append({"owner": owner, "kind": "wall", "node": mm, "t": 0.0, "hit": 1e9, "end": float(o["length"]) / float(o["speed"]) + 0.5,
		"rows": rows, "speed": float(o["speed"]), "rock": what == "rock", "puff": 0.0, "at": at, "fwd": fwd, "side": side, "o": o})


const SLAB := Vector3(1.05, 1.75, 0.24)   ## 새긴 돌판(너비·높이·두께)
const SLAB_ROW := 1.0                     ## 돌판 줄 사이(m)


## 돌판 줄: 판마다 앞뒤로 룬 홈이 켜져 있고, 앞면이 닿으면 일어섰다가 지나가면 땅으로 내려간다.
func _slabs(owner: int, o: Dictionary, at: Vector3, fwd: Vector3, side: Vector3) -> void:
	var rows: Array[Dictionary] = []
	var face := Basis(side, Vector3.UP, side.cross(Vector3.UP))
	for seg: Array in TelegraphFx.wall_parts(o):
		var w := float(seg[1])
		var m := maxi(roundi(w / SLAB.x), 1)
		for i in m:
			var s := float(seg[0]) - w * 0.5 + (float(i) + 0.5) * w / float(m)
			var a := 0.0
			while a < float(o["length"]):
				rows.append({"a": a, "p": at + fwd * a + side * s, "b": face.scaled_local(Vector3(w / float(m) / SLAB.x * 0.96, 1.0, 1.0)),
					"s": _rng.randf_range(0.86, 1.08)})
				a += SLAB_ROW
	var mm := _many(_slab_mesh(), null, rows.size(), at - side * float(o["width"]) * 0.5, at + fwd * float(o["length"]) + side * float(o["width"]) * 0.5)
	_live.append({"owner": owner, "kind": "wall", "node": mm, "t": 0.0, "hit": 1e9, "end": float(o["length"]) / float(o["speed"]) + 0.5,
		"rows": rows, "speed": float(o["speed"]), "rock": false, "slab": true, "puff": 0.0, "at": at, "fwd": fwd, "side": side, "o": o})


## 돌판 하나: 어두운 돌 + 앞뒤 룬 홈 + 윗모서리 빛(면 둘째 장). 발이 원점이다.
var _slab: ArrayMesh

func _slab_mesh() -> ArrayMesh:
	if _slab != null:
		return _slab
	var h := SLAB * 0.5
	var stone := SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bev := 0.10   # 윗모서리를 비스듬히 깎음
	_box(stone, Vector3(-h.x, -0.4, -h.z), Vector3(h.x, SLAB.y - bev, h.z))
	_box(stone, Vector3(-h.x + bev, SLAB.y - bev, -h.z * 0.6), Vector3(h.x - bev, SLAB.y, h.z * 0.6))
	stone.generate_normals()
	_slab = stone.commit()
	var body := (boss._mats["rock"] as StandardMaterial3D).duplicate() as StandardMaterial3D
	body.albedo_color = Color(0.40, 0.43, 0.50)   # 공방의 검푸른 돌
	body.roughness = 0.7
	_slab.surface_set_material(0, body)
	var lit := SurfaceTool.new()
	lit.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: float in [h.z + 0.006, -h.z - 0.006]:   # 세로 홈 하나와 가지 둘: 룬 글자 한 자
		for bar: Array in [[0.0, 0.20, 0.028, 1.30, 0.0], [0.0, 1.02, 0.024, 0.40, -0.8], [0.0, 0.66, 0.024, 0.40, 0.8], [-0.40, 0.10, 0.014, 1.45, 0.0], [0.40, 0.10, 0.014, 1.45, 0.0]]:
			_bar(lit, Vector3(float(bar[0]), float(bar[1]), z), float(bar[2]), float(bar[3]), float(bar[4]))
	lit.generate_normals()
	lit.commit(_slab)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var hot: Color = TelegraphFx.MATTER["rune"][1]
	m.albedo_color = Color(hot.r * 0.78, hot.g * 0.72, hot.b * 0.62)
	_slab.surface_set_material(1, m)
	return _slab


static func _box(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var c := [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z),
		Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)]
	for q: Array in [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7]]:
		for k: int in [0, 1, 2, 0, 2, 3]:
			var v: Vector3 = c[int(q[k])]
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.add_vertex(v)


static func _bar(st: SurfaceTool, at: Vector3, w: float, h: float, tilt: float) -> void:
	var r := Basis(Vector3.BACK, tilt)
	var c := [Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(w, h, 0), Vector3(-w, h, 0)]
	for k: int in [0, 1, 2, 0, 2, 3]:
		st.add_vertex(at + r * (c[k] as Vector3))


## 벽을 이루는 돌: 제 재질 빛이 스며 어두운 땅에서도 앞면이 읽힌다.
func _lit_rock(col: Color) -> Material:
	var key := "rock_%s" % col.to_html(false)
	if not boss._mats.has(key):
		var m := (boss._mats["rock"] as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.albedo_color = Color(0.62, 0.61, 0.62)
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.05
		boss._mats[key] = m
	return boss._mats[key]


func _hot_shard() -> Material:
	if not boss._mats.has("hot_shard"):
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/view/shaders/rune_shard.gdshader")
		m.set_shader_parameter(&"fine", 2.6)
		boss._mats["hot_shard"] = m
	return boss._mats["hot_shard"]


func _many(mesh: Mesh, mat: Material, n: int, a: Vector3, b: Vector3) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -5, 0)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	if mat != null:
		node.material_override = mat
	node.custom_aabb = AABB(a, Vector3.ZERO).expand(b).grow(3.0)
	add_child(node)
	return node


# ───────────────────────────── 움직이기 ─────────────────────────────

func _process(delta: float) -> void:
	for i in range(_live.size() - 1, -1, -1):
		var it := _live[i]
		it["t"] = float(it["t"]) + delta
		if float(it["t"]) >= float(it["end"]):
			(it["node"] as Node).queue_free()
			_live.remove_at(i)
			continue
		_place(it, float(it["t"]), delta)


func _place(it: Dictionary, t: float, delta: float) -> void:
	var node := it["node"] as Node3D
	var hit := float(it["hit"])
	match str(it["kind"]):
		"sky":
			_place_sky(it, node, t, hit)
		"stuck":
			var land := float(it["land"])
			var u := clampf(t / land, 0.0, 1.0)
			var from: Vector3 = it["from"]
			var to: Vector3 = it["to"]
			node.position = from.lerp(to + Vector3(0, 0.45, 0), u) + Vector3.UP * 12.0 * u * (1.0 - u)
			node.basis = Basis(Vector3.UP, float(it["yaw"])) * Basis(Vector3.RIGHT, (1.0 - u) * 7.0 + 0.2)
			(node.get_node("tail") as Node3D).visible = u < 1.0
		"blink":
			var land := float(it["land"])
			var u := clampf((t - land) / maxf(hit - land, 0.01), 0.0, 1.0)
			var beat := 0.5 - 0.5 * cos(TAU * (u * 2.0 + u * u * 4.0))   # 2 → 10Hz쯤으로 빨라짐
			_alpha(node, it["col"], (0.25 + 0.5 * u) * beat if t > land else 0.0)
			var s := float(it["r"]) * lerpf(0.5, 1.5, u)
			node.scale = Vector3(s, 1.0, s)
		"under":
			_place_under(it, node as MultiMeshInstance3D, t, hit, delta)
		"crest":
			node.position = (it["at"] as Vector3) + (it["fwd"] as Vector3) * float(it["speed"]) * t
			_alpha(node, it["col"], 0.9 * clampf(t / 0.1, 0.0, 1.0) * clampf((float(it["end"]) - t) / 0.2, 0.0, 1.0))
		"wall":
			_place_wall(it, node as MultiMeshInstance3D, t, delta)
		"scrape":
			_wall_dust(it, float(it["speed"]) * t, delta)


func _alpha(node: Node3D, col: Color, a: float) -> void:
	((node as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, a)


func _place_sky(it: Dictionary, node: Node3D, t: float, hit: float) -> void:
	var to: Vector3 = it["to"]
	var from: Vector3 = it["from"]
	var up := float(it["up"])
	var size := float(it["size"])
	var tail := node.get_node("tail") as Node3D
	var turn := Basis(Vector3.UP, float(it["yaw"])) * Basis(Vector3.BACK, float(it["tilt"]))
	node.visible = true
	tail.visible = true
	tail.scale = Vector3((0.35 if str(it["what"]) == "arrow" else 1.5) * size, 5.0, 1.0)
	if t < up:   # 쏘아 올림: 뾰족한 끝이 위
		var u := t / up
		node.position = from + Vector3.UP * UP_Y * u * u + (to - from) * Vector3(0.12, 0, 0.12) * u
		node.basis = turn * Basis(Vector3.RIGHT, PI)
		tail.position = Vector3(0, 2.6, 0)   # 뒤집힌 몸이라 아래로 끌린다
	elif t < hit - FALL:
		node.visible = false
	elif t < hit:
		var u := (t - hit + FALL) / FALL
		node.position = to + Vector3.UP * (UP_Y * (1.0 - u * u) + 0.8 * size)
		node.basis = turn
		tail.position = Vector3(0, 2.8, 0)
	else:        # 박혔다가 가라앉음
		var u := clampf((t - hit - 0.45) / 0.4, 0.0, 1.0)
		node.position = to + Vector3.UP * (0.8 * size - u * 2.6 * size)
		tail.visible = false


func _place_under(it: Dictionary, node: MultiMeshInstance3D, t: float, hit: float, delta: float) -> void:
	var head := clampf(t / hit, 0.0, 1.0)
	head = head * head * 0.35 + head * 0.65     # 끝으로 갈수록 빨라짐
	var gone := clampf((t - hit) / 0.7, 0.0, 1.0)
	var rows: Array[Dictionary] = it["rows"]
	var span := (it["to"] as Vector3).distance_to(it["from"] as Vector3)
	for i in rows.size():
		var row := rows[i]
		var past := (head - float(row["u"])) * span      # 앞머리가 지나간 거리
		var h := 0.0
		if past > -0.4:
			h = smoothstep(-0.4, 0.25, past) * lerpf(1.0, 0.65, smoothstep(0.5, 5.0, past)) * (1.0 - gone)
		var s := float(row["s"]) * maxf(h, 0.001)
		node.multimesh.set_instance_transform(i, Transform3D((row["b"] as Basis).scaled(Vector3.ONE * s),
			(row["p"] as Vector3) + Vector3.UP * (h * 0.5 - 0.28)))
	it["puff"] = float(it["puff"]) - delta
	if float(it["puff"]) <= 0.0 and t < hit and boss.impact != null:
		it["puff"] = 0.09
		boss.impact.dust((it["from"] as Vector3).lerp(it["to"], head), 1, 0.35, 1.6, 1.0, 0.45, Vector3.UP, 0.05)


func _place_wall(it: Dictionary, node: MultiMeshInstance3D, t: float, delta: float) -> void:
	var front := float(it["speed"]) * t
	var rows: Array[Dictionary] = it["rows"]
	var rock := bool(it["rock"])
	var slab := it.has("slab")
	for i in rows.size():
		var row := rows[i]
		var past := front - float(row["a"])
		if past < -1.2 or past > 3.0:
			continue
		var h := smoothstep(-0.7, 0.0, past) * (1.0 - smoothstep(0.35, 1.7, past))
		var s := float(row["s"])
		var b := row["b"] as Basis
		if slab:   # 돌판은 줄지 않고 땅에서 그대로 올라왔다 내려간다
			node.multimesh.set_instance_transform(i, Transform3D(b, (row["p"] as Vector3) + Vector3.UP * (SLAB.y * s * (h - 1.0) - 0.02 - 0.5 * (1.0 - h))))
			continue
		if rock:
			b = b.scaled(Vector3(1.0, 2.7, 1.0) * s * maxf(h, 0.001))
		else:
			b = b.scaled(Vector3(0.26, 1.9 * maxf(h, 0.001), 0.26) * s)
		node.multimesh.set_instance_transform(i, Transform3D(b, (row["p"] as Vector3) + Vector3.UP * (h * (0.9 if rock else 0.95 * s) - 0.3)))
	_wall_dust(it, front, delta)


## 벽 앞면이 땅을 긁는 먼지.
func _wall_dust(it: Dictionary, front: float, delta: float) -> void:
	it["puff"] = float(it["puff"]) - delta
	if float(it["puff"]) <= 0.0 and boss.impact != null and front < float((it["o"] as Dictionary)["length"]):
		it["puff"] = 0.07
		for seg: Array in TelegraphFx.wall_parts(it["o"]):
			var s := float(seg[0]) + _rng.randf_range(-0.5, 0.5) * float(seg[1])
			boss.impact.dust((it["at"] as Vector3) + (it["fwd"] as Vector3) * front + (it["side"] as Vector3) * s, 1, 0.3, 1.8, 1.1, 0.45, it["fwd"], 0.05)
