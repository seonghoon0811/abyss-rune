"""창·직업 고르기에서 크게 서 있는 자세(g1.3.397) — show_b·show_h·show_m (고리).

계기: 성훈 님 12-23 23:35 캐릭터 창 시안을 보고 「검 들고 있는 것도 너무 꼴보기 싫어」, 23:40 「병신같이 검 들고 있는 거 정보창에 갖다 붙이고」.
시안은 gs_idle(대검을 한 손에 늘어뜨려 칼끝이 앞 땅으로, 어깨가 굽은 서기)을 썼다 — 게임 안에서도 안 쓰는 옛 동작.

몸은 실제 사람 서기 기록(100STYLE 「Proud」·「Wide legs」·「Strutting」 서기, 숨·무게 옮김이 살아 있음)을 쓰고,
무기와 손 자리만 얹는다. 직업마다 자세가 다르다:
- 파수꾼: 대검을 몸 오른쪽 앞 땅에 꽂아 세우고(칼끝이 땅에 3cm 박힘) 오른손으로 자루를 짚음, 왼 주먹은 허리에.
  발은 어깨보다 넓게, 골반은 칼 쪽으로 12° 돌고 가슴은 앞으로 되돌려 폄, 턱을 조금 듦.
  참고(자세만): 로스트아크 버서커·슬레이어 캐릭터 선택 화면(대검을 땅에 꽂고 짚음), 다크 소울 「검을 꽂은 기사」.
- 길잡이: 활을 왼손에 쥐어 몸 왼 옆에 세워 늘어뜨리고(위 끝은 어깨 높이, 아래 끝은 무릎 아래), 오른손은 가슴 앞 띠를 쥠.
  한 다리에 무게를 실은 서기(Strutting), 골반은 활 쪽으로 돌고 머리는 정면.
  참고(자세만): 로스트아크 데빌헌터·호크아이 선택 화면, 검은사막 레인저 대기(활을 옆에 늘어뜨림).
- 점등사: 지팡이 물미를 오른발 옆 땅에 짚어 곧게 세우고 오른손은 가슴 높이에서 쥠(등롱이 머리 위), 왼손은 가슴 앞에서
  손바닥을 위로 펴 빛을 받쳐 듦. 가슴을 편 서기(Proud), 턱을 조금 듦.
  참고(자세만): 로스트아크 소서리스·바드 선택 화면, 검은사막 위자드 대기(지팡이를 세워 짚음).

  cd game/tools/assets/forge && python3 show.py [--dry]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import motion_forge as M  # noqa: E402
import numpy as np  # noqa: E402
import hurt as H  # noqa: E402

BANK = os.environ.get("MOTION_BANK", "/mnt/project-files/motion-1223/bank/motion_bank.glb")
LOOP = 4.0          ## 고리 길이(초)
SP = ["spine_01", "spine_02", "spine_03"]
PALM_L = np.array([0.947, -0.06, 0.011])   ## 왼손 국소 손바닥 쪽(l_idle에서 늘어뜨린 손바닥이 허벅지를 봄으로 확인)
FING_L = np.array([0.007, 0.113, 0.007]) / 0.1134   ## 왼손 국소 손가락 쪽


def open_hand(c, side, w):
    """손가락을 곧게 폄(쉬는 자세 회전 쪽으로 w만큼) — 펼친 손바닥이 갈퀴처럼 굽어 보이지 않게."""
    out = c.copy()
    for b in (M.FINGERS_L if side == "l" else [f.replace("_l", "_r") for f in M.FINGERS_L]):
        r0, _ = M._rest(b)
        out.rot[b] = M.qslerp(c.rot[b], np.repeat(np.asarray(r0)[None], c.T, 0), np.full(c.T, w))
    return out


def body(name, t0):
    """서기 기록 LOOP초를 잘라 고리로(끝 0.6초를 처음으로 섞음)."""
    c = M.seg(M.load(name, BANK), t0, t0 + LOOP + 0.6)
    c = M.loopify(c, 0.6)
    return M.seg(c, 0.0, LOOP)


def const(v):
    return [(0.0, tuple(v)), (LOOP, tuple(v))]


def constw(v, w=1.0):
    return [(0.0, tuple(v), w), (LOOP, tuple(v), w)]


def feet(c, l_off, r_off):
    c = H.step(c, "l", const(l_off))
    return H.step(c, "r", const(r_off))


def show_b():
    c = body("b_wide_stand", 0.5)
    c = feet(c, (-0.1, 0.0, 0.04), (0.06, 0.0, -0.04))     # 0.75m 벌린 발을 0.58m로, 오른발 조금 뒤
    c = M.turn(c, "pelvis", const((0.0, -10.0, 0.0)))      # 골반을 칼 쪽(오른쪽)으로
    c = M.turn_spread(c, SP, const((-9.0, 8.0, 0.0)))      # 가슴을 펴고 앞으로 되돌림
    c = M.turn(c, "neck_01", const((-6.0, 0.0, 0.0)))
    c = M.turn(c, "Head", const((-8.0, 3.0, 0.0)))        # 턱을 듦
    c = M.sink(c, const((0.0, -0.03, 0.0)))
    # 대검(왼손이 자루로 가는 두 손 쥠은 끔 — CharacterModel.ONE_HAND): 칼끝을 오른발 바깥 앞 땅에 꽂아 거의 곧게(몸 쪽으로 9°) 세우고 자루를 오른손으로 짚음 — 몸을 가리지 않게 몸 옆에
    tip = np.array([-0.6, -0.03, 0.42])
    d = H._u(np.array([-0.2, -0.96, 0.2]))
    palm = tip - d * H.SWORD_TIP
    c = H.sword_plant(c, const(palm), const(d), [(0.0, 1.0), (LOOP, 1.0)], left=False, pole=(-0.6, -1.0, -0.3))
    c = H.grip_elbow(c, "r", np.ones(c.T), it=1)
    c = M.copy_fingers(c, "r", M.load("gs_idle"), 0.0)
    # 왼 주먹을 허리에(팔꿈치는 옆 뒤로)
    c = H.arm(c, "l", constw((0.25, 1.02, 0.02)), pole=(1.0, 0.3, -0.6))
    c = H.fist(c, "l", [(0.0, 1.0), (LOOP, 1.0)])
    return c


def show_h():
    c = body("b_strut_stand", 1.0)
    c = feet(c, (0.04, 0.0, 0.05), (-0.04, 0.0, -0.03))
    c = M.turn(c, "pelvis", const((0.0, 10.0, 0.0)))       # 골반을 활 쪽(왼쪽)으로
    c = M.turn_spread(c, SP, const((-7.0, -6.0, 0.0)))
    c = M.turn(c, "neck_01", const((-4.0, 0.0, 0.0)))
    c = M.turn(c, "Head", const((-6.0, 6.0, 0.0)))        # 머리는 활 쪽으로 조금
    # 활: 왼손에 쥐어 몸 왼 옆에 세움(위 끝 앞으로 14°, 바깥으로 6°)
    # 쥔 주먹 구멍은 아래팔과 거의 직각이라(활 쥔 원뿔 75°) 팔을 곧게 늘어뜨리면 활이 앞으로 눕는다 → 팔꿈치를 굽혀 아래팔을 앞 아래로
    g = np.array([0.29, 1.04, 0.2])
    ax = H._u(np.array([0.1, 0.9, 0.42]))
    for _ in range(3):
        c = H.aim_weapon(c, "h", np.repeat(ax[None], c.T, 0), [(0.0, 1.0), (LOOP, 1.0)])
        c = H.put_grip(c, "l", M_A.BOW_GRIP, np.repeat(g[None], c.T, 0), np.ones(c.T), (0.5, -1.0, -0.4))
        c = H.grip_elbow(c, "l", np.ones(c.T), it=1)
    c = H.aim_weapon(c, "h", np.repeat(ax[None], c.T, 0), [(0.0, 1.0), (LOOP, 1.0)])
    c = M.copy_fingers(c, "l", M.load("h_idle"), 0.0)
    # 오른손은 허리에 얹음(팔꿈치는 옆 뒤로)
    c = H.arm(c, "r", constw((-0.24, 1.03, 0.03)), pole=(-1.0, 0.3, -0.6))
    return c


def show_m():
    c = body("b_proud_stand", 0.5)
    c = feet(c, (0.06, 0.0, 0.04), (-0.08, 0.0, 0.0))
    c = M.turn(c, "pelvis", const((0.0, 8.0, 0.0)))
    c = M.turn_spread(c, SP, const((-8.0, -4.0, 0.0)))
    c = M.turn(c, "neck_01", const((-5.0, 0.0, 0.0)))
    c = M.turn(c, "Head", const((-7.0, -3.0, 0.0)))
    # 지팡이: 물미를 오른발 옆 앞 땅에, 오른손은 가슴 높이(등롱이 머리 위)
    c = H.staff_plant(c, const((-0.44, 0.0, 0.2)), const((-0.36, 1.27, 0.14)), [(0.0, 1.0), (LOOP, 1.0)])
    c = H.grip_elbow(c, "r", np.ones(c.T), it=1)
    c = M.copy_fingers(c, "r", M.load("l_idle"), 0.0)
    # 왼손: 몸 앞 왼쪽 옆구리 높이에서 손바닥을 위로 펴 빛을 받쳐 듦(팔꿈치는 몸 옆, 손가락은 앞 바깥으로 곧게 폄)
    c = H.arm(c, "l", constw((0.3, 1.12, 0.3)), pole=(1.0, -1.0, -0.2))
    c = M.orient(c, "hand_l", PALM_L, const((0.05, 1.0, 0.1)), FING_L, const((0.35, 0.1, 1.0)))
    c = open_hand(c, "l", 0.8)
    return c


M_A = H.A
OUT = {"show_b": show_b(), "show_h": show_h(), "show_m": show_m()}

if __name__ == "__main__":
    for k, v in OUT.items():
        cls = k[-1]
        a, b = H.weapon_ends(v, cls)
        wd = H.wrist_deg(v, H.HAND[cls])
        print(f"{k} {v.length:.2f}초  무기 끝 {np.round(a[0], 2)} {np.round(b[0], 2)}  가장 낮음 {min(a[:, 1].min(), b[:, 1].min()):+.3f}  손목 최대 {wd.max():.0f}°")
    if "--dry" not in sys.argv:
        M.write(OUT)
