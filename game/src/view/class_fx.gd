class_name ClassFx
extends Node3D
## 길잡이·점등사 화면 연출(g1.3.114, knowledge/claude/직업-3종-스킬-기준서-v2.md). 파수꾼(대검)의 연출은 SkillFx가 맡고,
## 여기는 ClassCombat이 굴리는 것(화살·룬 탄·바닥에 남는 것·사냥감 표식·등불막)과 그 사건을 그린다.
## 색 규칙(아트 0-4 · 기준서 v2 2장): 빛 = 호박빛·금빛, 서리 문자 = 옅은 푸른빛, 잿불 문자 = 주황. 붉은색은 적 공격 전용이라 쓰지 않는다.
## '빛을 놓는다'가 세 직업 공통 동사라, 바닥에 남는 것은 모두 땅을 밝히는 빛(룬 원 셰이더 + 불빛)으로 그린다.
## 알갱이·땅 먼지·흔들림은 SkillFx의 것을 같이 쓴다(같은 셰이더·같은 그래픽 단계 규칙).

const RUNE_SEAL_SHADER: Shader = preload("res://src/view/shaders/rune_seal.gdshader")
const GLOW_SHADER: Shader = preload("res://src/view/shaders/fx_glow.gdshader")
const AMBER := Color(1.0, 0.56, 0.2)
const GOLD := Color(1.0, 0.8, 0.42)
const PALE := Color(1.0, 0.92, 0.72)       ## 화살 깃빛(흰 금)
const FROST := Color(0.55, 0.82, 1.0)      ## 서리 문자
const FROST_W := Color(0.88, 0.96, 1.0)
const EMBER := Color(1.0, 0.45, 0.12)      ## 잿불 문자·불길
const SHADOW := Color(0.62, 0.66, 0.8)     ## 메아리 화살(잔상)
const PROJ_Y := 1.25                       ## 화살·탄이 나는 높이(m)
const N_GLOW := 260
const N_LIGHT := 4

## 바닥에 남는 것 종류 → [룬 원 색, 흰 핵 색, 불빛 색, 불빛 세기]
const ZONE_LOOK := {
	"flare": [GOLD, PALE, Color(1.0, 0.86, 0.6), 2.6],
	"rain": [GOLD, PALE, Color(1.0, 0.82, 0.55), 1.2],
	"lantern": [AMBER, PALE, Color(1.0, 0.7, 0.38), 2.0],
	"fire": [EMBER, GOLD, Color(1.0, 0.5, 0.2), 2.4],
	"frost": [FROST, FROST_W, Color(0.6, 0.85, 1.0), 0.9],
	"ember": [EMBER, GOLD, Color(1.0, 0.5, 0.2), 0.9],
}

var world: World
var player_view: ActorView
var sfx: SkillFx
var fx: CombatFx
var quality := 1

var _glow: SkillFx.Particles
var _rng := RandomNumberGenerator.new()
var _proj: Dictionary = {}     ## id → {node, style}
var _zones: Dictionary = {}    ## id → {decal, mat, light, extra, kind, t, end_t(-1 = 살아 있음), r, pos}
var _mark: Node3D
var _mark_ring: MeshInstance3D
var _ward: MeshInstance3D
var _ward_mat: StandardMaterial3D
var _ward_broke := 0
var _lanterns: Array[Node3D] = []
var vfx: VfxKit   ## 잔상 띠·번쩍·불티 줄(g1.3.130, WorldView가 넣음)
var _lights: Array[OmniLight3D] = []
var _light_t: PackedFloat32Array = PackedFloat32Array()
var _light_life: PackedFloat32Array = PackedFloat32Array()
var _light_e: PackedFloat32Array = PackedFloat32Array()
var _light_next := 0
var _clock := 0.0
var _blink_from := Vector2.INF
var enemy_at := Callable()     ## 적 번호 → 그려진 몸 자리(WorldView가 넣음)
var _mark_k := 0.0             ## 나타남·사라짐 0~1(표식 · 등불막 · 궤도 등불, g1.3.195 — 한 프레임에 불쑥 나타나지 않게)
var _mark_was := -1
var _ward_k := 0.0
var _lant_k := 0.0
var _last_dash_n := 0
var _mats: Dictionary = {}


func setup(w: World, pv: ActorView, skill_fx: SkillFx, combat_fx: CombatFx) -> void:
	world = w
	player_view = pv
	sfx = skill_fx
	fx = combat_fx
	_rng.seed = 11
	var gm := ShaderMaterial.new()
	gm.shader = GLOW_SHADER
	_glow = SkillFx.Particles.new(self, N_GLOW, gm, 1.0)
	for i in N_LIGHT:
		var l := OmniLight3D.new()
		l.visible = false
		l.shadow_enabled = false
		add_child(l)
		_lights.append(l)
	_light_t.resize(N_LIGHT)
	_light_life.resize(N_LIGHT)
	_light_e.resize(N_LIGHT)
	for i in N_LIGHT:
		_light_t[i] = -1.0
	_build_mark()
	_build_ward()


## 지금 주인공이 이 연출을 쓰는 직업인가(파수꾼은 SkillFx).
func active() -> bool:
	return world.player != null and world.player.class_id != "berserker"


func clear_all() -> void:
	for id: int in _proj.keys():
		(_proj[id]["node"] as Node3D).queue_free()
	_proj.clear()
	for id: int in _zones.keys():
		_free_zone(_zones[id])
	_zones.clear()


# ------------------------------------------------------------------ 매 프레임

func render(alpha: float) -> void:
	var dt := get_process_delta_time()
	if dt <= 0.0:
		dt = 1.0 / 60.0
	_clock += dt
	if world.combat == null:
		return
	_sync_projectiles(alpha, dt)
	_sync_zones(dt)
	_tick_mark(dt)
	_tick_ward(dt)
	_tick_lanterns(alpha, dt)
	_tick_blink()
	_glow.tick(dt)
	_tick_lights(dt)


func _sync_projectiles(alpha: float, dt: float) -> void:
	var seen := {}
	for pr: Dictionary in world.combat.projectiles:
		var id := int(pr["id"])
		seen[id] = true
		var style := str(pr["style"])
		if style.begins_with("glyph"):
			continue   # 날아가는 룬 문자는 RuneGlyphFx가 그린다(칼이 새긴 글자 그대로)
		if not _proj.has(id):
			var n := _make_proj(style)
			add_child(n)
			_proj[id] = {"node": n, "style": style, "last": Vector3.INF, "rib": _ribbon_for(style)}
		var rec: Dictionary = _proj[id]
		var node := rec["node"] as Node3D
		var a: Vector2 = pr["prev"]
		var b: Vector2 = pr["pos"]
		var p2 := a.lerp(b, alpha)
		var d: Vector2 = pr["dir"]
		var at := Vector3(p2.x, PROJ_Y, p2.y)
		node.position = at
		node.rotation = Vector3(0, -d.angle(), 0)
		if style.begins_with("bolt") or style == "book":
			node.rotate_object_local(Vector3.RIGHT, _clock * 9.0)
		_trail(style, rec, at, Vector3(d.x, 0, d.y), dt)
		if vfx != null:
			vfx.ribbon_add(int(rec["rib"]), at)
		rec["last"] = at
	for id: int in _proj.keys():
		if not seen.has(id):
			(_proj[id]["node"] as Node3D).queue_free()
			if vfx != null:
				vfx.ribbon_end(int(_proj[id]["rib"]))
			_proj.erase(id)


## 날아가는 것 뒤의 잔상 띠(g1.3.130): 화살 = 가늘고 긴 흰 금빛, 꿰는 화살 = 굵고 오래, 룬 탄 = 호박빛 굵은 띠.
## 참고작처럼 점 알갱이가 아니라 이어진 띠 — 흰 핵은 HDR이라 빛이 번진다(fx_ribbon.gdshader).
func _ribbon_for(style: String) -> int:
	if vfx == null:
		return -1
	var s := style.trim_prefix("shadow_")
	var c := PALE
	var w := 0.16
	var life := 0.16
	match s:
		"arrow_heavy":
			c = GOLD
			w = 0.24
			life = 0.2
		"arrow_pierce":
			c = Color(GOLD.r, GOLD.g, GOLD.b, 2.2)
			w = 0.55
			life = 0.4
		"feather":
			c = GOLD
			w = 0.2
			life = 0.3
		"bolt":
			c = Color(AMBER.r, AMBER.g, AMBER.b, 1.4)
			w = 0.34
			life = 0.18
		"bolt_big":
			c = Color(AMBER.r, AMBER.g, AMBER.b, 2.0)
			w = 0.6
			life = 0.26
		"book":
			c = AMBER
			w = 0.2
			life = 0.3
	if style.begins_with("shadow_"):
		c = Color(SHADOW.r, SHADOW.g, SHADOW.b, 0.8)
	return vfx.ribbon_begin(c, w, life)


## 날아가는 동안 뒤로 흩어지는 빛 알갱이(간격 0.18m 안팎).
func _trail(style: String, rec: Dictionary, at: Vector3, fwd: Vector3, _dt: float) -> void:
	var last: Vector3 = rec["last"]
	if last == Vector3.INF:
		return
	var dist := at.distance_to(last)
	var gap := 0.18 if quality > 0 else 0.4
	var n := mini(int(dist / gap), 10)
	var c := PALE
	var sz := 0.17
	var life := 0.34
	match style:
		"arrow_heavy":
			c = GOLD
			sz = 0.2
			life = 0.4
		"arrow_pierce":
			c = GOLD
			sz = 0.3
			life = 0.55
		"feather":
			c = GOLD
			sz = 0.16
		"bolt":
			c = AMBER
			sz = 0.22
			life = 0.32
		"bolt_big":
			c = AMBER
			sz = 0.36
			life = 0.45
		"book":
			c = AMBER
			sz = 0.14
	if style.begins_with("shadow_"):
		c = SHADOW
	for i in n:
		var p := last.lerp(at, (float(i) + _rng.randf()) / float(maxi(n, 1)))
		var jit := Vector3(_rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.05, 0.05))
		_glow.emit(p + jit, -fwd * _rng.randf_range(0.3, 1.2) + jit * 4.0, sz, sz * 0.2, life, c, 0.4, 2.0, 0.0, _rng)


func _sync_zones(dt: float) -> void:
	var seen := {}
	for z: Dictionary in world.combat.zones:
		var id := int(z["id"])
		seen[id] = true
		if not _zones.has(id):
			_zones[id] = _make_zone(z)
		var rec: Dictionary = _zones[id]
		rec["t"] = float(rec["t"]) + dt
		rec["left"] = float(z["left"])
		_tick_zone(rec, dt)
	for id: int in _zones.keys():
		var rec: Dictionary = _zones[id]
		if not seen.has(id) and float(rec["end_t"]) < 0.0:
			rec["end_t"] = 0.0
		if float(rec["end_t"]) >= 0.0:
			rec["end_t"] = float(rec["end_t"]) + dt
			var f := clampf(float(rec["end_t"]) / 0.6, 0.0, 1.0)
			(rec["mat"] as ShaderMaterial).set_shader_parameter(&"fade", 1.0 - f)
			var l := rec["light"] as OmniLight3D
			if l != null:
				l.light_energy = float(rec["energy"]) * (1.0 - f) * float(rec.get("lit", 1.0))
			var ex := rec["extra"] as Node3D
			if ex != null:   # 빛 기둥은 가늘어지고 등불은 오므라들며 꺼진다(예전엔 끝나는 프레임에 툭 사라짐)
				var g := maxf(1.0 - f * f * (3.0 - 2.0 * f), 0.01)
				ex.scale = Vector3(g, 1.0, g) if str(rec["kind"]) == "flare" else Vector3.ONE * g
			if f >= 1.0:
				_free_zone(rec)
				_zones.erase(id)


func _look(rec: Dictionary) -> Array:
	var k := str(rec["glyph"]) if str(rec["glyph"]) != "" else str(rec["kind"])
	return ZONE_LOOK.get(k, ZONE_LOOK["flare"])


func _make_zone(z: Dictionary) -> Dictionary:
	var pos: Vector2 = z["pos"]
	var r := float(z["r"])
	var rec := {"id": int(z["id"]), "kind": str(z["kind"]), "glyph": str(z["glyph"]), "pos": Vector3(pos.x, 0, pos.y), "r": r,
		"t": 0.0, "end_t": -1.0, "time": float(z["time"]), "left": float(z["left"]), "acc": 0.0}
	var look := _look(rec)
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1, 1)
	mi.mesh = plane
	var m := ShaderMaterial.new()
	m.shader = RUNE_SEAL_SHADER
	m.set_shader_parameter(&"seed", _rng.randf() * 10.0)
	m.set_shader_parameter(&"hot", look[0])
	m.set_shader_parameter(&"white", look[1])
	m.set_shader_parameter(&"rune", 1.0)
	m.set_shader_parameter(&"reveal", 0.0)
	m.set_shader_parameter(&"heat", 1.0)
	m.set_shader_parameter(&"fade", 1.0)
	m.set_shader_parameter(&"scorch", 0.55 if str(z["kind"]) == "fire" else 0.25)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(pos.x, 0.04 + 0.001 * float(int(z["id"]) % 20), pos.y)
	var dsize := r * 2.0 * (1.0 if str(z["kind"]) != "rain" else 1.08)
	mi.scale = Vector3(dsize, 1.0, dsize)
	add_child(mi)
	rec["decal"] = mi
	rec["mat"] = m
	rec["energy"] = float(look[3])
	rec["light"] = null
	if quality > 0:
		var l := OmniLight3D.new()
		l.light_color = look[2]
		l.omni_range = r * 1.6 + 1.5
		l.omni_attenuation = 1.2
		l.light_energy = 0.0
		l.position = Vector3(pos.x, 1.6 if str(z["kind"]) != "lantern" else 2.4, pos.y)
		add_child(l)
		rec["light"] = l
	var extra: Node3D = null
	match str(z["kind"]):
		"flare":   # 빛 기둥: 꽂힌 화살 위로 솟는 옅은 빛 기둥(더해 그리기)
			extra = _beam(r * 0.16, 5.5, GOLD)
			extra.position = Vector3(pos.x, 0, pos.y)
		"lantern":   # 공중에 뜬 큰 등불(쇠 살 + 호박 핵)
			extra = _lantern_node(1.6)
			extra.position = Vector3(pos.x, 2.4, pos.y)
	if extra != null:
		add_child(extra)
	rec["extra"] = extra
	# 놓는 순간: 빛이 번쩍 + 둘레로 알갱이
	_burst(Vector3(pos.x, 0.3, pos.y), look[0], 14 if quality > 0 else 6, 3.0, 0.5)
	if vfx != null:   # 놓는 순간의 빛 줄기(신호탄은 하늘로 솟고, 화살비는 하늘에서 쏟아짐)
		var base := Vector3(pos.x, 0.1, pos.y)
		var col: Color = look[0]
		match str(z["kind"]):
			"flare":
				vfx.beam(base, base + Vector3(0, 16.0, 0), Color(col, 2.4), 0.7, 0.45)
				vfx.ring_burst(base, col, 20, 7.0)
			"rain":
				for k in 5:
					var off := Vector3(_rng.randf_range(-r, r), 0, _rng.randf_range(-r, r)) * 0.7
					vfx.beam(base + off + Vector3(-1.5, 14.0, -1.0), base + off, Color(col, 2.0), 0.22, 0.25)
			"glyph":
				vfx.star(base + Vector3(0, 1.0, 0), col, r * 0.8, 0.14, 4.0)
			"lantern":   # 꺼지지 않는 등「초롱」(g1.3.154): 땅에서 등까지 빛이 타고 올라 불이 붙고, 등 위로 가는 기둥 + 밝아질 둘레 고리
				var lamp := base + Vector3(0, 2.3, 0)
				vfx.beam(base, lamp, Color(AMBER, 1.8), 0.32, 0.45)
				vfx.beam(lamp, lamp + Vector3(0, 9.0, 0), Color(col, 1.6), 0.16, 0.5)
				vfx.star(lamp, col, 2.4, 0.2, 4.0)
				vfx.ring_burst(base, col, 18, r * 1.4)
				vfx.light(lamp, col, 4.0, r + 4.0, 0.5)
				fx.shock(base, r, 0.7, AMBER)
	return rec


func _tick_zone(rec: Dictionary, dt: float) -> void:
	var t := float(rec["t"])
	var m := rec["mat"] as ShaderMaterial
	m.set_shader_parameter(&"reveal", clampf(t / 0.25, 0.0, 1.0))
	# 남은 시간 마지막 1초 동안 식는다
	var left := float(rec["left"])
	m.set_shader_parameter(&"heat", clampf(0.45 + 0.55 * left, 0.45, 1.0))
	var l := rec["light"] as OmniLight3D
	var look := _look(rec)
	var pulse := 0.85 + 0.15 * sin(_clock * 5.0 + float(rec["id"]))
	if l != null and float(rec["end_t"]) < 0.0:
		var lit := pulse * clampf(left / 0.6, 0.3, 1.0)
		rec["lit"] = lit   # 끝날 때 이 밝기에서 이어 꺼진다
		l.light_energy = float(rec["energy"]) * smoothstep(0.0, 0.15, t) * lit
	var at: Vector3 = rec["pos"]
	var r := float(rec["r"])
	rec["acc"] = float(rec["acc"]) + dt
	var k := 1.0 if quality > 0 else 0.4
	match str(rec["kind"]):
		"flare":
			var ex := rec["extra"] as Node3D
			if ex != null:
				ex.scale = Vector3(1.0, clampf(t / 0.2, 0.05, 1.0), 1.0)
			while float(rec["acc"]) > 0.05 / k:
				rec["acc"] = float(rec["acc"]) - 0.05 / k
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(0.0, r * 0.35)
				_glow.emit(at + d + Vector3(0, 0.2, 0), Vector3(0, _rng.randf_range(2.0, 4.0), 0), 0.16, 0.05, 1.0, GOLD, 0.5, 0.6, 0.0, _rng)
		"rain":   # 하늘에서 빛 화살이 쏟아진다: 위에서 떨어지는 빛줄기 + 꽂힌 자리 흙먼지
			while float(rec["acc"]) > 0.022 / k:
				rec["acc"] = float(rec["acc"]) - 0.022 / k
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * sqrt(_rng.randf()) * r
				var top := at + d + Vector3(-1.2, 7.0, -1.2)
				_glow.emit(top, Vector3(1.2, -7.0, 1.2) * 3.2, 0.2, 0.12, 0.32, PALE, 0.0, 0.0, 0.0, _rng)
				if _rng.randf() < 0.25:
					sfx._impact.dust(at + d, 1, 0.1, 1.2, 0.7, 0.3, Vector3.ZERO, 0.2)
				if vfx != null and _rng.randf() < 0.18:   # 몇 발은 빛 꼬리를 단 화살 + 꽂힌 자리 불티
					vfx.beam(top, at + d + Vector3(0, 0.05, 0), Color(GOLD, 1.8), 0.14, 0.14)
					vfx.sparks(at + d + Vector3(0, 0.1, 0), Vector3.UP, GOLD, 4, 4.0, 70.0, 0.3, 0.2, 10.0)
		"lantern":
			var ex := rec["extra"] as Node3D
			if ex != null:
				ex.position.y = 2.4 + 0.12 * sin(_clock * 2.0)
				ex.scale = Vector3.ONE * smoothstep(-0.03, 0.3, t)
				ex.rotation.y += dt * 0.8
			# 등불이 숨 쉬듯 1.6초마다 둘레(밝아진 땅 끝)까지 빛 고리를 민다 — 안이 지켜지는 곳임을 보이게(g1.3.154)
			var beat := int(t / 1.6)
			if beat != int(rec.get("beat", 0)) and float(rec["left"]) > 0.5:
				rec["beat"] = beat
				fx.shock(at + Vector3(0, 0.05, 0), r, 0.9, Color(AMBER, 0.7))
				if vfx != null:
					vfx.star(at + Vector3(0, 2.4, 0), AMBER, 1.2, 0.18, 2.5)
			while float(rec["acc"]) > 0.12 / k:
				rec["acc"] = float(rec["acc"]) - 0.12 / k
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(r * 0.6, r)
				_glow.emit(at + d + Vector3(0, 0.1, 0), Vector3(0, _rng.randf_range(0.6, 1.4), 0), 0.12, 0.04, 1.4, AMBER, 0.2, 0.3, 0.0, _rng)
		"fire":   # 대일몰 뒤 불길: 땅에서 불티가 솟고 아지랑이처럼 흔들린다
			while float(rec["acc"]) > 0.03 / k:
				rec["acc"] = float(rec["acc"]) - 0.03 / k
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * sqrt(_rng.randf()) * r
				_glow.emit(at + d + Vector3(0, 0.1, 0), Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(1.5, 3.5), _rng.randf_range(-0.4, 0.4)),
					0.24, 0.06, _rng.randf_range(0.5, 0.9), EMBER if _rng.randf() < 0.6 else GOLD, 1.2, 0.8, 0.0, _rng)
		"glyph":   # 새긴 문자: 문자 둘레로 천천히 도는 알갱이(서리 = 아래로 내려앉음, 잿불 = 위로 오름)
			var frost := str(rec["glyph"]) == "frost"
			while float(rec["acc"]) > 0.09 / k:
				rec["acc"] = float(rec["acc"]) - 0.09 / k
				var a := _clock * 1.3 + _rng.randf() * TAU
				var d := Vector3(cos(a), 0, sin(a)) * r * _rng.randf_range(0.75, 0.95)
				var v := Vector3(0, -0.3 if frost else _rng.randf_range(0.8, 1.8), 0)
				_glow.emit(at + d + Vector3(0, 0.4 if frost else 0.1, 0), v, 0.13, 0.04, 0.9, look[0], 0.0 if frost else 0.6, 0.5, 0.0, _rng)


func _free_zone(rec: Dictionary) -> void:
	for k: String in ["decal", "light", "extra"]:
		var n: Node = rec.get(k)
		if n != null and is_instance_valid(n):
			n.queue_free()


# ------------------------------------------------------------------ 사건

func on_event(e: Dictionary) -> void:
	if not active() or str(e.get("style", "")).begins_with("glyph"):
		return
	match e["kind"]:
		&"proj_fire":
			var p: Vector2 = e["pos"]
			var d: Vector2 = e["dir"]
			var style := str(e["style"])
			var at := Vector3(p.x, PROJ_Y, p.y)
			var c := AMBER if style.begins_with("bolt") or style == "book" else PALE
			if style.begins_with("shadow_"):
				c = SHADOW
			var big := style in ["arrow_heavy", "arrow_pierce", "bolt_big"]
			for i in (8 if big else 3):
				var v := Vector3(d.x, 0, d.y).rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7)) * _rng.randf_range(1.0, 3.5)
				_glow.emit(at, v + Vector3(0, _rng.randf_range(0.0, 1.0), 0), 0.14 if big else 0.1, 0.03, 0.25, c, 0.0, 3.0, 0.0, _rng)
			if vfx != null:   # 활시위·지팡이 끝 번쩍(쏘는 순간이 보이게)
				var fwd := Vector3(d.x, 0, d.y)
				vfx.star(at + fwd * 0.4, c, 1.6 if big else 0.7, 0.1, 4.0 if big else 2.5)
				if big:
					vfx.sparks(at, fwd, c, 16, 14.0, 22.0, 0.8, 0.22, 2.0)
					vfx.sparks(at, -fwd + Vector3(0, 0.4, 0), c, 8, 5.0, 60.0, 0.4, 0.3, 6.0)
			if big:
				_flash(at, c, 1.6, 5.0, 0.18, 0.1)
				if style == "arrow_pierce":
					fx.shock(Vector3(p.x, 0.1, p.y) + Vector3(d.x, 0, d.y) * 0.8, 1.6, 0.25, GOLD)
					sfx.shake_req = maxf(sfx.shake_req, 0.14)
		&"proj_end":
			var p: Vector2 = e["pos"]
			var style := str(e["style"])
			if not style.begins_with("bolt"):
				_burst(Vector3(p.x, PROJ_Y * 0.6, p.y), PALE if not style.begins_with("shadow_") else SHADOW, 4, 1.5, 0.25)
		&"proj_burst":
			var p: Vector2 = e["pos"]
			var r := float(e["r"])
			var big := str(e["style"]) == "bolt_big"
			var at := Vector3(p.x, 0.0, p.y)
			fx.shock(at + Vector3(0, 0.08, 0), r * 1.1, 0.3, AMBER)
			_burst(at + Vector3(0, PROJ_Y * 0.8, 0), AMBER, 16 if big else 9, 4.5 if big else 3.0, 0.35)
			_flash(at + Vector3(0, 1.2, 0), AMBER, 2.4 if big else 1.4, r * 3.0 + 2.0, 0.22, 0.08)
			if big:
				sfx._impact.dust(at, 4, r * 0.5, 2.5, 1.0, 0.4, Vector3.ZERO, 0.3)
				sfx.shake_req = maxf(sfx.shake_req, 0.12)
		&"glyph_read":   # 문자가 읽혀 터짐: 문자 색의 빛기둥 + 땅을 미는 먼지 + 흔들림
			var p: Vector2 = e["pos"]
			var r := float(e["r"])
			var frost := str(e["glyph"]) == "frost"
			var c := FROST if frost else EMBER
			var at := Vector3(p.x, 0.0, p.y)
			fx.shock(at + Vector3(0, 0.1, 0), r * 1.3, 0.4, c)
			fx.shock(at + Vector3(0, 0.1, 0), r * 0.7, 0.3, FROST_W if frost else GOLD, 0.06)
			if vfx != null:   # 문자가 읽히며 하늘로 솟는 빛 기둥 + 사방 불티
				vfx.beam(at + Vector3(0, 0.1, 0), at + Vector3(0, 7.0, 0), Color(c, 2.6), r * 0.55, 0.32)
				var from: Vector2 = e.get("from", Vector2.INF)
				var pl := world.player
				if from == Vector2.INF and pl.act == Player.Act.SKILL and pl.skill_key == &"skill_r" and pl.skills.get(&"skill_r", {}).has("strikes") \
						and ((pl.skills[&"skill_r"]["strikes"] as Array)[0] as Dictionary).has("read"):
					from = pl.pos   # 6m 둘레 문자는 R의 서리 판정이 먼저 읽는다 — 그것도 읊어서 댕긴 것
				if from != Vector2.INF:   # 연쇄 점화「댕김」(g1.3.154): 읊은 자리(지팡이)에서 문자까지 불길이 호를 그리며 댕겨 간다
					var src := Vector3(from.x, 1.7, from.y)
					vfx.arc(src, at + Vector3(0, 0.6, 0), Color(c, 2.2), 0.16, 0.34, 1.2 + 0.08 * src.distance_to(at))
					vfx.arc(src, at + Vector3(0, 0.6, 0), Color(c, 0.8), 0.5, 0.42, 1.2 + 0.08 * src.distance_to(at))
				vfx.star(at + Vector3(0, 1.0, 0), c, r * 1.1, 0.16, 5.0)
				vfx.ring_burst(at, c, 30, 9.0)
			for i in (26 if quality > 0 else 12):
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(0.0, r * 0.8)
				_glow.emit(at + d + Vector3(0, 0.2, 0), Vector3(d.x * 1.2, _rng.randf_range(4.0, 9.0), d.z * 1.2), 0.24, 0.06,
					_rng.randf_range(0.4, 0.7), c, -6.0 if frost else 0.5, 1.0, 0.0, _rng)
			sfx._impact.dust(at, 6, r * 0.6, 3.0, 1.2, 0.4, Vector3.ZERO, 0.3)
			_flash(at + Vector3(0, 1.4, 0), c, 3.0, r * 3.0 + 3.0, 0.35, 0.06)
			sfx.shake_req = maxf(sfx.shake_req, 0.2)
		&"mark_set":
			var p: Vector2 = e["pos"]
			_burst(Vector3(p.x, 1.6, p.y), GOLD, 8, 2.0, 0.3)
		&"mark_hop":   # 표식이 옮아감: 쓰러진 자리에서 다음 사냥감까지 빛 알갱이 줄
			var a: Vector2 = e["from"]
			var b: Vector2 = e["to"]
			var n := int(a.distance_to(b) / 0.35)
			for i in mini(n, 40):
				var f := float(i) / float(maxi(n, 1))
				var p := a.lerp(b, f)
				_glow.emit(Vector3(p.x, 1.2 + sin(f * PI) * 1.4, p.y), Vector3.ZERO, 0.16, 0.05, 0.35, GOLD, 0.0, 0.0, f * 0.15, _rng)
		&"auto_chain":   # 번개 사슬 룬: 치명타가 튀는 길에 하얀 번개
			var pts: Array = e["pts"]
			for j in pts.size() - 1:
				var a: Vector2 = pts[j]
				var b: Vector2 = pts[j + 1]
				var n := int(a.distance_to(b) / 0.3)
				for i in mini(n, 30):
					var p := a.lerp(b, float(i) / float(maxi(n, 1)))
					var jit := Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.15, 0.15))
					_glow.emit(Vector3(p.x, 1.2, p.y) + jit, Vector3.ZERO, 0.14, 0.06, 0.18, FROST_W, 0.0, 0.0, 0.03 * j, _rng)
		&"auto_dash_mark":
			var p: Vector2 = e["pos"]
			_burst(Vector3(p.x, 0.3, p.y), FROST if str(e.get("glyph", "")) == "frost" else GOLD, 8, 2.0, 0.3)
		&"zone_tick":
			if str(e["kind"]) == "fire" and int(e["hits"]) > 0:
				var p: Vector2 = e["pos"]
				_burst(Vector3(p.x, 0.4, p.y), EMBER, 5, 2.0, 0.3)
		&"skill_strike":
			_on_skill_strike(e)
		&"delayed_strike":
			var c2: Vector2 = e["center"]
			var at := Vector3(c2.x, 0, c2.y)
			match str(e["sub"]):
				"spark":   # 잿불 자국 룬: 쓰러진 자리 → 가까운 적에게 불씨가 튀어 터짐
					var a: Vector2 = e["from"]
					var n := int(a.distance_to(c2) / 0.3)
					for i in mini(n, 30):
						var f := float(i) / float(maxi(n, 1))
						var p := a.lerp(c2, f)
						_glow.emit(Vector3(p.x, 0.8 + sin(f * PI) * 1.2, p.y), Vector3.ZERO, 0.18, 0.05, 0.3, EMBER, 0.0, 0.0, f * 0.1, _rng)
					_burst(at + Vector3(0, 0.6, 0), EMBER, 10, 3.0, 0.35)
					fx.shock(at + Vector3(0, 0.08, 0), float(e["radius"]) * 1.2, 0.25, EMBER)
				"dash_mark":   # 덫·서린 발자국이 닫힘
					var frost := world.player.class_id == "mage"
					var c := FROST if frost else GOLD
					fx.shock(at + Vector3(0, 0.08, 0), float(e["radius"]), 0.3, c)
					_burst(at + Vector3(0, 0.3, 0), c, 14, 3.5, 0.4)
					if not frost:   # 덫: 땅에서 빛 이빨이 솟는다
						for i in 10:
							var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 10.0) * float(e["radius"]) * 0.8
							_glow.emit(at + d, -d * 1.5 + Vector3(0, 4.0, 0), 0.2, 0.05, 0.3, PALE, -12.0, 1.0, 0.0, _rng)
					sfx.shake_req = maxf(sfx.shake_req, 0.1 if int(e["hits"]) > 0 else 0.0)


## 직업 스킬 판정 순간의 큰 연출(바닥에 남는 것·화살은 따로 그린다 — 여기는 판정 자리의 충격만).
func _on_skill_strike(e: Dictionary) -> void:
	var key: StringName = e["key"]
	var aim: Vector2 = e.get("aim", e["pos"])
	var at := Vector3(aim.x, 0, aim.y)
	var cid := world.player.class_id
	var sk: Dictionary = world.player.skills.get(key, {})
	var strikes: Array = sk.get("strikes", [{}])
	var p: Dictionary = strikes[clampi(int(e["i"]), 0, strikes.size() - 1)]
	var shape := str(p.get("shape", ""))
	if shape == "circle":
		var r := float(p.get("radius", 3.0))
		var c := FROST if cid == "mage" and key in [&"skill_q", &"skill_r"] else (EMBER if key == &"ult" and cid == "mage" else GOLD)
		fx.shock(at + Vector3(0, 0.1, 0), r, 0.4, c)
		_burst(at + Vector3(0, 0.5, 0), c, 18 if r > 4.0 else 10, r * 1.4, 0.45)
		sfx._impact.dust(at, 5, r * 0.5, 2.8, 1.1, 0.4, Vector3.ZERO, 0.3)
		if vfx != null:
			vfx.star(at + Vector3(0, 0.8, 0), c, r * (0.55 if key == &"ult" else 0.6), 0.16, 3.5 if key == &"ult" else 4.5)
			vfx.ring_burst(at, c, 40 if key == &"ult" else 18, r * 3.0)
		if key == &"ult":   # 대일몰: 하늘에서 해가 떨어지듯 — 내리꽂는 빛 줄기 + 큰 빛 + 땅 충격
			if vfx != null:
				var sky := at + Vector3(-3.0, 16.0, -2.5)   # 화면 왼쪽 위 하늘에서 비스듬히(+z는 카메라 쪽 = 화면 아래라 땅을 가르는 막대처럼 보였다)
				vfx.beam(sky, at, Color(GOLD, 2.2), r * 0.12, 0.3)
				vfx.beam(sky, at, Color(EMBER, 1.0), r * 0.3, 0.4)
				vfx.light(at + Vector3(0, 2.5, 0), GOLD, 7.0, r * 3.0 + 6.0, 0.6)
			sfx._impact.slam(at, e["dir"], r * 0.7)
			for i in (40 if quality > 0 else 18):
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(0.0, r * 0.7)
				_glow.emit(at + d + Vector3(0, 0.3, 0), Vector3(d.x * 0.5, _rng.randf_range(5.0, 11.0), d.z * 0.5), 0.3, 0.08,
					_rng.randf_range(0.5, 0.9), GOLD if _rng.randf() < 0.5 else EMBER, -5.0, 0.8, 0.0, _rng)
			_flash(at + Vector3(0, 3.0, 0), GOLD, 6.0, 16.0, 0.7, 0.05)
			sfx.shake_req = maxf(sfx.shake_req, 0.5)
		else:
			_flash(at + Vector3(0, 1.2, 0), c, 2.2, r * 2.5 + 2.0, 0.3, 0.08)
			sfx.shake_req = maxf(sfx.shake_req, 0.16 if int(e["hits"]) > 0 else 0.08)


# ------------------------------------------------------------------ 표식·등불막·등불 궤도·점멸

func _build_mark() -> void:
	_mark = Node3D.new()
	_mark.visible = false
	add_child(_mark)
	var m := _emit_mat(GOLD, 1.3)
	var gem := PrismMesh.new()   # 거꾸로 선 금빛 마름모(머리 위)
	gem.size = Vector3(0.16, 0.24, 0.16)
	var a := MeshInstance3D.new()
	a.mesh = gem
	a.material_override = m
	a.rotation.x = PI
	a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.add_child(a)
	var b := MeshInstance3D.new()
	b.mesh = gem
	b.material_override = m
	b.position.y = 0.3
	b.scale = Vector3(1, 0.6, 1)
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.add_child(b)
	_mark_ring = MeshInstance3D.new()   # 발밑 사냥감 고리
	var tor := TorusMesh.new()
	tor.inner_radius = 0.9
	tor.outer_radius = 1.0
	tor.rings = 32
	tor.ring_segments = 3
	_mark_ring.mesh = tor
	_mark_ring.material_override = _emit_mat(GOLD, 1.6, 0.55)
	_mark_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark_ring.visible = false
	add_child(_mark_ring)


func _tick_mark(dt: float) -> void:
	var id := world.combat.mark_id
	var e: Enemy = world.enemy_by_id(id) if id >= 0 else null
	var on := active() and e != null
	if on and id != _mark_was:   # 다른 사냥감으로 옮기면 그 자리에서 새로 돋는다
		_mark_was = id
		_mark_k = 0.0
	_mark_k = move_toward(_mark_k, 1.0 if on else 0.0, dt / 0.15)
	_mark.visible = _mark_k > 0.01
	_mark_ring.visible = _mark.visible
	if not _mark.visible:
		_mark_was = -1
		return
	var g := smoothstep(0.0, 1.0, _mark_k)
	_mark.scale = Vector3.ONE * g
	if not on:   # 놓친 자리에서 줄어들며 사라진다
		_mark_ring.scale *= Vector3(0.9, 1.0, 0.9)
		return
	var ep := Vector3(e.pos.x, 0.0, e.pos.y)
	if enemy_at.is_valid():
		var seen: Vector3 = enemy_at.call(id)
		if seen != Vector3.INF:
			ep = seen
	var h := float(e.get("height")) if e.get("height") != null else 1.8
	_mark.position = ep + Vector3(0.0, h + 0.55 + 0.08 * sin(_clock * 4.0), 0.0)
	_mark.rotation.y = _clock * 2.5
	_mark_ring.position = Vector3(ep.x, 0.06, ep.z)
	var s := (e.radius * 1.5 + 0.2) * (1.6 - 0.6 * g)   # 넓은 고리가 조여 들며 잡는다
	_mark_ring.scale = Vector3(s, 0.2, s)
	_mark_ring.rotation.y = -_clock


func _build_ward() -> void:
	_ward = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.95
	sp.height = 2.1
	sp.radial_segments = 24
	sp.rings = 12
	_ward.mesh = sp
	_ward_mat = StandardMaterial3D.new()
	_ward_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ward_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ward_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ward_mat.cull_mode = BaseMaterial3D.CULL_BACK
	_ward_mat.rim_enabled = false
	_ward_mat.albedo_color = Color(1.0, 0.7, 0.35, 0.0)
	_ward_mat.disable_receive_shadows = true
	_ward.material_override = _ward_mat
	_ward.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ward.visible = false
	add_child(_ward)


## 등불막(점등사): 막이 남은 만큼 옅은 호박빛 껍질 — 맞으면 번쩍, 깨지면 조각.
func _tick_ward(dt: float) -> void:
	var pl := world.player
	var on := active() and pl.ward_max > 0.0 and pl.ward > 0.5 and pl.alive
	_ward_k = move_toward(_ward_k, 1.0 if on else 0.0, dt / (0.18 if on else 0.12))
	_ward.visible = _ward_k > 0.01
	if pl.ward_broke_n != _ward_broke:
		_ward_broke = pl.ward_broke_n
		var at := player_view.position + Vector3(0, 1.0, 0)
		_burst(at, AMBER, 18, 4.0, 0.4)
		fx.shock(player_view.position + Vector3(0, 0.1, 0), 2.2, 0.3, AMBER)
	if not _ward.visible:
		return
	var f := pl.ward / maxf(pl.ward_max, 1.0)
	_ward.position = player_view.position + Vector3(0, 1.0, 0)
	_ward.scale = Vector3.ONE * lerpf(0.8, 1.0, smoothstep(0.0, 1.0, _ward_k))
	_ward_mat.albedo_color = Color(1.0, 0.68, 0.32, (0.05 + 0.09 * f) * (0.85 + 0.15 * sin(_clock * 3.0)) * _ward_k)


## 등불 궤도 룬(점등사 자동): SkillFx 칼날 궤도와 같은 자리 공식(World 판정과 같게) — 칼 대신 작은 등불.
func _tick_lanterns(alpha: float, dt: float) -> void:
	var auto: Dictionary = world.data.section("auto")
	var bl: Dictionary = auto.get("blades", {})
	var want := active() and str(bl.get("style", "")) == "lantern"
	if not want:
		for n in _lanterns:
			n.visible = false
		return
	var st := world.blades_state()
	var on := world.auto_on and bool(st["active"]) and world.player.alive
	_lant_k = move_toward(_lant_k, 1.0 if on else 0.0, dt / 0.25)
	var n := int(bl.get("count", 2))
	while _lanterns.size() < n:
		var ln := _lantern_node(0.55)
		add_child(ln)
		_lanterns.append(ln)
	var R := float(bl["radius"])
	var spin := float(bl["spin"])
	var tt := world.time - (1.0 - alpha) * world.dt
	var c := player_view.position
	for k in _lanterns.size():
		var ln := _lanterns[k]
		ln.visible = _lant_k > 0.01 and k < n
		if not ln.visible:
			continue
		var a := tt * spin + TAU * float(k) / float(n)
		ln.position = c + Vector3(cos(a), 0, sin(a)) * R + Vector3(0, 1.3 + 0.1 * sin(tt * 3.0 + float(k)), 0)
		ln.scale = Vector3.ONE * smoothstep(0.0, 1.0, _lant_k)
		if on and _rng.randf() < 30.0 * dt:
			_glow.emit(ln.position, Vector3(0, 0.3, 0), 0.1, 0.03, 0.4, AMBER, 0.0, 1.0, 0.0, _rng)


## 점멸(점등사 대시): 떠난 자리와 나타난 자리에 빛 알갱이가 터진다.
func _tick_blink() -> void:
	var pl := world.player
	if not active() or not pl.dash_blink:
		_last_dash_n = pl.dash_n
		return
	if pl.dash_n != _last_dash_n:
		_last_dash_n = pl.dash_n
		var a: Vector2 = pl.dash_from
		var b := pl.pos
		_burst(Vector3(a.x, 1.0, a.y), AMBER, 16, 3.0, 0.4)
		_burst(Vector3(b.x, 1.0, b.y), GOLD, 12, 2.0, 0.35)
		var n := int(a.distance_to(b) / 0.4)
		for i in mini(n, 24):
			var p := a.lerp(b, float(i) / float(maxi(n, 1)))
			_glow.emit(Vector3(p.x, 1.0, p.y), Vector3(0, 0.4, 0), 0.12, 0.03, 0.3, AMBER, 0.0, 0.0, 0.0, _rng)
		_flash(Vector3(b.x, 1.3, b.y), GOLD, 1.4, 5.0, 0.2, 0.1)


# ------------------------------------------------------------------ 조각

func _emit_mat(c: Color, energy: float, alpha := 1.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [c.to_html(), energy, alpha]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * energy, c.g * energy, c.b * energy, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_receive_shadows = true
	_mats[key] = m
	return m


func _solid_mat(c: Color, rough := 0.8) -> StandardMaterial3D:
	var key := "s|%s" % c.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	_mats[key] = m
	return m


func _part(mesh: Mesh, mat: Material, xf: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 날아가는 것 하나(앞 = +X).
func _make_proj(style: String) -> Node3D:
	var n := Node3D.new()
	var shadow := style.begins_with("shadow_")
	var s := style.trim_prefix("shadow_")
	var glow_c := SHADOW if shadow else (AMBER if s.begins_with("bolt") or s == "book" else PALE)
	match s:
		"bolt", "bolt_big":   # 룬 탄: 흰 핵 + 호박빛 겉불 + 도는 문자 고리
			var big := s == "bolt_big"
			var core := SphereMesh.new()
			core.radius = 0.09 if not big else 0.15
			core.height = core.radius * 2.0
			n.add_child(_part(core, _emit_mat(PALE, 3.0), Transform3D.IDENTITY))
			var shell := SphereMesh.new()
			shell.radius = 0.2 if not big else 0.34
			shell.height = shell.radius * 2.0
			n.add_child(_part(shell, _emit_mat(glow_c, 1.2, 0.4), Transform3D.IDENTITY))
			var ring := TorusMesh.new()
			ring.inner_radius = 0.24 if not big else 0.4
			ring.outer_radius = 0.27 if not big else 0.45
			ring.rings = 16
			ring.ring_segments = 3
			n.add_child(_part(ring, _emit_mat(glow_c, 2.0), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO)))
			if big:
				var r2 := _part(ring, _emit_mat(glow_c, 2.0), Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO))
				n.add_child(r2)
		"book":   # 떠도는 책: 펼친 작은 책 + 빛나는 쪽
			var cover := BoxMesh.new()
			cover.size = Vector3(0.24, 0.03, 0.3)
			n.add_child(_part(cover, _solid_mat(Color(0.22, 0.12, 0.07)), Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0, -0.07))))
			n.add_child(_part(cover, _solid_mat(Color(0.22, 0.12, 0.07)), Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, 0, 0.07))))
			var page := BoxMesh.new()
			page.size = Vector3(0.2, 0.01, 0.26)
			n.add_child(_part(page, _emit_mat(GOLD, 1.6), Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(0, 0.02, -0.06))))
			n.add_child(_part(page, _emit_mat(GOLD, 1.6), Transform3D(Basis(Vector3.RIGHT, -0.45), Vector3(0, 0.02, 0.06))))
		"feather":   # 추적 깃: 빛 깃털(납작한 마름모 둘)
			var f := PrismMesh.new()
			f.size = Vector3(0.12, 0.5, 0.02)
			n.add_child(_part(f, _emit_mat(GOLD, 2.2), Transform3D(Basis(Vector3.FORWARD, -PI * 0.5), Vector3(0.1, 0, 0))))
			n.add_child(_part(f, _emit_mat(PALE, 1.4, 0.6), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.15, 0, 0))))
		_:   # 화살(arrow · arrow_heavy · arrow_pierce): 검은 자루 + 쇠 촉(빛남) + 흰 깃 + 겉빛
			var k := 1.0
			if s == "arrow_heavy":
				k = 1.25
			elif s == "arrow_pierce":
				k = 1.6
			var shaft := CylinderMesh.new()
			shaft.top_radius = 0.012 * k
			shaft.bottom_radius = 0.012 * k
			shaft.height = 0.8 * k
			shaft.radial_segments = 5
			shaft.rings = 1
			var wood := _emit_mat(SHADOW, 1.0, 0.5) if shadow else _solid_mat(Color(0.16, 0.11, 0.07))
			n.add_child(_part(shaft, wood, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.2 * k, 0, 0))))
			var head := PrismMesh.new()
			head.size = Vector3(0.07 * k, 0.16 * k, 0.025 * k)
			n.add_child(_part(head, _emit_mat(glow_c if shadow else GOLD, 2.6), Transform3D(Basis(Vector3.FORWARD, -PI * 0.5), Vector3(0.28 * k, 0, 0))))
			var fl := PrismMesh.new()
			fl.size = Vector3(0.06 * k, 0.14 * k, 0.01)
			for sgn: float in [1.0, -1.0]:
				n.add_child(_part(fl, _emit_mat(PALE, 0.9, 0.8), Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * sgn) * Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.55 * k, 0, 0))))
			var halo := SphereMesh.new()   # 겉빛: 쿼터뷰 거리에서 화살이 점이 아니라 빛줄로 읽히게 길게 늘인 빛
			halo.radius = 0.1 * k
			halo.height = 0.2 * k
			n.add_child(_part(halo, _emit_mat(glow_c, 1.0, 0.35), Transform3D(Basis().scaled(Vector3(4.5, 1.0, 1.0)), Vector3(-0.05, 0, 0))))
	return n


func _beam(radius: float, height: float, c: Color) -> Node3D:
	var n := Node3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius * 0.6
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 16
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	# g1.3.114 촬영: 0.22 불투명·흰 핵 0.5는 더해 그리기에서 하얀 기둥 덩어리가 되어 둘레를 가렸다 → 아주 옅게
	var m := _emit_mat(c, 0.45, 0.07)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	n.add_child(_part(cyl, m, Transform3D(Basis(), Vector3(0, height * 0.5, 0))))
	var core := CylinderMesh.new()
	core.top_radius = radius * 0.12
	core.bottom_radius = radius * 0.2
	core.height = height
	core.radial_segments = 8
	core.rings = 1
	n.add_child(_part(core, _emit_mat(PALE, 0.8, 0.16), Transform3D(Basis(), Vector3(0, height * 0.5, 0))))
	return n


func _lantern_node(size: float) -> Node3D:
	var n := Node3D.new()
	var iron := _solid_mat(Color(0.1, 0.09, 0.085), 0.5)
	var cage := CylinderMesh.new()
	cage.top_radius = 0.16 * size
	cage.bottom_radius = 0.2 * size
	cage.height = 0.5 * size
	cage.radial_segments = 6
	cage.rings = 1
	var core := _part(cage, _emit_mat(AMBER, 2.4), Transform3D(Basis().scaled(Vector3(0.75, 0.85, 0.75)), Vector3.ZERO))
	n.add_child(core)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var bar := BoxMesh.new()
		bar.size = Vector3(0.025 * size, 0.52 * size, 0.025 * size)
		n.add_child(_part(bar, iron, Transform3D(Basis(), Vector3(cos(a), 0, sin(a)) * 0.19 * size)))
	var cap := CylinderMesh.new()
	cap.top_radius = 0.02 * size
	cap.bottom_radius = 0.22 * size
	cap.height = 0.14 * size
	cap.radial_segments = 6
	cap.rings = 1
	n.add_child(_part(cap, iron, Transform3D(Basis(), Vector3(0, 0.32 * size, 0))))
	var halo := SphereMesh.new()
	halo.radius = 0.4 * size
	halo.height = 0.8 * size
	n.add_child(_part(halo, _emit_mat(AMBER, 0.6, 0.25), Transform3D.IDENTITY))
	return n


func _burst(at: Vector3, c: Color, n: int, speed: float, life: float) -> void:
	for i in (n if quality > 0 else maxi(n / 2, 1)):
		var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 1.0), _rng.randf_range(-1, 1)).normalized()
		_glow.emit(at, d * speed * _rng.randf_range(0.4, 1.0), 0.16, 0.04, life * _rng.randf_range(0.7, 1.2), c, -2.0, 2.5, 0.0, _rng)


func _flash(at: Vector3, color: Color, energy: float, rng: float, life: float, rise: float) -> void:
	if quality <= 0:
		return
	var i := _light_next
	_light_next = (_light_next + 1) % N_LIGHT
	var l := _lights[i]
	l.position = at
	l.light_color = color
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.light_energy = 0.0
	l.visible = true
	_light_t[i] = 0.0
	_light_life[i] = life
	_light_e[i] = energy
	l.set_meta(&"rise", rise)


func _tick_lights(dt: float) -> void:
	for i in N_LIGHT:
		if _light_t[i] < 0.0:
			continue
		_light_t[i] += dt
		var f := _light_t[i] / _light_life[i]
		if f >= 1.0:
			_light_t[i] = -1.0
			_lights[i].visible = false
			continue
		var r := float(_lights[i].get_meta(&"rise", 0.1))
		var e := f / r if f < r and r > 0.0 else pow(1.0 - (f - r) / (1.0 - r), 2.0)
		_lights[i].light_energy = _light_e[i] * e
