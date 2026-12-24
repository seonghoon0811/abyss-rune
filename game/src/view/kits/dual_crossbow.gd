extends RefCounted
## 쌍석궁(dual_crossbow) 그림 묶음 — 칸 설명은 KitView. 동작 굽기 = tools/assets/forge/crossbow_dual.py → assets/characters/moves_dual_crossbow.res.
## 동작 시간 = 규칙 시간 그대로 구움(빠르기 1): hit = combo.hits[i].windup · strikes[0].t. 살·탄피·룬 그림 = src/view/fx/bolt_fx.gd.
const K := [[9.0, 1.0]]
const DATA := {
	"model": {
		"main": {"scene": "res://assets/weapons/crossbow.glb", "side": "r"},
		"off": {"scene": "res://assets/weapons/crossbow.glb", "side": "l"},
	},
	"moves": "res://assets/characters/moves_dual_crossbow.res",
	"loco": {"idle": "hx_idle", "walk": "hx_walk", "run": "hx_run"},
	"stops": {"hx_run": [[0.059, "hx_stop_l"], [0.647, "hx_stop_r"]]},
	"stride": {"hx_run": 7.4, "hx_walk": 1.03},
	"loops": ["hx_idle", "hx_walk", "hx_run"],
	"combo": [
		{"anim": "hx_atk1", "from": 0.0, "hit": 0.11, "one_hand": true, "warp": K},   # 오른 어깨를 찔러 넣으며 한 발
		{"anim": "hx_atk2", "from": 0.0, "hit": 0.1, "one_hand": true, "warp": K},    # 왼 어깨로 되받아 한 발
		{"anim": "hx_atk3", "from": 0.0, "hit": 0.24, "one_hand": true, "warp": K},   # 품에 모아 디디며 함께 → 두 팔이 벌어짐
	],
	"dash": {"anim": "hx_dash", "from": 0.0, "hit": 0.22, "one_hand": true, "warp": K},   # 팽이처럼 돌아 나옴
	"skills": {
		&"buchaetsal": {"anim": "hx_barrage", "from": 0.0, "hit": 0.1, "warp": K},      # 엇갈려 뽑아 열두 발 → 모아 한 발
		&"jaengeoleum": {"anim": "hx_ghost", "from": 0.0, "hit": 0.2, "warp": K},       # 깊이 기울여 날개처럼 벌림
		&"bulttong": {"anim": "hx_grenade", "from": 0.0, "hit": 0.3, "warp": K},        # 내리꽂아 쏘고 반동으로 한 바퀴
		&"gongjungjebi": {"anim": "hx_skyfall", "from": 0.0, "hit": 0.25, "warp": K},   # 거꾸로 떠서 갈기고 돌아 내려섬
		&"bamsongi": {"anim": "hx_wedges", "from": 0.0, "hit": 0.32, "warp": K},        # 낮게 앉아 부채처럼 흩음
		&"twibap": {"anim": "hx_juggle", "from": 0.0, "hit": 0.3, "warp": K},           # 두 석궁을 하늘로 던짐
		&"jangdaebi": {"anim": "hx_cannon", "from": 0.0, "hit": 0.86, "warp": K},       # 맞물려 모아 버티며 뿜음
		&"geomijul": {"anim": "hx_stars", "from": 0.0, "hit": 0.35, "warp": K},         # 떠올라 한 바퀴
		&"juldaleum": {"anim": "hx_storm", "from": 0.0, "hit": 0.3, "warp": K},         # 땅을 짚고 솟아 뛰쳐나감
		&"baramkkot": {"anim": "hx_vanish", "from": 0.0, "hit": 0.3, "warp": K},        # 십자로 가리고 꺼짐
		&"olmu": {"anim": "hx_fuse", "from": 0.0, "hit": 0.12, "warp": K},              # 뒤로 미끄러지며 번갈아 뿌림
		&"beoljip": {"anim": "hx_collapse", "from": 0.0, "hit": 0.5, "warp": K},        # 솟았다 무릎 꿇어 땅에 쏨
	},
}
