class_name RuneGlyphFx
extends Node3D
## 룬 문자 연출(g1.3.125, 룬 문자 스킬 기준서 v3 4-2): 스킬 규칙에 glyph가 있으면
##   1) 쓰기 — 판정 WRITE초 전부터 획이 공중(가슴 높이)에 빛으로 그어지고(끝에 불꽃 머리),
##   2) 새겨짐 — 판정 순간 그 획이 땅으로 내려앉아 밝게 번쩍이며 판정 자리(획 = 판정, World 'stroke')를 그대로 그리고,
##   3) 남음 — 잿불 자국으로 STAY초 남아 깜박이다 재로 식는다.
## 획 자리 = 규칙의 strikes[i].a·b(바라보는 쪽 기준 [앞, 오른쪽] m). 겉모양만 — 판정은 World.strike_area.

const WRITE := 0.16        ## 한 획을 공중에 긋는 시간(초)
const DROP := 0.07         ## 공중 → 땅으로 내려앉는 시간
const STAY := 2.2          ## 땅에 남는 시간
const AIR_Y := 1.45
const HOT := Color(1.0, 0.78, 0.42)
const EMBER := Color(1.0, 0.42, 0.1)

var world: World
var _tex: Texture2D
var _strokes: Array[Dictionary] = []   ## {core, glow, a, b, t_hit, born, width}
var _cast_id := -1                       ## 지금 연출 중인 시전(행동이 다시 시작되면 새로)
var _last_act_t := 0.0
var _light: OmniLight3D
var _lit := 0.0


func setup(w: World) -> void:
	world = w
	_tex = _make_tex()
	_light = OmniLight3D.new()
	_light.light_color = EMBER
	_light.omni_range = 7.0
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	add_child(_light)


## 획 결: 가로(길이) 끝은 가늘게, 세로(폭)는 가운데가 밝은 부드러운 띠.
func _make_tex() -> Texture2D:
	var w := 128
	var h := 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for x in w:
		var u := float(x) / float(w - 1)
		var taper := clampf(minf(u, 1.0 - u) / 0.08, 0.0, 1.0)
		for y in h:
			var v := absf(float(y) / float(h - 1) - 0.5) * 2.0
			var k := exp(-v * v * 5.0) * taper
			img.set_pixel(x, y, Color(1, 1, 1, k))
	return ImageTexture.create_from_image(img)


func _ribbon(col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = _tex
	m.albedo_color = col
	m.no_depth_test = false
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _glyph_def(pl: Player) -> Dictionary:
	if pl.act != Player.Act.SKILL:
		return {}
	var d: Dictionary = pl.skills.get(pl.skill_key, {})
	return d if d.has("glyph") else {}


func render(_alpha: float) -> void:
	if world == null:
		return
	var dt := 1.0 / 60.0
	var pl := world.player
	var def := _glyph_def(pl)
	if not def.is_empty():
		if _cast_id < 0 or pl.act_t < _last_act_t:
			_begin(pl, def)
		_last_act_t = pl.act_t
	else:
		_cast_id = -1
		_last_act_t = 0.0
	var sum := 0.0
	var keep: Array[Dictionary] = []
	for s in _strokes:
		s["age"] = float(s["age"]) + dt
		var since_hit := float(s["age"]) - float(s["t_hit"])   # 새겨진 뒤 흐른 초(음수 = 아직 쓰는 중)
		var a: Vector3 = s["a"]
		var b: Vector3 = s["b"]
		var core: MeshInstance3D = s["core"]
		var glow: MeshInstance3D = s["glow"]
		var w := float(s["width"])
		if since_hit < 0.0:
			# 쓰기: 공중에 획이 a → b로 자라남
			var k := clampf((float(s["age"]) - (float(s["t_hit"]) - WRITE - DROP)) / WRITE, 0.0, 1.0)
			if k <= 0.0:
				core.visible = false
				glow.visible = false
				keep.append(s)
				continue
			var y := AIR_Y
			if float(s["age"]) > float(s["t_hit"]) - DROP:   # 내려앉음
				y = lerpf(AIR_Y, 0.06, clampf((float(s["age"]) - (float(s["t_hit"]) - DROP)) / DROP, 0.0, 1.0))
			_place(core, a, a.lerp(b, k), y, w * 0.14, HOT, 1.4)
			_place(glow, a, a.lerp(b, k), y, w * 0.6, EMBER, 0.5)
			sum += 0.6
		else:
			if since_hit > STAY:
				core.queue_free()
				glow.queue_free()
				continue
			# 새겨짐: 처음 0.12초 크게 번쩍 → 잿불로 식으며 깜박
			var flash := clampf(1.0 - since_hit / 0.18, 0.0, 1.0)
			var cool := clampf(1.0 - since_hit / STAY, 0.0, 1.0)
			var flick := 0.85 + 0.15 * sin(since_hit * 23.0 + float(s["seed"]))
			var hot := HOT.lerp(EMBER, clampf(since_hit / 0.5, 0.0, 1.0))
			_place(core, a, b, 0.05, w * (0.12 + 0.2 * flash), hot, (0.9 + 2.2 * flash) * cool * flick)
			_place(glow, a, b, 0.04, w * (0.55 + 0.7 * flash), EMBER, (0.22 + 1.0 * flash) * cool * cool * flick)
			sum += (0.4 + 2.5 * flash) * cool
		keep.append(s)
	_strokes = keep
	_lit = move_toward(_lit, minf(sum, 3.0), dt * 12.0)
	_light.light_energy = _lit * 1.6
	_light.visible = _lit > 0.02
	if not _strokes.is_empty():
		var c := Vector3.ZERO
		for s in _strokes:
			c += ((s["a"] as Vector3) + (s["b"] as Vector3)) * 0.5
		_light.position = c / float(_strokes.size()) + Vector3(0, 1.0, 0)


func _begin(pl: Player, def: Dictionary) -> void:
	_cast_id = maxi(_cast_id, 0) + 1
	var dir := pl.skill_dir.normalized()
	var side := Vector2(-dir.y, dir.x)
	var o := pl.pos
	var i := 0
	for st: Dictionary in def.get("strikes", []):
		if str(st.get("shape", "")) != "stroke":
			continue
		var pa: Array = st["a"]
		var pb: Array = st["b"]
		var a2 := o + dir * float(pa[0]) + side * float(pa[1])
		var b2 := o + dir * float(pb[0]) + side * float(pb[1])
		_strokes.append({"core": _ribbon(HOT), "glow": _ribbon(EMBER), "a": Vector3(a2.x, 0, a2.y), "b": Vector3(b2.x, 0, b2.y),
			"t_hit": float(st["t"]), "age": pl.act_t, "width": float(st.get("width", 1.4)), "seed": float(i) * 1.7})
		i += 1


func _place(mi: MeshInstance3D, a: Vector3, b: Vector3, y: float, width: float, col: Color, energy: float) -> void:
	var d := b - a
	var length := Vector2(d.x, d.z).length()
	if length < 0.02:
		mi.visible = false
		return
	mi.visible = true
	mi.position = (a + b) * 0.5 + Vector3(0, y, 0)
	mi.rotation = Vector3(0, -atan2(d.z, d.x), 0)
	mi.scale = Vector3(length, 1, maxf(width, 0.01))
	var m := mi.material_override as StandardMaterial3D
	m.albedo_color = Color(col.r * energy, col.g * energy, col.b * energy, clampf(energy, 0.0, 1.0))


func clear_all() -> void:
	for s in _strokes:
		(s["core"] as Node).queue_free()
		(s["glow"] as Node).queue_free()
	_strokes.clear()
	_cast_id = -1
