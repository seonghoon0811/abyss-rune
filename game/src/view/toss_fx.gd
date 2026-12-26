class_name TossFx
extends Node3D
## 적 기술이 실제로 던지고 굴리고 솟게 하는 물건(g1.3.212). 전에는 「묘석 던지기」「맷돌 굴리기」도 바닥 예고와 충격만 있고
## 날아오는 것이 없었다. 판정 칸의 toss = {mesh 모델, how 움직임, size 배율, hide 지닌 물건을 그동안 감춤}:
##   arc  = 던진 이의 어깨에서 판정 자리로 포물선, 판정 순간에 닿는다
##   drop = 하늘에서 떨어져 판정 순간에 닿는다
##   rise = 판정 순간 땅에서 솟아 hold초 서 있다가 가라앉는다
##   pluck = 꽂혀 있던 것이 떨다가 판정 순간 뽑혀 던진 이의 손으로 날아간다(리안의 화살, g1.3.643)
##   topple = 겨눈 쪽 out m에 세워 둔 것(책장·담판)이 판정 순간에 맞춰 바깥으로 넘어진다(g1.3.642)
##   cart = 뒤에서 굴러온 광차가 path를 따라 곧게 달리다 끝에서 넘어진다. start가 있으면 그 앞 거리에 세워 두었다가 민다
##   net  = 포물선으로 날며 펴지고 판정 자리에 납작하게 깔린다(징발군 포획병, g1.3.434)
##   leash = 원반처럼 돌며 dir로 far m까지 날아가 멈췄다가 back초 뒤 던진 이의 손으로 끌려온다(드랄의 문짝, g1.3.454)
##   spear = 판정 순간 손을 떠나 dir로 far m까지 곧게 날아가 비스듬히 박힌다(마지막 수문장의 창과 방패 살, g1.3.748)
##           upright = 위로 세워 지은 모델(수정 화살)이라 눕혀 날린다. far가 없으면 판정 자리에 꽂힌다(발밑을 겨눈 살, g1.3.842)
##   loop = 던지며 벌어진 사슬 고리가 판정 자리의 고리 띠에 깔렸다가 cinch초 뒤 한가운데로 조여든다(g1.3.842)
##   spray = 흙이나 재 한 삽이 부채꼴로(둥근 판정이면 그 안에) 흩뿌려진다(tone = earth · ash · sand · ember · glass, g1.3.842)
##   lash = 손에서 far m까지 채찍처럼 뻗었다 거둔다(sweep = 후려 도는 도, + = 제 오른쪽으로. tone = iron · rope · wick · spring · tongue,
##          lay = 거두지 않고 hold초 바닥에 깔려 있다, g1.3.845)
##   grind = 어깨에서 내려 판정 자리에 누이고 그 자리에서 돌린다(도르의 맷돌, g1.3.802)
##   roll = 바닥을 굴러 path([[첫 판정부터 초, 앞으로 m, (첫 판정의 줄에서 꺾인 도)]…])를 따라간다 · slide = 눕힌 채 미끄러진다(straight = 돌지 않고 곧게)
## crumb = arc로 나는 덩이에서 부스러기가 줄줄이 떨어지고 닿는 순간 사방으로 튄다(loam 파낸 흙 · mud · salt · stone, g1.3.861)
## glow = 달아오른 재·불씨로 빛난다(밝기) · cord = 던진 이의 손까지 사슬이 이어진다 · row = 나란히 이어 세우는 수(사슬 담)
const FEATHER := "feather"
const NET := "net"
const ARROW := "arrow"         ## 땅에 꽂아 둔 화살(화살을 세는 리안)
const OIL := "oil"             ## 기름칠하는 기계가 끼얹는 기름(g1.3.694)
const VIAL := "vial"           ## 추출장 시엔의 유리병(뽑은 룬이 찬)
const SHAFT := "shaft"         ## 날아가는 화살: 촉이 원점, 촉 쪽이 +X
const NOOSE := "noose"         ## 사슬 끝의 올가미
const GLASS := "glass"         ## 깨진 유리 한 줌
const PAGES := "pages"         ## 흩날리는 낱장 다섯
const CLOD := {"clod": "loam", "clod_mud": "mud", "clod_salt": "salt"}   ## 파내어 던지는 덩이 → 빛깔(g1.3.861)
const CRUMBS := 30
const ROW_STEP := 6.55         ## 사슬 담 한 칸의 길이(m)
const PIN_FLY := 0.2           ## 발밑을 겨눈 살이 나는 초
const CLODS := 34
const LOOP_LINKS := 72
const TONES := {"earth": Color(0.31, 0.27, 0.22), "ash": Color(0.30, 0.29, 0.28), "sand": Color(0.42, 0.34, 0.22), "glass": Color(0.52, 0.60, 0.54),
	"loam": Color(0.33, 0.255, 0.18), "mud": Color(0.25, 0.23, 0.14), "salt": Color(0.56, 0.56, 0.54), "stone": Color(0.36, 0.35, 0.33)}
## 자리를 세계 좌표로 넣는 묶음의 보이는 상자. 원점 둘레 40m로 잡아 두어서 큰 지도(들판은 가로 700m 밖까지)에서는 사슬·밧줄·흙덩이가 통째로 걸러져 한 번도 안 보였다(g1.3.868)
const WORLD_BOX := AABB(Vector3(-4000, -50, -4000), Vector3(8000, 200, 8000))
const LASH_OUT := 0.16         ## 줄이 다 뻗는 초
const LEASH_OUT := 0.3       ## 던진 문짝이 끝까지 가는 초
const LEASH_HOME := 0.26     ## 당겨져 손에 돌아오는 초
const LEASH_SPIN := 13.0
static var _net: ArrayMesh
static var _vial: ArrayMesh
static var _arrow: ArrayMesh
static var _oil: ArrayMesh
static var _puddle: ArrayMesh
static var _made: Dictionary = {}   ## 코드로 빚은 물건 이름 → 메시
var _snare: MeshInstance3D       ## 주인공 몸에 걸린 그물
var _snared: Player
var _wade_t := 0.0               ## 젖은 자리를 밟는 동안 발밑에 다음 물결이 이는 때(g1.3.654)

const SOIL: Shader = preload("res://src/view/shaders/clod.gdshader")
const SALT: Shader = preload("res://src/view/shaders/rock_salt.gdshader")
var vfx: VfxKit                 ## 날아가는 뒤의 띠
var _kit: EnvKit
var _live: Array[Dictionary] = []
static var _feather: ArrayMesh
static var _soil: Dictionary = {}   ## 흙빛 → 재질
static var _gk: Dictionary = {}   ## 보스 물건 이름 → 메시들
static var _embers: Dictionary = {}


func setup(kit: EnvKit) -> void:
	_kit = kit
	for m: String in ["nm_t_mill", "nm_t_ring", "nm_t_stone", "nm_t_urn", "nm_t_block", "nm_t_bill", "nm_t_wheel", "nm_t_saw", "nm_t_skin", "nm_t_log", "nm_t_tag", "nm_t_chainfence", "nm_t_banner", "nm_t_doorshard", "nm_t_bale", "nm_t_roe", "nm_t_drownlamp", "nm_t_icehook", "nm_t_saltpost", "nm_t_spine", "ee_coal", "ee_slate", "hv_cell", "gw_spear", "gw_slat", "kr_lamp", OIL, "nm_o_rowshield", "rock_dark_b", "gk_shard", "mr_keg", "co_slug", "rm_egg", "ae_glob", "sp_blot", "le_cage", "bw_leaf", "ab_shelf", "cp_shard", "lk_lantern", "mine_cart", VIAL, ARROW, SHAFT, NOOSE, GLASS, PAGES] + CLOD.keys():
		_meshes(m)   # 싸움 도중에 불러와 끊기지 않게


## 예고가 나온 순간 부른다. tempo = 기술 빠르기 배율. 돌려주는 값 = 지닌 물건을 감출 시간(초, 0 = 그대로).
func launch(eid: int, o: Dictionary, tail := Color(0.8, 0.76, 0.68, 0.6)) -> float:
	var ts: Dictionary = o.get("toss", {})
	if ts.is_empty():
		return 0.0
	var how := str(ts.get("how", "arc"))
	var c: Vector2 = o["center"]
	var from: Vector2 = o["from"]
	var dir: Vector2 = o["dir"]
	var size := float(ts.get("size", 1.0))
	var node := Node3D.new()
	if ts.has("mesh"):
		for m: Mesh in _meshes(str(ts["mesh"])):
			for k in int(ts.get("row", 1)):
				var mi := MeshInstance3D.new()
				mi.mesh = m
				mi.position.x = ROW_STEP * float(k)
				if ts.has("glow"):
					mi.material_override = glow_mat(ts["glow"])
				node.add_child(mi)
	node.scale = Vector3.ONE * size
	add_child(node)
	var delay := maxf(float(o.get("land", o["delay"])), 0.05)   # 박힌 뒤 늦게 터지는 것은 박히는 때까지만 난다
	var it := {"id": eid, "node": node, "how": how, "t": 0.0, "hit": delay, "size": size, "yaw": -dir.angle(),
		"from": Vector3(from.x, float(ts.get("lift", 1.7)), from.y) + Vector3(dir.x, 0.0, dir.y) * float(ts.get("out", 0.0)), "to": Vector3(c.x, float(ts.get("y", 0.25)) * size, c.y), "end": delay + float(ts.get("hold", 0.9)),
		"axis": Vector3(sin(c.x * 7.1 + c.y), 0.35, cos(c.y * 5.3)).normalized()}
	for k: String in ["upright", "straight", "nose"]:
		if ts.has(k):
			it[k] = true
	if ts.has("flat"):
		it["flat"] = ts["flat"]
		it["slung"] = str(ts["mesh"]) == OIL
	if how == "leash":
		it["dir"] = Vector3(dir.x, 0.0, dir.y)
		it["far"] = float(ts["far"])
		it["go"] = leash_span(o)
		it["end"] = float((it["go"] as Vector2).y)
		for mi: MeshInstance3D in node.get_children():   # 문짝 한가운데를 축으로 돈다
			mi.position = -mi.mesh.get_aabb().get_center()
			mi.material_overlay = _sheen()
		node.visible = false
	if how == "spear":
		it["go"] = delay - 0.05
		it["fly"] = 0.24
		it["dir"] = Vector3(dir.x, 0.0, dir.y)
		it["far"] = float(ts.get("far", 0.0))
		if not ts.has("far"):   # 판정 자리에 꽂힌다
			var gap := c - from
			it["go"] = delay - PIN_FLY
			it["fly"] = PIN_FLY
			it["far"] = gap.length()
			if gap.length() > 0.1:
				it["dir"] = Vector3(gap.x, 0.0, gap.y).normalized()
				it["yaw"] = -gap.angle()
	if how == "spray":
		node.add_child(_spray(it, c, dir, o, str(ts.get("tone", "earth"))))
	if ts.has("crumb"):
		it["crumbs"] = _crumbs(str(ts["crumb"]))
		it["burst"] = float(o.get("r", 1.2))
		it["end"] = maxf(float(it["end"]), delay + 0.9)
	if how == "loop":
		it["wide"] = (float(o["r0"]) + float(o["r"])) * 0.5
		it["cinch"] = delay + float(ts["cinch"]) * float(o.get("tempo", 1.0))
		it["end"] = float(it["cinch"]) + 0.6
		it["links"] = _links(node, LOOP_LINKS)
	if how == "lash":
		it["tone"] = str(ts.get("tone", "iron"))
		it["cord"] = _links(self, 80, str(it["tone"]))
		it["dir"] = Vector3(dir.x, 0.0, dir.y)
		it["far"] = float(ts["far"])
		it["sweep"] = deg_to_rad(float(ts.get("sweep", 0.0)))
		it["lay"] = bool(ts.get("lay", false))
		it["end"] = delay + (float(ts["hold"]) if bool(ts.get("lay", false)) else 0.42)
		if c.distance_to(from) > 0.6:   # 줄이 몸에서 비켜 시작하면 그 자리에서 뻗는다
			it["from"] = Vector3(c.x, 0.4, c.y)
	if bool(ts.get("cord", false)):
		it["cord"] = _links(self, 80)
	if how in ["roll", "slide", "cart"]:
		var pts: Array = [[-delay * 0.55, 0.5]] if how != "cart" else [[-delay, -7.5], [-delay * 0.35, 1.0]]   # 광차는 뒤에서 굴러와 발 앞에 선다
		if ts.has("start"):
			pts = [[-delay, float(ts["start"])], [-0.22, float(ts["start"])]]
		pts.append_array(ts["path"])
		var tempo := float(o.get("tempo", 1.0))
		var way: Array[Vector2] = []   # (예고부터 초, 앞으로 m)
		var veer: Array[float] = []
		for p: Array in pts:
			way.append(Vector2(delay + float(p[0]) * (tempo if float(p[0]) > 0.0 else 1.0), float(p[1])))
			veer.append(deg_to_rad(float(p[2])) if p.size() > 2 else 0.0)
		it["way"] = way
		it["veer"] = veer
		it["org"] = Vector3(from.x, 0.0, from.y)
		it["dir"] = Vector3(dir.x, 0.0, dir.y)
		it["end"] = way[-1].x + 0.15
		it["rad"] = float(ts.get("rad", 0.55)) * size
	if str(ts.get("mesh", "")) == FEATHER and how == "slide":
		it["dart"] = true
	if how == "topple":
		it["to"] = Vector3(from.x + dir.x * float(ts["out"]), 0.0, from.y + dir.y * float(ts["out"]))
	var mesh := str(ts.get("mesh", ""))
	var small := mesh in ["rock_dark_b", FEATHER, SHAFT, "nm_t_crysarrow"]   # 작은 돌·불씨·깃은 가는 띠, 불 없는 흙덩이는 띠 없이(흰 고깔로 보였다)
	if vfx != null and (how in ["arc", "leash", "spear"] or it.has("dart")) and not mesh in [GLASS, PAGES, "sp_blot"] and not CLOD.has(mesh) and not (mesh == "rock_dark_b" and not ts.has("glow")):   # 날아가는 뒤로 띠(g1.3.373)
		it["rib"] = vfx.ribbon_begin(tail, (0.11 if small else 0.34) * size, 0.18 if small else 0.28)
	_place(it)
	_live.append(it)
	return float(it["end"]) if bool(ts.get("hide", false)) else 0.0


## leash가 손을 떠나는 때와 돌아오는 때(예고부터 초).
static func leash_span(o: Dictionary) -> Vector2:
	var hit := maxf(float(o["delay"]), 0.05)
	return Vector2(hit - LEASH_OUT * 0.35, hit + float((o["toss"] as Dictionary)["back"]) * float(o.get("tempo", 1.0)) + LEASH_HOME * 0.5)


## 던진 이가 쓰러지거나 무력화되면 아직 닿지 않은 것은 사라진다(판정도 함께 취소되므로).
func cancel(eid: int) -> void:
	for it in _live:
		if int(it["id"]) == eid and (float(it["t"]) < float(it["hit"]) or it.has("way")):
			it["end"] = float(it["t"])


## 그물에 걸렸다: 걸음이 무거운 동안 몸을 덮는다.
func snare(on: Node3D, p: Player) -> void:
	_snared = p
	if not is_instance_valid(_snare):
		_snare = MeshInstance3D.new()
		_snare.mesh = _net_mesh()
		on.add_child(_snare)
		_snare.scale = Vector3(0.36, 1.0, 0.36)
		_snare.position.y = 0.95
	_snare.visible = true


## 젖은 자리에서 발이 무거운 동안: 발밑에서 물결이 퍼지고 물방울이 튄다. 걸음이 왜 느린지 눈에 보여야 한다.
func wade(p: Player, at: Vector3, delta: float, fx: CombatFx) -> void:
	_wade_t -= delta
	if p.mire_t <= 0.0 or _wade_t > 0.0:
		return
	_wade_t = 0.3
	fx.shock(at + Vector3(0, 0.06, 0), 0.75, 0.45, Color(0.5, 0.62, 0.66))
	vfx.sparks(at + Vector3(0, 0.1, 0), Vector3.UP, Color(0.55, 0.66, 0.7), 6, 1.8, 60.0, 0.35, 0.3, 7.0)


func _process(delta: float) -> void:
	if _snared != null and _snared.snare_t <= 0.0:
		_snared = null
		if is_instance_valid(_snare):
			_snare.visible = false
	for i in range(_live.size() - 1, -1, -1):
		var it := _live[i]
		it["t"] = float(it["t"]) + delta
		if it.has("rib") and float(it["t"]) >= (float(it["end"]) if str(it["how"]) == "leash" or it.has("dart") else minf(float(it["hit"]), float(it["end"]))):
			vfx.ribbon_end(int(it["rib"]))
			it.erase("rib")
		if float(it["t"]) >= float(it["end"]):
			(it["node"] as Node3D).queue_free()
			for k: String in ["cord", "crumbs"]:
				if it.has(k):
					(it[k] as Node3D).queue_free()
			_live.remove_at(i)
			continue
		_place(it)


func _place(it: Dictionary) -> void:
	var n := it["node"] as Node3D
	var t := float(it["t"])
	var hit := float(it["hit"])
	var size := float(it["size"])
	var to: Vector3 = it["to"]
	var left := float(it["end"]) - t
	match str(it["how"]):
		"arc":
			var wait := hit * 0.38   # 팔을 휘두르는 동안은 손에 있다
			n.visible = t >= wait
			var u := clampf((t - wait) / maxf(hit - wait, 0.01), 0.0, 1.0)
			var from: Vector3 = it["from"]
			n.position = from.lerp(to, u) + Vector3.UP * (4.0 * u * (1.0 - u) * clampf(from.distance_to(to) * 0.3, 1.0, 3.2))
			n.basis = Basis(it["axis"] as Vector3, u * 7.0).scaled(Vector3.ONE * size)
			if it.get("slung", false):   # 끼얹은 기름은 구르지 않는다. 뭉친 머리가 앞서고 꼬리가 뒤에 늘어진다
				var rise := 4.0 * (1.0 - 2.0 * u) * clampf(from.distance_to(to) * 0.3, 1.0, 3.2)
				var way := (to - from + Vector3.UP * rise).normalized()
				n.basis = (Basis(Quaternion(Vector3.RIGHT, way)) * Basis(Vector3.RIGHT, u * 2.2)).scaled(Vector3.ONE * size * lerpf(0.55, 1.0, minf(u * 3.0, 1.0)))
			if it.has("crumbs"):
				_shed(it, u, t - hit, left)
				n.visible = n.visible and u < 1.0   # 닿으면 부서진다
			if it.has("rib") and n.visible:
				vfx.ribbon_add(int(it["rib"]), n.position)
			if it.has("flat") and u >= 1.0:   # 닿은 기름은 바닥에 퍼져 남는다
				var k := minf((t - hit) / 0.18, 1.0)
				n.basis = Basis(Vector3.UP, float(it["yaw"])).scaled(Vector3(lerpf(size, float(it["flat"]), k), lerpf(size, 0.07, k), lerpf(size, float(it["flat"]), k)))
				if it.get("slung", false):
					(n.get_child(0) as MeshInstance3D).mesh = _puddle_mesh()
					var wide := lerpf(size, float(it["flat"]), sqrt(k))
					n.basis = Basis(Vector3.UP, float(it["yaw"])).scaled(Vector3(wide, lerpf(0.5, 0.12, k), wide))
				n.position.y = 0.05
			elif left < 0.3:
				n.position.y = to.y - (0.3 - left) * 2.4 * size
		"leash":   # 판정(hit) 조금 앞에서 손을 떠나 끝에서 돌다가, 판정 둘째 번에 맞춰 손으로 돌아온다
			var span: Vector2 = it["go"]
			var go := t - span.x
			var home := t - (span.y - LEASH_HOME)
			var u := 1.0 - pow(1.0 - clampf(go / LEASH_OUT, 0.0, 1.0), 2.0)
			var v := pow(clampf(home / LEASH_HOME, 0.0, 1.0), 1.6)
			n.visible = go >= 0.0 and v < 1.0
			var from: Vector3 = it["from"]
			n.position = from + (it["dir"] as Vector3) * float(it["far"]) * u * (1.0 - v)
			n.position.y = lerpf(from.y, 0.75, u * (1.0 - v))
			n.basis = (Basis(Vector3.UP, t * LEASH_SPIN) * Basis(Vector3.RIGHT, PI * 0.5 - 0.16)).scaled(Vector3.ONE * size)
			if it.has("rib") and n.visible:
				vfx.ribbon_add(int(it["rib"]), n.position)
			if it.has("cord"):
				_string(it["cord"], from, n.position + (from - n.position).limit_length(0.72 * size), n.visible)
		"loop":   # 던지는 동안 벌어져 고리 띠에 깔리고, cinch에 가운데로 조여든다
			var wait := hit * 0.5
			var u := clampf((t - wait) / maxf(hit - wait, 0.01), 0.0, 1.0)
			var shut := clampf((t - float(it["cinch"]) + 0.16) / 0.2, 0.0, 1.0)
			var from: Vector3 = it["from"]
			n.visible = t >= wait and left > 0.0
			n.scale = Vector3.ONE
			n.position = from.lerp(Vector3(to.x, 0.1, to.z), u) + Vector3.UP * (5.0 * u * (1.0 - u) + 0.8 * sin(PI * shut))
			var rad := lerpf(lerpf(0.4, float(it["wide"]), u * u), 0.42, shut * shut)
			var mm := it["links"] as MultiMeshInstance3D
			var many := clampi(roundi(TAU * rad / 0.27), 8, LOOP_LINKS)
			mm.multimesh.visible_instance_count = many
			for i in many:
				var a := TAU * float(i) / float(many) + u * 5.0
				var b := Basis(Vector3.UP, -a - PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.5 * float(i % 2))
				mm.multimesh.set_instance_transform(i, Transform3D(b, Vector3(cos(a) * rad, 0.06 * sin(a * 3.0 + t * 9.0) * (1.0 - u), sin(a) * rad)))
			if it.has("cord"):
				var near := (from - n.position) * Vector3(1, 0, 1)
				_string(it["cord"], from, n.position + near.normalized() * minf(rad, near.length()), n.visible)
		"lash":
			n.visible = false
			_whip(it, t - hit, left)
		"spray":
			_scatter(it, t - hit + 0.16, left)
		"net":
			var wait := hit * 0.45
			n.visible = t >= wait
			var u := clampf((t - wait) / maxf(hit - wait, 0.01), 0.0, 1.0)
			var from: Vector3 = it["from"]
			n.position = from.lerp(to, u) + Vector3.UP * 6.0 * u * (1.0 - u)
			var flat := smoothstep(0.85, 1.15, t / hit)   # 닿으며 늘어진 자락이 눕는다
			n.basis = Basis(Vector3.UP, u * 2.6).scaled(Vector3(lerpf(0.2, 1.0, u), lerpf(1.0, 0.08, flat), lerpf(0.2, 1.0, u)) * size)
			if left < 0.3:
				n.position.y = to.y - (0.3 - left) * 0.8
		"drop":
			var u := clampf((t - hit * 0.45) / maxf(hit * 0.55, 0.01), 0.0, 1.0)
			n.visible = u > 0.0
			n.position = to + Vector3.UP * 11.0 * (1.0 - u * u)
			n.basis = Basis(it["axis"] as Vector3, 0.0 if it.has("upright") else u * 3.0).scaled(Vector3.ONE * size)   # upright = 꼬챙이째 곧게 내리꽂힌다
			if it.has("nose"):   # 촉부터 내리꽂히고(긴 축 +x), 박힌 채 떤다
				n.basis = (Basis(Vector3.UP, float(it["yaw"])) * Basis(Vector3.BACK, -PI * 0.5 + 0.10 * (it["axis"] as Vector3).x + 0.05 * sin(t * 60.0) * exp(-6.0 * maxf(t - hit, 0.0)) * float(u >= 1.0))).scaled(Vector3.ONE * size)
			if left < 0.3:
				n.position.y = to.y - (0.3 - left) * 2.4 * size
		"grind":   # 어깨에서 내려 바닥에 누인 채 멈칫멈칫 돌린다(도르의 맷돌)
			var set_down := smoothstep(hit * 0.35, hit, t)
			n.position = (it["from"] as Vector3).lerp(to, set_down)
			var push := maxf(t - hit - 0.25, 0.0)
			n.basis = (Basis(Vector3.UP, float(it["yaw"]) - 2.4 * push - 0.3 * sin(push * 9.6)) * Basis(Vector3.RIGHT, (1.0 - set_down) * PI * 0.45)).scaled(Vector3.ONE * size)
			if left < 0.3:
				n.position.y = to.y + (0.3 - left) * 3.0
		"spear":   # 긴 축은 +x(촉 쪽), 원점은 촉
			var u := clampf((t - float(it["go"])) / float(it["fly"]), 0.0, 1.0)
			n.visible = u > 0.0
			var from: Vector3 = it["from"]
			n.position = from + (it["dir"] as Vector3) * float(it["far"]) * u
			n.position.y = lerpf(from.y, 0.1, u * u) - clampf(0.3 - left, 0.0, 0.3) * 6.0
			var ring := sin(t * 60.0) * 0.05 * exp(-6.0 * maxf(t - float(it["go"]) - float(it["fly"]), 0.0)) if u >= 1.0 else 0.0
			n.basis = (Basis(Vector3.UP, float(it["yaw"])) * Basis(Vector3.BACK, -lerpf(0.04, 0.42, u * u * u) + ring + (PI * 0.5 if it.has("upright") else 0.0))).scaled(Vector3.ONE * size)
			if it.has("rib") and u < 1.0 and n.visible:
				vfx.ribbon_add(int(it["rib"]), n.position)
		"pluck":
			var home := clampf((t - hit) / maxf(float(it["end"]) - hit, 0.01), 0.0, 1.0)
			var from: Vector3 = it["from"]
			var shake := smoothstep(hit * 0.55, hit, t) * (1.0 - home)
			var tail := (from - to).normalized()
			n.position = (to + Vector3.UP * 0.15).lerp(from, home * home)
			n.basis = Basis(Quaternion(Vector3.UP, (Vector3.UP * 1.6 + Vector3(tail.x, 0.0, tail.z)).normalized().lerp(tail, home).normalized()))
			n.basis = (Basis(Vector3.RIGHT, sin(t * 70.0) * 0.12 * shake) * n.basis).scaled(Vector3.ONE * size)
		"topple":
			var up := smoothstep(0.0, minf(0.3, hit * 0.4), t)   # 땅에서 밀려 올라와 선다
			var fall := clampf((t - hit * 0.62) / maxf(hit * 0.38, 0.01), 0.0, 1.0)
			var tilt := PI * 0.5 * fall * fall * fall
			n.position = to + Vector3.UP * ((up - 1.0) * 3.0 * size - clampf(0.3 - left, 0.0, 0.3) * 2.0)
			n.basis = (Basis(Vector3.UP, float(it["yaw"]) + PI * 0.5) * Basis(Vector3.RIGHT, tilt - 0.05 * sin(minf(t / hit, 1.0) * 9.0) * (1.0 - fall))).scaled(Vector3.ONE * size)
		"rise":
			var u := clampf((t - hit + 0.12) / 0.16, 0.0, 1.0) * clampf(left / 0.35, 0.0, 1.0)
			n.visible = u > 0.0
			n.position = Vector3(to.x, (u - 1.0) * 1.3 * size, to.z)
			if it.has("straight"):   # 판정 줄을 따라 곧게 솟는 것(사슬 담)
				n.basis = Basis(Vector3.UP, float(it["yaw"])).scaled(Vector3.ONE * size)
				return
			var ax: Vector3 = it["axis"]
			n.basis = (Basis(Vector3.UP, float(it["yaw"]) + PI * 0.5 + ax.x * 0.3) * Basis(Vector3.RIGHT, ax.z * 0.16)).scaled(Vector3.ONE * size)
		_:
			var way: Array[Vector2] = it["way"]
			var veer: Array[float] = it["veer"]
			n.visible = t >= way[0].x
			var d := way[-1].y
			var bend := veer[-1]
			for k in way.size() - 1:
				if t < way[k + 1].x:
					var u := clampf((t - way[k].x) / maxf(way[k + 1].x - way[k].x, 0.01), 0.0, 1.0)
					d = lerpf(way[k].y, way[k + 1].y, u)
					bend = lerpf(veer[k], veer[k + 1], u)
					break
			var roll := str(it["how"]) == "roll"
			var cart := str(it["how"]) == "cart"
			n.position = (it["org"] as Vector3) + (it["dir"] as Vector3).rotated(Vector3.UP, -bend) * d + Vector3.UP * (float(it["rad"]) if roll else 0.0 if cart else 0.35)
			var yaw := Basis(Vector3.UP, float(it["yaw"]) - bend)
			if roll:   # 원판을 세워(축 = 옆) 간 거리만큼 굴린다
				n.basis = (yaw * Basis(Vector3.BACK, -d / float(it["rad"])) * Basis(Vector3.RIGHT, PI * 0.5)).scaled(Vector3.ONE * size)
			elif cart:   # 바퀴로 구르는 광차: 덜컹거리며 곧게, 끝에서 옆으로 넘어진다
				var tip := clampf(1.0 - left / 0.75, 0.0, 1.0)
				n.position.y += 0.05 * absf(sin(d * 3.1))
				n.basis = (yaw * Basis(Vector3.RIGHT, 0.04 * sin(d * 4.3) + 1.35 * tip * tip)).scaled(Vector3.ONE * size)
			elif it.has("dart"):   # 깃은 끝을 앞으로 두고 살처럼 난다
				n.position.y = 0.7
				if it.has("rib") and n.visible:
					vfx.ribbon_add(int(it["rib"]), n.position)
				n.basis = (yaw * Basis(Vector3.RIGHT, t * 14.0) * Basis(Vector3.BACK, -PI * 0.5)).scaled(Vector3.ONE * size)
			elif it.has("straight"):   # 긴 것(관)은 돌지 않고 머리를 앞으로 둔 채 미끄러진다
				n.basis = (yaw * Basis(Vector3.BACK, -PI * 0.5) * Basis(Vector3.UP, 0.05 * sin(d * 3.0))).scaled(Vector3.ONE * size)
			else:
				n.basis = (yaw * Basis(Vector3.UP, t * 9.0)).scaled(Vector3.ONE * size)


## 사슬 고리 묶음 하나(그리기 1번).
static func _links(on: Node3D, many: int, tone := "iron") -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _strand_mesh(tone)
	mm.instance_count = many
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if tone == "iron":
		mi.material_override = _chain_mat()
	mi.set_meta(&"step", {"iron": 0.36, "spring": 0.16}.get(tone, 0.17))
	mi.custom_aabb = WORLD_BOX
	on.add_child(mi)
	return mi


## 후려치는 사슬의 쇠: 몸에 감긴 쇠와 같은 빛이면 어두운 땅에서 실처럼 보였다(g1.3.869).
static func _chain_mat() -> StandardMaterial3D:
	if not _made.has("chain_mat"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.74, 0.71, 0.67)
		m.metallic = 0.45
		m.roughness = 0.42
		_made["chain_mat"] = m
	return _made["chain_mat"]


## 손에서 던진 것까지 이어진 사슬: 가운데가 조금 처진다.
static func _string(mi: MultiMeshInstance3D, a: Vector3, b: Vector3, on: bool) -> void:
	var span := a.distance_to(b)
	mi.visible = on and span > 0.3
	if not mi.visible:
		return
	var many := clampi(ceili(span / 0.2), 2, mi.multimesh.instance_count)
	mi.multimesh.visible_instance_count = many
	var way := Basis(Quaternion(Vector3.RIGHT, (b - a).normalized()))
	for i in many:
		var u := (float(i) + 0.5) / float(many)
		mi.multimesh.set_instance_transform(i, Transform3D(way * Basis(Vector3.RIGHT, PI * 0.5 * float(i % 2)), a.lerp(b, u) + Vector3.DOWN * minf(span * 0.05, 0.35) * sin(u * PI)))


## 줄 한 마디: 쇠사슬 고리 · 밧줄 · 불붙은 심지 · 태엽 쇠띠 · 혀. 긴 쪽이 +X.
static func _strand_mesh(tone: String) -> Mesh:
	if tone == "iron":
		return BossChain._link_mesh()
	var key := "strand_" + tone
	if _made.has(key):
		return _made[key]
	if tone in ["rope", "wick"]:
		_made[key] = _twist_mesh(tone)
		return _made[key]
	var mat := ShaderMaterial.new()
	var st := SurfaceTool.new()
	if tone == "spring":
		# 감겨 있던 넓적한 쇠띠. 가는 고리를 줄줄이 꿰었더니 풀밭 위에서 전혀 안 보였다(g1.3.868)
		var band := BoxMesh.new()
		band.size = Vector3(0.20, 0.035, 0.30)
		st.append_from(band, 0, Transform3D.IDENTITY)
	else:
		mat.shader = preload("res://src/view/shaders/tongue.gdshader")
		mat.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
		var rod := CapsuleMesh.new()
		rod.radius = 0.12
		rod.height = 0.62   # 길게 겹쳐 구슬 꿴 호스처럼 마디지지 않게
		rod.radial_segments = 14
		rod.rings = 3
		st.append_from(rod, 0, Transform3D(Basis(Vector3.BACK, PI * 0.5).scaled(Vector3(1.0, 0.6, 1.0)), Vector3.ZERO))
	st.set_material(RelicLook.material("abbey_alloy") if tone == "spring" else mat)
	_made[key] = st.commit()
	return _made[key]


## 세 가닥으로 꼰 줄 한 마디. 한 마디에 120도를 감아 마디끼리 가닥이 그대로 이어진다.
static func _twist_mesh(tone: String) -> ArrayMesh:
	var wick := tone == "wick"
	var fat := 0.052 if wick else 0.06
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var point := func(k: int, i: int, j: int) -> void:
		var turn := TAU / 3.0 * (float(k) + float(i) / 4.0)
		var way := TAU * float(j) / 6.0 + turn
		var core := Vector3(0.0, cos(turn), sin(turn))
		var out := Vector3(0.0, cos(way), sin(way))
		st.set_normal(out)
		st.set_color(Color(clampf(0.5 + 0.5 * out.dot(core), 0.0, 1.0), 0.0, 0.0))
		st.add_vertex(Vector3(0.19 * (float(i) / 4.0 - 0.5), 0.0, 0.0) + (core * 0.85 + out) * fat)
	for k in 3:
		for i in 4:
			for j in 6:
				for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					point.call(k, i + q.x, j + q.y)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/view/shaders/cord.gdshader")
	mat.set_shader_parameter("tint", Color(0.27, 0.24, 0.21) if wick else Color(0.62, 0.54, 0.41))
	mat.set_shader_parameter("ember", 1.6 if wick else 0.0)
	st.set_material(mat)
	return st.commit()


## 후려치는 줄. since = 판정부터 지난 초.
func _whip(it: Dictionary, since: float, left: float) -> void:
	var mi := it["cord"] as MultiMeshInstance3D
	var out := clampf((since + LASH_OUT) / LASH_OUT, 0.0, 1.0)
	var lay := bool(it["lay"])
	var home := 0.0 if lay else clampf((since - 0.14) / 0.28, 0.0, 1.0)
	var span := float(it["far"]) * sin(out * PI * 0.5) * (1.0 - home * home)
	mi.visible = span > 0.3
	if not mi.visible:
		return
	var sweep := float(it["sweep"])
	var turn := lerpf(-0.5, 0.5, smoothstep(-LASH_OUT, 0.14, since)) * sweep
	var from: Vector3 = it["from"]
	var dir: Vector3 = it["dir"]
	var side := Vector3(-dir.z, 0.0, dir.x)
	var wave := exp(-9.0 * maxf(since, 0.0))
	var point := func(u: float) -> Vector3:   # 끝으로 갈수록 뒤처져 휜다
		var way := dir.rotated(Vector3.UP, -(turn - 0.55 * signf(sweep) * u * (1.0 - out * 0.5) if sweep != 0.0 else 0.0))
		# 곧게 뻗은 줄은 몸 앞에서 바로 내려와 땅의 길을 훑는다(높이 뜨면 화면에서 길을 벗어나 보인다)
		var y := lerpf(from.y, 0.14 if lay else 0.55 if sweep != 0.0 else 0.18, minf(u * (1.5 if sweep != 0.0 else 3.4), 1.0))
		return from * Vector3(1, 0, 1) + way * span * u + Vector3.UP * (y + (0.5 if sweep != 0.0 else 0.22) * wave * u * (0.5 + 0.5 * sin(u * 11.0 - since * 26.0)) - clampf(0.35 - left, 0.0, 0.35) * float(lay)) + side * 0.16 * sin(u * span * 1.5 + from.x) * u
	var many := clampi(ceili(span / float(mi.get_meta(&"step"))), 2, mi.multimesh.instance_count)
	mi.multimesh.visible_instance_count = many
	var a: Vector3 = point.call(0.0)
	var band := str(it["tone"]) == "spring"
	var plait := str(it["tone"]) in ["rope", "wick"]   # 꼰 줄은 마디를 돌리면 가닥이 끊긴다
	var tongue := str(it["tone"]) == "tongue"
	var thick := 1.8 if str(it["tone"]) == "iron" else 1.0
	for i in many:
		var fat := Vector3.ONE * thick
		if tongue:   # 뿌리는 두툼하고 끝으로 갈수록 가늘다
			fat = Vector3.ONE * lerpf(1.35, 0.5, float(i) / float(many))
		var b: Vector3 = point.call(float(i + 1) / float(many))
		var way := Basis(Quaternion(Vector3.RIGHT, (b - a).normalized())) if a.distance_to(b) > 0.01 else Basis.IDENTITY
		mi.multimesh.set_instance_transform(i, Transform3D(way * Basis(Vector3.RIGHT, 0.5 * sin(float(i) * 0.22 - since * 9.0) if band else 0.0 if plait or tongue else PI * 0.5 * float(i % 2)).scaled(fat), (a + b) * 0.5))
		a = b


## 한 삽에 담긴 덩이들이 떨어질 자리를 부채꼴 안에 고른다.
static func _spray(it: Dictionary, c: Vector2, dir: Vector2, o: Dictionary, tone: String) -> MultiMeshInstance3D:
	var lump: Mesh
	if tone == "glass":   # 모난 조각
		var chip := PrismMesh.new()
		chip.size = Vector3(0.12, 0.26, 0.03)
		chip.material = _dirt(tone)
		lump = chip
	elif tone == "ember":
		var coal := SphereMesh.new()
		coal.radius = 0.09
		coal.height = 0.13
		coal.radial_segments = 6
		coal.rings = 3
		coal.material = _ember_mat(0.4)
		lump = coal
	else:
		lump = _lump(tone)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = lump
	mm.instance_count = CLODS
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(c)
	var spots: Array[Vector4] = []   # 떨어질 자리 xz, 크기, 늦게 떠나는 초
	for i in CLODS:
		var round_spot := str(o["shape"]) == "circle"
		var half := PI if round_spot else deg_to_rad(float(o["angle"])) * 0.46
		var way := dir.rotated(half * rng.randf_range(-1.0, 1.0)) * float(o["r"] if round_spot else o["length"]) * sqrt(rng.randf_range(0.0 if round_spot else 0.08, 0.96))
		spots.append(Vector4(c.x + way.x, c.y + way.y, rng.randf_range(0.5, 1.9), rng.randf_range(0.0, 0.1)))
	it["spots"] = spots
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = WORLD_BOX
	it["clods"] = mi
	return mi


func _scatter(it: Dictionary, since: float, left: float) -> void:
	var n := it["node"] as Node3D
	n.visible = since > 0.0
	n.transform = Transform3D.IDENTITY
	var from: Vector3 = it["from"]
	var spots: Array[Vector4] = it["spots"]
	var mm := (it["clods"] as MultiMeshInstance3D).multimesh
	for i in spots.size():
		var s := spots[i]
		var u := clampf((since - s.w) / 0.32, 0.0, 1.0)
		var at := from.lerp(Vector3(s.x, 0.05, s.y), u) + Vector3.UP * (2.6 * u * (1.0 - u) - clampf(0.4 - left, 0.0, 0.4) * 0.5)
		var b := Basis(Vector3(sin(float(i)), 0.4, cos(float(i))).normalized(), u * 9.0 + float(i))
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3(1.0 + 0.4 * sin(float(i) * 2.1), 0.62, 0.8 + 0.35 * cos(float(i) * 1.7)) * s.z * float(u > 0.0)), at))


func _crumbs(tone: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _lump(tone)
	mm.instance_count = CRUMBS
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = WORLD_BOX
	mi.top_level = true
	add_child(mi)
	return mi


## 나는 동안(u 0~1)은 덩이 뒤로 처지며 떨어지고, 닿으면 판정 자리 안으로 튀어 박힌다.
func _shed(it: Dictionary, u: float, since: float, left: float) -> void:
	var mm := (it["crumbs"] as MultiMeshInstance3D).multimesh
	var from: Vector3 = it["from"]
	var to: Vector3 = it["to"]
	var high := 4.0 * clampf(from.distance_to(to) * 0.3, 1.0, 3.2)
	var pop := clampf(since / 0.34, 0.0, 1.0)
	for i in CRUMBS:
		var a := fposmod(sin(float(i) * 12.99 + to.x) * 4375.85, 1.0) * TAU
		var k := fposmod(sin(float(i) * 78.23 + to.z) * 4375.85, 1.0)
		var big := 0.6 + 1.3 * k
		var at := Vector3.ZERO
		if since < 0.0:
			var v := u - 0.02 - 0.16 * k
			big *= float(v > 0.0) * (1.0 - 0.5 * k)
			at = from.lerp(to, v) + Vector3(cos(a), 0.0, sin(a)) * 0.22 * float(it["size"]) + Vector3.UP * (high * v * (1.0 - v) - 1.6 * k * k * u)
		else:
			at = to + Vector3(cos(a), 0.0, sin(a)) * float(it["burst"]) * sqrt(0.06 + 0.9 * k) * (1.0 - pow(1.0 - pop, 2.0))
			at.y = 0.04 + (3.2 + 2.4 * sin(a * 3.0)) * pop * (1.0 - pop) - clampf(0.3 - left, 0.0, 0.3) * 0.6
		var b := Basis(Vector3(sin(a), 0.4, cos(a)).normalized(), (u + pop) * 8.0 + a)
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3(1.1, 0.75, 0.9) * maxf(big, 0.001)), at))


## 모난 흙덩이 하나(면마다 빛을 따로 받는다).
static func _lump(tone: String) -> ArrayMesh:
	var key := "lump_" + tone
	if not _made.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add_lump(st, Vector3.ZERO, 0.085, 5.0)
		var mesh := ArrayMesh.new()
		st.generate_normals()
		st.set_material(_dirt(tone))
		st.commit(mesh)
		_made[key] = mesh
	return _made[key]


static func _dirt(tone: String) -> Material:
	if tone == "glass":
		var shard := StandardMaterial3D.new()
		shard.albedo_color = TONES[tone]
		shard.roughness = 0.12
		return shard
	if not _soil.has(tone):
		var mat := ShaderMaterial.new()
		mat.shader = SOIL
		mat.set_shader_parameter(&"noise_tex", BossFx.BREATH_NOISE)
		mat.set_shader_parameter(&"tone", TONES[tone])
		mat.set_shader_parameter(&"rough", 0.5 if tone == "mud" else 1.0)
		_soil[tone] = mat
	return _soil[tone]


static func _add_lump(st: SurfaceTool, c: Vector3, rad: float, seed_at: float) -> void:
	var ball := SphereMesh.new()
	ball.radius = rad
	ball.height = rad * 2.0
	ball.radial_segments = 7
	ball.rings = 4
	var arr := ball.get_mesh_arrays()
	var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i: int in arr[Mesh.ARRAY_INDEX] as PackedInt32Array:
		var p := pts[i]
		var q := p / rad
		st.set_smooth_group(-1)
		st.add_vertex(c + p * (1.0 + 0.26 * sin(q.x * 3.1 + seed_at) * cos(q.z * 2.7 + seed_at * 1.7) + 0.18 * sin(q.y * 4.3 + seed_at * 0.6)))


## 빠르게 도는 쇠가 받는 빛(어두운 바닥 위에서 날아가는 문짝이 묻히지 않게).
static func _sheen() -> StandardMaterial3D:
	if not _embers.has(-1.0):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = Color(1.0, 0.56, 0.22, 0.02 if Graphics.is_forward_plus() else 0.06)   # 어두운 방에서 윤곽만 뜨게. 고급 그리기는 빛을 더한 뒤 밝기를 옮겨 0.09면 납작한 주황 판이 됐다(g1.3.562)
		_embers[-1.0] = mat
	return _embers[-1.0]


## 던진 것의 빛: 숫자 = 달군 정도, 빛깔 셋 = 결정.
static func glow_mat(v: Variant) -> ShaderMaterial:
	if v is not Array:
		return _ember_mat(float(v))
	if not _embers.has(v):   # 빛깔 셋 = 스스로 빛나는 결정(사슴의 뿔). 숫자로 읽다가 멈춰 던진 결정이 안 보였다(g1.3.963)
		var a: Array = v
		var m := ShaderMaterial.new()
		m.shader = CharacterModel.CRYSTAL_SHADER
		m.set_shader_parameter(&"noise_tex", CharacterModel.CRYSTAL_NOISE)
		m.set_shader_parameter(&"glow", Color(float(a[0]), float(a[1]), float(a[2])))
		m.set_shader_parameter(&"energy", 1.2)
		_embers[v] = m
	return _embers[v]


## 달군 정도. 결정처럼 빛깔만 있는 것은 불이 아니니 0.
static func heat(ts: Dictionary) -> float:
	var v: Variant = ts.get("glow", 0.0)
	return 0.0 if v is Array else float(v)


## 달아오른 재·불씨 덩이
static func _ember_mat(k: float) -> ShaderMaterial:
	if not _embers.has(k):   # 검게 식은 껍질 틈으로 속불이 샌다. 고르게 빛나면 주홍 색종이가 날아다녔다(g1.3.962)
		_embers[k] = CharacterModel.vein_mat(Color(1.0, 0.50, 0.14), Color(0.30, 0.055, 0.008), 0.8 + k, 2.6)
	return _embers[k]


## 코드로 빚은 작은 물건들(g1.3.842).
static func _make(what: String) -> ArrayMesh:
	if _made.has(what):
		return _made[what]
	var mesh := ArrayMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 842
	var st := SurfaceTool.new()
	match what:
		SHAFT:
			var bare := _arrow_mesh()
			var lay := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.1, 0.0, 0.0))   # 깃(+Y)이 뒤(−X)로
			for i in bare.get_surface_count():
				st = SurfaceTool.new()
				st.append_from(bare, i, lay)
				st.set_material(bare.surface_get_material(i))
				st.commit(mesh)
			var head := CylinderMesh.new()
			head.top_radius = 0.0
			head.bottom_radius = 0.055
			head.height = 0.2
			head.radial_segments = 4
			head.rings = 1
			st = SurfaceTool.new()
			st.append_from(head, 0, Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-0.05, 0.0, 0.0)))
			st.set_material(RelicLook.material("iron_dark"))
			st.commit(mesh)
		NOOSE:
			var link := BossChain._link_mesh()
			for i in 17:
				var a := TAU * float(i) / 17.0
				st.append_from(link, 0, Transform3D(Basis(Vector3.BACK, a + PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.5 * float(i % 2)), Vector3(cos(a), sin(a), 0.0) * 0.72))
			st.set_material(CharacterModel._gk_mat("gk_iron"))
			st.commit(mesh)
		GLASS:
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in 15:   # 세모꼴로 깨진 조각. 저마다 기울어 빛을 다르게 받는다
				var at := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).limit_length(0.9) + Vector3.UP * rng.randf_range(0.1, 0.9)
				var b := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.0, TAU), rng.randf_range(-0.6, 0.6)))
				var long := rng.randf_range(0.2, 0.46)
				st.set_normal(b.y)
				var tri: Array[Vector3] = [Vector3(-long, 0, 0), Vector3(long * 0.5, 0, long * rng.randf_range(0.3, 0.6)), Vector3(long * 0.8, 0, -long * 0.35)]
				for k in 3:
					st.set_uv2([Vector2(1, 0), Vector2(0, 1), Vector2.ZERO][k])
					st.add_vertex(at + b * tri[k])
			st.set_material(glass_mat(1.0, 0.34))
			st.commit(mesh)
		"clod", "clod_mud", "clod_salt":   # 엉겨 붙은 덩이 여럿. 파낸 흙에는 풀뿌리가 매달린다
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			_add_lump(st, Vector3.ZERO, 0.24, 1.0)
			for i in 7:
				var way := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.8, 0.8), rng.randf_range(-1.0, 1.0)).normalized()
				_add_lump(st, way * 0.22, rng.randf_range(0.08, 0.16), float(i) * 1.9)
			st.generate_normals()
			st.set_material(_dirt(str(CLOD[what])))
			st.commit(mesh)
			if what == "clod":
				var root := StandardMaterial3D.new()
				root.albedo_color = Color(0.46, 0.40, 0.27)
				root.roughness = 1.0
				root.cull_mode = BaseMaterial3D.CULL_DISABLED
				st = SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				for i in 7:
					var way := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.4, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
					var side := way.cross(Vector3(0.3, 0.2, 0.9)).normalized() * 0.030
					for q: Vector3 in [way * 0.2 - side, way * 0.2 + side, way * rng.randf_range(0.36, 0.50) + side * 7.0]:
						st.add_vertex(q)
				st.generate_normals()
				st.set_material(root)
				st.commit(mesh)
		PAGES:
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in 6:   # 앞뒤로 흩어져 저마다 휘어 난다
				var b := Basis.from_euler(Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.8, 0.8), rng.randf_range(-0.4, 0.4)))
				var at := Vector3(-0.62 * float(i), rng.randf_range(-0.2, 0.3), rng.randf_range(-0.3, 0.3))
				for k in 3:
					var x0 := 0.17 * float(k) - 0.26
					var y0 := 0.09 * sin(float(k) * 1.4)
					var y1 := 0.09 * sin(float(k + 1) * 1.4)
					var q: Array[Vector3] = [Vector3(x0, y0, -0.18), Vector3(x0 + 0.17, y1, -0.18), Vector3(x0 + 0.17, y1, 0.18), Vector3(x0, y0, 0.18)]
					for face: Array in [[1.0, [0, 1, 2, 0, 2, 3]], [-1.0, [0, 2, 1, 0, 3, 2]]]:   # 앞뒤 두 면
						st.set_normal(b * Vector3(y0 - y1, 0.17, 0.0).normalized() * float(face[0]))
						for v: int in face[1]:
							st.add_vertex(at + b * q[v])
			st.set_material(RelicLook.material("parchment"))
			st.commit(mesh)
	_made[what] = mesh
	return mesh


## 유리병: 쇠 마개 둘 사이의 얇은 유리와 그 안에 찬 룬(등에 진 항아리에 담긴 것과 같은 빛깔). 게임 거리에서 읽히게 팔뚝만 하다.
static func _vial_mesh() -> ArrayMesh:
	if _vial == null:
		_vial = ArrayMesh.new()
		var sap := ShaderMaterial.new()   # 등에 진 유리통에 담긴 것과 같은 물
		sap.shader = preload("res://src/view/shaders/sap_tank.gdshader")
		sap.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
		var glass := glass_mat(0.0, 0.05)
		var iron := RelicLook.material("abbey_alloy")
		for part: Array in [[0.075, 0.3, -0.03, sap], [0.095, 0.4, 0.0, glass], [0.105, 0.07, 0.23, iron], [0.105, 0.07, -0.23, iron]]:
			var c := CylinderMesh.new()
			c.top_radius = part[0]
			c.bottom_radius = part[0]
			c.height = part[1]
			c.radial_segments = 10
			c.rings = 1
			var st := SurfaceTool.new()
			st.append_from(c, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, part[2], 0.0)))
			st.set_material(part[3])
			st.commit(_vial)
	return _vial


## 땅에 꽂힌 화살: 촉이 원점, 깃이 +Y. 게임 거리에서 읽히게 굵고, 깃은 바랜 흰빛.
## 튄 기름 한 줌: 길게 늘어난 덩이와 떨어져 나온 방울 넷.
static func _oil_mesh() -> ArrayMesh:
	if _oil == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.040, 0.026, 0.014)
		m.roughness = 0.26
		m.metallic_specular = 0.6
		m.emission_enabled = true   # 어두운 홀에서도 호박빛이 비친다
		m.emission = Color(0.055, 0.026, 0.008)
		m.normal_enabled = true
		m.normal_texture = load("res://assets/textures/cliff_rock_nor.jpg")
		m.normal_scale = 0.45
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 1.6
		# 끼얹은 기름: 앞은 뭉쳐 넘실대고 뒤로 갈래지어 늘어진다. 매끈한 공 다섯이던 때는 초콜릿 알이었다(g1.3.973)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for tail: Array in [[0.0, 0.0, 0.30, 1.55, 0.0], [0.10, 0.16, 0.13, 1.25, 1.7], [-0.08, -0.20, 0.11, 1.45, 3.1], [0.20, -0.06, 0.08, 1.00, 4.6]]:
			var rows := 22
			var cols := 12
			var at := func(row: int, col: int) -> Vector3:
				var f := float(row) / rows
				var ph := TAU * float(col % cols) / cols
				var fat := float(tail[2]) * sqrt(maxf(sin(PI * pow(f, 0.55)), 0.0)) * (1.0 - 0.45 * f)
				fat *= 1.0 + 0.30 * sin(f * 17.0 + float(tail[4])) * f + 0.20 * sin(ph * 2.0 + f * 9.0 + float(tail[4])) + 0.10 * sin(ph * 3.0 - f * 14.0)
				var mid := Vector3(0.55 - float(tail[3]) * f, float(tail[0]) * (0.4 + 1.4 * f) + 0.10 * sin(f * 6.0 + float(tail[4])) - 0.12 * f * f, float(tail[1]) * (0.5 + 1.5 * f) + 0.09 * sin(f * 5.0 + 2.0 * float(tail[4])))
				return mid + Vector3(0.0, cos(ph), sin(ph)) * fat
			for row in rows:
				for col in cols:
					var q: Array[Vector3] = [at.call(row, col), at.call(row, col + 1), at.call(row + 1, col + 1), at.call(row + 1, col)]
					for k: int in [0, 1, 2, 0, 2, 3]:
						st.add_vertex(q[k])
		st.index()
		st.generate_normals()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		st.set_material(m)
		_oil = st.commit()
	return _oil


## 바닥에 퍼진 기름(지름 1): 가장자리가 들쭉날쭉하고 가운데가 옅게 부푼다.
static func _puddle_mesh() -> ArrayMesh:
	if _puddle == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const RINGS := 6
		const COLS := 48
		var at := func(ring: int, col: int) -> Vector3:
			var ph := TAU * float(col % COLS) / COLS
			var f := float(ring) / RINGS
			var edge := 0.42 + 0.05 * sin(ph * 3.0 + 0.8) + 0.035 * sin(ph * 5.0 + 2.1) + 0.010 * sin(ph * 11.0)
			var swell := (1.0 - f * f) * (0.7 + 0.3 * sin(ph * 2.0 + f * 7.0) * f)
			return Vector3(cos(ph) * edge * f, swell, sin(ph) * edge * f)
		for ring in RINGS:
			for col in COLS:
				var q: Array[Vector3] = [at.call(ring, col), at.call(ring, col + 1), at.call(ring + 1, col + 1), at.call(ring + 1, col)]
				for k: int in ([0, 3, 2] if ring == 0 else [0, 2, 1, 0, 3, 2]):
					st.add_vertex(q[k])
		st.index()
		st.generate_normals()
		var m := _oil_mesh().surface_get_material(0).duplicate() as StandardMaterial3D
		m.albedo_color = Color(0.070, 0.044, 0.022)
		m.roughness = 0.24
		m.normal_scale = 0.5
		m.uv1_scale = Vector3.ONE * 0.42
		m.uv1_world_triplanar = true
		m.emission = Color(0.030, 0.015, 0.006)
		m.cull_mode = BaseMaterial3D.CULL_BACK
		st.set_material(m)
		_puddle = st.commit()
	return _puddle


## 깃털 한 장: 깃대에서 양쪽이 조금 접히고 bow만큼 휜다. 밑동이 원점, 끝이 +Y.
static func add_plume(st: SurfaceTool, place: Transform3D, long: float, half: float, bow: float) -> void:
	const STEPS := 5
	for i in STEPS:
		for s: float in [-1.0, 1.0]:
			var q: Array[Vector3] = []
			var uv: Array[Vector2] = []
			for v: float in [float(i) / STEPS, float(i + 1) / STEPS]:
				var bend := bow * long * v * v
				q.append(Vector3(0.0, v * long, bend))
				q.append(Vector3(half * s, v * long, bend + half * 0.3))
				uv.append(Vector2(0.5, v))
				uv.append(Vector2(0.5 + 0.5 * s, v))
			var out := (q[1] - q[0]).cross(q[2] - q[0]).normalized() * s
			for k: int in ([0, 2, 1, 1, 2, 3] if s > 0.0 else [0, 1, 2, 1, 3, 2]):
				st.set_normal(place.basis * out)
				st.set_uv(uv[k])
				st.add_vertex(place * q[k])


static func glass_mat(edge: float, body: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/view/shaders/shard_glass.gdshader")
	m.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
	m.set_shader_parameter(&"edge", edge)
	m.set_shader_parameter(&"body", body)
	return m


static func plume_mat(tone: Color, tip: Color, bare: float, barbs: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/view/shaders/plume.gdshader")
	m.set_shader_parameter(&"tone", tone)
	m.set_shader_parameter(&"tip", tip)
	m.set_shader_parameter(&"bare", bare)
	m.set_shader_parameter(&"barbs", barbs)
	return m


static func _arrow_mesh() -> ArrayMesh:
	if _arrow == null:
		_arrow = ArrayMesh.new()
		var st := SurfaceTool.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.022
		c.bottom_radius = 0.022
		c.height = 0.95
		c.radial_segments = 6
		c.rings = 1
		st.append_from(c, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.47, 0.0)))
		st.set_material(RelicLook.material("ruin_wood"))
		st.commit(_arrow)
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 3:   # 밑동이 촉 쪽, 끝이 시위 쪽
			add_plume(st, Transform3D(Basis(Vector3.UP, PI * float(k) / 3.0), Vector3(0.0, 0.64, 0.0)), 0.36, 0.085, 0.0)
		st.set_material(plume_mat(Color(0.52, 0.48, 0.40), Color(0.25, 0.21, 0.18), 0.0, 20.0))
		st.commit(_arrow)
	return _arrow


## 던지는 그물: 가운데가 봉긋한 둥근 그물(반지름 1.5m). 바큇살 열둘과 고리 넷의 가는 줄, 끝에는 납추.
static func _net_mesh() -> ArrayMesh:
	if _net != null:
		return _net
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 마름모 눈의 그물: 던져진 천처럼 주름지고 눈마다 조금씩 늘어났으며, 가장자리에 돌추가 달렸다. 굵은 살 열둘이 모이던 때는 우산살이었다(g1.3.973)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	const GAP := 0.21
	const HALF := 10
	var spots := {}
	for u in range(-HALF, HALF + 1):
		for v in range(-HALF, HALF + 1):
			var flat := Vector2(u + v, u - v) * GAP * 0.7071 + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.035
			var r := flat.length()
			if r > 1.56:
				continue
			var fold := sin(flat.angle() * 5.0 + 0.6) * 0.16 + sin(flat.angle() * 3.0 + 2.0) * 0.10
			flat *= 1.0 - 0.10 * absf(sin(flat.angle() * 2.5 + 0.3)) * r
			spots[Vector2i(u, v)] = Vector3(flat.x, 0.55 - 0.40 * r * r + fold * r, flat.y)
	var cord := func(a: Vector3, b: Vector3, w: float) -> void:
		var side := (b - a).cross(Vector3.UP).normalized() * w
		for q: Array in [[side, Vector3.UP], [Vector3.UP * w, side.normalized()]]:
			var o: Vector3 = q[0]
			for v: Vector3 in [a - o, a + o, b + o, a - o, b + o, b - o]:
				st.set_normal(q[1])
				st.set_color(Color(1.0 if v == a + o or v == b + o else 0.12, 0.0, 0.0))   # 줄의 등과 골
				st.add_vertex(v)
	for key: Vector2i in spots:
		var p: Vector3 = spots[key]
		var near := 0
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
			if not spots.has(key + step):
				continue
			near += 1
			if step.x + step.y > 0 and rng.randf() > 0.04:   # 몇 눈은 끊어졌다
				cord.call(p, spots[key + step], 0.016)
		cord.call(p - Vector3(0.022, 0, 0.010), p + Vector3(0.022, 0, 0.010), 0.022)      # 매듭
		if near < 4:
			cord.call(p, p - Vector3(0.0, 0.10, 0.0), 0.012)
			cord.call(p - Vector3(0.0, 0.10, 0.0), p - Vector3(rng.randf_range(-0.01, 0.01), 0.19, 0.0), 0.036)   # 돌추
	var mat := ShaderMaterial.new()   # 고른 갈색 띠가 아니라 닳고 때 탄 삼줄(g1.3.973)
	mat.shader = preload("res://src/view/shaders/cord.gdshader")
	mat.set_shader_parameter(&"tint", Color(0.62, 0.55, 0.43))
	st.set_material(mat)
	_net = st.commit()
	return _net


## 다른 이펙트가 같은 물건을 세울 때(ReachFx 문짝 줄).
func meshes(what: String) -> Array[Mesh]:
	return _meshes(what)


func _meshes(what: String) -> Array[Mesh]:
	if what in ["il_chunk", "il_spike"]:   # 얼음 군주가 뜯어 던지고 솟게 하는 얼음
		if not _gk.has(what):
			var lump := (load("res://assets/env/%s.glb" % what) as PackedScene).instantiate()
			var one: Array[Mesh] = [(lump.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate() as Mesh]
			one[0].surface_set_material(0, CharacterModel.rime_mat())
			lump.free()
			_gk[what] = one
		return _gk[what]
	if what == "bg_name":   # 바르곤의 이름돌: 이름만 옅게 비친다
		if not _gk.has(what):
			var slab := (load("res://assets/env/bg_name.glb") as PackedScene).instantiate()
			var cut: Array[Mesh] = [(slab.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate() as Mesh]
			var stone := RelicLook.painted(Color(0.92, 1.0, 0.90), 1.5)   # 등불보다 높이 떠 있는 동안 새까맣게 보이지 않게
			for k in cut[0].get_surface_count():
				var tag := cut[0].surface_get_material(k).resource_name
				cut[0].surface_set_material(k, CharacterModel.groove_mat(tag) if tag.begins_with("foe_glow") else stone)
			slab.free()
			_gk[what] = cut
		return _gk[what]
	if what in ["le_cage", "cp_ingot", "cp_melt"]:   # 등불을 삼키는 자가 게워 던지는 등 · 깨어난 거상이 던지는 쇳덩이와 쇳물
		if not _gk.has(what):
			var got: Array[Mesh] = []
			var lamp := (load("res://assets/env/%s.glb" % what) as PackedScene).instantiate()
			for c: Node in lamp.find_children("*", "MeshInstance3D", true, false):
				var own := (c as MeshInstance3D).mesh.duplicate() as Mesh
				for i in own.get_surface_count():
					match own.surface_get_material(i).resource_name:
						LampEaterView.GLOW:
							own.surface_set_material(i, LampEaterView.cage_light())
						CarryView.GLOW:
							own.surface_set_material(i, CarryView.melt_mat())
						_:
							own.surface_set_material(i, CharacterModel.fixture_mat())
				got.append(own)
			lamp.free()
			_gk[what] = got
		return _gk[what]
	if what in [SHAFT, NOOSE, GLASS, PAGES] or CLOD.has(what):
		var made: Array[Mesh] = [_make(what)]
		return made
	if what == OIL:
		var oils: Array[Mesh] = [_oil_mesh()]
		return oils
	if what == "nm_t_saltpost":   # 소금에 전 이마가 세우고 깨는 소금 덩이
		if not _gk.has(what):
			var post := (load("res://assets/env/nm_t_saltpost.glb") as PackedScene).instantiate()
			var salt := ShaderMaterial.new()
			salt.shader = SALT
			salt.set_shader_parameter(&"noise_tex", BossFx.BREATH_NOISE)
			var heap: Array[Mesh] = []
			for c: Node in post.find_children("*", "MeshInstance3D", true, false):
				var own := (c as MeshInstance3D).mesh.duplicate() as Mesh
				for i in own.get_surface_count():
					own.surface_set_material(i, salt)
				heap.append(own)
			post.free()
			_gk[what] = heap
		return _gk[what]
	if what == "nm_t_roe":   # 녹물 어미가 짜 던지는 물알
		if not _gk.has(what):
			var lump := (load("res://assets/env/nm_t_roe.glb") as PackedScene).instantiate()
			var one: Array[Mesh] = [(lump.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate() as Mesh]
			one[0].surface_set_material(0, CharacterModel.gut_mat("rust_gut"))
			lump.free()
			_gk[what] = one
		return _gk[what]
	if what.begins_with("ee_"):   # 잿불을 삼킨 것의 불씨 덩이와 처마 조각(재질은 그의 몸과 같다)
		if not _gk.has(what):
			var got: Array[Mesh] = []
			var bit := (load("res://assets/env/%s.glb" % what) as PackedScene).instantiate()
			for c: Node in bit.find_children("*", "MeshInstance3D", true, false):
				var own := (c as MeshInstance3D).mesh.duplicate() as Mesh
				for i in own.get_surface_count():
					own.surface_set_material(i, CharacterModel.ember_mat("ember_hearth") if own.surface_get_material(i).resource_name == "ember_hearth" else CharacterModel.fixture_mat())
				got.append(own)
			bit.free()
			_gk[what] = got
		return _gk[what]
	if what == "kr_lamp":   # 키난이 매달았다 놓는 등
		if not _gk.has(what):
			var lamp: Array[Mesh] = [KinanView.lamp_mesh()]
			_gk[what] = lamp
		return _gk[what]
	if what.begins_with("gw_"):   # 마지막 수문장의 창과 방패 살
		if not _gk.has(what):
			var got: Array[Mesh] = []
			var bit := (load("res://assets/env/%s.glb" % what) as PackedScene).instantiate()
			for c: Node in bit.find_children("*", "MeshInstance3D", true, false):
				var own := (c as MeshInstance3D).mesh.duplicate() as Mesh
				for i in own.get_surface_count():
					own.surface_set_material(i, WardenView.skin(own.surface_get_material(i).resource_name))
				got.append(own)
			bit.free()
			_gk[what] = got
		return _gk[what]
	if what == "hv_cell":   # 군체의 어미가 망토에서 떼어 던지는 벌집 조각(재질은 망토와 같다)
		if not _gk.has(what):
			var lump := (load("res://assets/env/hv_cell.glb") as PackedScene).instantiate()
			var one: Array[Mesh] = [(lump.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate() as Mesh]
			one[0].surface_set_material(0, CharacterModel.ember_mat("swarm_paper"))
			lump.free()
			_gk[what] = one
		return _gk[what]
	if what in ["ae_glob", "sp_blot"]:   # 수로의 포식자가 뱉은 빛 덩이 · 사제장이 퍼낸 그늘
		if not _gk.has(what):
			var one: Array[Mesh] = [gob(what == "ae_glob")]
			_gk[what] = one
		return _gk[what]
	if what.begins_with("gk_") or what.begins_with("mr_") or what.begins_with("co_") or what.begins_with("rm_") or what.begins_with("cp_") or what.begins_with("lk_"):   # 보스 물건(tools/assets/boss_kit.py, CharacterModel의 재질)
		if not _gk.has(what):
			var got: Array[Mesh] = []
			var s := CharacterModel.gk_model("res://assets/env/%s.glb" % what, {"mr": "mine", "lk": "sooty", "gk": "tomb"}.get(what.left(2), ""))
			for c: Node in s.find_children("*", "MeshInstance3D", true, false):
				var mi := c as MeshInstance3D
				# 불러온 메시는 모두가 같이 쓴다: 거기에 바로 재질을 넣으면 재질 이름이 사라져, 뒤에 태어난 보스의 물건이 통째로 룬 초록 한 색이 됐다
				# (오르엔의 등불이 박하빛 덩어리였다, g1.3.473) → 베낀 것에 넣는다
				var own := mi.mesh.duplicate() as Mesh
				for i in own.get_surface_count():
					own.surface_set_material(i, mi.get_surface_override_material(i))
				got.append(own)
			s.free()
			_gk[what] = got
		return _gk[what]
	if what == NET:
		var nets: Array[Mesh] = [_net_mesh()]
		return nets
	if what == ARROW:
		var arrows: Array[Mesh] = [_arrow_mesh()]
		return arrows
	if what == VIAL:
		var vials: Array[Mesh] = [_vial_mesh()]
		return vials
	if what.begins_with("nm_"):
		return RelicLook.dress(_kit, what)   # 등에 진 것과 던지는 것이 같은 겉면으로
	if what != FEATHER:
		return _kit.meshes(what)
	if _feather == null:   # 까마귀 깃
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		add_plume(st, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.5, 0.0)), 1.0, 0.13, 0.12)
		st.set_material(plume_mat(Color(0.30, 0.30, 0.35), Color(0.17, 0.17, 0.21), 0.18, 40.0))
		_feather = st.commit()
	var out: Array[Mesh] = [_feather]
	return out


static var _gobs := {}

static func gob(lit: bool) -> Mesh:
	if not _gobs.has(lit):
		_gobs[lit] = _gob_mesh(CharacterModel.pent_light() if lit else _shade_mat())
	return _gobs[lit]


## 떠내거나 뱉은 진액 한 덩이: 울룩불룩한 큰 방울과 떨어져 나온 작은 방울 넷. 구운 모델은 각진 면이 드러나 보석처럼 보였다.
static func _gob_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 5:
		var r := 0.32 if i == 0 else rng.randf_range(0.035, 0.075)
		var spot := Vector3.ZERO if i == 0 else Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.42, 0.62)
		var rows := 18 if i == 0 else 7
		var cols := rows * 2
		var at := func(row: int, col: int) -> Vector3:
			var th := PI * row / rows
			var ph := TAU * (col % cols) / cols
			var n := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var lump := 1.0
			if i == 0:
				lump += 0.20 * sin(n.x * 3.1 + 0.7) * cos(n.y * 2.7) + 0.13 * sin(n.z * 5.0 + n.x * 2.0) + 0.07 * sin(n.y * 9.0 + n.z * 4.0)
			return spot + n * r * lump * Vector3(1.2, 0.92, 0.92)
		for row in rows:
			for col in cols:
				var q: Array[Vector3] = [at.call(row, col), at.call(row, col + 1), at.call(row + 1, col + 1), at.call(row + 1, col)]
				for k: int in ([0, 2, 1, 0, 3, 2] if row > 0 and row < rows - 1 else ([0, 3, 2] if row == 0 else [0, 2, 1])):
					st.add_vertex(q[k])
	st.index()
	st.generate_normals()
	st.set_material(mat)
	return st.commit()


static func _shade_mat() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/view/shaders/shade_gob.gdshader")
	mat.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
	return mat
