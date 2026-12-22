class_name GiantClips
extends RefCounted
## 보스 걸음 동작이 1배로 재생될 때 실제 빠르기(m/s, 몸 배율 1) = 한 바퀴 거리 ÷ 한 바퀴 시간.
## 값은 tools/anim/giant_clips.gd의 GAITS와 같아야 한다(시험 test_boss_manner가 맞춰 봄).
const SPEED := {"g_walk": 0.754, "g_run": 2.035, "g_back": 0.593, "g_side_l": 0.496, "g_side_r": 0.496,
	"gf_walk": 1.1, "gf_back": 0.857, "gf_side_l": 0.758, "gf_side_r": 0.758}


static func gait_speed(nm: String) -> float:
	return float(SPEED.get(nm, 1.0))
