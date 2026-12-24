"""몸가짐 바로잡기(12-24): 기록 사이트와 사람마다 쉬는 자세 기준이 달라, 옮겨 온 동작의 고개가 30~40° 젖혀지거나 숙고
골반이 발보다 앞으로 나가 있었다. 동작의 까딱임은 그대로 두고, 가운데 자세만 사람이 서는 범위로 옮긴다.

life_moves.make가 기록에서 온 동작마다 부른다. 재는 것(°): gaze = 얼굴이 아래를 보는 각, roll = 갸우뚱, yaw = 골반에 견준 고개 돌림, chest = 가슴 숙임.
"""
from __future__ import annotations

import numpy as np

import mocap as M
import motion_forge as F

STYLE_BIAS = 26.0        ## 100STYLE은 담담히 선 사람(Neutral)도 고개가 이만큼 더 숙어 있다
LEAN = 0.05              ## 서 있을 때 골반이 두 발목 가운데보다 이만큼 앞(m)
SOFT = 42.0              ## 가운데에서 고개가 끄덕이는 폭(°)의 끝

WORK = {f"l_{n}" for n in ("mix knead slice sew wash wipe paint saw tap eat eat_b search push_work sweep_b dig plant scoop pry tidy baby pick pick_f "
                          "squat_pick lift_box lift_box_f pay chest cold cold_b sip sip_b").split()}
LOW = {f"l_{n}" for n in ("walk_sad walk_down walk_gloom walk_ache walk_hurt walk_limp walk_belly walk_old walk_aged walk_monk walk_shy walk_drag run_aged "
                         "wait_gloom wait_old wait_aged wait_monk cry cry_b chair_weep crouch_fear chair_think chair_chin upset").split()}
UP = {"l_wait_sky"}
KEEP = {"l_crouch", "l_crouch_b", "l_guard_face", "l_bow", "l_comfort_kneel", "l_up_ground", "l_run_cover"}     ## 고개를 일부러 묻는 동작


def spec(name: str, artist: bool) -> tuple:
    """(고개 낮은 끝, 높은 끝, 가슴 낮은 끝, 높은 끝)."""
    if artist:                       # 작가가 만든 동작은 숙인 각이 뜻한 것 → 젖혀진 것만 고친다
        return 0, 90, -3, 90
    if name.startswith("l_wary"):
        return 0, 13, 4, 26
    if name in UP:
        return -32, -14, -4, 8
    if name in WORK:
        return 16, 40, 2, 60
    if name in LOW:
        return 16, 34, 4, 30
    if name.startswith(("l_run", "l_trot", "l_dash")):
        return 2, 14, 6, 22
    if name.startswith("l_play"):
        return -6, 16, 0, 40
    return 0, 13, 0, 13


def _rel(c: F.Clip, G: dict, b: str) -> np.ndarray:
    """쉬는 자세에서 돌아간 만큼(모델 공간)."""
    return F.qmul(G[b], np.repeat(F.qinv(M._rest()[0][b])[None], c.T, 0))


def _ax(q: np.ndarray, v) -> np.ndarray:
    return F.qrot(q, np.repeat([np.asarray(v, float)], len(q), 0))


def angles(c: F.Clip) -> dict:
    G, P = F.fk(c)
    h, s = _rel(c, G, "Head"), _rel(c, G, "spine_03")
    z, x = _ax(h, (0, 0, 1)), _ax(h, (1, 0, 0))
    yaw = np.degrees(np.arctan2(z[:, 0], z[:, 2])) - F.hip_yaw(c)
    feet = (P["foot_l"] + P["foot_r"]) * 0.5
    y = -np.radians(F.hip_yaw(c)) * 0.5
    q = np.concatenate([M.UP[None] * np.sin(y)[:, None], np.cos(y)[:, None]], -1)
    return dict(gaze=-np.degrees(np.arcsin(np.clip(z[:, 1], -1, 1))), roll=np.degrees(np.arcsin(np.clip(x[:, 1], -1, 1))),
                yaw=(yaw + 180) % 360 - 180, chest=-np.degrees(np.arcsin(np.clip(_ax(s, (0, 0, 1))[:, 1], -1, 1))), off=F.qrot(q, P["pelvis"] - feet))


def bend(c: F.Clip, bones: list, pitch, roll=0.0, yaw=0.0) -> F.Clip:
    """bones를 저마다의 옆 축·앞 축으로 나눠 굽힌다(+ = 숙임). 돌아본 채여도 제 얼굴 쪽으로 숙는다."""
    par = F._parent_names()
    n = len(bones)
    pitch, roll, yaw = (np.broadcast_to(np.asarray(v, float), (c.T,)) / n for v in (pitch, roll, yaw))
    for b in bones:
        G, _ = F.fk(c)
        q = _rel(c, G, b)
        d = np.stack([F.qmul(F.qaxis((1, 0, 0), p), F.qaxis((0, 0, 1), r)) for p, r in zip(pitch, roll)])
        y = np.stack([F.qaxis((0, 1, 0), v) for v in yaw])
        now = F.qmul(F.qmul(y, F.qmul(q, d)), np.repeat(M._rest()[0][b][None], c.T, 0))
        c = c.copy()
        c.rot[b] = F.qnorm(F.qmul(F.qinv(G[par[b]]), now))
    return c


def settle(name: str, c: F.Clip, style: bool, stands: bool, artist: bool = False, v: float = 0.0) -> F.Clip:
    if name in KEEP:
        return c
    lo, hi, clo, chi = spec(name, artist)
    mid = float(np.median(angles(c)["chest"]))
    fix = float(np.clip(mid, clo, chi)) - mid
    if abs(fix) > 0.5:
        c = bend(c, ["spine_01", "spine_02", "spine_03"], fix)
    neck = ["neck_01", "Head"]
    for turn in range(2):
        a = angles(c)
        m = float(np.median(a["gaze"]))
        want = float(np.clip(m - (STYLE_BIAS if style and turn == 0 else 0.0), lo, hi))
        dev = a["gaze"] - m
        roll, yaw = float(np.median(a["roll"])), float(np.median(a["yaw"]))
        c = bend(c, neck, want + SOFT * np.tanh(dev / SOFT) - a["gaze"], -roll, np.clip(yaw, -12, 12) - yaw if stands else 0.0)
    if stands or v > 0:       # 골반이 발 위에 오도록 두 발을 같은 만큼 옮긴다(발은 미끄러지지 않는다)
        off = np.median(angles(c)["off"], axis=0)
        x = float(off[0]) - float(np.clip(off[0], -0.05, 0.05))
        x *= stands
        z = float(off[2]) - float(np.clip(off[2], LEAN - 0.05 if stands else -1.0, LEAN + (0.02 if v < 2.5 else 0.08)))
        if np.hypot(x, z) > 0.01:
            y = np.radians(float(np.median(F.hip_yaw(c))))
            d = np.array([x * np.cos(y) + z * np.sin(y), 0.0, -x * np.sin(y) + z * np.cos(y)])
            _, P = F.fk(c)
            for s in "lr":
                c = M.legs(c, s, P[f"foot_{s}"] + d)
    return c


def note(c: F.Clip) -> str:
    a = angles(c)
    m = {k: np.median(v, axis=0) for k, v in a.items()}
    return f"고개 {m['gaze']:.0f}({a['gaze'].min():.0f}~{a['gaze'].max():.0f}) 기울 {m['roll']:.0f} 돌림 {m['yaw']:.0f} 가슴 {m['chest']:.0f} 골반 {m['off'][0]:+.2f},{m['off'][2]:+.2f}"
