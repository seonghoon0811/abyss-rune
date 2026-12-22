"""무너진 외성 보루의 옥탑(g1.3.230) — 「교대 없는 문지기 드랄」의 싸움터. 기획서 18 · 6.3.

보루 안쪽(bulwark_01~03)은 지상 던전 스레드가 짓는다. 여기는 꼭대기 한 곳뿐이다: 지름 28m 둥근 옥탑, 남쪽 계단 하나.
  담(cover) 셋 — 달려오는 문짝을 박게 하는 곳. 안쪽 하나는 옥탑이 무너진 뒤에도 남는다.
  계단 앞 룬(relay) — 교대 자리. 나팔이 울릴 때 여기 서면 드랄이 문짝을 내린다.
  가장자리(edge) — 절반 아래에서 r0 바깥이 무너진다. keep = 남기는 계단 쪽 각도.
좌표는 abbey_maps와 같다(화면 기준 u 오른쪽, v 위)."""
import math

from abbey_maps import Kit, q

R, R0 = 14.0, 8.0


def build(B):
    return [_top(B)]


def _myaw(deg): return round((-(deg + 45)) % 180, 1)   # 화면 각도 → 지도 각도(담의 긴 쪽)


def _top(B):
    k = Kit(B)
    k.disc('b_top', (0, 0), R, 'hall', bld='top', edge='hall')
    k.way('b_stair', [(0, -12.6), (0, -20.5)], 5.0, 'hall', bld='stair', edge='hall')
    k.mark('cover_in', 'cover', (0, 5.6), yaw=_myaw(0), l=3.4, w=1.0, hits=2)
    for i, a in ((1, 158), (2, 22)):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        k.mark('cover_%d' % i, 'cover', (10.4 * c, 10.4 * s), yaw=_myaw(a + 90), l=3.4, w=1.0, hits=2)
    k.mark('relay', 'relay', (0, -6.4), r=1.2)
    k.mark('edge', 'edge', (0, 0), r0=R0, r=R, keep=34.0, keep_yaw=45.0)
    k.mark('mb_drall', 'reward', (2.12, 2.12), reward='boss', name='교대 없는 문지기 드랄', flag='bulwark_boss', look='reliquary', cache_name='보초의 궤')
    k.mark('back', 'exit', (0, -19.2), to='field_01', r=1.5, arrive=[108.0, -108.0], name='보루 아래로', look='slope')
    k.drifts((-4.6, -4.4, 130, 2.4), (5.6, 1.8, 230, 2.2), (2.6, -17.0, 330, 2.0))   # 무너지는 고리(8m 밖)에는 두지 않는다
    zones = [dict(id='b1', name='옥탑', areas=['b_top', 'b_stair'], packs=0, gap=12, safe=6)]
    return dict(_note='외성 보루 옥탑. bulwark_maps.py로 만든 파일 — 직접 고치지 말고 스크립트를 고친다.',
                id='bulwark_top', name='무너진 외성 보루 · 옥탑', kind='dungeon', spawn=list(q(0, -15.6)), theme='tower', dark=False, faction='garrison',
                boss_name='교대 없는 문지기 드랄', depth='지상', about='교대할 사람을 기다리다 여기 남은 보초가 있다. 계단 앞 룬에는 오래 불이 들어오지 않았다.',
                buildings=[dict(id='top', name='옥탑', h=1.0, style='parapet', floor='ancient', ash=0.24),
                           dict(id='stair', name='계단', h=1.0, style='parapet', floor='slab', ash=0.3)],
                floors=[dict(style='altar', at=list(q(0, 0)), r=13.8, ash=0.2)], areas=k.A, blocks=k.X, landmarks=[], markers=k.M, zones=zones, props=k.P)
