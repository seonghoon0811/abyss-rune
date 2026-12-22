class_name RuneGlyphFx
extends Node3D
## 룬 문자 연출(g1.3.125, 룬 문자 스킬 기준서 v3 4-2 — 성훈 님 12-21 15:55 「한 번 휘둘렀는데 선이 따로 두 개? 모션에 맞게,
## 두 번 긋고 땅 터지는 건 개연성이 없다」로 다시 지음):
##   1) 새김 — 베기 하나 = 획 하나. 규칙 strikes 중 stroke: true인 판정의 앞뒤(WRITE초 전 ~ 판정 + TAIL초) 동안
##      **실제 칼날이 지나간 자리**(칼끝 쪽 띠)를 프레임마다 받아 적어, 그 궤적 그대로 공중에 빛 획이 남는다.
##   2) 다 새겨짐 — 마지막 획 뒤 글자 전체가 한 번 번쩍(완성).
##   3) 날아감 — 규칙의 proj(style glyph_*) 탄이 나가면, 새긴 글자가 통째로 그 탄을 따라 앞으로 날아가며 지나는 적을 가른다.
##      탄이 끝나면 글자가 불티로 흩어진다. 땅을 터뜨리지 않는다(글자가 한 일만 보인다).

const WRITE := 0.2         ## 판정 몇 초 전부터 칼날 궤적을 적나(감는 끝 ~ 휘두름)
const TAIL := 0.06         ## 판정 뒤 조금 더(칼이 끝까지 지나감)
const HOT := Color(1.0, 0.8, 0.48)
const EMBER := Color(1.0, 0.45, 0.12)
const LO_K := 0.72         ## 칼날 위 획 띠 아래 끝(칼밑 0 ~ 칼끝 1)
const BLADE_LO := 0.55
const BLADE_HI := 1.6

var world: World
var player_view: ActorView
var _tex: Texture2D
var _strokes: Array[Dictionary] = []   ## {pts: [[inner, outer]...], core: MeshInstance3D, glow, t0, t1}
var _glyph_t := -1.0                    ## 다 새겨진 뒤 흐른 초(-1 = 아직)
var _fly_id := -1                       ## 따라가는 탄 id
var _fly_from := Vector2.ZERO
var _fly_off := Vector3.ZERO
var _fade := 0.0                        ## 1 = 밝음, 흩어지며 0
var _active_key: StringName = &""
var _last_act_t := 0.0
var _light: OmniLight3D


func setup(w: World, pv: ActorView) -> void:
	world = w
	player_view = pv
	_tex = _make_tex()
	_light = OmniLight3D.new()
	_light.light_color = EMBER
	_light.omni_range = 6.5
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)


## 획 결: 길이(u) 끝은 가늘게, 폭(v)은 칼끝 쪽(v=1)이 밝게.
func _make_tex() -> Texture2D:
	var w := 64
	var h := 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for x in w:
		var u := float(x) / float(w - 1)
		var taper := clampf(minf(u, 1.0 - u) / 0.12, 0.0, 1.0)
		for y in h:
			var v := float(y) / float(h - 1)
			var k := exp(-pow((v - 0.7) / 0.28, 2.0)) * taper
			img.set_pixel(x, y, Color(1, 1, 1, k))
	return ImageTexture.create_from_image(img)


## g1.3.130: 핵 띠는 빛 띠 셰이더(HDR 흰 핵 + 색 가장자리, VfxKit 잔상 띠와 같은 것) — 옛 판은 밝기 1 아래 평평한 띠라 번지지 않았다.
const RIBBON_SHADER: Shader = preload("res://src/view/shaders/fx_ribbon.gdshader")
const NOISE: Texture2D = preload("res://assets/fx/trail_noise.png")


func _strip(core := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = ImmediateMesh.new()
	if core:
		var sm := ShaderMaterial.new()
		sm.shader = RIBBON_SHADER
		sm.set_shader_parameter(&"noise_tex", NOISE)
		sm.set_shader_parameter(&"core_k", 6.0)
		mi.material_override = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		return mi
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = _tex
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _def(pl: Player) -> Dictionary:
	if pl.act != Player.Act.SKILL:
		return {}
	var d: Dictionary = pl.skills.get(pl.skill_key, {})
	return d if d.has("glyph") else {}


func render(_alpha: float) -> void:
	if world == null or player_view == null:
		return
	var dt := clampf(get_process_delta_time(), 0.0, 0.1)
	var pl := world.player
	var def := _def(pl)
	if not def.is_empty() and (_active_key != pl.skill_key or pl.act_t < _last_act_t):
		clear_all()
		_active_key = pl.skill_key
		for st: Dictionary in def.get("strikes", []):
			if bool(st.get("stroke", false)):
				_strokes.append({"pts": [], "core": _strip(true), "glow": _strip(), "t0": float(st["t"]) - WRITE, "t1": float(st["t"]) + TAIL})
		_fade = 1.0
	if not def.is_empty():
		_last_act_t = pl.act_t
		_record(pl.act_t)
		if _glyph_t < 0.0 and not _strokes.is_empty() and pl.act_t > float(_strokes[-1]["t1"]):
			_glyph_t = 0.0
	elif pl.act != Player.Act.SKILL:
		_active_key = &""
		_last_act_t = 0.0
	if _strokes.is_empty():
		_light.visible = false
		return
	if _glyph_t >= 0.0:
		_glyph_t += dt
	_follow_projectile(def)
	var flash := clampf(1.0 - _glyph_t / 0.2, 0.0, 1.0) if _glyph_t >= 0.0 else 0.0
	for s in _strokes:
		_draw(s, flash)
	_light.visible = _fade > 0.02
	var c := _center()
	_light.position = c + _fly_off
	_light.light_energy = (1.2 + 2.5 * flash) * _fade
	if _fade <= 0.0:
		clear_all()


## 칼날 궤적 받아 적기: 이 획의 시간 창 안이면 지금 칼끝 쪽 띠 두 점을 더한다.
func _record(t: float) -> void:
	var m := player_view.model
	if m == null or m.weapon == null:
		return
	var tr := m.weapon.global_transform
	var lo := tr * Vector3(0, lerpf(BLADE_LO, BLADE_HI, LO_K), 0)
	var hi := tr * Vector3(0, BLADE_HI + 0.08, 0)
	for s in _strokes:
		if t >= float(s["t0"]) and t <= float(s["t1"]):
			var pts: Array = s["pts"]
			if pts.is_empty() or (pts[-1][1] as Vector3).distance_to(hi) > 0.03:
				pts.append([lo, hi])


## 날아감: 글자의 탄(style glyph_*)을 찾아 그 움직임만큼 글자를 옮긴다. 탄이 사라지면 흩어짐.
func _follow_projectile(_def_now: Dictionary) -> void:
	if _glyph_t < 0.0:
		return
	var found := false
	for pr: Dictionary in world.combat.projectiles:
		if not str(pr["style"]).begins_with("glyph"):
			continue
		var p: Vector2 = pr["pos"]
		if _fly_id < 0:
			_fly_id = int(pr["id"])
			_fly_from = p
		if int(pr["id"]) == _fly_id:
			found = true
			_fly_off = Vector3(p.x - _fly_from.x, 0, p.y - _fly_from.y)
	if _fly_id >= 0 and not found:
		_fade = move_toward(_fade, 0.0, clampf(get_process_delta_time(), 0.0, 0.1) / 0.25)   # 탄 끝 — 불티로 흩어짐
	elif _fly_id < 0 and _glyph_t > 0.8:
		_fade = move_toward(_fade, 0.0, clampf(get_process_delta_time(), 0.0, 0.1) / 0.4)   # 탄 없는 글자(아직 없음)


func _center() -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	for s in _strokes:
		for pp: Array in s["pts"]:
			c += pp[1]
			n += 1
	return c / float(maxi(n, 1))


func _draw(s: Dictionary, flash: float) -> void:
	var pts: Array = s["pts"]
	var core := s["core"] as MeshInstance3D
	var glow := s["glow"] as MeshInstance3D
	var im := core.mesh as ImmediateMesh
	var ig := glow.mesh as ImmediateMesh
	im.clear_surfaces()
	ig.clear_surfaces()
	if pts.size() < 2:
		return
	var e := _fade * (1.0 + 1.6 * flash)
	var em := Color(EMBER.r * e * 0.6, EMBER.g * e * 0.6, EMBER.b * e * 0.6, clampf(e * 0.6, 0.0, 1.0))
	var n := pts.size()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n:
		var u := float(i) / float(n - 1)
		var a: Vector3 = pts[i][0]
		var b: Vector3 = pts[i][1]
		var age := (1.0 - u) * 0.45 * (1.0 - flash)   # 새긴 쪽(끝)이 가장 밝다, 다 새기면(번쩍) 획 전체가 백열
		im.surface_set_color(Color(EMBER.r, EMBER.g, EMBER.b, e))
		im.surface_set_uv(Vector2(age, 0.0))
		im.surface_add_vertex(a.lerp(b, 0.35) + _fly_off)
		im.surface_set_color(Color(EMBER.r, EMBER.g, EMBER.b, e))
		im.surface_set_uv(Vector2(age, 1.0))
		im.surface_add_vertex(b + (b - a).normalized() * 0.08 + _fly_off)
	im.surface_end()
	ig.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n:
		var u := float(i) / float(n - 1)
		var a: Vector3 = pts[i][0]
		var b: Vector3 = pts[i][1]
		var out := (b - a).normalized() * (0.18 + 0.25 * flash)
		ig.surface_set_color(em)
		ig.surface_set_uv(Vector2(u, 0.0))
		ig.surface_add_vertex(a - out + _fly_off)
		ig.surface_set_color(em)
		ig.surface_set_uv(Vector2(u, 1.0))
		ig.surface_add_vertex(b + out + _fly_off)
	ig.surface_end()


func clear_all() -> void:
	for s in _strokes:
		(s["core"] as Node).queue_free()
		(s["glow"] as Node).queue_free()
	_strokes.clear()
	_glyph_t = -1.0
	_fly_id = -1
	_fly_off = Vector3.ZERO
	_fade = 0.0
