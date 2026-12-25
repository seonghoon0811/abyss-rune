"""길섶에 깔리는 낮은 조각을 구역마다 다르게 섞는다(12-24, 기획서 29 「한 가지가 셋에 하나를 넘지 않게」).

새 땅은 낮은 조각과 턱돌이 한 가지뿐이라 한 구역 물건의 절반이 같은 모델이었다. 자리·크기·막힘은 그대로 두고 모델만 바꾼다(모델 = tools/assets/low_kit.py).
구역마다 넷에서 여섯을 고르고, 많이 나와야 하는 것을 여러 번 적는다. 무엇을 고르는지는 그 구역이 겪은 일을 따른다.

    python3 tools/maps/low_mix.py [지도…]      지어 둔 지도 파일의 조각만 다시 섞기"""
import collections
import glob
import json
import os
import sys

from shapely.geometry import Point
from shapely.ops import unary_union

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'data', 'maps')

# 갈래(조각마다 줄인 이름) → 모델
C = dict(o='cn_rubble', s='lw_c_scree', f='lw_c_fins', d='lw_c_drift', l='lw_c_links', t='lw_c_thorn', c='lw_c_cut')
H = dict(o='hm_slab', p='hm_shard', t='lw_h_tiles', s='lw_h_steps', d='lw_h_drift', r='lw_h_rail', a='lw_h_awning', f='lw_h_planter')
G = dict(o='gl_low', b='lw_g_beams', c='lw_g_chimney', s='lw_g_silt', r='lw_g_balcony', d='lw_g_drip')
M = dict(o='cg_low', p='lw_m_plates', r='lw_m_rods', s='lw_m_slag', c='lw_m_cable', k='lw_m_casing')
I = dict(o='cg_low', d='lw_i_drift', b='lw_i_burst', f='lw_i_floe', c='lw_m_cable')
E = dict(o='ec_husks', g='lw_e_gnaw', c='lw_e_comb', l='lw_e_legs', s='lw_e_silt')
B = dict(o='crate', w='lw_b_wickbox', d='lw_b_drum', s='lw_b_shields')
A = dict(o='crate', s='lw_a_stool', d='lw_a_dishes', b='lw_a_bricks')
W = dict(o='barrel', y='lw_w_yoke', n='lw_w_net', v='lw_w_valve')
T = dict(o='tb_coffin', c='lw_t_cracked', s='lw_t_shroud', t='lw_t_tools')

# 지도 앞머리 → [(바꿀 모델들, 갈래, 기본 섞기, 구역마다 섞기)]
KERB_C, KERB_H, KERB_G, KERB_M = (dict(o='curb_stones', e='lw_c_edge', p='lw_c_pegs'), dict(o='curb_stones', k='lw_h_kerb', b='lw_h_bollards'),
                                 dict(o='curb_stones', r='lw_g_ridge', p='lw_g_planks'), dict(o='cb_alloy', t='lw_m_track', f='lw_m_feed'))
PLAN = {
    'chain_': [(('cn_rubble',), C, 'osfdlt', dict(w_mouth='stfcdo', w_line='lscolf', w_vein='cfoscd', w_pipe='solfcs', w_mine='csocfd', w_hut='tsdoct', w_market='lcstod', w_tower='flsotc', w_red='dfdstd', w_keep='clsfoc', w_gate='lcfsol')),
               (('curb_stones',), KERB_C, 'epo', dict(w_mouth='peop', w_line='eep', w_hut='pop', w_market='epe', w_red='pop', w_gate='eeo'))],
    'hama_': [(('hm_slab', 'hm_shard'), H, 'otspdra', dict(k_gate='sotprf', k_rest='daofpt', k_tw1='tspord', k_ration='afdspo', k_camp='adopts', k_school='ftospd', k_store='sdatpo', k_slope='rtopsd', k_spire='tprsot', k_tw3='tdposr',
                k_dig='dopsdt', k_well='sfodpr', k_street='rsatfo', k_glass='ptdrpo', k_fold='afsdot', k_hanui='fastpo', k_back='dsoatf', k_shore='dprods', k_leave='srodta', k_tw2='tosrdp')),
              (('curb_stones',), KERB_H, 'kbo', dict(k_street='bkb', k_gate='kkb', k_slope='kob', k_dig='oko', k_shore='kok'))],
    'glim_': [(('gl_low',), G, 'obcsrd', dict(g_lift='dsbord', g_dark='sdoscd', g_town='crbocr', g_shrine='brcsob', g_road='bsordc', g_mush='sdsobd', g_fort='rcbocs', g_fallen='crborc', g_aque='dsodsb')),
              (('curb_stones',), KERB_G, 'rpo', dict(g_town='rrp', g_mush='ppo', g_dark='pro', g_fort='rop'))],
    'cog_': [(('cg_low',), M, 'oprsck', dict(j_camp='crpock', j_line='rocprk', j_lift='cpcorc', j_foundry='srsopk', j_quiet='pkocsp', j_chain='crockp', j_tomb='pskocp')),
             (('curb_stones',), KERB_M, 'tfo', dict(j_line='ttf', j_lift='fto', j_cold='fof', j_quiet='oft'))],
    'foundry_01': [(('cg_low',), M, 'skropk', {})],
    'cistern_01': [(('cg_low',), I, 'dfobcf', {})],
    'rift_04': [(('ec_husks',), E, 'gcols', {})],
    'fort_01': [(('crate',), B, 'owods', {})],
    'aqueduct_01': [(('barrel',), W, 'yonv', {})],
    'rift_03': [(('crate',), A, 'bosdb', {})],
    'tomb_01': [(('tb_coffin',), T, 'ocsots', {})],
}
PLAN['cog_'][0][3]['j_cold'] = None                                      # 얼어붙은 층은 저수조의 조각을 쓴다(아래)
WIDTH = {'lw_a': .95, 'lw_b': 1.0}                                        # 궤짝(0.9m)과 바탕 크기가 달라 너비를 새로 적는 것


# 들판의 건초·자루·이랑(g1.3.761): 구역 이름이 말하는 사정에 맞춰 나눈다. 구역에 없는 갈래(지하 도시의 건초, 소금 못의 곡식 자루)는 원래 것(o)을 아예 쓰지 않는다
HAY = dict(o='hay_rot', s='lw_f_slump', l='lw_f_bales', r='lw_f_rick', n='lw_f_burnt', j='lw_f_jars', g='lw_f_creel', u='lw_f_burst', c='lw_g_compost', k='lw_g_racks', b='lw_g_beams', d='lw_g_silt', w='lw_b_wickbox', q='nm_w_bedding')
SACK = dict(o='sacks', u='lw_f_burst', g='lw_f_creel', j='lw_f_jars', k='lw_f_saltcake')
ROWS = dict(o='garden_rows', f='lw_f_furrow', v='lw_f_vines')
FARM = [
    (HAY, {'ash_': 'oslrs', 'glim_': 'bd', 'wood_': 'lqgr', 'chain_': 'jgul', 'hama_': 'glqj'},
     dict(l_barn='nosnl', s_burn='nnsn', w_burn='nns', l_low='rsrs', g_fold='lorls', m_past='lorl', g_salt='rg', w_north='orls', m_farm='sosr', n_field='rosls', g_field='slosr', g_mush='ckc')),
    (SACK, {'ash_': 'ougj', 'wood_': 'ogj', 'chain_': 'oujg', 'glim_': 'jog', 'hama_': 'ogj'},
     dict(g_salt='kkgk', h_queue='gogj', m_gate='gogju', l_barn='uoju', s_burn='uju', l_low='jguj', m_farm='jouj', n_field='ugoj', g_field='jugo')),
    (ROWS, {'ash_': 'ofv', 'under_': 'fvo'}, dict(w_ham='ofovo', z13='o', z11='oov', m_light='of', l_barn='fof', s_burn='ff', w_burn='ff', l_low='vf')),
]
CITY = {'lw_g_beams': 2.4, 'lw_g_silt': 2.4}                               # 건초 자리에 맞춰 줄인 너비
MARKED = ('group', 'after', 'until', 'fire', 'y', 'fill', 'sight', 'sunk', 'glow', 'blaze')


def farm(m, zones):
    n = 0
    for kinds, base, own in FARM:
        usual = next((v for k, v in base.items() if m['id'].startswith(k)), None)
        if not usual:
            continue
        turn = collections.Counter()
        for p in sorted((p for p in m['props'] if (p.get('mix') or p['m']) == kinds['o'] and not any(k in p for k in MARKED)), key=lambda p: (round(p['at'][0] / 9), p['at'][1], p['at'][0])):
            at = Point(p['at'][:2])
            zone = next((z for z, q in zones if q.contains(at)), '')
            mix = own.get(zone, usual)
            k = kinds[mix[(turn[zone] + turn[zone] // len(mix)) % len(mix)]]
            turn[zone] += 1
            if k == kinds['o'] or k == p['m']:
                continue
            p['m'], p['mix'] = k, kinds['o']                               # mix = 갈음하기 전 이름. 다시 돌려도 같은 자리를 찾는다
            p.pop('w', None)
            if k in CITY:
                p['w'] = CITY[k]
            n += 1
    if n:
        print('  들판 살림 %s: %d개를 구역 사정에 맞춰 바꿈' % (m['id'], n))


def put(m):
    import scenery
    areas = {a['id']: scenery.shape(a) for a in m['areas']}
    farm(m, [(z['id'], unary_union([areas[i] for i in z.get('areas', []) if i in areas]).buffer(3)) for z in m['zones']])
    plan = next((v for k, v in PLAN.items() if m['id'].startswith(k)), None)
    if not plan:
        return
    zones = [(z['id'], unary_union([areas[i] for i in z.get('areas', []) if i in areas]).buffer(3)) for z in m['zones']]
    n = 0
    for olds, kinds, base, own in plan:
        frost = kinds is M and any(z == 'j_cold' for z, _ in zones)
        mine = set(olds) | {v for v in kinds.values() if v not in ('crate', 'barrel') or v in olds} | (set(I.values()) if frost else set())
        turn = collections.Counter()
        # 앞에서부터 차례로 돌리면 줄이 보이므로 자리(x+y)로 줄 세운 뒤 구역마다 섞기의 차례를 따라간다
        for p in sorted((p for p in m['props'] if p['m'] in mine and not any(k in p for k in ('group', 'after', 'until', 'fire', 'y', 'fill', 'rim'))), key=lambda p: (round(p['at'][0] / 9), p['at'][1], p['at'][0])):
            at = Point(p['at'][:2])
            zone = next((z for z, q in zones if q.contains(at)), '')
            mix, table = own.get(zone, base), kinds
            if mix is None:
                mix, table = 'dfobcf', I
            k = table[mix[(turn[zone] + turn[zone] // len(mix)) % len(mix)]]
            turn[zone] += 1
            if k == p['m']:
                continue
            if 'crate' in olds:
                p['w'] = .9 if k == 'crate' else next(w for a, w in WIDTH.items() if k.startswith(a))
            if 'barrel' in olds:
                p['w'] = {'barrel': .75, 'lw_w_yoke': 1.25, 'lw_w_net': 1.1, 'lw_w_valve': .85}[k]
            p['m'] = k
            n += 1
    print('  낮은 조각 %s: %d개를 구역에 맞춰 섞음' % (m['id'], n))


def main():
    for i in sys.argv[1:] or sorted(os.path.basename(p)[:-5] for p in glob.glob(os.path.join(OUT, '*.json'))):
        if not any(i.startswith(k) for k in (*PLAN, 'ash_', 'wood_', 'under_')):
            continue
        path = os.path.join(OUT, i + '.json')
        with open(path, encoding='utf-8') as f:
            m = json.load(f)
        put(m)
        with open(path, 'w', encoding='utf-8') as f:
            json.dump(m, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    main()
