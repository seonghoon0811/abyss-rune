#!/usr/bin/env python3
"""지도 데이터 만들기: game/data/maps/*.json + 위에서 본 미리보기 PNG.

지도는 '걸을 수 있는 모양(areas)'의 합집합에서 '막힌 모양(blocks)'을 뺀 것.
좌표 = 미터, x = 동쪽(화면 오른쪽), y = 남쪽(화면 아래). 북쪽(화면 위)이 -y.
모양: circle{c,r} · rect{min,max} · poly{pts} · path{pts,w}(폭 w인 길, 꺾이는 곳은 둥글게)
기준: 프로젝트 claude/쿼터뷰-Q3-기준서.md 3장(큰길·샛길 4개 이상·고리 2개 이상·열린 곳 2곳 이상·랜드마크·던전 방 5 + 고리 1).

사용: python3 game/tools/maps/build_maps.py [--preview /tmp/maps]
"""
import json, math, os, random, sys

import abbey_maps
import ash_mid
import ash_rest
import field_index
import chain_maps
import forest_maps
import forest_story
import chain_story
import gate_story
import hama_story
import cathedral_story
import hama_favors
import cog_story
import rift_story
import seal_story
import hut_story
import glim_story
import ash_west
import field_between
import bulwark_maps
import crypt_maps
import deep_maps
import heama_maps
import glim_maps
import minster_maps
import outer_maps
import cog_maps
import realm_maps
import last_maps
import rift_more
import hold_maps
import grow
import scenery
from shapely.geometry import Point
from shapely.ops import nearest_points, unary_union
import first_sight, last_lamp, last_room, low_mix, own_room, pave, room_sets, stele_mix, tree_mix, water
import spring_maps
import debris
import lean
import walk_gaps
import settle_maps

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, '..', '..', 'data', 'maps'))


def circle(c, r, look, **kw): return dict(shape='circle', c=list(c), r=r, look=look, **kw)
def rect(mn, mx, look, **kw): return dict(shape='rect', min=list(mn), max=list(mx), look=look, **kw)
def poly(pts, look, **kw): return dict(shape='poly', pts=[list(p) for p in pts], look=look, **kw)
def path(pts, w, look, **kw): return dict(shape='path', pts=[list(p) for p in pts], w=w, look=look, **kw)


def blob(c, r, look, phase=0.0, **kw):
    """울퉁불퉁한 빈터(동그란 구석 대신, g1.3.43): 반지름에 부드러운 물결 두 개를 겹친 다각형. phase로 모양을 바꾼다."""
    pts = []
    for k in range(20):
        a = k / 20 * math.tau
        f = 1.0 + 0.14 * math.sin(3 * a + phase) + 0.07 * math.sin(5 * a + phase * 1.7 + 1.0)
        pts.append((round(c[0] + math.cos(a) * r * f, 2), round(c[1] + math.sin(a) * r * f, 2)))
    return poly(pts, look, **kw)


# ---------------------------------------------------------------- 꾸밈 도우미
def ruin(pts, h, w=0.8):
    """무너진 돌벽(막힘): 꺾은선을 따라 벽 조각을 세운다. h = 남은 높이(m) → 화면이 벽 조각 종류를 고른다
    (3.2 이상 높은 벽·창 벽 / 1.8 이상 반쯤 남은 벽 / 그 밑 낮은 담). 카메라 쪽(남·동) 벽은 낮게 적는다."""
    return path(pts, w, 'ruin', h=h)


def prop(m, at, yaw=45, **kw):
    """꾸밈 소품. yaw = 앞면이 보는 방향(도, 45 = 카메라 쪽). r을 주면 그 반지름만큼 막힌다."""
    return dict(m=m, at=[round(at[0], 2), round(at[1], 2)], yaw=yaw, **kw)


def rot_rect(c, lx, lz, yaw, look='prop', h=3.0):
    """모델 발자국(모델 좌표 x 범위 lx, 앞뒤 z 범위 lz)을 yaw(도)만큼 돌려 지도에 놓은 막힌 다각형.
    화면(map_view)과 같은 회전: 모델 앞(+z) → 지도 (sin yaw, cos yaw)."""
    a = math.radians(yaw); ca, sa = math.cos(a), math.sin(a)
    pts = [(c[0] + x * ca + z * sa, c[1] - x * sa + z * ca) for x, z in
           ((lx[0], lz[0]), (lx[1], lz[0]), (lx[1], lz[1]), (lx[0], lz[1]))]
    return poly([(round(x, 2), round(y, 2)) for x, y in pts], look, h=h)


def hollow(c, lx, lz, yaw, t, door, h):
    """들어갈 수 있는 집(g1.3.44): 발자국 테두리만 벽(두께 t)으로 막고 앞벽(+z)의 문 자리(모델 x 구간 door)는 비운다."""
    (x0, x1), (z0, z1) = lx, lz
    out = [rot_rect(c, (x0, x1), (z0, z0 + t), yaw, h=h),            # 뒷벽
           rot_rect(c, (x0, x0 + t), (z0, z1), yaw, h=h),            # 왼벽
           rot_rect(c, (x1 - t, x1), (z0, z1), yaw, h=h)]            # 오른벽
    if door[0] > x0 + t:
        out.append(rot_rect(c, (x0, door[0]), (z1 - t, z1), yaw, h=h))
    if door[1] < x1 - t:
        out.append(rot_rect(c, (door[1], x1), (z1 - t, z1), yaw, h=h))
    return out


def along(pts, s, off=0.0):
    """꺾은선 위 거리 s(m) 지점을 진행 방향 왼쪽(+)/오른쪽(-)으로 off만큼 민 점."""
    for i in range(len(pts) - 1):
        ax, ay = pts[i]; bx, by = pts[i + 1]
        L = math.hypot(bx - ax, by - ay)
        if s <= L or i == len(pts) - 2:
            t = min(1.0, s / L)
            nx, ny = (by - ay) / L, -(bx - ax) / L   # 왼쪽 법선(y가 남쪽인 좌표)
            return (ax + (bx - ax) * t + nx * off, ay + (by - ay) * t + ny * off)
        s -= L
    return pts[-1]



# ---------------------------------------------------------------- 잿불 야영지(field_01 서쪽 끝)
# 담 안 마당 x -30.6..1, y -27.6..1.6. 카메라는 남동쪽에서 북서쪽을 본다 → 북·서쪽(화면 위)은 높은 것,
# 남쪽(카메라 쪽)은 낮은 담. 한가운데 룬 횃불(바이블 3-2 「잿불」) → 동쪽 문까지 등불 통로.
CAMP_TORCH = (-14.0, -12.0)
CAMP_SPAWN = (-9.6, -9.8)
CAMP_FIRE = (-20.6, -4.0)      # g1.3.77: 고대 고리 바깥(반지름 8.5m)으로 — 모닥불 둘레 = 캐릭터 고르는 자리(바이블 3-2)
CAMP_TENT = (-4.6, -5.6)       # 가면 쓴 행상인의 천막(고리 동남쪽, 큰 문 길 남쪽)
CAMP_TENT_YAW = 60.0            # 앞이 동남동 = 카메라 쪽(카메라는 지도 +x+y 쪽 45°에서 봄). 고리 가운데를 보게 두면
                                # 카메라엔 덮개·뒤 천만 보였다 — 쿼터뷰에선 고리 남동쪽 시설은 카메라 쪽으로 연다
ARCHIVE = ((-26.6, -12.5), 90)
SMITHY = ((-24.6, -22.2), 40)


def local_at(c, yaw, x, z):
    """모델 좌표(x, 앞 z)를 지도로(rot_rect와 같은 회전: 모델 앞 +z → 지도 (sin yaw, cos yaw))."""
    a = math.radians(yaw)
    return (round(c[0] + x * math.cos(a) + z * math.sin(a), 2), round(c[1] - x * math.sin(a) + z * math.cos(a), 2))


def camp_blocks():
    """담(요새 담 = 고대 석재·옛 돌 기초 + 말뚝 + 걷는 판, 남쪽은 낮은 담)과 건물 발자국. 모양·크기는 camp_kit2.py와 맞춘다."""
    return [
        rect((-31.2, -28.2), (-7.0, -27.0), 'fort_wall', h=3.9),                   # 북(북문 서쪽, g1.3.62)
        rect((-1.0, -28.2), (1.6, -27.0), 'fort_wall', h=3.9),                     # 북(북문 동쪽)
        rect((-7.15, -28.5), (-5.35, -26.7), 'prop', h=5.0),                       # 북문 망루 기초 둘
        rect((-2.65, -28.5), (-0.85, -26.7), 'prop', h=5.0),
        rect((-31.2, -28.2), (-30.0, -9.1), 'fort_wall', h=3.9),                    # 서(서문 북쪽, g1.3.363 서쪽 고갯길에서 들어오는 문)
        rect((-31.2, -2.9), (-30.0, 2.2), 'fort_wall', h=3.9),                      # 서(서문 남쪽)
        rect((-31.4, -9.15), (-29.6, -7.35), 'prop', h=5.0),                        # 서문 망루 기초 둘
        rect((-31.4, -4.65), (-29.6, -2.85), 'prop', h=5.0),
        # 남(g1.3.186, 성훈 님 지적 25 「앞쪽만 튼튼한 성벽이고 모닥불 쪽은 무너진 낮은 돌 몇 개뿐 — 적이 다 들어올 구조」):
        # 예전엔 카메라 쪽이라 1.75m 낮은 담 → 다른 세 쪽과 같은 3.9m 요새 담(가림 처리로 담 뒤가 옅어짐) + 쪽문도 북문처럼 망루 기초 둘과 문
        rect((-31.2, 1.0), (-16.5, 2.2), 'fort_wall', h=3.9),                       # 남(쪽문 서쪽)
        rect((-10.5, 1.0), (0.4, 2.2), 'fort_wall', h=3.9),                         # 남(쪽문 동쪽)
        rect((-16.65, 0.7), (-14.85, 2.5), 'prop', h=5.0),                          # 쪽문 망루 기초 둘
        rect((-12.15, 0.7), (-10.35, 2.5), 'prop', h=5.0),
        rect((0.4, -28.2), (1.6, -15.1), 'fort_wall', h=3.9),                       # 동(문 북쪽)
        rect((0.4, -8.9), (1.6, 2.2), 'fort_wall', h=3.9),                          # 동(문 남쪽)
        rect((0.0, -15.15), (1.8, -13.35), 'prop', h=5.0),                          # 문 망루 기초 둘
        rect((0.0, -10.65), (1.8, -8.85), 'prop', h=5.0),
        # 모서리 망루 둘(g1.3.77: 고대 석재 받침 2.6m 위 통나무 망대). 남동 모서리는 카메라 바로 앞이라 6m 망루가
        # 행상 천막 자리를 통째로 가림(카메라 쪽 담을 낮게 둔 g1.3.62 규칙과 같은 까닭) → 두지 않음
        rect((-30.0, -27.0), (-28.2, -25.2), 'prop', h=7.0),
        rect((-30.0, -0.8), (-28.2, 1.0), 'prop', h=7.0),
    ] + hollow((-13.5, -23.4), (-4.8, 4.8), (-2.6, 2.58), 0, 0.6, (-0.98, 0.98), 4.4) + [      # 숙소(앞 = 남, 들어감)
    ] + hollow(ARCHIVE[0], (-2.82, 2.82), (-2.42, 2.42), ARCHIVE[1], 0.62, (-2.12, -0.05), 3.1) + [  # 기록실(앞 = 동, 들어감)
        # 집 안 가구(camp_kit2와 맞춤): 숙소 탁자·짐 선반, 기록실 책상·두루마리 선반
        rot_rect((-13.5, -23.4), (2.5, 3.7), (-0.3, 0.5), 0, h=0.7),
        rot_rect((-13.5, -23.4), (-4.2, -3.7), (-0.45, 1.25), 0, h=1.8),
        rot_rect(ARCHIVE[0], (0.3, 1.6), (-0.65, 0.3), ARCHIVE[1], h=0.9),
        rot_rect(ARCHIVE[0], (-0.5, 1.7), (-1.8, -1.32), ARCHIVE[1], h=1.9),
        rot_rect(ARCHIVE[0], (1.5, 2.6), (2.5, 3.05), ARCHIVE[1], h=1.8),          # 해독 중인 고대 비석
        rot_rect(ARCHIVE[0], (0.85, 1.55), (3.2, 3.9), ARCHIVE[1], h=1.4),         # 청록 결정 렌즈 삼발이
        rot_rect((-13.5, -23.4), (-5.1, -4.4), (-1.4, 0.9), 0, h=1.0),            # 숙소 서쪽 벽에 기댄 장작
        rot_rect((-13.5, -23.4), (4.5, 5.35), (-1.45, -0.55), 0, h=5.0),          # 숙소 굴뚝
        rot_rect(SMITHY[0], (-2.7, 2.7), (-2.2, 2.0), SMITHY[1], h=4.3),           # 대장간(앞 = 남동)
        rot_rect(SMITHY[0], (-2.35, -1.55), (1.9, 2.65), SMITHY[1], h=1.0),        # 룬 핵 조각 받침
        rot_rect((-7.4, -1.6), (-3.1, 1.5), (-1.0, 1.0), 188, h=2.2),              # 행상 수레(천막 뒤, 끌채가 동쪽)
        rot_rect(CAMP_TENT, (-1.85, 1.85), (-1.3, 0.9), CAMP_TENT_YAW, h=2.5),     # 가면 쓴 행상인의 천막(판매대 앞까지)
        rot_rect((-1.1, -24.4), (-0.85, 0.85), (-0.55, 0.45), -90, h=1.0),         # 순례자의 제단
        rect((-27.4, -2.1), (-23.0, 0.7), 'prop', h=0.5),                          # 텃밭
    ]


def camp_props():
    tx, ty = CAMP_TORCH
    fx, fy = CAMP_FIRE
    out = [
        # 고대 룬 고리(g1.3.77, 지름 17m — 걷는 바닥): 땅에 반쯤 묻힌 고대 기관. 가운데 룬 핵 위에 피운 불 = 룬 횃불
        prop('camp_ring', CAMP_TORCH, 0, sunk=True),
        prop('camp_hearth', CAMP_TORCH, 10, r=2.05, h=1.3, fire=True, sunk=True),
        prop('camp_lodge', (-13.5, -23.4), 0, sunk=True),
        prop('archive_hut', ARCHIVE[0], ARCHIVE[1], sunk=True),
        prop('smithy', SMITHY[0], SMITHY[1], forge=True, sunk=True),
        prop('merchant_tent', CAMP_TENT, CAMP_TENT_YAW, sunk=True),
        prop('merchant_wagon', (-7.4, -1.6), 188),
        prop('camp_well', (-6.2, -20.4), 20, r=1.35, h=2.7),
        prop('weapon_rack', (-21.6, -17.6), 30, r=0.7, h=2.6),
        prop('pilgrim_shrine', (-1.1, -24.4), -90, sunk=True),
        prop('fort_tower', (-29.1, -26.1), 45, sunk=True),
        prop('fort_tower', (-29.1, 0.1), 135, sunk=True),
        prop('sacks', (-1.2, -0.4), 200, r=0.6, h=0.8),
        # 모닥불 + 무너진 고리 돌을 뉘인 자리 둘(g1.3.207). 불가에 모여 앉는 풍경은 게임 전체에서 여기 하나만 둔다
        prop('fire_pit', CAMP_FIRE, 0, w=1.6, r=0.9, h=0.5, fire=True),
        prop('st_ringseat', (fx - 1.99, fy - 0.2), 0, r=0.45, h=0.5),
        prop('st_ringseat', (fx + 0.3, fy - 1.98), 0, r=0.45, h=0.5),
        # 등불 통로: 통로 양옆 룬 등불(빛 없이 결정만 밝힘 — 둘레는 횃불·문 횃불 빛이 덮는다)
        prop('rune_lamp', (-5.2, -14.9), 45, r=0.45, h=2.6, lit=True, glow_only=True),
        prop('rune_lamp', (-5.2, -9.1), 45, r=0.45, h=2.6, lit=True, glow_only=True),
        # 짐: 천막·수레 둘레 · 대장간 옆 · 숙소 문 옆
        prop('crate', (-2.4, -2.2), 20, w=0.9, r=0.5, h=0.9), prop('barrel', (-3.4, -0.5), 0, w=0.7, r=0.4, h=1.0),
        prop('barrel', (-10.6, -1.4), 0, w=0.7, r=0.4, h=1.0), prop('crate', (-11.2, -0.1), 60, w=0.9, r=0.5, h=0.9),
        prop('barrel', (-22.4, -26.4), 0, w=0.7, r=0.4, h=1.0), prop('crate', (-28.4, -18.6), 15, w=1.0, r=0.6, h=1.0),
        prop('crate', (-28.6, -20.0), 40, w=0.8, r=0.5, h=0.8),
        prop('barrel', (-9.2, -20.6), 0, w=0.7, r=0.4, h=1.0), prop('crate', (-7.6, -26.0), 10, w=0.9, r=0.5, h=0.9),
        prop('barrel', (-22.4, 0.2), 0, w=0.7, r=0.4, h=1.0),
        prop('lantern', (-22.6, -2.0), 0, w=0.35),
        # 살림(g1.3.24 · g1.3.77): 장작더미, 가죽 말리는 틀, 솥 걸이, 짐 자루, 깃발, 대장간 곁 룬 광석, 빨래 줄, 텃밭
        prop('firewood', (-20.4, -19.8), 40, r=0.8, h=0.8),
        prop('firewood', (-28.7, -16.6), 80, r=0.8, h=0.8),        # g1.3.363 서문 길에서 비켜 놓음(가죽 틀·빨래 줄도)
        prop('hide_rack', (-19.4, 0.1), 180, r=0.5, h=2.0),
        prop('cauldron', (-17.4, -1.4), 30, r=0.7, h=1.5),
        prop('sacks', (-2.3, -7.9), 20, r=0.6, h=0.8),
        prop('sacks', (-7.4, -22.6), -40, r=0.6, h=0.8),
        prop('banner_pole', (-5.8, -16.8), 45, r=0.35, h=3.0),
        prop('ore_pile', (-20.3, -25.9), 10, r=1.0, h=0.6, pool=[1.8, 100.55]),
        prop('laundry_line', (-26.0, -20.0 + 2.6), 0),
        prop('garden_rows', (-25.2, -0.7), 0, sunk=True),
        dict(prop('garden_rows', (-24.8, -3.3), 0, sunk=True), after='q_s01'),   # 「씨앗 한 줌」: 담 밑 봄보리 밭
        # 담 구석 잔해
        prop('rubble_a', (-0.6, -26.4), 0),
    ]
    # 룬 선돌: 고리 바퀴살 사이(22.5° + 45°k), 시작 자리 쪽(337.5°)은 비움. g1.3.84부터 스캔 바위를 세운 두 가지
    # (A rock_09 판 바위 1.65m · R02 룬 홈에 잿불빛, B rock_07 굵은 기둥 1.85m · 고대 청록 룬 — g1.3.84)를 번갈아 — 같은 돌 일곱 개가 되풀이되지 않게
    for i, deg in enumerate((22.5, 67.5, 112.5, 157.5, 202.5, 247.5, 292.5)):
        a = math.radians(deg)
        px, py = tx + math.cos(a) * 4.15, ty - math.sin(a) * 4.15
        yaw = math.degrees(math.atan2(-math.cos(a), math.sin(a)))     # 앞면(룬)이 불을 보게
        b = i % 2 == 1
        out.append(prop('rune_menhir_b' if b else 'rune_menhir', (round(px, 2), round(py, 2)), round(yaw, 1),
                        r=0.5 if b else 0.42, h=1.85 if b else 1.65, sunk=True))
    return out

def tied_mule(at, yaw, **g):
    """말뚝에 묶인 짐 노새(g1.3.210, tools/assets/animals_kit.py): 몸통 둘·여물통·말뚝 자리를 따로 막는다(가운데 하나로 막으면 머리와 여물통을 뚫고 지난다).
    yaw = 머리가 보는 쪽(지도 (sin, cos)). 여물통은 머리 앞 1.1m, 말뚝은 그 왼쪽."""
    s, c = math.sin(math.radians(yaw)), math.cos(math.radians(yaw))
    spot = lambda fwd, side: [round(at[0] + side * c + fwd * s, 2), round(at[1] - side * s + fwd * c, 2)]
    return [dict(m='animal', kind='mule', at=list(at), yaw=yaw, r=0.42, h=1.6, **g)] + [
        dict(m='blocker', at=spot(f, d), r=r, h=h, **g) for f, d, r, h in ((-0.55, 0.0, 0.42, 1.6), (0.55, 0.0, 0.36, 1.6), (1.09, 0.0, 0.42, 0.7), (1.34, 0.48, 0.2, 1.0))]


def camp_animals():
    """야영지 짐승(g1.3.91, 성훈 님 「주민·동물 추가」 · 시안 a06 유랑 상단의 말): 행상 수레 곁에 묶인 짐 노새(g1.3.210),
    까마귀 셋 — 지붕·담 위는 쿼터뷰에서 어두운 면에 묻혀 안 읽혀서, 불빛 받는 밝은 땅(행상 자루 곁·수레 등불 밑)과
    길가 통 뚜껑 위(y = 통 높이 0.87 × w 0.7/0.76)에 둔다. 막지 않음(r 없음).
    yaw = 머리가 보는 쪽(모델 앞 +z → 지도 (sin, cos)); 카메라가 남동쪽에서 보므로 북동(135)·남서(315)를 보면 옆모습."""
    # g1.3.285: 노새가 천막 그늘에서 선돌과 겹쳐 검은 덩어리로 보였다 → 수레 뒤 빈 마당으로 옮기고 여물통 곁에 등을 하나 놓는다
    return tied_mule([-9.6, -4.1], 315) + [
        prop('lantern', (-8.75, -2.95), 20, w=0.35, glow=[0.8, 0.65, 4.6, 'ember']),
        dict(m='animal', kind='crow', at=[-3.42, -0.5], yaw=128, y=0.8),
        dict(m='animal', kind='crow', at=[-1.6, -7.1], yaw=315),
        dict(m='animal', kind='crow', at=[-6.2, -5.5], yaw=140),
    ]


def npc(body, anim, at, face_to, hold=None, tint=None, phase=0.0, name=None, routine=None, look=None, size=1.0, after=None,
        lines=None, more=None, wear=None, coat=None, until=None, talk=None):
    """야영지 사람(g1.3.3): 몸·동작·자리, face_to = 바라보는 지점. 화면만(규칙은 r 0.4로 막힌 자리로만 안다).
    g1.3.40: routine = 바탕 동작 사이사이 돌려 가며 하는 동작들, look = [피부 rgb, 머리카락 rgb] 곱하는 색, size = 키 비율.
    g1.3.75: lines = 곁을 지나가면 머리 위에 하는 말(차례로), more = {구역 id: 그 거점을 되찾은 뒤 먼저 하는 말}."""
    face = round(math.degrees(math.atan2(face_to[1] - at[1], face_to[0] - at[0])), 1)
    d = dict(m='npc', at=[round(at[0], 2), round(at[1], 2)], body=body, anim=anim, face=face, r=0.4, h=1.8, phase=phase)
    if routine:
        d['routine'] = routine
    if look:
        d['look'] = look
    if size != 1.0:
        d['size'] = size
    if hold:
        d['hold'] = hold
    if tint:
        d['tint'] = tint
    if name:
        d['name'] = name
    if after:
        d['after'] = after   # g1.3.70: 이 구역(거점)을 해방한 뒤에만 보임 · g1.3.126: 부순 우리 id도
    if until:
        d['until'] = until   # g1.3.126: 이 우리를 부수면 사라짐(갇힌 사람)
    if lines:
        d['lines'] = lines
    if more:
        d['more'] = more
    if wear:
        d['wear'] = wear   # g1.3.77: 'mask' = 가면 쓴 행상인 · g1.3.87: 'beads' = 구슬 장신구(쉼표로 여럿)
    if coat:
        d['coat'] = coat   # g1.3.87: 외투·덧옷 색(camp_coat 재질에 곱함)
    if talk:
        d['talk'] = talk   # NPC 상호작용(기준서 v1): data/npcs.json people 키 — 말을 걸 수 있는 사람(좌클릭·G)
    return d


def haul(body, at, face_to, to, to_face, **kw):
    """두 자리 사이에서 상자를 옮기는 사람(12-23, 화면 = src/view/npc_work.gd)과 두 자리의 받침 상자. 받침은 선 자리 0.72m 앞."""
    d = npc(body, 'idle', at, face_to, **kw)
    out = [d]
    for c, f in ((at, face_to), (to, to_face)):
        a = math.atan2(f[1] - c[1], f[0] - c[0])
        out.append(prop('crate', (c[0] + math.cos(a) * 0.72, c[1] + math.sin(a) * 0.72), round(90 - math.degrees(a), 1), w=0.8, r=0.4, h=0.4))
        end = [round(c[0], 2), round(c[1], 2), round(math.degrees(a), 1)]
    d['carry'] = end
    return out


def lading(body, what, n, at, face_deg, to, to_deg, **kw):
    """짐 받침에 늘어놓은 짐(what = sack·hay·box, n개)을 손수레로 하나씩 나르는 사람(12-23, 화면 = src/view/npc_work.gd). at·to = 받침 앞과 수레 앞에 서는 자리,
    각 = 그 자리에서 보는 쪽(도, 0 = +x, 90 = +y). 두 자리 사이는 곧은 길이라 비어 있어야 한다."""
    ahead = lambda c, deg, far: (c[0] + math.cos(math.radians(deg)) * far, c[1] + math.sin(math.radians(deg)) * far)
    d = npc(body, 'idle', at, ahead(at, face_deg, 1.0), **kw)
    d['carry'] = [round(to[0], 2), round(to[1], 2), to_deg]
    d['load'] = dict(what=what, n=n)
    return [d, prop('st_pallet', ahead(at, face_deg, 0.72), 90 - face_deg, r=0.6, h=0.4), prop('st_handcart', ahead(to, to_deg, 0.8), 90 - to_deg, r=0.9, h=0.9)]


def drawing(body, well, side, **kw):
    """우물에서 물을 길어 곁의 물통에 붓는 사람(12-23, 화면 = src/view/npc_well.gd)과 우물·물통. side = 우물 가운데에서 사람이 선 쪽(도).
    사람은 둘레돌 앞 1.33m, 물통은 거기서 오른쪽 2.7m·바깥 1m. 우물은 넘어진 석판과 다리가 길을 막지 않게 돌려 놓는다."""
    a = math.radians(side)
    out, right = (math.cos(a), math.sin(a)), (math.sin(a), -math.cos(a))
    at_ = lambda r, o: (well[0] + right[0] * r + out[0] * o, well[1] + right[1] * r + out[1] * o)
    home, to = at_(0, 1.33), at_(2.7, 3.23)
    d = npc(body, 'idle', home, well, **kw)
    d['water'] = [round(well[0], 2), round(well[1], 2), round(to[0], 2), round(to[1], 2), round(((side + 180) + 180) % 360 - 180, 1)]
    return [d, prop('st_well', well, (103 - side) % 360, w=3.0, r=1.25, h=2.3), prop('st_trough', at_(2.7, 2.33), (90 - side) % 360, r=0.55, h=0.6)]


def rounds(body, stops, **kw):
    """할 자리를 옮겨 다니며 일하는 사람(12-23, 화면 = src/view/npc_rounds.gd). stops = [(서서 시작하는 동작, 자리, 볼 곳), …]. 자리 사이는 곧은 길이라 비어 있어야 한다."""
    d = npc(body, 'idle', stops[0][1], stops[0][2], **kw)
    d['rounds'] = [[m, round(c[0], 2), round(c[1], 2), round(math.degrees(math.atan2(f[1] - c[1], f[0] - c[0])), 1)] for m, c, f in stops]
    return d


def story_npcs(lamp=(27.0, -6.5), road=()):
    """1막 첫 장면의 사람들(g1.3.275, 시트 09 q_m01): 초소 길 꺼진 등불 곁의 등 고치는 남자(키난)와 어둠에 갇힌 세 사람.
    lamp = 꺼진 등불 자리, road = 등불에서 야영지 동문 앞까지의 길목(먼 것부터). walks = 조건이 켜지면 걸어가는 길(MapView). wild = 들판에 나와 있는 사람이라 적을 물리지 않는다. 막지 않음(r 없음)."""
    def walker(who, *args, walks, after=None, **kw):
        d = npc(*args, after=after, **kw)
        del d['r'], d['h']
        d.update(who=who, wild=True, walks=walks)
        return d
    ox, oy = lamp[0] - 27.0, lamp[1] + 6.5
    at = lambda x, y: (round(x + ox, 1), round(y + oy, 1))
    home = [list(p) for p in road] + [[21.0, -9.2], [14.0, -10.4], [4.0, -12.0]]
    out = [walker('kinan', 'npc_coat_m', 'kneel_fix', at(27.7, -5.3), lamp, look=[0.9, 0.84, 0.8, 0.3, 0.27, 0.25],
                  lines=['심지를 너무 짧게 깎았나.', '기름은 넉넉한데.'],
                  tint=[0.42, 0.42, 0.46], coat=[0.5, 0.52, 0.58], size=1.03,
                  walks=[dict(on='m01_go', path=home + [[-3.0, -12.2], [-10.4, -13.4]], face=160, anim='idle'),
                         dict(on='m01_gone', path=[[-3.0, -12.2], [4.0, -12.0], [17.0, -10.0]], gone=True)])]
    says = [['발목이 부었는데 그래도 걸을 만해요.', '바위 뒤에서 한참 웅크리고 있었어요.', '깜깜해지니까 길을 모르겠더라고요.'],
            ['국이 뜨거워서 좋네요.', '소금 자루는 두고 왔어요. 뛰어야 해서요.'],
            ['여기 있으면 자도 되는 거죠?', '저 불, 밤새 안 꺼지는 거 맞죠?']]
    for i, (body, start, wait, end, tint) in enumerate([
            ('npc_m2', (33.2, -5.2), [29.6, -4.2], [-3.0, -14.0], [0.78, 0.7, 0.6]),
            ('npc_f', (34.2, -6.4), [30.4, -5.4], [-4.2, -13.4], [0.6, 0.62, 0.7]),
            ('npc_m4', (33.8, -7.8), [30.5, -3.0], [-3.8, -15.0], [0.55, 0.5, 0.42])]):
        out.append(walker('stranded' if i == 0 else 'stranded%d' % i, body, 'idle', at(*start), lamp, lines=says[i], tint=tint, phase=0.7 * i, after='q_m01.1',
                          walks=[dict(on='q_m01.1', path=[list(at(32.4, -2.9 + 0.3 * i)), list(at(*wait))], face=200, anim='tired' if i == 0 else 'idle'),
                                 dict(on='m01_go', path=[[round(home[0][0] + i, 1), round(home[0][1] + 0.4 - 0.4 * i, 1)]] + home[1:] + [end], face=-60, anim=['tired', 'idle', 'look_around'][i])]))
    out[1]['until'] = 'm02b_two'   # 첫 초소의 봉화를 맡으러 간다(outpost_npcs)
    # q_m03(g1.3.292): 문지기 앞에 선 풀려난 둘 → 불가에 앉는다(목책 우리에 갇힌 셋은 prisoners)
    out.append(walker('freed_one', 'npc_f', 'tired', (-0.4, -14.5), (-1.4, -16.6), after='z8', phase=0.9, tint=[0.55, 0.5, 0.46],
                      look=[0.9, 0.84, 0.8, 0.4, 0.36, 0.34], size=0.94, name='풀려난 사람', talk='freed_one',
                      lines=['손목이 아직 무거워요. 사슬은 없는데.', '저는 아무 데나 있어도 돼요.'],
                      walks=[dict(on='m03_in', path=[[-6.0, -12.6], [-9.2, -9.4]], face=200, anim='idle'),
                             dict(on='m03_sat', path=[[-13.0, -6.4], [-17.75, -3.4]], face=-168, anim='sit_ground')]))
    out[-1].update(talk_at=[-17.75, -3.4], talk_on='m03_sat', low=True)
    out.append(walker('freed_two', 'npc_m4', 'look_around', (-1.5, -13.4), (-1.4, -16.6), after='z8', phase=1.3, tint=[0.5, 0.48, 0.45],
                      look=[0.84, 0.76, 0.7, 0.3, 0.28, 0.27], size=0.97, lines=['여기 문은 밤에도 지키네요. 안에서요.'],
                      walks=[dict(on='m03_in', path=[[-6.0, -13.4], [-12.6, -7.0], [-18.4, -1.9]], face=-136, anim='sit_ground')]))
    return out


def mine_four():
    """2막 「깊이 판 자리」(q_m05b) 뒤: 셋째 갱도에서 살아 나온 넷. 풀려난 사람 곁에서 큰불을 보고 앉는다. 막지 않음(r 없음)."""
    fire = (-14.6, -11.0)
    out = [npc('npc_f', 'sit_ground', (-15.4, -4.5), fire, tint=[.52, .48, .44], after='q_m05b', name='셋째 갱도의 광부', talk='third_miner', lines=['밝은 데는 아직 눈이 시려요.']),
           npc('npc_m2', 'sit_ground', (-14.0, -5.0), fire, tint=[.47, .47, .46], routine=['tired'], after='q_m05b', name='셋째 갱도의 광부', lines=['물맛이 이렇게 좋은 줄 몰랐소.']),
           npc('npc_m4', 'sit_ground', (-16.0, -6.1), fire, tint=[.5, .46, .42], routine=['tired'], after='q_m05b', name='셋째 갱도의 광부', lines=['자다가도 숨소리가 들려서 깨요.']),
           npc('npc_f3', 'tired', (-13.9, -6.8), (-16.0, -5.6), tint=[.46, .48, .5], routine=['look_around'], after='q_m05b', name='셋째 갱도의 광부', lines=['루벤, 이드, 사라요. 다 적으셨죠?'])]
    for d in out:
        d.pop('r', None)
        d['wild'] = True
    return out


def cart_crew():
    """수레를 끌고 온 넷(g1.3.466): 프롤로그가 끝나면(pro_woke) 야영지에 남는다. 몸·옷 색은 data/prologue.json의 cast 그대로라 불가에서 깨어난 장면과 이어진다.
    막지 않음(r 없음). 프롤로그를 안 겪은 저장에는 안 보인다."""
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'data', 'prologue.json')
    with open(path, encoding='utf-8') as f:
        pro = json.load(f)
    out = []
    for who, anim, at, to, routine, lines in [
            ('gran', 'idle', pro['wake_at']['gran'], (-11.5, -1.9), ['fold_arms', 'look_around', 'tired'],
             ['스물두 개 싣고 와서 하나도 안 남았어.', '노새 값도 아직 다 못 갚았는데.']),
            ('pale', 'idle', pro['wake_at']['pale'], (-11.5, -1.9), ['look_around', 'tired'],
             ['물 다 길어 놨어요. 다른 일 없어요?', '형도 밥은 먹었겠죠.']),
            ('holen', 'kneel_fix', (-5.7, -1.0), (-6.9, -1.3), ['crouch'],
             ['바퀴 축이 휘었네. 이걸 끌고 왔단 말이야?', '망치 어디 뒀더라.']),
            ('yura', 'look_around', (-20.4, -8.6), (-26.0, -8.0), ['idle', 'fold_arms'],
             ['서쪽엔 새 발자국 없어.', '비만 안 오면 자국이 사흘은 가.'])]:
        c = pro['cast'][who]
        d = npc(c['body'], anim, at, to, name=c['name'], talk=who, routine=routine, lines=lines, after='pro_woke',
                tint=c['tint'], look=c['look'], coat=c.get('coat'), size=c['size'], phase=0.7 * len(out))
        del d['r'], d['h']
        out.append(d)
    # 페일의 형(g1.3.535): 보루에서 풀려난 뒤 동생 곁에 앉는다
    d = npc('npc_m', 'sit_ground', (-14.2, -2.6), (-11.5, -1.9), name='게일', talk='gale', routine=['tired'], tint=[.5, .52, .56], phase=0.4, after='pro_woke&later:q_l04',
            lines=['페일. 페일이지, 그래.', '이 불은 안 꺼지네.'])
    del d['r'], d['h']
    out.append(d)
    # 넷이 쬐는 작은 불: 말할 때 얼굴과 몸짓이 보이게 화면 앞쪽에 둔다
    out.append(prop('fire_pit', (-11.5, -1.9), 0, w=1.2, r=0.6, h=0.4, fire=True))   # 늘 피워 둔다: after가 붙은 물건에는 불이 안 켜진다
    return out


def outpost_npcs(post):
    """q_m02b 「대답하는 불」(g1.3.345): 봉화에 불 둘이 오르면 문지기·두르간·다리 저는 사람이 남문으로 들어온다. 이야기가 끝나면
    두르간은 돌아가고, 문지기는 무덤 밭에서 넷째 줄을 메우고(목책 이야기를 꺼내기 전까지), 다리 저는 사람은 봉화 곁에 남는다."""
    x, y = post
    gate, yard = [603.0, y + 34.0], [604.5, y + 18.0]
    lamp = (x + 4.4, y + 1.4)
    toward = lambda a, b: round(math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])), 1)

    def one(who, body, end, i, walks, **kw):
        d = npc(body, 'idle', (gate[0] + 1.3 * (i - 1), gate[1] + 1.2 * i), yard, after='m02b_two', phase=.6 * i, **kw)
        del d['r'], d['h']
        d.update(who=who, wild=True, walks=[dict(on='m02b_two', path=[[yard[0] + 1.3 * (i - 1), yard[1] + i], [lamp[0] - 1.2, lamp[1] + 6.5], [lamp[0] - 1.2, lamp[1] + 3.2], [x + end[0], y + end[1]]],
                                                 face=toward((x + end[0], y + end[1]), lamp), anim=['lantern', 'fold_arms', 'tired'][i])] + walks)
        return d
    back = dict(on='q_m02b', path=[yard, gate], gone=True)
    out = [one('gatekeeper', 'npc_coat_f', (1.8, 3.4), 0, [back], hold='lantern', look=[0.9, 0.84, 0.78, 1.0, 1.0, 1.0], tint=[0.52, 0.56, 0.6], coat=[0.85, 0.8, 0.74], size=1.01,
               lines=['화살통이 비었는데 화살은 한 대도 안 남았군.']),
           one('durgan', 'npc_smith', (0.2, 2.5), 1, [back], look=[0.8, 0.8, 0.84, 0.62, 0.62, 0.66], tint=[0.7, 0.66, 0.62], size=1.12, lines=['걸이는 제대로 물렸군.']),
           one('stranded', 'npc_m2', (3.6, 5.6), 2, [dict(on='q_m02b', path=[[x + 6.6, y + 3.6]], face=toward((x + 6.6, y + 3.6), lamp), anim='sit_ground')], tint=[0.78, 0.7, 0.6],
               lines=['여기 밤에 조용해요. 불만 보면 되니까요.', '사흘 뒤면 사람이 와요. 날짜를 세고 있어요.'])]
    grave = npc('npc_coat_f', 'kneel_fix', (522.0, -139.4), (522.0, -141.4), after='q_m02b', look=[0.9, 0.84, 0.78, 1.0, 1.0, 1.0], tint=[0.52, 0.56, 0.6], coat=[0.85, 0.8, 0.74], size=1.01)
    del grave['r'], grave['h']
    grave.update(lines=['흙이 아직 무르다. 돌이라도 얹어 둬야겠어.'], who='gatekeeper', wild=True, until='m03_ask')
    return out + [grave]


GATE_TO_FIRE = [[-5.0, -14.6], [-9.4, -12.2]]   # 문에서 세라 곁까지
GATE_AT_FIRE = 139


def gate_walk(npcs):
    """문지기(g1.3.303): 수도원의 명부를 들고 오면 불가로 와서 같이 듣고, 다 들으면 문으로 돌아간다. 그동안 문에서는 말을 걸 수 없다."""
    for d in npcs:
        if d.get('talk') == 'gatekeeper':
            d.update(until='m02b_two&!q_m02b', talk_off='q_m03b&!m03b_told',
                     walks=[dict(on='q_m03b', path=GATE_TO_FIRE, face=GATE_AT_FIRE, anim='lantern'),
                            dict(on='m03b_told', path=GATE_TO_FIRE[-2::-1] + [d['at']], face=d['face'], anim='lantern')])
    return npcs


def camp_npcs():
    """잿불 야영지 사람들(바이블 3-2 「꺼지지 않는 불 둘레에 모인 방랑자들」, 디아블로4 마을처럼 저마다 할 일을 하는 모습).
    대장장이(모루 앞 망치질) · 모닥불 둘레 셋(앉아 이야기 · 땅에 앉아 쉼) · 상인(수레 옆 팔짱) · 문지기(등불) ·
    기록관(기록실 앞) · 무기 걸이 앞에서 무릎 꿇고 손질하는 방랑자."""
    fx, fy = CAMP_FIRE
    a = math.radians(SMITHY[1])
    anvil = local_at(SMITHY[0], SMITHY[1], 0.55, 0.6)
    smith = (anvil[0] + 0.78 * math.sin(a), anvil[1] + 0.78 * math.cos(a))
    stele = local_at(ARCHIVE[0], ARCHIVE[1], 2.05, 2.8)
    sera = (CAMP_TORCH[0] + math.cos(math.radians(35)) * 2.9, CAMP_TORCH[1] + math.sin(math.radians(35)) * 2.9)
    # g1.3.40(성훈 님 「NPC가 다 똑같이 생겼어. 모션도 이상하고」): 아홉 사람 모두 다른 몸(옷 조각·머리·두건·옷 색) +
    # 피부·머리카락 색·키를 조금씩 + 바탕 동작 사이사이 다른 동작(쉬기·끄덕임·두리번·마시기)을 돌려 가며.
    return [
        # g1.3.77 바이블 5장 NPC 셋: 횃불지기 세라(룬 핵 화톳불 곁) · 대장장이 두르간(서리 거인 혼혈 — 큰 몸) · 가면 쓴 행상인(천막)
        # g1.3.87 사람 모습(컨셉 대조표 6줄): 세라 = 시안 j01(늙은 여자 몸·잿빛 긴 옷·등으로 넘긴 두건·흰 머리 + 룬 불꽃 지팡이),
        # 행상인 = 시안 j03(깊은 두건·긴 옷·덧옷 + 은빛 뼈 가면·구슬 장신구·등불), 두르간 = 가죽 앞치마, 서서 일하는 방랑자들 = 긴 외투
        # (시안 i04b·i05b). 앉은 사람은 예전 몸(긴 외투 자락이 앉은 넓적다리를 따라 접힘) — 대신 바지·소매를 헐렁하게 다시 지음.
        npc('npc_elder', 'talk', sera, CAMP_TORCH, hold='staff', name='횃불지기 세라', talk='sera', routine=['idle', 'look_around', 'tired'],
            tint=[0.56, 0.6, 0.7], look=[0.92, 0.86, 0.82, 0.86, 0.85, 0.83, 1], size=0.9,
            lines=['아이고, 이제 좀 따뜻하구나.', '이 불 밑에 옛 왕국 때 물건이 묻혀 있단다.',
                   '잿불 좀 구해 오렴. 불이 자꾸 작아져서.'],
            more={'z8': ['사슬에서 풀린 이들이 불을 쬐러 왔구나. 잘했다.']}),
        npc('npc_smith', 'l_forge', smith, anvil, hold='hammer', tint=[0.7, 0.66, 0.62], name='대장장이 두르간', talk='durgan',
            routine=['tired', 'look_around'], look=[0.8, 0.8, 0.84, 0.62, 0.62, 0.66], size=1.12,
            lines=['고칠 거 있으면 불 있을 때 가져와.', '룬이 뒤틀린 쇠는 나도 못 펴.',
                   '날이 무뎌지면 가져와. 공짜는 아니고.'],
            more={'z9': ['광부가 돌아왔으니 이제 쇳돌 걱정은 덜었군.']}, until='m02b_two&!q_m02b'),
        npc('npc_f3', 'sit_talk', (fx - 1.95, fy - 0.2), (fx, fy), phase=0.3, routine=['sit_idle', 'sit_nod'],
            look=[1.0, 0.95, 0.92, 0.62, 0.46, 0.36], size=0.97,
            lines=['오늘도 해는 안 떴네. 불이라도 있으니 다행이지.', '바람길 사람이라고? 거기도 아직 버틴대?'],
            more={'z8': ['목책에서 온 사람들, 불 곁에 자리 내 줬어.']}),
        npc('npc_hood', 'sit_idle', (fx + 0.3, fy - 2.0), (fx, fy), phase=1.7, routine=['sit_talk', 'sit_nod'],
            look=[0.92, 0.86, 0.8, 1.0, 1.0, 1.0],
            lines=['북쪽 숲 결정은 밤에도 빛나. 너무 가까이 가진 마.', '등불 하나 켜질 때마다 갈 수 있는 데가 늘어.']),
        dict(npc('npc_m3', 'sit_ground', (fx - 0.7, fy + 2.0), (fx, fy), look=[1.0, 0.96, 0.92, 0.7, 0.7, 0.72], size=0.98,
            lines=['밤번을 서고 오면 무릎이 안 펴져.', '묘소에서 살아 나온 건 우리 넷뿐이야.'], name='늙은 밤번',
            more={'q_s01': ['물통이 어디 갔나. 밭에 두고 왔군.']}), who='oldwatch'),
        # NPC 상호작용 v1: 판매대 뒤(덮개 밑)는 45° 카메라에서 몸이 안 보여 말 걸 대상을 못 찾음 → 판매대 앞 왼쪽 모서리, 손님 쪽을 봄
        npc('npc_merchant', 'idle', local_at(CAMP_TENT, CAMP_TENT_YAW, -2.35, 1.25), local_at(CAMP_TENT, CAMP_TENT_YAW, 0.5, 1.75),   # 물건 고르는 손님 쪽
            name='가면 쓴 행상인', talk='masked', routine=['talk', 'look_around'], wear='mask,beads', hold='lantern', tint=[0.3, 0.28, 0.31],
            coat=[0.5, 0.47, 0.47], look=[0.32, 0.3, 0.33, 0.2, 0.2, 0.2], size=1.02,
            lines=['방울 소리 들었지? 나 왔다는 소리야. 구경해.', '이 병? 저 아래 균열에서 건졌지. 열지는 마.',
                   '대심연으로 가는 길? 값만 맞으면… 언젠가.'],
            more={'z8': ['목책이 비었다며? 이제 그 길로 수레가 지나가겠군.']}),
        npc('npc_coat_f', 'lantern', (-1.4, -16.6), (-1.0, -12.0), hold='lantern', name='문지기', talk='gatekeeper', look=[0.9, 0.84, 0.78, 1.0, 1.0, 1.0],
            tint=[0.52, 0.56, 0.6], coat=[0.85, 0.8, 0.74],
            size=1.01, lines=['문 나가면 등불 보이는 데까지만 가.', '돌아오면 이름부터 대. 얼굴만 봐선 몰라.']),
        npc('npc_coat_f', 'idle', (stele[0] + 1.25, stele[1] + 0.35), (stele[0] + 0.1, stele[1] + 0.75),
            name='해독가', talk='reader', routine=['look_around', 'drink', 'talk'],   # 비석을 읽다가, 발굴꾼이 오면 그쪽과 이야기
            tint=[0.7, 0.62, 0.5], coat=[0.66, 0.68, 0.72],
            look=[1.0, 0.97, 0.95, 0.72, 0.72, 0.74], size=0.95,
            lines=['렌즈로 비추니까 한 줄 더 보이네요.', '해가 떨어진 해만 기록이 텅 비어 있어요.', '땅 밑에서 글을 보시면 꼭 외워 와 주세요.'],
            more={'z10': ['발굴꾼 말로는 유적 봉인 문 너머가 고대 공방이래.']}),
        npc('npc_coat_m', 'kneel_fix', (-20.5, -16.4), (-21.6, -17.6), phase=0.8, routine=['crouch'], tint=[0.56, 0.6, 0.56],
            look=[0.8, 0.72, 0.66, 0.45, 0.42, 0.4], size=1.0,
            lines=['뒤틀린 룬이 든 칼은 버려. 아까워도 버려.']),
        # 행상인 천막 앞에서 물건을 고르는 방랑자(g1.3.77: 시작 자리 옆은 세라가 지킨다)
        npc('npc_f4', 'look_around', local_at(CAMP_TENT, CAMP_TENT_YAW, 0.5, 1.75), local_at(CAMP_TENT, CAMP_TENT_YAW, 0.2, 0.5),
            phase=2.2, routine=['idle', 'tired', 'drink'],
            look=[0.96, 0.9, 0.85, 0.6, 0.44, 0.34], size=0.96,
            lines=['어디서 왔어? …아니, 말 안 해도 돼.', '균열에 내려갔다 온 사람은 말을 잘 안 하더라.']),
        # g1.3.70 거점 해방(디아블로4 거점 → 우리 '잿불 야영지 재정착'): 되찾은 곳에서 풀려난 사람이 야영지로 와 자리를 잡는다.
        # 목책 = 룬 사슬에 묶였던 둘(story_npcs), 광산 = 대장간 곁 광부, 발굴지 = 기록관과 이야기하는 발굴꾼.
        npc('npc_m2', 'fold_arms', (-21.4, -23.2), (-23.2, -24.6), phase=0.5, routine=['look_around', 'tired'], tint=[0.48, 0.46, 0.44],
            look=[0.8, 0.72, 0.66, 0.35, 0.33, 0.32], size=1.04, after='z9', name='풀려난 광부', talk='freed_miner',
            lines=['모르크가 할당량을 두 배로 올렸지. 그 밑이 열렸어.', '광산 밑 균열에선 결정이 자라는 소리가 나.']),
        npc('npc_dig', 'talk', (stele[0] + 0.2, stele[1] + 1.5), (stele[0] + 1.25, stele[1] + 0.35), phase=1.1,   # 비석 곁에서 해독가와 마주 봄
            routine=['idle', 'look_around'], tint=[0.62, 0.58, 0.5], coat=[0.8, 0.74, 0.66],
            look=[0.92, 0.86, 0.8, 1.0, 1.0, 1.0], size=0.99, after='z10', name='풀려난 발굴꾼', talk='freed_digger',
            lines=['유적 문에 손을 대 보니까 아직 따뜻하더라고.', '그 문 안에는 파수병이 아직도 서 있어.']),
    ]


# ---------------------------------------------------------------- 지상 필드
# 길가 이야기 소품(g1.3.6, road_kit.py): 야영지 → 묘소 입구 큰길은 먼저 내려간 이들이 남긴 흔적의 길.
# (길 위 거리 m, 길 중심에서 옆으로 m(+ = 진행 방향 왼쪽 = 북쪽, 화면 위), 모델, 막는 반지름, 앞면 비틀기(도))
# 카메라 쪽(남, -)에는 낮은 것만(수레 1.1m·돌탑·짐), 키 큰 깃발은 북쪽이나 성문 앞 양옆에.
ROADSIDE = [
    (12, -6.4, 'cart_wreck', 1.5, 8),       # 야영지 문 나서자마자: 멈춘 수레(밖은 위험하다)
    (37, 6.2, 'cairn', 0.7, 0),              # 길표 돌탑
    (52, 6.4, 'traveler_pack', 0.6, -20),    # 돌아오지 못한 순례자의 짐
    (73, 6.6, 'wayside_shrine', 0.8, 0),     # 농가 앞 길가 사당(촛불)
    (88, -6.0, 'cairn', 0.7, 0),
    (93, 5.6, 'banner_pole', 0.35, 10),      # 성문 앞 옛 왕국 깃발 둘(북쪽 길가에 줄지어 — 카메라 쪽엔 키 큰 것 없음)
    (102, 5.6, 'banner_pole', 0.35, -10),
    (127, 6.2, 'traveler_pack', 0.6, 25),
    (148, -6.6, 'cart_wreck', 1.5, -12),
    (160, 6.4, 'wayside_shrine', 0.8, 0),    # 고원 오르막 사당
    (178, -5.8, 'cairn', 0.7, 0),
    (186, 6.0, 'banner_pole', 0.35, 0),      # 묘소 입구 앞 마지막 깃발
]


def camp_outskirts():
    """야영지 문 밖(g1.3.20): 문을 나서자마자 빈 풀밭이던 곳(12-16 점검)에 야영지 사람들의 삶을 둔다.
    - 룬 말뚝: 담 앞 띠 바깥 줄에 박은 경계(희미한 호박빛 룬). 큰길 양옆 둘은 문을 지키듯 마주 본다.
      말뚝 빛 밖은 어둠 — '여기까지가 사람이 버티는 곳'(바이블 1-6, 아트 규칙 0장).
    - 무덤 터: 큰길 북쪽 풀밭에 돌아오지 못한 이들의 무덤 두 줄(흙 봉분 + 무덤 말뚝), 아직 덮지 않은 새 무덤(흙더미),
      머리 쪽 길가 사당(촛불), 끝에 돌탑. 피·시체는 그리지 않는다(성훈 님: 고어하지 않게)."""
    rng = random.Random(20)
    out = []
    for (x, y), yaw in (((8.7, -24.6), 70), ((9.0, -20.6), 80), ((8.6, -17.0), 100), ((8.8, -6.9), 65), ((9.1, -3.0), 60)):
        out.append(prop('ward_post', (x, y), yaw, r=0.3, h=1.9))
    rows = [(-25.2, (24.0, 26.5, 29.0)), (-28.5, (24.6, 27.1))]
    for y, xs in rows:
        for x in xs:
            gx, gy = x + rng.uniform(-0.25, 0.25), y + rng.uniform(-0.2, 0.2)
            out.append(prop('grave_mound', (gx, gy), round(rng.uniform(-8, 8)), r=0.6, h=0.5))
            out.append(prop('grave_marker', (gx - 0.85, gy + rng.uniform(-0.12, 0.12)), round(rng.uniform(50, 75)), r=0.25, h=1.1))
    # 새 무덤: 아직 덮지 않은 흙더미 + 무덤 말뚝만 먼저 박아 둠
    out.append(prop('dirt_heap', (29.8, -28.6), 10, r=0.7, h=0.7))
    out.append(prop('grave_marker', (28.85, -28.3), 62, r=0.25, h=1.1))
    out.append(prop('wayside_shrine', (21.6, -26.8), 90, r=0.65, h=1.5))
    out.append(prop('cairn', (31.9, -26.4), 20, r=0.7, h=1.5))
    out.append(prop('ward_post', (22.7, -29.5), 55, r=0.3, h=1.9))
    return out


def roadside_props(road, areas, blocks, props):
    """ROADSIDE 자리를 길을 따라 계산해 넣는다. 걷는 곳 안(길 밖 구역), 막힌 것·다른 소품과 떨어진 곳만 —
    안 맞는 자리는 옆으로 조금씩 밀어 보고, 그래도 안 되면 빼고 알린다."""
    out = []
    taken = [(pr['at'][0], pr['at'][1], pr.get('r', 0.8)) for pr in props]
    for s_m, off, model, r, twist in ROADSIDE:
        placed = False
        for dd in (0.0, 0.8, -0.8, 1.6, -1.6, 2.4):
            o = off + (dd if off > 0 else -dd) * 0.5
            x, y = along(road, s_m + dd, o)
            x0, y0 = along(road, s_m + dd, 0.0)
            nx, ny = (x - x0) / abs(o), (y - y0) / abs(o)          # 길 → 소품 방향(단위)
            ring = [(x + math.cos(a) * (r + 0.6), y + math.sin(a) * (r + 0.6)) for a in [k * math.pi / 4 for k in range(8)]]
            walk = all(any(contains(a, px, py) for a in areas if a['look'] != 'road' or a.get('id') != 'main_road')
                       for px, py in ring + [(x, y)])
            hit = any(contains(b, px, py) for b in blocks for px, py in ring + [(x, y)])
            near = any((x - tx) ** 2 + (y - ty) ** 2 < (r + tr + 1.4) ** 2 for tx, ty, tr in taken)
            if walk and not hit and not near:
                yaw = math.degrees(math.atan2(-nx, -ny)) + twist   # 앞면(+z)이 길을 본다
                out.append(prop(model, (x, y), round(yaw), r=r, h={'cart_wreck': 1.2, 'cairn': 1.5, 'traveler_pack': 0.6,
                                                                     'wayside_shrine': 1.6, 'banner_pole': 3.3}[model]))
                taken.append((x, y, r))
                placed = True
                break
        if not placed:
            print(f'  길가 소품 자리 없음: {model} @ {s_m}m {off:+}m')
    return out


# 재로 굳은 시체(g1.3.39, ash_kit.py): 룬을 빼앗기고 쓰러진 자세 그대로 재가 된 사람들 — 이야기가 있는 자리에 무리로.
# (자리 또는 ('road'|'west'|'east', 길 위 m, 옆 m), 모델, 바라보는 곳(None이면 길 쪽·무작위)) — 막힌 곳·다른 소품과 겹치면 밀어 보고 뺀다.
ASH_H = {'ash_lying_a': 0.35, 'ash_lying_b': 0.35, 'ash_crawl': 0.55, 'ash_kneel': 1.0, 'ash_huddle': 1.0}
ASH = [
    (('road', 55, 4.4), 'ash_lying_b', None),            # 순례자의 짐 곁에 엎어진 주인
    (('road', 131, -4.6), 'ash_crawl', (12, -12)),       # 야영지 쪽으로 기어가다 굳음
    (('west', 46, 3.6), 'ash_kneel', None),              # 숲길 석상 앞에 무릎 꿇은 채
    ((66.5, -12.2), 'ash_huddle', (66.5, -6)),           # 지붕 없는 농가 안, 북벽에 기대 웅크림
    ((86.2, -55.4), 'ash_lying_a', None),                # 성문 앞(성벽에서 버티다)
    ((93.4, -54.6), 'ash_lying_b', None),
    ((49.5, -100.0), 'ash_lying_a', (54, -104)),         # 네임드 자리 둘레: 먼저 온 이들
    ((58.6, -99.2), 'ash_kneel', (54, -104)),
    ((50.6, -109.4), 'ash_crawl', (40, -96)),
    ((101.0, -113.4), 'ash_huddle', (104, -117)),        # 룬 제단 앞 기도하던 둘
    ((107.6, -113.8), 'ash_kneel', (104, -117)),
    ((152.0, -101.0), 'ash_crawl', (166, -108)),         # 묘소 입구까지 기어가다 — 거의 닿았다
    ((158.4, -104.0), 'ash_crawl', (166, -108)),
    ((156.6, -96.6), 'ash_lying_a', None),
]


def ash_corpses(road, west, east, areas, blocks, props):
    rng = random.Random(39)
    lines = {'road': road, 'west': west, 'east': east}
    taken = [(pr['at'][0], pr['at'][1], pr.get('r', 0.8)) for pr in props]
    out = []
    for spot, model, look in ASH:
        placed = False
        for dx, dy in ((0, 0), (0.8, 0), (-0.8, 0), (0, 0.8), (0, -0.8), (1.4, 1.4), (-1.4, -1.4)):
            if isinstance(spot[0], str):
                x, y = along(lines[spot[0]], spot[1], spot[2])
                x0, y0 = along(lines[spot[0]], spot[1], 0.0)
                x, y = x + dx, y + dy
                tx, ty = (look if look else (x0, y0))
            else:
                x, y = spot[0] + dx, spot[1] + dy
                tx, ty = look if look else (x + rng.uniform(-1, 1), y + rng.uniform(-1, 1))
            ring = [(x + math.cos(a) * 1.1, y + math.sin(a) * 1.1) for a in [k * math.pi / 4 for k in range(8)]]
            walk = all(any(contains(a, px, py) for a in areas) for px, py in ring + [(x, y)])
            hit = any(contains(b, px, py) for b in blocks for px, py in ring + [(x, y)])
            near = any((x - qx) ** 2 + (y - qy) ** 2 < (0.6 + qr + 0.9) ** 2 for qx, qy, qr in taken)
            if walk and not hit and not near:
                yaw = math.degrees(math.atan2(tx - x, ty - y)) + rng.uniform(-12, 12)   # 앞면(+z)이 바라보는 곳
                out.append(prop(model, (x, y), round(yaw), r=0.5, h=ASH_H[model]))
                taken.append((x, y, 0.6))
                placed = True
                break
        if not placed:
            print(f'  재 시체 자리 없음: {model} @ {spot}')
    return out


def old_zone_fantasy():
    """g1.3.63 예전 지상 구역(초소·농가·성벽·고원·큰길)에도 우리 판타지 — 성훈 님 12-17 02:15 「지상 전부 그래픽」.
    고대 룬 공학 = 걷는 곳 북서쪽(화면 위) 3.5~6m 바깥에서 땅을 뚫고 나온 거대 조각(멀리서 보이는 표식, 로스트아크식 상징물을
    우리 '땅 밑 고대 = 깊을수록 크고 온전'에 맞춤) · 반쯤 묻힌 룬 고리. 룬이 스며든 자연 = 걷는 곳 가장자리 바깥의 청록 결정·빛 버섯
    무리(아트 규칙 0-6 빛원 4종 중 '자연 발광'). 자리는 /tmp/probe/scan.gd 방식(걷는 곳 밖·북서쪽·서로 24m 넘게)으로 고름.
    전부 막힘 없음(r 없음) — 걷는 곳 밖이라 동선·지도 균형에 영향 없음."""
    P = []
    # g1.3.95: 성벽 마당 북쪽(90, -98) 조각은 뺌 — 그 자리에 무너진 성(giant_keep)이 선다(이 구역의 큰 표식)
    for (x, y), w, yaw in (((126.0, -113.0), 10.0, 200), ((54.0, -119.0), 8.6, 120),
                           ((150.0, -53.0), 7.8, 300)):   # w = 모델 폭 7.6m 기준 → 높이 약 8~10m
        P.append(prop('rt_shard', (x, y), yaw, w=w))
    P.append(prop('rt_ring_inner', (70.1, -84.9), 60))   # 반쯤 묻힌 룬 고리(원점 = 고리 가운데 → 아래 반은 땅속)
    # 결정 무리는 걷는 곳 가장자리 2m 바깥(바깥 숲 띠 안이면 나무에 가려 안 보임)
    for (x, y), yaw in (((67.4, -60.6), 20), ((127.4, -60.6), 140), ((43.1, -54.9), 250), ((19.8, -48.2), 80),
                        ((112.1, -18.9), 310), ((173.1, -116.9), 190)):
        P.append(prop('crystal_cluster_a' if int(x) % 2 == 0 else 'crystal_cluster_b', (x, y), yaw, sunk=True))
        P.append(prop('glow_shrooms', (x - 1.6, y + 1.4), yaw + 90, sunk=True))
    return P


def world_regions():
    """지상 넓히기(g1.3.62, 성훈 님 12-16 15:09 「야영지에서 나가는 곳은 여러 곳 · 가고 싶은 대로 · 여러 지하를 찾아 들어가」,
    12-17 02:15 「지상에 볼거리·동선·맵 밸런스 · 지하 → 작은 심연 → 대심연을 기조로」). 세계 구조 개편안 v1(knowledge/claude/세계-구조-개편안-v1.md).
    야영지 문 셋(동 = 큰길 · 북 = 빛 결정 숲 · 남 쪽문 = 가라앉은 마을)에서 갈래가 나뉘고, 갈래끼리 다시 이어져 고리를 이룬다
    (라스트 에포크·디아블로4: 한 길로만 가지 않고 돌아 나올 수 있게). 구역마다 하나의 성격(라스트 에포크), 들어가는 지하마다
    그 땅의 사연(디아블로4 「던전은 그 자리에 묶인 이야기」): 묘소 = 옛 왕국 무덤 · 광산 = 약탈단이 노예를 부려 캐던 룬 광맥 ·
    룬 공방 = 땅에 묻힌 고대 문명. 작은 심연은 지상에서 들어가지 못하고(봉인된 균열로 '아래에 무언가 있다'만 보여 줌),
    지하 깊은 곳에서만 내려간다. g1.3.99(6단계 월드 설계안 v2): 북문 밖은 버려진 밭 → 숲 어귀(빛 결정 숲은 다른 지도), 대심연은 지상에서 보이지 않는다."""
    A, B, L, P, M, Z = [], [], [], [], [], []
    # ------------------------------------------------ 북문 → 북쪽 밭둑(z5) · 숲 어귀(z6)
    # g1.3.99(6단계 월드 설계안 v2, 성훈 님 12-21 11:16 「야영지에서 위는 바로 숲 — 이상함, 탐험하며 빛 결정 숲으로」·
    # 11:28 「둘레가 꼭 폐허가 아니어도 됨, 인근이 폐허여도 됨」): 북문 밖은 빛 결정 숲이 아니라 버려진 밭과 무너진 농막 —
    # 북쪽으로 갈수록 죽은 나무가 짙어지고, 맨 끝 '숲 어귀'의 무너진 관문 너머로 처음 청록 빛이 새어 나온다(빛 결정 숲 = R2,
    # 다른 지도 — 아직 길이 막힘). 봉인된 균열은 R2로 옮김(지상 R1엔 작은 심연 예고 없음). 이끼 낀 거목(g1.3.96)도 R2로.
    # 걷는 곳 모양(길·빈터)은 그대로 둬 동선·귀환 간격·지도 균형은 바뀌지 않는다.
    A += [
        path([(-3.6, -13.0), (-3.8, -24.0), (-4.0, -29.0)], 3.0, 'trail', id='camp_p_north', edge='camp'),
        path([(-4.0, -27.6), (-4.6, -35.0), (-8.5, -42.0)], 4.6, 'trail', id='n_path', edge='farm'),
        blob((-11, -53), 12.5, 'farm', 1.3, id='n_glade', edge='farm'),
        path([(-1.0, -56.0), (4.5, -58.5)], 4.4, 'trail', id='n_link_b1', edge='forest'),
        path([(-14.0, -64.0), (-17.0, -72.0), (-13.0, -80.0)], 5.0, 'trail', id='n_path2', edge='forest'),
        blob((-9, -91), 12.0, 'grass', 2.4, id='n_hollow', edge='forest'),
        path([(1.0, -94.0), (16.0, -99.0), (31.0, -104.5), (45.0, -105.0)], 5.0, 'trail', id='n_path3', edge='forest'),
    ]
    B += [
        # 북쪽 밭둑: 무너진 농막 두 채(ㄱ자 벽, 카메라 쪽은 낮게) · 밭담 · 우물 · 죽은 나무
        ruin([(-21.5, -46.5), (-17.5, -46.5), (-17.5, -43.0)], 2.2),
        ruin([(-3.0, -47.5), (-3.0, -51.0)], 1.0),
        ruin([(-20.5, -60.0), (-14.5, -60.0), (-14.5, -57.0)], 2.6),
        ruin([(-6.0, -63.0), (-1.5, -63.0)], 0.9),
        circle((-4.5, -60.5), 1.0, 'tree', h=5.5), circle((-19.5, -55.0), 1.0, 'tree', h=5.0),
        circle((-13.0, -48.5), 1.35, 'prop', h=2.7),                           # 밭 우물
        # 숲 어귀: 죽은 나무가 짙어짐 · 바위
        circle((-7.0, -86.0), 1.1, 'rock', h=1.6), circle((-17.0, -95.5), 1.6, 'rock', h=2.4),
        circle((-2.5, -97.0), 1.0, 'tree', h=5.0), circle((-19.0, -86.5), 1.0, 'tree', h=5.5),
        circle((22.0, -97.5), 1.2, 'rock', h=1.8), circle((38.0, -101.0), 1.0, 'tree', h=5.0),
    ]
    P += [
        # 북문 밖 들머리: 길표 돌탑 · 경계 말뚝 · 사냥꾼 천막(숲에서 돌아온 사냥꾼이 머무는 자리)
        prop('cairn', along([(-4.0, -27.6), (-4.6, -35.0), (-8.5, -42.0)], 6, 2.6), 0, r=0.7, h=1.5),
        prop('ward_post', (-1.9, -31.0), 200, r=0.3, h=1.9), prop('ward_post', (-6.4, -31.5), 160, r=0.3, h=1.9),
        prop('camp_tent', (-9.5, -33.2), 150, r=2.0, h=2.3),
        prop('firewood', (-6.8, -36.8), 30, r=0.8, h=0.8),
        # 버려진 밭: 농막 안 잔해 · 수레 · 짐 · 무덤 · 길가 사당 · 재로 굳은 농부
        prop('rubble_a', (-20.5, -44.0), 0), prop('ruin_beam', (-18.5, -49.0), 60), prop('barrel', (-19.8, -45.2), 0, w=0.7),
        prop('rubble_b', (-16.0, -58.5), 20), prop('ruin_beam', (-18.0, -58.2), 120), prop('crate', (-19.4, -58.6), 15, w=0.9),
        prop('camp_well', (-13.0, -48.5), 20),
        prop('cart_wreck', (-5.0, -46.5), 70, r=1.5, h=1.2), prop('sacks', (-6.6, -44.8), 30, r=0.6, h=0.8),
        prop('grave_mound', (-21.0, -53.0), 5, r=0.6, h=0.5), prop('grave_marker', (-21.8, -53.0), 60, r=0.25, h=1.1),
        prop('wayside_shrine', (-7.0, -61.5), 20, r=0.65, h=1.5),
        prop('ash_kneel', (-10.0, -57.5), 200, r=0.5, h=1.0), prop('ash_lying_a', (-15.5, -51.5), 120, r=0.5, h=0.35),
        prop('rune_stone', (-17.0, -68.0), 45, r=0.6, h=2.1), prop('traveler_pack', (-12.5, -73.0), 30, r=0.6, h=0.6),
        # 숲 어귀: 무너진 관문(길이 막힘) — 관문 너머(걷는 곳 밖)로 청록 빛이 새어 나온다(빛 결정 숲 예고)
        prop('rubble_b', (-11.0, -101.5), 20), prop('rubble_a', (-6.5, -102.0), 0), prop('ruin_beam', (-9.0, -101.0), 80),
        prop('ward_post', (-14.0, -99.5), 20, r=0.3, h=1.9), prop('ward_post', (-4.5, -100.0), 300, r=0.3, h=1.9),
        # 관문 너머 비탈 위 결정(g1.3.180): 발자국 가장 낮은 땅에 두면 비탈에 통째로 묻혀 → 가운데 땅 높이(sunk)
        prop('crystal_cluster_a', (-14.0, -110.0), 30, sunk=True), prop('crystal_cluster_b', (-6.0, -111.5), 160, sunk=True),
        prop('glow_shrooms', (-10.0, -112.0), 0, sunk=True), prop('crystal_cluster_b', (-18.5, -108.0), 250, sunk=True),
        prop('ash_lying_b', (-12.5, -97.5), 230, r=0.5, h=0.35),
        prop('rubble_b', (9.0, -95.5), 20), prop('cairn', (24.5, -104.5), 0, r=0.7, h=1.5),
        prop('rune_stone', (16.5, -102.5), 30, r=0.6, h=2.1), prop('traveler_pack', (38.5, -107.5), 10, r=0.6, h=0.6),
    ]
    L += [dict(id='camp_n', look='camp_gate', at=[-4.0, -27.6], size=[6.4, 2.6], h=5, yaw=180, solid=False, name='잿불 야영지 북문'),
          # g1.3.186 지적 25: 남쪽 쪽문도 담 사이 빈틈이 아니라 문(북문과 같은 모양)
          dict(id='camp_s', look='camp_gate', at=[-13.5, 1.6], size=[6.4, 2.6], h=5, yaw=0, solid=False, name='잿불 야영지 남문'),
          # 숲 어귀 관문(무너져 막힘): 빛 결정 숲(R2)으로 가는 지역 문 자리 — R2 지도가 생기면 여기에 지역 문을 둔다
          dict(id='forest_mouth', look='gate', at=[-9.0, -105.0], size=[8, 3], h=7, solid=False, name='숲 어귀 — 빛 결정 숲 가는 길(막힘)')]
    M += [dict(id='lamp_glade', type='lamp', at=[-6.6, -42.4], r=2.8, name='북쪽 밭둑'),
          dict(id='lamp_hollow', type='lamp', at=[-7.6, -80.0], r=2.8, name='숲 어귀'),
          dict(id='b6', type='reward', reward='named', at=[149.0, -79.0], name='밤을 우는 것', mobs=[['beast_alpha', 'named', 'beast_howler'], ['hound', ''], ['hound', ''], ['hound', '']])]
    P += [prop('rune_lamp', (-6.6, -42.4), 45, r=0.45, h=2.6, lit=False, id='lamp_glade'),
          prop('rune_lamp', (-7.6, -80.0), 45, r=0.45, h=2.6, lit=False, id='lamp_hollow')]
    Z += [dict(id='z5', name='북쪽 밭둑', faction='beasts', gap=11, packs=6, safe=7, areas=['n_path', 'n_glade', 'n_link_b1', 'n_path2']),
          dict(id='z6', name='숲 어귀', faction='beasts', gap=13, packs=5, areas=['n_hollow', 'n_path3'])]
    # ------------------------------------------------ 남쪽 멀리 가라앉은 마을(z7) · 동남쪽 상단 길목의 사슬 약탈단 목책(z8) · 무너진 룬 광산(z9)
    village = VILLAGE
    vx, vy = village
    sx, sy = STOCKADE
    A += [
        path([(-13.5, -6.0), (-13.5, 1.6), (-13.0, 4.0)], 3.0, 'trail', id='camp_p_south', edge='camp'),
        path([(-13.0, 1.6), (-12.0, 12.0), (-9.0, 24.0), (-7.0, 37.0)], 4.4, 'trail', id='s_path', edge='farm'),
        blob(village, 13.5, 'ash', 0.4, id='s_village', edge='town'),
        blob((sx, sy), 12.5, 'yard', 0.9, id='s_stockade', edge='ruin'),
        blob((sx + 18.0, sy - 1.0), 9.0, 'yard', 1.7, id='s_toll', edge='ruin'),
        path([(sx - 11.0, sy - 1.0), (90.0, 61.5), (79.0, 58.5), (70.5, 54.0)], 5.0, 'trail', id='s_path3', edge='cliff'),
        blob((65.0, 49.0), 9.5, 'trail', 2.0, id='s_minehead', edge='cliff'),
        path([(63.0, 40.0), (63.5, 28.0), (60.5, 14.0), (58.0, -3.5)], 5.0, 'trail', id='s_path4', edge='farm'),
    ]
    # g1.3.127 마을 남쪽을 수레 너머 무너진 담(y≈40)까지 넓힘 — 성훈 님 12-21 「마차 사이 공간이 있는데 막힘·안 보이는 벽」.
    # 둥근 빈터의 남쪽 점 다섯(수레 바로 앞 y≈36.5)만 옮긴다.
    south = {(3.96, 12.19): (4.0, 14.6), (0.0, 11.66): (0.0, 15.4), (-3.75, 11.54): (-4.0, 15.6),
             (-8.72, 12.01): (-8.6, 15.0), (-13.21, 9.59): (-13.4, 12.0)}   # 마을 가운데에서 잰 거리
    for a in A:
        if a.get('id') == 's_village':
            moved = 0
            for i, q in enumerate(a['pts']):
                k = (round(q[0] - vx, 2), round(q[1] - vy, 2))
                if k in south:
                    a['pts'][i] = [round(vx + south[k][0], 2), round(vy + south[k][1], 2)]
                    moved += 1
            assert moved == 5, f's_village 남쪽 점을 {moved}개만 찾음 — blob 모양이 바뀌었으면 south 표를 고칠 것'
    B += [
        # 가라앉은 마을: 땅이 꺼지며 기운 집 셋(지붕 없음, 북·서벽 높고 남·동벽 낮게) — 문 자리는 비움
        ruin([(vx - 11.0, vy - 6.5), (vx - 5.0, vy - 6.5), (vx - 5.0, vy - 2.5)], 2.8), ruin([(vx - 11.0, vy - 6.5), (vx - 11.0, vy - 1.5)], 2.0),
        ruin([(vx + 2.0, vy - 9.5), (vx + 8.5, vy - 9.5)], 3.2), ruin([(vx + 8.5, vy - 9.5), (vx + 8.5, vy - 4.5)], 1.2),
        ruin([(vx - 8.0, vy + 6.0), (vx - 3.5, vy + 6.0)], 0.9), ruin([(vx - 9.5, vy + 2.0), (vx - 9.5, vy + 4.5)], 1.6),
        ruin([(vx + 5.0, vy + 4.5), (vx + 9.0, vy + 4.5)], 0.9),
        circle((vx + 0.5, vy - 1.0), 1.35, 'prop', h=2.7),                       # 마을 우물
        # 목책(말뚝 담): 서(광산 길)·동(상단 길) 두 문, 남(카메라 쪽)은 낮게
        rect((sx - 9.5, sy - 11.0), (sx + 9.5, sy - 9.8), 'palisade', h=3.2),
        rect((sx - 10.5, sy - 10.0), (sx - 9.3, sy - 4.4), 'palisade', h=3.2), rect((sx - 10.5, sy + 1.6), (sx - 9.3, sy + 10.0), 'palisade', h=3.0),
        rect((sx + 9.1, sy - 10.0), (sx + 10.3, sy - 3.6), 'palisade', h=3.2), rect((sx + 9.1, sy + 2.4), (sx + 10.3, sy + 10.0), 'palisade', h=3.0),
        rect((sx - 9.5, sy + 9.4), (sx + 9.5, sy + 10.6), 'palisade', h=1.7),
        circle((72.3, 44.1), 3.2, 'prop', h=3.2),                               # 광산 입구 바위 언덕(문틀 뒤)
        circle((74.1, 47.0), 1.6, 'prop', h=2.6), circle((68.9, 44.0), 1.6, 'prop', h=2.6),   # 언덕 양옆 자락
        circle((57.5, 54.5), 1.4, 'rock', h=2.0), circle((66.5, 33.0), 1.2, 'rock', h=1.8),
        circle((vx - 10.0, vy - 10.0), 1.0, 'tree', h=5.5),   # g1.3.97: (59, 22) 죽은 나무는 뺌 — 광맥 절벽 밑동을 가렸다 
    ]
    P += [
        prop('rune_lamp', (-16.2, 3.6), 45, r=0.45, h=2.6, lit=True, glow_only=True),   # 쪽문 양옆 등불
        prop('rune_lamp', (-10.6, 3.6), 45, r=0.45, h=2.6, lit=True, glow_only=True),
        prop('camp_well', (vx + 0.5, vy - 1.0), 20),
        prop('rubble_a', (vx - 7.5, vy - 4.0), 0), prop('ruin_beam', (vx - 6.0, vy - 3.5), 70), prop('barrel', (vx - 9.6, vy - 5.0), 0, w=0.7),
        prop('rubble_b', (vx + 5.0, vy - 7.5), 20), prop('ruin_beam', (vx + 6.5, vy - 6.5), 120), prop('crate', (vx + 3.0, vy - 8.2), 15, w=0.9),
        prop('cart_wreck', (vx - 3.0, vy + 9.0), 80, r=1.5, h=1.2), prop('sacks', (vx + 1.0, vy + 8.5), 30, r=0.6, h=0.8),
        prop('statue_buried', (vx + 10.0, vy + 1.0), 250, r=1.0, h=2.6),
        prop('grave_mound', (vx - 12.0, vy + 4.0), 5, r=0.6, h=0.5), prop('grave_marker', (vx - 12.8, vy + 4.0), 60, r=0.25, h=1.1),
        prop('grave_mound', (vx - 12.0, vy + 7.0), -6, r=0.6, h=0.5), prop('grave_marker', (vx - 12.8, vy + 7.1), 70, r=0.25, h=1.1),
        prop('ash_huddle', (vx - 9.0, vy - 5.0), 30, r=0.5, h=1.0), prop('ash_lying_a', (vx + 4.0, vy + 2.5), 200, r=0.5, h=0.35),
        prop('wayside_shrine', (vx - 2.0, vy - 11.0), 0, r=0.65, h=1.5),
        prop('fire_pit', (vx - 7.6, vy - 2.6), 0, w=1.4, r=0.8, h=0.5, fire=True),   # 무너진 집 안 꺼져 가는 불 — 누군가 아직 버틴다
        prop('crate', (vx - 9.6, vy - 2.2), 80, w=0.9, r=0.5, h=0.9),
        # 목책 안: 노예 우리 셋(북쪽 담을 따라) · 천막 둘 · 모닥불 · 무기 걸이 · 깃발 · 빼앗은 짐
        prop('cage', (sx - 5.5, sy - 7.0), 180, r=1.2, h=2.3), prop('cage', (sx - 1.0, sy - 7.2), 170, r=1.2, h=2.3), prop('cage', (sx + 3.5, sy - 7.0), 190, r=1.2, h=2.3),
        prop('camp_tent', (sx - 5.7, sy + 4.5), 70, r=2.0, h=2.3), prop('camp_tent', (sx + 5.5, sy + 5.0), 290, r=2.0, h=2.3),
        prop('fire_pit', (sx, sy - 0.5), 0, w=1.6, r=0.9, h=0.5, fire=True),
        prop('weapon_rack', (sx + 6.5, sy - 3.5), 250, r=0.7, h=2.6), prop('banner_pole', (sx - 11.3, sy - 5.5), 270, r=0.35, h=3.3, until='z8'),
        prop('banner_pole', (sx + 11.0, sy - 4.0), 90, r=0.35, h=3.3, until='z8'),
        prop('crate', (sx + 2.5, sy + 7.0), 20, w=0.9, r=0.5, h=0.9), prop('sacks', (sx - 3.0, sy + 7.5), 40, r=0.6, h=0.8),
        prop('barrel', (sx - 7.5, sy - 1.5), 0, w=0.7, r=0.4, h=1.0), prop('cauldron', (sx + 2.0, sy + 2.0), 30, r=0.7, h=1.5),
        # 광산 길 · 입구: 갱도 버팀목 · 광차 · 드러난 룬 광맥 · 무너진 돌
        prop('mine_support', (79.0, 61.4), 160, r=0.3, h=3.5), prop('mine_cart', (60.5, 44.0), 110, r=0.9, h=1.2),
        prop('ore_vein', (69.0, 53.0), 20), prop('ore_vein', (60.0, 52.5), 300),
        prop('rubble_b', (68.5, 41.0), 0), prop('crate', (61.0, 50.5), 40, w=0.9, r=0.5, h=0.9), prop('barrel', (59.0, 47.5), 0, w=0.7, r=0.4, h=1.0),
        prop('lantern', (63.0, 45.5), 0, w=0.35),
        prop('mine_entrance', (71.5, 45.5), -30),
        # 광산 → 농가 길(고리)
        prop('cairn', (65.5, 35.0), 0, r=0.7, h=1.5), prop('ruin_wall_half', (66.5, 22.0), 270, r=1.2, h=2.4),
        prop('rubble_a', (57.0, 18.0), 0), prop('traveler_pack', (61.5, 6.0), 100, r=0.6, h=0.6), prop('rune_stone', (55.0, 4.0), 45, r=0.6, h=2.1),
        prop('mine_cart', (64.0, 12.0), 20, r=0.9, h=1.2),
    ]
    # g1.3.163(6단계 v2 4-0 · 성훈 님 12-21 「던전 바로 옆에 또 다른 입구」): 지상 광산 갱구는 던전 직행이 아니라
    # 꺼진 들판 밑 광부 야영지로 내려간다(광산 던전은 그 야영지 끝 깊은 갱도). 예전 곁의 '갱도 옆 꺼진 굴'(14.5m)은 뺐다.
    M += [dict(id='mine', type='exit', to='under_01', at=[69.2, 49.5], r=2.2, arrive=list(UNDER_ARRIVE_MINE),
               name='무너진 룬 광산 갱도 — 광부 야영지로', look='mine'),
          dict(id='lamp_village', type='lamp', at=[vx + 4.0, vy - 10.5], r=2.8, name='가라앉은 마을'),
          dict(id='lamp_mine', type='lamp', at=[57.8, 45.4], r=2.8, name='광산 길', hold='z9'),
          dict(id='lamp_stockade', type='lamp', at=[sx, sy - 3.8], r=2.8, name='약탈단 목책', hold='z8'),
          dict(id='b7', type='reward', reward='named', at=[sx, sy + 3.0], name='빚 받는 네드', mobs=[['xbow', 'named', 'xbow_ned'], ['raider', ''], ['raider', '']]),
          dict(id='b8', type='reward', reward='elite_chest', at=[vx + 29.0, vy + 3.0], name='정예 무리', look='cellar', cache_name='무너진 창고 더미')]
    # 광맥 절벽(g1.3.97, 시안 a08 · cliff_kit.make_ore_cliff): 두 광산 길(서 s_path3 · 북 s_path4) 사이 솟은 땅에 선 세로 결 바위 기둥
    # 무더기(높이 15~30m), 동·남 면 틈에 주황 광맥 — 길을 걸으면 화면 위·왼쪽으로 벽이 솟는다. 걷는 곳 밖이라 막힘 없음.
    # 처음엔 광산 입구 북동쪽 낭떠러지에 세웠으나 광산 마당에선 화면 오른쪽 끝에만 걸리고, 북쪽 길에선 카메라 쪽 덩어리였다.
    L += [dict(id='ore_cliff', look='ore_cliff', at=[50.0, 20.0], size=[15.0, 29.0], h=30, solid=False, name='광맥 절벽')]
    P += [prop('rune_lamp', (vx + 4.0, vy - 10.5), 45, r=0.45, h=2.6, lit=False, id='lamp_village'),
          prop('rune_lamp', (57.8, 45.4), 45, r=0.45, h=2.6, lit=False, id='lamp_mine'),
          prop('rune_lamp', (sx, sy - 3.8), 45, r=0.45, h=2.6, lit=False, id='lamp_stockade')]
    # g1.3.69: 구역마다 무리 밀도(gap 무리 사이 m · packs 무리 수) — 새 지역이 좁아 기본(20m · 5)으로는 0~1무리뿐이었다
    Z += [dict(id='z7', name='가라앉은 마을', faction='sunken', gap=11, packs=6, safe=7, areas=['s_village']),
          dict(id='z8', name='사슬 약탈단 목책', faction='raiders', gap=9, packs=6, areas=['s_stockade', 's_toll'],
               hold=dict(lamp='lamp_stockade', text='룬 사슬에서 풀린 사람들이 잿불 야영지로 떠났다')),
          dict(id='z9', name='무너진 룬 광산', faction='raiders', gap=11, packs=5, safe=7, areas=['s_path3', 's_minehead', 'mine_pit'],
               hold=dict(lamp='lamp_mine', text='약탈단에 끌려와 광맥을 파던 광부가 풀려나 야영지 대장간으로 갔다'))]
    # ------------------------------------------------ 동쪽 끝 → 고대 유적 발굴지(z10)
    # g1.3.99: 대심연 가장자리(z11)는 뺌 — 대심연은 엔드 콘텐츠라 지상에서 보이지 않는다(6단계 월드 설계안 v2 3장).
    # 발굴지는 R4 지도가 생길 때까지 여기 둔다.
    dig = (212.0, -93.0)
    A += [
        path([(173.0, -97.0), (186.0, -93.0), (198.0, -93.0)], 6.0, 'trail', id='e_path', edge='rocks'),
        blob(dig, 15.0, 'dig', 3.1, id='e_dig', edge='rocks'),
    ]
    dx, dy = dig
    B += [
        # 발굴지: 고대 구조물 조각이 땅 위로 드러남 · 흙더미 · 약탈단의 발굴 천막
        circle((dx - 6.0, dy - 9.0), 2.0, 'prop', h=8.0),                        # rt_shard 밑동
        circle((dx + 8.0, dy - 7.0), 2.0, 'prop', h=8.0),
        circle((dx - 1.63, dy + 1.63), 1.3, 'prop', h=1.6), circle((dx + 1.63, dy - 1.63), 1.3, 'prop', h=1.6),   # 반쯤 파낸 고리 문 받침
        ruin([(dx - 13.0, dy + 2.0), (dx - 13.0, dy + 6.0)], 1.2),
        circle((196.0, -99.5), 1.3, 'rock', h=2.0), circle((228.0, -90.0), 1.4, 'rock', h=2.0),
    ]
    P += [
        prop('rt_shard', (dx - 6.0, dy - 9.0), 30), prop('rt_shard', (dx + 8.0, dy - 7.0), 300),
        prop('rt_ring_gate', (dx, dy), 45),
        prop('conduit_frag', (dx - 9.0, dy + 3.0), 70, r=0.0), prop('conduit_frag', (dx + 9.5, dy + 2.0), -30, r=0.0),   # 긴 도관(rt_vein)은 검정·금 줄무늬로 읽혀 조각으로
        prop('crystal_cluster_a', (dx - 11.0, dy - 3.0), 20, r=0.9, h=2.0), prop('crystal_cluster_b', (dx + 12.0, dy - 2.0), 200, r=0.6, h=1.2),
        prop('dirt_heap', (dx - 6.0, dy + 6.0), 30, r=1.2, h=0.9), prop('dirt_heap', (dx + 9.0, dy + 5.0), 110, r=1.2, h=0.9),
        prop('mine_support', (dx - 3.0, dy - 4.5), 45, r=0.3, h=3.5), prop('mine_cart', (dx + 6.0, dy + 1.0), 70, r=0.9, h=1.2),
        prop('camp_tent', (dx - 10.0, dy - 9.5), 110, r=2.0, h=2.3), prop('cage', (dx + 11.0, dy - 9.0), 230, r=1.2, h=2.3),
        prop('crate', (dx - 7.0, dy - 5.0), 15, w=0.9, r=0.5, h=0.9), prop('sacks', (dx + 7.5, dy - 3.5), 60, r=0.6, h=0.8),
        prop('banner_pole', (dx - 13.5, dy - 5.0), 90, r=0.35, h=3.3, until='z10'), prop('lantern', (dx - 8.5, dy - 6.5), 0, w=0.35),
        prop('ore_vein', (dx + 10.0, dy - 11.0), 180), prop('glow_shrooms', (dx + 13.0, dy + 6.0), 30, r=0.8, h=0.7),
        # g1.3.163: 공방 고대 문은 지하 고대 석축 끝으로(6단계 v2 4-0 — 지상 입구는 지하 필드로). 여기엔 파다 만 흙과 도관 조각만
        prop('dirt_heap', (dx + 2.0, dy + 7.5), 10, r=1.2, h=0.9), prop('conduit_frag', (dx + 4.5, dy + 8.0), 80, r=0.0),
        prop('ruin_beam', (183.0, -96.5), 30), prop('cairn', (190.0, -89.5), 0, r=0.7, h=1.5), prop('rune_stone', (178.0, -91.5), 45, r=0.6, h=2.1),
    ]
    M += [dict(id='lamp_dig', type='lamp', at=[197.0, -88.5], r=2.8, name='유적 발굴지', hold='z10'),
          dict(id='b9', type='reward', reward='elite_chest', at=[dx + 3.0, dy - 6.0], name='정예 무리', look='raider_crate', cache_name='약탈단 궤짝')]
    P += [prop('rune_lamp', (197.0, -88.5), 45, r=0.45, h=2.6, lit=False, id='lamp_dig')]
    Z += [dict(id='z10', name='고대 유적 발굴지', faction='raiders', gap=10, packs=6, safe=7, areas=['e_dig', 'dig_wide'],
                hold=dict(lamp='lamp_dig', text='고대 유적을 파헤치던 발굴꾼이 풀려나 야영지 기록관을 찾아갔다'))]
    return A, B, L, P, M, Z


# ---------------------------------------------------------------- 탐험 상호작용(g1.3.126)
# 성훈 님 12-21 「보물상자만 냅다 박아두지 말고 궤짝·부서진 더미에서 줍거나, 룬비석을 건드리는 등 여러 상호작용·획득·연계」
# → 6단계 월드 설계안 v2 7장. 표식 type 'interact': what = cache(그릇 — 곳마다 모양) · remains(주검·짐 뒤지기) · stele(꺼진 룬 비석 탁본)
#   · rubble(부수면 밑에 묻힌 것이 드러남 — hidden_by) · cage(부수면 갇힌 사람이 야영지로). 규칙 src/sim/interacts.gd, 그림 interact_view.gd.
# 자리는 tests/interact_spots.gd로 걸을 수 있고 소품·표식과 떨어진 곳을 골랐다.
def find(id_, what, at, name='', title='', text='', yaw=45, **kw):
    d = dict(id=id_, type='interact', what=what, at=[round(at[0], 2), round(at[1], 2)], yaw=yaw)
    if name:
        d['name'] = name
    if title:
        d['title'] = title
    if text:
        d['text'] = text
    d.update(kw)
    return d


# g1.3.218 세력 자리(성훈 님 12-22 「왜 망자들이 바로 근처에 있고 바로 근처에 약탈꾼들이 있고 컨셉이 너무 이상해」):
# 가라앉은 마을(망자)은 야영지 남문에서 약 95m 남쪽, 약탈단 목책은 동쪽 상단 길목(늦불 마을 ↔ 광산) — 서로 120m 넘게 떨어짐.
# 두 곳의 집·담·물건은 모두 이 가운데 자리에서 잰 거리로 적는다(옮길 땐 여기만 바꾼다). 구역·등불·표식 id는 옛 저장이 읽으므로 그대로.
VILLAGE = (-7.0, 98.0)
STOCKADE = (112.5, 60.0)

FIELD_CAGES = [(STOCKADE[0] - 1.0, STOCKADE[1] - 7.2), (223.0, -102.0)]   # 원래 빈 우리 소품 자리 → 갇힌 사람이 든 우리(상호작용)로 바꿈


def field_finds():
    """잿빛 들판 상호작용 15곳(설계안 v2 7-2: 지상 지역 그릇 2~3 + 다른 것 12~18, R1 고유 = 갇힌 사람).
    그릇은 보상 표식 넷(정예가 지킴, 모양 넷 모두 다름) + 잔해 밑 하나. 주검 5 · 비석 4 · 잔해 2 · 우리 2."""
    M = [
        # 룬 금고 상자(12-23 성훈 님: 금고는 대장장이 일이 아니라 따로) — 두르간 화로와 해독가 사이 빈터. 모양은 지금 있는 룬 궤짝
        find('camp_vault', 'vault', (-26.2, -17.2), '룬 금고 상자', look='rune_case', yaw=130),
        # 주검·짐(사연 한 줄 + 작은 보상)
        find('f_rem1', 'remains', (73.5, -5.2), '밭둑에 쓰러진 농부', '밭둑에 쓰러진 농부',
             '재가 된 손이 아직 괭이 자루를 쥐고 있다. 품 안 주머니에 씨앗 한 줌 — 태양이 돌아오면 심으려 했던 것일까. 씨앗마저 잿빛이다.', yaw=200),
        find('f_rem2', 'remains', (-11.5, -51.4), '길을 나선 전령', '길을 나선 전령',
             '봉인된 편지 통이 비어 있다. 통 안쪽에 급히 긁은 글씨 — 「북쪽 숲이 저절로 빛난다. 등불도 없고 사람도 없다. 밝은데 하나도 따뜻하지 않다. 백성을 이리로 데려오면 안 된다.」', yaw=120),
        find('f_rem3', 'remains', (VILLAGE[0] + 3.0, VILLAGE[1] - 4.2), '우물가에 굳은 사람', '우물가에 굳은 사람',
             '아이 신발 한 짝을 끌어안은 채 굳었다. 물이 차오르던 날 마을 사람들은 우물의 룬을 꺼 버렸다고 한다. 그날부터 이 마을은 가라앉았다.', yaw=330),
        find('f_rem4', 'remains', (63.3, 27.0), '도망친 광부', '도망친 광부',
             '발목에 끊긴 룬 사슬이 감겨 있다. 고리마다 사슬 약탈단의 낙인 — 사람의 룬을 묶어 걸음을 무겁게 하는 것. 그는 여기까지 와서 쓰러졌다.', yaw=60),
        find('f_rem5', 'remains', (139.4, -93.8), '화로지기의 마지막 자리', '화로지기의 마지막 자리',
             '부싯돌, 기름 먹인 심지, 그리고 나무패 하나. 「불을 꺼뜨리지 마라. 꺼지면 아래 것들이 올라온다.」 화로는 꺼져 있다.', yaw=250),
        # 꺼진 룬 비석 탁본(룬 + 기록 조각 · 탁본 수만큼 이 땅 룬 제단 축복이 세짐 — 연계)
        find('f_stele1', 'stele', (93.5, -74.2), '성벽 수호 비석', '성벽 수호 비석 탁본',
             '「이 성벽은 태양의 룬으로 굳혔으니 무너지지 않으리라.」 성벽은 무너졌다. 밑돌에 덧새긴 글 — 룬이 꺼지자 돌은 그냥 돌이 되었다.', yaw=20),
        find('f_stele2', 'stele', (-9.0, -94.2), '숲 경계 비석', '숲 경계 비석 탁본',
             '「여기서부터 빛 결정 숲. 결정의 빛을 따라 걷되, 빛이 너를 따라오거든 돌아서라.」', yaw=60),
        find('f_stele3', 'stele', (153.5, -86.8), '화로 고원 이정 비석', '화로 고원 이정 비석 탁본',
             '옛 왕국의 길 표식. 동쪽 화살 밑에 「룬 공방 — 허가받은 자만」. 누군가 칼로 덧그었다. 「허가할 자가 남지 않았다.」', yaw=30),
        find('f_stele4', 'stele', (45.8, -23.8), '밭머리 풍요 비석', '밭머리 풍요 비석 탁본',
             '「해마다 첫 이삭을 이 돌에 바친다.」 풍요의 룬은 꺼졌는데, 비석 밑에는 누군가 올려 둔 마른 이삭 한 줌이 아직 있다.', yaw=70),
        # 무너질 잔해(때려 부수면 밑에 묻힌 것이 드러남)
        find('f_rub1', 'rubble', (103.5, -66.8), '금 간 성벽 잔해', yaw=10),
        find('f_hid1', 'cache', (103.5, -66.8), '잔해에 묻힌 수비대 궤짝', look='raider_crate', hidden_by='f_rub1', yaw=10),
        find('f_rub2', 'rubble', (VILLAGE[0] - 9.8, VILLAGE[1] + 8.0), '내려앉은 지붕 더미', yaw=300),
        find('f_hid2', 'remains', (VILLAGE[0] - 9.8, VILLAGE[1] + 8.0), '지붕에 깔린 사람', '지붕에 깔린 사람',
             '지붕이 내려앉을 때 누군가를 밖으로 밀어낸 모양이다. 문턱 너머 작은 발자국이 굳어 있다 — 살아서 나갔기를.', hidden_by='f_rub2', yaw=300),
        # 사슬 우리(부수면 갇힌 사람이 풀려 잿불 야영지로 — 야영지에 나타남)
        find('cage_stockade', 'cage', FIELD_CAGES[0], '사슬 우리', text='자물쇠가 부서지고 우리 문이 열렸다', yaw=170),
        find('cage_dig', 'cage', FIELD_CAGES[1], '발굴꾼의 우리', text='풀려난 발굴꾼이 잿불 야영지로 떠났다', yaw=230),
    ]
    P = caged(FIELD_CAGES[1], (212.0, -93.0)) + freed_npcs()
    return M, P


def caged(at, face):
    """발굴지의 우리에 갇힌 발굴꾼(부수면 사라짐)."""
    return [dict(npc('npc_hood', 'sit_idle', (at[0], at[1] + 0.1), face, phase=1.2, routine=['sit_nod'],
        until='cage_dig', name='갇힌 발굴꾼', lines=['고대 문을 열 줄 안다 했더니 가뒀네.', '꺼내 주게.']), who='freed_digger')]


def prisoners(cages, face, out):
    """q_m03(g1.3.292): 약탈단 목책의 우리 셋에 갇힌 사람들. 문이 열리면 out 길로 나간다."""
    P = []
    for i, (body, at, tint) in enumerate(zip(('npc_f', 'npc_m4', 'npc_m2'), cages, ([0.5, 0.46, 0.42], [0.46, 0.44, 0.4], [0.5, 0.48, 0.45]))):
        d = npc(body, 'sit_ground', (at[0], at[1] + 0.1), face, tint=tint, phase=0.4 + 0.9 * i, name='갇힌 사람',
                lines=['누구세요? 약탈단 아니에요?', '물 있어요? 조금만요.'] if i == 0 else ['쉿. 감독 들어요.'])
        del d['r'], d['h']
        d.update(who='prisoner' if i == 0 else 'prisoner%d' % i, wild=True,
                 walks=[dict(on='m03_free', path=[[at[0], at[1] + 2.4], [out[0][0] + i, out[0][1]]] + [list(q) for q in out[1:]], gone=True)])
        P.append(d)
    return P


def freed_npcs():
    """우리에서 풀려나 야영지 화톳불 곁에 선 사람(부순 뒤에만)."""
    return [
        npc('npc_f', 'tired', (-14.0, -17.0), CAMP_TORCH, phase=2.1, routine=['idle', 'look_around'], tint=[0.5, 0.46, 0.42],
            after='m03_free', name='목책에서 풀려난 사람',
            lines=['밤에 사슬 소리가 안 나니까 자꾸 깨요.', '여기선 물을 아무 때나 마셔도 된대요.']),
        npc('npc_hood', 'idle', (-19.0, -11.7), CAMP_TORCH, phase=0.6, routine=['look_around'], after='cage_dig', name='풀려난 발굴꾼',
            lines=['발굴지 고리 문 밑에 계단이 있었소.', '공방 사람들은 그걸 「도관」이라 불렀지.']),
    ]


# 들판 ↔ 꺼진 들판 밑(under_01) 꺼진 구멍 셋(성훈 님 12-21 15:51 「무너져서 자연스럽게 지하로 내려갈 수 있는 구멍」).
# 구멍(landmark sinkhole)은 걷는 곳 바로 밖 땅을 판다(FieldTerrain 구덩이) — 가장자리 표식에 서면 내려간다.
# *_AT = 들판 구멍 가운데 · *_EXIT = 들판 출구 표식 · *_BACK = 지하에서 올라왔을 때 들판에 서는 자리
SINK_VILLAGE_AT, SINK_VILLAGE_EXIT, SINK_VILLAGE_BACK = [(round(VILLAGE[0] + dx, 1), round(VILLAGE[1] + dy, 1)) for dx, dy in ((-43.7, 8.4), (-38.5, 8.0), (-34.0, 6.6))]
SINK_MINE_AT, SINK_MINE_EXIT, SINK_MINE_BACK = (52.0, 54.0), (55.0, 52.2), (58.6, 49.6)
SINK_DIG_AT, SINK_DIG_EXIT, SINK_DIG_BACK = (197.0, -106.5), (200.4, -103.4), (204.0, -99.6)
# under_01 던전 문(g1.3.163 — 올라가는 길에서 40m 넘게, 구역 맨 끝)
MINE_DEEP_EXIT, MINE_DEEP_BACK = [65.3, -53.5], [63.0, -47.5]
VAULT_DOOR_AT, VAULT_DOOR_YAW = (61.6, -94.2), -60
VAULT_DOOR_EXIT, VAULT_DOOR_BACK = [59.3, -92.9], [56.8, -91.5]
# under_01에 내려가 서는 자리(지하 쪽 up_* 출구 옆)
UNDER_ARRIVE_VILLAGE, UNDER_ARRIVE_MINE, UNDER_ARRIVE_DIG = (5.5, 5.5), (53.0, -17.0), (35.5, -76.5)


def sinkhole(id_, at, exit_at, r, to_arrive, name, lead_from):
    """들판의 꺼진 구멍 하나: 구멍 가장자리까지 걷는 길 조각(lead) + 구멍 표식 + 출구."""
    area = path([lead_from, exit_at], 3.6, 'trail', id='sink_' + id_ + '_p')
    lm = dict(id='sink_' + id_, look='sinkhole', at=[at[0], at[1]], r=r, h=8.0, solid=False, name=name)
    mk = dict(id='sink_' + id_, type='exit', to='under_01', at=[exit_at[0], exit_at[1]], r=2.0, arrive=list(to_arrive),
              look='sinkhole', name=name)
    return area, lm, mk


def camp_ground():
    """잿불 야영지의 걷는 곳(마당·광장·안길·문 앞). 큰 들판 첫 장(ash_west)도 같은 좌표로 쓴다."""
    return [
        poly([(-30.6, -24.6), (-27.6, -27.6), (1.0, -27.6), (1.0, 1.6), (-27.8, 1.6), (-30.6, -1.2)], 'yard',
             id='camp_yard', edge='camp'),
        circle(CAMP_TORCH, 6.6, 'yard', id='camp_plaza', edge='camp'),
        path([(CAMP_TORCH[0] + 5.5, CAMP_TORCH[1]), (4.5, -12)], 4.2, 'road', id='camp_road', edge='camp'),
        path([(-14.0, -17.5), (-13.0, -20.2)], 2.2, 'trail', id='camp_p_lodge', edge='camp'),
        path([(-18.5, -16.0), (-22.6, -19.6)], 2.0, 'trail', id='camp_p_smithy', edge='camp'),
        path([(-20.0, -12.2), (-23.6, -12.5)], 2.0, 'trail', id='camp_p_archive', edge='camp'),
        path([(-17.6, -7.6), (-19.2, -5.6)], 2.0, 'trail', id='camp_p_fire', edge='camp'),
        path([(-10.4, -8.0), (-7.4, -4.4)], 2.0, 'trail', id='camp_p_wagon', edge='camp'),
        rect((2, -26), (8, -1), 'grass', id='camp_front', edge='camp'),
        path([(-3.6, -13.0), (-3.8, -24.0), (-4.0, -29.0)], 3.0, 'trail', id='camp_p_north', edge='camp'),
        path([(-13.5, -6.0), (-13.5, 1.6), (-13.0, 4.0)], 3.0, 'trail', id='camp_p_south', edge='camp'),
        path([(-19.4, -9.4), (-23.6, -7.4), (-34.0, -6.0)], 3.0, 'trail', id='camp_p_west', edge='camp'),
    ]


def field_01():
    """잿빛 들판(세계관 바이블 1-6 '잿빛 평원 + 무너진 나라의 터', 그림 사양서 1장 지상 1스테이지).
    구역마다 분위기 하나(라스트 에포크): 초소 = 무너진 감시탑·돌담 / 농가 = 무너진 집·곳간·밭담 /
    성벽 = 두꺼운 성벽·성문·수호 석상 / 고원 = 거대 화로·고대 도관 파편·꺼진 룬 비석(지하 입구 둘레에 몰림).
    가장자리(edge, g1.3.129 성훈 님 12-21 「같은 오브젝트만」): 들판·농가·샛길 = farm(죽은 밭·울타리·짚더미·외딴 나무·농가),
    남쪽 마을·큰길·성벽 마당 = town(외성 성읍: 무너진 집·골목 아치·거리 등·우물), 성벽 북쪽·성 앞 = ruin, 북쪽 숲 어귀만 forest,
    고원·동쪽 언덕길·발굴지 = rocks(노두·돌무지·옛 길 돌), 광산길 = cliff."""
    road = [(6.5, -12), (14, -10), (32, -18), (52, -16), (70, -26), (84, -44), (90, -62),
            (104, -78), (126, -84), (146, -92), (160, -103)]
    areas = [
        # 열린 곳(구역 4개)
        # 잿불 야영지(바이블 3-2 「폐허 자재로 지은 요새 · 등불 통로」, g1.2.0): 담 안 마당에서 시작해
        # 룬 횃불 광장 → 등불 통로 → 동쪽 문 → 들판으로 걸어 나간다. 담 밖은 죽은 숲 + 어둠(edge 'camp').
        poly([(-30.6, -24.6), (-27.6, -27.6), (1.0, -27.6), (1.0, 1.6), (-27.8, 1.6), (-30.6, -1.2)], 'yard',
             id='camp_yard', edge='camp'),
        circle(CAMP_TORCH, 6.6, 'yard', id='camp_plaza', edge='camp'),
        path([(CAMP_TORCH[0] + 5.5, CAMP_TORCH[1]), (4.5, -12)], 4.2, 'road', id='camp_road', edge='camp'),
        # 발길로 다져진 흙길: 광장 → 숙소 문 · 대장간 · 기록실 · 모닥불 · 수레
        path([(-14.0, -17.5), (-13.0, -20.2)], 2.2, 'trail', id='camp_p_lodge', edge='camp'),
        path([(-18.5, -16.0), (-22.6, -19.6)], 2.0, 'trail', id='camp_p_smithy', edge='camp'),
        path([(-20.0, -12.2), (-23.6, -12.5)], 2.0, 'trail', id='camp_p_archive', edge='camp'),
        path([(-17.6, -7.6), (-19.2, -5.6)], 2.0, 'trail', id='camp_p_fire', edge='camp'),
        path([(-10.4, -8.0), (-7.4, -4.4)], 2.0, 'trail', id='camp_p_wagon', edge='camp'),
        # 문 밖 앞마당(들판 서쪽 끝 띠)
        rect((2, -26), (8, -1), 'grass', id='camp_front', edge='camp'),
        poly([(2, -2), (40, -2), (47, -10), (45, -30), (32, -40), (12, -38), (2, -26)], 'grass', id='z1_meadow', edge='farm'),
        poly([(40, -3), (78, -3), (90, -14), (92, -34), (78, -46), (56, -42), (44, -30)], 'farm', id='z2_farm', edge='farm'),
        poly([(70, -40), (106, -40), (112, -62), (70, -62)], 'stone', id='z3_court', edge='town'),
        poly([(70, -58), (114, -58), (120, -86), (98, -94), (74, -88)], 'grass', id='z3_north', edge='ruin'),
        # 무너진 성 앞마당(g1.3.95): 마당 북쪽 끝에서 성 정면 1m 앞까지 — 성벽 밑까지 걸어가 올려다보게(카메라가 북쪽을 위로
        # 10m 남짓만 보여 줘서, 멀리서는 성 밑동이 화면 위 끝에 걸린다). 서쪽 끝은 샛길(b3)과 이어짐
        poly([(76.5, -88.4), (98, -93.9), (106, -94.6), (106, -95.9), (78.0, -96.5)], 'stone', id='z3_keep', edge='ruin'),
        poly([(112, -70), (150, -72), (176, -88), (178, -112), (150, -120), (122, -106), (110, -90)], 'ash',
             id='z4_plateau', edge='rocks'),
        # 큰길(돌로 깐 길: 길가 돌은 화면이 길 모양을 따라 놓는다)
        path(road, 8, 'road', id='main_road', edge='town'),
        # 고리 1: 초소 들판 북쪽 → 서쪽 숲길 → 성벽 북쪽(성문 우회)
        path([(24, -36), (26, -52), (44, -70), (60, -78), (76, -80)], 7, 'trail', id='loop_west', edge='farm'),
        # 고리 2: 농가 동쪽 → 동쪽 언덕길 → 화로 고원(성문 우회)
        path([(90, -30), (110, -34), (128, -48), (134, -62), (132, -76)], 7, 'trail', id='loop_east', edge='rocks'),
        # 샛길 + 끝 공간(보상). g1.3.43(성훈 님 12-16 「동그란 구석 가는 길이 너무 뻔해」): 곧은 막대 + 동그라미 대신
        # 굽이진 길(입구에서 보상이 바로 안 보임) + 울퉁불퉁한 빈터, 두 곳은 숲·바위 틈 좁은 길로 뒤쪽 입구가 하나 더 있다.
        path([(34, -60), (29, -67), (21, -69), (14, -64), (10.9, -62)], 5.5, 'trail', id='b1_path', edge='farm'),
        path([(14, -36), (9.5, -43), (9, -50), (8.4, -56)], 3.2, 'trail', id='b1_squeeze', edge='farm'),
        blob((8, -60), 8.5, 'grass', 0.7, id='b1_pocket', edge='farm'),
        path([(88, -12), (95, -17.5), (103, -17.5), (108, -13.5)], 5.5, 'trail', id='b2_path', edge='farm'),
        blob((112, -9), 7.8, 'stone', 2.1, id='b2_pocket', edge='farm'),
        path([(80, -86), (76, -94), (69, -97), (65, -104), (61, -105)], 5.5, 'trail', id='b3_path', edge='ruin'),
        path([(56, -76), (51.5, -84), (53, -94), (53.5, -99)], 3.4, 'trail', id='b3_squeeze', edge='rocks'),
        blob((54, -104), 10, 'ash', 4.0, id='b3_pocket', edge='rocks'),
        path([(128, -48), (134, -40.5), (141, -36.5), (147, -38)], 5.5, 'trail', id='b4_path', edge='farm'),
        blob((150, -40), 8.2, 'grass', 0.8, id='b4_pocket', edge='farm'),
        path([(124, -104), (118.5, -111.5), (116, -119.5), (109, -121), (106.8, -119.2)], 5.5, 'trail', id='b5_path', edge='rocks'),
        blob((104, -117), 7.8, 'ash', 1.4, id='b5_pocket', edge='rocks'),
        # 농가 북서쪽 → 숲 사이 좁은 지름길 → 서쪽 숲길(고리 안쪽을 가로지름)
        path([(52, -36), (49, -48), (46, -60), (44, -68)], 3.6, 'trail', id='cut_west', edge='farm'),
    ]
    blocks = [
    ] + camp_blocks() + [
        # 무너진 성벽(두께 3m): 성문(86~94)으로만 남북이 이어짐
        rect((64, -61.5), (86, -58.5), 'rampart', h=4.5),
        rect((94, -61.5), (120, -58.5), 'rampart', h=4.5),
        # z1 초소: 감시탑 둘레에 남은 돌담 조각
        ruin([(31, -4), (31, -10)], 2.4), ruin([(31.5, -12.6), (34.5, -12.6)], 1.6), ruin([(44, -4), (44, -8.5)], 0.9),
        # z1 들판 북쪽: 옛 병영 터(ㄱ자 벽 + 낮은 담) — 넓은 들판을 둘로 나누는 엄폐 덩어리
        ruin([(17, -31), (12, -31), (12, -25)], 2.6), ruin([(21, -31), (24.5, -31)], 1.2),
        circle((38, -32), 1.0, 'tree', h=5.0),
        # z2 버려진 농가: 지붕 없는 집(북·서벽 높고, 카메라 쪽 남·동벽은 낮게, 문 자리 비움)
        ruin([(71.5, -15.5), (60.5, -15.5), (60.5, -13)], 3.6), ruin([(60.5, -10.5), (60.5, -8.5)], 2.0),
        ruin([(60.5, -8.5), (64, -8.5)], 1.0), ruin([(67.5, -8.5), (71.5, -8.5), (71.5, -11.5)], 0.9),
        # z2 곳간 터(ㄱ자) · 밭담
        ruin([(86, -31), (80, -31), (80, -26)], 3.0),
        ruin([(48.5, -18), (48.5, -24)], 1.0), ruin([(74.5, -8), (74.5, -12.5)], 1.0), ruin([(74.5, -15.5), (74.5, -19.5)], 1.0),
        ruin([(56, -35.5), (64, -35.5)], 1.6),
        # z3 성벽 마당·북쪽
        ruin([(96, -45), (102, -45)], 1.2),
        ruin([(106, -84), (100, -84), (100, -79)], 2.8),
        circle((84, -74), 1.0, 'tree', h=5.0), circle((110, -72), 2.4, 'rock', h=2.6), circle((96, -86), 1.4, 'rock', h=1.6),
        # z4 고원: 무너진 사당 벽
        ruin([(134, -100), (128, -100), (128, -95)], 2.6),
        # 잊힌 지하 묘소 입구 흙 언덕(g1.3.9, crypt_entrance 모델): 표식(166, -108) 뒤(화면 위)로 3.5m — 문턱 앞은 비움
        circle((166 - 3.5 * 0.7071, -108 - 3.5 * 0.7071), 3.3, 'prop', h=2.6),
        circle((162, -82), 2.6, 'rock', h=3.0), circle((126, -88), 1.8, 'rock', h=2.0), circle((170, -98), 1.2, 'tree', h=5.5),
        circle((118, -40), 1.0, 'tree', h=5.0), circle((40, -60), 1.0, 'tree', h=5.0),
        # 샛길 끝 공간
        ruin([(2, -64), (2, -56.5)], 2.4), ruin([(146, -45.5), (154, -45.5)], 2.2),
    ]
    landmarks = [
        # 잿불 야영지 문(열림): 망루 두 기초만 막힌다(camp_blocks). 시작은 담 안 룬 횃불 옆
        dict(id='camp', look='camp_gate', at=[0.9, -12], size=[2.6, 6.4], h=5, yaw=90, solid=False, name='잿불 야영지'),
        dict(id='tower', look='tower', at=[38, -8], r=3.4, h=8, name='무너진 감시탑'),
        dict(id='farmhouse', look='ruin_house', at=[66, -12], size=[11, 7], h=3.6, solid=False, name='버려진 농가'),
        dict(id='gate', look='gate', at=[90, -60], size=[8, 3], h=7, solid=False, name='성벽 문'),
        # 무너진 성(g1.3.95, 시안 a05 · castle_kit.make_giant_keep): 성벽 문 너머 마당(z3_north) 북쪽 끝 — 마당에서 북쪽을 보면
        # 정면(남쪽 면)이 서고, 뒤(화면 위)는 걷는 곳이 없어 주인공을 가리지 않는다. 서쪽 작은 탑 · 아치 성벽 · 동쪽 큰 탑 18m
        dict(id='keep', look='giant_keep', at=[91, -101], size=[26, 8.6], h=19.4, name='무너진 성'),
        dict(id='brazier', look='brazier', at=[146, -102], r=3.5, h=4.5, name='거대 화로'),
    ]
    props = [
        # 문 밖: 짐 몇 개 · 초소 잔해 · 꺼진 룬 비석
        prop('barrel', (3.2, -16.6), 0, w=0.7), prop('crate', (3.1, -7.6), 25, w=0.9), prop('rubble_a', (2.6, -0.4), 0),
        prop('rubble_a', (41.5, -12.8), 20), prop('rubble_b', (35.5, -3.4), 0), prop('ruin_beam', (33.5, -14.2), 70),
        prop('rubble_b', (14.5, -28), 90), prop('ruin_beam', (15.5, -26.5), 35), prop('rubble_a', (22.5, -32.5), 0),
        prop('rune_stone', (6, -33), 50, r=0.6, h=2.1),
        # z2: 농가 안 잔해·들보·통, 곳간 잔해
        prop('rubble_a', (69, -14), 0), prop('ruin_beam', (64.5, -13.4), 20), prop('ruin_beam', (68.5, -10.6), 110),
        prop('barrel', (61.8, -14.3), 0, w=0.7), prop('crate', (62.2, -9.6), 30, w=0.9),
        prop('rubble_b', (83, -28.5), 10), prop('ruin_beam', (82, -27), 60),
        # z3: 성문 앞 수호 석상 둘 · 꺼진 룬 비석
        prop('statue_buried', (84.6, -55.2), 30, r=1.0, h=2.6), prop('statue_buried', (95.4, -55.2), 60, r=1.0, h=2.6),
        prop('rubble_b', (87.5, -63.5), 0), prop('rubble_a', (78, -57), 0), prop('rubble_a', (108, -57), 0),
        # z3 성문 앞 마당(g1.3.11): 바위 둘 대신 마른 룬 샘(마당 동쪽 한가운데) + 서·동 가장자리 줄 — 옛 왕국 안뜰이었음을 읽히게.
        # g1.3.63: 줄의 '무너진 열주'(고전 기둥 — 아트 규칙 0-7 금지)를 룬 비석·땅을 뚫고 나온 고대 조각·안뜰을 뚫고 자란
        # 청록 결정으로 바꿈(막힘 r·h는 그대로 → 지도 균형 그대로). 카메라 쪽(남) 줄은 두지 않는다(가림)
        prop('rune_fountain', (100.5, -51.0), 15, r=2.35, h=1.4),
        prop('crystal_cluster_a', (78.0, -48.4), 40, r=0.9, h=1.8),
        prop('rune_stone', (72.6, -44.0), 10, r=0.55, h=2.3), prop('rt_shard', (72.8, -48.8), 200, w=1.9, r=0.9, h=1.8),
        prop('rune_stone', (73.0, -53.4), 75, r=0.55, h=2.3),
        prop('rune_stone', (106.8, -43.4), 30, r=0.55, h=2.3), prop('rt_shard', (107.8, -48.0), 300, w=1.9, r=0.9, h=1.8),
        prop('rune_stone', (108.9, -52.8), 140, r=0.55, h=2.3), prop('crystal_cluster_a', (104.0, -56.4), 120, r=0.9, h=1.8),
        prop('rubble_a', (103, -81.5), 0), prop('rune_stone', (78, -84), 45, r=0.6, h=2.1),
        # z4: 지하 입구로 갈수록 고대 도관 파편·꺼진 룬 비석이 늘어난다(하강 예고, 아트 규칙 0-7)
        prop('rubble_a', (131, -97.5), 0), prop('conduit_frag', (161.5, -93.5), 25, r=1.5, h=0.8),   # g1.3.17: 길 가장자리(157, -98)에서 길 밖으로. g1.3.33 돌 수로(낮음)
        prop('conduit_frag', (174, -100), -30, r=1.5, h=0.8), prop('conduit_frag', (150, -113), 75, r=1.5, h=0.8),
        prop('rune_stone', (158.5, -105.0), 45, r=0.6, h=2.1), prop('rune_stone', (170, -112), 25, r=0.6, h=2.1),
        prop('rune_stone', (163.5, -116), 60, r=0.6, h=2.1), prop('rune_stone', (138, -79), 45, r=0.6, h=2.1),
        # 샛길 끝 공간
        prop('rubble_a', (13, -63), 0), prop('rune_stone', (107, -6), 45, r=0.6, h=2.1),
        prop('rune_stone', (116, -12.5), 20, r=0.6, h=2.1), prop('statue_buried', (48, -108), 45, r=1.0, h=2.6),
        prop('rubble_b', (60, -100), 30), prop('rubble_a', (152, -36), 0), prop('conduit_frag', (100, -121), 30, r=1.5, h=0.8),
        # 굽이진 샛길·좁은 틈 길가(g1.3.43): 길표 돌탑·쓰러진 들보·꺼진 비석
        prop('cairn', (24.5, -71.5), 0, r=0.7, h=1.5), prop('ruin_beam', (12, -45), 60), prop('rubble_b', (99, -20.5), 0),
        prop('rune_stone', (72, -100.5), 45, r=0.6, h=2.1), prop('rubble_a', (49.5, -86), 0), prop('cairn', (137, -34), 0, r=0.7, h=1.5),
        prop('ruin_beam', (114.5, -116), 120), prop('rubble_a', (52.5, -44), 0), prop('rune_stone', (49.5, -58), 30, r=0.6, h=2.1),
    ]
    # 숲길·언덕길(고리 2개): 빈손 걷기 5초를 넘지 않게 길가에 볼거리(지도 균형 점검 test_map_balance)
    west = [(24, -36), (26, -52), (44, -70), (60, -78), (76, -80)]
    east = [(90, -30), (110, -34), (128, -48), (134, -62), (132, -76)]
    props += [
        prop('rubble_a', along(west, 12, -4.4), 0), prop('rune_stone', along(west, 26, 4.6), 30, r=0.6, h=2.1),
        prop('ruin_wall_half', along(west, 38, -4.8), 135, r=1.2, h=2.4), prop('rubble_b', along(west, 40, -3.2), 40),
        prop('statue_buried', along(west, 52, 4.9), 20, r=1.0, h=2.6), prop('ruin_beam', along(west, 56, -2.6), 80),
        prop('rubble_a', along(east, 12, 4.2), 0), prop('rune_stone', along(east, 28, 4.6), 60, r=0.6, h=2.1),
        prop('statue_buried', along(east, 42, -4.9), 70, r=1.0, h=2.6), prop('ruin_wall_half', along(east, 64, 4.8), 0, r=1.2, h=2.4),
        prop('rubble_b', along(east, 52, -3.0), 10), prop('rune_stone', (156, -77), 45, r=0.6, h=2.1),
        prop('conduit_frag', (117, -99), 120, r=1.5, h=0.8), prop('rubble_a', (119, -108.5), 0),
        prop('rubble_a', (95, -13.5), 0), prop('ruin_beam', (97, -12.6), 15), prop('rubble_a', (39.5, -36), 0),
        prop('rune_stone', (91, -90.5), 45, r=0.6, h=2.1), prop('rubble_b', (121, -87.6), 15),
        prop('ruin_wall_low', (118, -77.2), 15), prop('rubble_a', (168, -88), 0),
    ]
    props.append(prop('rune_lamp', along(west, 66, 4.6), 45, r=0.45, h=2.6, lit=True))
    props.append(prop('rune_lamp', along(east, 56, 4.6), 45, r=0.45, h=2.6, lit=True))
    # 룬 등불 기둥(작은 빛 원): 큰길 북쪽(카메라 반대쪽)으로 띄엄띄엄. 길 위 거리(m) → 자리
    for s_m in (14, 62, 112, 168):
        props.append(prop('rune_lamp', along(road, s_m, 5.4), 45, r=0.45, h=2.6, lit=True))
    # 꺼진 등불: 가까이 가면 밝혀져 귀환 지점이 된다(표식 type 'lamp'와 같은 id). 초소 앞 · 성문 앞 · 고원 오르막.
    # 자리는 지도 균형 시험(test_return_point_spacing)으로 골랐다: 다 밝히면 어디서든 걸어서 80m(약 12초) 안.
    rise = tuple(round(v, 1) for v in along(road, 140, 5.4))
    lamp_spots = [('lamp_post', (27, -6.5), '초소 길'), ('lamp_gate', (81, -53), '성벽 문'), ('lamp_rise', rise, '고원 오르막')]
    lamps = []
    for lid, at, name in lamp_spots:
        props.append(prop('rune_lamp', at, 45, r=0.45, h=2.6, lit=False, id=lid))
        lamps.append(dict(id=lid, type='lamp', at=list(at), r=2.8, name=name))
    # 판타지 배경 시범(g1.3.59, 성훈 님 12-16 18:02 「디아블로2에 중세 느낌만」 · 12-17 01:44 「우리 게임의 판타지를 살려서」):
    # 초소 들판 = 사람이 지은 중세 폐허(감시탑·돌담) 밑에서 고대 룬 공학 문명이 땅을 뚫고 나온 자리(아트 규칙 0-7 「위는 중세, 아래는 고대」).
    # 큰길 바로 옆 룬 고리 문(안쪽 고리가 돌고 룬 핵이 뜸) · 북쪽 가장자리에 비스듬히 박힌 거대 구조물 조각 · 둘을 잇듯 기어가는 도관 ·
    # 룬이 스며든 청록 결정·빛 버섯(아트 규칙 0-6 자연 발광). 고리 문은 받침 사이(2m)로 지나갈 수 있다.
    props += [
        prop('rt_ring_gate', (29, -25), 45), prop('rt_shard', (22, -36), 45), prop('conduit_frag', (30.5, -33.0), -14),
        prop('crystal_cluster_a', (8.5, -30.5), 20), prop('crystal_cluster_a', (41, -27), 140),
        prop('crystal_cluster_b', (34.5, -35.5), 70), prop('crystal_cluster_b', (13.5, -35), 200),
        prop('glow_shrooms', (10, -28), 0), prop('glow_shrooms', (43.5, -18.5), 90), prop('glow_shrooms', (36, -29.5), 30),
    ]
    blocks += [
        circle((27.37, -23.37), 1.3, 'prop', h=1.6), circle((30.63, -26.63), 1.3, 'prop', h=1.6),   # 고리 문 받침 둘
        circle((33.5, -27.0), 1.0, 'prop', h=1.0),                                                     # 떨어진 고리 마디
        circle((22, -36), 2.0, 'prop', h=8.0),                                                         # 구조물 조각 밑동
        rot_rect((30.5, -33.0), (-3.6, 3.6), (-0.45, 0.45), -14, 'prop', 0.6),                       # 도관(자리는 귀환 간격 시험으로 고름)
        circle((8.5, -30.5), 0.9, 'prop', h=2.0), circle((41, -27), 0.9, 'prop', h=2.0),
        circle((34.5, -35.5), 0.6, 'prop', h=1.2), circle((13.5, -35), 0.6, 'prop', h=1.2),
        circle((10, -28), 0.8, 'prop', h=0.7), circle((43.5, -18.5), 0.8, 'prop', h=0.7), circle((36, -29.5), 0.8, 'prop', h=0.7),
    ]
    ra, rb, rl, rp, rm, rz = world_regions()
    areas += ra + field_between.areas()
    rb += field_between.blocks()
    rp += field_between.props()
    rm += field_between.markers()
    blocks += rb
    landmarks += rl
    props += rp
    props += roadside_props(road, areas, blocks, props)
    # 숲길·언덕길에도 길표 돌탑·순례자의 짐(고리 길은 먼저 간 이가 드문 샛길)
    props += [prop('cairn', along(west, 20, -4.6), 0, r=0.7, h=1.5), prop('traveler_pack', along(east, 36, -4.4), 200, r=0.6, h=0.6)]
    props += camp_props() + gate_walk(camp_npcs()) + camp_outskirts()
    props += ash_corpses(road, west, east, areas, blocks, props)
    props += old_zone_fantasy()   # g1.3.63: 맨 뒤에 — 길가 소품·재 시체 자리 고르기(앞 소품을 봄)에 끼지 않게
    props += camp_animals()       # g1.3.91: 맨 뒤에 — 앞 소품 자리 고르기를 바꾸지 않게
    props += story_npcs() + [dict(prop('traveler_pack', (28.7, -5.9), 70), until='m01_go')]   # g1.3.275: 맨 뒤에(위와 같은 까닭)
    fm, fp = field_finds()        # g1.3.126 탐험 상호작용: 빈 우리 소품 두 곳은 상호작용 우리로 바꿈
    props = [p for p in props if not (p.get('m') == 'cage' and tuple(p['at']) in FIELD_CAGES)] + fp
    markers = [
        dict(id='entrance', type='exit', to='dungeon_01', at=[166, -108], r=2.2, name='잊힌 지하 묘소'),
        dict(id='b1', type='reward', reward='elite_chest', at=[8, -60], name='정예 무리', look='cart_pile', cache_name='무너진 초소의 짐수레'),
        dict(id='b2', type='reward', reward='rune_altar', at=[112, -9], name='룬 제단'),
        dict(id='b3', type='reward', reward='named', at=[79, -94], name='굶주린 순례자 엘다', mobs=[['brute', 'named', 'elda']]),
        dict(id='b4', type='reward', reward='elite_chest', at=[150, -40], name='정예 무리', look='traveler_pack', cache_name='순례자 무리의 짐'),
        dict(id='b5', type='reward', reward='rune_altar', at=[104, -117], name='룬 제단'),
    ] + lamps + rm + fm
    zones = [
        dict(id='z0', name='잿불 야영지', areas=['camp_yard', 'camp_plaza', 'camp_road', 'camp_front', 'camp_p_lodge',
                                             'camp_p_smithy', 'camp_p_archive', 'camp_p_fire', 'camp_p_wagon',
                                             'camp_p_north', 'camp_p_south']),
        dict(id='z1', name='무너진 초소', faction='strays', areas=['z1_meadow', 'b1_path', 'b1_squeeze', 'b1_pocket', 'loop_west']),
        dict(id='z2', name='버려진 농가', faction='beasts', areas=['z2_farm', 'b2_path', 'b2_pocket', 'loop_east', 'b4_path', 'b4_pocket', 'cut_west']),
        dict(id='z3', name='무너진 성벽', faction='dead', areas=['z3_court', 'z3_north', 'z3_keep']),
        dict(id='z4', name='거대 화로 고원', faction='dead', areas=['z4_plateau', 'b5_path', 'b5_pocket']),
    ] + rz + field_between.zones()
    # g1.3.178 꺼진 등불 수도원 어귀: 순례자 짐 공터(b4) 동쪽 끝에서 이어지는 순례자 길
    areas.append(path([(154.5, -40.5), (164.0, -41.2)], 5.5, 'road', id='abbey_gate', edge='forest'))
    zones[2]['areas'].append('abbey_gate')
    markers.append(dict(id='abbey', type='exit', to='monastery_01', at=[162.6, -41.0], r=2.0, name='꺼진 등불 수도원'))
    markers.append(dict(id='lamp_abbey', type='lamp', at=[156.2, -42.2], r=2.8, name='수도원 어귀'))
    props.append(prop('rune_lamp', (156.2, -42.2), 45, r=0.45, h=2.6, lit=False, id='lamp_abbey'))
    props += [prop('ab_lamppost', (158.5, -44.6), 45, r=0.45, h=3.0), prop('ab_lamppost', (165.6, -37.4), 45), prop('ash_kneel', (157.4, -38.6), 60, r=0.5, h=0.7),
              prop('ash_huddle', (161.0, -37.6), 200)]
    # g1.3.182 너른 땅(성훈 님 12-22 「맵 구성을 더 많이 넓혀야 해. 지금은 맵도 너무 좁고」): 들판이 길 그물이라 걷는 곳이
    # 경계 상자의 25%뿐이었다. 길 사이 빈 땅을 구역마다 다닐 수 있는 너른 들·풀밭으로 — 길은 그대로 '길', 그 사이를 가로질러 다닌다.
    # 큰 것(무너진 성 78~104·-108~-95, 광맥 절벽 (50, 20), 묘소 입구 언덕)과는 떨어뜨림. 가장자리 높낮이·숲 띠는 걷는 곳에서 다시 계산된다.
    zone_by = {z['id']: z for z in zones}
    for fid, zid, look, edge, pts in [
            ('wide_post', 'z1', 'grass', 'farm', [(0, -40), (5, -58), (18, -74), (40, -80), (58, -72), (60, -55), (50, -42), (30, -36), (12, -34)]),
            ('wide_wall', 'z19', 'grass', 'ruin', [(30, -88), (42, -100), (60, -104), (70, -96), (66, -86), (50, -82)]),
            ('wide_rise', 'z15', 'ash', 'rocks', [(108, -50), (112, -66), (124, -80), (138, -80), (140, -62), (132, -46), (118, -40)]),
            ('wide_farm_e', 'z2', 'farm', 'farm', [(116, -30), (124, -40), (140, -44), (152, -36), (150, -20), (138, -12), (124, -14)]),
            ('wide_farm_s', 'z2', 'farm', 'farm', [(70, -2), (90, -4), (110, -2), (112, 12), (92, 18), (72, 14)]),
            ('wide_village', 'z7', 'ash', 'town', [(2, 86), (14, 80), (28, 84), (34, 96), (28, 110), (14, 112), (2, 104)]),
            ('wide_plateau', 'z16', 'ash', 'rocks', [(166, -94), (178, -102), (192, -96), (194, -80), (178, -74), (168, -80)]),
            ('wide_east', 'z2', 'grass', 'rocks', [(142, -72), (158, -80), (166, -66), (160, -48), (146, -46)]),
            ('wide_court_w', 'z3', 'stone', 'ruin', [(58, -72), (68, -84), (80, -80), (80, -66), (64, -60)])]:
        areas.append(poly(pts, look, id=fid, edge=edge))
        if zid in zone_by:
            zone_by[zid]['areas'].append(fid)
        else:
            for z in zones:
                if z['id'] == zid:
                    z['areas'].append(fid)
    # g1.3.187 이름에 맞는 대표 구조물(성훈 님 지적 17 「무너진 초소라는 곳에 무너진 초소가 없음 — 맵 대충 구성하고 이름 갖다 붙였다」,
    # 「숲 어귀에 숲이 없다」, 묘소 입구 = 무너진 예배당). 있는 모델로 짓는다(새 모델은 그래픽 작업 때).
    # ① 무너진 초소(정예 짐수레 자리, 둥근 빈터 (8, -60)): 망루 하나 + 반쯤 선 돌담이 빈터를 둘러싸고 남쪽(샛길)·동쪽(길)만 열림,
    #    남쪽 입구 양옆 말뚝 방책, 무기 거치대·깃대·식은 화덕 — 초소를 지키던 이들이 버리고 간 자리
    landmarks.append(dict(id='post_tower', look='tower', at=[1.5, -68.5], r=2.6, h=7, name='무너진 초소 망루'))
    props += [prop('ruin_wall_half', (-0.8, -59.5), 90, r=1.2, h=2.4), prop('ruin_wall_half', (8.5, -71.2), 0, r=1.2, h=2.4),
              prop('ruin_wall_half', (15.2, -67.4), 135, r=1.2, h=2.4), prop('ruin_wall_half', (1.8, -52.6), 30, r=1.2, h=2.4),
              prop('ward_post', (5.6, -51.6), 20, r=0.4, h=1.6), prop('ward_post', (11.2, -52.4), 160, r=0.4, h=1.6),
              prop('banner_pole', (15.6, -57.6), 0, r=0.3, h=4.0), prop('weapon_rack', (3.2, -63.5), 90, r=0.6, h=2.0),
              prop('fire_pit', (6.5, -64.5), 0, w=1.4), prop('crate', (11.5, -64.8), 20, w=0.9), prop('barrel', (12.6, -63.6), 0, w=0.7)]
    # ② 숲 어귀(n_hollow): 둘레 안쪽에 마른 침엽수·죽은 나무 띠, 바깥으로 두 겹 더(막힘 없음) — 관문 너머 청록 빛이 새는 숲 가장자리.
    #    길이 드나드는 곳(동쪽 길·북쪽 관문·등불·네임드 자리) 6m 안은 비운다
    hol = next(a for a in areas if a.get('id') == 'n_hollow')
    keep = [(3.5, -91.0), (2.0, -99.0), (-9.0, -103.0), (-7.6, -80.0), (-9.0, -84.0), (-9.0, -78.0)]
    pts_ = hol['pts']; cx = sum(q[0] for q in pts_) / len(pts_); cy = sum(q[1] for q in pts_) / len(pts_)
    trees = ['dead_pine_a', 'dead_pine_b', 'dead_tree_c', 'dead_pine_c', 'dead_tree_a']
    k_t = 0
    for i in range(len(pts_)):
        (ax, ay), (bx, by) = pts_[i], pts_[(i + 1) % len(pts_)]
        for t in (0.0, 0.5):
            x, y = ax + (bx - ax) * t, ay + (by - ay) * t
            dx, dy = x - cx, y - cy; dl = math.hypot(dx, dy) or 1.0
            for off, solid in ((-2.2, True), (3.0, False), (6.5, False)):
                px_, py_ = x + dx / dl * off, y + dy / dl * off
                if any(math.hypot(px_ - q[0], py_ - q[1]) < 6.0 for q in keep):
                    continue
                k_t += 1
                kw = {'r': 0.45, 'h': 5.0} if solid else {}
                props.append(prop(trees[k_t % len(trees)], (round(px_, 1), round(py_, 1)), (k_t * 73) % 360, **kw))
    props += [prop('crystal_cluster_a', (-12.5, -101.5), 30, sunk=True), prop('crystal_cluster_b', (-5.5, -101.0), 200, sunk=True),
              prop('glow_shrooms', (-14.5, -98.5), 0), prop('glow_shrooms', (-3.5, -98.0), 90)]
    # ③ 가라앉은 마을: 땅이 꺼지며 반쯤 묻힌 집 넷(마을 둘레 바깥 — 걷는 곳은 그대로), 길가 우물·수레는 이미 있음
    props += [prop('sunken_house', (VILLAGE[0] - 19.5, VILLAGE[1] - 7.0), 80), prop('sunken_house', (VILLAGE[0] - 15.0, VILLAGE[1] + 11.0), 130),
              prop('sunken_house', (37.5, 90.0), 250), prop('sunken_house', (22.0, 116.0), 340)]
    # ④ 무너진 예배당(잊힌 지하 묘소 입구 (166, -108)): 입구에서 화면 앞(남동)으로 신랑(본당) 길 — 양옆 부러진 기둥 세 쌍,
    #    입구 곁 창 난 벽 둘(뒤쪽 반만 — 앞쪽 벽은 카메라를 가림), 순례자 제단. 묘소는 예배당 밑 납골당으로 내려가는 계단이 된다
    ux, uy = 0.7071, 0.7071; vx, vy = 0.7071, -0.7071
    def nave(d, w):
        return (round(166 + ux * d + vx * w, 1), round(-108 + uy * d + vy * w, 1))
    for d in (4.0, 8.0, 12.0):
        for w in (-3.4, 3.4):
            props.append(prop('broken_column', nave(d, w), (int(d * 31)) % 360, r=0.5, h=3.0))
    props += [prop('ruin_wall_window', nave(0.5, -5.6), 135, r=1.0, h=3.6), prop('ruin_wall_window', nave(0.5, 5.6), 315, r=1.0, h=3.6),
              prop('pilgrim_shrine', nave(2.2, -2.2), 135, sunk=True), prop('grave_slab', nave(6.0, 0.0), 45)]
    # 너른 땅 볼거리(g1.3.182, 지도 기준 「빈손 걷기 16m 안에 볼거리」): 새 땅에서 볼거리가 가장 먼 자리부터 그 땅 성격의 소품을 하나씩
    # (밭 = 수레·짐·말뚝 · 풀밭 = 돌무더기·들보·쓰러진 나무 · 고원 재 = 룬 공학 파편·결정 · 성벽 안 = 깨진 석재), 14m 안이 될 때까지.
    # 귀환 등불은 남쪽 밭 한가운데에 하나 더(등불 간격 82m).
    lamps.append(dict(id='lamp_farm_s', type='lamp', at=[92, 6], r=2.8, name='남쪽 밭'))
    markers.append(lamps[-1])
    props.append(prop('rune_lamp', (92, 6), 45, r=0.45, h=2.6, lit=False, id='lamp_farm_s'))
    kits = {'farm': [('cart_wreck', 1.4), ('sacks', 0.6), ('fallen_log', 0.0), ('crate', 0.5), ('stump', 0.0), ('hay_rot', 0.0)],
            'grass': [('rubble_b', 0.0), ('ruin_beam', 0.0), ('stump', 0.0), ('cairn', 0.7), ('fallen_log', 0.0), ('grave_marker', 0.25)],
            'ash': [('conduit_frag', 0.0), ('crystal_cluster_b', 0.0), ('rubble_a', 0.0), ('ash_kneel', 0.5), ('rune_stone', 0.6)],
            'stone': [('rubble_b', 0.0), ('ruin_beam', 0.0), ('column_stub', 0.5), ('rubble_a', 0.0)]}
    wide = [a for a in areas if a.get('id', '').startswith('wide_')]
    pois = [tuple(l['at']) for l in landmarks] + [tuple(m_['at']) for m_ in markers if 'at' in m_] + [tuple(pr['at']) for pr in props]
    k_i = 0
    for a in wide:
        xs = [q[0] for q in a['pts']]; ys = [q[1] for q in a['pts']]
        cells = [(x + 0.5, y + 0.5) for x in range(int(min(xs)), int(max(xs)) + 1, 2) for y in range(int(min(ys)), int(max(ys)) + 1, 2)
                 if all(contains(a, x + 0.5 + ox, y + 0.5 + oy) for ox, oy in ((0, 0), (3, 0), (-3, 0), (0, 3), (0, -3)))]   # 가장자리 3m 안쪽만
        kit = kits.get(a['look'], kits['grass'])
        for _ in range(40):
            far, at = 0.0, None
            for c in cells:
                dmin = min((c[0] - q[0]) ** 2 + (c[1] - q[1]) ** 2 for q in pois)
                if dmin > far:
                    far, at = dmin, c
            if at is None or far <= 13.0 ** 2:
                break
            m_, r_ = kit[k_i % len(kit)]
            k_i += 1
            props.append(prop(m_, (round(at[0], 1), round(at[1], 1)), (k_i * 67) % 360, **({'r': r_} if r_ > 0 else {})))
            pois.append(at)
    # 꺼진 들판 밑(under_01)으로 내려가는 꺼진 구멍 셋 — 가라앉은 마을 서쪽 · 광산 길 남서 · 발굴지 북서(화면 위·왼쪽이라 구멍이 보인다)
    zone_by = {z['id']: z for z in zones}
    for sid, at, ex, r, arr, nm, lead, zid in [
            ('village', SINK_VILLAGE_AT, SINK_VILLAGE_EXIT, 4.6, UNDER_ARRIVE_VILLAGE, '꺼진 구멍 — 들판 밑 지하로', (VILLAGE[0] - 10.5, VILLAGE[1] + 3.0), 'z7'),
            ('dig', SINK_DIG_AT, SINK_DIG_EXIT, 3.8, UNDER_ARRIVE_DIG, '무너진 발굴 갱 — 고대 석축으로', (204.0, -99.6), 'z10')]:
        a_, l_, m_ = sinkhole(sid, at, ex, r, arr, nm, lead)
        areas.append(a_)
        landmarks.append(l_)
        markers.append(m_)
        zone_by[zid]['areas'].append(a_['id'])
    # g1.3.201 야영지 밖 거점·상단·떠돌이(거점-마을-만남 기획서 v1.1)
    groups, gates = settle_maps.add_field(areas, blocks, landmarks, props, markers, zones)
    # g1.3.98 땅 덮개(시안 a01 마른 풀 들판 · a02 이끼 숲 바닥 · a08 광산 자갈, 6단계 월드 설계안 「들판 마른 풀·흙길 /
    # 숲 빛 이끼 / 광산 자갈 / 동쪽 터 깨진 돌·재」): 구역마다 덮개 하나. 얼마나 덮는지는 바닥 look(EnvKit.GROUND cover)이 정한다
    # (흙길은 조금 — 길 가장자리만 풀). 야영지 마당은 발길에 다져진 흙(덮개 없음), 문 밖 앞마당만 풀
    zone_cover = {'z1': 'grass', 'z2': 'grass', 'z3': 'grass', 'z4': 'gravel', 'z5': 'grass', 'z6': 'grass', 'z7': 'grass',
                  'z8': 'gravel', 'z9': 'gravel', 'z10': 'gravel', 'z11': 'grass', 'z12': 'grass', 'z16': 'gravel', 'z18': 'gravel'}
    zone_of = {aid: z['id'] for z in zones for aid in z['areas']}
    for a in areas:
        c = 'grass' if a.get('id') == 'camp_front' else zone_cover.get(zone_of.get(a.get('id')), '' if zone_of.get(a.get('id')) == 'z0' else 'grass')
        if c:
            a['cover'] = c
    return dict(_note='지상 필드 1. build_maps.py로 만든 파일 — 직접 고치지 말고 스크립트를 고친다.',
                id='field_01', name='잿빛 들판', kind='field', spawn=list(CAMP_SPAWN),
                theme='field', dark=False, faction='', boss_name='', depth='지상',
                about='잿불 야영지 둘레의 잿빛 들판과 인근 외성 폐허 — 문 셋으로 나가 밭·초소·성벽·마을·광산·유적, 북쪽 끝은 빛 결정 숲 어귀',
                areas=areas, blocks=blocks, landmarks=landmarks, markers=markers, zones=zones, props=props, groups=groups, gates=gates)


# ---------------------------------------------------------------- 지하 필드
def under_01():
    """꺼진 들판 밑(지하 컨셉 기준서 v1 · 6단계 월드 설계안 v2 4-0, 성훈 님 12-21 15:46~16:01).
    「지하 들어갔다고 냅다 땅굴·신전·공방만 — 무너져 자연스럽게 내려가는 구멍, 풀·나무, 사람이 머문 흔적」
    「지상과 지하는 넓은 필드, 그 안에 특정 던전」 「시안으로 만들었는데 이게 뭐야」.
    잿빛 들판 바로 밑의 넓은 지하. 원인 셋이 섞인다: 꺼진 땅(대일몰 뒤 땅이 내려앉음) · 자연 동굴과 샘 · 사람이 판 갱도,
    그리고 벽 밑동과 동쪽 끝에 처음 드러나는 고대 왕국의 석축과 도관. 구역마다 목표 시안(기준서 7장):
      u1 꺼진 구멍 아래 — 하늘 틈 빛 기둥 · 풀 · 어린 나무 · 흙 비탈(새)       u2 묻힌 마을 — c01 묻힌 광산 마을(비계·촛불)
      u3 뿌리 숲 굴 — g01 버섯 숲(청록 큰 버섯·뿌리)                         u4 지하 샘 — c04 결정 동굴 · g02 지하 호수
      u5 광부 야영지 — c03 광부 쉼터 · d04 매달린 도시(벽에 덧댄 발판)          u6 고대 석축 — d03b 금 상감 · e04 고대 금고 문
    들어오는 길 셋(지상 가라앉은 마을의 꺼진 구멍 · 광산 갱도 머리 · 발굴지 갱), 던전 입구 둘(광산 깊은 갱도 · 룬 공방 고대 문).
    카메라는 남동쪽에서 북서쪽을 본다 → 화면 위 = 지도 -x -y. 높은 벽(지층 벽)은 화면 위·옆, 카메라 쪽은 낮은 바위."""
    A, B, L, P, M, Z = [], [], [], [], [], []
    E = dict(edge='cave')
    # ------------------------------------------------ 걷는 곳
    A += [
        blob((0, 0), 15.0, 'cavegrass', 0.7, id='u1_hole', **E),
        path([(-9, -6), (-17, -9), (-24, -8)], 6.0, 'cave', id='u1_u2', **E),
        path([(10, -7), (20, -12), (31, -15)], 6.5, 'cave', id='u1_u5', **E),
        blob((-38, -10), 16.5, 'ash', 1.9, id='u2_village', **E),
        blob((-62, -2), 7.5, 'ash', 0.3, id='u2_cellar', **E),
        path([(-52, -5), (-57, -3)], 4.0, 'cave', id='u2_cellar_p', **E),
        path([(-33, -25), (-29, -33), (-26, -40)], 5.5, 'cave', id='u2_u3', **E),
        blob((-20, -55), 16.0, 'glowmoss', 2.6, id='u3_roots', **E),
        blob((-34, -76), 7.0, 'glowmoss', 1.1, id='u3_nook', **E),
        path([(-26, -68), (-31, -72)], 4.2, 'cave', id='u3_nook_p', **E),
        path([(-7, -56), (2, -60), (9, -61.5)], 5.5, 'cave', id='u3_u4', **E),
        blob((22, -62), 15.0, 'cave', 0.2, id='u4_spring', **E),
        blob((45, -20), 15.0, 'yard', 1.4, id='u5_camp', **E),
        path([(40, -34), (34, -44), (28, -50)], 6.0, 'cave', id='u5_u4', **E),
        path([(31, -72), (36, -77), (40, -79)], 6.0, 'cave', id='u4_u6', **E),
        poly([(38, -70), (58, -74), (66, -86), (58, -100), (38, -100), (32, -86)], 'ancient', id='u6_ancient', **E),
        blob((74, -68), 7.0, 'ancient', 0.9, id='u6_nook', **E),
        path([(56.5, -78.5), (62, -75.5), (69, -71)], 4.2, 'ancient', id='u6_nook_p', **E),
        path([(56, -30), (62, -38), (64, -46), (65.5, -53)], 5.0, 'cave', id='u5_deep', **E),   # 광산 깊은 갱도로
    ]
    # ------------------------------------------------ 막힌 것
    B += [
        circle((24, -64), 6.6, 'prop', h=0.3),                          # 지하 샘 물(걷는 곳 아님)
        circle((-44, -16), 3.0, 'prop', h=4.0), circle((-31, -2), 2.8, 'prop', h=3.5),   # 내려앉은 집 둘
        circle((-46, -1), 2.6, 'prop', h=3.5),
        circle((-14, -49), 1.6, 'prop', h=3.0), circle((-26, -60), 1.4, 'prop', h=3.0), circle((-10, -62), 1.2, 'prop', h=2.5),   # 큰 버섯
        circle((37.4, -97.6), 1.4, 'prop', h=8.0),                          # 고대 돌기둥(rt_shard)
        circle((66.8, -59.4), 3.0, 'prop', h=3.2),                        # 깊은 갱도 입구 바위(문틀 뒤)
        rot_rect(VAULT_DOOR_AT, (-3.7, 3.7), (-1.2, 1.4), VAULT_DOOR_YAW, 'prop', 3.0),   # 고대 문틀
    ]
    # ------------------------------------------------ 하늘 틈 빛 기둥(지상 꺼진 구멍 · 무너진 천장)
    L += [
        dict(id='shaft_u1', look='sky_shaft', at=[-2.0, -2.0], r=9.0, h=34.0, solid=False, name='꺼진 구멍'),
        dict(id='shaft_u2', look='sky_shaft', at=[-44.0, -20.0], r=4.5, h=30.0, solid=False, name='마을이 꺼진 틈'),
        dict(id='shaft_u3', look='sky_shaft', at=[-22.0, -52.0], r=3.2, h=30.0, solid=False, name='뿌리 사이 틈'),
    ]
    # ------------------------------------------------ u1 꺼진 구멍 아래: 흙 비탈 · 풀 · 어린 나무 · 함께 떨어진 집 조각
    P += [
        prop('dirt_heap', (6.0, 6.5), 210, w=7.0), prop('dirt_heap', (9.5, 2.0), 250, w=5.0), prop('rubble_b', (3.5, 9.5), 30),
        prop('ruin_beam', (5.0, 4.0), 70), prop('ruin_beam', (-6.0, 5.5), 140), prop('rubble_a', (-8.0, 3.0), 0),
        prop('cart_wreck', (-7.5, -6.5), 200, r=1.5, h=1.2),               # 마을 수레가 같이 떨어짐
        prop('dead_tree_a', (-5.0, -8.0), 0, w=2.6), prop('dead_tree_b', (2.5, -9.5), 60, w=2.2),   # 빛 밑 어린 나무
        prop('fallen_log', (8.0, -5.0), 40), prop('grass_tuft', (-3, 3), 0), prop('grass_tuft', (1, 5), 80),
        prop('grass_tuft', (-9, -1), 30), prop('grass_tuft', (4, -4), 140), prop('grass_short', (-1, -6), 0),
        prop('traveler_pack', (-10.5, 7.0), 120, r=0.6, h=0.6), prop('ash_lying_a', (-11.5, 5.5), 300, r=0.5, h=0.35),
    ]
    # ------------------------------------------------ u2 묻힌 마을(c01): 내려앉은 집 · 피난민 자리 · 비계 · 촛불
    P += [
        prop('sunken_house', (-44, -16), 70, r=0.0), prop('sunken_house', (-31, -2), 200), prop('sunken_house', (-46, -1), 160),
        prop('scaffold', (-40, -27), 20), prop('crypt_candles', (-38, -24.5), 0), prop('crypt_candles', (-35.5, -25.5), 40),
        # g1.3.207 모닥불 대신 떼어 온 문짝으로 만든 긴 밥상: 연기가 빠질 데가 없어 불을 피우지 않는다
        prop('st_longtable', (-34.6, -12.4), 20, r=0.8, h=0.6, glow=[0.9, 2.4, 8.0]), prop('cauldron', (-38.6, -15.2), 0),
        prop('sacks', (-38.5, -9.0), 30, r=0.6, h=0.8), prop('crate', (-41.0, -8.0), 15, w=0.9), prop('barrel', (-42.0, -6.5), 0, w=0.7),
        prop('traveler_pack', (-30.0, -14.0), 200, r=0.6, h=0.6), prop('laundry_line', (-27.0, -9.0), 100),
        prop('ruin_wall_low', (-50, -10), 90), prop('rubble_b', (-28, -20), 60), prop('camp_well', (-38.0, -1.5), 20),
        prop('grave_mound', (-62, 1), 10, r=0.6, h=0.5), prop('grave_marker', (-62.8, 1), 60, r=0.25, h=1.1),
        prop('crypt_candles', (-61.0, -3.0), 0), prop('sacks', (-65.0, -4.0), 80, r=0.6, h=0.8),
    ]
    seat = lambda x, y: local_at((-34.6, -12.4), 20, x, y)   # 밥상 둘레 깔개
    P += [npc('npc_hood', 'sit_ground', seat(-1.15, -1.1), seat(-1.15, 0.0), name='피난민', tint=[0.5, 0.48, 0.45],
              lines=['위가 꺼질 때 마을째 내려왔소.', '여기도 살 만하오. 비만 안 오면.']),
          npc('npc_f', 'sit_ground', seat(0.0, -1.1), seat(0.0, 0.0), tint=[0.46, 0.44, 0.48], phase=1.1),
          npc('npc_child_m', 'sit_ground', seat(1.15, 1.1), seat(1.0, 0.0), tint=[0.78, 0.92, 0.74], phase=0.5, lines=['버섯죽 말고 다른 거 없어?'])]
    # ------------------------------------------------ u3 뿌리 숲 굴(g01): 큰 빛 버섯 · 늘어진 뿌리 · 빛 이끼
    P += [
        prop('big_shroom_a', (-14, -49), 30), prop('big_shroom_b', (-26, -60), 200), prop('big_shroom_b', (-10, -62), 100),
        prop('hang_roots', (-18, -44), 20), prop('hang_roots', (-29, -51), 110), prop('hang_roots', (-12, -56), 250),
        prop('hang_roots', (-22, -66), 70), prop('glow_shrooms', (-20, -59), 0), prop('glow_shrooms', (-16, -47), 90),
        prop('glow_shrooms', (-33, -77), 40), prop('crystal_cluster_a', (-36, -73), 60), prop('dead_tree_c', (-23, -51), 0, w=2.4),
        prop('fallen_log', (-27, -55), 120),
    ]
    # ------------------------------------------------ u4 지하 샘(c04·g02): 빛나는 물 · 결정 · 석순
    P += [
        prop('cave_pool', (24, -64), 30, pool=[9.5, 100.6]), prop('crystal_cluster_b', (14, -70), 200), prop('crystal_cluster_a', (33, -56), 30),
        prop('crystal_cluster_b', (30, -73), 120), prop('glow_shrooms', (12, -55), 0), prop('grass_tuft', (14, -59), 0),
        prop('traveler_pack', (17, -52), 60, r=0.6, h=0.6),
    ]
    # ------------------------------------------------ u5 광부 야영지(c03·d04): 천막 · 광차 · 벽에 덧댄 발판 · 사람
    P += [
        prop('camp_tent', (40, -14), 150, r=2.0, h=2.3), prop('camp_tent', (50, -12), 220, r=2.0, h=2.3),
        prop('scaffold', (38, -31), 30), prop('scaffold', (52, -33), 350),
        # g1.3.207 모닥불 대신 광석 고르는 대: 캐 온 돌을 부어 룬 조각만 골라낸다
        prop('st_sorter', (45.4, -20.2), 0, r=0.8, h=1.6, glow=[1.0, 1.0, 6.5]), prop('lantern', (43.2, -18.6), 0, w=0.34, glow=[0.5, 1.0, 6.0]),
        prop('mine_cart', (56, -22), 120), prop('mine_support', (58, -28), 30), prop('ore_pile', (53, -25), 0),
        prop('crate', (36, -19), 10, w=0.9), prop('sacks', (35, -21), 60, r=0.6, h=0.8), prop('barrel', (37, -23), 0, w=0.7),
        prop('crypt_candles', (49, -27.5), 0), prop('weapon_rack', (33, -16), 100), prop('firewood', (44, -11), 20, r=0.8, h=0.8),
        prop('rune_lamp', (40, -24), 45, r=0.45, h=2.6, lit=False, id='lamp_u5'),
        prop('scaffold', (58.8, -11.2), 225), prop('hang_roots', (59.5, -9.5), 200),   # 갱도 옆 굴로 오르는 발판
    ]
    # g1.3.165: 반이 빈 허공에 손짓하던 것 → 받침에서 조각을 고르는 광부에게 이야기
    P += [npc('npc_dig', 'talk', (45.4, -18.4), (47.0, -18.8), name='광부 반', tint=[0.5, 0.44, 0.36],
              lines=['위 갱도는 약탈단 놈들 차지요.', '깊은 갱도 끝에서 소리가 나. 돌이 숨을 쉬는 소리.']),
          npc('npc_hood', 'kneel_fix', (47.5, -18.6), (47.0, -20.0), tint=[0.44, 0.4, 0.36], lines=['파란 건 이쪽, 금 간 건 저쪽. 섞으면 터져.']),
          npc('npc_coat_m', 'idle', (54.4, -23.7), (53, -25), hold='pick', tint=[0.4, 0.38, 0.35])]
    # ------------------------------------------------ u6 고대 석축(d03b·e04): 검은 석재 · 도관 · 금 상감 · 고대 문 · 사람의 발판
    P += [
        prop('great_conduit', (44, -73), 100), prop('great_conduit', (58, -90), 15), prop('rt_shard', (37.4, -97.6), 20),
        prop('rt_vein', (40, -92), 60), prop('rt_core', (50, -80), 0), prop('scaffold', (31.0, -71.0), 45),
        prop('conduit_frag', (35, -82), 120), prop('rubble_b', (62, -80), 40), prop('crypt_candles', (43, -96), 0),
        prop('rune_lamp', (36, -75), 45, r=0.45, h=2.6, lit=False, id='lamp_u6'),
        prop('vault_door', VAULT_DOOR_AT, VAULT_DOOR_YAW),                # 고대 문(룬 공방 입구) — 석축 남동 벽에 박힘
        prop('mine_entrance', (66.0, -57.5), -10),                        # 깊은 갱도 입구(버팀목 문틀)
        prop('scaffold', (62.0, -56.0), 300),
    ]
    # ------------------------------------------------ 표식
    M += [
        # 위로: 들판의 꺼진 구멍 셋(field_01 sink_*)과 짝 — 비탈·발판을 타고 오른다(도착 자리는 구멍 둘레 걷는 곳)
        dict(id='up_hole', type='exit', to='field_01', at=[9.0, 9.0], r=2.4, arrive=list(SINK_VILLAGE_BACK), look='slope', name='꺼진 구멍 위로 — 가라앉은 마을'),
        dict(id='up_mine', type='exit', to='field_01', at=[56.5, -13.5], r=2.2, arrive=[64.0, 46.0], look='slope', name='갱도 위로 — 무너진 룬 광산 길'),
        dict(id='up_dig', type='exit', to='field_01', at=[32.5, -73.5], r=2.2, arrive=list(SINK_DIG_BACK), look='slope', name='무너진 발굴 갱 위로 — 고대 유적 발굴지'),
        # 던전으로: 돌아 나오면 이 자리로(back_at — World.return_point)
        # g1.3.163(성훈 님 12-21 「지하 안에서 던전 바로 옆에 또 다른 던전 입구」): 던전 문은 올라가는 길·다른 던전 문과 30m 넘게
        # 떨어진 그 구역 맨 끝에 — 광산 깊은 갱도는 야영지 남쪽 갱도 끝, 공방 고대 문은 석축 남동 벽(발굴 갱 비탈은 샘 → 석축 길목)
        dict(id='mine_deep', type='exit', to='dungeon_02', at=MINE_DEEP_EXIT, r=2.2, look='mine', back_at=MINE_DEEP_BACK, name='무너진 룬 광산 — 깊은 갱도'),
        dict(id='vault_door', type='exit', to='dungeon_03', at=VAULT_DOOR_EXIT, r=2.0, look='vault', back_at=VAULT_DOOR_BACK, name='가라앉은 룬 공방 — 고대 문',
             need='q_m04b', say='문이 허가 번호를 묻고 열리지 않는다', hint='야영지 이야기를 이어 가면 해독가가 이 문을 조사하자고 한다'),
        dict(id='lamp_u5', type='lamp', at=[40.0, -24.0], r=2.8, name='광부 야영지'),
        dict(id='lamp_u6', type='lamp', at=[36.0, -75.0], r=2.8, name='고대 석축'),
        dict(id='ub1', type='reward', reward='elite_chest', at=[-62.0, -2.0], name='정예 무리 · 묻힌 지하실'),
        dict(id='ub2', type='reward', reward='rune_altar', at=[-34.0, -76.0], name='룬 제단'),
        dict(id='ub3', type='reward', reward='named', at=[75.0, -76.0], name='네임드', need='q_m04b.2', flag='under_warden', foe_name='석축의 파수병', faction='vault',
             mobs=[['warden', 'named'], ['drone', ''], ['drone', ''], ['resonator', '']]),
    ]
    Z += [
        dict(id='u1', name='꺼진 구멍 아래', areas=['u1_hole', 'u1_u2', 'u1_u5'], safe=7),
        dict(id='u2', name='들밑 마을', faction='dead', areas=['u2_village', 'u2_cellar', 'u2_cellar_p', 'u2_u3']),
        dict(id='u3', gap=14, name='뿌리 숲 굴', faction='beasts', areas=['u3_roots', 'u3_nook', 'u3_nook_p', 'u3_u4']),
        dict(id='u4', name='지하 샘', faction='', areas=['u4_spring', 'u5_u4', 'u4_u6']),
        dict(id='u5', name='광부 야영지', faction='miners', areas=['u5_camp', 'u5_deep']),
        dict(id='u6', gap=13, name='고대 석축', faction='vault', areas=['u6_ancient', 'u6_nook', 'u6_nook_p']),
    ]
    groups, gates = settle_maps.add_under(A, P, M, Z)   # g1.3.204 들밑 마을·측량대·떠돌이
    zone_cover = {'u1': 'moss', 'u3': 'moss', 'u4': 'moss', 'u5': 'gravel', 'u2': 'gravel'}
    # g1.3.183 지하 필드 넓히기(성훈 님 12-22 「맵 구성을 더 많이 넓혀야 해」, 설계안 v2 4-0 「약 220×170m, 지상 지역처럼 넓게」):
    # 151×114m 안에 방 여섯을 굴로 이은 모양이었다(걷는 곳 4,729㎡). 방 사이 빈 바위를 무너져 내린 큰 동굴로 트고(가운데),
    # 바깥으로 새 굴 넷 — 서쪽 버섯 숲 굴 · 북서 무너진 시장(묻힌 마을이 더 깊이 꺼진 곳) · 남쪽 꺼진 밭(위 들판 밭이 통째로 내려앉음) ·
    # 동남 옛 수로(고대 석축 쪽에서 흘러온 마른 물길). 새 곳마다 빛 하나(하늘 틈 빛줄기·빛 이끼·결정)를 둔다(지하 기준서 빛 넷).
    for wid_, zid, zname, fac, look, edge, cover, pts in [
            ('u_cavern', 'u1', None, None, 'cave', 'cave', 'moss',
             [(-28, -30), (-15, -44), (5, -48), (25, -44), (38, -32), (32, -14), (14, -8), (-8, -12), (-22, -18)]),
            ('u_shroom', 'u11', '버섯 숲 굴', 'beasts', 'glowmoss', 'cave', 'moss',
             [(-88, -42), (-74, -58), (-56, -56), (-44, -44), (-46, -28), (-60, -20), (-80, -24)]),
            ('u_market', 'u8', '무너진 시장', '', 'ash', 'cave', 'gravel',
             [(-60, -98), (-44, -112), (-20, -112), (-4, -100), (-10, -86), (-30, -84), (-50, -84)]),
            ('u_field', 'u9', '꺼진 밭', 'beasts', 'cavegrass', 'cave', 'moss',
             [(-40, 10), (-22, 22), (0, 34), (22, 34), (34, 20), (20, 8), (-4, 14), (-24, 4)]),
            ('u_canal', 'u10', '옛 수로', 'vault', 'ancient', 'cave', '',
             [(62, -44), (78, -52), (96, -42), (98, -16), (90, 4), (70, 8), (62, -8), (64, -26)])]:
        A.append(poly(pts, look, id=wid_, edge=edge))
        if zname is None:
            for z in Z:
                if z['id'] == zid:
                    z['areas'].append(wid_)
        else:
            Z.append(dict(id=zid, name=zname, faction=fac, areas=[wid_]))
    A += [path([(-46, -36), (-36, -30)], 6.0, 'cave', id='u11_u2', edge='cave'),
          path([(-36, -84), (-34, -78)], 6.0, 'cave', id='u8_u3', edge='cave'),
          path([(-30, 4), (-36, -4)], 6.0, 'cave', id='u9_u2', edge='cave'),
          path([(58, -18), (66, -20)], 6.0, 'cave', id='u10_u5', edge='cave'),
          # 바깥 네 굴이 들어간 길로 되돌아 나오는 막다른 곳이었다(12-23) → 옆 굴로 빠지는 길을 하나씩
          path([(-54, -50), (-44, -55), (-33, -58)], 6.0, 'cave', id='u11_u3', edge='cave'),
          path([(-8, -90), (4, -84), (14, -76)], 6.0, 'cave', id='u8_u4', edge='cave'),
          path([(30, 18), (44, 15), (56, 6), (66, 0)], 6.0, 'cave', id='u9_u10', edge='cave'),
          path([(78, -49), (80, -58), (75, -66)], 6.0, 'ancient', id='u10_u6', edge='cave')]
    for pid, zid in [('u11_u2', 'u11'), ('u8_u3', 'u8'), ('u9_u2', 'u9'), ('u10_u5', 'u10'), ('u11_u3', 'u11'), ('u8_u4', 'u8'), ('u9_u10', 'u9'), ('u10_u6', 'u10')]:
        for z in Z:
            if z['id'] == zid:
                z['areas'].append(pid)
    L += [dict(id='shaft_u11', look='sky_shaft', at=[-66.0, -40.0], r=4.0, h=30.0, solid=False, name='버섯 굴 틈'),
          dict(id='shaft_u8', look='sky_shaft', at=[-32.0, -98.0], r=6.0, h=32.0, solid=False, name='시장이 꺼진 구멍'),
          dict(id='shaft_u9', look='sky_shaft', at=[8.0, 24.0], r=7.0, h=32.0, solid=False, name='밭이 꺼진 구멍'),
          dict(id='shaft_u0', look='sky_shaft', at=[6.0, -30.0], r=5.0, h=34.0, solid=False, name='큰 동굴 틈')]
    for lid, at_, lname in [('lamp_u0', (10.0, -26.0), '큰 동굴'), ('lamp_u8', (-24.0, -92.0), '무너진 시장'), ('lamp_u3', (-20.0, -55.0), '뿌리 숲 굴'),
                            ('lamp_u11', (-60.0, -45.0), '버섯 숲 굴'), ('lamp_u9', (12.0, 17.0), '꺼진 밭'), ('lamp_u10', (72.0, -24.0), '옛 수로')]:
        M.append(dict(id=lid, type='lamp', at=[*at_], r=2.8, name=lname))
        P.append(prop('rune_lamp', at_, 45, r=0.45, h=2.6, lit=False, id=lid))
    M += [dict(id='ub4', type='reward', reward='elite_chest', at=[-74.0, -40.0], name='정예 무리'),
          dict(id='ub5', type='reward', reward='named', at=[-40.0, -102.0], name='네임드'),
          dict(id='ub6', type='reward', reward='rune_altar', at=[86.0, -30.0], name='룬 제단')]
    P += [prop('sunken_house', (-48, -96), 30), prop('sunken_house', (-14, -104), 250), prop('cart_wreck', (-30, -88), 70, r=1.5, h=1.2),
          prop('big_shroom_a', (-70, -50), 20), prop('big_shroom_b', (-58, -30), 140), prop('big_shroom_b', (-82, -34), 260),
          prop('hay_rot', (-10, 26), 30), prop('dead_tree_b', (16, 28), 0), prop('fallen_log', (-24, 12), 60),
          prop('great_conduit', (80, -30), 70), prop('rt_vein', (90, -12), 200), prop('conduit_frag', (72, -6), 20)]
    kits = {'u11': ['glow_shrooms', 'crystal_cluster_b', 'fallen_log', 'big_shroom_b', 'ash_lying_a'],
            'u8': ['rubble_b', 'ruin_beam', 'crate', 'sacks', 'barrel', 'traveler_pack'],
            'u9': ['hay_rot', 'stump', 'fallen_log', 'grass_tuft', 'rubble_a', 'ruin_beam'],
            'u10': ['conduit_frag', 'rubble_a', 'crystal_cluster_b', 'rubble_b'],
            'u1': ['rubble_b', 'glow_shrooms', 'fallen_log', 'crystal_cluster_b', 'ruin_beam', 'traveler_pack']}
    pois = [tuple(l_['at']) for l_ in L] + [tuple(m_['at']) for m_ in M] + [tuple(pr['at']) for pr in P]
    zone_of_new = {'u_cavern': 'u1', 'u_shroom': 'u11', 'u_market': 'u8', 'u_field': 'u9', 'u_canal': 'u10'}
    k_i = 0
    for a in A:
        if a.get('id') not in zone_of_new:
            continue
        xs = [q[0] for q in a['pts']]; ys = [q[1] for q in a['pts']]
        cells = [(x + 0.5, y + 0.5) for x in range(int(min(xs)), int(max(xs)) + 1, 2) for y in range(int(min(ys)), int(max(ys)) + 1, 2)
                 if all(contains(a, x + 0.5 + ox, y + 0.5 + oy) for ox, oy in ((0, 0), (3, 0), (-3, 0), (0, 3), (0, -3)))]   # 가장자리 3m 안쪽만
        kit = kits[zone_of_new[a['id']]]
        for _ in range(40):
            far, at = 0.0, None
            for c in cells:
                dmin = min((c[0] - q[0]) ** 2 + (c[1] - q[1]) ** 2 for q in pois)
                if dmin > far:
                    far, at = dmin, c
            if at is None or far <= 11.0 ** 2:
                break
            P.append(prop(kit[k_i % len(kit)], (round(at[0], 1), round(at[1], 1)), (k_i * 67) % 360))
            k_i += 1
            pois.append(at)
    zone_cover = {'u1': 'moss', 'u3': 'moss', 'u4': 'moss', 'u5': 'gravel', 'u2': 'gravel', 'u11': 'moss', 'u9': 'moss', 'u8': 'gravel'}
    zone_of = {aid: z['id'] for z in Z for aid in z['areas']}
    for a in A:
        c = zone_cover.get(zone_of.get(a.get('id')), '')
        if c:
            a['cover'] = c
    return dict(_note='지하 필드 1. build_maps.py로 만든 파일 — 직접 고치지 말고 스크립트를 고친다.',
                id='under_01', name='꺼진 들판 밑', kind='field', spawn=[4.0, 4.0],
                theme='under', dark=False, faction='', boss_name='', depth='지하',
                about='잿빛 들판이 꺼져 내려앉은 땅 밑. 묻힌 마을과 뿌리 굴, 빛나는 샘, 광부들의 야영지, 그리고 처음 드러나는 고대의 석축.',
                areas=A, blocks=B, landmarks=L, markers=M, zones=Z, props=P, groups=groups, gates=gates)


# ---------------------------------------------------------------- 지하 던전 · 작은 심연
# 하강(세계관 v0.7 1-8): 지상 → 여러 지하 → 여러 작은 심연 → 대심연. 지하 셋은 지상의 서로 다른 입구에서 들어가고
# (그 땅의 사연이 지하의 성격), 지하 깊은 곳(보스방 안쪽)의 균열로 작은 심연에 내려간다. 작은 심연 맨 끝에는
# 대심연으로 이어지는 하강로가 있지만 봉인돼 있다(아직 못 감 — 보여 주기만).
# 던전 모양은 판마다 게임이 짓는다(src/sim/map/dungeon_gen.gd). 여기에는 조리법만 둔다(지도 기준서 3-2).
DUNGEON_BASE = dict(cell=36, jitter=2.5, gap=3.0, main_rooms=[6, 7], branches=[2, 3], loops=[1, 2],
                    room_r=[11.0, 14.0], hall_r=17.0, boss_r=19.0, branch_r=[8.0, 10.0], corridor_w=[4.5, 6.0],
                    rewards=['elite_chest', 'rune_altar', 'named'],
                    reward_names={'elite_chest': '정예 무리', 'rune_altar': '룬 제단', 'named': '네임드'})


# g1.3.126 지하마다 탐험 상호작용(설계안 v2 7장): 주검·짐 뒤지기(사연) · 꺼진 비석 탁본 · 무너질 잔해(밑에 그 땅의 그릇)
# — DungeonGen._place_finds가 큰길 방 가장자리에 하나씩 둔다. 그릇 모양은 지하 성격(석관·광차·룬 공구함·결정에 먹힌 짐).
def rem(name, text, **kw): return dict(what='remains', name=name, title=name, text=text, **kw)
def stele(name, text, **kw): return dict(what='stele', name=name, title=name + ' 탁본', text=text, **kw)
def rubble(name, hides): return dict(what='rubble', name=name, hides=hides)


DUNGEON_FINDS = {
    'dungeon_01': [
        rem('도굴꾼의 주검', '곡괭이와 빈 자루. 석관 뚜껑을 반쯤 밀다 멈췄다. 손가락 끝이 룬에 닿은 자리부터 재로 바뀌어 있다.'),
        stele('묘역 수호 비석', '「망자는 룬과 함께 잠든다. 깨우지 마라.」 그 밑에 다른 손으로 — 「우리가 깨운 게 아니다.」'),
        rubble('무너진 벽감', dict(what='cache', name='벽감 속 석관')),
        rem('순례자의 짐', '엘다라는 이름을 새긴 지팡이. 짐 속 지도에 묘소 아래로 그은 선 하나, 끝에 물음표 — 「빛?」'),
        stele('봉인된 묘실 문패', '「큰물에 간 이들을 이 방에 함께 눕힌다. 관 서른둘.」 관 서른둘의 뚜껑이 모두 안쪽에서 밀려나 있다.'),
        rem('문 앞의 젊은이', '기름이 다 탄 등불을 쥔 채 문을 보고 앉았다. 옷에 꽂힌 쪽지. 「묘지기님이 나가라고 하셨지만 남았습니다. 혼자서는 문을 못 버팁니다.」'),
    ],
    'dungeon_02': [
        rem('사슬에 묶인 광부', '곡괭이를 쥔 손과 발목이 한 사슬에 묶였다. 사슬은 벽의 룬 광맥으로 이어진다 — 광맥이 사람을 붙잡고 캔 것처럼.'),
        rubble('무너진 갱도 버팀목', dict(what='cache', name='갱도에 묻힌 광차')),
        stele('갱도 표석', '「셋째 갱도 — 광맥이 숨 쉼. 들어가지 말 것.」 그 위로 감독관 인장을 눌러 지운 자국.'),
        rem('감독관의 사환', '장부 한 쪽. 「오늘 할당을 못 채운 자 넷, 광맥에 넣음.」 그 밑에 떨리는 글씨 — 「다음은 나다.」'),
        rubble('막힌 옆 갱도', dict(what='remains', name='갇힌 광부들', title='갇힌 광부들',
                                    text='셋이 서로 기대어 굳었다. 벽에 손톱으로 센 날이 열하루. 밖에서 아무도 파내러 오지 않았다.')),
        rem('화약 상자 곁의 짐', '빈 화약 상자에 약탈단 낙인. 안쪽 뚜껑에 「목책으로 보낼 것 — 브렌」.'),
    ],
    'dungeon_03': [
        stele('공정 명판', '「분쇄 → 정제 → 각인 → 조립. 태양 룬 없이 가동하지 말 것.」 명판의 룬은 아직 미세하게 따뜻하다.', look='stele_ledger'),
        rem('공방 견습공', '각인 바늘을 쥔 손이 바닥 도관 홈에 박혀 있다. 마지막까지 도관을 막으려 했던 걸까. 홈은 반쯤만 막혔다.'),
        rubble('무너진 도관 덮개', dict(what='cache', name='덮개 밑 룬 공구함')),
        stele('파수병 정비 기록판', '「제7호 — 명령 갱신 없음. 대기 유지.」 갱신 날짜 칸은 수백 해째 비어 있다.', look='stele_ledger'),
        rem('설계실 서기의 자리', '도면 한 장. 거대한 원통이 땅 밑 깊이 꽂혀 있고, 맨 아래에 태양 문양 — 그리고 그 문양을 아래로 당기는 화살표.'),
        rubble('내려앉은 감독 회랑', dict(what='remains', name='회랑에 깔린 감독관', title='회랑에 깔린 감독관',
                                       text='손에 든 열쇠판에 공방장의 인장. 그는 문을 닫으러 가던 길이었다.')),
    ],
    'rift_01': [
        rem('먼저 내려온 조사대원', '왕국 연합 조사대 휘장. 기록판에 같은 줄이 열두 번 — 「등불을 켜 두어라」.'),
        stele('뒤틀린 경계석', '연합의 봉인 문양 위로 자줏빛 결정이 자라 문양을 비틀었다. 읽을 수 있는 건 한 낱말 — 「너머」.'),
        rubble('결정 무더기', dict(what='cache', name='결정 밑에 묻힌 짐')),
        rem('빛을 쫓던 순례자', '꺼진 등불을 꼭 쥐었다. 등불 유리에 손가락으로 쓴 글씨가 아직 남아 있다 — 「돌아가」.'),
        rem('조사대 기록관', '귀를 막은 천 조각과 붓. 마지막 장은 글자가 아니라 같은 룬 하나를 끝없이 그린 것이다.'),
    ],
    'rift_02': [
        rem('결정에 먹힌 광부', '반쪽은 이미 결정이 되었다. 품속의 편지는 누이에게 — 「팔이 가볍다」.'),
        rubble('자라난 결정 가시', dict(what='cache', name='결정에 먹힌 광부의 짐')),
        stele('봉인 표식', '여러 왕국의 문장이 겹쳐 새겨진 돌. 문장마다 깨진 금이 하나씩 — 누가 먼저 약속을 어겼는지 서로 탓한 흔적이다.'),
        rem('둥지 곁의 사냥꾼', '활은 부러졌고 화살통은 결정 알로 가득하다. 그는 사냥하러 온 게 아니라 무언가를 훔치러 왔다.'),
        rem('식은 결정 틈의 야영 자리', '재가 된 모닥불, 그 곁에 누운 자리 둘. 하나는 비어 있다.'),
    ],
}


def dungeon(id_, name, depth, about, look, faction, boss_name, altar_name, names, deeper, back, **over):
    g = dict(DUNGEON_BASE, look=look, faction=faction, boss_name=boss_name, altar_name=altar_name, names=names,
             deeper=deeper, back=back)
    g.update(over)
    g.setdefault('finds', DUNGEON_FINDS.get(id_, []))
    return dict(_note='지하 조리법. 모양은 DungeonGen이 판 시드로 짓는다 — build_maps.py로 만든 파일.',
                id=id_, name=name, kind='dungeon', depth=depth, about=about, generate=g)


# g1.3.181 층 나눔(성훈 님 12-22 「던전들도 너무 크기도 작고 재미가 없어」): 던전·작은 심연마다 두 층.
# 윗층(id 그대로 — 들판·지하 필드 입구가 가리킴) 끝 큰 방 = 층 수호자 무리 + 아래층 계단 문, 아래층(id_f2) 끝 = 보스·제단·더 아래 균열.
# 걷는 길·무리·탐험 물건이 두 배(한 층 끝까지 20~40초 → 두 층 1분 남짓 + 곁방). 층마다 뼈대(지형 문법)는 같고 시드·이름·사연이 다르다.
import copy


def split_floors(d, guardian, f1_end, f2_name, f2_names, f2_finds, f2_records, **f2_over):
    f1 = copy.deepcopy(d)
    g1 = f1['generate']
    deeper = g1['deeper']
    g1['deeper'] = {}
    g1['floor_next'] = dict(to=d['id'] + '_f2', name='아래층으로 — ' + f2_name, guardian=guardian)
    g1['names'] = dict(g1['names'], boss=f1_end)
    g1['records'] = g1.get('records', [])[:1]
    f2 = copy.deepcopy(d)
    f2['id'] = d['id'] + '_f2'
    f2['name'] = f2_name
    g2 = f2['generate']
    g2['names'] = f2_names
    g2['back'] = dict(to=d['id'], name='위층으로')
    g2['deeper'] = deeper
    g2['finds'] = f2_finds
    g2['records'] = d['generate'].get('records', [])[1:] + f2_records
    g2.update(f2_over)
    return [f1, f2]


def dungeon_01():
    return dungeon('dungeon_01', '잊힌 지하 묘소', '지하',
                   '옛 왕국이 죽은 이를 묻던 묘역. 묻혔던 이들이 일어나 돌아다닌다.',
                   'crypt', '', '묘역의 문지기', '심연 제단',
                   dict(entry='묘소 입구', rest='보스방 앞 쉼터', lamp='묘역 중턱', boss='심연 제단', hall='무너진 대회랑',
                        room=['서쪽 납골실', '뼈 무덤', '침수된 묘실', '기둥 묘실', '부서진 예배실', '무너진 회랑', '봉인된 묘실'],
                        branch=['도굴꾼의 굴', '잊힌 제단', '무너진 곁방', '사제의 방']),
                   dict(to='rift_01', name='속삭이는 균열로 내려가는 틈'),
                   dict(to='field_01', at=[161.5, -103.5], name='지상으로'),
                   # g1.3.113 뼈대(6단계 월드 설계안 v2 6-3): 바둑판 납골 회랑 — 좁고 곧은 통로, 긴 벽감 회랑 방, 고리 여럿
                   entry_coffins=3, layout='catacomb', cell=25.0, main_rooms=[8, 9], loops=[2, 4], corridor_w=[3.2, 4.2], room_gap=11.0,
                   records=[dict(title='묘지기의 일지', text='「해가 떨어진 해. 날이 갑자기 어두워지고 땅이 울렸다. 그러더니 관마다 안에서 두드리는 소리가 났다. 전부 한꺼번에. 묻힌 이들이 일어나 돌아다닌다. 말을 걸어도 모른다. 위에는 마을이 있다. 이들이 나가지 못하게 문을 안에서 잠근다. 배가 고프면 마음이 약해질 것 같아 열쇠를 삼켰다. 누가 이걸 읽거든 나갈 때 문을 꼭 다시 잠가 주시오.」'),
                            dict(title='덧새긴 비문', text='「빛을 찾아 아래로 간 순례자 엘다, 여기 잠들다.」 그 밑에 손톱으로 긁은 글씨가 있다. 「아래에도 빛은 없었다.」')])


def dungeon_02():
    return dungeon('dungeon_02', '무너진 룬 광산', '지하',
                   '사슬 약탈단이 노예를 부려 룬 광맥을 캐던 갱도. 너무 깊이 판 끝에 균열이 열렸다.',
                   'mine', 'miners', '갱도의 감독관 모르크', '무너진 채굴 제단',
                   dict(entry='광산 입구 갱도', rest='무너진 승강장', lamp='갱도 중턱 등불', boss='가장 깊은 채굴장', hall='큰 갱도 갈림길',
                        room=['광차 정거장', '물 고인 갱도', '버팀목 숲', '룬 광맥 동굴', '광부 숙소', '무너진 채굴장', '쇠사슬 막장'],
                        branch=['광부의 은신처', '화약 창고', '막힌 옆 갱도', '감독관의 방']),
                   dict(to='rift_02', name='결정 균열로 내려가는 틈'),
                   dict(to='under_01', at=MINE_DEEP_BACK, name='광부 야영지로'),
                   # g1.3.113 뼈대: 큰 광맥 바위 둘레 고리 갱도 + 바깥으로 뻗은 막장 갱도(굽은 굴)
                   layout='pillar', ring_r=38.0, corridor_w=[3.8, 4.8], loops=[1, 1],
                   records=[dict(title='광부 조합 장부', text='셋째 갱도의 룬 광맥이 숨을 쉰다는 보고. 감독관 모르크는 할당량을 두 배로 올렸다. 그 주에 갱도 둘이 무너졌다.'),
                            dict(title='약탈단 감독의 쪽지', text='노예 열둘을 새 갱도에 넣었다. 나온 건 넷. 광맥이 사람의 룬을 먹는다는 소문은 입 밖에 내지 마라. 목책에 노예는 아직 많다. — 브렌')])


def dungeon_03():
    return dungeon('dungeon_03', '가라앉은 룬 공방', '지하',
                   '땅에 묻힌 고대 룬 공학 문명의 공방. 회로는 아직 살아 있고, 파수병은 주인이 사라진 줄 모른다.',
                   'vault', 'vault', '공방의 파수 거상', '꺼지지 않는 룬 핵',
                   # g1.3.113(성훈 님 12-21 「룬 공방치고 어딜 봐서 공방이야」): 공정 순서대로 꿴 작업장 — 이름도 순서대로
                   dict(entry='봉인 문 안 계단', rest='꺼진 회로실', lamp='꺼진 회로 등불', boss='시험장 — 룬 핵 주조실', hall='각인실',
                        ordered=True,
                        room=['원석 창고', '분쇄실', '정제로', '각인실', '조립장'],
                        gallery=['서쪽 감독 회랑', '동쪽 감독 회랑'],
                        branch=['설계실', '결정 저장고', '공방장의 방', '파수병 정비실']),
                   # g1.3.163: 공방 끝엔 균열이 없다(6단계 v2 4-1 — 작은 균열은 묘소·광산 끝에서만, 공방은 대성당 하층과 이어질 곁길)
                   {},
                   dict(to='under_01', at=VAULT_DOOR_BACK, name='고대 석축으로'),
                   layout='spine', cell=31.0, main_rooms=[4, 5], gallery_up=22.0, corridor_w=[5.5, 6.5],
                   records=[dict(title='공방 명령판', text='제7 파수병에게. 태양 룬 공급 끊김. 봉인 절차 유지. 공방장이 돌아올 때까지 누구도 들이지 말 것. — 명령판의 날짜는 수백 해 전이다.'),
                            dict(title='공방장의 마지막 기록', text='태양의 룬은 저절로 사라진 것이 아니다. 무언가가 그것을 아래로 끌어내렸다. 우리 도관이 그 길을 열어 주었는지도 모른다. 도관을 닫아라.')])


def rift_01():
    return dungeon('rift_01', '속삭이는 균열', '작은 심연',
                   '대심연에서 갈라져 올라온 작은 균열. 위 지하를 물들인 뒤틀린 룬이 여기서 흘러나온다.',
                   'rift', 'rift', '균열의 어미', '뒤틀린 룬 덩어리',
                   dict(entry='균열 어귀', rest='빛이 남은 바위 틈', lamp='균열 속 마지막 등불', boss='균열의 심장', hall='속삭이는 동굴',
                        room=['자줏빛 결정 동굴', '뒤틀린 뿌리 굴', '떠 있는 바위 터', '메아리 골', '부서진 고대 다리', '가시 숲', '숨 쉬는 벽'],
                        branch=['먼저 내려온 이의 야영 자리', '결정 무덤', '빛 없는 웅덩이', '뒤틀린 제단']),
                   dict(name='대심연으로 내려가는 길 — 봉인됨'),
                   dict(to='dungeon_01_f2', name='위 지하로'),
                   # g1.3.113 뼈대: 8자로 엮인 두 고리(가운데 방에서 만남), 길은 고리를 따라 굽은 호
                   layout='figure8', ring_r=31.0, corridor_w=[4.5, 6.0], dark=dict(light_r=7.0),
                   records=[dict(title='왕국 연합 조사대의 표식', text='조사대 셋째 날. 균열 벽의 룬이 우리 이름을 부른다. 기록관은 귀를 막고 썼다. 대심연은 이 아래가 아니라, 이 너머에 있다.'),
                            dict(title='바위에 긁힌 글', text='돌아가 돌아가 돌아가. 등불을 꺼뜨리지 마. 빛 밖에서는 내 목소리가 내 것이 아니다.')])


def rift_02():
    return dungeon('rift_02', '결정 균열', '작은 심연',
                   '광산 밑바닥에서 열린 작은 균열. 룬 광맥이 뒤틀려 자줏빛 결정이 살아 있는 것처럼 자란다.',
                   'rift', 'rift', '결정 포식자', '자라나는 결정 핵',
                   dict(entry='갱도가 끝난 자리', rest='식은 결정 틈', lamp='결정 틈 등불', boss='결정의 둥지', hall='결정 대동굴',
                        room=['갈라진 광맥', '결정 가시 골', '빛나는 웅덩이', '무너진 갱도 끝', '자줏빛 숲', '울리는 동굴'],
                        branch=['광부의 마지막 자리', '결정 알 둥지', '뒤틀린 짐승 굴', '숨은 틈']),
                   dict(name='대심연으로 내려가는 길 — 봉인됨'),
                   dict(to='dungeon_02_f2', name='위 지하로'),
                   # g1.3.113 뼈대: 허공 위 결정 섬 + 좁은 결정 다리
                   layout='islands', islands=[12, 14], corridor_w=[3.0, 3.6], loops=[1, 2], dark=dict(light_r=7.0),
                   records=[dict(title='결정에 갇힌 편지', text='누이에게. 결정이 팔을 타고 오른다. 아프지 않다. 그게 더 무섭다. 잿불 야영지에 닿거든 내 몫까지 불을 쬐어 줘.'),
                            dict(title='봉인된 하강로 앞 비석', text='여러 왕국의 이름으로 이 길을 봉한다. 이 아래 대심연으로 내려가는 자는 어느 왕국의 보호도 받지 못한다.')])


def floors_01():
    return split_floors(
        dungeon_01(), '납골당 문지기 무리', '아래층 납골 계단', '잊힌 지하 묘소 — 납골당',
        dict(entry='반 층 아래 납골 계단', rest='무너진 사제실', lamp='납골당 등불', boss='심연 제단', hall='대납골당',
             room=['왕의 기사 묘실', '관이 줄지은 방', '무너진 납골 우물', '사제의 회랑', '침묵의 예배실', '봉인 문 앞', '부서진 석관실'],
             branch=['도굴꾼의 마지막 굴', '숨은 유골함', '고해실', '뼈 쌓인 곁방']),
        [rem('목이 쉰 사제', '기도문을 새긴 판을 품에 안았다. 판의 마지막 줄만 거꾸로 새겨져 있다 — 「일어나라」.'),
         stele('왕의 방패 일곱의 묘비', '「왕의 앞에 섰던 방패 일곱, 여기 왕의 발치에 눕는다.」 묘비 아래 관은 일곱인데, 뚜껑이 열린 것도 일곱이다.'),
         rubble('무너진 납골 벽', dict(what='cache', name='납골 벽 뒤 유골함')),
         stele('날을 센 돌', '돌에 금을 그어 날을 셌다. 서른하나에서 멈췄다. 그 밑에 한 줄. 「문은 아직 잠겨 있음.」')],
        [dict(title='납골당 바닥 틈', text='바닥 틈 아래로 불빛이 보인다. 이 아래에 묘소보다 더 오래된 묘역이 있다. 왕실의 문장이 새겨진 계단이 어둠 속으로 이어진다.')],
        main_rooms=[8, 9], entry_coffins=0, boss_flag='crypt_boss')


def floors_02():
    return split_floors(
        dungeon_02(), '수직갱을 떠받치는 자', '수직갱 입구', '무너진 룬 광산 — 깊은 갱도',
        dict(entry='승강 바구니 바닥', rest='무너진 승강장', lamp='깊은 갱도 등불', boss='가장 깊은 채굴장', hall='큰 갱도 갈림길',
             room=['물 고인 갱도', '버팀목 숲', '룬 광맥 동굴', '쇠사슬 막장', '노예 막사', '무너진 채굴장', '숨 쉬는 광맥'],
             branch=['화약 창고', '막힌 옆 갱도', '감독관의 방', '광부의 은신처']),
        [rem('사슬에 묶인 채 죽은 노예', '발목의 룬 사슬은 아직 따뜻하다. 사슬이 먼저 그를 놓지 않았다.'),
         stele('갱도 경계 말뚝', '「이 아래 채굴 금지 — 광맥이 숨 쉼.」 누군가 그 위에 숯으로 덧썼다 — 「할당량」.'),
         rubble('무너진 버팀목', dict(what='cache', name='버팀목 밑에 깔린 광차')),
         rem('감독관의 장부', '마지막 장: 「광맥이 노래한다. 노예들이 따라 부른다. 나도 들린다.」')],
        [dict(title='수직갱 벽의 긁힌 글', text='바구니 줄이 끊긴 날, 아래에서 자줏빛이 올라왔다. 우리는 바구니를 다시 내리지 않았다.')],
        ring_r=40.0)


def floors_03():
    return split_floors(
        dungeon_03(), '하층 승강로 파수병', '하층 승강로', '가라앉은 룬 공방 — 하층',
        dict(entry='승강로 바닥', rest='꺼진 회로실', lamp='꺼진 회로 등불', boss='시험장 — 룬 핵 주조실', hall='도관 집합실',
             ordered=True,
             room=['조율실', '도관 집합실', '핵 냉각실', '봉인 시험실', '파수병 대기실'],
             gallery=['하층 감독 회랑', '도관 보수 통로'],
             branch=['설계실', '결정 저장고', '공방장의 방', '파수병 정비실']),
        [rem('쓰러진 공방 기술자', '손에 쥔 조율 공구가 아직 미세하게 떨린다. 도관 하나가 그의 손에서 멈췄다.'),
         stele('하층 공정 명판', '「제3 공정: 태양 룬 조율. 조율이 끝나기 전에 핵을 열지 말 것.」 명판 아래 핵 냉각실 문은 열려 있다.'),
         rubble('무너진 도관 덮개', dict(what='cache', name='도관 속 룬 공구함')),
         rem('공방장의 인장 상자', '열쇠판에 찍힌 인장과 같은 무늬. 상자는 비었고, 안쪽에 손톱으로 긁은 글 — 「닫았다」.')],
        [dict(title='냉각실 기록판', text='핵 온도가 내려가지 않는다. 태양 룬이 없는데도 핵은 무언가를 먹고 있다. 아래에서 올라오는 무언가를.')])


def floors_r1():
    return split_floors(
        rift_01(), '균열을 지키는 그림자', '더 깊은 틈', '속삭이는 균열 — 깊은 곳',
        dict(entry='틈 아래 바위 턱', rest='빛이 남은 바위 틈', lamp='깊은 곳 마지막 등불', boss='균열의 심장', hall='메아리 대동굴',
             room=['거꾸로 선 방', '그림자 웅덩이', '속삭이는 벽', '뒤틀린 뿌리 굴', '부서진 고대 다리', '숨 쉬는 바닥', '빛 없는 길'],
             branch=['조사대의 마지막 야영 자리', '결정 무덤', '빛 없는 웅덩이', '뒤틀린 제단']),
        [rem('조사대장', '등불은 꺼졌고 눈은 감겨 있다. 기록판에는 한 줄 — 「너머는 아래가 아니다」.'),
         stele('연합 봉인석', '여러 왕국의 문장. 그중 하나가 지워져 있다. 지운 자국이 새것이다.'),
         rubble('결정 무더기', dict(what='cache', name='결정 밑에 묻힌 조사대 짐'))],
        [])


def floors_r2():
    return split_floors(
        rift_02(), '결정에 먹힌 사냥꾼', '더 깊은 결정 틈', '결정 균열 — 둥지 아래',
        dict(entry='결정 틈 바닥', rest='식은 결정 틈', lamp='둥지 아래 등불', boss='결정의 둥지', hall='울리는 결정 대동굴',
             room=['결정 가시 골', '빛나는 웅덩이', '자줏빛 숲', '울리는 동굴', '갈라진 광맥', '결정 다리 끝'],
             branch=['결정 알 둥지', '뒤틀린 짐승 굴', '숨은 틈', '광부의 마지막 자리']),
        [rem('결정이 된 사냥꾼', '활시위만 결정이 되지 않았다. 마지막까지 당기고 있었다.'),
         stele('봉인 표식 조각', '깨진 문장 조각들을 누군가 다시 맞춰 놓았다. 하나가 모자란다.'),
         rubble('자라난 결정 가시', dict(what='cache', name='가시 속 광부의 짐'))],
        [])


# ---------------------------------------------------------------- 시험용
def test_open():
    return dict(_note='단위 시험용 열린 평지(60 x 60, 가운데 기둥 하나).', id='test_open', name='시험 평지',
                kind='field', spawn=[0, 0], theme='field', dark=False, faction='', boss_name='', depth='지상', about='',
                areas=[rect((-30, -30), (30, 30), 'grass', id='all')],
                blocks=[rect((-2, -14), (2, -10), 'rock', h=2)],
                landmarks=[], markers=[dict(id='exit', type='exit', to='test_open', at=[25, 25], r=1.5, name='시험 출구')],
                zones=[dict(id='t', name='시험', areas=['all'])], props=[])


# ---------------------------------------------------------------- 미리보기
def contains(s, x, y):
    t = s['shape']
    if t == 'circle':
        return (x - s['c'][0]) ** 2 + (y - s['c'][1]) ** 2 <= s['r'] ** 2
    if t == 'rect':
        return s['min'][0] <= x <= s['max'][0] and s['min'][1] <= y <= s['max'][1]
    if t == 'poly':
        pts, inside, j = s['pts'], False, len(s['pts']) - 1
        for i in range(len(pts)):
            xi, yi = pts[i]; xj, yj = pts[j]
            if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
                inside = not inside
            j = i
        return inside
    if t == 'path':
        r2 = (s['w'] / 2) ** 2
        p = s['pts']
        for i in range(len(p) - 1):
            ax, ay = p[i]; bx, by = p[i + 1]
            dx, dy = bx - ax, by - ay
            L = dx * dx + dy * dy
            u = 0 if L == 0 else max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / L))
            if (ax + u * dx - x) ** 2 + (ay + u * dy - y) ** 2 <= r2:
                return True
        return False
    return False


def landmark_block(lm):
    if 'size' in lm:
        sx, sy = lm['size']; x, y = lm['at']
        return rect((x - sx / 2, y - sy / 2), (x + sx / 2, y + sy / 2), lm['look'])
    return circle(lm['at'], lm['r'], lm['look'])


LOOK = {'grass': (58, 62, 44), 'farm': (78, 64, 44), 'stone': (88, 86, 82), 'ash': (72, 66, 64),
        'road': (150, 126, 90), 'trail': (112, 98, 72), 'crypt': (80, 80, 88), 'yard': (70, 62, 54)}


def preview(m, path_png, scale=4):
    from PIL import Image, ImageDraw
    xs, ys = [], []
    for a in m['areas']:
        for k in ('pts',):
            if k in a:
                xs += [p[0] for p in a[k]]; ys += [p[1] for p in a[k]]
        if 'c' in a:
            xs += [a['c'][0] - a['r'], a['c'][0] + a['r']]; ys += [a['c'][1] - a['r'], a['c'][1] + a['r']]
        if 'min' in a:
            xs += [a['min'][0], a['max'][0]]; ys += [a['min'][1], a['max'][1]]
    x0, x1, y0, y1 = min(xs) - 6, max(xs) + 6, min(ys) - 6, max(ys) + 6
    W, H = int((x1 - x0) * scale), int((y1 - y0) * scale)
    img = Image.new('RGB', (W, H), (14, 14, 16))
    px = img.load()
    blocks = m['blocks'] + [landmark_block(l) for l in m['landmarks'] if l.get('solid', True)]
    blocks += [circle(pr['at'], pr['r'], 'prop') for pr in m.get('props', []) if pr.get('r', 0) > 0]
    order = sorted(m['areas'], key=lambda a: 1 if a['look'] in ('road', 'trail') else 0)
    for j in range(H):
        y = y0 + (j + 0.5) / scale
        for i in range(W):
            x = x0 + (i + 0.5) / scale
            col = None
            for a in order:
                if contains(a, x, y):
                    col = LOOK.get(a['look'], (90, 90, 90))
            if col and any(contains(b, x, y) for b in blocks):
                col = (30, 28, 26)
            if col:
                px[i, j] = col
    d = ImageDraw.Draw(img)
    def P(p): return ((p[0] - x0) * scale, (p[1] - y0) * scale)
    for gx in range(int(x0 // 10 * 10), int(x1), 10):
        d.line([P((gx, y0)), P((gx, y1))], fill=(40, 40, 44))
    for gy in range(int(y0 // 10 * 10), int(y1), 10):
        d.line([P((x0, gy)), P((x1, gy))], fill=(40, 40, 44))
    for l in m['landmarks']:
        x, y = P(l['at']); d.ellipse([x - 6, y - 6, x + 6, y + 6], outline=(240, 200, 90), width=2)
        d.text((x + 8, y - 6), l['id'], fill=(240, 200, 90))
    for mk in m['markers']:
        x, y = P(mk['at'])
        c = {'exit': (120, 180, 255), 'reward': (255, 120, 90), 'rest': (120, 255, 140), 'gate': (255, 255, 255),
             'lamp': (255, 220, 140)}.get(mk['type'], (200, 200, 200))
        d.rectangle([x - 5, y - 5, x + 5, y + 5], outline=c, width=2)
        d.text((x + 8, y + 2), mk['id'], fill=c)
    for pr in m.get('props', []):
        x, y = P(pr['at']); c = (200, 200, 120) if pr['m'] == 'rune_lamp' else (150, 140, 170)
        d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=c)
    sx, sy = P(m['spawn']); d.ellipse([sx - 5, sy - 5, sx + 5, sy + 5], fill=(255, 255, 255))
    img.save(path_png)


# g1.3.165 거점 사람 자세(성훈 님 지적 2·19번 「허공에 앉은 사람」·「혼자 허공에 손짓」): 지도를 저장하기 전에 모든 사람을 훑는다.
#  · 의자에 앉는 동작(sit_idle·sit_talk)은 앉는 물건(SEATS) 위에. 1.6m 안 빈 자리로 옮기고, 없으면 멈춘다(g1.3.207: 통나무를 저절로 놓던 것이 어딜 가든 같은 풍경을 만들었다).
#    몸은 의자 긴 축에 직각(원래 보던 쪽에 가까운 면)을 본다. 통나무 의자 축 = 모델 +x → 지도 (cos ψ, -sin ψ).
#  · 우리에 갇힌 사람(until)은 의자 없이 바닥에 주저앉음(sit_ground).
#  · 「이야기」 동작은 앞(±55°, 4m 안)에 상대 사람이 있을 때만. 없으면 서서 쉬는 동작으로.
SEAT_SNAP = 1.6
SEATS = ('log_bench', 'st_ringseat')
SEAT_OUT = {'log_bench': 0.3, 'st_ringseat': 0.4}
SEAT_SINK = {'log_bench': 0.08, 'st_ringseat': 0.12}   # 앉은 동작의 엉덩이 밑이 0.44m → 0.52~0.55m 의자를 묻는 깊이


def _bench_axis(b):
    a = math.radians(b.get('yaw', 0))
    return math.cos(a), -math.sin(a)


# 사람이 물건 안에 서 있어도 되는 것: 우리 속, 얼음 벽 속, 거상의 손바닥, 감는 줄틀, 집과 가게 안
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'data', 'footprints.json'), encoding='utf-8') as _f:
    FOOT = json.load(_f)
STAND_IN = {'cage', 'cs_wall23', 'fy_hand', 'cn_winch', 'smithy', 'camp_lodge', 'merchant_tent', 'ab_desk', 'scaffold', 'cg_tent', 'camp_tent', 'hm_shelter'}


def step_out(props):
    """이야기로 나타나는 사람(after가 있는)이 짐이나 등 기둥 속에 박혀 있으면 가장 가까운 빈자리로 비켜 세운다."""
    from shapely.geometry import Point
    import own_room
    late = [p for p in props if p['m'] == 'npc' and (p.get('after') or (p.get('until') and p.get('wild'))) and p['anim'] not in ('sit_idle', 'sit_talk')]
    moved = {}   # 같은 자리에 때마다 갈아 세우는 한 사람은 늘 같은 데로
    for s in late:
        was = tuple(s['at'])
        if was in moved:
            s['at'] = list(moved[was])
            continue
        near = [p for p in props if p['m'] != 'npc' and p['m'] not in STAND_IN and not p['m'].startswith('lw_') and math.dist(p['at'], s['at']) < 7]
        near = [p for p in near if FOOT.get(p['m'], {}).get('s')]
        feet = [own_room.foot(p['m'], p['at'], p.get('yaw', 0)) for p in near]
        if not any(f.contains(Point(s['at'])) for f in feet) or max(FOOT[p['m']]['base'] for p in near) > 30:
            continue
        others = [p['at'] for p in late if tuple(p['at']) != was and math.dist(p['at'], was) < 4]
        for k in range(1, 40):
            r, a = .25 * (1 + k // 8), math.radians(45 * k)
            q = (round(s['at'][0] + r * math.cos(a), 2), round(s['at'][1] + r * math.sin(a), 2))
            if all(f.distance(Point(q)) > .3 for f in feet) and all(math.dist(q, o) > .7 for o in others):
                s['at'], moved[was] = list(q), q
                break


def settle_npcs(props):
    import late_lines
    step_out(props)
    late_lines.give(props)
    benches = [p for p in props if p['m'] in SEATS]
    # 모닥불 곁 의자는 긴 축이 불과 직각이 되게(불을 향해 앉게) — 불 쪽으로 세로로 놓인 의자가 있었다
    fires = [p for p in props if p['m'] == 'fire_pit']
    for b in benches:
        near = [f for f in fires if math.dist(f['at'], b['at']) < 3.5]
        if near:
            f = min(near, key=lambda q: math.dist(q['at'], b['at']))
            ang = math.degrees(math.atan2(f['at'][1] - b['at'][1], f['at'][0] - b['at'][0]))
            b['yaw'] = round((-(ang + 90.0)) % 360.0, 1)
            if b['m'] == 'st_ringseat':   # 활꼴의 오목한 쪽(모델 -z)이 불을 본다
                b['yaw'] = round(math.degrees(math.atan2(b['at'][0] - f['at'][0], b['at'][1] - f['at'][1])) % 360.0, 1)
    people = [p for p in props if p['m'] == 'npc']
    taken = []
    for s in people:
        if s['anim'] not in ('sit_idle', 'sit_talk'):
            continue
        if s.get('until'):
            s['anim'] = 'sit_ground'
            s.pop('routine', None)
            continue
        f = math.radians(s['face'])
        fd = (math.cos(f), math.sin(f))
        best, best_d = None, SEAT_SNAP
        for b in benches:
            ax = _bench_axis(b)
            rx, ry = s['at'][0] - b['at'][0], s['at'][1] - b['at'][1]
            t = max(-0.65, min(0.65, rx * ax[0] + ry * ax[1]))
            seat = (b['at'][0] + ax[0] * t, b['at'][1] + ax[1] * t)
            if any(math.dist(seat, q) < 0.75 for q in taken):
                # 같은 의자 다른 끝
                t = -0.65 if t > 0 else 0.65
                seat = (b['at'][0] + ax[0] * t, b['at'][1] + ax[1] * t)
                if any(math.dist(seat, q) < 0.75 for q in taken):
                    continue
            d = math.dist(seat, s['at'])
            if d < best_d:
                best, best_d = (b, seat), d
        if best is None:
            raise SystemExit('앉을 물건이 없는 사람: %s %s' % (s.get('name', s['body']), s['at']))
        b, seat = best
        ax = _bench_axis(b)
        n = (-ax[1], ax[0])
        if n[0] * fd[0] + n[1] * fd[1] < 0:
            n = (-n[0], -n[1])
        # 앉은 동작은 엉덩이가 제자리보다 0.34m 뒤, 발이 0.09m 앞 → 발이 의자 앞으로 나오게 옮긴다(12-24, 다리가 돌 속에 묻혀 있었다)
        b['sink'] = SEAT_SINK[b['m']]
        out = SEAT_OUT[b['m']]
        s['at'] = [round(seat[0] + n[0] * out, 2), round(seat[1] + n[1] * out, 2)]
        s['face'] = round(math.degrees(math.atan2(n[1], n[0])), 1)
        taken.append(seat)
    for s in people:
        talks = s['anim'] == 'talk' or 'talk' in s.get('routine', [])
        if not talks:
            continue
        f = math.radians(s['face'])
        partner = False
        for o in people:
            if o is s:
                continue
            dx, dy = o['at'][0] - s['at'][0], o['at'][1] - s['at'][1]
            d = math.hypot(dx, dy)
            if 0.3 < d < 4.0 and (dx * math.cos(f) + dy * math.sin(f)) / d > math.cos(math.radians(55)):
                partner = True
        if not partner:
            if s['anim'] == 'talk':
                s['anim'] = 'idle'
            if 'routine' in s:
                s['routine'] = [r for r in s['routine'] if r != 'talk'] or ['look_around']
    return props


# 스캔 바위 셋은 모델이 10~30cm라 크기(w)를 안 적으면 조약돌로 그려지고 막힘(r)만 남아 안 보이는 벽이 된다(12-23)
TINY_ROCKS = ('rock_dark_a_lo', 'rock_dark_b_lo', 'rock_grey_lo')
# 벼랑가 큰 바위 'crag': 사람 키를 크게 넘지 않는 바위 셋을 돌려 쓴다. 지하 벽(strata_wall, 13.5m)은 들판에 세우지 않는다 —
# 잘린 상자처럼 보이고 화면 절반을 가렸다
CRAGS = (('rock_dark_b_lo', 4.4), ('boulder_big', 3.3), ('rock_dark_b_lo', 3.7), ('rock_grey_lo', 3.9), ('boulder_big', 2.8))


def fit_rocks(m):
    for p in m.get('props', []):
        if p['m'] == 'crag':
            x, y = p['at'][:2]
            p['m'], p['w'] = CRAGS[int(abs(x) * 10 + abs(y) * 7) % len(CRAGS)]
        elif p['m'] in TINY_ROCKS and 'w' not in p:
            p['w'] = round(2.3 * p.get('r', 0.6), 2)


# 외성 보루를 징발군이 차지해 밀려난 약탈단(g1.3.434). 꾸밈을 다 놓은 뒤에 옮긴다(먼저 옮기면 세 지도의 꾸밈이 모두 새로 섞인다)
MOVED = {'bw_rok': ('ash_07', (1392, 432)), 'bw_oth': ('ash_07', (1496, 432)), 'bw_berka': ('ash_07', (1560, 440)), 'bw_hana': ('ash_07', (1656, 434)),
         'bw_scrap': ('ash_02', (1250, 330)), 'bw_gnaw': ('dungeon_02', (141.0, -17.0))}


def _move_named(maps):
    by = {m['id']: m for m in maps}
    for m in ('bulwark_01', 'bulwark_03'):
        for k in list(by[m]['markers']):
            nid = (k.get('mobs') or [['', '', '']])[0][2:]
            if not nid or nid[0] not in MOVED:
                continue
            to, at = MOVED[nid[0]]
            i = by[m]['markers'].index(k)
            if k['id'] == 'bb_yard':   # 상자는 보루에 남아 징발군 조가 지킨다
                by[m]['markers'][i] = {**{a: b for a, b in k.items() if a != 'mobs'}, 'name': '징발군 짐마차 조', 'cache_name': '뽑은 룬을 담은 짐'}
                k = {a: b for a, b in k.items()}
                k['id'] = 'n_bw_berka'
            else:
                del by[m]['markers'][i]
            by[to]['markers'].append({**k, 'at': [float(at[0]), float(at[1])]})


def tell(maps):
    """이야기의 사람·표식·물건을 더한다(지도마다 한 번만)."""
    for story in (forest_story, chain_story, gate_story, hama_story, cathedral_story, hama_favors, glim_story, cog_story, rift_story, seal_story, hut_story):
        story.add(maps)


def land_packs(m):
    """벽 속에 놓인 적 무리 표식을 가장 가까운 땅 안쪽으로. 게임은 6m 안에서만 설 자리를 찾아서, 더 깊이 묻히면 싸움이 열리지 않아 부탁이 막힌다."""
    walk = unary_union([scenery.shape(a) for a in m['areas']])
    for k in m['markers']:
        p = Point(k['at'])
        if k['type'] == 'reward' and k.get('mobs') and walk.distance(p) > 4.0:
            room = walk.buffer(-2.5).difference(unary_union([Point(o['at']).buffer(11.0) for o in m['markers'] if o['type'] in ('interact', 'lamp')]))      # 불을 켜는 사람 발밑에서 솟지 않게
            q = nearest_points(room, p)[0]
            k['at'] = [round(q.x, 1), round(q.y, 1)]
            print('  땅 안으로 옮김', m['id'], k['id'], k['at'])


def main():
    settle_maps.B = field_between.B = sys.modules[__name__]
    maps = [field_01(), under_01(), *crypt_maps.build(sys.modules[__name__]), *deep_maps.build(sys.modules[__name__]), *minster_maps.build(sys.modules[__name__]), *outer_maps.build(sys.modules[__name__]), *realm_maps.build(sys.modules[__name__]), *last_maps.build(sys.modules[__name__]), *rift_more.build(sys.modules[__name__]), test_open(), *ash_rest.build(sys.modules[__name__]), *forest_maps.LAND.build('forest_maps'), *chain_maps.LAND.build('chain_maps'), *heama_maps.LAND.build('heama_maps'), *glim_maps.LAND.build('glim_maps'), *cog_maps.LAND.build('cog_maps'), spring_maps.build(sys.modules[__name__])] + abbey_maps.build(sys.modules[__name__]) + bulwark_maps.build(sys.modules[__name__]) + hold_maps.build(sys.modules[__name__])
    told = grow.grow_all(maps, tell)
    for m in maps:
        scenery.fill(m, prop)
        debris.vary(m)
        fit_rocks(m)
    _move_named(maps)
    tell([m for m in maps if m['id'] not in told])
    for m in maps:
        if 'generate' not in m:
            land_packs(m)
    field_index.join(maps)
    lean.put(maps)
    os.makedirs(OUT, exist_ok=True)
    for m in maps:
        if 'props' in m:
            settle_npcs(m['props'])
            water.pools(m)
            last_lamp.put(m, prop)
            own_room.put(m, prop)
            low_mix.put(m)
            first_sight.put(m, prop, maps)
            last_room.put(m, prop)
            room_sets.put(m, prop)
            stele_mix.put(m)
            tree_mix.put(m)
            debris.hedge(m)
            pave.put(m)
    walk_gaps.clear(maps)
    for m in maps:
        with open(os.path.join(OUT, m['id'] + '.json'), 'w', encoding='utf-8') as f:
            json.dump(m, f, ensure_ascii=False, indent=1)
        print('저장', m['id'])
    field_index.write(maps, os.path.join(OUT, '..', 'field.json'))
    ash_rest.write_levels(os.path.join(OUT, '..', 'world.json'))
    if '--preview' in sys.argv:
        d = sys.argv[sys.argv.index('--preview') + 1]
        os.makedirs(d, exist_ok=True)
        for m in maps[:2]:
            if 'generate' in m:
                continue  # 던전 미리보기는 game/tests/dungeon_check.gd가 만든다
            preview(m, os.path.join(d, m['id'] + '.png'))
            print('미리보기', m['id'])


if __name__ == '__main__':
    main()
