class_name DeepLawView
extends Node3D
## 깊은 던전 넷의 규칙 그림(규칙 = DeepLaws). 두드린 벽의 울림과 비치는 적, 규정을 어긴 자리의 빛줄기, 늦은 그림자, 소리를 담은 결정의 빛.

const ORE := Color(0.35, 0.95, 0.85)
const LAW_GOLD := Color(1.0, 0.86, 0.55)
const SHADE := Color(0.55, 0.32, 0.72)
const RED := Color(1.0, 0.25, 0.16)
const GHOST_SHADER: Shader = preload("res://src/view/shaders/ghost.gdshader")
const OWNER := -7000                 ## 예고 그림 주인 번호(적 id와 겹치지 않게)

var fx: CombatFx
var vfx: VfxKit
var rune_fx: RuneFx            ## 황혼 불(WorldView가 넣음)
var views: Dictionary = {}           ## 적 id → EnemyView(WorldView의 것)
var clips: Array = []                ## 그림자가 따라 할 평타 동작(ActorView.COMBO_CLIPS)
var _seen: Array[Dictionary] = []    ## 벽 너머로 비치는 적의 몸 {id, mi, t}
var _see_mat: StandardMaterial3D
var _shade: CharacterModel           ## 늦은 그림자의 몸(이 규칙이 있는 균열에서만 만든다)
var _shade_mat: StandardMaterial3D
var _shade_rim: ShaderMaterial       ## 가장자리의 보랏빛
var _shade_t := 9.0
var _beat := 0
var _hum: Array[Dictionary] = []     ## 두드린 벽 {p, out, t, next}
var _rings: Array[MeshInstance3D] = []
var _n := 0


func clear_all() -> void:
	for g in _seen:
		_unsee(g)
	_seen.clear()
	if _shade != null:
		_shade.free()
		_shade = null
	_hum.clear()
	for r in _rings:
		r.free()
	_rings.clear()


## 사건 하나. 돌려줌 = 화면을 흔들 세기.
func on_event(e: Dictionary) -> float:
	match e["kind"]:
		&"law_knock":
			var p := _v3(e["pos"], 1.3)
			fx.shock(_v3(e["pos"], 0.1), 7.0, 0.7, ORE)
			vfx.star(p, ORE, 2.4, 0.25, 4.0)
			vfx.light(p, ORE, 3.0, 8.0, 0.6)
			_hum.append({"p": e["pos"], "out": e["out"], "t": float(e["time"]), "next": 0.6})
			for id: int in e["foes"]:
				_see(id, float(e["show"]))
			return 0.08
		&"law_burst":
			var at := _v3(e["pos"], 0.9)
			var out: Vector2 = e["out"]
			fx.ash_burst(at, 1.2, 2.2)
			vfx.sparks(at, Vector3(out.x, 0.4, out.y), Color(0.75, 0.62, 0.45), 30, 9.0, 55.0, 0.6, 0.5)
			fx.shock(_v3(e["pos"], 0.1), 4.0, 0.4, Color(0.8, 0.65, 0.45))
			return 0.3
		&"law_beam_warn":
			_n = (_n + 1) % 64
			fx.telegraph_order(OWNER - _n, {"shape": "circle", "center": e["pos"], "dir": Vector2.RIGHT, "r": e["r"]}, float(e["time"]))
			vfx.beam(_v3(e["pos"], 9.0), _v3(e["pos"], 6.5), Color(LAW_GOLD, 1.0), 0.12, float(e["time"]))
		&"law_beam":
			vfx.beam(_v3(e["pos"], 11.0), _v3(e["pos"], 0.05), Color(LAW_GOLD, 3.0), float(e["r"]) * 0.7, 0.28)
			fx.shock(_v3(e["pos"], 0.1), float(e["r"]) * 1.3, 0.35, LAW_GOLD)
			vfx.light(_v3(e["pos"], 1.2), LAW_GOLD, 4.0, 7.0, 0.3)
			return 0.1
		&"delayed_strike":
			if str(e["sub"]) == "late_shadow":
				var from: Vector2 = e["pos"]
				var dir: Vector2 = e["dir"]
				_act(from, dir)
				var reach := clampf(float(e["radius"]) + 0.6, 1.8, 4.5)
				if rune_fx != null and rune_fx.solid():   # 흰 부채꼴 대신 칼이 지나간 길을 따라 타오르는 황혼 불(연기 +3)
					rune_fx.volume(RuneFx.Vol.BLADE, _v3(from, 0.0), Vector3(dir.x, 0, dir.y), Vector3(reach * 1.2, 1.7, reach * 1.2), 0.42, 0.6, 3.5, deg_to_rad(130.0), reach)
					rune_fx.light(_v3(from + dir * reach * 0.5, 0.9), SHADE, 2.0, reach + 2.0, 0.35)
				else:
					fx.slash(_v3(from, 0.0), dir, 0, reach, 130.0, SHADE, 1.3)
		&"law_shadow_kept":
			vfx.sparks(_v3(e["pos"], 0.3), Vector3.UP, SHADE, 16, 3.0, 70.0, 0.9, 0.4)
		&"law_pour":
			var a: Vector2 = e["pos"]
			var b: Vector2 = e["to"]
			vfx.beam(_v3(a, 1.2), _v3(b, 0.9), Color(0.9, 0.6, 1.0, 3.0), float(e["width"]) * 0.55, 0.45)
			var d := (b - a).normalized()
			for k in 5:
				fx.shock(_v3(a + d * (1.5 + 2.4 * float(k)), 0.1), float(e["width"]) * 0.55, 0.35, Color(0.8, 0.5, 1.0), 0.04 * float(k))
			vfx.sparks(_v3(a, 1.2), Vector3(d.x, 0.2, d.y), Color(0.85, 0.6, 1.0), 26, 12.0, 24.0, 0.7, 0.4)
			if bool(e["broken"]):
				fx.ash_burst(_v3(a, 1.0), 1.6, 1.8)
			return 0.2
		&"law_red_warn":
			fx.telegraph_order(OWNER - 100 - int(e["i"]), e["o"], float(e["time"]))
		&"law_red":
			var r0: Vector2 = e["pos"]
			vfx.beam(_v3(r0, 1.1), _v3(r0 + (e["dir"] as Vector2) * float(e["length"]), 0.9), Color(RED, 3.0), float(e["width"]) * 0.5, 0.35)
			return 0.15
	return 0.0


func tick(delta: float, world: World) -> void:
	for i in range(_seen.size() - 1, -1, -1):
		_seen[i]["t"] = float(_seen[i]["t"]) - delta
		if float(_seen[i]["t"]) <= 0.0:
			_unsee(_seen[i])
			_seen.remove_at(i)
	if _see_mat != null:
		_see_mat.albedo_color.a = 0.32 + 0.14 * sin(world.time * 7.0)
	if world.laws.kind == "shadow" and _shade == null:
		_make_shade()
	if _shade != null and _shade.visible:
		_shade_t += delta
		var k := minf(_shade_t * 14.0, 1.0) * (1.0 - smoothstep(0.35, 0.8, _shade_t))
		_shade_mat.albedo_color.a = 0.8 * k
		_shade_rim.set_shader_parameter(&"fade", k)
		if _shade_t > 0.8:
			_shade.visible = false
			_shade.process_mode = Node.PROCESS_MODE_DISABLED
	for i in range(_hum.size() - 1, -1, -1):   # 벽 속에서 가까워지는 두드림: 점점 빨라진다
		var h := _hum[i]
		h["t"] = float(h["t"]) - delta
		h["next"] = float(h["next"]) - delta
		if float(h["t"]) <= 0.0:
			_hum.remove_at(i)
		elif float(h["next"]) <= 0.0:
			h["next"] = 0.12 + float(h["t"]) * 0.13
			var out: Vector2 = h["out"]
			vfx.sparks(_v3(h["p"], 1.4), Vector3(out.x, 0.1, out.y), Color(0.72, 0.62, 0.48), 5, 3.2, 40.0, 0.35, 0.3)
	_tick_stones(world)


func _tick_stones(world: World) -> void:
	var list := world.laws.stones
	while _rings.size() < list.size():
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE * 2.0
		mi.mesh = pm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = _soft()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = _v3(list[_rings.size()]["p"], 0.06)
		add_child(mi)
		_rings.append(mi)
	for i in list.size():
		var s := list[i]
		var k := world.laws.charge(world, s)
		var hot := float(s["aim"]) > 0.0 or int(s["red_n"]) >= 2
		_rings[i].visible = k > 0.02 or hot
		if not _rings[i].visible:
			continue
		_rings[i].scale = Vector3.ONE * lerpf(1.6, 3.4, k)
		var pulse := 0.8 + 0.2 * sin(world.time * (4.0 + 6.0 * k))
		(_rings[i].material_override as StandardMaterial3D).albedo_color = Color(RED if hot else Color(0.75, 0.5, 1.0), clampf(0.25 + 0.75 * k, 0.0, 1.0) * pulse)


## 벽 너머의 적을 비춘다: 그 적의 몸 윤곽이 벽을 뚫고 보인다.
func _see(id: int, sec: float) -> void:
	var v: EnemyView = views.get(id)
	if v == null or v.model == null:
		return
	if _see_mat == null:
		_see_mat = StandardMaterial3D.new()
		_see_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_see_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_see_mat.no_depth_test = true
		_see_mat.albedo_color = Color(ORE, 0.4)
	var list: Array = []                 # [그물, 비추기 전에 씌워 있던 것(테두리)]
	for c: Node in v.model.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.material_overlay != _see_mat:
			list.append([mi, mi.material_overlay])
			mi.material_overlay = _see_mat
	_seen.append({"mi": list, "t": sec})


func _unsee(one: Dictionary) -> void:
	for pair: Array in one["mi"]:
		if is_instance_valid(pair[0]) and (pair[0] as MeshInstance3D).material_overlay == _see_mat:
			(pair[0] as MeshInstance3D).material_overlay = pair[1]


func _make_shade() -> void:
	_shade = CharacterModel.new()
	add_child(_shade)
	_shade.setup(true)
	_shade_mat = StandardMaterial3D.new()
	_shade_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shade_mat.albedo_color = Color(0.05, 0.03, 0.08, 0.7)
	_shade_rim = ShaderMaterial.new()
	_shade_rim.shader = GHOST_SHADER
	_shade_rim.set_shader_parameter(&"color", Color(0.2, 0.09, 0.34))   # 밝으면 네온 테두리로 읽힌다 → 몸 전체가 보랏빛으로 비치는 정도만
	_shade_rim.set_shader_parameter(&"core", 0.55)
	for c: Node in _shade.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).material_override = _shade_mat
		(c as MeshInstance3D).material_overlay = _shade_rim
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shade.visible = false
	_shade.process_mode = Node.PROCESS_MODE_DISABLED


## 그림자가 내가 서 있던 자리에서 그 공격을 따라 한다.
func _act(at: Vector2, dir: Vector2) -> void:
	if _shade == null or clips.is_empty():
		return
	var clip: Dictionary = clips[_beat % clips.size()]
	_beat += 1
	_shade.visible = true
	_shade.process_mode = Node.PROCESS_MODE_INHERIT
	_shade.position = _v3(at, 0.0)
	_shade.rotation.y = -dir.angle()
	_shade.play_from(str(clip["anim"]), maxf(float(clip["hit"]) - 0.06, float(clip["from"])), 1.0, 0.0)
	_shade.set_one_hand(bool(clip["one_hand"]))
	if rune_fx != null and rune_fx.solid():   # 발밑에서 황혼 불이 피어 그림자가 선다
		rune_fx.volume(RuneFx.Vol.BURST, _v3(at, 0.0), Vector3(dir.x, 0, dir.y), Vector3(0.7, 1.2, 0.7), 0.5, 0.3, 3.5)
	_shade_t = 0.0


static var _dot: GradientTexture2D

static func _soft() -> GradientTexture2D:
	if _dot == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		_dot = GradientTexture2D.new()
		_dot.gradient = g
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
	return _dot


static func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)
