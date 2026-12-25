class_name ColossusView
extends Node3D
## 공방의 파수 거상 싸움의 물건들(g1.3.244): 머리 위에 떠 있는 「다음 할 일」 판 넷 · 가슴 핵의 빛.
## 판은 지금 하는 일 = 밝게, 다음 = 보통, 끝난 일 = 꺼짐, 등 뒤를 쳐서 빠진 일 = 금 가고 식은 판. 규칙은 정하지 않는다(BossRules cfg.queue).

const GOLD := Color(1.0, 0.78, 0.4)
const COLD := Color(0.42, 0.4, 0.38)
const PLATE := 0.86            ## 판 한 변(m)
const GAP := 0.24

var view: EnemyView
var _plates: Array[MeshInstance3D] = []
var _drop: Array[float] = []    ## 빠진 뒤 지난 시간(-1 = 안 빠짐)
var _shown := -1
var _lamp: OmniLight3D
static var _tex: Dictionary = {}


func setup(v: EnemyView) -> void:
	view = v
	for i in 4:
		var q := QuadMesh.new()
		q.size = Vector2(PLATE, PLATE)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.render_priority = 3
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_plates.append(mi)
		_drop.append(-1.0)
	_lamp = OmniLight3D.new()
	# 몸에만 닿는 차고 밝은 빛(g1.3.639): 누런 빛이 바닥까지 비춰 돌 몸과 돌 바닥이 한 덩이로 보였다
	_lamp.light_color = Color(0.78, 0.88, 1.0)
	_lamp.light_energy = 11.0
	_lamp.light_cull_mask = CharacterModel.ACTOR_LAYER
	_lamp.light_volumetric_fog_energy = 0.0   # 등이 안개를 비춰 몸 앞에 뿌연 막이 한 겹 끼던 것
	_lamp.omni_range = 14.0
	_lamp.omni_attenuation = 1.0
	_lamp.shadow_enabled = false
	add_child(_lamp)


func on_event(e: Dictionary) -> void:
	if e["kind"] == &"plan_cut":
		_drop[int(e["slot"])] = 0.0


func _process(delta: float) -> void:
	if not is_instance_valid(view) or view.enemy == null:
		return
	var e := view.enemy
	var f := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_lamp.position = view.global_position + f * 3.2 + Vector3(1.4, 6.2, 1.4)
	var on := e.plan.size() == 4 and e.state != Enemy.State.DEAD and e.state != Enemy.State.IDLE and e.state != Enemy.State.RETURN
	if e.plan_n != _shown:
		_shown = e.plan_n
		for i in 4:
			_drop[i] = -1.0
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var right := cam.global_basis.x
	var up := cam.global_basis.y
	var mid := _over_head(cam)
	mid = _clear_of_bark(cam, mid)
	var busy := e.state == Enemy.State.MOVE and str(e.move.get("id", "")) == (e.plan[e.plan_at()] if on else "")
	for i in 4:
		var p := _plates[i]
		p.visible = on
		if not on:
			continue
		var m := p.material_override as StandardMaterial3D
		var cut := _drop[i] >= 0.0
		if not cut:
			m.albedo_texture = glyph(str((e._move_def(e.plan[i]) as Dictionary).get("glyph", "")), false)
		var done := i < e.plan_at()
		var now := i == e.plan_at()
		var size := 1.0
		var tint := GOLD * 0.8
		if cut:
			_drop[i] += delta
			m.albedo_texture = glyph("", true)
			tint = COLD
			size = 1.0 + 0.25 * exp(-_drop[i] * 7.0) * cos(_drop[i] * 40.0)
		elif done:
			tint = COLD * 0.8
			size = 0.8
		elif now:
			tint = GOLD * (1.35 if busy else 1.05)
			size = 1.3
		tint.a = 0.4 if done and not cut else 1.0
		m.albedo_color = m.albedo_color.lerp(tint, minf(delta * 9.0, 1.0))
		p.scale = p.scale.lerp(Vector3.ONE * size, minf(delta * 9.0, 1.0))
		p.global_basis = cam.global_basis.scaled(p.scale)
		p.global_position = mid + right * ((i - 1.5) * (PLATE + GAP)) + up * (0.12 if now else 0.0)


## 판이 뜰 자리: 등 고리 바로 위. 화면 위쪽(보스 이름과 생명 줄, 그 아래 규칙 안내 한 줄)에 걸리면 그 아래까지만 올린다.
func _over_head(cam: Camera3D) -> Vector3:
	var at := view.global_position + Vector3.UP * 6.4
	var size := get_viewport().get_visible_rect().size
	var on := cam.unproject_position(at)
	var top := size.y * 0.262
	if on.y < top:
		return cam.project_position(Vector2(on.x, top), -(cam.global_transform.affine_inverse() * at).z)
	return at


## 말과 겹칠 때만 판이 옆으로 비켜선다(g1.3.639). 아래로 내리면 판 넷이 보스 몸통을 가렸다.
func _clear_of_bark(cam: Camera3D, mid: Vector3) -> Vector3:
	var box := view.bark_size()
	if box == Vector2.ZERO:
		return mid
	var right := cam.global_basis.x
	var off := mid - view.bark_foot()
	var half := (PLATE + GAP) * 2.0 + 0.2
	var dx := off.dot(right)
	var dy := off.dot(cam.global_basis.y)
	if absf(dx) > half + box.x * 0.5 or dy < -PLATE or dy > box.y + PLATE:
		return mid
	return mid + right * ((half + box.x * 0.5) * (1.0 if dx >= 0.0 else -1.0) - dx)


## 일마다 다른 무늬 하나(기술이 바닥에 그리는 모양 그대로): 원판·고리·부채·십자·점 셋·막대 셋. 빠진 칸은 금 간 판.
static func glyph(kind: String, cut: bool) -> ImageTexture:
	var key := kind + ("x" if cut else "")
	if _tex.has(key):
		return _tex[key]
	const S := 96
	var img := Image.create(S, S, true, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var p := Vector2(x + 0.5, y + 0.5) / S * 2.0 - Vector2.ONE
			var box := maxf(absf(p.x), absf(p.y))
			var corner := absf(p.x) + absf(p.y)
			var inside := box < 0.94 and corner < 1.6      # 모서리를 친 쇠판
			var rim := inside and (box > 0.84 or corner > 1.48)
			var d := p.length()
			var on := false
			match kind:
				"disc":
					on = d < 0.5
				"ring":
					on = d > 0.36 and d < 0.58
				"fan":
					var q := p - Vector2(0.0, 0.52)
					on = q.length() < 1.02 and q.length() > 0.16 and absf(q.angle_to(Vector2.UP)) < 0.68 and fposmod(q.angle_to(Vector2.UP) + 0.68, 0.46) < 0.32
				"cross":
					on = (absf(p.x) < 0.13 or absf(p.y) < 0.13) and box < 0.62
				"dots":
					for c: Vector2 in [Vector2(0, -0.34), Vector2(-0.36, 0.28), Vector2(0.36, 0.28)]:
						on = on or p.distance_to(c) < 0.21
				"bars":
					for c: float in [-0.42, 0.0, 0.42]:
						on = on or (absf(p.x - c) < 0.12 and absf(p.y + c * 0.55) < 0.26)
			var a := 0.0
			var v := 0.0
			if inside:
				a = 0.82
				v = 0.1
			if rim:
				a = 1.0
				v = 0.55
			if on:
				a = 1.0
				v = 1.0
			if cut and inside:   # 가로지른 금
				var w := absf(p.y - p.x * 0.7 - 0.12 * sin(p.x * 9.0))
				if w < 0.07:
					a = 0.0
				elif w < 0.12:
					v = 0.8
			img.set_pixel(x, y, Color(v, v, v, a))
	img.generate_mipmaps()
	_tex[key] = ImageTexture.create_from_image(img)
	return _tex[key]
