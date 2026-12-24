class_name ModFx
extends Node3D
## 기술 진화·룬 변화 이펙트(g1.3.202) — 시트 02 「기술_진화」 이펙트 칸 72줄과 룬 변화 효과 15가지, 적 상태(얼음·불탐·약해짐)를 그린다.
## 규칙은 src/sim/skill_mods.gd·class_combat.gd가 사건으로 알리고, 이 노드는 그 사건과 지금 끼운 기술의 진화 줄(evo_keys)·첫 속성(elem)을 보고
## 공용 도구(CombatFx 고리·땅 가르기, VfxKit 띠·번쩍·불티, SkillFx 돌 조각·땅 충격·먼지)로 그린다. 오래 남는 것(바위벽·얼음 껍질·
## 도는 불기둥·땅 빛 줄)만 이 노드가 메시를 들고, 나머지는 풀에서 빌려 쓴다(싸우는 동안 새 재질을 거의 만들지 않음).
## 속성 색(g1.3.201 계획): 잿불 (1,.45,.12) · 서리 (.55,.82,1) · 번개 (.66,.6,1) · 그림자 (.42,.2,.7) · 칼날 흰 쇠빛.

const GLOW_SHADER: Shader = preload("res://src/view/shaders/fx_glow.gdshader")
const AMBER := Color(1.0, 0.56, 0.2)
const GOLD := Color(1.0, 0.8, 0.42)
const PALE := Color(1.0, 0.92, 0.72)
const WHITE := Color(1.0, 0.97, 0.9)
const EMBER := Color(1.0, 0.45, 0.12)
const FROST := Color(0.55, 0.82, 1.0)
const FROST_W := Color(0.88, 0.96, 1.0)
const BOLT := Color(0.66, 0.6, 1.0)
const BOLT_W := Color(0.9, 0.88, 1.0)
const SHADOW := Color(0.2, 0.11, 0.24)
const SHADOW_L := Color(0.55, 0.32, 0.4)
const BLADE := Color(0.86, 0.92, 1.0)
const WIND := Color(0.62, 0.86, 0.8)
const SKIP := Color(0.72, 0.9, 1.0)
const ELEM_C := {"ember": EMBER, "frost": FROST, "bolt": BOLT, "shadow": SHADOW_L, "blade": BLADE}
const N_GLOW := 320
const N_LINE := 40
const N_BAND := 6                  ## 퍼지는 빛 커튼(빛 테·달무리) 수
const MAX_ICE := 24

var world: World
var player_view: ActorView
var fx: CombatFx
var vfx: VfxKit
var sfx: SkillFx
var quality := 1

var _glow: SkillFx.Particles
var _rng := RandomNumberGenerator.new()
var _clock := 0.0
var _ice: Dictionary = {}          ## 언 적 id → {node, mats}
var _hex: Dictionary = {}          ## 약해진 적 id → 고리 메시
var _burn_acc := 0.0
var _slow_acc := 0.0
var _orbit: Array[Node3D] = []     ## 몸 둘레를 도는 불기둥(회리 잿불 태풍)
var _walls: Array[Dictionary] = [] ## 바위벽 {node, pos, t, life, r, fell}
var _spikes: Array[Dictionary] = []   ## 얼음 가시·얼음 성 {node, pos, t, life, r, inward}
var _holds: Array[Dictionary] = [] ## 머무는 탄 {pos, t, life, r, look, style, acc}
var _lines: Array[Dictionary] = [] ## 땅·허공 빛 줄 {mi, mat, c, e, t, life, w}
var _line_free: Array[MeshInstance3D] = []
var _bands: Array[Dictionary] = [] ## 퍼지는 빛 커튼 {mi, mat, at, r0, r1, h, c, e, t, life, wait}
var _band_free: Array[MeshInstance3D] = []
var _traps: Dictionary = {}        ## 덫 zone id → {pos, key, born}
var _trap_lines: Array[Dictionary] = []   ## {a, b, line}
var _trails: Dictionary = {}       ## 바람길·땅 가르기·하늘길 "key|kind" → {pos, t}
var _attach: Dictionary = {}       ## 탄 id → {kind, nodes, rib}
var _bounce: Dictionary = {}       ## 탄 id → 튄 횟수(깊은 물수제비: 튈수록 굵고 밝게)
var _cast := -1
var _shot := 0                     ## 이번 시전에 나간 화살·칼바람 차례
var _slash_k := 0                  ## 이번 시전 내리친 차례(들불 난무·끝없는 도리깨)
var _mats: Dictionary = {}


func setup(w: World, pv: ActorView, skill_fx: SkillFx, combat_fx: CombatFx, kit: VfxKit) -> void:
	world = w
	player_view = pv
	sfx = skill_fx
	fx = combat_fx
	vfx = kit
	_rng.seed = 23
	var gm := ShaderMaterial.new()
	gm.shader = GLOW_SHADER
	_glow = SkillFx.Particles.new(self, N_GLOW, gm, 1.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2(1, 1)
	var soft := _soft_line_tex()
	for i in N_LINE:
		var mi := MeshInstance3D.new()
		mi.mesh = plane
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_receive_shadows = true
		m.no_depth_test = false
		m.albedo_texture = soft
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_line_free.append(mi)
	var band := _band_mesh()
	for i in N_BAND:
		var mi := MeshInstance3D.new()
		mi.mesh = band
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.disable_receive_shadows = true
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_band_free.append(mi)


## 빛 줄 무늬: 가로질러 가운데만 밝고(뜨거운 심 + 번진 빛) 양 끝은 스러진다 — 납작한 판자처럼 안 보이게.
static func _soft_line_tex() -> ImageTexture:
	var w := 64
	var h := 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for x in w:
		var u := (float(x) + 0.5) / float(w)
		var ends := smoothstep(0.0, 0.16, u) * smoothstep(1.0, 0.84, u)
		for y in h:
			var s := sin(PI * (float(y) + 0.5) / float(h))
			var v := (0.35 * pow(s, 3.0) + 0.65 * pow(s, 14.0)) * ends
			img.set_pixel(x, y, Color(v, v, v, v))
	return ImageTexture.create_from_image(img)


## 반지름 1·높이 1 빛 커튼 고리: 밑동이 가장 밝고 위로 갈수록 스러진다(납작한 흰 띠 대신 솟는 빛 벽).
static func _band_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 56
	var rows := [[0.0, 1.0], [0.12, 0.8], [0.45, 0.32], [1.0, 0.0]]
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var p0 := Vector3(cos(a0), 0, sin(a0))
		var p1 := Vector3(cos(a1), 0, sin(a1))
		for j in rows.size() - 1:
			var y0 := float(rows[j][0])
			var y1 := float(rows[j + 1][0])
			var c0 := Color(1, 1, 1, float(rows[j][1]))
			var c1 := Color(1, 1, 1, float(rows[j + 1][1]))
			for q: Array in [[p0, y0, c0], [p1, y0, c0], [p1, y1, c1], [p0, y0, c0], [p1, y1, c1], [p0, y1, c1]]:
				st.set_color(q[2])
				st.add_vertex((q[0] as Vector3) + Vector3(0, float(q[1]), 0))
	return st.commit()


## at에서 r0 → r1로 퍼지는 빛 커튼(높이 h m, 밝기 e). delay초 뒤 시작.
func _band(at: Vector3, r0: float, r1: float, life: float, c: Color, h: float, e: float, delay := 0.0) -> void:
	if _band_free.is_empty():
		var old: Dictionary = _bands.pop_front()
		(old["mi"] as MeshInstance3D).visible = false
		_band_free.append(old["mi"])
	var mi: MeshInstance3D = _band_free.pop_back()
	mi.position = at + Vector3(0, 0.04, 0)
	mi.scale = Vector3(maxf(r0, 0.1), h, maxf(r0, 0.1))
	mi.visible = false
	_bands.append({"mi": mi, "mat": mi.material_override, "r0": r0, "r1": r1, "h": h, "c": c, "e": e, "t": -delay, "life": life})


func _tick_bands(dt: float) -> void:
	var k := 0
	while k < _bands.size():
		var b := _bands[k]
		b["t"] = float(b["t"]) + dt
		var t := float(b["t"])
		var life := float(b["life"])
		var mi := b["mi"] as MeshInstance3D
		if t >= life:
			mi.visible = false
			_band_free.append(mi)
			_bands.remove_at(k)
			continue
		if t >= 0.0:
			var f := t / life
			var r := lerpf(float(b["r0"]), float(b["r1"]), 1.0 - pow(1.0 - f, 2.2))
			mi.visible = true
			mi.scale = Vector3(r, float(b["h"]) * (1.0 - 0.45 * f), r)
			var a := smoothstep(0.0, 0.06, t) * pow(1.0 - f, 1.4)
			var c: Color = b["c"]
			var e := float(b["e"]) * a
			(b["mat"] as StandardMaterial3D).albedo_color = Color(c.r * e, c.g * e, c.b * e, 1.0)
		k += 1


func clear_all() -> void:
	for id: int in _ice.keys():
		(_ice[id]["node"] as Node3D).queue_free()
	_ice.clear()
	for id: int in _hex.keys():
		(_hex[id] as Node3D).queue_free()
	_hex.clear()
	for n in _orbit:
		n.queue_free()
	_orbit.clear()
	for wl in _walls:
		(wl["node"] as Node3D).queue_free()
	_walls.clear()
	for sp in _spikes:
		(sp["node"] as Node3D).queue_free()
	_spikes.clear()
	_holds.clear()
	for ln in _lines:
		_release_line(ln)
	_lines.clear()
	for b in _bands:
		(b["mi"] as MeshInstance3D).visible = false
		_band_free.append(b["mi"])
	_bands.clear()
	_traps.clear()
	_trap_lines.clear()
	_trails.clear()
	for id: int in _attach.keys():
		_drop_attach(id)
	_attach.clear()
	_bounce.clear()


# ------------------------------------------------------------------ 진화 줄 읽기

## 칸에 끼운 기술의 지금 진화: "기술 id.갈래"(예 "hoeri.a2"), 진화 없으면 "기술 id".
func _evo(key: Variant) -> String:
	var sd: Dictionary = world.player.skills.get(key, {})
	var ek: Array = sd.get("evo_keys", [])
	var id := str(sd.get("id", key))
	return id if ek.is_empty() else "%s.%s" % [id, str(ek[ek.size() - 1])]


func _elem(key: Variant) -> String:
	return str((world.player.skills.get(key, {}) as Dictionary).get("elem", ""))


func _ec(el: String, fallback := AMBER) -> Color:
	return ELEM_C.get(el, fallback)


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


func _emit(at: Vector3, vel: Vector3, size0: float, size1: float, life: float, c: Color, lift := 0.0, drag := 2.0, delay := 0.0) -> void:
	_glow.emit(at, vel, size0, size1, life, c, lift, drag, delay, _rng)


func _shake(k: float) -> void:
	if sfx != null:
		sfx.shake_req = maxf(sfx.shake_req, k)


# ------------------------------------------------------------------ 사건

func on_event(e: Dictionary) -> void:
	if e.has("rune_drawn"):   # RuneFx가 번개·불덩이로 그렸다
		return
	match e["kind"]:
		&"skill_strike":
			_on_strike(e)
		&"delayed_strike":
			_on_delayed(e)
		&"hit":
			_on_hit(e)
		&"skill_link":
			_on_link(e)
		&"freeze":
			var at := _v3(e["pos"], 1.0)
			vfx.star(at, FROST_W, 1.6, 0.14, 4.0)
			vfx.sparks(at, Vector3.UP, FROST, 14, 6.0, 170.0, 0.35, 0.3, 4.0)
			fx.shock(_v3(e["pos"], 0.05), 1.3, 0.3, FROST)
		&"shatter":   # 언 적이 쓰러져 얼음이 튐
			var at := _v3(e["pos"])
			var r := float(e["r"])
			fx.shock(at + Vector3(0, 0.08, 0), r, 0.35, FROST)
			fx.shock(at + Vector3(0, 0.08, 0), r * 0.55, 0.25, FROST_W, 0.05)
			vfx.ring_burst(at, FROST_W, 34, r * 3.2)
			vfx.star(at + Vector3(0, 1.0, 0), FROST_W, 2.2, 0.16, 5.0)
			for i in 18:
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
				_emit(at + Vector3(0, 0.9, 0), d * _rng.randf_range(4.0, 9.0) + Vector3(0, _rng.randf_range(1.0, 4.0), 0), 0.14, 0.04, 0.5, FROST, -9.0, 1.2)
			sfx._flash(at + Vector3(0, 1.2, 0), FROST, 2.6, r * 2.5 + 3.0, 0.3, 0.05)
			_shake(0.16)
		&"frost_burst":
			_elem_burst(_v3(e["pos"]), float(e["r"]), "frost")
		&"ember_burst":
			_elem_burst(_v3(e["pos"]), float(e["r"]), "ember")
		&"root_burst":   # 꺼지는 땅·꺼진 봉화·그늘 덫: 그림자 손이 솟아 묶음
			var at := _v3(e["pos"])
			var r := float(e["r"])
			fx.shock(at + Vector3(0, 0.06, 0), r, 0.45, SHADOW)
			for i in 9:
				var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 9.0 + _rng.randf() * 0.4)
				var b := at + d * r * _rng.randf_range(0.35, 0.95)
				vfx.beam(b, b + Vector3(-d.x * 0.3, _rng.randf_range(1.1, 1.9), -d.z * 0.3), Color(SHADOW_L, 1.6), 0.14, 0.55)
			for i in 14:
				_emit(at + Vector3(_rng.randf_range(-r, r), 0.1, _rng.randf_range(-r, r)) * 0.7, Vector3(0, _rng.randf_range(1.0, 2.6), 0), 0.22, 0.05, 0.9, SHADOW, 0.5, 1.0)
		&"weaken":
			var at := _v3(e["pos"], 0.06)
			fx.shock(at, 1.2, 0.35, SHADOW_L)
			vfx.sparks(at + Vector3(0, 0.6, 0), Vector3.DOWN, SHADOW_L, 10, 4.0, 120.0, 0.4, 0.35, -2.0)
		&"rune_refund":   # 쓰러뜨려 룬빛을 돌려받음: 금빛 알갱이가 몸으로 빨려 들고 가슴에서 번쩍
			var at := player_view.position
			for i in 22:
				var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 22.0)
				var p := at + d * 2.4 + Vector3(0, _rng.randf_range(0.3, 1.6), 0)
				_emit(p, (at + Vector3(0, 1.2, 0) - p) * 3.2, 0.16, 0.05, 0.34, GOLD, 0.0, 0.0, _rng.randf() * 0.1)
			vfx.star(at + Vector3(0, 1.3, 0), GOLD, 1.8, 0.16, 4.5)
			fx.shock(at + Vector3(0, 0.05, 0), 1.6, 0.35, GOLD, 0.25)
		&"ring_wave":
			_on_ring_wave(e)
		&"wall_add":
			_add_wall(_v3(e["pos"]), float(e["r"]), float(e["t"]))
		&"orbit_on":
			_orbit_on(int(e["n"]))
		&"orbit_end":
			_orbit_off()
		&"proj_fire":
			_on_fire(e)
		&"proj_hold":
			_holds.append({"pos": _v3(e["pos"]), "t": 0.0, "life": float(e["t"]), "r": float(e["r"]), "look": str(e["look"]),
				"style": str(e["style"]), "acc": 0.0, "key": e["skey"]})
			var at := _v3(e["pos"], 0.06)
			fx.shock(at, float(e["r"]), 0.35, _hold_color(str(e["look"]), str(e["style"])))
		&"proj_grind":
			var at := _v3(e["pos"], 0.9)
			var c := _hold_color("", str(e["style"]))
			vfx.sparks(at, Vector3.UP, c, 8 if int(e["hits"]) > 0 else 4, 7.0, 170.0, 0.4, 0.22, 6.0)
		&"proj_retrace":   # 돌아온 물수제비: 지난 길이 실처럼 남았다가 되감김
			var pts: Array = e["pts"]
			for j in pts.size() - 1:
				_line(_v3(pts[j], 0.9), _v3(pts[j + 1], 0.9), SKIP, 2.4, 0.07, 0.9 + 0.12 * j, false)
		&"proj_bounce":
			_on_bounce(e)
		&"proj_seek":   # 자취의 무리: 다음 적을 찾아 꺾일 때 빛 매듭
			if _evo(e.get("skey", &"")) == "jachwi.a2" or str(e["style"]) == "arrow_seek":
				var at := _v3(e["pos"], 1.2)
				vfx.star(at, GOLD, 1.3, 0.14, 3.6)
				fx.shock(_v3(e["pos"], 0.06), 0.9, 0.3, GOLD)
		&"proj_burst":
			if str(e["style"]) == "sun_roll":   # 굴러가는 태양이 멈춰 터짐
				var at := _v3(e["pos"])
				var r := float(e["r"])
				sfx._impact.slam(at, Vector2.RIGHT, r * 0.8)
				fx.shock(at + Vector3(0, 0.1, 0), r * 1.2, 0.45, EMBER)
				fx.shock(at + Vector3(0, 0.1, 0), r * 0.7, 0.35, GOLD, 0.06)
				vfx.ring_burst(at, EMBER, 44, r * 3.2)
				vfx.star(at + Vector3(0, 1.2, 0), GOLD, 3.0, 0.2, 5.5)
				vfx.beam(at + Vector3(0, 0.1, 0), at + Vector3(0, 9.0, 0), Color(EMBER, 1.8), r * 0.4, 0.4)
				sfx._debris_burst(at, 14, Vector3.ZERO, 0.0, 3.0, 8.0, 4.0, 9.0, 0.05, 0.14, 1.0, r * 0.5)
				sfx._flash(at + Vector3(0, 1.4, 0), EMBER, 4.0, r * 3.0 + 4.0, 0.45, 0.05)
				_shake(0.4)
		&"proj_end":
			_drop_attach(int(e["id"]))
			_bounce.erase(int(e["id"]))
		&"trap_snap":
			if not e.has("form_drawn"):
				_on_trap_snap(e)
		&"trap_chain":   # 이어 터지는 덫: 빛 줄을 따라 다음 덫으로 불이 달림
			var a := _v3(e["from"], 0.25)
			var b := _v3(e["to"], 0.25)
			vfx.beam(a, b, Color(GOLD, 2.2), 0.22, 0.3)
			vfx.arc(a, b, Color(WIND, 1.6), 0.12, 0.35, 0.8)
			for k in 8:
				_emit(a.lerp(b, float(k) / 7.0), Vector3(0, _rng.randf_range(0.5, 2.0), 0), 0.16, 0.04, 0.4, GOLD, 0.0, 2.0, 0.03 * k)
		&"zone_add":
			_on_zone_add(e)
		&"zone_end":
			_traps.erase(int(e["id"]))
		&"fire_link":   # 불의 길: 문자 사이로 달리는 불 도랑
			var a := _v3(e["from"], 0.06)
			var b := _v3(e["to"], 0.06)
			_line(a, b, EMBER, 2.6, 0.55, 0.6, true)
			fx.fissure(a, b, 0.7)
			for k in 10:
				var p := a.lerp(b, _rng.randf())
				_emit(p + Vector3(0, 0.1, 0), Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(1.5, 3.5), _rng.randf_range(-0.5, 0.5)), 0.2, 0.05, 0.6, EMBER, 1.0, 1.5)
		&"ice_ring":
			_ice_ring(_v3(e["pos"]), int(e["n"]), float(e["r"]), float(e["t"]))
		&"glyph_chain":   # 온통 서리: 서리 금이 땅을 타고 문자끼리 이어짐
			var a := _v3(e["from"], 0.06)
			var b := _v3(e["to"], 0.06)
			_crack_line(a, b, FROST, 0.9)
			vfx.beam(a + Vector3(0, 0.1, 0), b + Vector3(0, 0.1, 0), Color(FROST_W, 1.6), 0.12, 0.4)
		&"glyph_stack":   # 겹잉걸: 같은 자리 문자에 불이 겹침
			var at := _v3(e["pos"], 0.6)
			vfx.star(at, EMBER, 1.6, 0.14, 4.0)
			vfx.sparks(at, Vector3.UP, EMBER, 12, 5.0, 60.0, 0.4, 0.4, -1.0)


func _elem_burst(at: Vector3, r: float, el: String) -> void:
	var c := _ec(el)
	fx.shock(at + Vector3(0, 0.07, 0), r, 0.38, c)
	vfx.ring_burst(at, c, 24, r * 2.6)
	vfx.star(at + Vector3(0, 0.9, 0), c, 1.6, 0.14, 4.0)
	if el == "ember":
		for i in 16:
			var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
			_emit(at + d * _rng.randf_range(0.0, r * 0.6) + Vector3(0, 0.2, 0), d * 2.0 + Vector3(0, _rng.randf_range(2.0, 5.0), 0), 0.24, 0.06, 0.7, EMBER, 1.0, 1.5)
	sfx._flash(at + Vector3(0, 1.0, 0), c, 2.0, r * 2.0 + 3.0, 0.25, 0.05)


# ------------------------------------------------------------------ 기술 판정마다(진화 이펙트 칸)

func _on_strike(e: Dictionary) -> void:
	var key: StringName = e["key"]
	var ev := _evo(key)
	var el := _elem(key)
	var pl := world.player
	if pl.cast_n != _cast:
		_cast = pl.cast_n
		_shot = 0
		_slash_k = 0
	var pos: Vector2 = e["pos"]
	var dir: Vector2 = e["dir"]
	var fwd := Vector3(dir.x, 0, dir.y)
	var at := _v3(pos)
	var c2: Vector2 = e["center"]
	var center := _v3(c2)
	var r := float(e["radius"])
	var hit := int(e["hits"]) > 0
	var shp := str(e["shape"])
	var i := int(e["i"])
	if bool(e.get("spin_end", false)):   # 폭풍의 눈: 다 돌고 내리찍는 순간 불 고리가 안에서 밖으로 한 번에 펴짐
		sfx._impact.slam(at, dir, r * 0.8)
		for k in 4:
			fx.shock(at + Vector3(0, 0.08, 0), r * (0.35 + 0.22 * k), 0.32 + 0.05 * k, EMBER if k % 2 == 0 else GOLD, 0.03 * k)
		vfx.ring_burst(at, EMBER, 48, r * 3.4)
		vfx.star(at + Vector3(0, 1.2, 0), GOLD, 3.0, 0.2, 5.5)
		vfx.beam(at + Vector3(0, 0.1, 0), at + Vector3(0, 7.0, 0), Color(EMBER, 1.6), r * 0.25, 0.35)
		sfx._debris_burst(at, 16, Vector3.ZERO, 0.0, 4.0, 9.0, 3.0, 7.0, 0.05, 0.13, 1.0, r * 0.4)
		sfx._dust_ring(at, 24, r * 0.3, r * 1.6, 0.8, 2.6, 0.6)
		sfx._flash(at + Vector3(0, 1.5, 0), EMBER, 4.5, r * 3.0 + 4.0, 0.45, 0.05)
		_shake(0.5)
		return
	match ev:
		"hoeri.a":   # 번지는 불폭풍: 바퀴마다 한 뼘씩 넓어지는 불 띠
			fx.shock(at + Vector3(0, 0.06, 0), r, 0.26, EMBER)
			for k in 10:
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
				_emit(at + d * r * _rng.randf_range(0.85, 1.0) + Vector3(0, 0.3, 0), d.rotated(Vector3.UP, PI * 0.5) * 4.0 + Vector3(0, _rng.randf_range(0.5, 2.0), 0),
					0.22, 0.06, 0.45, EMBER, 1.5, 2.0)
		"hoeri.b":   # 조인 회오리: 날 끝이 이어져 하나의 금빛 테
			_band(at, r * 0.82, r * 0.95, 0.24, GOLD, 1.3, 1.6)
			fx.shock(at + Vector3(0, 0.06, 0), r * 0.9, 0.2, AMBER)
			vfx.sparks(at + Vector3(0, 1.0, 0), Vector3.UP, GOLD, 8, r * 2.0, 175.0, 0.5, 0.18, 0.0)
		"gareum.b":   # 처형: 호가 좁고 굵어지며 가운데가 흰빛
			fx.slash(at, dir, 3, r + 0.4, 150.0, Color(1.0, 0.8, 0.52), 1.8, 0.36)
			vfx.star(at + fwd * r * 0.6 + Vector3(0, 1.1, 0), WHITE, 2.6, 0.16, 6.0)
			vfx.sparks(at + fwd * r * 0.6 + Vector3(0, 1.0, 0), fwd, WHITE, 18, 12.0, 40.0, 0.7, 0.25, 2.0)
		"gareum.b2":   # 마지막 선고: 가로 호와 세로 줄이 십자로 겹쳐 남음
			if shp == "line":
				var a := _v3(e["from"], 0.08)
				var b := _v3(e["to"], 0.08)
				_line(a, b, WHITE, 3.0, 0.5, 1.2, true)
				var mid := (a + b) * 0.5
				var side := Vector3(-dir.y, 0, dir.x)
				_line(mid - side * 2.6, mid + side * 2.6, GOLD, 2.6, 0.42, 1.2, true)
				vfx.beam(a + Vector3(0, 0.2, 0), b + Vector3(0, 0.2, 0), Color(WHITE, 2.6), 0.5, 0.3)
				vfx.star(mid + Vector3(0, 1.0, 0), WHITE, 3.0, 0.2, 6.0)
				sfx._impact.rip(a, dir, a.distance_to(b), 0.6)
				_shake(0.45)
		"neoseol.a":   # 너른 너설: 갈라진 땅 틈마다 주황빛
			_crack_glow(center, r, fwd)
		"neoseol.b":   # 외길 바위: 바위가 갈수록 커져 마지막은 사람 키 두 배
			var k := 1.0 + 0.35 * i
			sfx._debris_burst(center, int(4 + 2 * i), Vector3.ZERO, 0.0, 1.0, 3.0, 4.0 + i, 7.0 + i, 0.1 * k, 0.22 * k, 0.3, r * 0.5)
			if i >= 3:
				vfx.beam(center, center + Vector3(0, 3.6, 0), Color(AMBER, 1.2), 0.9, 0.35)
				_shake(0.3)
		"neoseol.b2":   # 산 무너뜨리기: 부서진 돌이 앞 부채꼴로 쏟아짐
			if str(e.get("look", "")) == "stone_rain":
				sfx._debris_cone(at, fwd, r, deg_to_rad(35.0), 22, 0.4)
				for k in 8:
					var d := fwd.rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * _rng.randf_range(2.0, r)
					var p := at + d
					sfx._debris_one(p + Vector3(0, 7.0 + _rng.randf() * 3.0, 0), Vector3(0, -6.0, 0), _rng.randf_range(0.25, 0.45), 0.6, 0.05 * k)
				sfx._dust_ring(at + fwd * r * 0.5, 14, 1.0, 2.4, 0.8, 2.4, 0.55)
				_shake(0.35)
		"neoseol.a2":
			_crack_glow(center, r, fwd)
		"chidaleum.a", "chidaleum.a2":   # 문을 부수는 자: 몸 앞에 문짝만 한 금빛 충격막(내달리는 동안)
			_gate_flash(at + fwd * 0.9 + Vector3(0, 1.2, 0), fwd, 1.0 if ev == "chidaleum.a" else 0.7)
		"chidaleum.b":   # 다시 내닫기: 두 번째는 잔상이 셋
			if pl.cast_recast:
				_afterimages(at, fwd, 3, GOLD)
		"chidaleum.b2":   # 세 번의 돌격: 꺾일 때마다 땅에 불 자국, 마지막은 뛰어올라 내리찍음
			if pl.cast_final and shp != "path":
				var top := at + Vector3(0, 6.0, 0) - fwd * 2.0
				vfx.beam(top, at + Vector3(0, 0.3, 0), Color(EMBER, 2.2), 0.6, 0.3)
				sfx._impact.slam(at, dir, maxf(r, 2.5) * 0.9)
				fx.shock(at + Vector3(0, 0.08, 0), maxf(r, 2.5) * 1.2, 0.4, EMBER)
				vfx.ring_burst(at, EMBER, 30, maxf(r, 2.5) * 2.6)
				_shake(0.4)
			else:
				_afterimages(at, fwd, 1, EMBER)
		"paengi.a2":
			pass
		"me.a":   # 울리는 땅: 땅 물결이 두 겹으로 번짐
			if hit or r > 0.0:
				fx.shock(center + Vector3(0, 0.07, 0), r * 1.25, 0.5, AMBER, 0.1)
		"me.b":   # 벼린 쇠메: 칼에 모인 불씨가 흰빛까지 달아오름
			vfx.star(center + Vector3(0, 1.0, 0), WHITE, 3.0, 0.18, 6.0)
			vfx.ring_burst(center, WHITE, 26, maxf(r, 2.0) * 2.4)
			fx.shock(center + Vector3(0, 0.08, 0), maxf(r, 2.0) * 0.8, 0.3, WHITE)
		"me.a2":   # 지축 흔들기: 금 간 땅이 떠올랐다 가라앉음
			sfx._debris_burst(center, 18, Vector3.ZERO, 0.0, 0.5, 2.0, 4.0, 6.5, 0.14, 0.32, 0.5, maxf(r, 2.0) * 0.8)
			sfx._dust_ring(center, 18, maxf(r, 2.0) * 0.5, 1.6, 0.8, 2.8, 0.6)
			_crack_glow(center, maxf(r, 2.0), fwd)
		"me.b2":   # 하늘에서 내린 메: 떨어지는 길에 불꼬리, 닿으면 둥근 구덩이
			var top := at + Vector3(0, 7.5, 0) - fwd * 3.0
			vfx.beam(top, at + Vector3(0, 0.4, 0), Color(EMBER, 2.6), 0.9, 0.35)
			vfx.beam(top, at + Vector3(0, 0.4, 0), Color(WHITE, 2.0), 0.25, 0.25)
			sfx._impact.slam(at, dir, maxf(r, 3.0))
			fx.shock(at + Vector3(0, 0.08, 0), maxf(r, 3.0) * 1.3, 0.5, EMBER)
			vfx.ring_burst(at, EMBER, 40, maxf(r, 3.0) * 3.0)
			_shake(0.55)
		"dorikkae.a":   # 들불 난무: 칠 때마다 불 잔상이 한 겹씩 쌓임
			_slash_k += 1
			for k in mini(_slash_k, 5):
				fx.slash(at, dir.rotated(_rng.randf_range(-0.3, 0.3)), 2, maxf(r, 2.2) * (1.0 + 0.08 * k), 110.0, EMBER, 1.6, 0.3)
		"dorikkae.b":   # 몰아치기: 손이 안 보일 만큼 빠른 불꽃 줄
			for k in 3:
				var d := fwd.rotated(Vector3.UP, _rng.randf_range(-0.8, 0.8))
				vfx.sparks(at + Vector3(0, 1.1, 0) + d * 0.8, d, EMBER, 10, 16.0, 20.0, 1.0, 0.18, 0.0)
		"dorikkae.b2":   # 끝없는 도리깨: 갈수록 칼빛이 주황에서 흰빛으로
			_slash_k += 1
			var f := clampf(float(_slash_k) / 12.0, 0.0, 1.0)
			var col := EMBER.lerp(WHITE, f)
			fx.slash(at, dir, 3, maxf(r, 2.2), 140.0, col, 1.6 + f, 0.32)
			vfx.star(center + Vector3(0, 1.0, 0), col, 1.0 + f * 1.6, 0.1, 3.0 + 3.0 * f)
		"hwae.a":   # 큰 봉화: 기둥처럼 선 빛과 넓은 빛 테
			if shp == "zone":
				var b := _v3(e["center"], 0.1)
				vfx.beam(b, b + Vector3(0, 18.0, 0), Color(GOLD, 2.4), 1.2, 0.6)
				fx.shock(b, r * 1.1, 0.6, GOLD, 0.1)
		"hwae.b":   # 내리꽂는 봉화: 꽂힌 자리에서 불꽃이 위로 솟음
			if shp != "zone" and shp != "proj":
				for k in 30:
					var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(0.0, r * 0.4)
					_emit(center + d + Vector3(0, 0.2, 0), Vector3(d.x * 0.4, _rng.randf_range(6.0, 12.0), d.z * 0.4), 0.26, 0.06, 0.7, GOLD, -6.0, 1.0)
				vfx.beam(center, center + Vector3(0, 8.0, 0), Color(PALE, 2.4), 0.8, 0.3)
	if el != "" and shp != "proj" and shp != "zone" and hit:   # 속성 돌: 판정 자리에 그 계열 빛이 한 번 더
		var cc := _ec(el)
		vfx.sparks(center + Vector3(0, 0.9, 0), Vector3.UP, cc, 10, 5.0, 150.0, 0.4, 0.3, 4.0)
		fx.shock(center + Vector3(0, 0.05, 0), maxf(r, 1.2) * 0.7, 0.25, cc, 0.05)


## 땅 틈마다 주황빛: 판정 자리 둘레 갈라진 땅에서 솟는 잿불 + 짧은 빛.
func _crack_glow(center: Vector3, r: float, fwd: Vector3) -> void:
	for k in 5:
		var d := fwd.rotated(Vector3.UP, _rng.randf_range(-1.2, 1.2))
		var a := center + d * _rng.randf_range(0.0, r * 0.4)
		var b := a + d * _rng.randf_range(1.0, r * 0.8)
		_line(a + Vector3(0, 0.05, 0), b + Vector3(0, 0.05, 0), EMBER, 2.4, 0.18, 1.4, true)
		for j in 3:
			_emit(a.lerp(b, _rng.randf()) + Vector3(0, 0.1, 0), Vector3(0, _rng.randf_range(1.5, 3.0), 0), 0.2, 0.05, 0.8, EMBER, 0.5, 1.5)


## 문짝만 한 금빛 충격막: 몸 앞에 선 납작한 빛 판(세로) + 가장자리 불티.
func _gate_flash(at: Vector3, fwd: Vector3, k: float) -> void:
	var side := Vector3(-fwd.z, 0, fwd.x)
	var h := 2.6 * k
	var wd := 1.6 * k
	vfx.beam(at - side * wd + Vector3(0, -h * 0.45, 0), at - side * wd + Vector3(0, h * 0.55, 0), Color(GOLD, 2.0), 0.22, 0.2)
	vfx.beam(at + side * wd + Vector3(0, -h * 0.45, 0), at + side * wd + Vector3(0, h * 0.55, 0), Color(GOLD, 2.0), 0.22, 0.2)
	vfx.beam(at - side * wd + Vector3(0, h * 0.55, 0), at + side * wd + Vector3(0, h * 0.55, 0), Color(GOLD, 2.0), 0.22, 0.2)
	vfx.beam(at - side * wd * 0.9, at + side * wd * 0.9, Color(PALE, 0.9), h, 0.16)
	vfx.sparks(at, fwd, GOLD, 12, 9.0, 70.0, 0.5, 0.22, 2.0)


func _afterimages(at: Vector3, fwd: Vector3, n: int, c: Color) -> void:
	var side := Vector3(-fwd.z, 0, fwd.x)
	for k in n:
		var off := side * (float(k) - float(n - 1) * 0.5) * 0.55
		var a := at - fwd * (1.2 + 0.7 * k) + off
		fx.dash_streak(a, at + off)
		vfx.beam(a + Vector3(0, 1.0, 0), at + off + Vector3(0, 1.0, 0), Color(c, 1.1), 0.6, 0.22 + 0.06 * k)


# ------------------------------------------------------------------ 늦은 판정(별·매·벽 무너짐·메아리·번개)

func _on_delayed(e: Dictionary) -> void:
	var sub := str(e["sub"])
	var look := str(e.get("look", ""))
	var c2: Vector2 = e["center"]
	var center := _v3(c2)
	var r := float(e["radius"])
	var dir: Vector2 = e["dir"]
	var el := str(e.get("elem", ""))
	var hit := int(e["hits"]) > 0
	match sub:
		"wall_fall":   # 솟는 산줄기: 성벽처럼 늘어선 바위가 한꺼번에 무너짐
			_fall_wall(center, r)
			return
		"bolt_drop":   # 벼락: 하늘에서 내리치는 번개
			_bolt_drop(center, r)
			return
		"bolt_line":
			var a := _v3(e["a"], 0.8)
			var b := _v3(e["b"], 0.8)
			_zigzag(a, b, BOLT, 0.14, 0.25)
			return
		"fam_echo", "edge_wave":   # 메아리·끝 물결: 그 계열 빛 잔상이 한 번 더 벰
			var c := _ec(el, BLADE)
			if str(e["shape"]) in ["cone", "circle", "spin"]:
				fx.slash(_v3(e["pos"]), dir, 2, maxf(r, 1.5), 160.0 if str(e["shape"]) != "circle" else 340.0, c, 1.6, 0.26)
			elif str(e["shape"]) in ["line", "path", "seg"]:
				var a := _v3(e["a"], 0.9)
				var b := _v3(e["b"], 0.9)
				vfx.beam(a, b, Color(c, 1.8), 0.35, 0.22)
			fx.shock(center + Vector3(0, 0.06, 0), maxf(r, 1.2), 0.3, c)
			if hit:
				vfx.sparks(center + Vector3(0, 0.9, 0), Vector3.UP, c, 10, 6.0, 140.0, 0.45, 0.25, 4.0)
			return
		"ice_spike":   # 서리 가시: 문자 한가운데 사람 키의 얼음 가시
			_ice_spike(center, r)
			return
		"ice_shatter":   # 얼음 성이 안으로 깨짐(가시는 _tick_spikes가 거둠)
			fx.shock(center + Vector3(0, 0.08, 0), r, 0.35, FROST_W)
			vfx.star(center + Vector3(0, 1.2, 0), FROST_W, 2.6, 0.18, 5.0)
			_shake(0.3)
			return
		"retrace":
			return
	match look:
		"star_fall":   # 별이 지는 자리: 밝은 자리 안으로 빛 꼬리가 내림
			var top := center + Vector3(-2.4, 16.0, -1.6)
			vfx.beam(top, center + Vector3(0, 0.3, 0), Color(PALE, 2.6), 0.5, 0.32)
			vfx.beam(top, center + Vector3(0, 0.3, 0), Color(GOLD, 1.2), 1.4, 0.4)
			vfx.star(center + Vector3(0, 0.8, 0), WHITE, 2.4, 0.16, 5.0)
			fx.shock(center + Vector3(0, 0.08, 0), r * 1.3, 0.4, GOLD)
			vfx.ring_burst(center, GOLD, 26, r * 3.0)
			sfx._impact.dust(center, 6, r * 0.5, 2.6, 1.0, 0.4, Vector3.ZERO, 0.4)
			_shake(0.18)
		"flare_burst":   # 별이 지는 자리 끝: 밝은 자리가 한 번에 터짐
			sfx._impact.slam(center, dir, r * 0.7)
			for k in 3:
				fx.shock(center + Vector3(0, 0.08, 0), r * (0.5 + 0.35 * k), 0.5, GOLD if k != 1 else PALE, 0.06 * k)
			vfx.ring_burst(center, GOLD, 50, r * 3.0)
			vfx.beam(center, center + Vector3(0, 20.0, 0), Color(PALE, 2.6), r * 0.3, 0.5)
			vfx.star(center + Vector3(0, 1.4, 0), WHITE, 4.0, 0.22, 6.0)
			sfx._flash(center + Vector3(0, 2.0, 0), GOLD, 5.0, r * 3.0 + 4.0, 0.55, 0.05)
			_shake(0.5)
		"flare_link":   # 봉화대: 세 봉화 사이에 빛 줄
			var a := _v3(e["a"], 0.1)
			var b := _v3(e["b"], 0.1)
			_line(a, b, GOLD, 2.2, 0.3, 0.55, true)
			vfx.beam(a + Vector3(0, 0.8, 0), b + Vector3(0, 0.8, 0), Color(PALE, 1.6), 0.18, 0.18)
		"hawk_drop":   # 매가 내린다: 깃 모양 빛이 접히며 곧게 내려옴
			var top := center + Vector3(0, 14.0, 0)
			vfx.beam(top, center + Vector3(0, 0.3, 0), Color(PALE, 2.8), 0.8, 0.32)
			for s: float in [-1.0, 1.0]:
				var wing := center + Vector3(2.6 * s, 9.0, 0.6)
				vfx.beam(wing, center + Vector3(0.3 * s, 2.0, 0), Color(GOLD, 1.8), 0.4, 0.3)
			vfx.star(center + Vector3(0, 1.0, 0), WHITE, 3.0, 0.18, 6.0)
			fx.shock(center + Vector3(0, 0.08, 0), r * 1.3, 0.45, GOLD)
			vfx.ring_burst(center, PALE, 30, r * 3.0)
			for k in 12:
				var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(k) / 12.0)
				_emit(center + Vector3(0, 1.5, 0), d * 5.0 + Vector3(0, 2.0, 0), 0.3, 0.08, 0.6, PALE, -3.0, 2.0)
			_shake(0.3)
		"hive":   # 벌집: 박힌 자리마다 함께 터짐
			fx.shock(center + Vector3(0, 0.07, 0), r * 1.2, 0.3, GOLD)
			vfx.star(center + Vector3(0, 1.0, 0), GOLD, 1.8, 0.14, 4.5)
			vfx.sparks(center + Vector3(0, 0.9, 0), Vector3.UP, GOLD, 14, 7.0, 170.0, 0.5, 0.3, 6.0)
		"stone_rain":
			pass
		"verdict", "slam", "whirl_big":
			if look == "whirl_big":   # 하늘 돌개 끝: 띄워 올린 회오리가 터짐
				vfx.ring_burst(center, WIND, 36, r * 3.0)
				fx.shock(center + Vector3(0, 0.08, 0), r * 1.2, 0.45, WIND)
				sfx._debris_burst(center, 12, Vector3.ZERO, 0.0, 3.0, 7.0, 3.0, 7.0, 0.06, 0.14, 0.2, r * 0.5)
	if sub == "rider" or sub == "then" or sub == "pop":
		return


func _bolt_drop(center: Vector3, r: float) -> void:
	var top := center + Vector3(_rng.randf_range(-1.0, 1.0), 14.0, _rng.randf_range(-1.0, 1.0))
	_zigzag(top, center + Vector3(0, 0.2, 0), BOLT_W, 0.22, 0.24)
	_zigzag(top, center + Vector3(0, 0.2, 0), BOLT, 0.5, 0.3)
	vfx.star(center + Vector3(0, 0.6, 0), BOLT_W, 2.6, 0.14, 6.0)
	fx.shock(center + Vector3(0, 0.08, 0), maxf(r, 1.4), 0.3, BOLT)
	vfx.sparks(center + Vector3(0, 0.3, 0), Vector3.UP, BOLT_W, 18, 9.0, 160.0, 0.6, 0.25, 8.0)
	sfx._flash(center + Vector3(0, 2.0, 0), BOLT, 4.0, maxf(r, 1.4) * 3.0 + 4.0, 0.18, 0.05)
	_shake(0.16)


## 번개 줄: from → to를 꺾인 마디로(마디마다 옆으로 흔들림).
func _zigzag(a: Vector3, b: Vector3, c: Color, width: float, life: float) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.1:
		return
	var n := clampi(int(len / 1.2), 3, 10)
	var side := d.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.1:
		side = Vector3.RIGHT
	var up := side.cross(d.normalized()).normalized()
	var id := vfx.ribbon_begin(Color(c, 2.6), width, life)
	vfx.ribbon_add(id, a)
	for k in range(1, n):
		var f := float(k) / float(n)
		var j := len * 0.08
		vfx.ribbon_add(id, a + d * f + side * _rng.randf_range(-j, j) + up * _rng.randf_range(-j, j) * 0.5)
	vfx.ribbon_add(id, b)
	vfx.ribbon_end(id)


# ------------------------------------------------------------------ 맞음(속성 돌 기본 효과 · 다시 베기 · 연사 불꽃)

func _on_hit(e: Dictionary) -> void:
	var key: Variant = e.get("skill", &"")
	if key == null or str(key) == "":
		return
	var pos: Vector2 = e["pos"]
	var at := _v3(pos, 1.0)
	var rider := str(e.get("rider", ""))
	var dir: Vector2 = e["dir"]
	match rider:
		"blade":   # 칼날 돌: 반 박자 뒤 다시 베임 — 흰 쇠빛 칼금 X
			var a := dir.rotated(0.8)
			var b := dir.rotated(-0.8)
			vfx.beam(at - _v3(a) * 0.9, at + _v3(a) * 0.9, Color(BLADE, 2.4), 0.12, 0.16)
			vfx.beam(at - _v3(b) * 0.9, at + _v3(b) * 0.9, Color(BLADE, 2.4), 0.12, 0.16)
			vfx.sparks(at, _v3(dir), BLADE, 8, 8.0, 50.0, 0.5, 0.2, 3.0)
			return
		"shadow":   # 숨은 칼·밤 빗살: 제 그림자에서 한 번 더
			fx.shock(_v3(pos, 0.05), 1.1, 0.35, SHADOW_L)
			vfx.beam(_v3(pos, 0.05), at + Vector3(0, 0.5, 0), Color(SHADOW_L, 1.8), 0.3, 0.25)
			vfx.star(at, SHADOW_L, 1.6, 0.14, 4.0)
			return
		"bolt", "burn", "link":
			return
	if str(e.get("src", "")) == "rider":
		return
	var ev := _evo(key)
	var el := _elem(key)
	if el != "":   # 속성 돌을 끼운 기술의 모든 타격에 그 계열 알갱이
		var c := _ec(el)
		for k in 4:
			_emit(at, Vector3(_rng.randf_range(-2, 2), _rng.randf_range(1.0, 3.5), _rng.randf_range(-2, 2)), 0.16, 0.04, 0.4, c, -2.0, 2.0)
	if ev.begins_with("sonagi"):   # 질풍 연사(성훈 님 화면 확인 지적): 맞힌 불꽃이 작아 약해 보였다 → 화살마다 또렷한 번쩍 + 불티
		vfx.star(at, GOLD, 1.25, 0.1, 4.2)
		vfx.sparks(at, _v3(dir) + Vector3(0, 0.3, 0), PALE, 10, 9.0, 50.0, 0.55, 0.22, 3.0)
	elif ev == "jachwi.b2":   # 끝까지 쫓는 살: 표식 적 둘레를 도는 빛 꼬리
		var id := vfx.ribbon_begin(Color(GOLD, 2.0), 0.14, 0.35)
		for k in 13:
			var a := TAU * float(k) / 12.0 + _clock * 4.0
			vfx.ribbon_add(id, at + Vector3(cos(a), 0.15 * sin(a * 2.0), sin(a)) * 0.9)
		vfx.ribbon_end(id)


func _on_link(e: Dictionary) -> void:
	var a := _v3(e["from"], 1.1)
	var b := _v3(e["to"], 1.1)
	match str(e["how"]):
		"bolt", "chain_bolt":
			_zigzag(a, b, BOLT_W, 0.12, 0.2)
			_zigzag(a, b, BOLT, 0.3, 0.26)
			vfx.star(b, BOLT_W, 1.5, 0.12, 4.5)
			vfx.sparks(b, Vector3.UP, BOLT, 8, 6.0, 160.0, 0.4, 0.2, 4.0)
		"burn":   # 옮겨붙는 불: 쓰러진 적에서 옆 적으로 불이 댕겨 건너감
			vfx.arc(a, b, Color(EMBER, 2.2), 0.3, 0.4, 1.2)
			vfx.star(b, EMBER, 1.4, 0.12, 3.6)
			for k in 6:
				_emit(b, Vector3(_rng.randf_range(-1, 1), _rng.randf_range(1.5, 3.0), _rng.randf_range(-1, 1)), 0.2, 0.05, 0.5, EMBER, 1.0, 1.5)
		_:   # 이음(룬 변형 형상): 금빛 호
			vfx.arc(a, b, Color(GOLD, 2.0), 0.16, 0.28, 0.6)
			vfx.star(b, GOLD, 1.1, 0.1, 3.0)


# ------------------------------------------------------------------ 퍼지는 고리 · 바위벽 · 도는 불기둥

func _on_ring_wave(e: Dictionary) -> void:
	var at := _v3(e["pos"])
	var r0 := float(e["r0"])
	var r1 := float(e["r1"])
	var life := maxf((r1 - r0) / maxf(float(e["speed"]), 0.1), 0.15)
	var look := str(e["look"])
	var c := GOLD
	var c2 := PALE
	match look:
		"fire_ring":   # 타작마당: 바닥에 둥근 불 고리가 달려 나감
			c = EMBER
			c2 = GOLD
		"moon", "moon_big":   # 달무리·보름달: 달처럼 둥근 빛 테
			c = PALE
			c2 = WHITE
	var el := str(e.get("elem", ""))
	if el != "":
		c2 = _ec(el)
	fx.shock(at + Vector3(0, 0.07, 0), r1, life, c)
	# 솟는 빛 커튼(g1.3.202 촬영: 허리 높이 충격 고리는 쿼터뷰에서 납작한 흰 띠로 읽힘 → 밑동 밝고 위로 스러지는 고리 벽)
	_band(at, maxf(r0, 0.6), r1, life * 1.15, c2 if el != "" else c, 1.3 if look == "moon_big" else 0.85, 1.25)
	if look == "moon_big":
		_band(at, maxf(r0, 0.6), r1 * 0.92, life * 1.3, c2, 0.55, 1.0, 0.08)
	vfx.ring_burst(at, c, 40 if look != "moon" else 28, r1 / life * 0.9)
	vfx.star(at + Vector3(0, 1.2, 0), c2, 2.4 if look == "moon_big" else 1.6, 0.16, 5.0)
	if look == "fire_ring":
		for k in 24:
			var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(k) / 24.0)
			_emit(at + d * (r0 + 0.3) + Vector3(0, 0.3, 0), d * (r1 - r0) / life, 0.3, 0.1, life, EMBER, 2.0, 0.0)
	_shake(0.2 if look != "moon_big" else 0.35)


func _add_wall(at: Vector3, r: float, life: float) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = at
	var rock := SkillFx._rock_mesh()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.27, 0.24)
	m.roughness = 0.95
	for k in 5:
		var mi := MeshInstance3D.new()
		mi.mesh = rock
		mi.material_override = m
		var s := r * _rng.randf_range(0.55, 0.85)
		var off := Vector3(_rng.randf_range(-r, r) * 0.45, 0, _rng.randf_range(-r, r) * 0.45)
		mi.transform = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(1.8, 2.8), s)), off + Vector3(0, s * 0.8, 0))
		n.add_child(mi)
	if quality > 0 and _walls.size() < 2:
		var lamp := OmniLight3D.new()   # 솟은 바위 밑동의 잿불 빛(빛나는 면 대신 빛으로 — 1060 예산: 벽 둘까지)
		lamp.light_color = EMBER
		lamp.light_energy = 0.8
		lamp.omni_range = r * 1.8
		lamp.shadow_enabled = false
		lamp.position = Vector3(0, 0.35, 0)
		n.add_child(lamp)
	for j in 8:   # 바위 틈에서 오르는 불티
		var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * r * _rng.randf_range(0.2, 0.6)
		_emit(at + d + Vector3(0, 0.3, 0), Vector3(0, _rng.randf_range(2.0, 4.5), 0), 0.22, 0.05, 0.9, EMBER, 0.6, 1.2, 0.2 + 0.05 * j)
	n.scale = Vector3(1, 0.01, 1)
	_walls.append({"node": n, "pos": at, "t": 0.0, "life": life + 0.6, "r": r, "fell": false})
	sfx._debris_burst(at, 10, Vector3.ZERO, 0.0, 2.0, 5.0, 4.0, 8.0, 0.06, 0.16, 0.6, r * 0.6)
	sfx._dust_ring(at, 12, r * 0.6, 1.8, 0.8, 2.2, 0.55)
	fx.shock(at + Vector3(0, 0.08, 0), r * 1.3, 0.35, AMBER)
	_shake(0.22)


func _fall_wall(center: Vector3, r: float) -> void:
	var best := -1
	var bd := 9.0
	for k in _walls.size():
		var d := (_walls[k]["pos"] as Vector3).distance_to(center)
		if not bool(_walls[k]["fell"]) and d < bd:
			bd = d
			best = k
	if best >= 0:
		_walls[best]["fell"] = true
		_walls[best]["t"] = maxf(float(_walls[best]["t"]), float(_walls[best]["life"]) - 0.6)
	sfx._debris_burst(center, 22, Vector3.ZERO, 0.0, 3.0, 8.0, 3.0, 7.0, 0.08, 0.22, 0.8, r * 0.5)
	sfx._dust_ring(center, 20, r * 0.5, 2.6, 0.8, 2.8, 0.6)
	sfx._impact.slam(center, Vector2.RIGHT, r)
	fx.shock(center + Vector3(0, 0.08, 0), r * 1.4, 0.45, AMBER)
	vfx.ring_burst(center, EMBER, 30, r * 3.0)
	_shake(0.3)


func _tick_walls(dt: float) -> void:
	var k := 0
	while k < _walls.size():
		var wl := _walls[k]
		wl["t"] = float(wl["t"]) + dt
		var t := float(wl["t"])
		var life := float(wl["life"])
		var n := wl["node"] as Node3D
		var up := smoothstep(0.0, 0.18, t)
		var down := smoothstep(life - 0.6, life, t)
		n.scale = Vector3(1.0 + 0.15 * down, maxf(up * (1.0 - down), 0.01), 1.0 + 0.15 * down)
		if t >= life:
			n.queue_free()
			_walls.remove_at(k)
			continue
		k += 1


func _orbit_on(count: int) -> void:
	_orbit_off()
	for j in count:
		var n := Node3D.new()
		add_child(n)
		# 사람 키 두 배 불기둥(g1.3.202 촬영: 원통 메시는 쿼터뷰에서 흰 막대로 읽힘 → 연소 시뮬 불꽃 묶음 FireFx로 세운 불)
		n.add_child(FireFx.flame(Vector3.ZERO, 0.55, 3.4, "forge", "bonfire"))
		n.add_child(FireFx.flame(Vector3(0.15, 0, -0.1), 0.3, 2.2, "ember", "torch"))
		if quality > 0 and j % 2 == 0:
			var l := OmniLight3D.new()
			l.light_color = EMBER
			l.light_energy = 2.0
			l.omni_range = 5.0
			l.position = Vector3(0, 1.4, 0)
			n.add_child(l)
		_orbit.append(n)
	vfx.ring_burst(player_view.position, EMBER, 30, 9.0)


func _orbit_off() -> void:
	for n in _orbit:
		vfx.star(n.position + Vector3(0, 1.6, 0), GOLD, 1.8, 0.14, 4.0)
		n.queue_free()
	_orbit.clear()


func _tick_orbit() -> void:
	if _orbit.is_empty():
		return
	var pts: Array[Vector2] = world.mods.orbit_points()
	if pts.size() != _orbit.size():
		_orbit_off()
		return
	for j in pts.size():
		var n := _orbit[j]
		var p := _v3(pts[j])
		var last := n.position
		n.position = p
		n.rotation.y = _clock * 6.0
		if _rng.randf() < 0.7:
			_emit(p + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.2, 3.4), _rng.randf_range(-0.3, 0.3)),
				(p - last) * 10.0 + Vector3(0, _rng.randf_range(1.0, 3.0), 0), 0.24, 0.05, 0.5, EMBER, 2.0, 2.0)
		if _rng.randf() < 0.3:
			fx.shock(p + Vector3(0, 0.05, 0), 0.9, 0.25, EMBER)


# ------------------------------------------------------------------ 얼음 가시 · 얼음 성

func _ice_shard(len: float, wd: float) -> Mesh:
	var pm := PrismMesh.new()
	pm.size = Vector3(wd, len, wd)
	return pm


func _ice_mat(alpha := 0.55) -> StandardMaterial3D:
	var key := "ice%.2f" % alpha
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.7, 0.9, 1.0, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.35, 0.6, 0.9)
	m.emission_energy_multiplier = 0.8
	m.roughness = 0.08
	m.metallic_specular = 1.0
	m.rim_enabled = true
	m.rim = 0.8
	_mats[key] = m
	return m


func _ice_spike(at: Vector3, r: float) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = at
	var big := MeshInstance3D.new()
	big.mesh = _ice_shard(3.2, 0.9)
	big.material_override = _ice_mat(0.7)
	big.position = Vector3(0, 1.6, 0)
	big.rotation = Vector3(_rng.randf_range(-0.12, 0.12), _rng.randf() * TAU, _rng.randf_range(-0.12, 0.12))
	n.add_child(big)
	for k in 6:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(k) / 6.0 + _rng.randf() * 0.5)
		var s := MeshInstance3D.new()
		s.mesh = _ice_shard(_rng.randf_range(1.0, 1.8), 0.45)
		s.material_override = _ice_mat(0.6)
		s.position = d * _rng.randf_range(0.5, 1.0) + Vector3(0, 0.6, 0)
		s.rotation = Vector3(d.z * 0.6, 0, -d.x * 0.6)
		n.add_child(s)
	n.scale = Vector3(1, 0.01, 1)
	_spikes.append({"node": n, "pos": at, "t": 0.0, "life": 1.4, "r": r, "inward": false})
	fx.shock(at + Vector3(0, 0.08, 0), r * 1.1, 0.35, FROST)
	vfx.ring_burst(at, FROST_W, 26, r * 3.0)
	vfx.star(at + Vector3(0, 2.2, 0), FROST_W, 2.6, 0.18, 5.0)
	_shake(0.25)


func _ice_ring(at: Vector3, count: int, r: float, life: float) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = at
	for k in count * 2:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(k) / float(count * 2))
		var s := MeshInstance3D.new()
		s.mesh = _ice_shard(_rng.randf_range(1.8, 2.8), _rng.randf_range(0.6, 0.9))
		s.material_override = _ice_mat(0.65)
		s.position = d * r + Vector3(0, 0.9, 0)
		s.rotation = Vector3(-d.z * 0.25, _rng.randf() * TAU, d.x * 0.25)
		n.add_child(s)
	n.scale = Vector3(1, 0.01, 1)
	_spikes.append({"node": n, "pos": at, "t": 0.0, "life": life + 0.25, "r": r, "inward": true})
	fx.shock(at + Vector3(0, 0.08, 0), r * 1.15, 0.4, FROST)
	vfx.ring_burst(at, FROST_W, 34, r * 2.2)


func _tick_spikes(dt: float) -> void:
	var k := 0
	while k < _spikes.size():
		var sp := _spikes[k]
		sp["t"] = float(sp["t"]) + dt
		var t := float(sp["t"])
		var life := float(sp["life"])
		var n := sp["node"] as Node3D
		var up := smoothstep(0.0, 0.16, t)
		n.scale = Vector3(1, maxf(up, 0.01), 1)
		if t >= life:   # 안으로(얼음 성)·사방으로(가시) 깨짐
			var at := sp["pos"] as Vector3
			var r := float(sp["r"])
			for j in 26:
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
				var from := at + d * (r if bool(sp["inward"]) else _rng.randf_range(0.0, 0.8)) + Vector3(0, _rng.randf_range(0.3, 2.4), 0)
				var v := (-d if bool(sp["inward"]) else d) * _rng.randf_range(4.0, 9.0) + Vector3(0, _rng.randf_range(0.5, 3.0), 0)
				_emit(from, v, 0.18, 0.05, 0.45, FROST_W, -9.0, 1.0)
			vfx.ring_burst(at, FROST_W, 24, r * 2.0)
			n.queue_free()
			_spikes.remove_at(k)
			continue
		k += 1


# ------------------------------------------------------------------ 머무는 탄(맴도는 칼·칼바람 폭풍·눌러앉은 회오리·하늘 돌개)

func _hold_color(look: String, style: String) -> Color:
	if look == "whirl" or look == "whirl_big" or style.begins_with("arrow"):
		return WIND
	if look == "vortex" or style.begins_with("crescent"):
		return PALE
	return EMBER


func _tick_holds(dt: float) -> void:
	var k := 0
	while k < _holds.size():
		var h := _holds[k]
		h["t"] = float(h["t"]) + dt
		var t := float(h["t"])
		if t >= float(h["life"]):
			_holds.remove_at(k)
			continue
		k += 1
		var at := h["pos"] as Vector3
		var r := float(h["r"])
		var look := str(h["look"])
		var c := _hold_color(look, str(h["style"]))
		h["acc"] = float(h["acc"]) + dt
		if float(h["acc"]) < 0.05:
			continue
		h["acc"] = 0.0
		match look:
			"vortex":   # 칼바람 폭풍: 멈춘 초승달이 소용돌이로 풀림
				for j in 3:
					var a := _clock * 7.0 + TAU * float(j) / 3.0
					var p := at + Vector3(cos(a), 0, sin(a)) * r * 0.8 + Vector3(0, 0.5 + 0.4 * j, 0)
					var tang := Vector3(-sin(a), 0.2, cos(a))
					vfx.sparks(p, tang, PALE, 3, 10.0, 20.0, 0.7, 0.16, 0.0)
				fx.shock(at + Vector3(0, 0.06, 0), r, 0.2, PALE)
			"whirl", "whirl_big":   # 눌러앉은 회오리(낙엽과 불티가 돎) · 하늘 돌개(떠오른 돌조각)
				var big := look == "whirl_big"
				for j in (6 if big else 4):
					var a := _clock * 8.0 + _rng.randf() * TAU
					var rr := r * _rng.randf_range(0.3, 1.0)
					var p := at + Vector3(cos(a), 0, sin(a)) * rr + Vector3(0, _rng.randf_range(0.2, 2.5 if not big else 5.0), 0)
					var col := Color(0.75, 0.6, 0.3) if j % 2 == 0 else (EMBER if not big else WIND)
					_emit(p, Vector3(-sin(a), 0, cos(a)) * 6.0 + Vector3(0, 2.0 if big else 0.8, 0), 0.18, 0.06, 0.4, col, 1.0, 1.0)
				if big and _rng.randf() < 0.35:
					sfx._debris_one(at + Vector3(_rng.randf_range(-r, r), 0.2, _rng.randf_range(-r, r)) * 0.6,
						Vector3(_rng.randf_range(-1, 1), _rng.randf_range(6.0, 10.0), _rng.randf_range(-1, 1)), _rng.randf_range(0.08, 0.18), 0.0, 0.0)
				vfx.sparks(at + Vector3(0, 1.2, 0), Vector3.UP, WIND, 4, 6.0, 180.0, 0.6, 0.2, -2.0)
			_:   # 맴도는 칼: 머무는 동안 땅에 둥근 불꽃 자국
				fx.shock(at + Vector3(0, 0.05, 0), r * 0.95, 0.22, c)
				for j in 3:
					var a := _rng.randf() * TAU
					_emit(at + Vector3(cos(a), 0, sin(a)) * r * 0.9 + Vector3(0, 0.15, 0), Vector3(0, _rng.randf_range(1.0, 2.5), 0), 0.2, 0.05, 0.45, c, 1.0, 2.0)


# ------------------------------------------------------------------ 탄에 붙는 것(매눈 바람 고리·하늘길·겨눔 줄·깊은 물수제비)

func _on_fire(e: Dictionary) -> void:
	var key: Variant = e.get("skey", &"")
	if str(key) == "":
		return
	var ev := _evo(key)
	var pl := world.player
	if pl.cast_n != _cast:
		_cast = pl.cast_n
		_shot = 0
		_slash_k = 0
	_shot += 1
	var p: Vector2 = e["pos"]
	var d: Vector2 = e["dir"]
	var at := _v3(p, 1.25)
	var fwd := _v3(d)
	var id := int(e["id"])
	match ev:
		"maenun.a":   # 넓은 매눈: 화살 둘레로 바람 고리 셋
			var nodes: Array = []
			for j in 3:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.7 + 0.35 * j
				ring.outer_radius = 0.78 + 0.35 * j
				ring.rings = 24
				ring.ring_segments = 3
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				m.albedo_color = Color(WIND.r * 1.6, WIND.g * 1.6, WIND.b * 1.6, 0.6)
				var mi := MeshInstance3D.new()
				mi.mesh = ring
				mi.material_override = m
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)
				nodes.append(mi)
			_attach[id] = {"kind": "rings", "nodes": nodes}
		"maenun.b":   # 숨은 급소: 겨눈 적에게 가는 빛 줄이 먼저 닿음
			vfx.beam(at, at + fwd * 16.0, Color(PALE, 1.6), 0.08, 0.35)
			vfx.star(at + fwd * 16.0, PALE, 0.8, 0.1, 3.0)
		"maenun.a2":   # 하늘길: 허공에 남는 긴 빛 길
			_attach[id] = {"kind": "sky", "rib": vfx.ribbon_begin(Color(PALE, 1.4), 0.55, 3.0), "nodes": []}
		"sonagi.b":   # 겨눈 소나기: 빛줄기가 갈수록 굵어짐
			vfx.star(at + fwd * 0.5, PALE, 0.7 + 0.18 * _shot, 0.1, 3.0 + 0.3 * _shot)
		"sonagi.b2":   # 끊임없는 시위: 시위가 달아올라 마지막 화살은 창만 함
			var f := clampf(float(_shot) / 12.0, 0.0, 1.0)
			vfx.star(at + fwd * 0.5, GOLD.lerp(WHITE, f), 0.8 + 1.2 * f, 0.1, 3.0 + 3.0 * f)
			if str(e["style"]) == "arrow_spear":
				vfx.beam(at, at + fwd * 3.0, Color(WHITE, 2.4), 0.5, 0.2)
				vfx.sparks(at, fwd, GOLD, 24, 16.0, 26.0, 0.9, 0.24, 2.0)
				_shake(0.22)
		"kalbaram.b":   # 한 줄 칼바람: 초승달이 겹칠수록 흰빛으로 밝아짐
			var f := clampf(float(_shot - 1) / 2.0, 0.0, 1.0)
			vfx.star(at + fwd * 0.8, AMBER.lerp(WHITE, f), 1.2 + 1.4 * f, 0.12, 3.0 + 3.0 * f)
			vfx.beam(at, at + fwd * (4.0 + 4.0 * f), Color(AMBER.lerp(WHITE, f), 1.2 + f), 0.3 + 0.3 * f, 0.18)
		"mulsujebi.b":
			_bounce[id] = 0
		"jachwi.a", "jachwi.b":   # 흩어진·한 놈의 자취: 빛 꼬리
			pass


func _on_bounce(e: Dictionary) -> void:
	var id := int(e["id"])
	var at := _v3(e["pos"], 1.0)
	if _bounce.has(id):   # 깊은 물수제비: 튈수록 굵고 밝아짐
		_bounce[id] = int(_bounce[id]) + 1
		var n := int(_bounce[id])
		vfx.star(at, SKIP.lerp(WHITE, clampf(n / 4.0, 0.0, 1.0)), 1.0 + 0.4 * n, 0.12, 3.0 + 0.8 * n)
		fx.shock(_v3(e["pos"], 0.06), 0.8 + 0.3 * n, 0.3, SKIP)
	var ev := _evo(e.get("skey", world.player.skill_key))
	if ev == "mulsujebi.a" or ev == "mulsujebi.a2":   # 두 물결: 튄 자리마다 물결 같은 빛 테 · 물보라: 빛 물방울이 사방으로
		fx.shock(_v3(e["pos"], 0.06), 1.6, 0.4, SKIP)
		fx.shock(_v3(e["pos"], 0.06), 1.0, 0.3, WHITE, 0.08)
		if ev == "mulsujebi.a2":
			for k in 16:
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
				_emit(at, d * _rng.randf_range(3.0, 6.0) + Vector3(0, _rng.randf_range(2.0, 4.0), 0), 0.16, 0.05, 0.6, SKIP, -9.0, 0.6)


func _drop_attach(id: int) -> void:
	if not _attach.has(id):
		return
	var rec: Dictionary = _attach[id]
	for n: Node3D in rec.get("nodes", []):
		n.queue_free()
	if rec.has("rib"):
		vfx.ribbon_end(int(rec["rib"]))
	_attach.erase(id)


func _tick_attach() -> void:
	if _attach.is_empty():
		return
	var live := {}
	for pr: Dictionary in world.combat.projectiles:
		live[int(pr["id"])] = pr
	for id: int in _attach.keys():
		if not live.has(id):
			_drop_attach(id)
			continue
		var pr: Dictionary = live[id]
		var at := _v3(pr["pos"], 1.25)
		var d: Vector2 = pr["dir"]
		var rec: Dictionary = _attach[id]
		match str(rec["kind"]):
			"rings":
				var nodes: Array = rec["nodes"]
				for j in nodes.size():
					var n := nodes[j] as Node3D
					n.position = at - _v3(d) * (0.6 + 0.5 * j)
					n.basis = Basis.looking_at(_v3(d), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, _clock * (6.0 + j))
			"sky":
				vfx.ribbon_add(int(rec["rib"]), at + Vector3(0, 0.6, 0))


# ------------------------------------------------------------------ 덫·바닥(줄지은 덫 빛 줄·큰 덫 이빨·바람길·땅 가르기·장대비)

func _on_trap_snap(e: Dictionary) -> void:
	var ev := _evo(e.get("skey", world.player.skill_key))
	var at := _v3(e["pos"])
	var r := float(e["r"])
	if ev == "deot.b":   # 큰 덫: 이빨처럼 솟는 빛 살
		for k in 12:
			var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(k) / 12.0)
			var b := at + d * r * 0.95
			vfx.beam(b, b - d * 0.5 + Vector3(0, 1.8, 0), Color(GOLD, 2.2), 0.2, 0.4)
		vfx.star(at + Vector3(0, 1.0, 0), GOLD, 2.2, 0.16, 5.0)
		_shake(0.25)
	elif ev == "deot.b2":   # 바람 구덩이: 땅이 패임
		sfx._impact.slam(at, Vector2.RIGHT, r * 0.6)
		sfx._dust_ring(at, 14, r * 0.4, 2.0, 0.8, 2.2, 0.5)
	var el := _elem(e.get("skey", world.player.skill_key))
	if el != "":
		fx.shock(at + Vector3(0, 0.07, 0), r * 1.1, 0.3, _ec(el))


func _on_zone_add(e: Dictionary) -> void:
	var zk := str(e.get("zkind", ""))
	var key: Variant = e.get("skey", &"")
	var at := _v3(e["pos"])
	var id := int(e["id"])
	match zk:
		"trap":
			var ev := _evo(key)
			if ev == "deot.a" or ev == "deot.a2":   # 줄지은 덫: 덫 사이에 옅은 빛 줄(이어 터지는 덫은 그 줄을 따라 터짐)
				for oid: int in _traps.keys():
					var o: Dictionary = _traps[oid]
					if absf(float(o["born"]) - _clock) < 0.4 and o["key"] == key and (o["pos"] as Vector3).distance_to(at) < 6.0:
						_trap_lines.append({"a": oid, "b": id, "line": {}})
				_traps[id] = {"pos": at, "key": key, "born": _clock}
		"crack":   # 하늘 가르기: 땅이 갈라진 줄이 2초 동안 주황으로 빛남
			_trail_link(str(key) + "|crack", at, EMBER, 2.4, 0.5, float(e["time"]), true)
		"wind":   # 바람의 길: 땅에 풀이 눕듯 빛 줄
			_trail_link(str(key) + "|wind", at, WIND, 1.8, 0.7, float(e["time"]), true)
		"sky_path":   # 하늘길: 허공 길 아래 땅에도 옅은 줄
			_trail_link(str(key) + "|sky", at, PALE, 1.4, 0.4, float(e["time"]), true)
		"frost_field":   # 서리 들판: 유리처럼 얼어 가는 땅
			fx.shock(at + Vector3(0, 0.06, 0), float(e["r"]), 0.8, FROST)
			for k in 18:
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(0.2, float(e["r"]))
				_emit(at + d + Vector3(0, 0.08, 0), Vector3(0, 0.3, 0), 0.32, 0.12, 1.4, FROST_W, 0.0, 1.0, _rng.randf() * 0.6)
			for k in 6:
				var a := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
				_crack_line(at, at + a * float(e["r"]) * _rng.randf_range(0.6, 1.0), FROST, float(e["time"]))
		"fire_pillar":   # 땅속의 해: 문자 모양 그대로 솟는 불기둥
			var r := float(e["r"])
			vfx.beam(at, at + Vector3(0, 12.0, 0), Color(EMBER, 2.4), r * 0.9, 0.6)
			vfx.beam(at, at + Vector3(0, 14.0, 0), Color(WHITE, 2.0), r * 0.3, 0.45)
			vfx.ring_burst(at, EMBER, 40, r * 3.2)
			fx.shock(at + Vector3(0, 0.08, 0), r * 1.2, 0.45, EMBER)
			sfx._flash(at + Vector3(0, 3.0, 0), EMBER, 4.5, r * 3.0 + 4.0, 0.6, 0.05)
			_shake(0.35)
		"wind_pit":   # 바람 구덩이: 바람 날이 돎(_tick_zone_fx)
			fx.shock(at + Vector3(0, 0.06, 0), float(e["r"]), 0.5, WIND)


## 같은 기술이 잇달아 남긴 바닥 점을 빛 줄로 잇는다(바람길·땅 가르기·하늘길).
func _trail_link(tag: String, at: Vector3, c: Color, e: float, w: float, life: float, ground: bool) -> void:
	if _trails.has(tag):
		var o: Dictionary = _trails[tag]
		var pa := o["pos"] as Vector3
		if _clock - float(o["t"]) < 1.2 and pa.distance_to(at) < 4.0:
			_line(pa + Vector3(0, 0.05, 0), at + Vector3(0, 0.05, 0), c, e, w, life, ground)
			if tag.ends_with("crack"):
				fx.fissure(pa, at, 0.8)
	_trails[tag] = {"pos": at, "t": _clock}


func _tick_traps() -> void:
	var k := 0
	while k < _trap_lines.size():
		var tl := _trap_lines[k]
		if not _traps.has(int(tl["a"])) or not _traps.has(int(tl["b"])):
			var ln: Dictionary = tl["line"]
			if not ln.is_empty():
				ln["life"] = minf(float(ln["life"]), float(ln["t"]) + 0.2)
			_trap_lines.remove_at(k)
			continue
		if (tl["line"] as Dictionary).is_empty():
			var a := _traps[int(tl["a"])]["pos"] as Vector3
			var b := _traps[int(tl["b"])]["pos"] as Vector3
			tl["line"] = _line(a + Vector3(0, 0.05, 0), b + Vector3(0, 0.05, 0), GOLD, 1.2, 0.16, 999.0, true)
		k += 1


## 바닥 기술마다 따로 도는 것(바람 구덩이 바람 날·서리 들판 반짝임·장대비 빛 줄·불기둥 불티).
func _tick_zone_fx(dt: float) -> void:
	_slow_acc += dt
	if _slow_acc < 0.08:
		return
	_slow_acc = 0.0
	for z: Dictionary in world.combat.zones:
		var zk := str(z["kind"])
		var at := _v3(z["pos"])
		var r := float(z["r"])
		match zk:
			"wind_pit":
				for j in 3:
					var a := _clock * 9.0 + TAU * float(j) / 3.0
					var p := at + Vector3(cos(a), 0, sin(a)) * r * 0.7 + Vector3(0, 0.5, 0)
					vfx.sparks(p, Vector3(-sin(a), 0.1, cos(a)), WIND, 3, 9.0, 15.0, 0.8, 0.15, 0.0)
			"frost_field":
				if _rng.randf() < 0.6:
					var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(0.0, r)
					vfx.star(at + d + Vector3(0, 0.1, 0), FROST_W, 0.5, 0.1, 3.0)
			"rain":   # 장대비: 머리 위에서 비스듬히 내리는 빛 줄
				for j in 2:
					var off := Vector3(_rng.randf_range(-r, r), 0, _rng.randf_range(-r, r)) * 0.8
					vfx.beam(at + off + Vector3(-1.6, 9.0, -1.0), at + off + Vector3(0, 0.2, 0), Color(PALE, 1.6), 0.1, 0.14)
			"fire_pillar":
				for j in 3:
					_emit(at + Vector3(_rng.randf_range(-r, r) * 0.4, 0.3, _rng.randf_range(-r, r) * 0.4), Vector3(0, _rng.randf_range(6.0, 11.0), 0), 0.34, 0.08, 0.7, EMBER, 0.0, 0.5)


# ------------------------------------------------------------------ 땅 빛 줄(풀)

## a → b 납작한 빛 줄(ground = 땅에 붙음, 아니면 그 높이 그대로). 돌려준 사전으로 수명을 줄일 수 있다.
func _line(a: Vector3, b: Vector3, c: Color, e: float, w: float, life: float, ground := true) -> Dictionary:
	if _line_free.is_empty():
		_release_line(_lines[0])
		_lines.remove_at(0)
	var mi: MeshInstance3D = _line_free.pop_back()
	var d := b - a
	var len := Vector2(d.x, d.z).length()
	mi.position = (a + b) * 0.5
	if ground:
		mi.position.y = maxf(mi.position.y, 0.05)
	mi.rotation = Vector3(0, -atan2(d.z, d.x), 0)
	mi.scale = Vector3(maxf(len, 0.05) + w * 0.5, 1.0, w)
	mi.visible = true
	var rec := {"mi": mi, "mat": mi.material_override, "c": c, "e": e, "t": 0.0, "life": life}
	_lines.append(rec)
	_set_line(rec, 0.0)
	return rec


func _crack_line(a: Vector3, b: Vector3, c: Color, life: float) -> void:
	var n := 3
	var prev := a
	var d := b - a
	var side := Vector3(-d.z, 0, d.x).normalized()
	for k in range(1, n + 1):
		var p := a + d * float(k) / float(n) + (side * _rng.randf_range(-0.35, 0.35) if k < n else Vector3.ZERO)
		_line(prev, p, c, 2.2, 0.14, life, true)
		prev = p


func _set_line(rec: Dictionary, f: float) -> void:
	var c: Color = rec["c"]
	var e := float(rec["e"]) * f
	(rec["mat"] as StandardMaterial3D).albedo_color = Color(c.r * e, c.g * e, c.b * e, clampf(f, 0.0, 1.0))


func _release_line(rec: Dictionary) -> void:
	var mi := rec["mi"] as MeshInstance3D
	mi.visible = false
	_line_free.append(mi)


func _tick_lines(dt: float) -> void:
	var k := 0
	while k < _lines.size():
		var ln := _lines[k]
		ln["t"] = float(ln["t"]) + dt
		var t := float(ln["t"])
		var life := float(ln["life"])
		if t >= life:
			_release_line(ln)
			_lines.remove_at(k)
			continue
		var f := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(life - minf(0.5, life * 0.5), life, t))
		f *= 0.85 + 0.15 * sin(_clock * 9.0 + float(k))
		_set_line(ln, f)
		k += 1


# ------------------------------------------------------------------ 적 상태(얼음 껍질·불탐 불티·약해짐 고리·느려짐 서리)

func _tick_status(dt: float) -> void:
	_burn_acc += dt
	var emit_burn := _burn_acc >= 0.07
	if emit_burn:
		_burn_acc = 0.0
	var frozen_now := {}
	var hex_now := {}
	var burns := 0
	for e: Enemy in world.enemies:
		if e.state == Enemy.State.DEAD:
			continue
		var at := _v3(e.pos)
		if e.frozen_t > 0.0:
			frozen_now[e.id] = true
			if not _ice.has(e.id) and _ice.size() < MAX_ICE:
				_ice[e.id] = {"node": _make_ice(e)}
			if _ice.has(e.id):
				(_ice[e.id]["node"] as Node3D).position = at
		if e.hex_t > 0.0:
			hex_now[e.id] = true
			if not _hex.has(e.id):
				_hex[e.id] = _make_hex(e)
			var h := _hex[e.id] as Node3D
			h.position = at + Vector3(0, 0.06, 0)
			h.rotation.y = _clock * 2.5
		if emit_burn and e.burn_t > 0.0 and burns < 30:
			burns += 1
			for j in 2:
				var p := at + Vector3(_rng.randf_range(-e.radius, e.radius) * 0.7, _rng.randf_range(0.2, e.height * 0.85), _rng.randf_range(-e.radius, e.radius) * 0.7)
				_emit(p, Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(1.2, 2.6), _rng.randf_range(-0.4, 0.4)), 0.2, 0.04, 0.5, EMBER, 1.5, 1.5)
		if emit_burn and e.slow_t > 0.0 and e.frozen_t <= 0.0 and _rng.randf() < 0.35:
			var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * e.radius
			_emit(at + d + Vector3(0, 0.15, 0), Vector3(0, 0.4, 0), 0.18, 0.06, 0.6, FROST_W, 0.0, 1.0)
	for id: int in _ice.keys():
		if not frozen_now.has(id):   # 얼음이 풀림: 껍질이 깨져 흩어짐
			var n := _ice[id]["node"] as Node3D
			vfx.sparks(n.position + Vector3(0, 1.0, 0), Vector3.UP, FROST_W, 14, 5.0, 170.0, 0.4, 0.3, 9.0)
			n.queue_free()
			_ice.erase(id)
	for id: int in _hex.keys():
		if not hex_now.has(id):
			(_hex[id] as Node3D).queue_free()
			_hex.erase(id)


## 얼어붙은 몸: 발치에서 자란 깎인 얼음이 몸을 물고 있다.
func _make_ice(e: Enemy) -> Node3D:
	return _body_shards(e, 7, _frozen_mat(), 0.95, 0.3)


## 약해진 몸: 어둠을 머금은 검은 가시 넷이 발밑에서 안쪽으로 휘어 몸을 옥죈다(빛나는 고리는 쓰지 않는다).
func _make_hex(e: Enemy) -> Node3D:
	return _body_shards(e, 4, _thorn_mat(), 0.62, 0.55)


static var _shard_m: ArrayMesh
static var _froz: ShaderMaterial
static var _thorn: StandardMaterial3D


static func _frozen_mat() -> Material:
	if _froz == null:
		_froz = ShaderMaterial.new()
		_froz.shader = FormFx.ICE
		_froz.set_shader_parameter(&"noise3", RuneFx.NOISE3)
	return _froz


static func _thorn_mat() -> Material:
	if _thorn == null:
		_thorn = StandardMaterial3D.new()
		_thorn.albedo_color = Color(0.05, 0.035, 0.07)
		_thorn.roughness = 0.42
		_thorn.normal_enabled = true
		_thorn.normal_texture = GroundImpact.ROCK_NOR
		_thorn.uv1_triplanar = true
		_thorn.rim_enabled = true
		_thorn.rim = 0.7
		_thorn.emission_enabled = true
		_thorn.emission = Color(0.16, 0.05, 0.26)
		_thorn.emission_energy_multiplier = 0.5
	return _thorn


func _body_shards(e: Enemy, count: int, m: Material, tall: float, lean: float) -> Node3D:
	if _shard_m == null:
		_shard_m = FormFx._spike_mesh()
	var n := Node3D.new()
	add_child(n)
	var h := maxf(e.height, 1.0)
	var rr := maxf(e.radius, 0.35)
	for k in count:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 0.5) / count + _rng.randf_range(-0.25, 0.25))
		var s := MeshInstance3D.new()
		s.mesh = _shard_m
		s.material_override = m
		var len := h * tall * _rng.randf_range(0.6, 1.0)
		var wide := maxf(rr * 1.5, 0.6) * _rng.randf_range(0.8, 1.15)
		var up := (Vector3.UP - d * lean * _rng.randf_range(0.6, 1.2)).normalized()
		s.basis = Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(wide, len, wide))
		s.position = d * rr * 1.05
		n.add_child(s)
	return n


# ------------------------------------------------------------------ 매 프레임

func render(_alpha: float) -> void:
	var dt := get_process_delta_time()
	if dt <= 0.0:
		dt = 1.0 / 60.0
	_clock += dt
	if world.combat == null:
		return
	_tick_status(dt)
	_tick_orbit()
	_tick_walls(dt)
	_tick_spikes(dt)
	_tick_holds(dt)
	_tick_attach()
	_tick_traps()
	_tick_zone_fx(dt)
	_tick_lines(dt)
	_tick_bands(dt)
	_glow.tick(dt)
