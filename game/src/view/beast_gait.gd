class_name BeastGait
extends RefCounted
## 네발짐승마다 제 걸음의 보폭(g1.3.852): 받은 걷기·달리기의 발 앞뒤 폭을 몇 배로 벌렸는지 [걷기·속보, 달리기].
## 굽는 도구(tools/anim/beast_gaits.gd)와 화면(EnemyView)이 이 표 하나를 같이 읽어야 디딘 발이 미끄러지지 않는다.
const REACH := {
	"beast": [0.92, 1.0], "hound": [0.84, 0.92], "chain_hound": [0.9, 0.95], "rift_beast": [0.86, 0.9], "beast_alpha": [1.08, 1.1], "bridled": [0.96, 0.98],
	"beast_howler": [1.06, 1.08], "beast_mane": [1.04, 1.06], "beast_hunger": [0.8, 0.88], "beast_barq": [1.0, 1.12], "beast_ear": [0.9, 1.0], "beast_reed": [0.82, 0.8],
	"beast_cliff": [0.88, 0.96], "beast_den": [1.06, 0.92], "beast_cinder": [0.84, 0.94], "beast_salt": [0.9, 0.86], "beast_deer": [1.12, 1.14], "beast_boar": [0.72, 0.78], "beast_stag": [1.08, 1.1]}


static func has(id: String) -> bool:
	return REACH.has(id)


## 보폭 배율. what = 0 걷기·속보, 1 달리기
static func reach(id: String, what: int) -> float:
	return float((REACH[id] as Array)[what])
