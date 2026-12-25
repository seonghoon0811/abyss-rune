class_name VillagerLook
extends RefCounted
## 마을 사람 고르기(12-24): 지도에 적힌 몸 이름(npc_m … npc_elder) → 새 사람 52명 가운데 하나.
## 한 사람 = 얼굴·머리카락·옷이 한 벌로 지어진 살(tools/assets/people.py → assets/characters/people, 입히는 곳 PeopleLook).
## 고르는 기준은 사람마다 고정된 수(지도 자리) 하나라 다시 들어와도 같은 사람이다.

const FEMALE := ["npc_f", "npc_f2", "npc_f3", "npc_f4", "npc_coat_f", "npc_elder", "npc_child_f"]
const MEN := ["m_dan", "m_noa", "m_sol", "m_ban", "m_gil", "m_han", "m_kai", "m_ted", "m_ulf", "m_rex", "m_ott", "m_ace", "m_ray", "m_fin", "m_jun", "m_old", "m_elm"]
const WOMEN := ["f_ann", "f_mira", "f_lin", "f_sia", "f_eve", "f_rin", "f_hana", "f_joy", "f_ivy", "f_lou", "f_zoe", "f_mei", "f_una", "f_dia"]
const HOODS := ["m_sid", "m_tom", "m_ivo", "m_abe", "m_ned"]
## 옷이 정해진 몸: 외투(파수·군사·떠돌이) · 두건 · 발굴꾼 · 대장장이 · 행상인 · 늙은이 · 아이
const WHO := {
	"npc_coat_m": ["m_ray", "m_fin", "m_ryu", "m_dex", "m_leo", "m_jun", "m_roy", "m_gus"],
	"npc_coat_f": ["f_una", "f_bel", "f_dia", "f_nia", "f_yun", "f_mei", "f_eve"],
	"npc_hood": HOODS, "npc_dig": HOODS,
	"npc_smith": ["m_bor"], "npc_merchant": ["m_mas"],
	"npc_elder": ["f_oma", "f_sera"],
	"npc_child_f": ["f_kid1", "f_kid2"], "npc_child_m": ["m_kid1", "m_kid2"],
}
## 같은 사람이 멀리 떨어진 다른 곳에 또 나올 때 옷감 물빛을 달리한다(룬 자수 띠와 살빛은 그대로)
const DYES: Array[Color] = [Color(1, 1, 1), Color(0.82, 0.9, 1.0), Color(1.0, 0.88, 0.76), Color(0.8, 0.8, 0.78), Color(0.92, 0.84, 0.88)]

## 이름 있는 사람은 어느 지도에서 만나도 같은 사람
const NAMED := {
	"횃불지기 세라": {"who": "f_sera"},
	"대장장이 두르간": {"who": "m_bor"},
	"해독가": {"who": "f_yun"},
	"문지기": {"who": "f_una"},
	"늙은 밤번": {"who": "m_old"},
	"풀려난 광부": {"who": "m_gil"},
	"풀려난 발굴꾼": {"who": "m_abe"},
	"풀려난 사람": {"who": "f_rin"},
	"등지기 아린": {"who": "f_dia"},
	"벽돌장이 노르": {"who": "m_ulf"},
	"샘지기 베나": {"who": "f_oma"},
	"타무": {"who": "m_dan"},
	"순례자 마렐": {"who": "m_tom"},
	"갇힌 순례자 마렐": {"who": "m_tom"},
	"불 없는 순례자": {"who": "m_sid"},
	"레이네": {"who": "f_bel"},
	"오다": {"who": "f_hana"},
	"카엘": {"who": "m_dex"},
	"리오르": {"who": "m_noa"},
	"하벨": {"who": "m_leo"},
	"마로": {"who": "m_ned"},
	"로웬": {"who": "f_ann"},
	"약초꾼": {"who": "f_sia"},
	"에디나": {"who": "f_nia"},
	"유스트": {"who": "m_kai"},
	"그란": {"who": "m_gus"},
	"유라": {"who": "f_mei"},
	"홀렌": {"who": "m_roy"},
	"페일": {"who": "m_jun"},
	"하멜": {"who": "m_elm"},
	"리에": {"who": "f_lin"},
	"토반": {"who": "m_rex"},
	"노래꾼 리안": {"who": "f_zoe"},
	"떠돌이 노래꾼 리안": {"who": "f_zoe"},
	"바일": {"who": "m_ott"},
	"달아난 약탈단원": {"who": "m_ott"},
	"짐꾼 도무": {"who": "m_han"},
	"에워싸인 짐꾼": {"who": "m_han"},
	"덫 놓는 사냥꾼": {"who": "m_sol"},
	"길 잃은 성채령 병사": {"who": "m_fin"},
	"룬에 물든 사람": {"who": "m_ivo"},
	"가면 쓴 행상인": {"who": "m_mas"},
	"에른": {"who": "m_ryu"},
	"게일": {"who": "m_ted"},
	"광부 반": {"who": "m_ban"},
	"니안": {"who": "f_kid1"},
	"밭 가는 노인": {"who": "f_oma"},
	"끌려온 일꾼 소마": {"who": "m_ivo"},
	"구호소의 테오": {"who": "m_abe"},
	"젊은 어머니": {"who": "f_joy"},
	"미라": {"who": "f_mira"},
	"어린 병사": {"who": "m_ace"},
	"꿇어앉은 여자": {"who": "f_eve"},
	"꿇어앉아 있던 여자": {"who": "f_eve"},
	"소라": {"who": "f_lou"},
	"쇠 두드리는 여자": {"who": "f_lou"},
}


static func people(body: String) -> Array:
	return WHO.get(body, WOMEN if body in FEMALE else MEN)


## 이 사람의 생김: {who, face·hair(겹침 견주기용 — 사람마다 하나뿐), dye, tall, wide}
static func pick(body: String, seed_: int, want := {}) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(seed_ * 7919 + 17)
	for i in 3:
		r.randi()
	var all := people(body)
	var o := {"who": str(want.get("who", all[r.randi() % all.size()]))}
	o["dye"] = Color.WHITE if want.has("who") else DYES[r.randi() % DYES.size()]
	var child := body.begins_with("npc_child")
	o["tall"] = 1.0 if child else r.randf_range(0.965, 1.035)
	o["wide"] = 1.0 if child else r.randf_range(0.97, 1.03)
	o.merge(want, true)
	o["face"] = o["who"]
	o["hair"] = o["who"]
	return o


## 고른 사람을 뼈대에 입힌다(다시 부르면 갈아입음).
static func wear(model: Node3D, skeleton: Skeleton3D, o: Dictionary) -> void:
	PeopleLook.wear(model, skeleton, str(o["who"]), o["dye"])
	model.scale = Vector3(float(o["wide"]), float(o["tall"]), float(o["wide"]))
