extends RefCounted
## 양손도끼(greataxe) 그림 묶음 — 칸 설명은 KitView. 모델 = tools/assets/kit_weapons.py, 동작 굽기 = tools/assets/forge/greataxe.py → assets/characters/moves_greataxe.res.
## 동작은 규칙 시각(balance windup·strikes[].t)에 맞춰 1배로 지었다 → warp는 모두 1배, hit = 첫 판정.
const W1 := [[9.0, 1.0]]
const DATA := {
	"model": {
		"main": {"scene": "res://assets/weapons/ga_axe.glb", "side": "r", "edge": [Vector3(0.28, 0.62, 0), Vector3(0.41, 1.22, 0)], "rot": Vector3.ZERO, "off": Vector3.ZERO},
	},
	"moves": "res://assets/characters/moves_greataxe.res",
	"loco": {"idle": "ga_idle", "walk": "ga_walk", "run": "ga_run"},
	"stops": {"ga_run": [[0.045, "ga_stop_l"], [0.59, "ga_stop_r"]]},
	"slam": true,
	"combo": [
		{"anim": "ga_c1", "from": 0.0, "hit": 0.35, "one_hand": true, "warp": W1, "until": 0.90},
		{"anim": "ga_c2", "from": 0.0, "hit": 0.34, "one_hand": true, "warp": W1, "until": 0.88},
		{"anim": "ga_c3", "from": 0.0, "hit": 0.55, "one_hand": true, "warp": W1, "until": 1.30},
	],
	"dash": {"anim": "ga_dash", "from": 0.0, "hit": 0.0, "one_hand": true, "warp": W1, "until": 0.74},
	"skills": {
		&"baramgaebi": {"anim": "ga_baramgaebi", "from": 0.0, "hit": 0.35, "one_hand": true, "warp": W1, "until": 2.68},
		&"jangjak": {"anim": "ga_jangjak", "from": 0.0, "hit": 0.60, "one_hand": true, "warp": W1, "until": 1.27},
		&"gorang": {"anim": "ga_gorang", "from": 0.0, "hit": 0.62, "one_hand": true, "warp": W1, "until": 1.26},
		&"seongkeum": {"anim": "ga_seongkeum", "from": 0.0, "hit": 0.45, "one_hand": true, "warp": W1, "until": 1.44},
		&"maetdol": {"anim": "ga_maetdol", "from": 0.0, "hit": 0.40, "one_hand": true, "warp": W1, "until": 1.46},
		&"geuruteogi": {"anim": "ga_geuruteogi", "from": 0.0, "hit": 0.50, "one_hand": true, "warp": W1, "until": 1.60},
		&"byeorang": {"anim": "ga_byeorang", "from": 0.0, "hit": 1.00, "one_hand": true, "warp": W1, "until": 1.78},
		&"ure": {"anim": "ga_ure", "from": 0.0, "hit": 0.35, "one_hand": true, "warp": W1, "until": 1.84},
		&"areumdeuri": {"anim": "ga_areumdeuri", "from": 0.0, "hit": 0.45, "one_hand": true, "warp": W1, "until": 1.78},
		&"supgil": {"anim": "ga_supgil", "from": 0.0, "hit": 0.40, "one_hand": true, "warp": W1, "until": 2.24},
		&"neodeol": {"anim": "ga_neodeol", "from": 0.0, "hit": 0.50, "one_hand": true, "warp": W1, "until": 1.66},
		&"goljjagi": {"anim": "ga_goljjagi", "from": 0.0, "hit": 0.60, "one_hand": true, "warp": W1, "until": 1.88},
		&"jat": {"anim": "ga_jat", "from": 0.0, "hit": 0.85, "one_hand": true, "warp": W1, "until": 1.30},
		&"salbyeol": {"anim": "ga_salbyeol", "from": 0.0, "hit": 0.54, "one_hand": true, "warp": W1, "until": 1.20},
		&"sareum": {"anim": "ga_sareum", "from": 0.0, "hit": 0.80, "one_hand": true, "warp": W1, "until": 1.58},
	},
	"thrown": {"maetdol": "main"},
	"hurt": {"stagger": "ga_stag", "knock": "ga_knock", "rise": "ga_rise"},
	"loops": ["ga_idle", "ga_walk", "ga_run"],
	"stride": {"ga_run": 6.7, "ga_walk": 1.03},
}
