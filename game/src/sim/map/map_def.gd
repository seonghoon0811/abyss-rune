class_name MapDef
extends RefCounted
## 지도 한 장(data/maps/<id>.json, game/tools/maps/build_maps.py가 만듦).
## 걸을 수 있는 곳 = areas의 합집합 − blocks(단단한 랜드마크 포함).
## 규칙(걷기·길 찾기)은 이것으로 만든 NavGrid를 쓰고, 화면(MapView)은 모양·look을 그대로 그린다.

var id: String = ""
var name: String = ""
var kind: String = "field"   ## field | dungeon (화면 분위기)
var theme: String = ""        ## 던전 성격(g1.3.61): crypt 묘소 · mine 광산 · vault 룬 공방 · rift 작은 심연(화면 꾸밈·빛·안개)
var dark := false              ## 빛 밖에서 잠식이 쌓이는 지도(g1.3.76, 작은 심연) — World._tick_dark
var faction: String = ""      ## 기본 적 집단(Spawner): beasts · husks · raiders · miners · vault · rift (구역의 faction이 앞섬)
var boss_name: String = ""    ## 보스 이름(비면 기본)
var depth: String = ""        ## 하강 단계 표시: 지상 · 지하 · 작은 심연 · 대심연
var about: String = ""        ## 이 지하가 어떤 곳인지 한 줄(들어갈 때 화면에 띄움 — 성훈 님 12-16 「어떤 지하인지 보여 주는 게」)
var spawn: Vector2
var areas: Array[MapShape] = []
var blocks: Array[MapShape] = []
var landmarks: Array[Dictionary] = []
var markers: Array[Dictionary] = []
var lean := {}   ## 기운 쪽 {to, deg, far}: 버려진 것이 가까운 구멍으로 눕는다(그림만)
var floods: Array[Dictionary] = []   ## 땅을 덮은 것(물·소금·재·고랑) {kind, at, cell, deg, rows} — 칸마다 깊이 0~9. 발목 깊이라 걷는 데는 아무 영향이 없다(tools/maps/water.py)
var crops: Array[Dictionary] = []    ## 곡식밭 {pts, deg, kind} — 화면이 이랑을 따라 곡식 포기를 세운다
var rivers: Array[Dictionary] = []   ## 강 {id, pts, w, depth, water}. 화면(땅 파기·물)과 지도 그림이 쓴다
var zones: Array[Dictionary] = []    ## {id, name, areas: PackedStringArray, faction?, gap?, packs?, hold?}
## 꾸밈 소품(폐허 조각·룬 비석·등불 기둥 등): {m: 모델, at, yaw(도), h 또는 w(m), r(>0이면 막힘), lit}.
## r이 있는 것은 같은 자리에 막힌 원(look "prop")을 더해 걷기 격자가 피해 가게 한다.
var props: Array[Dictionary] = []
## 안팎이 한 지도인 지상 던전(g1.3.178): 건물 = 같은 bld를 가진 바닥(areas)의 합. {id, name, h 벽 높이, tier 지붕 한 단 높이, holes [[x, y, r]…] 지붕 구멍}
var buildings: Array[Dictionary] = []
## 문: {id, kind back(안쪽에서만 빗장을 엶)·seal(조건을 채우면 열림)·watch(교대 나팔이 울리면 열림, g1.3.213 Watch), at, yaw(지나가는 방향, 도), w, from [x, y] 여는 쪽, need 조건 flag, name, say 잠겼을 때 한 줄}
var doors: Array[Dictionary] = []
## 자리를 옮기는 무리(g1.3.201 바람길 상단·떠돌이): {id, sites [[x, y]…]}. 소품·사람·표식에 group이 적혀 있으면 첫 자리 기준으로 적고,
## 규칙(Settlements)이 정한 자리로 통째로 옮긴다. 막힘(group_blocks)은 길 격자의 문처럼 켜고 끈다.
var groups: Dictionary = {}          ## id → Array[Vector2](자리들)
var group_blocks: Dictionary = {}    ## id → 막는 소품 목록(첫 자리 기준)
## 이야기 따라 나타나거나 사라지는(after·until) 단단한 소품: 보일 때만 막는다(World._apply_gates).
## 전에는 처음부터 막아서, 아직 안 놓인 책상·천막·수레가 안 보이는 채 길과 화살을 막았다(g1.3.704).
var tied: Array[Dictionary] = []
## 조건이 켜지면 열리는 길(g1.3.201): {id, at, r, open: 조건}. 잔해 그림은 until 소품이 따로 그린다.
var gates: Array[Dictionary] = []
## 둥근 덧바닥(화면만, g1.3.200): {style, at, r, ash} — 건물이 아닌 뜰·등탑 꼭대기의 고리 바닥
var floors: Array[Dictionary] = []
## 종 규칙(묘소): {every, rooms: […]} — CryptBells가 읽는다. 없으면 빈 칸
var bells: Dictionary = {}
## 깊은 던전의 하나뿐인 규칙 {kind, …} — DeepLaws가 읽는다. 없으면 빈 칸
var law: Dictionary = {}
## 교대 나팔(g1.3.213, 외성 보루): {every 나팔 사이 초, march 자리를 바꾸는 초, warn 미리 알리는 초, drop [x, y, r] 바닥이 없는 자리}. 비면 없음(Watch)
var watch: Dictionary = {}
var bounds: Rect2
var errors: PackedStringArray = []

var _area_by_id: Dictionary = {}     ## id → MapShape


static func parse(d: Dictionary) -> MapDef:
	var m := MapDef.new()
	m.id = str(d.get("id", ""))
	m.name = str(d.get("name", m.id))
	m.kind = str(d.get("kind", "field"))
	m.theme = str(d.get("theme", ""))
	m.dark = bool(d.get("dark", false))
	m.faction = str(d.get("faction", ""))
	m.boss_name = str(d.get("boss_name", ""))
	m.depth = str(d.get("depth", ""))
	m.about = str(d.get("about", ""))
	m.watch = d.get("watch", {}) as Dictionary
	var w := "map %s" % m.id
	m.spawn = MapShape._vec(d.get("spawn"), w + ".spawn", m.errors)

	var areas_raw: Array = d.get("areas", [])
	for i in areas_raw.size():
		var s := MapShape.parse(areas_raw[i], "%s.areas[%d]" % [w, i], m.errors)
		m.areas.append(s)
		if s.id != "":
			m._area_by_id[s.id] = s
	if m.areas.is_empty():
		m.errors.append(w + ": 걸을 수 있는 곳(areas)이 없음")

	for gr: Dictionary in d.get("groups", []):
		var at_list: Array[Vector2] = []
		for st: Variant in gr.get("sites", []):
			at_list.append(MapShape._vec(st, "%s.groups.%s" % [w, gr.get("id", "?")], m.errors))
		if at_list.is_empty():
			m.errors.append("%s.groups.%s: 자리(sites) 없음" % [w, gr.get("id", "?")])
			continue
		m.groups[str(gr["id"])] = at_list
		m.group_blocks[str(gr["id"])] = []
	for rv: Dictionary in d.get("rivers", []):
		var line := PackedVector2Array()
		for q: Variant in rv.get("pts", []):
			line.append(MapShape._vec(q, "%s.rivers" % w, m.errors))
		if line.size() < 2:
			m.errors.append("%s.rivers: 점이 둘 넘게 필요" % w)
			continue
		var rd := rv.duplicate()
		rd["pts"] = line
		m.rivers.append(rd)
	for cr: Dictionary in d.get("crops", []):
		var ring := PackedVector2Array()
		for q: Variant in cr.get("pts", []):
			ring.append(MapShape._vec(q, "%s.crops" % w, m.errors))
		if ring.size() < 3:
			m.errors.append("%s.crops: 점이 셋 넘게 필요" % w)
			continue
		var cd := cr.duplicate()
		cd["pts"] = ring
		m.crops.append(cd)
	m.lean = d.get("lean", {})
	for fl: Dictionary in d.get("floods", []):
		m.floods.append(fl)
	for gt: Dictionary in d.get("gates", []):
		m.gates.append(gt)
		if not gt.has("id") or not gt.has("at") or str(gt.get("open", "")) == "":
			m.errors.append("%s.gates: id·at·open 필요 (%s)" % [w, gt])

	var blocks_raw: Array = d.get("blocks", [])
	for i in blocks_raw.size():
		m.blocks.append(MapShape.parse(blocks_raw[i], "%s.blocks[%d]" % [w, i], m.errors))

	for lm: Dictionary in d.get("landmarks", []):
		m.landmarks.append(lm)
		if bool(lm.get("solid", true)):
			m.blocks.append(_landmark_block(lm, m.errors, w))

	for pr: Dictionary in d.get("props", []):
		if not pr.has("m") or not pr.has("at"):
			m.errors.append("%s.props: m·at 필요 (%s)" % [w, pr])
			continue
		m.props.append(pr)
		var pr_r := float(pr.get("r", 0.0))
		if pr_r > 0.0 and not _passable(pr):
			var at := MapShape._vec(pr["at"], "%s.props.at" % w, m.errors)
			var gid := str(pr.get("group", ""))
			if gid == "" and (pr.has("after") or pr.has("until")):
				m.tied.append(pr)
			elif gid == "":
				m.blocks.append(prop_block(pr, at, pr_r))
			elif m.group_blocks.has(gid):
				(m.group_blocks[gid] as Array).append(pr)
			else:
				m.errors.append("%s.props: 없는 무리 '%s'" % [w, gid])

	_solid_props(m)

	for mk: Dictionary in d.get("markers", []):
		m.markers.append(mk)
		if not mk.has("at") or not mk.has("type"):
			m.errors.append("%s.markers: at·type 필요 (%s)" % [w, mk])
			continue
		# 쉼터 모닥불(지름 1.8m)은 밟고 지나가지 않게 막는다. 다른 표식은 solid_r를 주면 막힘
		if str(mk["type"]) == "walk" and not (mk.has("dir") and mk.has("half") and mk.has("to") and mk.has("id")):
			m.errors.append("%s.markers: walk는 id·to·dir·half 필요 (%s)" % [w, mk])
			continue
		var solid_r := float(mk.get("solid_r", 0.9 if str(mk["type"]) == "rest" else 0.0))
		if solid_r > 0.0:
			m.blocks.append(MapShape.make_circle(marker_pos(mk), solid_r, "marker", 0.4))

	for z: Dictionary in d.get("zones", []):
		var ids := PackedStringArray()
		for a: Variant in z.get("areas", []):
			ids.append(str(a))
			if not m._area_by_id.has(str(a)):
				m.errors.append("%s.zones.%s: 없는 area '%s'" % [w, z.get("id", "?"), a])
		# g1.3.69: 구역의 다른 값(faction 적 집단 · gap/packs 무리 밀도 · hold 거점)도 그대로 둔다 — 전에는 셋만 남겨
		# 들판 새 지역(목책·광산·발굴지·숲·균열)의 적 집단이 사라지고 옛 감염자 무리가 섰다.
		var zd: Dictionary = z.duplicate(true)
		zd["id"] = str(z.get("id", ""))
		zd["name"] = str(z.get("name", ""))
		zd["areas"] = ids
		m.zones.append(zd)

	var blds := {}
	for fl: Dictionary in d.get("floors", []):
		m.floors.append(fl)
	m.bells = d.get("bells", {})
	m.errors.append_array(CryptBells.check(m.bells, m))
	m.law = d.get("law", {})
	m.errors.append_array(DeepLaws.check(m.law, m.id))
	for bd: Dictionary in d.get("buildings", []):
		blds[str(bd.get("id", ""))] = true
		m.buildings.append(bd)
	for s in m.areas:
		if s.bld != "" and not blds.has(s.bld):
			m.errors.append("%s: 없는 건물 '%s'" % [w, s.bld])
	for dr: Dictionary in d.get("doors", []):
		m.doors.append(dr)
		if not dr.has("id") or not dr.has("at") or not str(dr.get("kind", "")) in ["back", "seal", "watch"]:
			m.errors.append("%s.doors: id·at·kind(back|seal|watch) 필요 (%s)" % [w, dr])
		elif str(dr["kind"]) == "back" and not dr.has("from"):
			m.errors.append("%s.doors.%s: 여는 쪽 from 필요" % [w, dr["id"]])

	if m.errors.is_empty():
		_solid_marks(m)

	if m.areas.size() > 0:
		m.bounds = m.areas[0].bbox
		for s in m.areas:
			m.bounds = m.bounds.merge(s.bbox)
	return m


## 소품 막힘(g1.3.100): 발자국 표(data/footprints.json, tests/footprints.gd가 굽는다)에 있는 모델은 모델 바닥 모양을
## 화면과 같이 돌린 네모로 막는다. 전에는 모델 원점에 반지름 r 원 하나였다 → 수레(길이 4.7m, 원점이 한쪽 끝)는
## 원이 옆 빈 땅까지 막고 정작 수레 반쪽은 뚫려 있었다(성훈 님 12-21 「마차와 건물 사이 공간이 있는데 막힘」).
## 둥근 소품(가로세로 비 1.35 미만)은 원으로 두되 모델보다 크게 막지 않는다. 낮은 것(0.6m 밑: 누운 재 껍질 등)은 r 그대로.
const FOOT_SKIP := ["mine_support"]   ## 기둥 둘 + 들보(문틀): 네모로 막으면 문이 닫힌다 → r 원(가운데 안 막음)대로
const FOOT_PAD := 0.08                ## 모델 윤곽은 바닥에서 안으로 굽는다 → 상자보다 조금 안쪽까지만 막는다
static var _feet: Dictionary = {}


static func footprints() -> Dictionary:
	if _feet.is_empty():
		var f := FileAccess.open("res://data/footprints.json", FileAccess.READ)
		_feet = {"_": true}
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_feet = parsed
				_feet["_"] = true
	return _feet


## 막지 않는 소품(g1.3.195, 성훈 님 12-22 「NPC는 겹치더라도 지나가게」·「버섯·풀·작은 돌은 막지 말 것」):
## 사람·짐승(부딪히면 겹쳐 지나감), 버섯, 바닥에 누운 것(높이 0.3m 밑 — 쓰러진 재 주검 등).
const PASS_MODELS := ["npc", "animal", "glow_shrooms", "rc_crust", "rf_survey", "grass_tuft", "flagstones"]


static func _passable(pr: Dictionary) -> bool:
	var model := str(pr.get("m", ""))
	if model in PASS_MODELS:
		return true
	var fp: Dictionary = footprints().get(model, {})
	if fp.is_empty():
		return false
	var k := float(pr.get("w", -1.0)) / float(fp["base"]) if float(pr.get("w", -1.0)) > 0.0 else 1.0
	return float(fp.get("y", 1.0)) * k < 0.3


## r을 안 준 소품도 무릎 위로 솟은 단단한 데는 막는다(g1.3.267): 화면엔 돌·집·결정이 있는데 몸이 뚫고 지나가던 것
## (걷기 점검 ghost_audit: 들판 2,400칸, 지하 3,200칸). 발자국 표의 칸 목록(s)이라 문·아치·지붕 밑은 그대로 지나간다.
## 뺀 것: 흩어진 잔해(화면에서 밟고 넘을 높이로 낮춤, MapView.HEAPS)·풀·천·늘어진 뿌리, 나타났다 사라지는 것.
const SOLID_SKIP := ["rg_stair", "rg_vault", "rg_floor", "rubble_a", "cb_rut", "cb_dug", "cb_sunk", "cb_alloy", "lg_split", "lg_sawn", "lg_hollow", "lg_drift", "ht_pit", "ht_ash", "ht_den", "rb_brick", "rb_slab", "rb_shale", "rb_burnt", "rb_grave", "rubble_b", "ruin_beam", "dirt_heap", "field_dead", "hang_roots", "laundry_line", "garden_rows", "cave_pool", "mine_support", "mine_rail", "crypt_candles", "lantern",
	"camp_lodge", "archive_hut", "smithy"]   ## 셋은 벽 막힘이 지도에 따로 있는 들어가는 집(문이 좁아 칸으로 막으면 닫힘)


static func _solid_props(m: MapDef) -> void:
	for pr in m.props:
		var model := str(pr["m"])
		if float(pr.get("r", 0.0)) > 0.0 or pr.has("group") or pr.has("after") or pr.has("until") or model in PASS_MODELS or model in SOLID_SKIP:
			continue
		var fp: Dictionary = footprints().get(model, {})
		var rects: Array = fp.get("s", [])
		if rects.is_empty():
			continue
		var wid := float(pr.get("w", -1.0))
		var k := wid / float(fp["base"]) if wid > 0.0 else 1.0
		if float(fp["y"]) * k < 0.55:
			continue
		_solid_model(m, model, Vector2(float(pr["at"][0]), float(pr["at"][1])), deg_to_rad(float(pr.get("yaw", 45.0))), k)


## 모델 하나의 단단한 칸을 막는다. 격자는 칸 가운데가 모양 안일 때만 막히므로 0.2m짜리 얇은 벽은 칸 사이로 빠져
## 통째로 뚫렸다(내려앉은 집 벽, g1.3.288) → 두께를 적어도 THIN으로.
const THIN := 0.4

static func _solid_model(m: MapDef, model: String, at: Vector2, yaw: float, k: float) -> void:
	var fp: Dictionary = footprints().get(model, {})
	if fp.is_empty() or float(fp["y"]) * k < 0.55:
		return
	var ca := cos(yaw)
	var sa := sin(yaw)
	var first := m.blocks.size()
	var body := Rect2()
	for rc: Array in fp.get("s", []):
		var mid := Vector2(float(rc[0]) + float(rc[2]), float(rc[1]) + float(rc[3])) * 0.5 * k
		var hx := maxf((float(rc[2]) - float(rc[0])) * k, THIN) * 0.5
		var hz := maxf((float(rc[3]) - float(rc[1])) * k, THIN) * 0.5
		var pts := PackedVector2Array()
		for q: Vector2 in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)]:
			var v := mid + q
			pts.append(at + Vector2(v.x * ca + v.y * sa, -v.x * sa + v.y * ca))
		var s := MapShape.make_poly(pts, "prop", minf(float(fp["y"]) * k, 2.0))
		s.soft = true
		m.blocks.append(s)
		body = s.bbox if m.blocks.size() == first + 1 else body.merge(s.bbox)
	for i in range(first, m.blocks.size()):
		m.blocks[i].body = body


## 지도 소품이 아니라 표식으로 서는 것(g1.3.288): 정예 그릇의 수레·룬 제단의 선돌·묘소 문·계단. 화면만 있고 막힘이 없었다.
## 사라지거나 옮겨 가는 것(잔해·우리·숨은 것·무리 것)은 뺀다 — 가운데는 Interacts.post_tick이 밀어낸다.
static func _solid_marks(m: MapDef) -> void:
	for it in Interacts.items_of(m):
		if not str(it["what"]) in ["cache", "altar", "stele"] or str(it["hidden_by"]) != "" or bool(it.get("away", false)):
			continue
		var yaw := deg_to_rad(float(it["yaw"]))
		for p: Array in InteractLooks.LOOKS.get(InteractLooks.key_of(it, m), []):
			var fp: Dictionary = footprints().get(str(p[0]), {})
			if fp.is_empty() or str(p[0]) in SOLID_SKIP:
				continue
			var size := float(p[3])
			var off := Vector2(float(p[1]), float(p[2])).rotated(-yaw)
			_solid_model(m, str(p[0]), (it["pos"] as Vector2) + off, yaw + deg_to_rad(float(p[4])),
				size / float(fp["y"]) if size > 0.0 else -size / float(fp["base"]))
	for mk in m.markers:
		if str(mk.get("type", "")) == "exit" and str(mk.get("look", "")) == "" and mk.has("at"):
			_solid_model(m, "crypt_entrance", marker_pos(mk) - Vector2(1, 1).normalized() * 0.5, PI * 0.25, 1.0)   # MapView와 같은 자리
	for lm in m.landmarks:
		if str(lm.get("look", "")) == "crypt_stair":
			_solid_model(m, "crypt_stair", Vector2(float(lm["at"][0]), float(lm["at"][1])), deg_to_rad(float(lm.get("yaw", 45.0))), 1.0)


static func prop_block(pr: Dictionary, at: Vector2, pr_r: float) -> MapShape:
	var h := float(pr.get("h", 1.0))
	var model := str(pr.get("m", ""))
	var fp: Dictionary = footprints().get(model, {})
	if fp.is_empty() or model in FOOT_SKIP or float(fp.get("y", 0.0)) < 0.6:
		return MapShape.make_circle(at, pr_r, "prop", h)
	var wid := float(pr.get("w", -1.0))
	var k := wid / float(fp["base"]) if wid > 0.0 else 1.0
	var xr: Array = fp["x"]
	var zr: Array = fp["z"]
	var x0 := float(xr[0]) * k + FOOT_PAD
	var x1 := float(xr[1]) * k - FOOT_PAD
	var z0 := float(zr[0]) * k + FOOT_PAD
	var z1 := float(zr[1]) * k - FOOT_PAD
	var sx := maxf(x1 - x0, 0.3)
	var sz := maxf(z1 - z0, 0.3)
	var yaw := deg_to_rad(float(pr.get("yaw", 45.0)))
	var ca := cos(yaw)
	var sa := sin(yaw)
	var mid := Vector2((x0 + x1) * 0.5, (z0 + z1) * 0.5)
	var c := at + Vector2(mid.x * ca + mid.y * sa, -mid.x * sa + mid.y * ca)
	if maxf(sx, sz) / minf(sx, sz) < 1.35:
		return MapShape.make_circle(c, minf(pr_r, (sx + sz) * 0.25 + 0.05), "prop", h)
	var pts := PackedVector2Array()
	for q: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]:
		pts.append(at + Vector2(q.x * ca + q.y * sa, -q.x * sa + q.y * ca))
	return MapShape.make_poly(pts, "prop", h)


static func _landmark_block(lm: Dictionary, errors: PackedStringArray, w: String) -> MapShape:
	var at := MapShape._vec(lm.get("at"), "%s.landmarks.%s.at" % [w, lm.get("id", "?")], errors)
	var h := float(lm.get("h", 3.0))
	var look_name := str(lm.get("look", ""))
	if lm.has("size"):
		var size := MapShape._vec(lm["size"], "%s.landmarks.size" % w, errors)
		return MapShape.make_rect(at - size * 0.5, at + size * 0.5, look_name, h)
	return MapShape.make_circle(at, float(lm.get("r", 1.0)), look_name, h)


## 걸을 수 있는 모양(areas) 안인가(막힌 것은 따지지 않음). 화면에서 바깥 가장자리를 찾을 때 쓴다.
func inside_areas(p: Vector2) -> bool:
	if _area_grid.is_empty():
		_area_grid[Vector2i(1 << 30, 0)] = []
		for s in areas:
			var a := Vector2i((s.bbox.position / ZONE_CELL).floor())
			var b := Vector2i((s.bbox.end / ZONE_CELL).floor())
			for y in range(a.y, b.y + 1):
				for x in range(a.x, b.x + 1):
					var k := Vector2i(x, y)
					if not _area_grid.has(k):
						_area_grid[k] = []
					(_area_grid[k] as Array).append(s)
	for s: MapShape in _area_grid.get(Vector2i((p / ZONE_CELL).floor()), []):
		if s.contains(p):
			return true
	return false


## 모양 기준 정확한 판정(격자를 만들 때·시험에서 쓴다. 이동은 NavGrid).
func walkable_exact(p: Vector2) -> bool:
	var inside := false
	for s in areas:
		if s.contains(p):
			inside = true
			break
	if not inside:
		return false
	for b in blocks:
		if b.contains(p):
			return false
	return true


## p가 지붕 밑(건물 안)이면 그 건물 id, 하늘 아래면 "".
func building_at(p: Vector2) -> String:
	if buildings.is_empty():
		return ""
	for s in areas:
		if s.bld != "" and s.contains(p):
			return s.bld
	return ""


## 무리가 자리 site에 있을 때 첫 자리에서 얼마나 옮겨지나. 자리 번호가 없으면(-1) INF = 지금 없음.
func group_shift(gid: String, site: int) -> Vector2:
	var at_list: Array = groups.get(gid, [])
	if site < 0 or site >= at_list.size():
		return Vector2.INF
	return (at_list[site] as Vector2) - (at_list[0] as Vector2)


## 조건 길(gates)이 닫혀 있을 때 막는 모양.
static func gate_block(gt: Dictionary) -> MapShape:
	return MapShape.make_circle(marker_pos(gt), float(gt.get("r", 2.0)), "gate", 2.0)


## 닫힌 문이 막는 네모(지나가는 방향으로 두께 1m).
static func door_block(dr: Dictionary) -> MapShape:
	var at := marker_pos(dr)
	var fw := Vector2.from_angle(deg_to_rad(float(dr.get("yaw", 0.0))))
	var sd := fw.orthogonal() * (float(dr.get("w", 4.0)) * 0.5 + 0.8)
	var th := fw * 0.5
	return MapShape.make_poly(PackedVector2Array([at - th - sd, at + th - sd, at + th + sd, at - th + sd]), "door", 3.0)


## id로 찾는 바닥 모양(없으면 null).
func area(area_id: String) -> MapShape:
	return _area_by_id.get(area_id)


## p가 속한 구역({} = 구역 밖). 길처럼 여러 구역에 걸친 곳은 목록 앞 구역.
func zone_at(p: Vector2) -> Dictionary:
	if _zone_grid.is_empty():
		_index_zones()
	for hit: Array in _zone_grid.get(Vector2i((p / ZONE_CELL).floor()), []):
		if (hit[1] as MapShape).contains(p):
			return hit[0]
	return {}


## 구역 찾기 색인: 16m 칸마다 그 칸에 걸친 (구역, 모양)을 구역 순서대로. 큰 들판은 바닥 조각이 수백 개라 다 훑으면 느리다.
const ZONE_CELL := 16.0
var _zone_grid: Dictionary = {}
var _area_grid: Dictionary = {}   ## 같은 칸 → 걸친 바닥 모양(inside_areas)


func _index_zones() -> void:
	_zone_grid[Vector2i(1 << 30, 0)] = []   # 구역이 없는 지도도 다시 색인하지 않게
	for z in zones:
		for area_id: String in z["areas"]:
			var s: MapShape = _area_by_id.get(area_id)
			if s == null:
				continue
			var a := Vector2i((s.bbox.position / ZONE_CELL).floor())
			var b := Vector2i((s.bbox.end / ZONE_CELL).floor())
			for y in range(a.y, b.y + 1):
				for x in range(a.x, b.x + 1):
					var k := Vector2i(x, y)
					if not _zone_grid.has(k):
						_zone_grid[k] = []
					(_zone_grid[k] as Array).append([z, s])


## 표식 id(먼저)나 사람 talk 키로 그 항목을 찾는다(없으면 빈 사전). 매 칸 물으므로 이름표를 한 번 만들어 쓴다(g1.3.423).
## 자리(at)는 옮겨질 수 있어 항목째 돌려준다. 표식·소품 수가 달라지면 이름표를 다시 만든다.
var _named := {}
var _named_n := -1

func named(id: String) -> Dictionary:
	var n := markers.size() * 100000 + props.size()
	if n != _named_n:
		_named_n = n
		_named = {}
		for pr in props:
			var talk := str(pr.get("talk", ""))
			if str(pr.get("m", "")) == "npc" and not _named.has(talk):
				_named[talk] = pr
		for i in range(markers.size() - 1, -1, -1):   # 같은 id면 앞의 것, 사람과 같으면 표식이 이긴다
			_named[str(markers[i].get("id", ""))] = markers[i]
	return _named.get(id, {})


func markers_of(type_name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for mk in markers:
		if str(mk.get("type", "")) == type_name:
			out.append(mk)
	return out


static func marker_pos(mk: Dictionary) -> Vector2:
	var a: Array = mk["at"]
	return Vector2(float(a[0]), float(a[1]))
