/* ================= 아이템 ================= */
const SLOTS={weapon:{n:'무기',g:'무기',ic:'sword'},helm:{n:'투구',g:'방어구',ic:'helm'},armor:{n:'갑옷',g:'방어구',ic:'armorI'},gloves:{n:'장갑',g:'방어구',ic:'gloves'},boots:{n:'장화',g:'방어구',ic:'boots'},ring1:{n:'반지 1',g:'장신구',ic:'ring'},ring2:{n:'반지 2',g:'장신구',ic:'ring'},amulet:{n:'목걸이',g:'장신구',ic:'amulet'},bracelet:{n:'팔찌',g:'장신구',ic:'bracelet'},belt:{n:'벨트',g:'장신구',ic:'belt'}};/* v0.10.27 팔찌·벨트 칸 */
const ITYPES={
 weapon:{n:'무기',g:'무기',slots:['weapon'],main:['dmg'],bases:['룬 도끼','뼈 지팡이','사냥 활','망자의 검','전쟁 망치'],ic:'sword'},
 helm:{n:'투구',g:'방어구',slots:['helm'],main:['hp'],bases:['쇠 투구','뿔 투구','서클릿'],ic:'helm'},
 armor:{n:'갑옷',g:'방어구',slots:['armor'],main:['armor'],bases:['사슬 갑옷','가죽 흉갑','판금 갑옷'],ic:'armorI'},
 gloves:{n:'장갑',g:'방어구',slots:['gloves'],main:['crit','cd'],bases:['가죽 장갑','강철 건틀릿'],ic:'gloves'},
 boots:{n:'장화',g:'방어구',slots:['boots'],main:['speed'],bases:['가죽 장화','전투 장화'],ic:'boots'},
 ring:{n:'반지',g:'장신구',slots:['ring1','ring2'],main:['crit','leech','critd'],bases:['반지','인장 반지'],ic:'ring'},
 amulet:{n:'목걸이',g:'장신구',slots:['amulet'],main:['xp','ultg','cd'],bases:['부적','목걸이'],ic:'amulet'},
 bracelet:{n:'팔찌',g:'장신구',slots:['bracelet'],main:['dmg','area','critd'],bases:['팔찌','손목 고리'],ic:'bracelet'},
 belt:{n:'벨트',g:'장신구',slots:['belt'],main:['hp','regen','armor'],bases:['허리띠','가죽 벨트'],ic:'belt'}
};
/* 장비 등급 8단계: 추가 옵션 줄 수(최소~최대)·주 능력치 배율·특수 옵션 수 */
const RARITY=[{name:'일반',col:'#c8c8c8',n:[1,1],m:1,u:0},{name:'고급',col:'#5ad16a',n:[1,2],m:1.2,u:0},{name:'희귀',col:'#4a8cff',n:[1,2],m:1.45,u:0},{name:'영웅',col:'#b466ff',n:[2,3],m:1.75,u:0},
 {name:'전설',col:'#ff9a2e',n:[2,3],m:2.1,u:1},{name:'신화',col:'#ff4a5a',n:[3,3],m:2.5,u:1},{name:'고대',col:'#3ee8d0',n:[3,3],m:3,u:1},{name:'어센틱',col:'#ffe34d',n:[3,3],m:3.6,u:2}];
const RN=RARITY.length,TOPR=RN-1;/* v0.9.42 등급 배율 완화: 1~4.5 → 1~3.6 (캐릭터 기본: 광전사 체력 180·방어 5·속도 200, 사냥꾼 체력 130, 마법사 체력 120·방어 1) */
/* 등급별 장비 이름(부위·무기 계열마다 8단계) */
const TIER_NAMES={
 helm:['천 두건','가죽 모자','쇠 투구','뿔 달린 투구','망자의 왕관','용골 투구','고대 왕의 관','심연 군주의 왕관'],
 armor:['누더기 옷','가죽 흉갑','사슬 갑옷','판금 흉갑','피의 갑주','용비늘 갑옷','고대 수호자의 갑주','심연 군주의 갑주'],
 gloves:['천 장갑','가죽 장갑','쇠 장갑','가시 건틀릿','망자의 손아귀','용발톱 건틀릿','고대 거인의 손','심연 군주의 손'],
 boots:['헌 신발','가죽 장화','징 박힌 장화','전투 장화','그림자 장화','용가죽 장화','고대 순례자의 장화','심연 군주의 걸음'],
 ring:['구리 반지','은 반지','금 반지','룬 반지','피의 인장','용의 눈 반지','고대 왕의 인장','심연의 고리'],
 bracelet:['노끈 팔찌','가죽 팔찌','청동 팔찌','룬 팔찌','망자의 족쇄','용뼈 팔찌','고대 전사의 팔찌','심연의 사슬'],
 belt:['밧줄 허리띠','가죽 벨트','징 박힌 벨트','전사의 허리띠','피의 허리띠','용가죽 벨트','고대 거인의 허리띠','심연 군주의 허리띠'],
 amulet:['나무 부적','뼈 부적','은 목걸이','룬 목걸이','망자의 성물','용의 심장','고대 신의 눈','심연의 심장'],
 gsword:['녹슨 대검','양손 대검','처형자의 대검','룬 클레이모어','피의 처형검','용살 대검','고대 거인의 대검','종말의 대검'],
 sns:['낡은 검과 나무 방패','기사의 검과 방패','룬 장검과 방패','성기사의 검과 방패','망자 수호자의 검과 방패','용기사의 검과 방패','고대 성전의 검과 방패','심연 수호자의 검과 방패'],
 axe:['녹슨 손도끼','전투 도끼','룬 도끼','광전사의 도끼','망자의 도끼','용뼈 도끼','고대 전쟁신의 도끼','심연 사냥꾼의 도끼'],
 daxe:['낡은 양날도끼','양날 전투도끼','광전사의 양날도끼','거인의 양날도끼','피의 양날도끼','용날개 양날도끼','고대 왕의 양날도끼','심연 학살자의 양날도끼'],
 bow:['짧은 활','사냥 활','장궁','룬 활','망자의 활','용힘줄 활','고대 숲의 활','심연 사냥의 활'],
 xbow:['낡은 석궁','경석궁','사냥 석궁','룬 석궁','망자의 석궁','용골 석궁','고대 사수의 석궁','심연 처형자의 석궁'],
 arb:['낡은 쇠뇌','양손 쇠뇌','공성 쇠뇌','룬 공성 쇠뇌','망자의 쇠뇌','용포 쇠뇌','고대 요새의 쇠뇌','심연 파괴자의 쇠뇌'],
 tome:['낡은 책','룬 마법서','금지된 마법서','망자의 서','피의 사본','용언 사본','고대 현자의 서','심연의 경전'],
 sphere:['유리 구슬','마력 구슬','별빛 마법구','폭풍의 구','망자의 구','용의 눈','고대 별의 핵','심연의 구'],
 staff:['나무 지팡이','뼈 지팡이','룬 지팡이','고목 지팡이','망자의 지팡이','용뼈 지팡이','고대 대마법사의 지팡이','심연 군주의 지팡이']};
const codexKey=it=>(it.type==='weapon'?it.wt:it.type)+'|'+it.rar;
function codexAdd(it){if(!it)return;meta.codex=meta.codex||{};const k=codexKey(it);if(!meta.codex[k]){meta.codex[k]=1;saveMeta();if(S&&state==='play')toast(`도감 등록 · <b style="color:${RARITY[it.rar].col}">${esc(it.base||it.name)}</b>`);}}
/* 진행도(막·스테이지)에 따른 최대 등급 */
function tierCap(){const g=gsIdx();return g<=10?1:g<=30?2:g<=60?3:g<=90?4:g<=130?5:g<=170?6:7;}
const AFFIX={
 dmg:{pre:'잔혹한',base:8,t:v=>`공격력 +${v}%`,roll:il=>ri(4,8)+il*2,ap:(s,v)=>{s.dmg*=1+v/100}},
 hp:{pre:'건장한',base:18,t:v=>`최대 체력 +${v}`,roll:il=>ri(8,16)+il*6,ap:(s,v)=>{s.maxHp+=v}},
 armor:{pre:'단단한',base:4,t:v=>`방어력 +${v}`,roll:il=>ri(2,4)+il,ap:(s,v)=>{s.armor+=v}},
 speed:{pre:'질풍의',base:5,t:v=>`이동 속도 +${v}%`,roll:()=>ri(3,7),ap:(s,v)=>{s.speed*=1+v/100}},
 cd:{pre:'신속한',base:5,t:v=>`재사용 대기 -${v}%`,roll:il=>ri(3,5)+Math.floor(il/2),ap:(s,v)=>{s.cd*=1-v/100}},
 crit:{pre:'날카로운',base:4,t:v=>`치명타 확률 +${v}%`,roll:il=>ri(2,5)+Math.floor(il/2),ap:(s,v)=>{s.crit+=v/100}},
 critd:{pre:'잔인한',base:15,t:v=>`치명타 피해 +${v}%`,roll:il=>ri(10,20)+il*3,ap:(s,v)=>{s.critMul+=v/100}},
 area:{pre:'광대한',base:7,t:v=>`공격 범위 +${v}%`,roll:il=>ri(4,8)+il,ap:(s,v)=>{s.area*=1+v/100}},
 leech:{pre:'흡혈의',base:5,t:v=>`흡혈 +${(v/30).toFixed(2)}%`,roll:()=>ri(3,6),ap:(s,v)=>{s.lifesteal+=v/3000}},
 regen:{pre:'재생의',base:10,t:v=>`초당 체력 재생 +${(v/10).toFixed(1)}`,roll:il=>ri(5,12)+il*4,ap:(s,v)=>{s.regen+=v/10}},
 magnet:{pre:'탐욕의',base:20,t:v=>`획득 반경 +${v}%`,roll:()=>ri(10,25),ap:(s,v)=>{s.magnet*=1+v/100}},
 xp:{pre:'현명한',base:6,t:v=>`경험치 +${v}%`,roll:()=>ri(4,9),ap:(s,v)=>{s.xp*=1+v/100}},
 ultg:{pre:'영웅의',base:8,t:v=>`궁극기 충전 +${v}%`,roll:()=>ri(5,12),ap:(s,v)=>{s.ultg*=1+v/100}},
 proj:{only:1,base:.33,t:v=>`모든 투사체 +${v}`,roll:()=>1,ap:(s,v)=>{s.proj+=v}},
 boom:{only:1,base:2,t:v=>`처치 시 ${v}% 확률로 폭발`,roll:()=>12,ap:(s,v)=>{s.boom+=v/100}}
};
const AF_POOL=Object.keys(AFFIX).filter(k=>!AFFIX[k].only);
/* v0.10.26 아이템마다 이름: 일반·고급 = 주 옵션 접두어 + 기본 이름(예: 단단한 가죽 흉갑) / 희귀·영웅 = '○○의 (부위 명사)'(예: 황혼의 발자국) / 전설 이상 = 북유럽 신화 인물의 (부위 명사)(예: 스카디의 걸음). 기본 이름은 설명 줄 괄호에 그대로 */
const NM_NOUN={helm:['왕관','투구','가면','관','면갑'],armor:['갑주','흉갑','외투','수의','비늘'],gloves:['손아귀','건틀릿','손','발톱','손길'],boots:['걸음','발자국','장화','행군','도약'],ring:['인장','고리','맹세','눈','서약'],amulet:['성물','심장','부적','눈물','속삭임'],bracelet:['팔찌','고리','족쇄','사슬'],belt:['허리띠','띠','결속','사슬띠'],
 gsword:['대검','처형검','클레이모어','참수검'],sns:['검과 방패','수호검','성채'],axe:['쌍도끼','도끼날','분노'],bow:['활','장궁','시위'],xbow:['석궁','볼트 사수','심판'],arb:['쇠뇌','포대','공성추'],tome:['마법서','고서','금서'],sphere:['마법구','수정구','별'],staff:['지팡이','룬 지팡이','홀']};
const NM_MID=['피','폭풍','망자','서리','재앙','황혼','잿빛','심연','달빛','칼날','저주','핏빛','부서진 왕','울부짖는 늑대','검은 태양','잊힌 신','무덤','까마귀','독사','불꽃','얼음 송곳','천둥','굶주림','침묵','잿더미','썩은 왕관'];
const NM_HERO=['발키리','스카디','티르','헤임달','프레이야','우르드','미미르','브륀힐드','지크프리트','시그문드','베이다르','발리','비다르','이둔','난나','울르','토르','오딘','펜리르','요르문간드','수르트','헬','로키','니드호그'];
function itemName(type,rar,wt,base,af){const N=NM_NOUN[type==='weapon'?wt:type]||NM_NOUN[type]||['유물'];
 if(rar<=1){const pre=(AFFIX[af[0].id]||{}).pre;return pre?pre+' '+base:base;}
 if(rar<=3)return pick(NM_MID)+'의 '+pick(N);
 return pick(NM_HERO)+'의 '+pick(N);}
const RARE_A=['피의','폭풍','망자','서리','재앙','황혼','잿빛'],RARE_B=['손아귀','수호','속삭임','송곳니','왕관','맹세','울음'];
const UNIQUES=[{name:'발키리의 맹세',u:{id:'proj',v:1}},{name:'오딘의 시선',u:{id:'ultg',v:40}},{name:'펜리르의 송곳니',u:{id:'leech',v:18}},{name:'헬의 손톱',u:{id:'critd',v:60}},{name:'이그드라실의 가지',u:{id:'regen',v:30}},{name:'라그나로크의 잔불',u:{id:'boom',v:12}},{name:'토르의 허리띠',u:{id:'dmg',v:30}}];
const BAG=100;/* v0.9.76 가방 48→100칸 */const _BAG0=48,SALV=[1,2,3,5,9,16,30,60];

