class_name BodyFx
extends Node3D
## 보스 공격이 그 몸에서 나오는 모습(g1.3.373, 성훈 님 12-23 「보스 몸에서 레이저 형태의 공격이 나간다던지
## 보스가 공격하는 모션이나 보스의 공격에 이펙트가 없어」). 바닥 표시(TelegraphFx)와 땅에 돋는 것(BossFx) 사이의 빠진 층 넷:
##   ① 모으기   힘을 쓰는 기술은 예고 동안 몸의 한곳(핵·등불·입·주먹)에 빛이 모여 든다
##   ② 지나간 자국   팔·무기·앞발이 빠르게 지나간 자리에 띠가 남는다(뼈 자리를 그대로 따라감)
##   ③ 줄기   rune_beam은 핵에서 뿜어 나와 줄을 훑고, 바닥에 녹은 자국을 남긴다
##   ④ 닿는 순간   그 보스의 색으로 번쩍 + 불티 + 땅과 몸을 비추는 빛
## 판정은 하나도 정하지 않는다. 색은 보스마다 하나(LOOK) — 붉은색은 바닥 예고의 것이라 쓰지 않는다.

const RAY: Shader = preload("res://src/view/shaders/body_ray.gdshader")
const TRAIL: Shader = preload("res://src/view/shaders/body_trail.gdshader")
const STAR: Shader = preload("res://src/view/shaders/fx_star.gdshader")
const NOISE: Texture2D = preload("res://assets/fx/trail_noise.png")

const ARMS := [["lowerarm_l", "hand_l", 0.3], ["lowerarm_r", "hand_r", 0.3]]
const PAWS := [["front_leg_lower_l", "front_leg_tip_l", 0.05], ["front_leg_lower_r", "front_leg_tip_r", 0.05], ["tail_3", "tail_tip", 0.0]]
## 보스마다: col 색 · core [뼈, 앞으로 m, 위로 m](몸 배율 1) · limbs [안쪽 뼈, 끝 뼈, 끝에서 더 나간 m, (몸에 붙은 연장이면) 쉬는 자세에서 끝 뼈부터 연장 끝까지]
const LOOK := {
	"gatekeeper": {"col": Color(0.62, 0.95, 0.78), "core": ["spine_03", 0.3, 0.1], "limbs": ARMS},
	"morc": {"col": Color(1.0, 0.56, 0.2), "core": ["hand_r", 0.0, 0.0], "limbs": ARMS},
	"colossus": {"col": Color(1.0, 0.68, 0.26), "core": ["spine_03", 0.34, 0.02], "limbs": ARMS},
	"cathedral_guardian": {"col": Color(0.74, 0.70, 0.62), "core": ["head", 0.0, 0.1], "limbs": ARMS},
	"fort_lord": {"col": Color(0.62, 1.0, 0.80), "core": ["Head", 0.16, 0.05], "limbs": [["lowerarm_r", "hand_r", 0.3, Vector3(0.0, 0.0, 1.5)]]},
	"aque_eater": {"col": CharacterModel.GULP, "core": ["jaw", 0.35, 0.05], "limbs": [["fore_l", "hand_l", 0.3], ["fore_r", "hand_r", 0.3], ["tail_6", "tail_7", 0.4]]},
	"shrine_priest": {"col": Color(0.33, 0.30, 0.38), "core": ["spine_03", 0.3, 0.05], "limbs": [["lowerarm_r", "hand_r", 0.3, Vector3(0.0, 0.0, 1.5)]]},
	"bargon": {"col": Color(0.72, 1.0, 0.74), "core": ["Head", 0.15, -0.04], "limbs": [["lowerarm_r", "hand_r", 0.24], ["lowerarm_l", "hand_l", 0.24]]},
	"ice_lord": {"col": Color(0.62, 0.86, 1.0), "core": ["Head", 0.16, -0.06], "limbs": [["lowerarm_l", "hand_l", 0.28], ["lowerarm_r", "hand_r", 0.28]]},
	"colossus_41": {"col": CharacterModel.CORE, "core": ["chest", 0.7, 0.5], "limbs": [["fore_l", "hand_l", 0.9], ["fore_r", "hand_r", 0.9]]},
	"kinan_rope": {"col": Color(1.0, 0.80, 0.46), "core": ["spine_03", 0.20, 0.0], "limbs": [["lowerarm_l", "hand_l", 0.16], ["lowerarm_r", "hand_r", 0.16]]},
	"gate_warden": {"col": Color(1.0, 0.84, 0.52), "core": ["names", 0.35, 0.0], "limbs": [["fore_l", "hand_l", 0.28], ["fore_r", "hand_r", 0.28]]},
	"swarm_mother": {"col": Color(0.86, 0.80, 0.52), "core": ["abd_2", 0.5, 0.0], "limbs": [["ub_l", "uc_l", 0.6], ["ub_r", "uc_r", 0.6], ["abd_3", "abd_4", 0.6]]},
	"ember_eater": {"col": Color(1.0, 0.52, 0.18), "core": ["hearth", 0.4, 0.0], "limbs": [["fb_l", "fc_l", 0.4], ["fb_r", "fc_r", 0.4], ["tail_1", "tail_2", 0.6]]},
	"lamp_eater": {"col": CharacterModel.WICK, "core": ["jaw", 0.35, 0.0], "limbs": [["fore_l", "hand_l", 0.4], ["fore_r", "hand_r", 0.4], ["neck_4", "jaw", 0.8]]},
	"rift_mother": {"col": Color(0.66, 0.36, 1.0), "core": ["head", 0.35, 0.05], "limbs": [["arm_l", "claw_l", 0.35], ["arm_r", "claw_r", 0.35]]},
	"crystal_predator": {"col": Color(0.45, 0.82, 1.0), "core": ["mouth", 0.1, 0.0], "limbs": PAWS},
	"root_mother": {"col": Color(0.62, 0.78, 0.34), "core": ["spine_3", 0.1, 0.2], "limbs": PAWS},
	"lampkeeper": {"col": Color(0.52, 0.76, 1.0), "core": ["lantern", 0.0, 0.0], "limbs": ARMS},
	"gatebearer": {"col": Color(1.0, 0.56, 0.22), "core": ["spine_03", 0.3, 0.05],
		"limbs": [["lowerarm_l", "hand_l", 0.3, Vector3(-0.27, 0.5, 0.36)], ["lowerarm_r", "hand_r", 0.3, Vector3(0.0, 0.0, 1.05)]]},
}
const PLAIN := {"col": Color(0.86, 0.84, 0.78), "core": ["", 0.0, 1.2], "limbs": ARMS}
## 힘을 모아 쏟는 연출 이름(나머지는 몸으로 치는 것 → 모으기 없이 자국만)
const FIERY := ["morc", "ember_eater", "gatebearer"]
const LAMP := Color(1.0, 0.72, 0.40)   ## 등불이 비추는 빛(lamp_beam: 난간의 파수 이레)
const COLD := Color(0.62, 0.82, 1.0)   ## 언 등이 비추는 빛(cold_beam: 서리 등)
const LIGHT := ["lamp_beam", "cold_beam", "flash"]   ## 비추기만 하는 것: 땅의 것이 튀지 않는다
const POWER := ["rune_beam", "lamp_beam", "cold_beam", "flash", "rune_burst", "rune_ring", "rune_cross", "crystal", "shard", "prison", "shatter", "void", "void_burst",
	"tendril", "gaze", "brood", "soul", "bell", "grave", "roar", "dusk", "blast"]
const BLOW := ["slam", "crack", "ring", "erupt", "burrow", "chainlash", "cart", "ice"]
const METAL := ["iron", "spring", "nm_t_wheel", "nm_t_chainfence", "mine_cart"]   ## 땅을 긁으면 불꽃이 튀는 쇠
const GROW := ["crystal", "shard", "burrow", "tendril", "void", "maw"]   ## 땅에서 돋는 것
const TRAIL_CUTS := 5
const TRAIL_LIFE := 0.28                ## 자국이 남는 초
const TRAIL_FAST := Vector2(5.0, 13.0)  ## 끝이 이 빠르기(m/s)부터 보이고 이 빠르기에 가장 짙다
const TRAIL_MAX := 60.0                 ## 이보다 빠른 것은 뛰어내리거나 자리를 옮긴 것이라 자국이 아니다
const NEAR_HIT := Vector2(-0.24, 0.16)   ## 닿는 때 앞뒤 이만큼만 자국을 남긴다(준비 동작에는 안 보이게)
const SCRAPE_UP := 0.24                 ## 연장 끝이 이보다 낮으면 바닥을 긁는다(m, 몸 배율 1)
const DWELL := 0.12                     ## 줄기가 한 줄에 머무는 앞뒤 초
const FIRE := Color(1.0, 0.52, 0.16)
const MAX_RAYS := 4

var vfx: VfxKit
var fx: CombatFx
var boss: BossFx
var splat: SplatFx                      ## 그 적이 지닌 것이 튄다(g1.3.786)
var blow: BlowFx                        ## 몸으로 치는 힘: 궤적·파편·무게(g1.3.473)

var _now := 0.0
var _charge := {}                       ## 적 id → {node, star, mote, beats: [초], from}
var _rays: Array[Dictionary] = []       ## {mi, mat, keys: [{t, at, dir, len, arc}], owner, view, spark}
var _later: Array[Array] = []           ## 조금 뒤 할 것 [때, 적 id(0 = 취소 안 함), 할 일]
var _limbs := {}                        ## 적 id → 팔·무기마다 {pts, mi, a, b, off}
var _views: Dictionary = {}             ## WorldView._enemy_views
var _quad: ArrayMesh
var _star_quad: QuadMesh


func setup(views: Dictionary) -> void:
	_views = views
	blow = BlowFx.new()
	blow.fx = fx
	blow.stone = boss._mats["rock"]
	add_child(blow)
	splat = SplatFx.new()
	add_child(splat)
	var st := SurfaceTool.new()   # x 0~1, y -0.5~0.5
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_uv(q)
		st.add_vertex(Vector3(q.x, q.y - 0.5, 0.0))
	_quad = st.commit()
	_star_quad = QuadMesh.new()
	_star_quad.size = Vector2.ONE


## 룬 줄기가 땅에 남기는 빛깔. 제 빛깔이 정해지지 않은 몸은 룬의 호박빛.
static func tone_of(v: EnemyView) -> Color:
	if v == null or v.enemy == null or not LOOK.has(v.enemy.kind):
		return BossFx.COL_RUNE
	return look(v.enemy)["col"]


static func look(e: Enemy) -> Dictionary:
	return LOOK.get(e.kind, PLAIN) if e.rank == "boss" or e.tier == "mid" else PLAIN


## 몸에 불을 품은 보스인가(내려찍은 틈이 달아오른다).
static func burns(v: EnemyView) -> bool:
	return v != null and v.enemy != null and v.enemy.kind in FIERY and (v.enemy.rank == "boss" or v.enemy.tier == "mid")


## 몸의 힘이 나오는 자리(세계).
func core_at(v: EnemyView) -> Vector3:
	var c: Array = look(v.enemy)["core"]
	var f := Vector3.RIGHT.rotated(Vector3.UP, v.rotation.y) * float(c[1]) * v.scale_k + Vector3.UP * float(c[2]) * v.scale_k
	if str(c[0]) == "lantern" and v.model.lantern != null and v.model.lantern.is_visible_in_tree():
		return v.model.lantern.global_position + Vector3.DOWN * 0.25 * v.scale_k
	var sk := v.model.skeleton
	var b := sk.find_bone(str(c[0])) if sk != null else -1
	if b < 0:
		return v.global_position + Vector3.UP * v.scale_k * 1.2 + f
	return sk.global_transform * sk.get_bone_global_pose(b).origin + f


# ───────────────────────────── 예고 ─────────────────────────────

func pre(v: EnemyView, o: Dictionary, delay: float) -> void:
	if bool(o.get("lingering", false)) or v == null or v.enemy == null:
		return
	var what := str(o.get("fx", ""))
	if not what in POWER or o.has("shade"):
		return
	if not o.has("toss"):
		_gather(v, delay)
	if what in ["rune_beam", "lamp_beam", "cold_beam"]:
		_aim(v, o, delay)
	elif what == "blast" and str(o["shape"]) == "line":
		_fuse_line(v.enemy.id, o, delay)


func _gather(v: EnemyView, delay: float) -> void:
	var id := v.enemy.id
	if _charge.has(id):
		(_charge[id]["beats"] as Array).append(_now + delay)
		return
	var col: Color = look(v.enemy)["col"]
	var root := Node3D.new()
	add_child(root)
	var star := MeshInstance3D.new()
	star.mesh = _star_quad
	var m := ShaderMaterial.new()
	m.shader = STAR
	m.set_shader_parameter(&"tint", col)
	m.set_shader_parameter(&"t", 1.0)
	star.material_override = m
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(star)
	root.add_child(_motes(col, v.scale_k))
	var l: OmniLight3D = null
	if vfx.quality > 0:
		l = OmniLight3D.new()
		l.light_color = col
		l.light_energy = 0.0
		l.omni_range = 3.4 * v.scale_k
		l.shadow_enabled = false
		root.add_child(l)
	_charge[id] = {"node": root, "star": star, "mat": m, "light": l, "beats": [_now + delay], "from": _now, "view": v, "size": v.scale_k, "end": -1.0}


## 바깥에서 한 점으로 빨려 드는 알갱이.
func _motes(col: Color, k: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 26 if vfx.quality > 0 else 12
	p.lifetime = 0.55
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	p.emission_sphere_radius = 0.95 * k
	p.spread = 180.0
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.2
	p.gravity = Vector3.ZERO
	p.radial_accel_min = -6.4 * k
	p.radial_accel_max = -5.0 * k
	p.scale_amount_min = 0.025 * k   # 큰 몸에서는 두 배 크기가 노란 공처럼 떠 보였다(g1.3.639)
	p.scale_amount_max = 0.05 * k
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = boss._glow_mat(boss._disc_tex, Color(col.r * 1.5, col.g * 1.5, col.b * 1.5))
	(q.material as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	(q.material as StandardMaterial3D).billboard_keep_scale = true
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## 줄을 따라 불씨가 타들어 간다(선로 발파): 예고가 끝나는 때에 끝까지 닿는다.
func _fuse_line(owner: int, o: Dictionary, delay: float) -> void:
	var c: Vector2 = o["center"]
	var way := (o["dir"] as Vector2) * float(o["length"])
	var n := maxi(int(delay / 0.09), 4)
	for i in n:
		var p := c + way * float(i) / float(n - 1)
		_later.append([_now + delay * float(i) / float(n), owner, func() -> void:
			vfx.sparks(Vector3(p.x, 0.12, p.y), Vector3.UP, FIRE, 5, 4.0, 55.0, 0.32, 0.3, 9.0)])


## 줄지어 터진다: 앞에서 뒤로 0.2초.
func _blast_line(at: Vector3, fwd: Vector3, length: float) -> void:
	var n := maxi(int(length / 2.6), 3)
	for i in n:
		var p := at + fwd * length * (float(i) + 0.5) / float(n)
		var big := i % 2 == 0
		_later.append([_now + 0.2 * float(i) / float(n), 0, func() -> void:
			boss._pillar(p, 1.1, 4.6, FIRE, 0.4)
			vfx.star(p + Vector3(0, 0.6, 0), FIRE, 5.0, 0.18, 5.0)
			vfx.sparks(p + Vector3(0, 0.3, 0), Vector3.UP, FIRE, 12, 11.0, 55.0, 0.6, 0.45, 13.0)
			if fx.impact != null:
				fx.impact.dust(p, 4, 0.9, 3.4, 1.7, 0.6, Vector3.UP, 0.6)
			if big:
				vfx.light(p + Vector3(0, 1.2, 0), FIRE, 5.0, 7.0, 0.3)])


## 줄기의 차례표에 한 줄을 얹는다. 같은 때 여러 줄이면 줄기를 여럿 세운다.
func _aim(v: EnemyView, o: Dictionary, delay: float) -> void:
	var key := {"t": _now + delay, "at": o["center"], "dir": o["dir"], "len": float(o.get("length", 8.0)), "arc": 0.0}
	if str(o["shape"]) == "cone":
		key["arc"] = float(o.get("angle", 60.0))
	for r in _rays:
		if int(r["owner"]) == v.enemy.id:
			var last: Dictionary = (r["keys"] as Array)[-1]
			if float(key["t"]) > float(last["t"]) + 0.05:
				(r["keys"] as Array).append(key)
				return
	if _rays.size() >= MAX_RAYS:
		return
	var what := str(o.get("fx", ""))
	var lamp := what != "rune_beam"
	var col: Color = (look(v.enemy)["col"] if LOOK.has(v.enemy.kind) else LAMP) if what == "lamp_beam" else (COLD if lamp else look(v.enemy)["col"])
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	var m := ShaderMaterial.new()
	m.shader = RAY
	m.set_shader_parameter(&"tint", col)
	m.set_shader_parameter(&"noise_tex", NOISE)
	m.set_shader_parameter(&"soft", 1.0 if lamp else 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	_rays.append({"mi": mi, "mat": m, "keys": [key], "owner": v.enemy.id, "view": v, "spark": 0.0, "col": col, "lamp": lamp})


func cancel(owner: int) -> void:
	_later = _later.filter(func(q: Array) -> bool: return int(q[1]) != owner)
	if _charge.has(owner):
		_charge[owner]["end"] = _now
	for i in range(_rays.size() - 1, -1, -1):
		if int(_rays[i]["owner"]) == owner:
			(_rays[i]["mi"] as Node).queue_free()
			_rays.remove_at(i)


func clear() -> void:
	blow.clear()
	_later.clear()
	for id: int in _charge:
		(_charge[id]["node"] as Node).queue_free()
	_charge.clear()
	for r in _rays:
		(r["mi"] as Node).queue_free()
	_rays.clear()
	for id: int in _limbs:
		_drop_limbs(id)
	_limbs.clear()


# ───────────────────────────── 판정 순간 ─────────────────────────────

## 줄 모양으로 밀고 지나간 자리(돌진·후려친 밧줄·끌린 쇠, g1.3.878): 흙이 가는 쪽으로 패고, 쇠만 불꽃이 튄다. 종이와 화살은 땅을 건드리지 않는다.
func _plough(o: Dictionary, at: Vector3, fwd: Vector3) -> void:
	var toss: Dictionary = o.get("toss", {})
	var mesh := str(toss.get("mesh", ""))
	if mesh in TelegraphFx.FLIES or str(o.get("fx", "")) in ["thrust", "splash"]:
		return
	var length := float(o.get("length", 6.0))
	var width := float(o.get("width", 1.2))
	var n := 2 if width < 1.3 else 3
	for i in n:
		var p := at + fwd * length * lerpf(0.25, 0.85, float(i) / float(n - 1))
		splat.burst("clod", p, width * 0.6, null, fwd * 1.1)
		if mesh in METAL or str(toss.get("tone", "")) in METAL:
			vfx.sparks(p + Vector3(0, 0.12, 0), fwd + Vector3(0, 0.4, 0), FIRE, 5, 7.0, 30.0, 0.45, 0.28, 12.0)


## 돌려주는 값 = 몸으로 친 무게만큼의 화면 흔들림(0 = 몸으로 친 것이 아님).
func strike(v: EnemyView, o: Dictionary) -> float:
	if bool(o.get("lingering", false)) or v == null or v.enemy == null:
		return 0.0
	var col: Color = look(v.enemy)["col"]
	var c: Vector2 = o["center"]
	var d: Vector2 = o["dir"]
	var at := Vector3(c.x, 0.0, c.y)
	var fwd := Vector3(d.x, 0.0, d.y)
	var what := str(o.get("fx", ""))
	var r := float(o.get("r", 2.0))
	var shape := str(o["shape"])
	if what in GROW and shape == "circle":
		boss._pillar(at, r * 0.5, 4.6, col, 0.42)
	if what == "flood":   # 물머리가 지나가는 차례로 튄다
		for i in 5:
			var far := float(o["length"]) * (0.10 + 0.17 * float(i))
			_later.append([_now + 0.07 * float(i), 0, splat.burst.bind("gush", at + fwd * far, float(o.get("width", 2.4)) * 0.5, fx.impact, fwd * 0.9)])
		vfx.light(at + fwd * 3.0 + Vector3(0, 1.4, 0), col, 3.4, 9.0, 0.5)
		return 0.3
	if what == "flash":   # 등불이 한 번 눈부시게 터진다(g1.3.848)
		var from := core_at(v)
		vfx.star(from, LAMP, 7.0, 0.3, 5.0)
		vfx.light(from + Vector3(0, 0.6, 0), LAMP, 9.0, r * 1.9, 0.5)
		fx.shock(at + Vector3(0, 0.12, 0), r, 0.3, LAMP * 0.6)
		return 0.2
	if TelegraphFx.matter_of(what) == "earth" and not what in LIGHT and (o.has("ground") or (what in BLOW and shape != "line")):
		# 흰 별 대신 제 것이 튄다: 여왕벌은 밀랍과 꿀, 촛농 사제는 촛농. 제 땅이 없는 적은 던진 것의 조각과 흙(g1.3.824 — 자리마다 흰 별과 빛이 터져 화면이 하얘졌다)
		var kind := str(o.get("ground", SplatFx.of_mesh(str((o.get("toss", {}) as Dictionary).get("mesh", "")))))
		if shape == "line" or shape == "cone":
			var ln := float(o.get("length", 5.0))
			for i in 3:
				splat.burst(kind, at + fwd * ln * (0.22 + 0.29 * float(i)), float(o.get("width", 1.6)) * 0.5 if shape == "line" else ln * 0.22 * float(i + 1) * 0.6, fx.impact, fwd * 0.7)
		elif shape == "ring":
			var mid := lerpf(float(o.get("r0", 0.0)), r, 0.6)
			for i in 3:
				var a := fwd.rotated(Vector3.UP, TAU * float(i) / 3.0)
				splat.burst(kind, at + a * mid, 1.2, fx.impact, a * 0.6)
		else:
			splat.burst(kind, at, r, fx.impact)
		if o.has("ground"):
			vfx.light(at + Vector3(0, 1.0, 0), Color(1.0, 0.72, 0.46), 2.2, 3.0 + r * 1.3, 0.26)
		return clampf(0.16 + 0.05 * r, 0.16, 0.4)
	if what in BLOW and shape != "line":
		var big := clampf(r / 3.0, 0.8, 1.8)
		if shape == "ring":
			r = lerpf(float(o.get("r0", 0.0)), r, 0.5)
			vfx.light(at + Vector3(0, 1.4, 0), col, 3.0, r * 1.6 + 2.0, 0.35)
			for i in 6:
				var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * (float(i) + 0.5) / 6.0)
				vfx.sparks(at + a * r + Vector3(0, 0.15, 0), a * 0.5 + Vector3.UP, col, 7, 7.0, 40.0, 0.55, 0.4, 13.0)
		else:
			vfx.star(at + Vector3(0, 0.45, 0), col, 4.6 * big, 0.2, 5.0)
			fx.shock(at + Vector3(0, 0.1, 0), r * 1.15, 0.34, col)
			vfx.ring_burst(at, col, int(18.0 * big), 10.0)
			vfx.light(at + Vector3(0, 1.1, 0), col, 4.5, 4.0 + r * 1.6, 0.3)
	elif what in ["slam", "swipe", "bite"] and shape != "line" and look(v.enemy) == PLAIN:   # 빛을 품지 않은 몸이 후려친 자리: 흰 별이 아니라 흙이 패인다(g1.3.878)
		var out: float = {"cone": float(o.get("length", 0.0)) * 0.7, "ring": r * 0.8}.get(shape, 0.0)
		splat.burst("clod", at + fwd * out, clampf(float(o.get("length", r)) * 0.3, 0.4, 1.4), null, fwd * 0.9)
	elif what in ["slam", "swipe", "bite"] and shape != "line":   # 몸으로 친 보스: 제 빛깔의 별이 톱니처럼 번쩍였다(g1.3.970) → 땅이 패이고 빛은 옅게 스친다
		var far: float = {"cone": float(o.get("length", 0.0)) * 0.7, "ring": r * 0.8}.get(shape, 0.0)
		splat.burst("clod", at + fwd * far, clampf(float(o.get("length", r)) * 0.35, 0.6, 1.8), null, fwd * 0.9)
		vfx.light(at + fwd * far + Vector3(0, 0.8, 0), col, 1.2, 5.0, 0.2)
	elif what == "void_slash" and shape != "line":
		var tip := at + fwd * float(o.get("length", r)) * 0.75 + Vector3(0, 0.6, 0)
		vfx.star(tip, col, 2.2, 0.12, 3.6)
		vfx.sparks(tip, fwd + Vector3(0, 0.5, 0), col, 16, 9.0, 65.0, 0.6, 0.32, 10.0)
		vfx.light(tip, col, 2.6, 6.0, 0.22)
	elif what == "blast" and shape == "line":
		_blast_line(at, fwd, float(o["length"]))
	elif shape == "line" and what != "void_slash" and not what in POWER and not what in GROW and not what in ["ice", "bone", "creep", "flood", "vent", "flare", "splash"]:
		_plough(o, at, fwd)
	elif shape == "line":
		if what in GROW:   # 돋아나는 줄이 어두운 바닥에 묻히지 않게 밑에서 빛이 솟는다
			boss._beam(at + fwd + Vector3(0, 0.08, 0), at + fwd * float(o["length"]) + Vector3(0, 0.08, 0), float(o.get("width", 1.2)) * 1.3, col, 0.0, 0.45, true)
			for i in 4:
				boss._pillar(at + fwd * float(o["length"]) * (0.2 + 0.24 * float(i)), 0.4, 2.8, col, 0.3 + 0.05 * float(i))
		var length := float(o.get("length", 6.0))
		for i in 3:
			var p := at + fwd * length * (0.25 + 0.3 * float(i)) + Vector3(0, 0.3, 0)
			vfx.sparks(p, fwd + Vector3(0, 0.6, 0), col, 9, 8.0, 40.0, 0.6, 0.35, 11.0)
		vfx.light(at + fwd * length * 0.5 + Vector3(0, 1.2, 0), col, 3.0, length * 0.6 + 2.0, 0.28)
	elif what in POWER and not o.has("toss") and not (what == "roar" and look(v.enemy) == PLAIN):   # 던진 것은 떨어진 자리에서 터진다. 다 던지고 난 몸에 흰 별이 번쩍였다(g1.3.935). 빛을 품지 않은 몸의 휘파람과 외침도 같다(g1.3.925)
		var from := core_at(v)
		vfx.star(from, col, 2.6 * v.scale_k * 0.6, 0.18, 5.0)
		vfx.light(from, col, 5.0, 9.0, 0.3)
	if what in ["roar", "dusk"]:   # dusk = 켜진 등 곁만 남기고 어둠이 덮는다(소리가 아니다, g1.3.846)
		if shape == "line":
			for i in 6:
				_later.append([_now + 0.05 * float(i), 0, _puff.bind(at + fwd * float(o["length"]) * (float(i) + 0.6) / 6.0, fwd)])
		elif (shape == "ring" and not o.has("safe")) or (what == "roar" and shape == "circle"):   # 외침·나팔·휘파람: 울림에 먼지가 바깥으로 밀려난다
			var mid := lerpf(float(o.get("r0", 0.0)), r, 0.55)
			fx.shock(at + Vector3(0, 0.12, 0), minf(r, 20.0), 0.5, col * 0.5)
			var n := clampi(int(mid * 2.4), 8, 22)
			for k in n:
				var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(k) / float(n))
				_later.append([_now + 0.05 * float(k % 3), 0, _puff.bind(at + out * mid, out)])
		elif shape == "ring":   # 온 자리를 훑는 빛 물결
			fx.shock(at + Vector3(0, 0.12, 0), minf(r, 20.0), 0.6, col)
			vfx.light(at + Vector3(0, 3.0, 0), col, 7.0, 20.0, 0.6)
			var safe: Array = Array(o["safe"]) if o.has("safe") else []
			for k in 27:   # 세 겹으로 번지며 솟는 찬 불. 켜진 등 곁에는 닿지 않는다
				var ring := k / 9
				var p := c + Vector2.from_angle(TAU * (float(k % 9) + 0.5 * float(ring)) / 9.0) * (float(o.get("r0", 0.0)) + 3.0 + 4.0 * float(ring))
				if safe.any(func(q: Vector2) -> bool: return q.distance_to(p) < float(o.get("safe_r", 0.0))):
					continue
				_later.append([_now + 0.09 * float(ring), 0, func() -> void:
					boss._pillar(Vector3(p.x, 0.0, p.y), 0.55, 3.0, col, 0.45)])
		else:
			fx.shock(at + Vector3(0, 0.1, 0), r * 1.4, 0.6, col * 0.8)
	if not v.enemy.grand() or o.has("shade") or o.has("toss"):
		return 0.0
	return blow.strike(v, o, col, _swing_way(v.enemy.id, d))


func _puff(at: Vector3, way: Vector3) -> void:
	if fx.impact != null:
		fx.impact.dust(at, 2, 0.4, 3.0, 1.3, 0.42, way, 0.04)


## 가장 빠른 팔·무기가 지금 지나가는 쪽: +1 = 왼쪽에서 오른쪽(위에서 볼 때 시계 방향).
func _swing_way(id: int, d: Vector2) -> float:
	var best := Vector2.ZERO
	for l: Dictionary in _limbs.get(id, []):
		var pts: Array = l["pts"]
		if pts.size() < 4:
			continue
		var m := (pts[-1][1] as Vector3) - (pts[-4][1] as Vector3)
		if m.length() > best.length():
			best = Vector2(m.x, m.z)
	return -1.0 if d.cross(best) < 0.0 else 1.0


# ───────────────────────────── 매 프레임 ─────────────────────────────

func tick(delta: float, cam: Camera3D) -> void:
	_now += delta
	if cam == null:
		return
	for i in range(_later.size() - 1, -1, -1):
		if float(_later[i][0]) <= _now:
			(_later[i][2] as Callable).call()
			_later.remove_at(i)
	blow.tick(delta)
	_tick_charge()
	_tick_rays(cam, delta)
	_tick_trails()


func _tick_charge() -> void:
	for id: int in _charge.keys():
		var c: Dictionary = _charge[id]
		var v: EnemyView = _views.get(id)
		var beats: Array = c["beats"]
		while not beats.is_empty() and float(beats[0]) <= _now:
			beats.pop_front()
			c["from"] = _now
		if float(c["end"]) < 0.0 and (beats.is_empty() or v == null):
			c["end"] = _now + 0.12
		if v == null or (float(c["end"]) >= 0.0 and _now >= float(c["end"])):
			(c["node"] as Node).queue_free()
			_charge.erase(id)
			continue
		var k: float = c["size"]
		(c["node"] as Node3D).position = core_at(v)
		(c["node"] as Node3D).visible = v.visible
		var u := 1.0 if beats.is_empty() else clampf((_now - float(c["from"])) / maxf(float(beats[0]) - float(c["from"]), 0.05), 0.0, 1.0)
		var up := u * u
		var beat := 1.0 + 0.12 * sin(_now * 38.0) * up
		(c["star"] as Node3D).scale = Vector3.ONE * k * lerpf(0.35, 1.5, up) * beat
		(c["mat"] as ShaderMaterial).set_shader_parameter(&"t", 1.0 - sqrt(lerpf(0.12, 1.0, up)))
		if c["light"] != null:
			(c["light"] as OmniLight3D).light_energy = 3.6 * up


func _tick_rays(cam: Camera3D, delta: float) -> void:
	for i in range(_rays.size() - 1, -1, -1):
		var r := _rays[i]
		var keys: Array = r["keys"]
		var mi: MeshInstance3D = r["mi"]
		var last: Dictionary = keys[-1]
		var v: EnemyView = _views.get(int(r["owner"]))
		if v == null or _now > float(last["t"]) + DWELL + 0.16:
			mi.queue_free()
			_rays.remove_at(i)
			continue
		if _now < float((keys[0] as Dictionary)["t"]) - DWELL:
			continue
		# 지금 줄과 다음 줄: 머무는 동안은 밝고, 건너가는 사이는 가늘다(그 사이에는 맞지 않으므로)
		var a: Dictionary = keys[0]
		var b: Dictionary = a
		for k: Dictionary in keys:
			b = k
			if _now < float(k["t"]) + DWELL:
				break
			a = k
		var u := 1.0
		var power := 1.0
		if a != b:
			var t0 := float(a["t"]) + DWELL
			var t1 := float(b["t"]) - DWELL
			u = smoothstep(0.0, 1.0, clampf((_now - t0) / maxf(t1 - t0, 0.02), 0.0, 1.0))
			if t1 - t0 > 0.4:   # 오래 비면 끊었다 다시 뿜는다
				power = 1.0 if _now >= t1 else 0.0
			else:
				power = lerpf(1.0, 0.3, sin(u * PI))
		if b == last and _now > float(b["t"]) + DWELL:
			power = 1.0 - (_now - float(b["t"]) - DWELL) / 0.16
		var ang := lerp_angle((a["dir"] as Vector2).angle(), (b["dir"] as Vector2).angle(), u)
		var hit := clampf((_now - float(b["t"]) + DWELL) / (DWELL * 1.4), 0.0, 1.0)
		if float(b["arc"]) > 0.0:   # 부채꼴은 한쪽 끝에서 다른 끝까지 훑는다
			ang = (b["dir"] as Vector2).angle() + deg_to_rad(float(b["arc"])) * lerpf(-0.5, 0.5, clampf((_now - float(b["t"]) + DWELL) / (DWELL * 2.0), 0.0, 1.0))
		var out := float(b["len"]) * (lerpf(0.25, 1.0, hit) if a == b or power < 0.99 else 1.0)
		var foot: Vector2 = (a["at"] as Vector2).lerp(b["at"], u) + Vector2.from_angle(ang) * out
		var from := core_at(v)
		var to := Vector3(foot.x, 0.08 if bool(r["lamp"]) else 0.45, foot.y)   # 줄기는 판이라 끝을 땅에 붙이면 아랫도리가 칼로 잘린다
		mi.visible = power > 0.01
		if not mi.visible:
			continue
		_stretch(mi, from, to, (2.6 if bool(r["lamp"]) else 2.0) * lerpf(0.5, 1.0, power), cam)
		var m: ShaderMaterial = r["mat"]
		m.set_shader_parameter(&"power", power)
		m.set_shader_parameter(&"len", from.distance_to(to))
		r["spark"] = float(r["spark"]) - delta
		if float(r["spark"]) <= 0.0:
			r["spark"] = 0.07
			var way := (to - from).normalized()
			if bool(r["lamp"]):   # 등불 빛은 땅을 비출 뿐 터지지 않는다
				vfx.light(from.lerp(to, 0.7) + Vector3(0, 0.9, 0), r["col"], 2.6 * power, 5.0, 0.14)
				continue
			vfx.star(to + Vector3(0, 0.25, 0), r["col"], 2.6 * power, 0.1, 5.0)
			vfx.sparks(to, Vector3(way.x, 1.1, way.z), r["col"], 9, 9.0, 45.0, 0.6, 0.35, 12.0)
			vfx.light(to + Vector3(0, 0.8, 0), r["col"], 3.2 * power, 6.0, 0.12)


## 두 점 사이에 카메라를 보는 판을 세운다.
static func _stretch(mi: MeshInstance3D, a: Vector3, b: Vector3, w: float, cam: Camera3D) -> void:
	var way := b - a
	var side := way.cross(cam.global_position - (a + b) * 0.5).normalized()
	mi.global_transform = Transform3D(Basis(way, side * w, way.normalized().cross(side)), a)


func _tick_trails() -> void:
	for id: int in _views:
		var v: EnemyView = _views[id]
		var e := v.enemy
		if e == null or not v.visible or not e.grand() or v.model.skeleton == null:
			if _limbs.has(id):
				_drop_limbs(id)
			continue
		var on := false
		if e.state == Enemy.State.MOVE:
			var t := e.state_t / maxf(e.tempo, 0.01)
			for st: Dictionary in e.move.get("strikes", []):
				var gap := t - float(st["t"])
				if gap > NEAR_HIT.x and gap < NEAR_HIT.y and not st.has("shade"):
					on = true
					break
		if not on and not _limbs.has(id):
			continue
		if not _limbs.has(id):
			_limbs[id] = _find_limbs(v)
		var left := false
		for l: Dictionary in _limbs[id]:
			left = _draw_limb(v, l, on) or left
		if not on and not left:
			_drop_limbs(id)
	for id: int in _limbs.keys():
		if not _views.has(id):
			_drop_limbs(id)


func _drop_limbs(id: int) -> void:
	for l: Dictionary in _limbs[id]:
		(l["mi"] as Node).queue_free()
	_limbs.erase(id)


func _find_limbs(v: EnemyView) -> Array:
	var out: Array = []
	var sk := v.model.skeleton
	var col: Color = look(v.enemy)["col"]
	var held := v.model.relic as BoneAttachment3D
	for row: Array in look(v.enemy)["limbs"]:
		var a := sk.find_bone(str(row[0]))
		var b := sk.find_bone(str(row[1]))
		if a < 0 or b < 0:
			continue
		var tool: Node3D = null
		var far := Vector3.ZERO
		if held != null and held.visible and held.bone_name == str(row[1]):   # 든 것이 있으면 그 끝까지
			for mi: MeshInstance3D in held.find_children("*", "MeshInstance3D", true, false):
				var box := mi.get_aabb()
				for i in 8:
					var p := held.global_transform.affine_inverse() * (mi.global_transform * box.get_endpoint(i))
					if p.length() > far.length():
						far = p
						tool = held
		var node := MeshInstance3D.new()
		var im := ImmediateMesh.new()
		node.mesh = im
		var m := ShaderMaterial.new()
		m.shader = TRAIL
		m.set_shader_parameter(&"noise_tex", NOISE)
		node.material_override = m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = TossFx.WORLD_BOX
		add_child(node)
		out.append({"mi": node, "im": im, "a": a, "b": b, "more": float(row[2]), "tool": tool, "far": far, "end": sk.get_bone_global_rest(b).basis.inverse() * (row[3] as Vector3) if row.size() > 3 else Vector3.ZERO, "drag_t": 0.0, "pts": [], "col": col})
	return out


## 연장 끝이 바닥을 긁으며 가면 불티가 튄다(빗장을 끌고 달려드는 드랄).
func _scrape(v: EnemyView, l: Dictionary, tip: Vector3, on: bool) -> void:
	var was: Vector3 = l.get("scrape", tip)
	l["scrape"] = tip
	if not on or vfx == null or tip.y > SCRAPE_UP * v.scale_k or _now - float(l["drag_t"]) < 0.05 or tip.distance_to(was) < 0.06:
		return
	l["drag_t"] = _now
	vfx.sparks(Vector3(tip.x, 0.08, tip.z), (was - tip).normalized() + Vector3.UP * 0.6, FIRE, 7, 5.0, 34.0)


## 한 팔의 띠를 잇고 그린다. 아직 보이는 점이 있으면 true.
func _draw_limb(v: EnemyView, l: Dictionary, on: bool) -> bool:
	var sk := v.model.skeleton
	var xf := sk.global_transform
	var a := xf * sk.get_bone_global_pose(int(l["a"])).origin
	var b := xf * sk.get_bone_global_pose(int(l["b"])).origin
	var tip := b + (b - a).normalized() * float(l["more"]) * v.scale_k
	var root := a.lerp(tip, 0.6)
	if l["tool"] != null and is_instance_valid(l["tool"]):
		tip = (l["tool"] as Node3D).global_transform * (l["far"] as Vector3)
		root = b.lerp(tip, 0.55)
	elif (l["end"] as Vector3) != Vector3.ZERO:
		tip = xf * (sk.get_bone_global_pose(int(l["b"])) * (l["end"] as Vector3))
		root = b.lerp(tip, 0.25)
		_scrape(v, l, tip, on)
	var pts: Array = l["pts"]
	var fast := 0.0
	if on and not pts.is_empty():
		var was: Array = pts[-1]
		var speed := (was[1] as Vector3).distance_to(tip) / maxf(_now - float(was[2]), 0.001)
		fast = smoothstep(TRAIL_FAST.x, TRAIL_FAST.y, speed) if speed < TRAIL_MAX else 0.0
		if speed >= TRAIL_MAX:
			pts.clear()
	pts.append([root, tip, _now, fast])
	while not pts.is_empty() and _now - float(pts[0][2]) > TRAIL_LIFE:
		pts.pop_front()
	var im: ImmediateMesh = l["im"]
	im.clear_surfaces()
	if pts.size() < 2 or not pts.any(func(p: Array) -> bool: return float(p[3]) > 0.01):
		return false
	var col: Color = l["col"]
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in pts.size():   # 점과 점 사이를 둥글게 잇는다(그냥 이으면 빠른 휘두르기가 각진 띠로 보인다)
		var p: Array = pts[i]
		var q: Array = pts[mini(i + 1, pts.size() - 1)]
		var p0: Array = pts[maxi(i - 1, 0)]
		var q1: Array = pts[mini(i + 2, pts.size() - 1)]
		for k in (TRAIL_CUTS if i < pts.size() - 1 else 1):
			var u := float(k) / TRAIL_CUTS
			var age := (_now - lerpf(p[2], q[2], u)) / TRAIL_LIFE
			for s in 2:
				im.surface_set_color(Color(col.r, col.g, col.b, lerpf(p[3], q[3], u)))
				im.surface_set_uv(Vector2(age, float(s)))
				im.surface_add_vertex((p[s] as Vector3).cubic_interpolate(q[s], p0[s], q1[s], u))
	im.surface_end()
	return true
