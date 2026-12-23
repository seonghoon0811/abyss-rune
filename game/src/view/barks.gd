class_name Barks
extends RefCounted
## 네임드·보스 대사(g1.3.71). 규칙이 '언제'(알아챔 spot · 체력 반 half · 쓰러짐 death)를 알리면 집단에 맞는 한 줄을 고른다.
## 참고작 맞춤: 로스트아크(보스가 머리 위 글로 외침)·디아블로4(이름 있는 적의 첫 마디)를 소리 없이 글로 — 우리 G1엔 아직 소리가 없다.
## 세계관 v0.7: 사슬 약탈단 = 룬을 악용해 사람을 사슬·낙인으로 부리는 인간 조직(말이 통하고 거만함) ·
## 광산 망자 = 룬에 먹힌 광부(끝나지 않은 일을 중얼거림) · 룬 공방 파수병 = 고대 룬 공학의 명령만 남은 자 ·
## 작은 심연 = 말이 아니라 균열의 속삭임(뒤틀린 룬 #9a5a86 빛) · 감염자 = 사람이던 때의 조각.

const LINES := {
	"raiders": {
		"spot": ["떠돌이네? 사슬 하나 더 채워!", "룬만 뜯어내면 돼. 몸은 버리고.", "제 발로 왔네. 다리부터 분질러!", "산 채로 잡아. 낙인은 내가 찍을 거야."],
		"half": ["묶인 놈들 앞에 세워! 죽어도 상관없어!", "산 채로는 틀렸다. 그냥 죽여!", "팔 하나 가져오면 내 몫 준다!"],
		"death": ["사슬 채우지 마… 그건 안 돼…", "두목이… 너 꼭 찾아낼 거야…", "나도… 묶여 있던 놈이야…"],
	},
	"levy": {   # 여섯째 징발군(g1.3.434): 명령과 셈으로 말한다
		"spot": ["룬 하나 더 왔다. 줄 세워. 살려 둘 필요 없다.", "징발이다. 룬 내놔. 싫으면 죽이고 뽑는다.", "막아. 저놈 룬이면 오늘 몫은 채운다."],
		"half": ["나팔 불어! 뒤쪽 조 전부 끌어와!", "줄 무너지면 너희부터 뽑는다. 버텨!"],
		"death": ["성채에… 아직 못 보냈는데…", "내 룬도… 뽑아 가겠지…"],
	},
	"miners": {
		"spot": ["아직 덜 캤어. 너도 파.", "누가 나갈 수 있대? 아무도 못 나가.", "룬이다. 저놈 몸속에 있어. 파내!"],
		"half": ["곡괭이가 손에서 안 떨어져. 네 머리도 똑같이 파 줄게.", "감독이 본다! 빨리 죽여!"],
		"death": ["이제야… 좀 쉬겠네…", "위는… 아직도 밤이야…?"],
	},
	"vault": {
		"spot": ["침입자. 봉인 구역. 죽인다.", "공방의 명령 유효. 침입자를 치운다.", "도관 보호. 살아 있는 것을 전부 멈춘다."],
		"half": ["손상 확인. 침입자 먼저 부순다.", "명령 유효. 명령 유효. 죽인다."],
		"death": ["봉인 유지… 실패…", "마지막 명령을… 끝내지…"],
	},
	"rift": {
		"spot": ["내려와. 네 자리 비워 놨어.", "네 룬도 비틀어 줄게. 뼈까지.", "등을 들고 왔네. 오래 못 갈 텐데."],
		"half": ["꺼! 그 불 끄라고!", "네 이름 알아. 밑에서 다들 부르고 있어."],
		"death": ["다시… 올라갈 거야…", "너도… 여기로 오게 돼…"],
	},
	"": {
		"spot": ["배고파. 너 따뜻하네.", "등 내놔. 내놔!", "같이 가자. 나만 이렇게는 못 가."],
		"half": ["빛을 줘! 네 눈이라도 줘!", "아파. 너도 아파 봐!"],
		"death": ["이제… 안 춥다…", "고마워…"],
	},
}

## 사슬이 끊긴 사람의 첫 마디(g1.3.292). 셋에 하나만 말한다 — 한꺼번에 풀리면 시끄럽지 않게.
const LOOSED := ["손이 움직여. 내 손이 움직여!", "끊겼다! 뛰어!", "나가는 길 맞지? 거짓말이면 난 여기서 죽어.", "저놈들 아직 안 죽었어. 확실히 죽여!", "발이 내 말을 들어. 이제 말을 들어!"]


static func loosed(eid: int) -> String:
	return "" if eid % 3 != 0 else str(LOOSED[(eid / 3) % LOOSED.size()])


## 글빛: 사람 = 바랜 흰빛, 망자·감염자 = 잿빛, 파수병 = 공방 청록, 작은 심연 = 뒤틀린 룬 자줏빛(읽히게 밝힘). 적 공격색(#d8344c)은 쓰지 않음.
const COLORS := {
	"raiders": Color(1.0, 0.9, 0.78), "levy": Color(0.86, 0.9, 0.94), "miners": Color(0.8, 0.77, 0.72), "vault": Color(0.62, 0.88, 0.84),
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
