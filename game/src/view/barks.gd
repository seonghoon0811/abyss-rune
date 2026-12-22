class_name Barks
extends RefCounted
## 네임드·보스 대사(g1.3.71). 규칙이 '언제'(알아챔 spot · 체력 반 half · 쓰러짐 death)를 알리면 집단에 맞는 한 줄을 고른다.
## 참고작 맞춤: 로스트아크(보스가 머리 위 글로 외침)·디아블로4(이름 있는 적의 첫 마디)를 소리 없이 글로 — 우리 G1엔 아직 소리가 없다.
## 세계관 v0.7: 사슬 약탈단 = 룬을 악용해 사람을 사슬·낙인으로 부리는 인간 조직(말이 통하고 거만함) ·
## 광산 망자 = 룬에 먹힌 광부(끝나지 않은 일을 중얼거림) · 룬 공방 파수병 = 고대 룬 공학의 명령만 남은 자 ·
## 작은 심연 = 말이 아니라 균열의 속삭임(뒤틀린 룬 #9a5a86 빛) · 감염자 = 사람이던 때의 조각.

const LINES := {
	"raiders": {
		"spot": ["또 떠돌이냐. 사슬 하나 더 채우면 되겠군.", "룬은 쓰는 놈이 임자다. 네 몸에 깃든 것도.",
			"목책에 발 들인 값은 사슬이다!", "산 채로 잡아라. 낙인은 내가 찍는다."],
		"half": ["노예들을 앞세워! 룬 사슬을 당겨!", "이놈… 그냥 떠돌이가 아니군.", "낙인을 더 달궈라!"],
		"death": ["사슬이… 끊기는군…", "두목이… 가만두지… 않을…", "룬이… 나를 버리는가…"],
	},
	"miners": {
		"spot": ["…아직 할당량이… 남았어…", "…갱도에서 나가… 곧 무너진다…", "…룬빛이… 더 깊이 있어…"],
		"half": ["…곡괭이를… 놓을 수가 없어…", "…감독관님… 조금만 더…"],
		"death": ["…드디어… 쉬는구나…", "…위는… 아직 밤인가…"],
	},
	"vault": {
		"spot": ["침입자. 봉인 구역 접근 불허.", "공방의 명령 유효. 침입자 제거.", "룬 도관 보호 절차 시작."],
		"half": ["손상 확인. 봉인 강화.", "명령… 유효… 유효…"],
		"death": ["봉인… 유지… 실패…", "마지막 명령을… 끝내지…"],
	},
	"rift": {
		"spot": ["…태양은… 어디로 떨어졌지…", "…더 아래로… 내려와라…", "…네 룬도… 뒤틀어 주마…"],
		"half": ["…빛을 꺼라… 꺼라…", "…아래가… 부른다…"],
		"death": ["…대심연이… 기억한다…", "…다시… 올라올 것이다…"],
	},
	"": {
		"spot": ["…배고파… 배가…", "…순례는… 끝나지 않았어…", "…누구…? 등불을… 가져왔나…"],
		"half": ["…빛을… 빛을 줘…", "…아파… 룬이… 아파…"],
		"death": ["…이제야… 따뜻하다…", "…고마워…"],
	},
}

## 사슬이 끊긴 사람의 첫 마디(g1.3.288). 셋에 하나만 말한다 — 한꺼번에 풀리면 시끄럽지 않게.
const LOOSED := ["손이 움직인다.", "끊겼다. 뛰어!", "이쪽으로 가면 나가는 길 맞지?", "고맙소. 정말 고맙소.", "내 발이 내 말을 들어."]


static func loosed(eid: int) -> String:
	return "" if eid % 3 != 0 else str(LOOSED[(eid / 3) % LOOSED.size()])


## 글빛: 사람 = 바랜 흰빛, 망자·감염자 = 잿빛, 파수병 = 공방 청록, 작은 심연 = 뒤틀린 룬 자줏빛(읽히게 밝힘). 적 공격색(#d8344c)은 쓰지 않음.
const COLORS := {
	"raiders": Color(1.0, 0.9, 0.78), "miners": Color(0.8, 0.77, 0.72), "vault": Color(0.62, 0.88, 0.84),
	"rift": Color(0.84, 0.6, 0.8), "": Color(0.82, 0.8, 0.76),
}


## 이름 있는 적(balance named.foes)은 저마다 제 말을 한다(g1.3.210).
static func own(foe: Dictionary, when: String) -> String:
	return str((foe.get("lines", {}) as Dictionary).get(when, ""))


## 같은 적은 늘 같은 줄(id로 고름) — 화면을 다시 그려도 바뀌지 않게.
static func pick(faction: String, when: String, eid: int) -> String:
	if faction == "beasts":
		return ""   # 짐승은 사람 말을 하지 않는다(순례자 말을 빌려 하고 있었다)
	var tbl: Dictionary = LINES.get(faction, LINES[""])
	var list: Array = tbl.get(when, [])
	if list.is_empty():
		return ""
	return str(list[absi(eid * 7 + when.length()) % list.size()])


static func color(faction: String) -> Color:
	return COLORS.get(faction, COLORS[""])


static func whisper(faction: String) -> bool:
	return faction == "rift" or faction == "miners" or faction == ""
