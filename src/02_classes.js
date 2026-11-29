/* ================= 직업 ================= */
const CLASSES={
 warrior:{name:'광전사',color:'#e05a3a',w:'axe',hp:200,speed:200,armor:6,ult:'발할라의 격노',ultDesc:'5초간 광폭화 · 피해 +40% · 회전 베기 · 흡혈',desc:'두꺼운 체력과 방어, 받는 피해가 가장 적습니다. 대신 스킬 범위와 둔화·빙결 시간이 짧습니다. 대검·검방패·쌍도끼로 적진 한가운데서 버팁니다.',mod:s=>{s.dmg*=1.1;s.taken*=.92;s.regen+=.5}/* v0.9.60 광전사 특색: 받는 피해 −8%, 재생 +0.5 */},
 ranger:{name:'사냥꾼',color:'#5ad16a',w:'arrow',hp:150,speed:225,armor:3,ult:'신들의 화살비',ultDesc:'3초간 화면 전체에 화살비',desc:'빠른 발과 치명타, 보스에게 가장 강합니다. 화살·광선 같은 앞쪽 공격은 넓고 제어도 길지만, 주변 360° 범위기는 좁습니다. 활·석궁·양손 쇠뇌.',mod:s=>{s.crit+=.1;s.magnet*=1.2}/* v0.9.60 사냥꾼 특색: 획득 반경 +20% */},
 mage:{name:'룬 마법사',color:'#6b9cf0',w:'fire',hp:140,speed:205,armor:2,ult:'라그나로크',ultDesc:'화면 전체를 두 번 불태우고 적을 얼린다 · 보스에겐 약하게',desc:'가장 넓은 범위와 긴 둔화·빙결. 보스 피해는 조금 약하고 체력이 낮아, 체력 위의 마력 보호막(체력의 50% · 방어력 미적용 · 다 깨지면 10초 뒤 재생성)으로 버팁니다. 마법서·마법구·지팡이.',mod:s=>{s.area*=1.2;s.cd*=.9;s.ultg*=1.15}/* v0.9.60 마법사 특색: 궁극기 충전 +15% */}
};

const DASH={warrior:{n:'돌진',cd:1.3,d:'경로의 적을 들이받아 밀쳐내고, 도착 지점에 충격파를 일으킨다'},ranger:{n:'회피 구르기',cd:1,d:'무적 시간이 긴 구르기 · 사방으로 화살 10발 · 1.5초간 이동 속도 +30%'},mage:{n:'순간이동',cd:1.4,d:'바라보는 방향으로 순간이동(벽·장애물도 넘음) · 떠난 자리에 서리 폭발로 적을 얼린다'}};
/* v0.10.43 대시 재사용 대기(사용자 지정): 광전사 1.5초(사거리 짧음) · 사냥꾼 2초(날렵함) · 마법사 2.5초(벽 통과) — balance.json DASH_CD */
for(const k in DASH)if(BALANCE.DASH_CD&&BALANCE.DASH_CD[k])DASH[k].cd=BALANCE.DASH_CD[k];
/* ================= 무기 계열 (장착 무기에 따라 기본 공격·스킬 트리가 바뀐다) ================= */
const WTYPES={
 gsword:{cls:'warrior',n:'대검',bases:['양손 대검','처형자의 대검','룬 클레이모어'],start:'gs_wave',bonus:'공격 범위 +10%',ap:s=>{s.area*=1.1},ba:{k:'melee',n:'대검 베기',d:'느리지만 넓게 베고 3번째마다 강타',cd:1.05,dmg:21,arc:2.5,len:125,kb:220,heavy:3}},
 sns:{cls:'warrior',n:'한손검·방패',bases:['기사의 검과 방패','룬 장검과 방패','수호자의 검과 방패'],start:'sh_throw',bonus:'방어력 +5 · 받는 피해 -10%',ap:s=>{s.armor+=5;s.taken*=.9},ba:{k:'melee',n:'검격',d:'빠른 찌르기 연타',cd:.55,dmg:14,arc:1.5,len:92,kb:110}},
 axe:{cls:'warrior',n:'쌍도끼',bases:['전투 쌍도끼','룬 쌍도끼','망자의 쌍도끼','광전사의 쌍도끼','거인의 쌍도끼'],start:'axe',bonus:'치명타 확률 +4% · 이동 속도 +4%',ap:s=>{s.crit+=.04;s.speed*=1.04},ba:{k:'melee',n:'쌍도끼 난타',d:'양손 도끼로 번갈아 찍어 출혈',cd:.66,dmg:14,arc:1.9,len:100,kb:150,bleed:.45}},
 daxe:{cls:'warrior',n:'양날도끼',bases:['양날 전투도끼','광전사의 양날도끼','거인의 양날도끼'],start:'dx_twin',bonus:'이동 속도 +6%',ap:s=>{s.speed*=1.06},ba:{k:'spin',n:'양날 회전베기',d:'몸을 돌려 주변 전체를 벤다',cd:.95,dmg:16,len:100,kb:160}},
 bow:{cls:'ranger',n:'활',bases:['사냥 활','장궁','룬 활'],start:'multishot',bonus:'치명타 확률 +5%',ap:s=>{s.crit+=.05},ba:{k:'shot',n:'화살 사격',d:'빠른 관통 화살 3발',cd:.5,dmg:27,n:3,pierce:2,spd:720,look:'arrow',spread:.22}},
 xbow:{cls:'ranger',n:'석궁',bases:['경석궁','사냥 석궁','룬 석궁'],start:'xb_bolt',bonus:'치명타 피해 +30%',ap:s=>{s.critMul+=.3},ba:{k:'shot',n:'석궁 볼트',d:'강하게 꿰뚫는 볼트 2발',cd:.7,dmg:44,n:2,pierce:4,spd:950,look:'bolt',spread:0}},
 arb:{cls:'ranger',n:'양손 쇠뇌',bases:['양손 쇠뇌','공성 쇠뇌','거인의 쇠뇌'],start:'ar_barrage',bonus:'공격력 +8%',ap:s=>{s.dmg*=1.08},ba:{k:'shot',n:'쇠뇌 연발',d:'폭발 볼트 3발 동시 발사',cd:1.35,dmg:14,n:3,pierce:1,spd:820,look:'bolt',spread:.18,boom:38}},
 tome:{cls:'mage',n:'마법서',bases:['룬 마법서','금지된 마법서','망자의 서'],start:'bolt',bonus:'재사용 대기 -8%',ap:s=>{s.cd*=.92},ba:{k:'shot',n:'마법 미사일',d:'적을 추적해 작게 터지는 미사일 3발',cd:.6,dmg:10,n:3,pierce:0,boom:22,spd:430,look:'missile',spread:.5,home:1,life:1.6}},
 sphere:{cls:'mage',n:'마법구',bases:['마력 구슬','별빛 마법구','심연의 구'],start:'runes',bonus:'공격 범위 +10%',ap:s=>{s.area*=1.1},ba:{k:'shot',n:'마력탄',d:'느리게 꿰뚫으며 주변에 방전',cd:.85,dmg:19,n:1,pierce:99,spd:260,look:'orb',spread:0,zap:6,zr:70,life:1.6}},
 staff:{cls:'mage',n:'지팡이',bases:['뼈 지팡이','룬 지팡이','고목 지팡이'],start:'fire',bonus:'공격력 +10%',ap:s=>{s.dmg*=1.1},ba:{k:'shot',n:'원소 화살',d:'화염·냉기·번개를 번갈아 쏜다',cd:.78,dmg:32,n:1,pierce:0,spd:560,look:'missile',spread:0,boom:46,elem:1}}
};
const CLS_WT={warrior:['gsword','sns','axe'],ranger:['bow','xbow','arb'],mage:['tome','sphere','staff']};
const curWT=()=>P.gear&&P.gear.weapon&&P.gear.weapon.wt||P.wtype;
