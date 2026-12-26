class_name TelegraphFx
extends Node3D
## 적 공격 예고와 남는 장판(g1.3.215, 성훈 님 12-22 「빨간 원형 표기 너무 짜치고 이상해」).
## 예전엔 기술 31종이 같은 붉은 도형 한 장이었고, 남는 장판은 0.5초마다 그 도형이 다시 차오르며 깜박였다.
## 이제 기술 이름(strikes[].fx)마다 재질이 정해지고, 땅이 그 재질로 변한다(telegraph.gdshader). 그 위에 진짜 조각이 돋는다:
##   땅 = 튀는 돌, 뼈 = 창끝, 결정 = 싹, 공허 = 촉수 끝, 넋·불·룬 = 떠오르는 빛 티끌.
## 판정 모양·시간은 규칙(World)이 정한 그대로 — 여기서는 보이기만 한다.
## 노드·재질·메시는 모두 처음에 만들어 돌려 쓴다(싸우는 동안 새로 만들지 않음).

const SHADER: Shader = preload("res://src/view/shaders/telegraph.gdshader")
const SHADER_FOE: Shader = preload("res://src/view/shaders/telegraph_foe.gdshader")     ## 무늬 10~23
const SHADER_BOSS: Shader = preload("res://src/view/shaders/telegraph_boss.gdshader")   ## 무늬 24~
const TEX := {
	&"ground_tex": preload("res://assets/fx/tele_ground.png"),
	&"flow_tex": preload("res://assets/fx/tele_flow.png"), &"track_tex": preload("res://assets/fx/tele_flow.png"), &"crystal_tex": preload("res://assets/fx/tele_crystal.png"),
}
const CHUNKS: PackedScene = preload("res://assets/fx/slab_chunks.glb")
const ROCK_ALB: Texture2D = preload("res://assets/textures/ground_trail_diff.jpg")

const POOL := 48             ## 한꺼번에 뜰 수 있는 예고(결정 가시 18 · 빛줄기 13 · 남는 장판)
const SHOW_T := 0.12         ## 가장자리가 다 드러나는 시간
const AFTER_T := 0.55        ## 때린 뒤 자국이 식어 사라지는 시간(빛은 0.15초 안에 꺼짐)
const N_BIT := 160           ## 돋는 조각(종류마다)
const N_MOTE := 160
const LIFT := 0.05

enum Mode { EARTH, SWEEP, GOUGE, SOUL, VOID, CHAR, SHADOW, RUNE, CRYSTAL, WET, COMB, WAX, INK, MILL, ASH, SLAB, NET, CHAIN, PLATE, OIL, SHARD, PLUME, SHADE, PLANK,
	DOOR, GATE, COG, WEB, DIAL, GUSH, TOMB, ROOT, TILE, SHUTTER, ROPE, ORE, BOOT, CALL, RIME }

## 재질: [무늬, 틈 속 빛, 밝은 심, 어두운 바탕, 돋는 조각, 떠오르는 티끌 수/m²]
## 색은 적의 것만: 주인공 잿불 주황(#e8843a)·룬 금(#f2c66d)과 떨어뜨린다 — 땅도 룬도 핏빛 붉은 열(룬은 863까지 금빛이라 주인공의 룬 고리와 헷갈렸다).
const MATTER := {
	"earth": [Mode.EARTH, Color(1.0, 0.24, 0.12), Color(1.0, 0.80, 0.62), Color(0.23, 0.20, 0.18), "chunk", 0.0],
	"sweep": [Mode.SWEEP, Color(1.0, 0.27, 0.15), Color(1.0, 0.84, 0.70), Color(0.23, 0.20, 0.18), "", 0.0],
	"gouge": [Mode.GOUGE, Color(1.0, 0.26, 0.13), Color(1.0, 0.82, 0.64), Color(0.23, 0.20, 0.18), "chunk", 0.0],
	"iron": [Mode.GOUGE, Color(1.0, 0.36, 0.10), Color(1.0, 0.88, 0.62), Color(0.18, 0.17, 0.17), "", 1.2],
	"bone": [Mode.EARTH, Color(0.46, 0.80, 0.62), Color(0.88, 0.98, 0.90), Color(0.17, 0.19, 0.17), "bone", 0.0],
	"soul": [Mode.SOUL, Color(0.42, 0.80, 0.64), Color(0.86, 0.98, 0.92), Color(0.08, 0.12, 0.11), "", 1.6],
	"void": [Mode.VOID, Color(0.58, 0.30, 0.78), Color(0.94, 0.82, 0.98), Color(0.09, 0.05, 0.13), "tendril", 0.8],
	"char": [Mode.CHAR, Color(1.0, 0.33, 0.07), Color(1.0, 0.88, 0.58), Color(0.14, 0.12, 0.11), "", 1.4],
	"shadow": [Mode.SHADOW, Color(1.0, 0.42, 0.24), Color(1.0, 0.90, 0.80), Color(0.10, 0.09, 0.09), "chunk", 0.0],
	"rune": [Mode.RUNE, Color(1.0, 0.31, 0.14), Color(1.0, 0.90, 0.72), Color(0.17, 0.17, 0.18), "", 0.8],
	"crystal": [Mode.CRYSTAL, Color(0.38, 0.70, 0.90), Color(0.90, 0.97, 1.0), Color(0.16, 0.22, 0.27), "crystal", 0.0],
	"ice": [Mode.EARTH, Color(1.0, 0.27, 0.15), Color(1.0, 0.86, 0.76), Color(0.34, 0.46, 0.53), "crystal", 0.0],       # 얼음 바닥(g1.3.676): 얼음이 갈라지고 틈으로만 붉은빛
	"ice_wipe": [Mode.SWEEP, Color(1.0, 0.27, 0.15), Color(1.0, 0.86, 0.76), Color(0.32, 0.43, 0.50), "crystal", 0.0],
	"frost": [Mode.RIME, Color(1.0, 0.30, 0.18), Color(0.86, 0.95, 1.0), Color(0.30, 0.42, 0.50), "crystal", 0.0],   # 밟으면 걸음이 무거운 새 얼음
	# 그 적이 지닌 것으로 된 땅(g1.3.786, named.foes.*.ground): 여왕벌이 찍은 자리가 갈라진 용암으로 보이던 것을 벌집으로
	"comb": [Mode.COMB, Color(1.0, 0.27, 0.12), Color(1.0, 0.84, 0.60), Color(0.20, 0.12, 0.05), "wax", 0.0],
	"wax": [Mode.WAX, Color(1.0, 0.30, 0.14), Color(1.0, 0.86, 0.66), Color(0.40, 0.34, 0.26), "wax", 0.0],
	"ink": [Mode.INK, Color(1.0, 0.25, 0.14), Color(1.0, 0.84, 0.70), Color(0.03, 0.03, 0.04), "", 0.0],
	"mill": [Mode.MILL, Color(1.0, 0.26, 0.13), Color(1.0, 0.82, 0.64), Color(0.20, 0.19, 0.17), "chunk", 0.0],
	"ash": [Mode.ASH, Color(1.0, 0.30, 0.10), Color(1.0, 0.82, 0.56), Color(0.24, 0.23, 0.22), "", 1.6],
	"spore": [Mode.ASH, Color(1.0, 0.30, 0.12), Color(1.0, 0.86, 0.62), Color(0.26, 0.27, 0.17), "", 2.4],   # 내려앉은 포자(g1.3.844)
	"slab": [Mode.SLAB, Color(1.0, 0.25, 0.13), Color(1.0, 0.82, 0.64), Color(0.15, 0.15, 0.14), "chunk", 0.0],
	"net": [Mode.NET, Color(1.0, 0.26, 0.14), Color(1.0, 0.84, 0.68), Color(0.12, 0.13, 0.13), "", 0.0],
	"link": [Mode.CHAIN, Color(1.0, 0.28, 0.13), Color(1.0, 0.84, 0.64), Color(0.16, 0.14, 0.13), "", 0.0],
	"plate": [Mode.PLATE, Color(1.0, 0.29, 0.12), Color(1.0, 0.84, 0.62), Color(0.13, 0.13, 0.13), "", 0.0],
	"oil": [Mode.OIL, Color(1.0, 0.32, 0.10), Color(1.0, 0.84, 0.56), Color(0.02, 0.018, 0.015), "", 0.0],
	"glass": [Mode.SHARD, Color(1.0, 0.27, 0.16), Color(1.0, 0.90, 0.80), Color(0.14, 0.13, 0.12), "", 0.0],
	"plume": [Mode.PLUME, Color(1.0, 0.25, 0.14), Color(1.0, 0.84, 0.70), Color(0.13, 0.12, 0.12), "", 0.0],
	"shade": [Mode.SHADE, Color(1.0, 0.24, 0.16), Color(1.0, 0.80, 0.72), Color(0.04, 0.035, 0.045), "", 0.0],
	"plank": [Mode.PLANK, Color(1.0, 0.27, 0.12), Color(1.0, 0.82, 0.62), Color(0.14, 0.10, 0.07), "", 0.0],
	# 보스마다 하나씩(g1.3.793, enemies.*.ground)
	"door": [Mode.DOOR, Color(1.0, 0.25, 0.13), Color(1.0, 0.82, 0.64), Color(0.16, 0.15, 0.14), "chunk", 0.0],
	"gate": [Mode.GATE, Color(1.0, 0.27, 0.12), Color(1.0, 0.82, 0.62), Color(0.12, 0.09, 0.07), "", 0.0],
	"cog": [Mode.COG, Color(1.0, 0.31, 0.12), Color(1.0, 0.86, 0.62), Color(0.10, 0.09, 0.08), "", 0.0],
	"web": [Mode.WEB, Color(1.0, 0.24, 0.18), Color(1.0, 0.82, 0.74), Color(0.05, 0.04, 0.06), "", 0.0],
	"dial": [Mode.DIAL, Color(1.0, 0.27, 0.14), Color(1.0, 0.86, 0.66), Color(0.13, 0.13, 0.12), "", 0.0],
	"gush": [Mode.GUSH, Color(1.0, 0.27, 0.16), Color(1.0, 0.88, 0.80), Color(0.03, 0.05, 0.05), "", 0.0],
	"tomb": [Mode.TOMB, Color(1.0, 0.24, 0.14), Color(1.0, 0.80, 0.66), Color(0.15, 0.13, 0.12), "chunk", 0.0],
	"root": [Mode.ROOT, Color(1.0, 0.27, 0.12), Color(1.0, 0.82, 0.60), Color(0.15, 0.12, 0.09), "", 0.0],
	"tile": [Mode.TILE, Color(1.0, 0.32, 0.10), Color(1.0, 0.84, 0.54), Color(0.12, 0.09, 0.07), "", 0.0],
	"shutter": [Mode.SHUTTER, Color(1.0, 0.27, 0.13), Color(1.0, 0.84, 0.64), Color(0.10, 0.09, 0.08), "", 0.0],
	"rope": [Mode.ROPE, Color(1.0, 0.26, 0.12), Color(1.0, 0.82, 0.62), Color(0.11, 0.09, 0.07), "", 0.0],
	"ore": [Mode.ORE, Color(1.0, 0.25, 0.12), Color(1.0, 0.82, 0.62), Color(0.14, 0.13, 0.12), "chunk", 0.0],
	"boot": [Mode.BOOT, Color(1.0, 0.25, 0.14), Color(1.0, 0.82, 0.68), Color(0.19, 0.17, 0.15), "", 0.0],
	"call": [Mode.CALL, Color(1.0, 0.26, 0.15), Color(1.0, 0.84, 0.70), Color(0.25, 0.225, 0.20), "", 0.0],   # 소리(g1.3.840): 외침·나팔에 땅이 용암처럼 갈라지던 것
	"water": [Mode.WET, Color(1.0, 0.27, 0.15), Color(1.0, 0.84, 0.70), Color(0.12, 0.11, 0.10), "", 0.0],
}

## 기술 연출 이름(balance boss.moves.*.strikes[].fx) → 재질. 모르는 이름은 땅.
const BY_FX := {
	"slam": "earth", "crack": "earth", "chainlash": "gouge", "chainsweep": "sweep", "ring": "earth", "erupt": "earth", "roar": "call", "swipe": "sweep", "rush": "gouge", "thrust": "gouge", "bite": "gouge",
	"bone": "bone", "soul": "soul", "bell": "soul", "grave": "soul",
	"chain": "iron", "cart": "iron", "rock": "shadow", "blast": "char",
	"rune_beam": "rune", "lamp_beam": "earth", "flash": "earth", "cold_beam": "ice", "rune_cross": "rune", "rune_burst": "rune", "rune_ring": "rune",
	"void": "void", "maw": "void", "tendril": "void", "gaze": "void", "void_burst": "void", "brood": "void", "void_slash": "void",
	"crystal": "crystal", "shard": "crystal", "burrow": "crystal", "prison": "crystal", "shatter": "crystal", "splash": "water", "steam": "water", "dusk": "shade", "creep": "shade", "flood": "gush", "vent": "rune", "flare": "char",
	"ice": "ice", "ice_wipe": "ice_wipe",
}

## 조각: [수/m², 반지름, 높이, 가장자리에 몰림(0~1)]
const BIT := {
	"chunk": [2.2, 0.11, 0.10, 0.35], "bone": [2.4, 0.05, 0.42, 0.25],
	"crystal": [2.4, 0.075, 0.34, 0.6], "wax": [2.0, 0.07, 0.20, 0.55], "tendril": [1.5, 0.045, 0.55, 0.7],
}

## 휘두르기·내달리기의 땅 자국(boss.moves.*.mark) → 셰이더 번호. 적지 않은 기술은 그냥 쓸린 땅.
const MARKS := {"blade": 1, "heavy": 2, "claw": 3, "chain": 4, "rope": 5, "flight": 6}
## 땅을 스치지 않고 날아가는 것(TossFx mesh): 갈라진 용암 띠 대신 바람 줄(g1.3.864)
const FLIES := [TossFx.SHAFT, TossFx.ARROW, TossFx.FEATHER, "pages", "vial", "gw_spear", "nm_t_crysarrow", "nm_t_icehook", "noose"]

const KIN := 6   ## 한 장판이 알아 두는 겹친 장판 수(telegraph_top의 kin과 같게)
var _slots: Array[Dictionary] = []   ## {mi, mat, on, t, life, hold, owner, beat, tick, ...}
var _next := 0
var _bits := {}                      ## 종류 → {mm, slot, seed, pos, size, yaw, next}
var _mote_mm: MultiMesh
var _mote: Array[Dictionary] = []
var _mote_next := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 23
	var quad := PlaneMesh.new()
	quad.size = Vector2(2, 2)
	for i in POOL:
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.render_priority = 6   # 내 이펙트(반투명)보다 늘 위 — 아트 규칙 5장 위계 2
		for k: StringName in TEX:
			m.set_shader_parameter(k, TEX[k])
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_slots.append({"mi": mi, "mat": m, "on": false, "owner": -1, "id": i})
	for k: String in BIT:
		_bits[k] = _make_bits(k)
	_make_motes()


static func _mark_of(o: Dictionary) -> String:
	var flies := str(o.get("shape", "")) == "line" and str((o.get("toss", {}) as Dictionary).get("mesh", "")) in FLIES
	return "flight" if flies else str(o.get("mark", "chain" if str(o.get("fx", "")) in ["chainlash", "chainsweep"] else ""))


## 셰이더 미리 그리기용 견본. hide_warm()으로 끈다.
func warm_nodes() -> Array[Node]:
	var out: Array[Node] = []
	var shaders: Array[Shader] = [SHADER, SHADER_FOE, SHADER_BOSS]
	for i in shaders.size():   # 다음 예고가 제 셰이더로 되돌려 쓴다
		(_slots[i]["mat"] as ShaderMaterial).shader = shaders[i]
		var mi: MeshInstance3D = _slots[i]["mi"]
		mi.visible = true
		out.append(mi)
	for k: String in _bits:
		var mm: MultiMesh = _bits[k]["mm"]
		mm.visible_instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.01), Vector3.ZERO))
		out.append(_bits[k]["node"])
	_mote_mm.visible_instance_count = 1
	_mote_mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.01), Vector3.ZERO))
	_mote_mm.set_instance_color(0, Color(0, 0, 0, 0))
	return out


func hide_warm() -> void:
	for i in 3:
		(_slots[i]["mi"] as Node3D).visible = false
	for k: String in _bits:   # 견본 자리로 옮겨졌던 묶음을 제자리로
		(_bits[k]["node"] as Node3D).position = Vector3.ZERO
		(_bits[k]["mm"] as MultiMesh).visible_instance_count = 0
	_mote_mm.visible_instance_count = 0


## 굳힌 공격(World의 o) 하나를 땅에 보인다. life초 뒤 타격, o.linger가 있으면 그만큼 장판으로 남는다.
## 남는 장판의 다음 판정(o.lingering)은 새로 그리지 않고, 떠 있는 장판을 한 번 뛰게 한다.
func order(owner: int, o: Dictionary, life: float) -> void:
	var c: Vector2 = o["center"]
	if bool(o.get("lingering", false)):
		for s in _slots:
			if s["on"] and int(s["owner"]) == owner and (s["center"] as Vector2).distance_squared_to(c) < 0.01:
				s["beat_in"] = life
		return
	if str(o.get("tell", "")) == "body":   # 몸짓으로만 알리는 공격(짐승의 물기·덮치기)
		return
	var shape := str(o.get("shape", "circle"))
	var matter := matter_of(str(o.get("fx", "")))
	if o.has("ground") and (matter == "earth" or (matter == "water" and str(o["ground"]) == "oil")):
		matter = str(o["ground"])
	if str((o.get("toss", {}) as Dictionary).get("mesh", "")) == "sp_blot":   # 사제장이 퍼낸 그늘(발이 무거워도 물이 아니다)
		matter = "shade"
	elif o.has("slow"):   # 발이 무거운 자리는 물로, 얼음 기술이면 서리로 보인다
		matter = "frost" if matter.begins_with("ice") else "water"
	if shape == "wall":   # 벽이 지나갈 줄만 — 빈틈은 비워 둔다(= 안전한 길)
		var side := Vector2(-(o["dir"] as Vector2).y, (o["dir"] as Vector2).x)
		for seg: Array in wall_parts(o):
			var p := c + side * float(seg[0])
			show_area(owner, Vector3(p.x, 0.0, p.y), o["dir"], "line", float(o["length"]), 0.0, 0.0, float(seg[1]), life,
				float(o["length"]) / float(o["speed"]), matter)
			var lane := _slots[posmod(_next - 1, POOL)]
			lane["sweep"] = float(o["speed"])
			(lane["mat"] as ShaderMaterial).set_shader_parameter(&"calm", 0.30)
		return
	if o.has("sky") or str(o.get("tell", "")) == "fall":      # 하늘에서 떨어지는 것·뛰어올랐다 내려오는 몸: 짙어지는 그림자, 가장자리 빛만 제 색
		matter = "shadow:" + matter
	var reach := float(o.get("r", 2.5))
	if shape == "cone" or shape == "line":
		reach = float(o["length"])
	show_area(owner, Vector3(c.x, 0.0, c.y), o["dir"], shape, reach, float(o.get("r0", 0.0)) if shape == "ring" else 0.0,
		float(o.get("angle", 360.0)), float(o.get("width", 1.0)), life, float(o.get("linger", 0.0)), matter)
	if matter == "sweep" or matter == "gouge":
		(_slots[posmod(_next - 1, POOL)]["mat"] as ShaderMaterial).set_shader_parameter(&"mark", int(MARKS.get(_mark_of(o), 0)))
	if matter == "frost":   # 새로 언 바닥은 얼음으로 읽혀야 한다: 붉은빛은 판정선에 남기고 속은 가라앉힌다
		(_slots[posmod(_next - 1, POOL)]["mat"] as ShaderMaterial).set_shader_parameter(&"calm", 0.35)
	if o.has("safe"):     # 켜진 등 곁은 비워 그린다. 목록은 규칙이 고쳐 쓰므로 뛰는 동안에도 따라간다
		var lit := _slots[posmod(_next - 1, POOL)]
		lit["safe"] = o["safe"]
		lit["safe_r"] = float(o["safe_r"])
		(lit["mat"] as ShaderMaterial).set_shader_parameter(&"calm", 0.4)
		_push(lit)
	if o.has("fuse"):     # 던진 것이 박힌 뒤에야 그 자리에 뜬다(날아오는 동안 바닥이 원으로 덮이지 않게)
		var s := _slots[posmod(_next - 1, POOL)]
		s["t"] = -float(o["land"])
		s["life"] = maxf(life - float(o["land"]), 0.05)
		_push(s)


static func matter_of(fx: String) -> String:
	return str(BY_FX.get(fx, "earth"))


## 밀려오는 벽에서 막힌 토막들: [[가운데(옆으로 m), 너비]…] — 빈틈(gaps)을 뺀 나머지.
static func wall_parts(o: Dictionary) -> Array:
	var half := float(o["width"]) * 0.5
	var g := float(o["gap_w"]) * 0.5
	var gaps: Array = (o["gaps"] as Array).duplicate()
	gaps.sort()
	var out: Array = []
	var a := -half
	for x: Variant in gaps + [half + g]:
		var b := minf(float(x) - g, half)
		if b - a > 0.3:
			out.append([(a + b) * 0.5, b - a])
		a = maxf(a, float(x) + g)
	return out


func show_area(owner: int, at: Vector3, dir: Vector2, shape: String, reach: float, inner: float, arc: float, width: float,
		life: float, linger: float, matter: String) -> void:
	var s := _slots[_next]
	_next = (_next + 1) % POOL
	var row: Array = MATTER.get(matter, MATTER["earth"])
	if matter.begins_with("shadow:"):
		var of: Array = MATTER[matter.get_slice(":", 1)]
		row = [Mode.SHADOW, of[1], of[2], MATTER["shadow"][3], "", 0.0]
	var m: ShaderMaterial = s["mat"]
	var mi: MeshInstance3D = s["mi"]
	var kind := {"circle": 0, "ring": 1, "cone": 2, "line": 3}.get(shape, 0) as int
	if kind == 2 and arc >= 359.0:
		kind = 0
	const PAD := 0.45
	var ext := Vector2(reach + PAD, reach + PAD)
	var off := Vector2.ZERO
	if kind == 3:
		ext = Vector2(reach * 0.5 + PAD, width * 0.5 + PAD)
		off = Vector2(reach * 0.5, 0.0)
	var sh := SHADER_BOSS if int(row[0]) >= Mode.DOOR else (SHADER_FOE if int(row[0]) >= Mode.COMB else SHADER)
	if m.shader != sh:
		m.shader = sh   # 값은 재질이 들고 있어 그대로 이어진다
	m.set_shader_parameter(&"mode", int(row[0]))
	m.set_shader_parameter(&"mark", 0)
	m.set_shader_parameter(&"iron", 1.0 if matter == "iron" else 0.0)
	m.set_shader_parameter(&"shape", kind)
	m.set_shader_parameter(&"ext", ext)
	m.set_shader_parameter(&"off", off)
	m.set_shader_parameter(&"reach", reach)
	m.set_shader_parameter(&"inner", inner)
	m.set_shader_parameter(&"half_a", deg_to_rad(arc) * 0.5)
	m.set_shader_parameter(&"half_w", width * 0.5)
	m.set_shader_parameter(&"hot", row[1])
	m.set_shader_parameter(&"core", row[2])
	m.set_shader_parameter(&"soil", row[3])
	s["mode"] = int(row[0])
	s["seed"] = _pool_seed(owner, s) if linger > 0.0 and kind == 0 else _rng.randf_range(0.0, 20.0)
	m.set_shader_parameter(&"seed", s["seed"])
	m.set_shader_parameter(&"kin_n", 0)
	s["kin"] = []
	m.set_shader_parameter(&"edge_w", 2.2 if Settings.enemy_outline else 1.0)
	mi.custom_aabb = AABB(Vector3(off.x - ext.x, -0.1, off.y - ext.y), Vector3(ext.x * 2.0, 0.2, ext.y * 2.0))
	mi.position = at + Vector3(0, LIFT, 0)
	mi.rotation = Vector3(0, -dir.angle(), 0)
	mi.visible = true
	m.set_shader_parameter(&"calm", 1.0)
	m.set_shader_parameter(&"swept", -1000.0)
	s["sweep"] = 0.0
	s.erase("safe")
	m.set_shader_parameter(&"safe_n", 0)
	s["on"] = true
	s["t"] = 0.0
	s["life"] = maxf(life, 0.05)
	s["linger"] = linger
	s["end"] = -1.0
	s["owner"] = owner
	s["center"] = Vector2(at.x, at.z)
	s["at"] = at
	s["dir"] = dir
	s["kind"] = kind
	s["reach"] = reach
	s["inner"] = inner
	s["half_a"] = deg_to_rad(arc) * 0.5
	s["half_w"] = width * 0.5
	s["beat"] = 0.0
	s["beat_in"] = -1.0
	s["bit"] = str(row[4])
	s["mote_k"] = float(row[5])
	s["mote_t"] = 0.0
	s["hot"] = row[1]
	s["gen"] = int(s.get("gen", 0)) + 1
	_push(s)
	if str(row[4]) != "":
		_spawn_bits(s, str(row[4]))


## 같은 적이 이어 까는 장판은 무늬 자리도 같아야 겹친 데서 어긋나지 않는다.
func _pool_seed(owner: int, me: Dictionary) -> float:
	for s in _slots:
		if s["id"] != me["id"] and s["on"] and int(s["owner"]) == owner and int(s["mode"]) == int(me["mode"]) and int(s["kind"]) == 0 and float(s["linger"]) > 0.0:
			return s["seed"]
	return _rng.randf_range(0.0, 20.0)


## 남은 장판끼리 겹치면 한 웅덩이로 보이게 서로의 자리를 알린다(원을 포개 놓은 접시 무더기로 보였다, g1.3.811).
func _join_pools() -> void:
	var pools: Array[Dictionary] = []
	var lying := {}
	for s in _slots:
		if s["on"] and int(s["kind"]) == 0 and float(s["linger"]) > 0.0 and float(s["end"]) < 0.0 \
				and float(s["t"]) >= float(s["life"]) and float(s["t"]) < float(s["life"]) + float(s["linger"]):
			pools.append(s)
			lying[s["id"]] = true
	for s in _slots:
		if not s["on"] or int(s["kind"]) != 0 or float(s["linger"]) <= 0.0:
			continue
		var gens: Array[int] = []
		var spots := PackedVector4Array()
		if lying.has(s["id"]):
			for q in pools:
				var gap: Vector2 = (q["center"] as Vector2) - (s["center"] as Vector2)
				if q["id"] == s["id"] or spots.size() >= KIN or int(q["owner"]) != int(s["owner"]) or int(q["mode"]) != int(s["mode"]) \
						or gap.length() >= float(q["reach"]) + float(s["reach"]):
					continue
				var at := gap.rotated(-(s["dir"] as Vector2).angle())
				spots.append(Vector4(at.x, at.y, float(q["reach"]), 0.0))
				gens.append(int(q["id"]) * 100000 + int(q["gen"]))
		if gens == s["kin"]:
			continue
		s["kin"] = gens
		var n := spots.size()
		spots.resize(KIN)
		var m: ShaderMaterial = s["mat"]
		m.set_shader_parameter(&"kin", spots)
		m.set_shader_parameter(&"kin_n", n)


## 그 적의 예고·장판을 거둔다(죽음·끊김): 빛이 꺼지며 사라짐.
func cancel(owner: int) -> void:
	for s in _slots:
		if s["on"] and int(s["owner"]) == owner and float(s["end"]) < 0.0:
			s["end"] = float(s["t"])


func clear_all() -> void:
	for s in _slots:
		s["on"] = false
		(s["mi"] as Node3D).visible = false


## 지금 떠 있는 예고·장판 수(시험용)
func active() -> int:
	var n := 0
	for s in _slots:
		n += 1 if s["on"] else 0
	return n


func area_of(s: Dictionary) -> float:
	var r := float(s["reach"])
	match int(s["kind"]):
		1:
			return PI * (r * r - float(s["inner"]) * float(s["inner"]))
		2:
			return float(s["half_a"]) * r * r
		3:
			return r * float(s["half_w"]) * 2.0
	return PI * r * r


## 모양 안의 한 점(기술 자리 기준) → [자리, 나온 곳에서 얼마나 먼가 0~1]. edge = 가장자리로 몰리는 정도.
func _point(s: Dictionary, edge: float) -> Array:
	var r := float(s["reach"])
	if int(s["kind"]) == 3:
		var x := _rng.randf_range(0.15, r - 0.1)
		var hw := float(s["half_w"])
		var y := _rng.randf_range(-hw, hw) * 0.85
		if _rng.randf() < edge:
			y = signf(y) * hw * _rng.randf_range(0.8, 0.98)
		return [Vector2(x, y), x / r]
	var r0 := float(s["inner"])
	var a := _rng.randf_range(-1.0, 1.0) * (float(s["half_a"]) * 0.96 if int(s["kind"]) == 2 else PI)
	var u := sqrt(_rng.randf_range((r0 * r0) / (r * r), 1.0)) * r
	if _rng.randf() < edge:
		u = r - _rng.randf_range(0.03, 0.22)
	return [Vector2.from_angle(a) * u, (u - r0) / maxf(r - r0, 0.01)]


func _process(delta: float) -> void:
	for s in _slots:
		if not s["on"]:
			continue
		s["t"] = float(s["t"]) + delta
		var stop := float(s["life"]) + float(s["linger"])
		if float(s["end"]) >= 0.0:
			stop = float(s["end"])
		if float(s["t"]) > stop + AFTER_T:
			s["on"] = false
			(s["mi"] as Node3D).visible = false
			continue
		if float(s["beat_in"]) > 0.0:
			s["beat_in"] = float(s["beat_in"]) - delta
			if float(s["beat_in"]) <= 0.0:
				s["beat"] = 1.0
		s["beat"] = maxf(float(s["beat"]) - delta * 4.0, 0.0)
		_push(s)
		_emit_motes(s, delta)
	_join_pools()
	_tick_bits()
	_tick_motes(delta)


func _push(s: Dictionary) -> void:
	var m: ShaderMaterial = s["mat"]
	var t := float(s["t"])
	var life := float(s["life"])
	var linger := float(s["linger"])
	var stop := life + linger if float(s["end"]) < 0.0 else float(s["end"])
	m.set_shader_parameter(&"fill", clampf(t / life, 0.0, 1.0))
	m.set_shader_parameter(&"shown", clampf(t / SHOW_T, 0.0, 1.0))
	m.set_shader_parameter(&"hold", clampf((t - life) / 0.12, 0.0, 1.0) if linger > 0.0 else 0.0)
	m.set_shader_parameter(&"beat", s["beat"])
	m.set_shader_parameter(&"after", clampf((t - stop) / AFTER_T, 0.0, 1.0))
	if s.has("safe") and t <= life:
		var spots := PackedVector3Array()
		for p: Vector2 in s["safe"]:
			var q := (p - (s["center"] as Vector2)).rotated(-(s["dir"] as Vector2).angle())
			spots.append(Vector3(q.x, q.y, float(s["safe_r"])))
		m.set_shader_parameter(&"safe", spots)
		m.set_shader_parameter(&"safe_n", mini(spots.size(), 8))
	if float(s["sweep"]) > 0.0 and t > life:
		m.set_shader_parameter(&"swept", (t - life) * float(s["sweep"]))


# ───────────────────────────── 돋는 조각 ─────────────────────────────

func _make_bits(kind: String) -> Dictionary:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var mat: Material
	if kind == "chunk":
		var ch := CHUNKS.instantiate()
		var found := ch.find_children("*", "MeshInstance3D", true, false)
		mm.mesh = (found[0] as MeshInstance3D).mesh
		ch.free()
		var rock := StandardMaterial3D.new()
		rock.albedo_texture = ROCK_ALB
		rock.albedo_color = Color(0.62, 0.56, 0.52)
		rock.roughness = 0.95
		mat = rock
	else:
		mm.mesh = SpikeMesh.mesh(kind)
		mat = SpikeMesh.material(kind)
	mm.instance_count = N_BIT
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-4000, -5, -4000), Vector3(8000, 20, 8000))
	add_child(node)
	var items: Array = []
	items.resize(N_BIT)
	return {"mm": mm, "node": node, "items": items, "next": 0, "size": mm.mesh.get_aabb().size.length()}


func _spawn_bits(s: Dictionary, kind: String) -> void:
	var b: Dictionary = _bits[kind]
	var row: Array = BIT[kind]
	var n := clampi(int(area_of(s) * float(row[0])), 4, 40)
	var items: Array = b["items"]
	var yaw := -(s["dir"] as Vector2).angle()
	for i in n:
		var pt := _point(s, float(row[3]))
		var p: Vector2 = (pt[0] as Vector2).rotated(-yaw)
		var k := _rng.randf_range(0.6, 1.25)
		var lean := Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf_range(0.0, TAU), _rng.randf_range(-0.35, 0.35))
		items[int(b["next"])] = {"s": s, "gen": s["gen"], "p": s["at"] + Vector3(p.x, 0, p.y), "g": pt[1],
			"r": float(row[1]) * k, "h": float(row[2]) * k * _rng.randf_range(0.8, 1.2), "rot": Basis.from_euler(lean), "ph": _rng.randf()}
		b["next"] = (int(b["next"]) + 1) % N_BIT


## 조각 움직임: 무늬가 닿으면 돋고, 타격에 가까울수록 크게. 돌은 떨다가 점점 높이 튄다. 끝나면 땅으로 들어감.
func _tick_bits() -> void:
	for kind: String in _bits:
		var b: Dictionary = _bits[kind]
		var mm: MultiMesh = b["mm"]
		var items: Array = b["items"]
		var n := 0
		for it: Variant in items:
			if it == null:
				continue
			var s: Dictionary = it["s"]
			if not s["on"] or int(s["gen"]) != int(it["gen"]):
				continue
			var t := float(s["t"])
			var fill := clampf(t / float(s["life"]), 0.0, 1.0)
			var stop := float(s["life"]) + float(s["linger"]) if float(s["end"]) < 0.0 else float(s["end"])
			var up := smoothstep(0.0, 0.18, fill * 1.12 - float(it["g"])) * (1.0 - smoothstep(0.0, 0.22, t - stop))
			if up <= 0.01:
				continue
			var p: Vector3 = it["p"]
			var r := float(it["r"])
			var h := float(it["h"])
			var ph := float(it["ph"])
			var xf: Transform3D
			if kind == "chunk":
				var sc := r * 2.0 / maxf(float(b["size"]), 0.01) * (0.4 + 0.6 * up)
				var hop := absf(sin((t * (5.0 + ph * 3.0) + ph) * PI)) * (0.015 + 0.16 * fill * fill * ph) * (0.0 if t > stop else 1.0)
				var tw := Basis(Vector3.UP, sin(t * 21.0 + ph * 30.0) * 0.15 * fill)
				xf = Transform3D(tw * (it["rot"] as Basis) * Basis.from_scale(Vector3.ONE * sc), p + Vector3(0, 0.03 + hop, 0))
			else:
				var tall := h * up * (0.45 + 0.55 * fill)
				var rot: Basis = it["rot"]
				if kind == "tendril":
					rot = Basis.from_euler(Vector3(sin(t * 3.1 + ph * 20.0) * 0.35, ph * TAU, cos(t * 2.6 + ph * 11.0) * 0.35))
				xf = Transform3D(rot * Basis.from_scale(Vector3(r, tall, r)), p + rot.y * tall * 0.42)
			mm.set_instance_transform(n, xf)
			n += 1
		mm.visible_instance_count = n


# ───────────────────────────── 떠오르는 빛 티끌 ─────────────────────────────

func _make_motes() -> void:
	_mote_mm = MultiMesh.new()
	_mote_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mote_mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.render_priority = 7
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 64
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = gt
	q.material = m
	_mote_mm.mesh = q
	_mote_mm.instance_count = N_MOTE
	_mote_mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _mote_mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-4000, -5, -4000), Vector3(8000, 20, 8000))
	add_child(node)
	_mote.resize(N_MOTE)


func _emit_motes(s: Dictionary, delta: float) -> void:
	var rate := float(s["mote_k"]) * minf(area_of(s), 30.0)
	if rate <= 0.0 or float(s["t"]) < 0.0 or float(s["end"]) >= 0.0 or float(s["t"]) > float(s["life"]) + float(s["linger"]):
		return
	s["mote_t"] = float(s["mote_t"]) + delta * rate * (0.5 + clampf(float(s["t"]) / float(s["life"]), 0.0, 1.0))
	while float(s["mote_t"]) >= 1.0:
		s["mote_t"] = float(s["mote_t"]) - 1.0
		var pt := _point(s, 0.45)
		var p: Vector2 = (pt[0] as Vector2).rotated((s["dir"] as Vector2).angle())
		_mote[_mote_next] = {"p": s["at"] + Vector3(p.x, 0.06, p.y), "t": 0.0, "life": _rng.randf_range(0.5, 1.0),
			"v": _rng.randf_range(0.5, 1.3), "c": s["hot"], "s": _rng.randf_range(0.05, 0.11), "ph": _rng.randf() * TAU}
		_mote_next = (_mote_next + 1) % N_MOTE


func _tick_motes(delta: float) -> void:
	var n := 0
	for i in N_MOTE:
		var q := _mote[i]
		if q.is_empty():
			continue
		q["t"] = float(q["t"]) + delta
		var u := float(q["t"]) / float(q["life"])
		if u >= 1.0:
			_mote[i] = {}
			continue
		var p: Vector3 = q["p"]
		p.y += float(q["v"]) * float(q["t"])
		p.x += sin(float(q["t"]) * 5.0 + float(q["ph"])) * 0.06
		var sz := float(q["s"]) * (1.0 - 0.6 * u)
		_mote_mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(sz, sz * 1.8, sz)), p))
		var c: Color = q["c"]
		_mote_mm.set_instance_color(n, Color(c.r, c.g, c.b, smoothstep(0.0, 0.15, u) * (1.0 - u)))
		n += 1
	_mote_mm.visible_instance_count = n
