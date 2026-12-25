"""던전·수도원·보루의 구역마다 제 물건 하나(12-24, 기획서 29 「제 물건 규칙」, 시트 06 구역_차림에서 「제 물건 없음」이던 91곳).

들판은 zone_own.py가 맡고, 여기는 벽 있는 곳이다. 모든 꾸밈과 표식이 자리를 잡은 **맨 마지막**에 부른다. 그래서 다시 지어도 다른 물건의 자리가 바뀌지 않는다.
자리는 구역 안쪽 가운데보다 조금 위(카메라에서 먼 쪽)를 먼저 찾는다. 들어서면 보이고, 앞에 선 사람을 가리지 않는다.
빈자리가 없으면 어디에나 있는 부스러기(LITTER)만 치운다. 사람이 지나갈 틈이 끊기면 그 자리는 버린다. 이 물건을 다른 구역에 쓰지 말 것.

    python3 tools/maps/own_room.py [지도…]      지어 둔 지도 파일에 다시 놓기(전체를 새로 짓지 않을 때)"""
import functools
import json
import math
import os
import random
import struct
import sys

from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union

import scenery

HERE = os.path.dirname(os.path.abspath(__file__))
ENV, OUT = os.path.join(HERE, '..', '..', 'assets', 'env'), os.path.join(HERE, '..', '..', 'data', 'maps')

# 지도 → 구역 → 물건(여럿이면 (물건, 수))
OWN = {
    'ash_02': {'m_cart': ('oa_tollpost', 4)},
    'ash_03': {'z12': 'oa_signalmast'},
    'ash_07': dict(s_post='ol_checkbar'),
    'monastery_01': dict(m5='ol_ashoven', m6='ol_readpulpit', m19='ol_burnledger', m0='oa_staves', m2='oa_roundwin', m3='oa_ashbeds', m4='oa_turnbox', m11='oa_herbs', m14='oa_kneelstep', m15='oa_press', m16='oa_waterdivide', m17='oa_chimney'),
    'monastery_02': dict(t1='oa_oilhoist', t2='oa_sight', t3='oa_basketline'),
    'monastery_03': dict(s1='oa_ashsled', s4='oa_sealedstack', s5='oa_namedrum', s6='oa_wellfall'),
    'bulwark_01': dict(b0='ob_causeway', b1='ob_ram', b2='ob_gatewheel', b5='ob_boots', b6='ob_tank', b8='ob_mannequins', b10=('ob_scale', 2), b13='ob_beans'),
    'bulwark_02': dict(u0='ob_weights', u2='ob_turret', u3='ob_dropper', u4='ob_ballista', u6='ob_wallmodel', u7='ob_dial', u9=('ob_cloakrow', 2), u10='ob_chandelier', u11='ob_newel'),
    'bulwark_03': dict(i0='ob_hatch', i1=('ob_manifold', 3), i2='ob_spoil', i3='ob_springbench', i4='ob_bellows', i5='ob_mainspring'),
    'bulwark_top': dict(b1='ob_lastpost'),
    'hanui_hold': dict(h6='oa_drying', h7='oa_measurejar'),
    'dungeon_01': dict(c1='oc_bier', c2='oc_handbells', c3='oc_rollers', c4='oc_lootpit', c5=('oc_family', 3), c6='oc_offering', c7='oc_aqueduct', c8='oc_bellmold', c9='oc_crawlboard', c9s='oc_goingdown'),
    'dungeon_01_f2': dict(d0='oc_waiting', d11='oc_keywall', d12='oc_barricade', d13='oc_gateseat'),
    'dungeon_02': dict(m1='ol_tagboard', m3='oc_drowncart', m8='os_sealprops', m9='os_counterweight'),
    'dungeon_02_f2': dict(n0='os_basketfloor', n5='oc_fallcage', n6='oc_rockdrill'),
    'dungeon_03': dict(v5=('oc_ruleracks', 2)),
    'dungeon_03_f2': dict(h10='oc_stamp', h12='oc_deadboard', h13='oc_cradle', h14='os_apprentice'),
    'rift_01': dict(r1='or_lateshadow', r2='or_firstfire', r3=('or_plugs', 3), r4='or_threeways', r5='or_turnmarks', r7=('or_moored', 4), r8='or_drynotes'),
    'rift_01_f2': dict(s0='or_descent', s10='or_voicejars', s11='or_leanrow', s13='or_thread', s14=('or_gathering', 3), s15='or_lastlight', s16='or_heartshell'),
    'rift_01_f3': dict(t1='oq_lastrope', t2=('oq_handline', 3), t3=('oq_brokenbridge', 2), t4='oq_boots', t5='oq_scraped', t6='oq_lampcluster', t7=('oq_twoshadow', 2), t8='oq_breath'),
    'rift_01_f4': dict(w1='oq_milestone', w2=('oq_stuffedwin', 2), w3='oq_drywell', w4='oq_naildoor', w5='oq_signboard', w6='oq_sharedhearth', w7=('oq_tinline', 3), w8='oq_lonedoor'),
    'rift_02_f3': dict(g1='ox_faultrail', g2=('ox_cutstep', 2), g3='ox_rig', g4='ox_swirl', g5='ox_wrapped', g6=('ox_inverted', 2), g7='ox_sacks', g8='ox_millstone'),
    'rift_02_f4': dict(q1='ox_crushprop', q2=('ox_ribs', 4), q3='ox_plates', q4='ox_gauge', q5='ox_eatencart', q6='ox_husk', q7='ox_bonepit', q8='ox_leanto', q9='ox_clawsill'),
    'rift_03_f4': dict(e17='oy_lightstair', e18=('oy_pricepole', 3), e19='oy_scales', e20='oy_tagwall', e21='oy_tollgate', e22='oy_innbar', e23='oy_lampstack'),
    'rift_04_f4': dict(o17='oz_chewstep', o18='oz_cocoon', o19='oz_cocoonrow', o20=('oz_lungwall', 2), o21='oz_sealcap', o22='oz_waxfall', o23='oz_hideout', o24='oz_burst'),
    'rift_02': dict(c7=('ol_slingseat', 2), c1='or_echoplates', c2='or_tuning', c4='or_lampman', c5=('or_curtain', 2), c6=('or_wordsheets', 3), c8='or_clutch'),
    'rift_02_f2': dict(e9=('ol_scalenest', 2), e0='or_impact', e11='or_bowls', e12='or_muffled', e13='or_captain', e15='or_grownladder', e16='or_scratchpost'),
    'cathedral_01': dict(m1='om_foldstool', m9='om_props'),
    'cathedral_02': dict(t1='ol_clapper', t2='ol_pebbles', t3='om_landing', t4='om_ropewell'),
    'cathedral_03': dict(c1='om_upsteps', c2='om_mirrorlamp', c3='om_footrests', c6='om_bier'),
    'cathedral_04': dict(p1='om_kneel', p2='om_jack'),
    'fort_01': dict(f2='ol_loadgauge', f11='ol_ninetags', f7='ol_turntable', f1='ok_turnstile', f9='ok_shutterlamp', f10='ok_merlon', f12='ok_dutyboard', f13='ok_musterstone'),
    'aqueduct_01': dict(w6='ol_conduitcradle', w1='ok_floodmarks', w2='ok_stilts', w5='ok_floatgauge', w8='ok_mushsled', w10='ok_strainer', w12='ok_bentpipe', w13='ok_moltpipe'),
    'shrine_01': dict(s3=('ol_wickbale', 2), s1='ok_footbath', s2='ok_twolamps', s4='ok_kneestep', s5='ok_nightbell'),
    'shrine_02': dict(h8=('ol_linecell', 3), h1='ok_snuffers', h7='ok_shadowwall', h10='ok_hushpost', h13='ok_solenseat'),
    'foundry_01': dict(y1='ow_pallets', y2='ow_handtest', y12='ow_handrack'),
    'cistern_01': dict(c4='ol_twochairs', c7='ol_coldgauge', c1='ow_ropeice', c2='ow_plugkeys', c9='ow_frozenfall', c10='ow_slidesled', c13='ow_coldthrone'),
    'tomb_01': dict(t14='ol_lidbridge', t2='ow_breadgrave', t3='ow_mushgrave', t4='ow_lidlift', t5='ow_shieldgrave', t9='ow_twinloom', t11='ow_songstone'),
    'rift_03': dict(e1='oe_citygate', e2='oe_laundry', e3='oe_oven', e4='oe_fivewell', e5='oe_seventhseat'),
    'rift_03_f2': dict(e7='oe_abbeywindow', e9='oe_wickbed', e10='oe_longshadow', e11='oe_lonedoor'),
    'rift_03_f3': dict(e14='oe_shutters', e15='oe_threecairns', e15b='oe_turnback', e16='oe_throat'),
    'rift_04': dict(o4='ol_peddler', o1='oh_footprints', o2='oh_wingdrift', o3='oh_gnawed', o5='oh_parting', o6='oh_lightningrod'),
    'rift_04_f2': dict(o8='oh_spearcradle', o9='oh_queenegg', o10='oh_locked', o11='oh_echobowl', o12='oh_feast'),
    'rift_04_f3': dict(o13='oh_combladder', o14='oh_fulgur'),
    'spring_01': dict(v_mouth='os_climbwater', v_fork='os_splitstone', v_veil='os_rootloom', v_moss='os_nest', v_cross='os_waterbridge', v_blind='os_wishjars', v_way='os_waterwheel'),
    # 넓은 땅의 구역은 여러 장에 걸친다: 장마다 한둘씩
    'wood_01': dict(t_glow=('os_glowcomb', 2)), 'wood_03': dict(t_glow=('os_glowcomb', 2)),
    'hama_03': dict(k_store='os_tithe', k_slope=('os_tiltprop', 2)), 'hama_04': dict(k_store='os_tithe', k_slope=('os_tiltprop', 2)), 'hama_06': dict(k_slope=('os_tiltprop', 2)),
    'hama_07': dict(k_back=('os_backlane', 2)), 'hama_08': dict(k_back=('os_backlane', 2)), 'hama_09': dict(k_slope=('os_tiltprop', 2)),
    'glim_01': dict(g_dark=('os_lampcrate', 2)), 'glim_02': dict(g_dark=('os_lampcrate', 2)), 'glim_04': dict(g_shrine=('ol_lampgraves', 5), g_dark=('os_lampcrate', 2)),
    'ash_06': dict(e_post='os_levychest'), 'ash_09': dict(g_salt=('os_saltrake', 2)), 'ash_11': dict(h_fire='os_bigfire', h_watch='os_fallenlens', h_house='os_rosterbed'),
    'under_01': dict(u5='os_canary'),
}
LITTER = {'ab_bed', 'gl_shoes', 'gl_low', 'cg_low', 'ec_husks', 'tb_coffin', 'tb_open', 'cave_rock_b', 'glow_shrooms', 'rubble_a', 'rubble_b', 'crate', 'barrel', 'sacks', 'dirt_heap', 'crypt_candles', 'ab_drift', 'curb_stones', 'log_bench', 'lantern', 'conduit_frag', 'traveler_pack', 'ore_pile', 'stump', 'grass_tuft', 'column_stub', 'broken_column',
          'twist_spike', 'twist_spike_b', 'crystal_cluster_a', 'crystal_cluster_b', 'rf_fin_a', 'rf_fin_b', 'rf_twist_wall', 'rc_crust', 'rc_columns', 'rc_blades', 'mono_hearth', 'mono_b', 'bw_cover_a', 'bw_shield', 'mine_support', 'ember_slab', 'st_ringseat', 'weapon_rack'}
FRONT = 45                                      # 앞이 카메라를 보는 돌림(도)


@functools.lru_cache(None)
def extent(model):
    """모델의 바닥 크기(x 범위, 앞뒤 z 범위). 파일의 꼭짓점 범위를 그대로 읽는다."""
    with open(os.path.join(ENV, model + '.glb'), 'rb') as f:
        f.seek(12)
        d = json.loads(f.read(struct.unpack('<I4s', f.read(8))[0]))
    box = [d['accessors'][p['attributes']['POSITION']] for mesh in d['meshes'] for p in mesh['primitives']]
    return tuple((min(b['min'][k] for b in box), max(b['max'][k] for b in box)) for k in (0, 2))


def foot(model, c, yaw):
    (x0, x1), (z0, z1) = extent(model)
    a = math.radians(yaw)
    ca, sa = math.cos(a), math.sin(a)
    return Polygon([(c[0] + x * ca + z * sa, c[1] - x * sa + z * ca) for x, z in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))])


def litter(p):
    return p['m'] in LITTER or p['m'].startswith('lw_')


def put(m, prop):
    plan = OWN.get(m['id'])
    if not plan:
        return
    mine = {v if isinstance(v, str) else v[0] for v in plan.values()}
    m['props'] = [p for p in m['props'] if p['m'] not in mine]                  # 다시 놓을 때 겹치지 않게
    r = random.Random(m['id'] + ' 제 물건')
    shape = scenery.shape
    areas = {a['id']: shape(a) for a in m['areas']}
    walk = unary_union(list(areas.values())).buffer(.05)
    marks = [(Point(k['at']), 1.6 if k['type'] == 'light' else scenery.KEEP.get(k['type'], 3.0)) for k in m['markers']]
    keep = [Point(p['at']).buffer(2.6) for p in m['props'] if p['m'] == 'npc']
    keep += [Point(v[:2]).buffer(2.2) for q in m.get('bells', {}).get('rooms', []) for v in q['coffins']] + [Point(w['at']).buffer(2.5) for q in m.get('bells', {}).get('rooms', []) for w in q['waves'] if w.get('at')]
    law = m.get('law', {})
    keep += [Point(o['at']).buffer(3.5) for n in ('stones', 'walls') for o in law.get(n, [])] + [LineString(g).buffer(1.2) for g in law.get('grooves', [])] + [Point(p['at']).buffer(1.6) for p in m['props'] if p['m'] == 'mine_rail']
    keep += [Point(l['at']).buffer(l.get('r', 3.0)) for l in m.get('landmarks', []) if l.get('solid', True) and 'at' in l] + [Point(d['at']).buffer(d['w'] + 1.5) for d in m.get('doors', []) if 'at' in d] + [Point(g['at']).buffer(5.0) for g in m.get('gates', []) if 'at' in g]
    keep += [foot(p['m'], p['at'], p.get('yaw', 45)).buffer(.3) for p in m['props'] if p['m'].endswith('_rail')]                   # 짐이 다니는 궤도 위에는 서지 않는다
    keep = unary_union(keep)
    blocks = unary_union([shape(b) for b in m['blocks']])
    zones = {z['id']: z for z in m['zones']}
    for zid, v in plan.items():
        model, n = (v, 1) if isinstance(v, str) else v
        if zid not in zones:
            continue
        zone = unary_union([areas[a] for a in zones[zid]['areas'] if a in areas])
        if m['id'][:4] in ('ash_', 'wood', 'hama', 'glim'):
            zone = zone.buffer(-4)
        x0, y0, x1, y1 = zone.bounds
        mid, span = zone.representative_point() if not zone.contains(zone.centroid) else zone.centroid, math.sqrt(zone.area)
        up = Point(mid.x - span * .13, mid.y - span * .13)                         # 화면 위쪽 = (-x, -y)
        put_at = []
        for clear, near_by in ((False, 1.0), (True, 1.0), (True, .55)):               # 들어서는 자리와 표식 둘레는 비운다(좁은 방에서는 덜)
            shut = unary_union([q.buffer(d * near_by) for q, d in marks] + [Point(m['spawn']).buffer(8.0 * near_by)])
            props = [(p, Point(p['at'])) for p in m['props'] if p['m'] != 'npc' and zone.buffer(5).contains(Point(p['at']))]
            solid = unary_union([q.buffer(max(p.get('r', 0.0), p.get('w', 1.4) * .42, .5)) for p, q in props if not (clear and litter(p))])
            free = walk.intersection(zone.buffer(.3)).difference(blocks).difference(solid).difference(keep).difference(shut)
            near = zone.buffer(9)
            lane = near.intersection(walk).difference(blocks).difference(solid).buffer(-scenery.GAP / 2 * .85)
            parts = scenery._parts(lane)
            step = .9 if span < 70 else 3.0
            spots = [(x0 + i * step, y0 + j * step) for i in range(int((x1 - x0) / step) + 1) for j in range(int((y1 - y0) / step) + 1)]
            r.shuffle(spots)
            spots.sort(key=lambda c: math.dist(c, (up.x, up.y)) if n == 1 else 0)
            for c in spots:
                if len(put_at) >= n:
                    break
                if any(math.dist(c, o) < span / math.sqrt(n) * .75 for o in put_at) or not free.contains(Point(c)):
                    continue
                for turn in (0, -14, 14, 28, -28):
                    f = foot(model, c, FRONT + turn).buffer(.15)
                    if free.contains(f) and scenery._parts(lane.difference(f.buffer(scenery.GAP / 2 * .85))) <= parts:
                        break
                else:
                    continue
                if clear:
                    gone = {id(p) for p, q in props if litter(p) and f.buffer(max(p.get('r', 0.0), .4)).contains(q)}
                    m['props'] = [p for p in m['props'] if id(p) not in gone]
                m['props'].append(prop(model, c, (FRONT + turn) % 360))
                put_at.append(c)
                free, lane = free.difference(f.buffer(.6)), lane.difference(f.buffer(scenery.GAP / 2 * .85))
            if len(put_at) >= n:
                break
        if not put_at:
            raise RuntimeError('%s %s: 제 물건 %s을 놓을 자리가 없다' % (m['id'], zones[zid]['name'], model))
        print('  제 물건 %s %s: %s %d/%d' % (m['id'], zones[zid]['name'], model, len(put_at), n))


def main():
    from build_maps import prop
    for i in sys.argv[1:] or OWN:
        path = os.path.join(OUT, i + '.json')
        with open(path, encoding='utf-8') as f:
            m = json.load(f)
        put(m, prop)
        with open(path, 'w', encoding='utf-8') as f:
            json.dump(m, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    main()
