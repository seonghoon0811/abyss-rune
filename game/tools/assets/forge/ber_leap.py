"""파수꾼 R 살별(b_leap_slam, g1.3.381) — 뛰어올라 내려앉으며 내려찍기.

  cd game/tools/assets && python3 forge/ber_leap.py [--write]

옛 판은 작가 동작 m_jump_attack을 그대로 썼다. 그 동작은 오른발이 1.13초에 먼저 땅에 닿고 칼은 1.30초에 땅을 찍는다.
규칙(살별 leap_from 0.1 ~ leap_to 0.52, 최대 7.5m)은 칼 찍기(0.54초) 직전까지 몸을 옮기므로, 발이 땅에 닿은 뒤에도 몸이
0.09초 더 미끄러졌다(게임 안 발 기록 초속 7m, 멀리 뛰면 17m — 「발 댄 채 미끄러짐」).
고침 = 윗몸(칼 휘두름)은 그대로 두고, 다리·골반만 시간을 휘어 공중에 더 오래 머물게 한다:
  뛰어오름 0.55초는 그대로 · 발이 땅에 닿는 순간(원래 1.13초)을 1.26초로 · 무릎으로 받는 끝(원래 1.32초)을 1.36초로.
그래서 내려앉음과 칼 찍기가 거의 같이 온다(디아블로식 뛰어 찍기). ActorView 살별 warp가 1.26초를 규칙 0.52초에 맞춘다.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import motion_forge as M  # noqa: E402
import numpy as np  # noqa: E402

SRC = "m_jump_attack"
TAKEOFF = 0.55      # 발이 뜨는 때(그대로)
LAND_SRC = 1.13     # 원래 첫 발이 닿는 때
LAND = 1.26         # 새로 닿는 때
ABSORB_SRC = 1.32   # 원래 가장 낮게 웅크린 때
ABSORB = 1.36


def build() -> M.Clip:
    src = M.load(SRC)
    end = float(src.length)
    legs = M.warp(src, [(0.0, 0.0), (TAKEOFF, TAKEOFF), (LAND, LAND_SRC), (ABSORB, ABSORB_SRC), (end, end)])
    return M.splice(src, legs, M.LEGS, b_time="same")


def probe(c: M.Clip) -> None:
    _, P = M.fk(c)
    for i in range(0, c.T, 2):
        t = c.times[i]
        if 0.45 <= t <= 1.5:
            print(f"  {t:.2f} 발 왼 {P['foot_l'][i][1]:.2f} 오른 {P['foot_r'][i][1]:.2f} · 골반 {P['pelvis'][i][1]:.2f} · 오른손 높이 {P['hand_r'][i][1]:.2f}")


if __name__ == "__main__":
    out = {"b_leap_slam": build()}
    probe(out["b_leap_slam"])
    if "--write" in sys.argv:
        M.write(out)
