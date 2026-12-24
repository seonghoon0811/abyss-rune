extends RefCounted
## 검과 방패(sns) 그림 묶음 — 칸 설명은 KitView. 모델 = tools/assets/kit_weapons.py, 동작 굽기 = tools/assets/forge/sns.py → assets/characters/moves_sns.res.
## 동작은 규칙 시각(balance windup·strikes[].t)에 맞춰 1배로 지었다 → warp는 모두 1배, hit = 첫 판정.
const W1 := [[9.0, 1.0]]
const DATA := {
	"model": {
		"main": {"scene": "res://assets/weapons/sns_sword.glb", "side": "r", "edge": [Vector3(0, 0.3, 0), Vector3(0, 1.035, 0)], "rot": Vector3.ZERO, "off": Vector3.ZERO},
		"off": {"scene": "res://assets/weapons/sns_shield.glb", "side": "l", "rot": Vector3(0, 180, 0), "off": Vector3(-0.066, 0.0, -0.03)},
	},
	"moves": "res://assets/characters/moves_sns.res",
	"loco": {"idle": "sns_idle", "walk": "sns_walk", "run": "sns_run"},
	"stops": {"sns_run": [[0.05, "sns_stop_l"], [0.6, "sns_stop_r"]]},
	"combo": [
		{"anim": "sns_c1", "from": 0.0, "hit": 0.24, "one_hand": true, "warp": W1, "until": 0.68},
		{"anim": "sns_c2", "from": 0.0, "hit": 0.23, "one_hand": true, "warp": W1, "until": 0.66},
		{"anim": "sns_c3", "from": 0.0, "hit": 0.38, "one_hand": true, "warp": W1, "until": 0.95},
	],
	"dash": {"anim": "sns_dash", "from": 0.0, "hit": 0.0, "one_hand": true, "warp": W1, "until": 0.7},
	"skills": {
		&"hwimori": {"anim": "sns_hwimori", "from": 0.0, "hit": 0.22, "one_hand": true, "warp": W1, "until": 1.82},
		&"dolpalmae": {"anim": "sns_dolpalmae", "from": 0.0, "hit": 0.30, "one_hand": true, "warp": W1, "until": 0.98},
		&"doechigi": {"anim": "sns_doechigi", "from": 0.0, "hit": 0.50, "one_hand": true, "warp": W1, "until": 0.98},
		&"milmul": {"anim": "sns_milmul", "from": 0.0, "hit": 0.56, "one_hand": true, "warp": W1, "until": 0.96},
		&"barammaki": {"anim": "sns_barammaki", "from": 0.0, "hit": 0.45, "one_hand": true, "warp": W1, "until": 1.1},
		&"songgot": {"anim": "sns_songgot", "from": 0.0, "hit": 0.18, "one_hand": true, "warp": W1, "until": 1.26},
		&"dadeumi": {"anim": "sns_dadeumi", "from": 0.0, "hit": 0.66, "one_hand": true, "warp": W1, "until": 1.24},
		&"moli": {"anim": "sns_moli", "from": 0.0, "hit": 0.12, "one_hand": true, "warp": W1, "until": 1.26},
		&"doldam": {"anim": "sns_doldam", "from": 0.0, "hit": 0.80, "one_hand": true, "warp": W1, "until": 1.26, "hold": [0.30, 0.62]},
		&"bitjang": {"anim": "sns_bitjang", "from": 0.0, "hit": 0.70, "one_hand": true, "warp": W1, "until": 1.3},
		&"bitgil": {"anim": "sns_ride", "from": 0.0, "hit": 0.0, "one_hand": true, "warp": W1, "until": 0.0, "loop": [0.35, 1.95],
			"end": {"anim": "sns_ride_end", "from": 0.0, "hit": 0.20, "one_hand": true, "warp": W1, "until": 0.66}},
		&"mulkko": {"anim": "sns_mulkko", "from": 0.0, "hit": 1.0, "one_hand": true, "warp": W1, "until": 1.46},
		&"jat": {"anim": "sns_jat", "from": 0.0, "hit": 0.85, "one_hand": true, "warp": W1, "until": 1.28},
		&"salbyeol": {"anim": "sns_salbyeol", "from": 0.0, "hit": 0.54, "one_hand": true, "warp": W1, "until": 1.12},
		&"sareum": {"anim": "sns_sareum", "from": 0.0, "hit": 0.80, "one_hand": true, "warp": W1, "until": 1.48},
	},
	"thrown": {"dolpalmae": "off"},
	"ride": {"bitgil": {"from": 0.12, "pos": Vector3(0.0, 0.165, 0.0), "rot": Vector3(90, 180, 0)}},
	"hurt": {"stagger": "sns_stag", "knock": "sns_knock", "rise": "sns_rise"},
	"loops": ["sns_idle", "sns_walk", "sns_run"],
	"stride": {"sns_run": 6.57, "sns_walk": 1.03},
}
