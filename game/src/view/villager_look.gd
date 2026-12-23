class_name VillagerLook
extends RefCounted
## 마을 사람 얼굴·머리 모양·수염·체형 고르기(12-24, 「얼굴이 모두 비슷하고 머리카락이 모자처럼 붙어 있다」).
## 묶음 = assets/characters/villager_heads.glb(tools/assets/villager_heads.py). 몸 glb에는 머리가 없고, 여기서 고른 머리를 같은 뼈대에 붙인다.
## 고르는 기준은 사람마다 고정된 수(지도 자리) 하나라 다시 들어와도 같은 사람이다.

const PACK := "res://assets/characters/villager_heads.glb"
const FEMALE := ["npc_f", "npc_f2", "npc_f3", "npc_f4", "npc_coat_f", "npc_elder", "npc_child_f"]
## 살빛: 얼굴·손에 함께 곱한다(해를 못 본 사람 ~ 밭일로 그을린 사람)
const SKINS: Array[Color] = [Color(1.0, 0.98, 0.96), Color(0.97, 0.93, 0.89), Color(1.0, 0.97, 0.93), Color(0.86, 0.79, 0.72), Color(0.93, 0.87, 0.81), Color(0.76, 0.67, 0.59)]
const SKIN_K := 0.84
## 카메라가 이보다 가까우면 공들인 살, 멀면(게임 거리 23m) 가벼운 살. 멀 때는 촘촘한 쪽을 뼈대에 맞춰 굽히는 일도 하지 않는다.
const NEAR_M := 12.0
const DEEP := Color(0.62, 0.51, 0.43)      ## m5·f5 얼굴의 짙은 살빛
## 머리카락: 검정·짙은 밤색·밤색·붉은 기 도는 갈색·밀빛·모래빛
const HAIRS: Array[Color] = [Color(0.095, 0.08, 0.075), Color(0.17, 0.115, 0.085), Color(0.27, 0.175, 0.115), Color(0.36, 0.18, 0.105), Color(0.52, 0.39, 0.24), Color(0.4, 0.32, 0.235)]
const GREYS: Array[Color] = [Color(0.72, 0.7, 0.67), Color(0.5, 0.485, 0.47), Color(0.85, 0.84, 0.82)]
const MEN_HAIR := ["crop", "swept", "shag", "tied", "swept", "crop", "shag"]
const WOMEN_HAIR := ["long", "bun", "braid", "bob", "tied", "updo", "shag"]
const MEN_BEARD := ["", "short", "", "full", "tache", "", "short"]

## 이름 있는 사람은 어느 지도에서 만나도 같은 얼굴. bare = 머릿수건·두건을 벗음
const NAMED := {
	"횃불지기 세라": {"face": "f4", "hair": "updo", "tone": Color(0.85, 0.84, 0.82)},
	"대장장이 두르간": {"face": "m1", "hair": "crop", "beard": "full", "tone": Color(0.2, 0.19, 0.185)},
	"해독가": {"face": "f0", "hair": "bun", "bare": true, "tone": Color(0.095, 0.08, 0.075)},
	"문지기": {"face": "f3", "hair": "braid", "bare": true, "tone": Color(0.27, 0.175, 0.115)},
	"늙은 밤번": {"face": "m4", "hair": "thin", "beard": "short"},
	"풀려난 광부": {"face": "m3", "hair": "crop", "beard": "short"},
	"풀려난 발굴꾼": {"face": "m2", "hair": "shag", "beard": "short", "bare": true},
	"풀려난 사람": {"face": "f2", "hair": "bob", "bare": true},
	"등지기 아린": {"face": "f1", "hair": "tied", "bare": true, "tone": Color(0.36, 0.18, 0.105)},
	"벽돌장이 노르": {"face": "m1", "hair": "shag", "beard": "tache"},
	"샘지기 베나": {"face": "f4", "hair": "bun", "tone": Color(0.5, 0.485, 0.47)},
	"타무": {"face": "m0", "hair": "shag", "beard": "", "tall": 0.94, "wide": 0.92},
	"순례자 마렐": {"face": "m0", "hair": "crop", "beard": "", "bare": false},
	"불 없는 순례자": {"face": "m4", "hair": "thin", "beard": "long", "bare": false},
	"레이네": {"face": "f1", "hair": "long", "bare": true, "tone": Color(0.17, 0.115, 0.085)},
	"오다": {"face": "f3", "hair": "updo", "bare": true},
	"카엘": {"face": "m3", "hair": "swept", "beard": "short", "tone": Color(0.17, 0.115, 0.085)},
	"리오르": {"face": "m1", "hair": "tied", "beard": "short", "tone": Color(0.36, 0.18, 0.105)},
	"하벨": {"face": "m0", "hair": "swept", "beard": "", "tall": 0.95, "wide": 0.93, "tone": Color(0.52, 0.39, 0.24)},
	"마로": {"face": "m3", "hair": "crop", "beard": "short", "bare": true},
	"로웬": {"face": "f0", "hair": "braid", "bare": true, "tone": Color(0.4, 0.32, 0.235)},
	"약초꾼": {"face": "f4", "hair": "tied", "bare": false},
	"에디나": {"face": "f3", "hair": "bun", "bare": true, "tone": Color(0.4, 0.32, 0.235)},
	"유스트": {"face": "m2", "hair": "crop", "beard": "", "bare": true, "wide": 0.98},
	"그란": {"face": "m1", "hair": "swept", "beard": "full"},
	"유라": {"face": "f5", "hair": "tied", "bare": true},
	"홀렌": {"face": "m2", "hair": "crop", "beard": "full", "wide": 1.1},
	"페일": {"face": "m0", "hair": "shag", "beard": ""},
	"하멜": {"face": "m4", "hair": "swept", "beard": "tache"},
	"리에": {"face": "f0", "hair": "bob", "bare": true},
	"토반": {"face": "m5", "hair": "crop", "beard": "short"},
	"노래꾼 리안": {"face": "f5", "hair": "long", "bare": true},
	"떠돌이 노래꾼 리안": {"face": "f5", "hair": "long", "bare": true},
	"바일": {"face": "m3", "hair": "shag", "beard": "short"},
	"달아난 약탈단원": {"face": "m3", "hair": "shag", "beard": "short"},
	"짐꾼 도무": {"face": "m2", "hair": "crop", "beard": "tache", "wide": 1.1},
	"에워싸인 짐꾼": {"face": "m2", "hair": "crop", "beard": "tache", "wide": 1.1},
	"덫 놓는 사냥꾼": {"face": "m5", "hair": "shag", "beard": "full"},
	"길 잃은 성채령 병사": {"face": "m0", "hair": "crop", "beard": "short"},
	"룬에 물든 사람": {"face": "m3", "hair": "shag", "beard": "", "bare": false},
}

static var _parts := {}      ## 이름 → [Mesh, Skin]
static var _mats := {}       ## 재질|색 → 나눠 쓰는 재질


static func _load() -> void:
	if not _parts.is_empty():
		return
	var s := (load(PACK) as PackedScene).instantiate()
	for n: Node in s.find_children("*", "MeshInstance3D", true, false):
		_parts[str(n.name)] = [(n as MeshInstance3D).mesh, (n as MeshInstance3D).skin]
	s.free()


## 이 사람의 생김: {face, hair, beard, skin, tone(머리카락), bare(두건을 벗음), tall, wide}
static func pick(body: String, seed_: int, want := {}) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(seed_ * 7919 + 17)
	for i in 3:
		r.randi()
	var f := body in FEMALE
	var o := {}
	var child := body.begins_with("npc_child")
	var elder := body == "npc_elder"
	var i := 4 if elder else (r.randi() % 3 if child else r.randi() % 6)
	if child and i == 1:
		i = 0
	if want.has("face"):
		i = int(str(want["face"]).right(1))
	o["face"] = ("f" if f else "m") + str(i)
	o["skin"] = DEEP if i == 5 else SKINS[r.randi() % SKINS.size()]
	var old := i == 4
	o["tone"] = HAIRS[r.randi() % (2 if i == 5 else HAIRS.size())]
	if old:
		o["tone"] = GREYS[r.randi() % GREYS.size()]
	if f:
		o["hair"] = ["updo", "bun", "tied"][r.randi() % 3] if old else WOMEN_HAIR[r.randi() % WOMEN_HAIR.size()]
		o["beard"] = ""
	else:
		o["hair"] = ["thin", "thin", "tied", "swept"][r.randi() % 4] if old else MEN_HAIR[r.randi() % MEN_HAIR.size()]
		o["beard"] = "" if child else ["long", "full", "short", "tache"][r.randi() % 4] if old else MEN_BEARD[r.randi() % MEN_BEARD.size()]
	if body == "npc_smith":
		o["face"] = "m1"
		o["beard"] = "full"
	o["bare"] = r.randf() < (0.6 if f else 0.45)
	o["tall"] = 1.0 if child else (r.randf_range(0.93, 0.98) if old else r.randf_range(0.955, 1.045))
	o["wide"] = 1.0 if child else (r.randf_range(1.05, 1.13) if i == 2 or body == "npc_smith" else r.randf_range(0.93, 1.03))
	o.merge(want, true)
	return o


static func _mat(src: BaseMaterial3D, c: Color) -> BaseMaterial3D:
	var key := "%s|%s" % [src.resource_name, c.to_html(false) + str(int(c.r * 100.0))]
	if not _mats.has(key):
		var m := src.duplicate() as BaseMaterial3D
		m.albedo_color = c
		if src.resource_name == "vill_hair":
			m.vertex_color_use_as_albedo = true
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
			m.anisotropy_enabled = true
			m.anisotropy = -0.4
			m.roughness = 0.62
			m.metallic_specular = 0.25
		elif src.resource_name.begins_with("vill_skin"):
			m.metallic_specular = 0.38
			m.rim_enabled = true
			m.rim = 0.12
			m.rim_tint = 0.7
		_mats[key] = m
	return _mats[key]


## 고른 머리를 뼈대에 붙인다(다시 부르면 갈아 끼움).
static func wear(model: Node3D, skeleton: Skeleton3D, o: Dictionary) -> void:
	_load()
	for c: Node in skeleton.get_children():
		if c.has_meta("villager_head"):
			skeleton.remove_child(c)
			c.queue_free()
	var wrap := model.find_child("Wrap", true, false) as MeshInstance3D
	var covered := wrap != null and not bool(o["bare"])
	for n: String in ["Wrap", "WrapFar"]:
		var w := model.find_child(n, true, false) as MeshInstance3D
		if w != null:
			w.visible = covered
	var hooded := bool(o.get("hooded", false))
	var sex: String = str(o["face"]).left(1)
	var names := ["face_" + str(o["face"]), "hair_%s_%s" % [sex, "under" if covered or hooded else str(o["hair"])]]
	if str(o["beard"]) != "":
		names.append("beard_%s_%s" % [o["beard"], o["face"]])
	for n: String in names.duplicate():
		names.append(n + "_far")
	for n: String in names:
		var p: Array = _parts[n]
		var mi := MeshInstance3D.new()
		mi.name = n
		mi.mesh = p[0]
		mi.skin = p[1]
		mi.set_meta("villager_head", true)
		skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		mi.layers = CharacterModel.ACTOR_LAYER
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			var c := Color(0.95, 0.95, 0.95)
			if src.resource_name == "vill_hair":
				c = o["tone"]
			elif src.resource_name.begins_with("vill_skin"):
				c = (o["skin"] as Color) * SKIN_K
			mi.set_surface_override_material(i, _mat(src, c))
	for n: String in ["Body", "BodyFar"]:
		var body := model.find_child(n, true, false) as MeshInstance3D
		if body == null:
			continue
		for i in body.mesh.get_surface_count():
			var m := body.mesh.surface_get_material(i) as BaseMaterial3D
			if m != null and m.resource_name == "hero_skin":
				body.set_surface_override_material(i, _mat(m, (o["skin"] as Color) * SKIN_K * 1.12))
	for c: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if str(mi.name) in ["BodyFar", "WrapFar"] or str(mi.name).ends_with("_far"):
			mi.visibility_range_begin = NEAR_M
		elif str(mi.name) in ["Body", "Wrap"] or mi.has_meta("villager_head"):
			mi.visibility_range_end = NEAR_M
	model.scale = Vector3(float(o["wide"]), float(o["tall"]), float(o["wide"]))
