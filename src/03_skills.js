/* ================= 스킬 (공용 · 무기 계열 · 진화 · 융합) ================= */
const LV=(o,n)=>Array.from({length:n},(_,i)=>{const r={};for(const k in o)r[k]=Array.isArray(o[k])?o[k][i]:o[k];return r;});
const WEAPONS={};
const SKMAX=8;
/* 5단계로 적어 둔 수치를 8단계로 늘린다(1단계=기존 1단계, 8단계=기존 5단계) — 만렙까지 더 오래 걸리게 */
const LV8=o=>Array.from({length:SKMAX},(_,i)=>{const r={};for(const k in o){const a=o[k];if(!Array.isArray(a)){r[k]=a;continue;}const p=i*(a.length-1)/(SKMAX-1),lo=Math.floor(p),hi=Math.min(a.length-1,lo+1),f=p-lo,v=a[lo]+(a[hi]-a[lo])*f;r[k]=a.every(Number.isInteger)?Math.floor(v+1e-9):Math.round(v*1000)/1000;}return r;});
const SKL={dmg:['피해량','%'],n:['개수','+'],cd:['재사용 대기','-%'],rad:['범위','%'],aoe:['범위','%'],len:['사거리','%'],range:['사거리','%'],r:['범위','%'],size:['크기','%'],pierce:['관통','+'],chain:['연쇄','+'],dur:['지속시간','%'],pdur:['지속시간','%'],pool:['장판 피해','%'],dps:['초당 피해','%'],slow:['둔화','%'],freeze:['빙결','%'],heal:['회복','%'],bleed:['출혈','%'],hits:['타수','+'],max:['최대 수','+'],rate:['발사 간격','-%'],arc:['휘두르기 폭','%'],boom:['폭발','%'],mult:['배율','%'],sides:['방향','+'],heads:['머리','+'],w:['폭','%'],path:['돌진 피해','%'],zap:['방전','%'],kb:['밀쳐내기','%']};
function lvDesc(lv,i){if(i===0)return null;const a=lv[i-1],b=lv[i],out=[];for(const k in SKL){if(typeof a[k]!=='number'||a[k]===b[k])continue;const [nm,m]=SKL[k];
  if(m==='+')out.push(`${nm} +${b[k]-a[k]}`);else if(m==='-%'){if(a[k]>0)out.push(`${nm} -${Math.round((1-b[k]/a[k])*100)}%`);}else if(a[k]>0)out.push(`${nm} +${Math.round((b[k]/a[k]-1)*100)}%`);else out.push(`${nm} 추가`);}
 return out.length?out.slice(0,3).join(' · '):'강화';}
function defW(id,name,col,type,o,desc,x={}){const lv=x.tier?LV(o,1):LV8(o),d=x.tier?desc:lv.map((_,i)=>i===0?desc[0]:lvDesc(lv,i));WEAPONS[id]={id,name,col,type,desc:d,icon:x.icon||(ICON[id]?id:'soul'),tier:x.tier||'base',from:x.from,req:x.req,max:x.tier?1:SKMAX,lv};}
defW('axe','회전 도끼','#e8dcc4','orbit',{n:[2,2,3,3,4],dmg:[12,12,16,16,22],rad:[46,54,54,62,66],size:24,spin:4.2,hitcd:.3,kb:130},['도끼 2개가 몸 주위를 돌며 벤다','회전 반경 증가','도끼 +1 · 피해량 증가','회전 반경 증가','도끼 +1 · 피해량 대폭 증가']);
defW('runes','수호 룬','#c9a0ff','orbit',{n:[3,3,4,4,5],dmg:[8,10,10,13,16],rad:[110,118,118,128,138],size:14,spin:1.7,hitcd:.5,kb:90},['멀리서 천천히 도는 룬 3개','피해량 증가','룬 +1','피해량·반경 증가','룬 +1 · 피해량 증가']);
defW('arrow','관통 화살','#9be38a','shot',{mode:'aim',cd:[.8,.72,.72,.62,.52],n:[1,1,2,2,3],dmg:[14,16,16,20,24],pierce:[1,2,2,3,4],spd:600,size:5,look:'arrow',spread:.13,life:1.2},['가장 가까운 적에게 관통 화살','관통 +1 · 재사용 단축','화살 +1','관통 +1 · 피해량 증가','화살 +1 · 재사용 단축']);
defW('dagger','투척 단검','#d8d8e0','shot',{mode:'move',cd:[.5,.45,.4,.35,.3],n:[1,2,2,3,3],dmg:[7,7,9,9,12],pierce:[0,0,1,1,1],spd:720,size:5,look:'dagger',spread:.08,life:.9},['이동 방향으로 단검 연속 투척','단검 +1','관통 +1 · 피해량 증가','단검 +1','피해량 증가 · 재사용 단축']);
defW('spear','뼈 창','#f0e6c8','shot',{mode:'aim',cd:[2.2,2,1.9,1.7,1.5],n:[1,1,1,2,2],dmg:[24,30,36,40,52],pierce:99,spd:380,size:9,look:'spear',spread:.2,life:2},['모든 적을 꿰뚫는 거대한 창','피해량 증가','피해량 증가','창 +1','피해량 대폭 증가']);
defW('fire','화염구','#ff8a3a','bomb',{cd:[1.5,1.4,1.3,1.2,1.05],n:[1,1,1,2,2],dmg:[18,24,26,30,42],aoe:[52,54,66,68,84],spd:340,spread:.35},['적에 닿으면 폭발하는 화염구','피해량 증가','폭발 범위 증가','화염구 +1','피해량·범위 대폭 증가']);
defW('flask','독 플라스크','#8fe04a','bomb',{lob:1,cd:[2.4,2.2,2,1.9,1.7],n:[1,1,2,2,3],dmg:[6,7,8,9,12],aoe:[50,55,55,62,70],pool:[10,13,15,18,24],pdur:[2.5,3,3,3.5,4],spd:300,spread:0},['적 위치에 던져 독 웅덩이 생성','웅덩이 피해 증가','플라스크 +1','지속시간·피해 증가','플라스크 +1 · 범위 증가']);
defW('bolt','연쇄 번개','#bfe0ff','chain',{cd:[1.3,1.25,1.2,1.1,.9],dmg:[14,15,19,22,26],chain:[2,3,3,5,7],boom:0},['적 사이를 튀는 번개','연쇄 +1','피해량 증가','연쇄 +2','연쇄 +2 · 재사용 단축']);
defW('smite','천벌','#fff3a0','strike',{cd:[2,1.9,1.8,1.6,1.4],n:[2,3,3,4,5],dmg:[22,24,30,34,42],aoe:[34,34,40,40,48],delay:0,look:'smite'},['하늘의 번개가 무작위 적을 내리친다','번개 +1','피해량·범위 증가','번개 +1','번개 +1 · 피해량 증가']);
defW('nova','서리 고리','#8fd8ff','nova',{cd:[3,3,3,2.4,2.1],dmg:[8,8,12,12,18],rad:[105,125,125,130,165],slow:1.6,kb:170,freeze:0},['주변에 냉기를 터뜨려 피해·둔화','범위 증가','피해량 증가','재사용 단축','범위·피해량 대폭 증가']);
defW('quake','대지 강타','#c8a070','nova',{cd:[4,3.8,3.5,3.2,2.8],dmg:[26,30,36,42,55],rad:[140,150,165,175,200],slow:0,kb:340,freeze:0},['땅을 내리쳐 주변 적을 크게 밀쳐낸다','피해량 증가','범위 증가','재사용 단축','범위·피해량 대폭 증가']);
defW('meteor','유성 낙하','#ffb35a','strike',{cd:[2.2,2.1,2,1.8,1.6],n:[1,2,2,3,4],dmg:[30,32,42,46,64],aoe:[58,58,60,72,76],delay:.65,look:'meteor'},['적이 있는 곳에 유성 낙하','유성 +1','피해량 증가','유성 +1 · 범위 증가','유성 +1 · 피해량 대폭 증가']);
defW('aura','화염 오라','#ff6a3a','aura',{rad:[70,80,90,100,115],dmg:[4,5,6,7,9],tick:.5,slow:0},['주변 적을 계속 불태우는 오라','범위 증가','피해량 증가','범위 증가','범위·피해량 증가']);
defW('chakram','차크람','#ffd24a','boomer',{cd:[1.6,1.5,1.4,1.3,1.1],n:[1,1,2,2,3],dmg:[14,16,18,22,26],range:[220,240,260,280,300],size:12,spd:440},['날아갔다 돌아오는 원반','피해량 증가','원반 +1','사거리·피해량 증가','원반 +1']);
defW('whip','피의 채찍','#e0483a','whip',{cd:[1.1,1,.9,.8,.7],sides:[1,1,2,2,2],arc:[1.9,2.1,2.1,2.3,2.6],dmg:[22,28,32,38,48],len:[160,170,180,195,215],bleed:[.3,.3,.4,.4,.5],heal:[.3,.4,.5,.6,.8]},['가장 가까운 적 쪽으로 넓게 후려치고 출혈을 남긴다 · 적중마다 체력 흡수','피해량 증가 · 범위 확대','반대편도 동시에 후려침','피해량·사거리 증가','범위·피해량·출혈 대폭 증가'])
defW('wolves','망령 늑대','#9fd6ff','summon',{n:[1,2,2,3,4],dmg:[10,10,14,14,18],spd:270,size:11,hitcd:.5},['적을 쫓아 무는 늑대 영혼 소환','늑대 +1','피해량 증가','늑대 +1','늑대 +1 · 피해량 증가']);
defW('tornado','회오리','#cfe8e0','tornado',{cd:[4,3.6,3.3,3,2.6],n:[1,1,2,2,3],dmg:[6,7,8,9,11],dur:[3,3.5,3.5,4,4.5],size:[30,32,34,36,42],spd:130,pull:0},['떠돌며 적을 갈아버리는 회오리','지속시간 증가','회오리 +1','지속·크기 증가','회오리 +1']);
defW('shards','서리 파편','#a8e0ff','shot',{mode:'radial',cd:[2,1.8,1.7,1.5,1.3],n:[8,10,12,14,16],dmg:[8,9,10,12,14],pierce:[0,0,1,1,2],spd:420,size:5,look:'shard',slow:1,life:.9},['사방으로 얼음 파편을 흩뿌린다','파편 +2','관통 +1','파편 +2 · 피해량 증가','파편 +2 · 관통 +1']);
const E=(id,from,req,name,col,type,o,d)=>defW(id,name,col,type,o,[d],{tier:'evo',from,req,icon:from});
E('axe_x','axe','might','피의 회오리 도끼','#ff5a5a','orbit',{n:6,dmg:30,rad:82,size:32,spin:5,hitcd:.25,kb:180,heal:.6},'도끼 6개 · 적중 시 체력 회복');
E('runes_x','runes','armor','신성 룬 방벽','#e8c0ff','orbit',{n:8,dmg:24,rad:150,size:20,spin:2.3,hitcd:.35,kb:220},'룬 8개가 거대한 방벽을 이룬다');
E('arrow_x','arrow','swift','폭풍 화살','#c8ff9a','shot',{mode:'aim',cd:.42,n:5,dmg:28,pierce:99,spd:820,size:6,look:'arrow',spread:.1,dirs:3,life:1.3},'세 방향으로 무한 관통 화살');
E('dagger_x','dagger','greed','천 개의 칼날','#ffffff','shot',{mode:'move',cd:.12,n:3,dmg:12,pierce:2,spd:800,size:5,look:'dagger',spread:.12,life:1},'끊임없이 쏟아지는 칼날');
E('spear_x','spear','critd','궁니르','#ffe9a0','shot',{mode:'aim',cd:1.1,n:3,dmg:80,pierce:99,spd:520,size:13,look:'spear',spread:.25,boom:46,life:2},'꿰뚫으며 폭발하는 신의 창');
E('fire_x','fire','reach','지옥불','#ff5020','bomb',{cd:.9,n:3,dmg:55,aoe:110,spd:380,spread:.4,pool:20,pdur:2.5},'거대한 폭발과 불타는 대지');
E('flask_x','flask','regen','역병의 성배','#b0ff60','bomb',{lob:1,cd:1.4,n:4,dmg:14,aoe:90,pool:34,pdur:5,spd:320,spread:0},'광역 역병 웅덩이 4개');
E('bolt_x','bolt','haste','뇌신의 심판','#e0f0ff','chain',{cd:.6,dmg:34,chain:14,boom:34},'14회 연쇄하며 폭발하는 번개');
E('smite_x','smite','fury','신들의 분노','#fff8c0','strike',{cd:1,n:8,dmg:55,aoe:60,delay:0,look:'smite'},'번개 8줄기가 동시에 내리친다');
E('nova_x','nova','vigor','절대 영도','#d0f4ff','nova',{cd:1.8,dmg:30,rad:210,slow:2,kb:200,freeze:1.4},'광역 냉기로 적을 완전히 얼린다');
E('quake_x','quake','armor','세계수의 분노','#e0b070','nova',{cd:2.2,dmg:90,rad:260,slow:1,kb:500,freeze:0},'화면을 뒤흔드는 대지 붕괴');
E('meteor_x','meteor','wisdom','운석 폭풍','#ffcf80','strike',{cd:1.1,n:7,dmg:80,aoe:95,delay:.55,look:'meteor'},'거대 운석 7개가 쏟아진다');
E('aura_x','aura','leech','태양의 심장','#ffb040','aura',{rad:170,dmg:16,tick:.4,slow:.6},'거대한 태양 오라 · 적 둔화');
E('chakram_x','chakram','split','폭풍의 원반','#fff080','boomer',{cd:.8,n:5,dmg:34,range:340,size:16,spd:520},'원반 5개가 폭풍처럼 회전');
E('whip_x','whip','vigor','피의 낫','#ff2a4a','whip',{cd:.55,sides:2,arc:3.2,dmg:70,len:260,bleed:.7,heal:1.5},'거의 전방위를 베는 거대한 낫 · 강한 출혈 · 적중 시 회복')
E('wolves_x','wolves','ultc','펜리르의 무리','#d0f0ff','summon',{n:6,dmg:30,spd:340,size:16,hitcd:.35},'거대한 늑대 6마리');
E('tornado_x','tornado','haste','신의 폭풍','#e8fff8','tornado',{cd:2,n:4,dmg:16,dur:6,size:60,spd:150,pull:120},'적을 빨아들이는 거대 회오리');
E('shards_x','shards','reach','빙하 폭발','#c8f0ff','shot',{mode:'radial',cd:.9,n:24,dmg:20,pierce:3,spd:480,size:7,look:'shard',slow:2,life:1},'얼음 파편 24개 · 강한 둔화');
const F=(id,from,name,col,type,o,d)=>defW(id,name,col,type,o,[d],{tier:'fusion',from,icon:from[0]});
F('plasma',['fire','bolt'],'플라즈마 폭풍','#d080ff','chain',{cd:.7,dmg:42,chain:9,boom:64},'연쇄마다 플라즈마 대폭발');
F('frostblade',['axe','nova'],'서리 칼날 폭풍','#a0e8ff','orbit',{n:6,dmg:28,rad:96,size:30,spin:5.2,hitcd:.25,kb:150,slow:1.5},'얼음 도끼 6개 · 적중 시 둔화');
F('starfall',['arrow','meteor'],'별똥 화살비','#a0c8ff','strike',{cd:1,n:12,dmg:44,aoe:52,delay:.35,look:'star'},'별빛 화살 12발이 쏟아진다');
F('bladestorm',['dagger','tornado'],'칼날 폭풍','#f0f0ff','tornado',{cd:1.8,n:4,dmg:18,dur:5,size:54,spd:170,pull:60},'칼날이 휘도는 회오리 4개');
F('judgement',['spear','smite'],'심판의 창','#fff0a0','strike',{cd:1.1,n:6,dmg:75,aoe:56,delay:0,look:'smite'},'하늘에서 빛의 창 6개 투하');
F('plague',['flask','aura'],'역병 군주','#90f060','aura',{rad:160,dmg:15,tick:.35,slow:.5},'거대한 역병 오라');
F('reaper',['chakram','whip'],'사신의 낫','#ff5070','boomer',{cd:.9,n:4,dmg:44,range:330,size:22,spd:480},'거대한 낫 4개가 날아갔다 돌아온다');
F('valhalla',['wolves','runes'],'발할라의 전사들','#ffe080','summon',{n:6,dmg:28,spd:330,size:15,hitcd:.35},'영혼 전사 6명 소환');
F('glacier',['quake','shards'],'빙하 붕괴','#c0f0ff','nova',{cd:2.2,dmg:60,rad:230,slow:2,kb:300,freeze:1.2},'얼어붙는 대지 붕괴');
const C=(id,cls,name,col,type,o,desc)=>{defW(id,name,col,type,o,desc);WEAPONS[id].cls=cls;};
const CE=(id,from,req,name,col,type,o,d)=>{E(id,from,req,name,col,type,o,d);WEAPONS[id].cls=WEAPONS[from].cls;WEAPONS[id].icon=from;};
C('whirl','warrior','휠윈드','#ff5a3a','whirl',{cd:[5,4.6,4.2,3.8,3.2],dur:[2,2.2,2.5,2.8,3.2],dmg:[7,8,9,11,13],rad:[80,86,94,104,120],tick:.2},['주기적으로 회전하며 주변을 갈아버린다 · 회전 중 이동 속도 +15%','지속시간·범위 증가','피해량 증가','재사용 단축','범위·피해량 대폭 증가']);
C('slam','warrior','분쇄 강타','#e0a060','strike',{cd:[3,2.8,2.6,2.4,2],n:[1,1,1,2,2],dmg:[40,48,58,64,80],aoe:[80,86,96,100,115],delay:0,kb:380,look:'slam'},['적이 몰린 곳을 내려찍어 크게 밀쳐낸다','피해량 증가','범위·피해량 증가','강타 +1','피해량·범위 대폭 증가']);
C('warcry','warrior','전쟁 함성','#ffcf40','nova',{cd:[7,6.5,6,5.5,5],dmg:[10,12,14,16,20],rad:[150,160,170,180,200],slow:0,kb:300,freeze:[.6,.7,.8,.9,1.1],buff:[.2,.25,.3,.35,.45],bdur:4},['함성으로 주변 적을 기절시키고 4초간 공격력 +20%','공격력 버프 +25%','범위 증가 · 버프 +30%','기절 증가 · 버프 +35%','범위·기절 증가 · 버프 +45%']);
C('axethrow','warrior','투척 도끼','#d0d4dc','boomer',{cd:[1.5,1.4,1.3,1.2,1],n:[2,2,3,3,4],dmg:[16,19,22,26,32],range:[240,250,265,280,300],size:14,spd:460,look:'axe'},['도끼 2개를 던졌다 회수한다','피해량 증가','도끼 +1','사거리·피해량 증가','도끼 +1 · 재사용 단축']);
C('fissure','warrior','대지 가르기','#ff7a30','fissure',{cd:[2.6,2.4,2.2,2,1.7],n:[6,7,8,9,11],dmg:[22,25,30,34,42],aoe:[38,40,44,46,52],gap:38},['적 방향으로 땅을 갈라 연속 폭발','균열 길이 증가','피해량 증가','길이·범위 증가','균열 대폭 연장 · 피해량 증가']);
C('rain','ranger','애로우 레인','#c8ff9a','strike',{cd:[3,2.8,2.6,2.3,2],n:[10,12,14,16,20],dmg:[10,11,13,15,18],aoe:[34,34,36,38,40],delay:.35,spreadR:[80,90,100,110,130],look:'arrowrain'},['적 무리 위로 화살비를 쏟아붓는다','화살 +2','화살 +2 · 범위 확대','화살 +2 · 재사용 단축','화살 +4 · 범위 대폭 확대']);
C('multishot','ranger','멀티샷','#b8f07a','shot',{mode:'aim',cd:[1.2,1.1,1,.9,.8],n:[5,5,7,7,9],dmg:[10,12,12,15,18],pierce:[0,1,1,2,2],spd:640,size:5,look:'arrow',spread:.14,life:1},['부채꼴로 화살 5발 동시 발사','관통 +1 · 피해량 증가','화살 +2','관통 +1 · 피해량 증가','화살 +2 · 재사용 단축']);
C('trap','ranger','폭발 덫','#ffb040','trap',{cd:[1.8,1.6,1.5,1.3,1.1],max:[4,5,5,6,7],dmg:[36,42,50,60,74],aoe:[66,70,76,80,92],dur:12},['주변에 밟으면 터지는 덫 설치','덫 최대 +1 · 피해량 증가','피해량·범위 증가','덫 최대 +1','덫 최대 +1 · 피해량 대폭 증가']);
C('falcon','ranger','사냥매','#ffd080','summon',{n:[1,1,2,2,3],dmg:[12,14,16,20,26],spd:380,size:10,hitcd:.4},['적을 낚아채는 사냥매 소환','피해량 증가','사냥매 +1','피해량 증가','사냥매 +1 · 피해량 증가']);
C('snipe','ranger','저격','#ffffff','shot',{mode:'strong',cd:[2.5,2.3,2.1,1.9,1.6],n:1,dmg:[60,75,90,110,140],pierce:99,spd:1300,size:6,look:'snipe',spread:0,life:.8},['가장 강한 적(보스·정예 우선)을 관통 저격','피해량 증가','피해량 증가 · 재사용 단축','피해량 증가','피해량 대폭 증가']);
C('blizzard','mage','블리자드','#a8e0ff','field',{cd:[4,3.7,3.4,3.1,2.7],r:[80,90,100,110,125],dps:[10,12,15,18,24],dur:[3,3.5,4,4.5,5],slow:1,pull:0,look:'blizzard'},['적 무리 위에 눈보라를 일으켜 피해·둔화','범위·지속 증가','피해량 증가','범위·지속 증가','눈보라 대폭 강화']);
C('orb','mage','아케인 오브','#d090ff','shot',{mode:'aim',cd:[2.2,2,1.8,1.6,1.4],n:[1,1,1,2,2],dmg:[8,9,10,12,14],pierce:99,spd:140,size:12,look:'orb',spread:.5,life:3.2,zap:[8,9,11,13,16],zr:95},['천천히 나아가며 주변에 번개를 튀기는 구체','방전 피해 증가','방전 피해 증가 · 재사용 단축','구체 +1','방전 대폭 강화']);
C('hydra','mage','히드라','#ff7040','turret',{cd:[5,4.6,4.2,3.9,3.5],max:[1,1,2,2,3],dur:[7,8,8,9,10],dmg:[10,12,14,17,22],rate:.6,aoe:30,heads:1},['화염을 뿜는 히드라 소환','지속시간·피해량 증가','히드라 +1','지속·피해량 증가','히드라 +1 · 피해량 증가']);
C('beam','mage','냉기 광선','#9fe8ff','beam',{len:[260,280,300,330,380],w:26,dmg:[4,5,6,7,9],tick:.12,slow:.5},['가장 가까운 적을 향해 꿰뚫는 냉기 광선을 지속 발사','사거리·피해량 증가','피해량 증가','사거리·피해량 증가','사거리·피해량 대폭 증가']);
C('singularity','mage','중력 특이점','#b080ff','field',{cd:[6,5.5,5,4.6,4],r:[100,105,110,120,135],dps:[8,10,12,14,18],dur:[2.5,2.8,3,3.3,3.6],slow:0,pull:[140,150,160,170,190],look:'singularity'},['적을 한 점으로 빨아들이는 중력장','흡인력·피해량 증가','범위·지속 증가','흡인력·피해량 증가','중력장 대폭 강화']);
CE('whirl_x','whirl','leech','피의 소용돌이','#ff2a2a','whirl',{cd:3,dur:4,dmg:18,rad:150,tick:.18,pull:80,heal:.4},'더 크고 길게 회전 · 적을 끌어당기고 적중 시 회복');
CE('slam_x','slam','armor','지진의 망치','#ffb060','strike',{cd:1.8,n:3,dmg:120,aoe:140,delay:0,kb:520,look:'slam'},'거대한 강타 3회 · 화면이 흔들린다');
CE('warcry_x','warcry','vigor','발할라의 포효','#ffe080','nova',{cd:4.5,dmg:30,rad:260,slow:0,kb:420,freeze:1.4,buff:.6,bdur:5},'광역 기절 · 5초간 공격력 +60%');
CE('axethrow_x','axethrow','might','토르의 망치','#a0d0ff','boomer',{cd:.8,n:5,dmg:46,range:340,size:20,spd:520,look:'hammer',boom:50},'번개 망치 5개 · 적중 시 폭발');
CE('fissure_x','fissure','reach','라그나로크의 균열','#ff4010','fissure',{cd:1.4,n:16,dmg:60,aoe:64,gap:40,pool:22},'용암이 남는 거대 균열');
CE('rain_x','rain','haste','신들의 폭우','#e0ffb0','strike',{cd:1.6,n:34,dmg:22,aoe:42,delay:.3,spreadR:170,look:'arrowrain'},'화살 34발의 폭우');
CE('multishot_x','multishot','split','천 갈래 화살','#d8ff9a','shot',{mode:'aim',cd:.6,n:15,dmg:22,pierce:3,spd:700,size:5,look:'arrow',spread:.1,life:1.1},'화살 15발 부채꼴 연사');
CE('trap_x','trap','greed','연쇄 폭발 덫','#ffd060','trap',{cd:1,max:10,dmg:90,aoe:110,dur:15,cluster:3},'덫 10개 · 폭발이 연쇄된다');
CE('falcon_x','falcon','swift','폭풍 독수리','#fff0b0','summon',{n:5,dmg:40,spd:460,size:14,hitcd:.3},'거대 독수리 5마리');
CE('snipe_x','snipe','critd','사신의 저격','#ffe0e0','shot',{mode:'strong',cd:1,n:2,dmg:300,pierce:99,spd:1500,size:8,look:'snipe',spread:.05,boom:60,life:.9},'2연속 관통 저격 · 착탄 폭발');
CE('blizzard_x','blizzard','wisdom','영원한 겨울','#e0f8ff','field',{cd:2.5,r:190,dps:40,dur:6,slow:2,pull:0,look:'blizzard'},'거대한 눈보라 · 강한 둔화');
CE('orb_x','orb','haste','비전 폭풍','#e8b0ff','shot',{mode:'aim',cd:1.2,n:3,dmg:20,pierce:99,spd:160,size:16,look:'orb',spread:.6,life:4,zap:30,zr:140},'구체 3개가 폭풍처럼 방전');
CE('hydra_x','hydra','fury','삼두 히드라','#ff5020','turret',{cd:3,max:3,dur:12,dmg:30,rate:.35,aoe:50,heads:3},'머리 셋 달린 히드라 3마리');
CE('beam_x','beam','reach','절대영도 광선','#e0ffff','beam',{len:520,w:46,dmg:16,tick:.1,slow:1.5,freeze:.3},'굵고 긴 광선 · 적을 얼린다');
CE('singularity_x','singularity','ultc','사건의 지평선','#c090ff','field',{cd:3.5,r:200,dps:34,dur:4,slow:0,pull:260,look:'singularity'},'화면 절반을 집어삼키는 중력장');
/* 기존 스킬의 계열 배치 */
const WT_OF={slam:'gsword',fissure:'gsword',warcry:'sns',axethrow:'axe',axe:'axe',whirl:'daxe',quake:'daxe',arrow:'bow',multishot:'bow',rain:'bow',falcon:'bow',trap:'xbow',snipe:'arb',hydra:'tome',bolt:'tome',orb:'sphere',singularity:'sphere',runes:'sphere',meteor:'sphere',blizzard:'staff',beam:'staff',fire:'staff',shards:'staff',aura:'staff'};
for(const id in WT_OF){const w=WEAPONS[id];w.wt=WT_OF[id];w.cls=WTYPES[w.wt].cls;for(const x of Object.values(WEAPONS))if(x.tier==='evo'&&x.from===id){x.wt=w.wt;x.cls=w.cls;}}
const TW=(id,wt,name,col,type,o,desc,icon)=>{defW(id,name,col,type,o,desc,{icon:icon&&ICON[icon]?icon:undefined});WEAPONS[id].wt=wt;WEAPONS[id].cls=WTYPES[wt].cls;};
const TE=(id,from,req,name,col,type,o,d)=>{E(id,from,req,name,col,type,o,d);const f=WEAPONS[from];Object.assign(WEAPONS[id],{wt:f.wt,cls:f.cls,icon:f.icon});};
/* 대검 */
TW('gs_cleave','gsword','대회전 베기','#ff7a4a','whip',{cd:[1.8,1.7,1.6,1.45,1.3],sides:1,arc:[3.4,3.6,3.8,4,4.4],dmg:[30,36,42,50,64],len:[150,160,170,185,205],bleed:[.1,.1,.15,.15,.2],heal:0},['대검을 크게 휘둘러 전방을 넓게 벤다','피해량 증가','범위 증가','피해량·범위 증가','재사용 단축 · 피해량 대폭 증가'],'cleave');
TE('gs_cleave_x','gs_cleave','armor','파멸의 일격','#ffb070','whip',{cd:1,sides:2,arc:3.5,dmg:110,len:250,bleed:.3,heal:0},'앞뒤를 동시에 쪼개는 거대한 일격');
TW('gs_wave','gsword','검기 방출','#ffd0a0','shot',{mode:'aim',cd:[1.4,1.3,1.2,1.1,.95],n:[1,1,2,2,3],dmg:[22,26,30,36,44],pierce:99,spd:520,size:[16,17,18,20,22],look:'wave',spread:.3,life:.9},['꿰뚫는 초승달 검기를 날린다','피해량 증가','검기 +1','크기·피해량 증가','검기 +1 · 재사용 단축'],'wave');
TE('gs_wave_x','gs_wave','might','천공의 검기','#fff0c0','shot',{mode:'aim',cd:.7,n:3,dmg:70,pierce:99,spd:640,size:30,look:'wave',spread:.25,dirs:2,life:1.1},'앞뒤로 거대한 검기 6줄기');
TW('gs_leap','gsword','도약 내려찍기','#ff9050','leap',{cd:[6,5.5,5,4.6,4],dmg:[55,65,78,92,115],aoe:[110,115,125,135,150],kb:420},['적 무리 한가운데에 망령 대검을 내리꽂는다','피해량 증가','범위·피해량 증가','재사용 단축','피해량·범위 대폭 증가'],'leap');
TE('gs_leap_x','gs_leap','vigor','라그나 도약','#ffc080','leap',{cd:3.2,dmg:170,aoe:200,kb:600,fis:1},'대검이 꽂힌 자리에서 사방으로 균열이 퍼진다');
/* 한손검·방패 */
TW('sh_throw','sns','방패 투척','#c8d8ff','boomer',{cd:[1.6,1.5,1.4,1.3,1.1],n:[1,1,2,2,3],dmg:[20,24,28,32,40],range:[230,240,260,280,300],size:16,spd:480,look:'shield'},['방패를 던져 적을 튕기고 되돌아온다','피해량 증가','방패 +1','사거리·피해량 증가','방패 +1 · 재사용 단축'],'shieldi');
TE('sh_throw_x','sh_throw','armor','수호자의 방패','#e0f0ff','boomer',{cd:.8,n:5,dmg:55,range:330,size:22,spd:540,look:'shield',boom:60},'방패 5개 · 적중 시 신성 폭발');
TW('sh_holy','sns','신성한 일격','#ffe890','strike',{cd:[2.4,2.2,2,1.8,1.5],n:[2,2,3,3,4],dmg:[26,32,36,42,52],aoe:[44,46,50,54,60],delay:0,look:'smite'},['하늘의 빛이 적을 내리친다','피해량 증가','빛줄기 +1','범위·피해량 증가','빛줄기 +1 · 재사용 단축'],'holy');
TE('sh_holy_x','sh_holy','fury','천상의 심판','#fff8d0','strike',{cd:.9,n:8,dmg:80,aoe:70,delay:0,look:'smite'},'빛의 기둥 8개가 동시에 떨어진다');
TW('sh_aura','sns','수호 오라','#9fc0ff','aura',{rad:[80,90,100,110,125],dmg:[4,5,6,7,9],tick:.5,slow:.3,guard:[.06,.08,.1,.12,.15]},['주변 적에게 피해 · 받는 피해 -6%','범위 증가 · 받는 피해 -8%','피해량 증가 · -10%','범위 증가 · -12%','범위·피해량 증가 · -15%'],'sns');
TE('sh_aura_x','sh_aura','regen','성역','#d0e0ff','aura',{rad:180,dmg:16,tick:.4,slow:.8,guard:.25},'거대한 성역 · 받는 피해 -25% · 적 둔화');
TW('sh_bash','sns','방패 강타','#a0b4e0','nova',{cd:[3.4,3.2,3,2.7,2.4],dmg:[18,22,26,30,38],rad:[90,95,105,115,130],slow:.5,kb:360,freeze:[.5,.55,.6,.7,.8]},['방패로 주변을 강타해 밀쳐내고 기절시킨다','피해량 증가','범위 증가','기절·피해량 증가','범위 대폭 증가'],'bash');
TE('sh_bash_x','sh_bash','vigor','철벽의 충격','#c0d4ff','nova',{cd:1.8,dmg:60,rad:200,slow:1,kb:520,freeze:1.2},'광역 기절 충격파');
/* 도끼 */
TW('ax_rend','axe','찢어발기기','#ff4a3a','whip',{cd:[1.2,1.1,1,.9,.8],sides:1,arc:[1.6,1.7,1.8,1.9,2.1],dmg:[18,22,26,30,38],len:[120,125,130,140,150],bleed:[.6,.7,.8,.9,1.1],heal:[.2,.25,.3,.35,.4]},['도끼로 찢어 강한 출혈을 남긴다','출혈 증가','피해량 증가','출혈·범위 증가','피해량·출혈 대폭 증가'],'rend');
TE('ax_rend_x','ax_rend','leech','피의 축제','#ff2030','whip',{cd:.5,sides:2,arc:2.4,dmg:60,len:190,bleed:1.6,heal:.6},'양방향 난도질 · 극심한 출혈');
TW('ax_frenzy','axe','광란','#ff8a3a','nova',{cd:[8,7.5,7,6.5,6],dmg:[8,10,12,14,18],rad:[90,95,100,110,120],slow:0,kb:150,freeze:0,buff:[.25,.3,.35,.4,.5],bdur:5},['광란에 빠져 5초간 공격력 +25%','버프 +30%','버프 +35%','버프 +40%','버프 +50% · 재사용 단축'],'frenzy');
TE('ax_frenzy_x','ax_frenzy','might','베르세르크','#ffb050','nova',{cd:5,dmg:30,rad:160,slow:0,kb:300,freeze:0,buff:.8,bdur:6},'6초간 공격력 +80%');
TW('ax_storm','axe','도끼 폭풍','#e0d0c0','tornado',{cd:[4,3.7,3.4,3.1,2.7],n:[1,1,2,2,3],dmg:[8,9,11,12,15],dur:[3,3.5,3.5,4,4.5],size:[34,36,38,40,46],spd:150,pull:0},['도끼가 휘도는 회오리를 날린다','지속시간 증가','회오리 +1','크기·피해량 증가','회오리 +1'],'tornado');
TE('ax_storm_x','ax_storm','haste','미친 칼바람','#fff0e0','tornado',{cd:1.8,n:4,dmg:22,dur:6,size:62,spd:170,pull:110},'적을 빨아들이는 도끼 폭풍 4개');
/* 양날도끼 */
TW('dx_twin','daxe','쌍날 회전','#ff6a4a','orbit',{n:[2,2,3,3,4],dmg:[14,16,18,22,28],rad:[60,64,68,72,78],size:22,spin:6,hitcd:.25,kb:120},['양날 도끼 2개가 빠르게 회전','피해량 증가','도끼 +1','반경·피해량 증가','도끼 +1 · 피해량 증가'],'twin');
TE('dx_twin_x','dx_twin','might','칼날 폭풍','#ff9070','orbit',{n:6,dmg:38,rad:96,size:30,spin:7,hitcd:.2,kb:160},'도끼 6개가 폭풍처럼 회전');
TW('dx_reap','daxe','처형','#ff3050','strike',{cd:[3,2.8,2.6,2.3,2],n:1,dmg:[90,110,130,155,190],aoe:[50,52,56,60,66],delay:0,look:'slam',kb:200,strong:1},['가장 강한 적(보스·정예 우선)을 처형하듯 내려찍는다','피해량 증가','피해량 증가','재사용 단축','피해량 대폭 증가'],'reap');
TE('dx_reap_x','dx_reap','critd','단두대','#ff6080','strike',{cd:1.3,n:2,dmg:380,aoe:80,delay:0,look:'slam',kb:300,strong:1},'강한 적 둘을 연속 처형');
TW('dx_blood','daxe','피의 갈망','#c02030','aura',{rad:[75,85,95,105,120],dmg:[6,7,9,10,13],tick:.4,slow:0},['주변 적을 계속 베어내는 피의 기운','범위 증가','피해량 증가','범위 증가','범위·피해량 증가'],'blood');
TE('dx_blood_x','dx_blood','leech','핏빛 폭풍','#ff2040','aura',{rad:175,dmg:22,tick:.3,slow:.4},'거대한 피의 폭풍');
/* 활 */
TW('bw_phoenix','bow','불사조 화살','#ff9040','shot',{mode:'aim',cd:[2.2,2,1.8,1.6,1.4],n:1,dmg:[40,48,56,66,82],pierce:99,spd:560,size:[10,10,12,12,14],look:'missile',spread:0,boom:[50,54,60,66,76],life:1.2},['꿰뚫으며 폭발하는 불사조 화살','피해량 증가','폭발 범위 증가','피해량 증가','폭발·피해량 대폭 증가'],'fire');
TE('bw_phoenix_x','bw_phoenix','fury','불사조 강림','#ffc060','shot',{mode:'aim',cd:.9,n:3,dmg:110,pierce:99,spd:620,size:16,look:'missile',spread:.25,boom:100,life:1.3},'불사조 3마리가 폭발하며 관통');
/* 석궁 */
TW('xb_bolt','xbow','폭발 볼트','#ffb060','shot',{mode:'aim',cd:[1.2,1.1,1,.9,.8],n:[2,2,3,3,4],dmg:[26,30,34,40,48],pierce:0,spd:900,size:6,look:'bolt',spread:.15,boom:[46,50,54,60,70],life:1},['적중 시 폭발하는 볼트 2발','폭발 범위 증가','볼트 +1','피해량 증가','볼트 +1 · 재사용 단축'],'xbow');
TE('xb_bolt_x','xb_bolt','split','화염 폭격 볼트','#ffd080','shot',{mode:'aim',cd:.5,n:5,dmg:60,pierce:1,spd:1000,size:7,look:'bolt',spread:.12,boom:90,life:1},'볼트 5발 · 거대 폭발');
TW('xb_turret','xbow','자동 석궁 포탑','#d0c090','turret',{cd:[5,4.6,4.2,3.9,3.5],max:[1,1,2,2,3],dur:[8,9,9,10,11],dmg:[12,14,16,19,24],rate:.4,aoe:0,heads:1,shot:1},['볼트를 연사하는 포탑 설치','지속시간·피해량 증가','포탑 +1','지속·피해량 증가','포탑 +1 · 피해량 증가'],'turret');
TE('xb_turret_x','xb_turret','haste','공성 포대','#fff0b0','turret',{cd:3,max:3,dur:14,dmg:34,rate:.22,aoe:0,heads:3,shot:1},'볼트 3연발 포탑 3기');
TW('xb_net','xbow','그물 사격','#c0e0a0','shot',{mode:'aim',cd:[2.4,2.2,2,1.8,1.6],n:[1,1,2,2,3],dmg:[10,12,14,16,20],pierce:99,spd:420,size:[18,20,22,24,28],look:'net',spread:.4,slow:[1.5,1.8,2,2.3,2.8],life:1},['넓은 그물을 쏘아 적을 크게 둔화','둔화 증가','그물 +1','크기·둔화 증가','그물 +1'],'net');
TE('xb_net_x','xb_net','reach','가시 그물','#e0ffc0','shot',{mode:'radial',cd:1.6,n:8,dmg:30,pierce:99,spd:440,size:30,look:'net',slow:3,life:1.1},'사방으로 가시 그물 8개');
TW('xb_shock','xbow','전격 볼트','#a0d8ff','chain',{cd:[1.6,1.5,1.4,1.3,1.1],dmg:[18,20,24,28,34],chain:[3,4,4,6,7],boom:0},['적 사이를 튀는 전격 볼트','연쇄 +1','피해량 증가','연쇄 +2','연쇄 +1 · 재사용 단축'],'bolt');
TE('xb_shock_x','xb_shock','haste','뇌전 쇠살','#e0f4ff','chain',{cd:.7,dmg:44,chain:12,boom:40},'12회 연쇄하며 폭발하는 볼트');
/* 양손 쇠뇌 */
TW('ar_barrage','arb','일제 사격','#e8d8a0','shot',{mode:'aim',cd:[1.6,1.5,1.4,1.3,1.1],n:[4,5,6,7,9],dmg:[11,12,13,15,18],pierce:[0,0,1,1,1],spd:760,size:5,look:'bolt',spread:.08,life:1},['쇠뇌로 볼트를 좁게 일제 발사','볼트 +1','볼트 +1 · 관통 +1','볼트 +1','볼트 +2 · 피해량 증가'],'arb');
TE('ar_barrage_x','ar_barrage','swift','탄막 폭풍','#fff0c0','shot',{mode:'aim',cd:.55,n:12,dmg:26,pierce:2,spd:820,size:5,look:'bolt',spread:.07,dirs:2,life:1.1},'앞뒤로 볼트 24발 탄막');
TW('ar_cluster','arb','집속탄','#ffa050','bomb',{lob:1,cd:[2.4,2.2,2,1.8,1.6],n:[2,2,3,3,4],dmg:[20,24,26,30,36],aoe:[56,58,62,66,74],pool:0,pdur:0,spd:420,spread:0},['적 무리에 터지는 집속탄 투척','피해량 증가','집속탄 +1','범위·피해량 증가','집속탄 +1'],'mortar');
TE('ar_cluster_x','ar_cluster','greed','융단 폭격','#ffc070','bomb',{lob:1,cd:1.2,n:7,dmg:50,aoe:100,pool:18,pdur:2.5,spd:460,spread:0},'집속탄 7발 · 불타는 대지');
TW('ar_ballista','arb','발리스타','#d8c8a0','shot',{mode:'aim',cd:[2.6,2.4,2.2,2,1.7],n:[1,1,1,2,2],dmg:[50,60,72,80,100],pierce:99,spd:520,size:[11,11,12,13,14],look:'spear',spread:.2,life:2},['모든 적을 꿰뚫는 거대 볼트','피해량 증가','피해량·크기 증가','볼트 +1','피해량 대폭 증가'],'spear');
TE('ar_ballista_x','ar_ballista','critd','공성 발리스타','#fff0d0','shot',{mode:'aim',cd:1.2,n:3,dmg:160,pierce:99,spd:620,size:16,look:'spear',spread:.22,boom:56,life:2},'폭발하는 거대 볼트 3발');
TW('ar_mortar','arb','박격 사격','#ff8040','strike',{cd:[3,2.8,2.6,2.3,2],n:[3,4,4,5,6],dmg:[30,34,40,46,56],aoe:[60,62,66,70,78],delay:.7,look:'meteor'},['적 위치에 포탄을 쏘아 올려 폭격','포탄 +1','피해량 증가','포탄 +1 · 범위 증가','포탄 +1 · 피해량 증가'],'mortar');
TE('ar_mortar_x','ar_mortar','wisdom','포격 지원','#ffb070','strike',{cd:1.4,n:10,dmg:80,aoe:96,delay:.55,look:'meteor'},'포탄 10발 집중 포격');
/* 마법서 */
TW('tm_missile','tome','매직 미사일','#c0a0ff','shot',{mode:'aim',cd:[1.1,1,.95,.85,.75],n:[3,3,4,5,6],dmg:[9,11,12,13,15],pierce:0,spd:420,size:7,look:'missile',spread:.6,life:1.8,home:1},['적을 추적하는 마법 미사일 3발','피해량 증가','미사일 +1','미사일 +1','미사일 +1 · 재사용 단축'],'missile');
TE('tm_missile_x','tm_missile','split','비전 탄막','#e0c8ff','shot',{mode:'aim',cd:.5,n:8,dmg:22,pierce:1,spd:480,size:8,look:'missile',spread:.8,life:2,home:1},'추적 미사일 8발 연사');
TW('tm_curse','tome','저주의 낙인','#a050c0','field',{cd:[4,3.7,3.4,3.1,2.7],r:[90,95,105,115,130],dps:[12,14,17,20,26],dur:[3,3.5,4,4.5,5],slow:.8,pull:0,look:'curse'},['적 무리에 저주를 내려 지속 피해·둔화','지속시간 증가','피해량 증가','범위·지속 증가','저주 대폭 강화'],'curse');
TE('tm_curse_x','tm_curse','ultc','파멸의 낙인','#d070ff','field',{cd:2.4,r:180,dps:46,dur:6,slow:1.5,pull:40,look:'curse'},'거대한 파멸의 저주');
TW('tm_skull','tome','해골 소환','#e0d8c0','summon',{n:[1,2,2,3,4],dmg:[12,12,16,16,22],spd:240,size:12,hitcd:.5,look:'skel'},['싸우는 해골 병사 소환','해골 +1','피해량 증가','해골 +1','해골 +1 · 피해량 증가'],'skull');
TE('tm_skull_x','tm_skull','vigor','망자의 군단','#fff0d8','summon',{n:7,dmg:32,spd:300,size:15,hitcd:.35,look:'skel'},'해골 전사 7명 소환');
TW('tm_plague','tome','역병 구름','#90e060','field',{cd:[5,4.6,4.2,3.8,3.3],r:[110,120,130,140,160],dps:[8,10,12,14,18],dur:[4,4.5,5,5.5,6],slow:.3,pull:0,look:'plague'},['넓은 역병 구름이 적을 서서히 녹인다','범위 증가','피해량 증가','범위·지속 증가','역병 대폭 강화'],'plague');
TE('tm_plague_x','tm_plague','regen','죽음의 안개','#b0ff70','field',{cd:2.6,r:230,dps:34,dur:7,slow:.6,pull:0,look:'plague'},'화면을 뒤덮는 죽음의 안개');
/* 마법구 */
TW('sp_nova','sphere','비전 폭발','#c080ff','nova',{cd:[2.6,2.4,2.2,2,1.7],dmg:[16,20,24,28,36],rad:[110,120,130,140,160],slow:.5,kb:200,freeze:0},['주변에 비전 에너지를 폭발시킨다','피해량 증가','범위 증가','재사용 단축','범위·피해량 대폭 증가'],'nova2');
TE('sp_nova_x','sp_nova','reach','초신성','#f0c0ff','nova',{cd:1.4,dmg:70,rad:240,slow:1,kb:320,freeze:.4},'화면을 덮는 초신성 폭발');
TW('sp_prism','sphere','프리즘 광선','#ff90e0','beam',{len:[240,260,280,310,350],w:20,dmg:[4,5,6,7,9],tick:.12,slow:0},['가장 가까운 적에게 무지개 광선을 지속 발사','사거리·피해량 증가','피해량 증가','사거리·피해량 증가','사거리·피해량 대폭 증가'],'prism');
TE('sp_prism_x','sp_prism','wisdom','분광 폭풍','#ffd0f0','beam',{len:480,w:40,dmg:15,tick:.1,slow:.5},'굵고 긴 분광 광선');
/* 지팡이 */
TW('st_storm','staff','번개 폭풍','#a0c8ff','strike',{cd:[2.4,2.2,2,1.8,1.5],n:[3,4,4,5,6],dmg:[20,22,26,30,36],aoe:[40,40,44,46,50],delay:0,look:'smite'},['적 무리에 번개를 연속으로 떨어뜨린다','번개 +1','피해량 증가','번개 +1','번개 +1 · 재사용 단축'],'storm');
TE('st_storm_x','st_storm','haste','천둥의 왕','#e0f0ff','strike',{cd:.8,n:9,dmg:60,aoe:64,delay:0,look:'smite'},'번개 9줄기 동시 낙뢰');
/* ===== v0.7 신규 계열 스킬 (디아블로2·4, PoE2, 로스트아크, 라스트 에포크, Halls of Torment 등 참고) ===== */
TW('gs_cross','gsword','십자 참격','#ffb080','cross',{cd:[1.6,1.5,1.4,1.3,1.1],dmg:[26,30,36,42,54],len:[170,180,190,205,225],w:[14,15,16,18,20],bleed:.2},['대검으로 X자를 그어 두 줄을 동시에 벤다','피해량 증가','길이 증가','피해량·폭 증가','재사용 단축 · 피해량 대폭 증가'],'cleave');
TE('gs_cross_x','gs_cross','critd','천붕 십자참','#fff0d0','cross',{cd:.8,dmg:110,len:300,w:26,bleed:.5},'거대한 X자 참격 · 깊은 출혈');
TW('gs_charge','gsword','돌격 베기','#ff8a60','leap',{cd:[5,4.6,4.2,3.8,3.3],dmg:[30,36,42,50,62],aoe:[80,85,90,95,105],kb:260,path:[30,36,42,50,62]},['망령 기사가 적 무리를 뚫고 돌진하며 경로의 적을 날려버린다','피해량 증가','범위 증가','재사용 단축','피해량 대폭 증가'],'leap');
TE('gs_charge_x','gs_charge','swift','폭주 기관차','#ffc0a0','leap',{cd:2,dmg:90,aoe:140,kb:420,path:90},'짧은 주기로 망령 기사들이 전장을 꿰뚫는다');
TW('gs_blades','gsword','검의 비','#d8dce8','strike',{cd:[3,2.8,2.6,2.3,2],n:[4,5,6,7,9],dmg:[22,24,28,32,38],aoe:[36,36,40,42,46],delay:.35,spreadR:[90,100,110,120,140],look:'star'},['하늘에서 검이 무리 위로 쏟아진다','검 +1','검 +1 · 피해량 증가','검 +1 · 범위 증가','검 +2 · 재사용 단축'],'gsword');
TE('gs_blades_x','gs_blades','wisdom','만검귀종','#ffffff','strike',{cd:1.3,n:16,dmg:52,aoe:56,delay:.3,spreadR:200,look:'star'},'검 16자루가 쏟아지는 폭우');
TW('sh_holybolt','sns','성스러운 화살','#ffe680','shot',{mode:'aim',cd:[1.4,1.3,1.2,1.1,.95],n:[1,1,2,2,3],dmg:[20,24,26,30,36],pierce:99,spd:520,size:8,look:'missile',spread:.2,life:1.2},['적을 꿰뚫는 빛의 화살','피해량 증가','화살 +1','피해량 증가','화살 +1 · 재사용 단축'],'holy');
TE('sh_holybolt_x','sh_holybolt','fury','신성 폭우','#fff6c0','shot',{mode:'aim',cd:.6,n:5,dmg:48,pierce:99,spd:600,size:10,look:'missile',spread:.18,life:1.3,boom:40},'관통하며 터지는 빛의 화살 5발');
TW('sh_zeal','sns','열성','#ffd8a0','combo',{cd:[2,1.9,1.8,1.6,1.4],hits:[4,4,5,5,6],dmg:[10,12,13,15,18],len:110,arc:1.6,kb:60},['눈앞의 적을 4연속으로 찌른다','피해량 증가','타수 +1','피해량 증가','타수 +1 · 재사용 단축'],'sns');
TE('sh_zeal_x','sh_zeal','haste','광신의 연격','#fff0d0','combo',{cd:.9,hits:8,dmg:30,len:150,arc:2.2,kb:90},'8연속 광역 찌르기');
TW('sh_fist','sns','천국의 주먹','#c8e0ff','strike',{cd:[3,2.8,2.6,2.4,2],n:1,dmg:[50,58,66,76,92],aoe:[60,62,66,70,78],delay:0,look:'smite',chainOut:[3,4,4,5,6]},['낙뢰를 떨어뜨리고 주변으로 번개가 튄다','피해량 증가','연쇄 +1','피해량 증가','연쇄 +1 · 재사용 단축'],'storm');
TE('sh_fist_x','sh_fist','wisdom','심판의 철퇴','#e8f4ff','strike',{cd:1.2,n:3,dmg:140,aoe:90,delay:0,look:'smite',chainOut:8},'낙뢰 3줄기 · 연쇄 8회');
TW('sh_conv','sns','확신의 오라','#ffd060','aura',{rad:[90,100,110,120,135],dmg:[2,3,3,4,5],tick:.5,slow:0,vuln:1},['주변 적이 받는 피해 +30% (취약)','범위 증가','범위 증가','피해량 증가','범위 대폭 증가'],'holy');
TE('sh_conv_x','sh_conv','armor','광신의 오라','#fff0a0','aura',{rad:200,dmg:12,tick:.4,slow:.3,vuln:1},'거대한 취약 오라 · 지속 피해');
TW('ax_double','axe','연속 찍기','#ff7050','combo',{cd:[1.8,1.7,1.6,1.4,1.2],hits:[2,2,3,3,4],dmg:[20,24,26,30,36],len:115,arc:1.8,kb:120,bleed:.5},['도끼로 연속해서 내려찍고 출혈을 남긴다','피해량 증가','타수 +1','피해량 증가','타수 +1 · 재사용 단축'],'rend');
TE('ax_double_x','ax_double','fury','도살자의 연무','#ff9080','combo',{cd:.8,hits:6,dmg:44,len:160,arc:2.6,kb:140,bleed:.9},'6연속 광역 도끼질');
TW('ax_hook','axe','강철 사슬','#c0c8d0','shot',{mode:'radial',cd:[3.4,3.2,3,2.7,2.4],n:[3,4,4,5,6],dmg:[14,16,18,20,24],pierce:2,spd:620,size:7,look:'dagger',life:.5,hook:1},['사슬 갈고리로 주변 적을 끌어당긴다','갈고리 +1','피해량 증가','갈고리 +1','갈고리 +1 · 재사용 단축'],'axe');
TE('ax_hook_x','ax_hook','greed','지옥의 사슬','#e0e8f0','shot',{mode:'radial',cd:1.5,n:10,dmg:40,pierce:4,spd:700,size:8,look:'dagger',life:.6,hook:1,vuln:1},'사슬 10개 · 끌려온 적은 취약');
TW('ax_rupture','axe','파열','#ff2030','rupture',{cd:[3,2.8,2.6,2.3,2],rad:[200,210,220,240,260],max:[8,10,12,14,18],mult:[3,3.5,4,4.5,5.5],dmg:[10,12,14,16,20],boom:0},['출혈 중인 적의 상처를 터뜨려 큰 피해','배율 증가','대상 +2','배율 증가','배율 대폭 증가'],'blood');
TE('ax_rupture_x','ax_rupture','leech','피의 폭발','#ff4060','rupture',{cd:1.4,rad:320,max:30,mult:7,dmg:30,boom:60},'터진 상처가 연쇄 폭발');
TW('dx_upheaval','daxe','대지 격동','#c89060','fissure',{cd:[2.8,2.6,2.4,2.2,1.9],n:[4,4,5,5,6],dmg:[22,26,30,34,42],aoe:[36,38,40,44,48],gap:36,fan:3},['전방 부채꼴로 땅을 세 갈래 갈라낸다','피해량 증가','길이 증가','피해량·범위 증가','길이 증가 · 재사용 단축'],'reap');
TE('dx_upheaval_x','dx_upheaval','reach','대격변','#ffb070','fissure',{cd:1.4,n:8,dmg:70,aoe:60,gap:40,fan:5,pool:16},'다섯 갈래 용암 균열');
TW('dx_ancients','daxe','고대의 부름','#ffd890','summon',{n:[1,1,2,2,3],dmg:[20,24,26,30,36],spd:250,size:15,hitcd:.5,look:'ancient'},['함께 싸우는 고대 전사를 소환','피해량 증가','전사 +1','피해량 증가','전사 +1'],'daxe');
TE('dx_ancients_x','dx_ancients','vigor','고대인의 군세','#fff0c0','summon',{n:5,dmg:60,spd:300,size:19,hitcd:.4,look:'ancient'},'거대한 고대 전사 5명');
TW('dx_bloodrage','daxe','피의 분노','#e03030','nova',{cd:[9,8.5,8,7.5,7],dmg:[14,16,18,22,28],rad:[110,115,120,130,145],slow:0,kb:240,freeze:0,buff:[.3,.35,.4,.45,.55],bdur:5},['포효하며 주변을 밀쳐내고 5초간 공격력 +30%','버프 증가','버프 증가','버프 증가','버프 +55%'],'frenzy');
TE('dx_bloodrage_x','dx_bloodrage','might','광전사의 피','#ff5050','nova',{cd:5.5,dmg:50,rad:220,slow:0,kb:400,freeze:.5,buff:.9,bdur:6},'6초간 공격력 +90% · 광역 기절');
TW('bw_strafe','bow','연사','#d8ff9a','shot',{mode:'multi',cd:[1.4,1.3,1.2,1.1,.9],n:[3,4,5,6,8],dmg:[12,13,14,16,19],pierce:0,spd:760,size:5,look:'arrow',life:1},['서로 다른 적 여럿에게 동시에 화살을 쏜다','대상 +1','대상 +1','대상 +1 · 피해량 증가','대상 +2 · 재사용 단축'],'multishot');
TE('bw_strafe_x','bw_strafe','haste','화살 폭풍','#f0ffc0','shot',{mode:'multi',cd:.45,n:12,dmg:28,pierce:1,spd:820,size:6,look:'arrow',life:1.1},'적 12명에게 연속 사격');
TW('bw_ice','bow','얼음 화살','#a0e0ff','shot',{mode:'aim',cd:[1.8,1.7,1.6,1.4,1.2],n:[1,1,2,2,3],dmg:[18,20,22,26,32],pierce:2,spd:680,size:6,look:'arrow',spread:.15,life:1.1,freeze:[.6,.7,.8,.9,1.1]},['맞은 적을 얼리는 화살','빙결 증가','화살 +1','빙결·피해량 증가','화살 +1 · 빙결 증가'],'shards');
TE('bw_ice_x','bw_ice','reach','빙하의 화살','#e0f6ff','shot',{mode:'aim',cd:.7,n:5,dmg:44,pierce:5,spd:720,size:7,look:'arrow',spread:.12,life:1.2,freeze:1.4,boom:50},'얼리며 폭발하는 화살 5발');
TW('bw_guided','bow','유도 화살','#ffe0a0','shot',{mode:'aim',cd:[1.6,1.5,1.4,1.3,1.1],n:[2,2,3,3,4],dmg:[16,18,20,24,28],pierce:1,spd:560,size:6,look:'arrow',spread:.5,life:2,home:1},['적을 끝까지 쫓아가는 화살','피해량 증가','화살 +1','피해량 증가','화살 +1 · 재사용 단축'],'arrow');
TE('bw_guided_x','bw_guided','split','사냥의 신','#fff6d0','shot',{mode:'aim',cd:.6,n:6,dmg:40,pierce:3,spd:640,size:7,look:'arrow',spread:.6,life:2.2,home:1},'추적 관통 화살 6발');
TW('bw_lightning','bow','번개 화살','#c0d8ff','shot',{mode:'aim',cd:[1.7,1.6,1.5,1.3,1.1],n:[1,1,2,2,2],dmg:[18,20,22,26,32],pierce:1,spd:800,size:6,look:'arrow',spread:.2,life:1,chainHit:[2,3,3,4,5]},['맞으면 주변으로 번개가 튀는 화살','연쇄 +1','화살 +1','연쇄 +1','연쇄 +1 · 재사용 단축'],'bolt');
TE('bw_lightning_x','bw_lightning','fury','천둥 사냥','#e8f0ff','shot',{mode:'aim',cd:.6,n:4,dmg:44,pierce:3,spd:880,size:7,look:'arrow',spread:.18,life:1,chainHit:7},'번개 화살 4발 · 연쇄 7회');
TW('xb_frag','xbow','파편탄','#ffc090','shot',{mode:'aim',cd:[1.5,1.4,1.3,1.2,1],n:[6,7,8,9,11],dmg:[9,10,11,12,14],pierce:0,spd:900,size:4,look:'bolt',spread:.11,life:.32},['가까운 거리에 파편을 산탄처럼 뿌린다','파편 +1','파편 +1 · 피해량 증가','파편 +1','파편 +2 · 재사용 단축'],'xbow');
TE('xb_frag_x','xb_frag','might','분쇄 산탄','#ffe0c0','shot',{mode:'aim',cd:.55,n:16,dmg:24,pierce:1,spd:980,size:5,look:'bolt',spread:.09,life:.38,dirs:2},'앞뒤로 파편 32발');
TW('xb_frost','xbow','영구동토 볼트','#b0e8ff','shot',{mode:'aim',cd:[2.2,2,1.9,1.7,1.5],n:[1,1,2,2,3],dmg:[26,30,34,40,48],pierce:0,spd:900,size:6,look:'bolt',spread:.2,life:1,freeze:[.8,.9,1,1.1,1.3],boom:[44,46,50,54,60]},['적중 지점을 얼려버리는 냉기 볼트','빙결 증가','볼트 +1','피해량·범위 증가','볼트 +1'],'shards');
TE('xb_frost_x','xb_frost','armor','절대 빙결탄','#e8faff','shot',{mode:'aim',cd:.8,n:4,dmg:70,pierce:1,spd:960,size:7,look:'bolt',spread:.16,life:1,freeze:1.6,boom:90},'광역 빙결 폭발 볼트 4발');
TW('xb_fire','xbow','소이탄','#ff8040','bomb',{cd:[2.6,2.4,2.2,2,1.8],n:[1,1,2,2,3],dmg:[16,18,20,24,28],aoe:[54,58,62,66,72],spd:520,spread:.3,pool:[12,14,16,18,22],pdur:[3,3,3.5,3.5,4]},['불붙은 탄을 쏘아 땅을 불태운다','피해량 증가','탄 +1','장판 강화','탄 +1 · 장판 강화'],'fire');
TE('xb_fire_x','xb_fire','regen','화염 지대','#ffb070','bomb',{cd:1.2,n:4,dmg:40,aoe:100,spd:560,spread:.35,pool:34,pdur:5},'거대한 불바다 4곳');
TW('ar_artillery','arb','포격 발리스타','#e0a060','turret',{cd:[6,5.5,5,4.6,4],max:[1,1,1,2,2],dur:[9,10,10,11,12],dmg:[22,26,30,34,42],rate:.9,aoe:[56,60,64,68,76],heads:1},['폭발탄을 쏘는 발리스타 설치','지속·피해량 증가','범위 증가','발리스타 +1','피해량·범위 증가'],'turret');
TE('ar_artillery_x','ar_artillery','haste','공성 포대','#ffd0a0','turret',{cd:3,max:3,dur:14,dmg:60,rate:.5,aoe:100,heads:3},'3연발 폭발 발리스타 3기');
TW('ar_ap','arb','철갑탄','#d0d8e0','shot',{mode:'strong',cd:[2.2,2,1.9,1.7,1.5],n:1,dmg:[60,72,84,98,120],pierce:99,spd:1200,size:7,look:'snipe',spread:0,life:.9,vuln:1},['강한 적을 꿰뚫고 갑옷을 부숴 취약하게 만든다','피해량 증가','피해량 증가','재사용 단축','피해량 대폭 증가'],'snipe');
TE('ar_ap_x','ar_ap','critd','파쇄 관통탄','#ffffff','shot',{mode:'strong',cd:.9,n:3,dmg:220,pierce:99,spd:1400,size:9,look:'snipe',spread:.08,life:1,vuln:1,boom:50},'취약을 거는 관통탄 3연발');
TW('ar_shrapnel','arb','산탄 폭풍','#f0d0a0','shot',{mode:'radial',cd:[2.4,2.2,2,1.8,1.5],n:[10,12,14,16,18],dmg:[10,11,12,14,16],pierce:1,spd:700,size:4,look:'bolt',life:.45},['사방으로 쇠뇌 탄을 흩뿌린다','탄 +2','탄 +2 · 피해량 증가','탄 +2','탄 +2 · 재사용 단축'],'arb');
TE('ar_shrapnel_x','ar_shrapnel','split','철의 폭풍','#fff0d0','shot',{mode:'radial',cd:.9,n:30,dmg:26,pierce:2,spd:760,size:5,look:'bolt',life:.55},'사방으로 탄 30발');
TW('tm_corpse','tome','시체 폭발','#90ff60','corpse',{cd:[2.4,2.2,2,1.8,1.5],n:[2,3,3,4,5],dmg:[30,34,40,46,56],aoe:[60,64,70,74,82]},['주변 시체를 터뜨려 폭발시킨다','시체 +1','피해량 증가','시체 +1 · 범위 증가','시체 +1 · 재사용 단축'],'skull');
TE('tm_corpse_x','tm_corpse','wisdom','시체 연쇄 폭발','#c0ff90','corpse',{cd:1,n:10,dmg:80,aoe:110},'시체 10구 연쇄 폭발');
TW('tm_siphon','tome','생명 흡수','#c04080','beam',{len:[220,240,260,280,320],w:18,dmg:[4,5,6,7,9],tick:.15,slow:.3,heal:.15},['적의 생명을 빨아들이는 광선 (체력 회복)','사거리·피해량 증가','피해량 증가','사거리·피해량 증가','사거리·피해량 대폭 증가'],'blood');
TE('tm_siphon_x','tm_siphon','leech','영혼 착취','#ff60a0','beam',{len:420,w:36,dmg:14,tick:.1,slow:.6,heal:.3},'굵은 흡수 광선 · 강한 둔화');
TW('tm_spirits','tome','원혼 무리','#a0c0ff','shot',{mode:'aim',cd:[2.6,2.4,2.2,2,1.7],n:[3,4,4,5,6],dmg:[12,13,15,16,19],pierce:1,spd:220,size:9,look:'missile',spread:1.2,life:3.2,home:1},['느리게 떠돌며 적을 쫓는 원혼을 풀어놓는다','원혼 +1','피해량 증가','원혼 +1','원혼 +1 · 재사용 단축'],'curse');
TE('tm_spirits_x','tm_spirits','ultc','망자의 행렬','#d0e0ff','shot',{mode:'aim',cd:1.1,n:12,dmg:30,pierce:2,spd:260,size:11,look:'missile',spread:1.6,life:3.6,home:1},'원혼 12마리의 행렬');
TW('sp_kugel','sphere','구전','#a0d0ff','shot',{mode:'aim',cd:[3,2.8,2.6,2.4,2],n:1,dmg:[10,12,13,15,18],pierce:99,spd:110,size:16,look:'orb',spread:0,life:3.5,zap:[14,16,18,22,28],zr:130},['느리게 굴러가며 주변을 감전시키는 거대한 번개 구체','방전 피해 증가','방전 피해 증가','방전 피해 증가','방전 피해 대폭 증가'],'orb');
TE('sp_kugel_x','sp_kugel','reach','폭풍의 눈','#e0f0ff','shot',{mode:'aim',cd:1.6,n:2,dmg:24,pierce:99,spd:120,size:22,look:'orb',spread:.8,life:4,zap:50,zr:200},'거대 번개 구체 2개');
TW('sp_astro','sphere','천체 구슬','#d0b0ff','orbit',{n:[2,2,3,3,4],dmg:[16,18,20,24,30],rad:[140,150,160,170,185],size:18,spin:1.4,hitcd:.4,kb:150},['멀리서 천천히 도는 커다란 천체 구슬','피해량 증가','구슬 +1','반경·피해량 증가','구슬 +1'],'sphere');
TE('sp_astro_x','sp_astro','might','성운의 궤도','#f0e0ff','orbit',{n:6,dmg:46,rad:210,size:26,spin:1.8,hitcd:.3,kb:220},'거대 천체 구슬 6개');
TW('sp_warp','sphere','시간 왜곡','#9080ff','field',{cd:[6,5.6,5.2,4.8,4.2],r:[110,120,130,140,160],dps:[4,5,6,7,9],dur:[3,3.3,3.6,4,4.5],slow:2,pull:0,look:'curse',vuln:1},['시간을 늦춰 적을 크게 둔화하고 취약하게 만든다','범위 증가','지속 증가','범위·지속 증가','범위 대폭 증가'],'haste');
TE('sp_warp_x','sp_warp','ultc','시간 정지','#c0b0ff','field',{cd:3,r:240,dps:14,dur:5,slow:3,pull:20,look:'curse',vuln:1},'화면 절반의 시간을 멈춘다');
TW('st_frozenorb','staff','얼어붙은 구슬','#a8e8ff','shot',{mode:'aim',cd:[3,2.8,2.6,2.3,2],n:1,dmg:[14,16,18,20,24],pierce:99,spd:200,size:14,look:'orb',spread:0,life:1.6,emit:[8,9,10,12,15],slow:1},['날아가며 사방으로 얼음 파편을 뿜는 구슬','파편 피해 증가','파편 피해 증가','파편 피해 증가','파편 피해 대폭 증가'],'shards');
TE('st_frozenorb_x','st_frozenorb','haste','혹한의 핵','#e8fbff','shot',{mode:'aim',cd:1.2,n:2,dmg:30,pierce:99,spd:220,size:18,look:'orb',spread:.6,life:1.8,emit:28,slow:2},'파편을 뿜는 구슬 2개');
TW('st_flamewall','staff','화염 벽','#ff6020','fissure',{cd:[3.2,3,2.8,2.5,2.2],n:[5,6,6,7,8],dmg:[12,14,16,18,22],aoe:[30,32,34,36,40],gap:30,pool:[10,12,14,16,20]},['적 쪽으로 타오르는 불의 벽을 세운다','길이 증가','피해량 증가','길이 증가','장판 강화 · 재사용 단축'],'fire');
TE('st_flamewall_x','st_flamewall','regen','지옥문','#ff9050','fissure',{cd:1.6,n:10,dmg:40,aoe:50,gap:36,fan:3,pool:30},'세 갈래 지옥불 벽');
TW('st_arc','staff','아크 번개','#d0e0ff','chain',{cd:[1.2,1.1,1,.9,.8],dmg:[12,14,16,18,22],chain:[4,5,5,6,8],boom:0},['여러 적 사이를 빠르게 튀는 번개','연쇄 +1','피해량 증가','연쇄 +1','연쇄 +2 · 재사용 단축'],'bolt');
TE('st_arc_x','st_arc','fury','뇌운','#f0f6ff','chain',{cd:.45,dmg:36,chain:14,boom:30},'14회 연쇄 · 폭발');
TW('st_inferno','staff','인페르노','#ff7030','beam',{len:[180,190,200,215,235],w:34,dmg:[5,6,7,8,10],tick:.12,slow:0},['짧고 굵은 화염을 계속 뿜는다','사거리·피해량 증가','피해량 증가','사거리·피해량 증가','피해량 대폭 증가'],'fire');
TE('st_inferno_x','st_inferno','might','용의 숨결','#ffb060','beam',{len:320,w:70,dmg:18,tick:.1,slow:.4},'거대한 용의 화염 숨결');
const wtTree=wt=>Object.values(WEAPONS).filter(w=>w.wt===wt&&w.tier==='base');
/* ===== v0.9.9~v0.9.10 스킬 개편: 계열 스킬 추가 · 공용 축소 · 융합 재편 ===== */
const TWN=(id,wt,name,col,type,o,d,icon)=>TW(id,wt,name,col,type,o,[d],icon);
/* 대검 */
TWN('gs_whirl','gsword','칼날 회오리','#ff9a70','whirl',{cd:[5,4.7,4.4,4,3.6],dur:[2,2.2,2.4,2.6,3],dmg:[10,12,14,16,20],rad:[100,105,110,118,130],tick:.22},'대검을 휘돌리며 주변을 연속으로 벤다','whirl');
TE('gs_whirl_x','gs_whirl','reach','강철 폭풍','#ffc0a0','whirl',{cd:2.6,dur:3.4,dmg:30,rad:165,tick:.18},'더 넓고 오래 지속되는 칼날 폭풍');
TWN('gs_execute','gsword','처형 일격','#ff5040','strike',{cd:[3.2,3,2.8,2.6,2.3],n:[1,1,2,2,3],dmg:[60,72,84,98,120],aoe:[44,46,48,52,58],delay:.25,look:'slam'},'적에게 처형의 대검을 내리꽂는다','reap');
TE('gs_execute_x','gs_execute','critd','단두대','#ff8070','strike',{cd:1.6,n:4,dmg:200,aoe:70,delay:.2,look:'slam'},'처형 대검 4자루를 연달아 내리꽂는다');
/* 한손검·방패 */
TWN('sh_judg','sns','심판의 망치','#ffe8a0','boomer',{cd:[2.2,2,1.9,1.7,1.5],n:[1,1,2,2,3],dmg:[26,30,34,40,48],range:[200,220,240,260,280],size:16,spd:380},'축복받은 망치가 날아갔다 돌아온다','holy');
TE('sh_judg_x','sh_judg','might','축복받은 망치 폭풍','#fff0c0','boomer',{cd:1,n:5,dmg:70,range:320,size:22,spd:460},'망치 5개가 회전하며 휩쓴다');
TWN('sh_sanct','sns','성역','#ffd870','field',{cd:[6,5.6,5.2,4.8,4.2],r:[90,100,110,120,135],dps:[8,10,12,14,18],dur:[3,3.2,3.4,3.7,4],slow:.6,pull:0,look:'curse'},'발밑에 성역을 펼쳐 안의 적을 태운다','shieldi');
TE('sh_sanct_x','sh_sanct','armor','천상의 성역','#fff2b0','field',{cd:3,r:185,dps:30,dur:5,slow:.8,pull:0,look:'curse'},'거대한 성역 · 강한 둔화');
/* 도끼 */
TWN('ax_cleaver','axe','처형자의 도끼','#ff7a50','cross',{cd:[1.8,1.7,1.6,1.45,1.3],dmg:[34,40,46,54,66],len:[170,180,190,205,225],w:[16,16,18,18,20],bleed:[.2,.2,.25,.25,.3]},'도끼를 십자로 휘둘러 출혈을 남긴다','cleave');
TE('ax_cleaver_x','ax_cleaver','fury','도살자의 십자','#ffa080','cross',{cd:.9,dmg:120,len:280,w:24,bleed:.45},'짧은 주기로 거대한 십자 참격');
TWN('ax_quake','axe','도끼 지진','#c89060','fissure',{cd:[3,2.8,2.6,2.4,2.1],n:[5,6,7,8,10],dmg:[22,26,30,34,42],aoe:[40,42,44,46,50],gap:38},'도끼로 땅을 찍어 앞으로 균열을 일으킨다','fissure');
TE('ax_quake_x','ax_quake','vigor','대지 분쇄','#e0b080','fissure',{cd:1.5,n:14,dmg:62,aoe:58,gap:36},'균열 14개가 길게 뻗는다');
/* 양날도끼 */
TWN('dx_cyclone','daxe','피의 사이클론','#ff4a4a','tornado',{cd:[4,3.7,3.4,3.1,2.7],n:[1,1,2,2,3],dmg:[8,9,10,12,14],dur:[3,3.5,3.5,4,4.5],size:[34,36,38,40,46],spd:150,pull:30},'피의 회오리를 날려 적을 갈아버린다','tornado');
TE('dx_cyclone_x','dx_cyclone','leech','혈풍','#ff7070','tornado',{cd:2,n:4,dmg:22,dur:5,size:56,spd:170,pull:70},'적을 빨아들이는 피의 폭풍 4개');
TWN('dx_crush','daxe','분쇄 충격파','#d08040','nova',{cd:[4.5,4.2,3.9,3.6,3.2],dmg:[30,36,42,50,62],rad:[130,140,150,165,185],slow:.8,kb:280,freeze:0},'양날도끼로 땅을 내리쳐 충격파를 일으킨다','quake');
TE('dx_crush_x','dx_crush','regen','대지 붕괴','#f0a060','nova',{cd:2.4,dmg:120,rad:240,slow:1.2,kb:380,freeze:.3},'거대한 충격파로 적을 날려버린다');
/* 활 */
TWN('bw_hunter','bow','사냥꾼의 표식','#ffcf60','chain',{cd:[1.6,1.5,1.4,1.3,1.1],dmg:[16,18,22,26,32],chain:[3,4,4,5,6],boom:[0,0,20,20,30]},'표식 화살이 적 사이를 튀며 꿰뚫는다','arrow');
TE('bw_hunter_x','bw_hunter','fury','사냥의 군주','#ffe080','chain',{cd:.7,dmg:52,chain:9,boom:46},'표식 화살이 9번 튀며 폭발한다');
TWN('bw_volley','bow','부채 사격','#c8ff9a','shot',{mode:'radial',cd:[2.4,2.2,2,1.8,1.6],n:[8,10,12,14,16],dmg:[10,11,12,14,16],pierce:[1,1,2,2,3],spd:560,size:5,look:'arrow',spread:0,life:1},'사방으로 화살을 흩뿌린다','multishot');
TE('bw_volley_x','bw_volley','split','화살 폭풍','#e0ffc0','shot',{mode:'radial',cd:1,n:24,dmg:24,pierce:4,spd:620,size:6,look:'arrow',spread:0,life:1.1},'화살 24발이 사방으로 쏟아진다');
/* 석궁 */
TWN('xb_pierce','xbow','관통 볼트','#e0e0f0','shot',{mode:'strong',cd:[1.6,1.5,1.4,1.3,1.1],n:[1,1,1,2,2],dmg:[40,46,54,62,76],pierce:[4,5,6,7,99],spd:820,size:7,look:'bolt',spread:.1,life:1.2},'가장 강한 적을 향해 일직선을 꿰뚫는 볼트','xbow');
TE('xb_pierce_x','xb_pierce','critd','파쇄 볼트','#ffffff','shot',{mode:'strong',cd:.7,n:3,dmg:150,pierce:99,spd:900,size:9,look:'bolt',spread:.12,life:1.3},'모든 것을 꿰뚫는 볼트 3발');
TWN('xb_chainbolt','xbow','쇠사슬 볼트','#a0b0c0','chain',{cd:[1.8,1.7,1.6,1.5,1.3],dmg:[20,22,26,30,36],chain:[2,3,3,4,5],boom:[30,30,40,40,50]},'적 사이를 쇠사슬로 묶어 폭발시킨다','net');
TE('xb_chainbolt_x','xb_chainbolt','might','폭쇄 사슬','#d0e0f0','chain',{cd:.9,dmg:60,chain:8,boom:80},'사슬이 8번 이어지며 크게 폭발한다');
/* 양손 쇠뇌 */
TWN('ar_rocket','arb','폭뢰 로켓','#ff9050','bomb',{cd:[2.6,2.4,2.2,2,1.8],n:[1,1,2,2,3],dmg:[40,46,52,60,74],aoe:[70,74,78,84,96],spd:300,spread:.3},'멀리 날아가 폭발하는 로켓','mortar');
TE('ar_rocket_x','ar_rocket','reach','융단 폭격','#ffb070','bomb',{cd:1.2,n:5,dmg:110,aoe:120,spd:340,spread:.6},'로켓 5발을 넓게 퍼뜨린다');
TWN('ar_sentry','arb','쇠뇌 포대','#d0a070','turret',{cd:[5,4.6,4.2,3.8,3.4],max:[1,1,2,2,3],dur:[8,9,10,11,12],dmg:[16,18,20,24,28],rate:[.6,.55,.5,.45,.4],aoe:[24,26,28,30,34],heads:1},'설치형 쇠뇌 포대가 근처 적을 쏜다','turret');
TE('ar_sentry_x','ar_sentry','haste','요새 포대','#f0c090','turret',{cd:2.6,max:4,dur:14,dmg:46,rate:.3,aoe:44,heads:2},'머리 둘 달린 포대 4기');
/* 마법서 */
TWN('tm_bone','tome','뼈 감옥','#e8dcc4','nova',{cd:[4,3.8,3.5,3.2,2.8],dmg:[16,18,22,26,32],rad:[110,120,130,140,160],slow:1.4,kb:0,freeze:[0,0,.3,.3,.6]},'주변에 뼈 가시를 솟구쳐 적을 묶는다','skull');
TE('tm_bone_x','tm_bone','armor','뼈의 성채','#fff0d8','nova',{cd:2.2,dmg:70,rad:220,slow:2,kb:60,freeze:1},'거대한 뼈 가시 고리가 적을 얼려 묶는다');
TWN('tm_drain','tome','영혼 수확','#80ffb0','rupture',{cd:[3,2.8,2.6,2.4,2],rad:[220,230,240,250,270],max:[6,8,10,12,15],mult:[2,2.5,3,3.5,4],dmg:[10,12,14,16,20],boom:0},'주변 적의 영혼을 한꺼번에 뜯어낸다','curse');
TE('tm_drain_x','tm_drain','leech','영혼 포식','#b0ffd0','rupture',{cd:1.4,rad:300,max:22,mult:5,dmg:36,boom:60},'뜯어낸 영혼이 폭발한다');
/* 마법구 */
TWN('sp_comet','sphere','혜성','#a0c0ff','strike',{cd:[2.6,2.4,2.2,2,1.8],n:[1,2,2,3,3],dmg:[34,38,44,50,62],aoe:[60,62,66,70,78],delay:.5,look:'star'},'푸른 혜성이 적에게 떨어진다','meteor');
TE('sp_comet_x','sp_comet','ultc','혜성우','#c0d8ff','strike',{cd:1.1,n:7,dmg:96,aoe:84,delay:.45,look:'star'},'혜성 7개가 쏟아진다');
TWN('sp_gravity','sphere','중력 구슬','#b090ff','orbit',{n:[1,2,2,3,3],dmg:[14,14,18,18,24],rad:[90,96,96,104,112],size:20,spin:2.2,hitcd:.35,kb:30},'무거운 중력 구슬이 주위를 돈다','orb');
TE('sp_gravity_x','sp_gravity','greed','행성 궤도','#d0b8ff','orbit',{n:5,dmg:48,rad:130,size:28,spin:2.6,hitcd:.28,kb:60},'행성 5개가 궤도를 돈다');
/* 지팡이 */
TWN('st_meteorite','staff','화염 운석','#ff7030','strike',{cd:[3,2.8,2.6,2.4,2.1],n:[1,1,2,2,3],dmg:[46,52,60,68,84],aoe:[66,68,72,76,86],delay:.6,look:'meteor'},'불타는 운석을 불러 떨어뜨린다','fire');
TE('st_meteorite_x','st_meteorite','might','종말의 운석','#ff9050','strike',{cd:1.4,n:5,dmg:160,aoe:110,delay:.55,look:'meteor'},'거대한 운석 5개');
TWN('st_chill','staff','한기 고리','#a0e0ff','nova',{cd:[3.4,3.2,3,2.8,2.4],dmg:[12,14,16,18,24],rad:[120,130,140,150,170],slow:2,kb:90,freeze:[0,.3,.3,.6,.8]},'냉기를 터뜨려 주변 적을 얼린다','nova');
TE('st_chill_x','st_chill','reach','절대 영도','#e0f8ff','nova',{cd:2,dmg:60,rad:240,slow:2.5,kb:120,freeze:1.4},'넓은 범위를 통째로 얼린다');

/* 공용 스킬 축소: 투척 단검·뼈 창·차크람·피의 채찍 제외 (서리 고리·천벌·독 플라스크·망령 늑대·회오리만 공용) */
for(const id of ['dagger','spear','chakram','whip'])WEAPONS[id].tier='off';
for(const x of Object.values(WEAPONS))if(x.tier==='evo'&&['dagger','spear','chakram','whip'].includes(x.from))x.tier='off';
/* 융합 재편: 같은 계열 2개(또는 계열+공용) 만렙 → 융합 */
WEAPONS.reaper.tier='off';
const REF=(id,from,wt,name,d)=>{const w=WEAPONS[id];w.from=from;w.wt=wt;w.cls=wt?WTYPES[wt].cls:undefined;if(name)w.name=name;if(d)w.desc=[d];w.icon=WEAPONS[from[0]].icon;};
REF('plasma',['bolt','hydra'],'tome');REF('starfall',['arrow','rain'],'bow');REF('glacier',['blizzard','shards'],'staff');
REF('valhalla',['dx_ancients','wolves'],'daxe');REF('judgement',['smite','nova'],null,'심판의 서리','하늘의 빛창 6개와 냉기 폭발');
REF('bladestorm',['tornado','flask'],null,'독기 폭풍','독을 품은 회오리 4개');REF('frostblade',['axe','nova'],'axe');REF('plague',['flask','aura'],'staff');
const FN=(id,from,wt,name,col,type,o,d)=>{F(id,from,name,col,type,o,d);REF(id,from,wt);};
FN('gs_f_titan',['gs_cleave','slam'],'gsword','타이탄의 분노','#ffb070','whip',{cd:.9,sides:2,arc:4,dmg:130,len:270,bleed:.3,heal:0},'앞뒤를 가르는 거대한 참격');
FN('gs_f_bladefall',['gs_blades','gs_wave'],'gsword','천검 강림','#ffe0b0','strike',{cd:.9,n:10,dmg:72,aoe:60,delay:.4,look:'slam'},'하늘에서 검 10자루가 쏟아진다');
FN('sh_f_crusade',['sh_holy','sh_aura'],'sns','성전의 심판','#fff0a0','strike',{cd:1,n:6,dmg:84,aoe:62,delay:0,look:'smite'},'성스러운 번개 6줄기 · 수호 오라 유지');
FN('sh_f_bulwark',['sh_throw','sh_bash'],'sns','수호자의 반격','#c0d8ff','boomer',{cd:.8,n:4,dmg:56,range:320,size:22,spd:480},'방패 4개가 날아갔다 돌아온다');
FN('ax_f_maelstrom',['ax_storm','axethrow'],'axe','도끼 소용돌이','#ffd090','tornado',{cd:1.6,n:4,dmg:26,dur:5,size:56,spd:170,pull:60},'도끼가 휘도는 소용돌이 4개');
FN('dx_f_carnage',['whirl','dx_blood'],'daxe','학살의 소용돌이','#ff5040','aura',{rad:175,dmg:20,tick:.3,slow:.3},'피의 회오리가 늘 몸을 감싼다');
FN('bw_f_tempest',['bw_lightning','multishot'],'bow','폭풍의 화살','#c0e0ff','chain',{cd:.8,dmg:44,chain:8,boom:52},'번개 화살이 8번 튀며 폭발한다');
FN('xb_f_minefield',['trap','xb_fire'],'xbow','지옥 지뢰밭','#ff7040','bomb',{cd:.9,n:4,dmg:46,aoe:84,spd:320,spread:.6},'불타는 지뢰 4발을 흩뿌린다');
FN('xb_f_sentinel',['xb_turret','xb_shock'],'xbow','번개 파수꾼','#a0d0ff','turret',{cd:3,max:3,dur:12,dmg:34,rate:.35,aoe:52,heads:3},'번개를 쏘는 포탑 3기');
FN('ar_f_siege',['ar_ballista','ar_mortar'],'arb','공성 포격','#ffb060','strike',{cd:.8,n:8,dmg:78,aoe:70,delay:.5,look:'meteor'},'포탄 8발이 쏟아진다');
FN('ar_f_hail',['ar_barrage','ar_shrapnel'],'arb','강철 우박','#d0d0e0','shot',{mode:'aim',cd:.6,n:7,dmg:32,pierce:3,spd:700,size:6,look:'bolt',spread:.5,life:1.2},'볼트 7발을 부채꼴로 연사');
FN('tm_f_lich',['tm_skull','tm_corpse'],'tome','리치 군단','#a0ff70','summon',{n:6,dmg:32,spd:300,size:13,hitcd:.4,look:'skel'},'해골 전사 6구를 일으킨다');
FN('sp_f_cosmos',['meteor','singularity'],'sphere','우주 붕괴','#c090ff','field',{cd:3,r:220,dps:42,dur:4,slow:0,pull:280,look:'singularity'},'모든 것을 빨아들이는 붕괴');
FN('sp_f_halo',['runes','sp_astro'],'sphere','성운 고리','#d0b0ff','orbit',{n:8,dmg:32,rad:124,size:26,spin:2.6,hitcd:.3,kb:120},'성운 구슬 8개가 궤도를 돈다');
FN('st_f_firestorm',['fire','st_flamewall'],'staff','불의 폭풍','#ff6020','bomb',{cd:.8,n:3,dmg:64,aoe:104,spd:360,spread:.5},'거대한 화염구 3발');

/* v0.9.22 처치 속도 조정: 제자리 군중 피해(20초)가 같은 등급 중앙값의 1.6배를 넘는 스킬만 1.6배로 낮춤. 값=피해 배율 */
const SKILL_TUNE={"axe":0.76,"fire":0.56,"flask":0.47,"smite":0.48,"meteor":0.37,"tornado":0.67,"slam":0.59,"axethrow":0.44,"gs_cleave":0.7,"gs_wave":0.63,"sh_throw":0.46,"sh_holy":0.42,"ax_rend":0.69,"ax_storm":0.6,"dx_twin":0.63,"dx_reap":0.45,"bw_phoenix":0.36,"xb_bolt":0.73,"ar_cluster":0.99,"ar_ballista":0.94,"ar_mortar":0.5,"st_storm":0.44,"gs_blades":0.99,"sh_fist":0.91,"ax_double":0.62,"dx_upheaval":0.67,"xb_frost":0.98,"xb_fire":0.35,"ar_artillery":0.71,"gs_whirl":0.83,"gs_execute":0.37,"sh_judg":0.5,"dx_cyclone":0.59,"bw_hunter":0.83,"xb_chainbolt":0.71,"ar_rocket":0.41,"ar_sentry":0.95,"sp_comet":0.49,"st_meteorite":0.37,"fire_x":0.56,"flask_x":0.46,"smite_x":0.72,"meteor_x":0.42,"tornado_x":0.37,"slam_x":0.97,"axethrow_x":0.77,"snipe_x":0.65,"gs_cleave_x":0.73,"gs_wave_x":0.49,"sh_throw_x":0.71,"sh_holy_x":0.38,"ax_rend_x":0.67,"ax_storm_x":0.38,"dx_reap_x":0.35,"bw_phoenix_x":0.66,"ar_cluster_x":0.64,"ar_ballista_x":0.47,"ar_mortar_x":0.56,"st_storm_x":0.47,"sh_fist_x":0.39,"ax_double_x":0.83,"ax_rupture_x":0.75,"dx_upheaval_x":0.45,"xb_fire_x":0.44,"ar_artillery_x":0.7,"ar_ap_x":0.69,"st_arc_x":0.96,"gs_execute_x":0.35,"sh_judg_x":0.49,"dx_cyclone_x":0.56,"bw_hunter_x":0.97,"xb_pierce_x":0.89,"xb_chainbolt_x":0.92,"ar_rocket_x":0.41,"sp_comet_x":0.37,"st_meteorite_x":0.35,"starfall":0.92,"bladestorm":0.71,"judgement":0.8,"gs_f_titan":0.71,"gs_f_bladefall":0.63,"sh_f_crusade":0.65,"sh_f_bulwark":0.81,"ax_f_maelstrom":0.52,"ar_f_siege":0.73,"st_f_firestorm":0.99};
for(const id in SKILL_TUNE){const w=WEAPONS[id];if(!w||!w.lv)continue;for(const l of w.lv)for(const k of ['dmg','dps','pool','bleed','zap'])if(l[k])l[k]*=SKILL_TUNE[id];}
/* v0.9.67 스킬 확장: 무기 계열마다 액티브 6개 + 진화 6개, 계열 융합 2개(총 20), 공용 패시브 22개, 직업 패시브 직업당 10개.
   새 스킬은 동작이 검증된 기존 스킬(tpl)의 수치를 복제해 계열 컨셉에 맞게 이름·색·배율(m)만 바꿈 → 이미 적용된 처치 속도 조정(SKILL_TUNE)을 그대로 물려받음 */
(function(){
 const pick5=(lv,k)=>[0,2,4,6,7].map(i=>lv[Math.min(i,lv.length-1)][k]);
 const mul=(v,f)=>typeof v==='number'?v*f:v;
 const MK={dmg:1,dps:1,pool:1,bleed:1};
 function cloneBase(tpl,m){const L=WEAPONS[tpl].lv,o={};for(const k in L[0]){if(typeof L[0][k]==='number'){o[k]=pick5(L,k).map(v=>k in MK?v*(m.dmg||1):k==='cd'?v*(m.cd||1):(k==='rad'||k==='aoe'||k==='size'||k==='r')?v*(m.area||1):k==='n'?Math.max(1,Math.round(v+(m.n||0))):v);}else o[k]=L[0][k];}if(m.look)o.look=m.look;return o;}
 function cloneEvo(tpl,m,fb){const E0=WEAPONS[tpl+'_x']||null,src=E0?E0.lv[0]:WEAPONS[tpl].lv[WEAPONS[tpl].lv.length-1],o={};for(const k in src){const v=src[k];o[k]=typeof v!=='number'?v:k in MK?v*(m.dmg||1)*(E0?1:1.5):k==='cd'?v*(m.cd||1)*(E0?1:.8):k==='n'?Math.max(1,Math.round(v+(m.n||0)+(E0?0:1))):(k==='rad'||k==='aoe'||k==='size'||k==='r')?v*(m.area||1)*(E0?1:1.15):v;}if(m.look)o.look=m.look;return o;}
 const REQ=['might','vigor','haste','reach','fury','critd','armor','regen','swift','wisdom','leech','greed'];let ri=0;
 const T=WEAPONS;
 /* [id, 계열, 이름, 색, 템플릿, 배율, 설명, 진화 이름, 진화 설명] */
 const NS=[
 ['gs_storm','gsword','검풍 회오리','#ffb080','ax_storm',{dmg:1},'대검을 크게 휘둘러 검풍 회오리를 날린다','검풍의 왕','검풍 회오리 여러 개가 적을 빨아들인다'],
 ['gs_throw','gsword','대검 투척','#ff9060','axethrow',{dmg:1.1},'대검을 던졌다가 되돌려 받는다','쌍대검 투척','대검 여러 자루가 휘돌며 돌아온다'],
 ['gs_shatter','gsword','대지 파쇄','#d0a070','quake',{dmg:1},'대검으로 땅을 내려쳐 주변을 밀쳐낸다','파쇄의 충격','더 넓은 충격파로 적을 날려버린다'],
 ['gs_combo','gsword','연속 베기','#ff7050','ax_double',{dmg:1},'대검으로 전방을 연속해서 벤다','폭풍 연참','짧은 간격의 광역 연속 베기'],
 ['gs_wall','gsword','칼날 장벽','#e0c0a0','dx_twin',{dmg:1},'망령 대검이 몸 주위를 돈다','검의 성채','망령 대검 여러 자루가 빠르게 돈다'],
 ['gs_rift','gsword','검기 일섬','#ffb070','sp_prism',{dmg:1},'대검에 모은 검기를 일직선으로 뻗는다','천공 일섬','굵고 긴 검기가 적을 관통한다'],
 ['sh_spin','sns','방패 소용돌이','#ffe090','gs_whirl',{dmg:.95},'방패를 휘돌리며 주변을 연속으로 친다','성벽 소용돌이','더 넓고 오래 도는 방패 소용돌이'],
 ['sh_lance','sns','정의의 일격','#fff0a0','gs_cleave',{dmg:1},'검을 크게 휘둘러 전방을 벤다','정의의 대참격','앞뒤를 동시에 가르는 빛의 참격'],
 ['sh_chain','sns','신성 연쇄','#fff6c0','bolt',{dmg:1},'빛이 적 사이를 튀며 정화한다','정화의 사슬','빛이 길게 연쇄하며 터진다'],
 ['sh_dome','sns','빛의 성상','#fff0a0','xb_turret',{dmg:1},'빛줄기를 쏘는 작은 성상을 세운다','대성당의 성상','성상 여러 기가 빛을 쏜다'],
 ['sh_rays','sns','빛의 결계','#ffe890','trap',{dmg:1},'밟으면 빛이 터지는 결계를 깐다','성역 결계진','결계 여러 개가 연쇄로 터진다'],
 ['sh_bulwark','sns','회전 방패','#e8d8a0','axe',{dmg:1},'작은 방패 2개가 몸 주위를 돈다','수호 방패진','방패 여러 개가 몸을 지킨다'],
 ['ax_chain','axe','피 웅덩이','#c02828','tm_plague',{dmg:1},'적 무리 아래 피 웅덩이를 만들어 출혈시킨다','피의 늪','넓은 피의 늪'],
 ['ax_bloodaxe','axe','피의 망령 전사','#ff5050','tm_skull',{dmg:1,look:'skel'},'함께 싸우는 피의 망령 전사를 부른다','피의 군단','망령 전사 무리를 부른다'],
 ['ax_roar','axe','연쇄 출혈','#ff4040','bolt',{dmg:1},'피가 적 사이로 튀며 상처를 벌린다','피의 사슬','길게 이어지는 출혈 연쇄'],
 ['ax_ground','axe','도끼 내려찍기','#e07040','slam',{dmg:1},'적이 몰린 곳을 도끼로 내려찍는다','대지의 처형','연속 내려찍기'],
 ['ax_rage','axe','광폭의 기운','#ff3030','dx_blood',{dmg:1},'몸에서 피의 기운이 뿜어져 주변을 벤다','광폭한 피바람','거대한 피의 기운'],
 ['ax_spin','axe','광전사의 회전','#ff9070','whirl',{dmg:1},'도끼를 들고 회전하며 주변을 벤다','광전사의 춤','더 오래, 더 넓게 회전'],
 ['dx_throw','daxe','양날도끼 투척','#ff8a50','axethrow',{dmg:1.05},'양날도끼를 던졌다 회수한다','쌍날 회오리 투척','양날도끼 여러 개가 휘돌아온다'],
 ['dx_quake2','daxe','피의 전장','#d03030','tm_curse',{dmg:1},'발밑에 피의 결계를 펼쳐 적을 태운다','학살의 전장','거대한 피의 결계'],
 ['dx_cross','daxe','쌍날 십자','#ff6050','gs_cross',{dmg:1},'양날도끼로 X자를 그어 벤다','도살의 십자','거대한 X자 참격'],
 ['dx_combo','daxe','난도질','#ff5a40','ax_double',{dmg:1},'양날도끼로 연속해서 내려찍는다','피의 난도질','광역 연속 난도질'],
 ['dx_slam','daxe','양날 휘두르기','#ff6040','gs_cleave',{dmg:1},'양날도끼를 크게 휘둘러 넓게 벤다','양날 대참격','앞뒤를 동시에 가르는 참격'],
 ['dx_war','daxe','피의 연쇄','#ff5050','bolt',{dmg:1},'도끼의 피가 적 사이로 튄다','피의 폭주','길게 이어지는 피의 연쇄'],
 ['bw_pierce','bow','관통 일섬','#c0f0a0','sp_prism',{dmg:1},'힘껏 당긴 화살이 빛줄기처럼 일직선으로 꿰뚫는다','천궁 일섬','굵고 긴 관통 일섬'],
 ['bw_fire','bow','폭발 화살','#ff9a50','fire',{dmg:1},'맞으면 터지는 폭발 화살','화염 폭발 화살','거대한 폭발 화살'],
 ['bw_rainfire','bow','바람 화살 회오리','#a0f0c0','tornado',{dmg:1},'바람을 두른 화살이 회오리가 되어 나아간다','폭풍 화살','회오리 여러 개'],
 ['bw_wolf','bow','사냥 늑대','#a0c090','wolves',{dmg:1},'함께 사냥하는 늑대를 부른다','사냥 무리','늑대 무리를 부른다'],
 ['bw_snare','bow','올가미 화살 덫','#c0d080','trap',{dmg:1},'밟으면 터지는 올가미 덫을 깐다','사냥터','덫 여러 개가 연쇄 폭발'],
 ['bw_star','bow','수호 화살','#e0f0ff','runes',{dmg:1},'떠다니는 화살들이 몸 주위를 돈다','화살 궤도진','화살 여러 개가 궤도를 돈다'],
 ['xb_twin','xbow','레일 볼트','#d0c090','sp_prism',{dmg:1},'볼트를 가속해 일직선으로 꿰뚫는다','관통 레일 볼트','굵고 긴 레일 볼트'],
 ['xb_poison','xbow','독 볼트','#90e050','flask',{dmg:1},'맞은 자리에 독 웅덩이를 남기는 볼트','역병 볼트','넓은 독 웅덩이 여러 개'],
 ['xb_rain','xbow','볼트 세례','#c0a070','rain',{dmg:.95},'적 무리 위로 볼트를 쏟아붓는다','볼트 폭우','볼트 폭우'],
 ['xb_spike','xbow','가시 폭발','#b0a070','sp_nova',{dmg:1},'주변으로 가시 파편을 터뜨린다','가시 폭풍','넓은 가시 폭발'],
 ['xb_ice','xbow','서리 지대','#a0e0ff','blizzard',{dmg:1},'얼음 볼트를 흩뿌려 서리 지대를 만든다','영구 서리 지대','넓은 서리 지대'],
 ['xb_tower','xbow','사냥개','#c0a080','wolves',{dmg:1},'적을 물어뜯는 사냥개를 부른다','사냥개 무리','사냥개 무리를 부른다'],
 ['ar_heavy','arb','관통 포격','#e0c090','sp_prism',{dmg:1},'쇠뇌탄을 일직선으로 쏘아 꿰뚫는다','공성 관통 포격','굵고 긴 관통 포격'],
 ['ar_spread','arb','산탄 폭발','#d0b080','nova',{dmg:1},'발밑에서 산탄을 터뜨려 주변을 밀어낸다','대산탄 폭발','넓은 산탄 폭발'],
 ['ar_fire','arb','화염 지대','#ff8040','tm_plague',{dmg:1},'소이 볼트로 적 무리 아래 불을 붙인다','소각 지대','넓은 화염 지대'],
 ['ar_chain','arb','연쇄 폭약','#ffb060','xb_chainbolt',{dmg:1},'적 사이를 이어 터지는 폭약','연쇄 대폭발','폭약이 길게 이어져 터진다'],
 ['ar_mine','arb','폭약 지뢰','#e09050','trap',{dmg:1},'밟으면 터지는 폭약을 깐다','지뢰밭','폭약 여러 개가 연쇄 폭발'],
 ['ar_rain','arb','폭약 선','#e09050','ax_quake',{dmg:1},'폭약을 일렬로 깔아 차례로 터뜨린다','폭약 대열','길게 이어지는 폭약 대열'],
 ['tm_dark','tome','저주 폭탄','#a070ff','flask',{dmg:1},'던진 자리에 저주 웅덩이를 남긴다','역병 저주탄','넓은 저주 웅덩이 여러 개'],
 ['tm_wraith','tome','원혼 소용돌이','#b0a0e0','tornado',{dmg:1},'원혼이 소용돌이가 되어 적을 휩쓴다','원혼 폭풍','소용돌이 여러 개'],
 ['tm_nova','tome','망령의 낙하','#9070d0','sh_holy',{dmg:1},'하늘에서 망령이 적에게 떨어진다','망령의 비','망령 여러 개가 쏟아진다'],
 ['tm_rot','tome','부패의 오라','#80b060','aura',{dmg:1},'주변 적을 썩게 만드는 오라','역병 군주의 오라','거대한 부패 오라'],
 ['tm_soul','tome','영혼 고리','#c0a0ff','runes',{dmg:1},'원혼 구슬이 몸 주위를 돈다','영혼 궤도','원혼 여러 개가 돈다'],
 ['tm_pit','tome','망자의 균열','#9080c0','ax_quake',{dmg:1},'땅을 갈라 망자의 손이 솟아오르게 한다','심연의 구렁','길게 이어지는 균열'],
 ['sp_orb2','sphere','비전 폭탄','#90a0ff','fire',{dmg:1},'맞으면 터지는 비전 구체','비전 대폭탄','거대한 비전 폭발'],
 ['sp_star','sphere','비전 소용돌이','#c0c8ff','tornado',{dmg:1},'비전 소용돌이를 날려 적을 휩쓴다','비전 폭풍','소용돌이 여러 개'],
 ['sp_ring','sphere','룬 지뢰','#b0b0ff','trap',{dmg:1},'밟으면 터지는 비전 룬을 새긴다','룬 지뢰밭','룬 여러 개가 연쇄로 터진다'],
 ['sp_lance','sphere','비전 포탑','#b0c0ff','xb_turret',{dmg:1},'비전 탄을 쏘는 수정 포탑을 세운다','수정 요새','포탑 여러 기'],
 ['sp_moons','sphere','비전 연쇄','#a0b0ff','bolt',{dmg:1},'비전 에너지가 적 사이를 튄다','비전 사슬','길게 이어지는 비전 연쇄'],
 ['sp_void','sphere','공허의 오라','#8060c0','aura',{dmg:1},'몸 주변 적을 공허로 갉아먹는다','공허의 심장','거대한 공허 오라'],
 ['st_firewave','staff','불꽃 소용돌이','#ff7030','gs_whirl',{dmg:.95},'몸 주위로 불꽃 소용돌이를 두른다','업화 소용돌이','더 넓고 오래 타는 소용돌이'],
 ['st_icelance','staff','얼음 회오리','#a0e0ff','tornado',{dmg:1},'얼음 회오리를 날려 적을 얼린다','빙하 폭풍','얼음 회오리 여러 개'],
 ['st_chainfire','staff','화염 토템','#ff9050','xb_turret',{dmg:1},'불꽃을 쏘는 토템을 세운다','업화 토템','토템 여러 기'],
 ['st_snow','staff','서리 결정 궤도','#d0f0ff','runes',{dmg:1},'서리 결정이 몸 주위를 돈다','빙결 궤도','서리 결정 여러 개가 돈다'],
 ['st_lava','staff','용암 룬','#ff5020','trap',{dmg:1},'밟으면 용암이 솟는 룬을 새긴다','용암 룬진','룬 여러 개가 연쇄로 터진다'],
 ['st_frostaura','staff','빙결 오라','#90d0ff','aura',{dmg:1},'주변 적을 얼려 느리게 하는 오라','혹한의 심장','거대한 빙결 오라']
 ];
 for(const [id,wt,name,col,tpl,m,d,en,ed] of NS){if(!T[tpl]||T[id])continue;TW(id,wt,name,col,T[tpl].type,cloneBase(tpl,m),[d],T[tpl].icon);const req=REQ[ri++%REQ.length];TE(id+'_x',id,req,en,col,T[tpl].type,cloneEvo(tpl,m),ed);}
 /* 계열 융합: 새 스킬 둘씩 (총 20) */
 const FS=[['gs_f_storm',['gs_storm','gs_throw'],'gsword','검의 폭풍우','#ffc090'],['gs_f_quake',['gs_shatter','gs_rift'],'gsword','대지 붕괴의 검','#ffa070'],
  ['sh_f_light',['sh_chain','sh_rays'],'sns','성광의 심판','#fff8d0'],['sh_f_guard',['sh_spin','sh_bulwark'],'sns','불굴의 방패진','#f0e0a0'],
  ['ax_f_blood',['ax_chain','ax_bloodaxe'],'axe','피의 사슬 폭풍','#ff6060'],['ax_f_beast',['ax_roar','ax_ground'],'axe','야수의 대지','#ffa070'],
  ['dx_f_whirl',['dx_throw','dx_war'],'daxe','양날 폭풍','#ff9070'],['dx_f_slaughter',['dx_combo','dx_slam'],'daxe','학살자의 분노','#ff5040'],
  ['bw_f_fire',['bw_fire','bw_rainfire'],'bow','불사조의 비','#ffa060'],['bw_f_hunt',['bw_wolf','bw_star'],'bow','별의 사냥','#e0f0d0'],
  ['xb_f_plague',['xb_poison','xb_rain'],'xbow','역병 세례','#a0e060'],['xb_f_fort',['xb_spike','xb_tower'],'xbow','가시 요새','#d0b080'],
  ['ar_f_burn',['ar_fire','ar_chain'],'arb','소각 연쇄','#ff9050'],['ar_f_field',['ar_mine','ar_rain'],'arb','폭약 지대','#e0a060'],
  ['tm_f_dead',['tm_wraith','tm_pit'],'tome','망자의 군세','#b0a0e0'],['tm_f_soul',['tm_dark','tm_soul'],'tome','영혼 폭풍','#c0a0ff'],
  ['sp_f_star',['sp_star','sp_ring'],'sphere','별무리 폭발','#d0d8ff'],['sp_f_void',['sp_lance','sp_void'],'sphere','공허의 창','#a080e0'],
  ['st_f_inferno',['st_firewave','st_lava'],'staff','업화의 대지','#ff6030'],['st_f_frost',['st_snow','st_frostaura'],'staff','영원한 겨울왕','#c0f0ff']];
 const desc2=(a,b)=>`${T[a].name}과(와) ${T[b].name}이(가) 하나로`;
 for(const [id,from,wt,name,col] of FS){if(!T[from[0]]||!T[from[1]]||T[id])continue;const e=T[from[0]+'_x'];const o={};for(const k in e.lv[0]){const v=e.lv[0][k];o[k]=typeof v==='number'&&(k in MK)?v*1.35:v;}FN(id,from,wt,name,col,e.type,o,desc2(from[0],from[1])+' · 더 강하게');}
})();
/* v0.9.67 추가 조정: 새 스킬 포함 같은 등급 중앙값의 2배를 넘는 스킬만 2배로 */
const SKILL_TUNE2={"wolves":0.83,"falcon":0.55,"tm_skull":0.58,"dx_ancients":0.51,"gs_wall":0.97,"bw_wolf":0.72,"wolves_x":0.72,"falcon_x":0.45,"snipe_x":0.94,"tm_skull_x":0.54,"ax_rupture_x":0.86,"dx_ancients_x":0.48,"ar_ap_x":0.78,"st_meteorite_x":0.97,"bw_wolf_x":0.54,"tm_f_lich":0.95,"ax_bloodaxe":0.55,"xb_tower":0.68,"ax_bloodaxe_x":0.48,"xb_tower_x":0.57,"bw_f_hunt":0.63};/* 소환수는 v0.9.39 강화를 살려 중앙값 3배까지 허용 */
for(const id in SKILL_TUNE2){const w=WEAPONS[id];if(!w||!w.lv)continue;for(const l of w.lv)for(const k of ['dmg','dps','pool','bleed','zap'])if(l[k])l[k]*=SKILL_TUNE2[id];}
/* v0.9.87 새 동작 '찌르기'(소울스톤 서바이버의 Thrust 참고): 가장 가까운 적 쪽으로 좁고 긴 직선을 꿰뚫는다. 대검·검방패·지팡이에 2·2·1개 + 진화 */
TW('gs_pierce','gsword','관통 찌르기','#ffd08a','thrust',{cd:[1.6,1.5,1.4,1.3,1.15],n:1,dmg:[34,40,48,56,70],len:[190,200,210,225,245],w:[18,18,20,20,24],kb:240},['대검으로 앞을 길게 꿰뚫는다','피해량 증가','사거리 증가','피해량·폭 증가','재사용 단축 · 피해량 대폭 증가'],'spear');
TE('gs_pierce_x','gs_pierce','fury','용살 관통','#ffe0a0','thrust',{cd:1.1,n:3,dmg:78,len:270,w:26,kb:300,spread:.22},'세 갈래로 꿰뚫는 용 사냥꾼의 찌르기');
TW('gs_flamethrust','gsword','화염 돌파','#ff7a3a','thrust',{cd:[2.2,2.1,2,1.85,1.7],n:[2,2,3,3,3],dmg:[22,25,29,34,41],len:[170,175,185,195,210],w:16,kb:180,spread:.3},['불붙은 대검으로 두 번 찌른다','피해량 증가','찌르기 3회','피해량 증가','재사용 단축 · 피해량 증가'],'spear');
TE('gs_flamethrust_x','gs_flamethrust','might','업화 돌파','#ff9a4a','thrust',{cd:1.5,n:5,dmg:50,len:230,w:20,kb:200,spread:.26},'업화를 두른 다섯 갈래 찌르기');
TW('sh_lance','sns','성창 찌르기','#fff0a0','thrust',{cd:[1.7,1.6,1.5,1.4,1.25],n:1,dmg:[32,38,44,52,66],len:[200,210,220,235,255],w:[16,16,18,18,22],kb:260},['빛의 창으로 앞을 꿰뚫는다','피해량 증가','사거리 증가','피해량·폭 증가','재사용 단축 · 피해량 대폭 증가'],'spear');
TE('sh_lance_x','sh_lance','armor','심판의 성창','#fff6c0','thrust',{cd:1.2,n:3,dmg:74,len:280,w:24,kb:300,spread:.2},'성스러운 창 세 자루가 동시에 꿰뚫는다');
TW('sh_riposte','sns','반격 찌르기','#d8d0c0','thrust',{cd:[1.3,1.25,1.2,1.1,1],n:[2,2,2,3,3],dmg:[18,21,25,28,34],len:[140,145,150,160,170],w:14,kb:160,spread:.35},['방패로 막고 검으로 두 번 찌른다','피해량 증가','사거리 증가','찌르기 3회','재사용 단축 · 피해량 증가'],'spear');
TE('sh_riposte_x','sh_riposte','vigor','철벽 반격','#e8e0d0','thrust',{cd:.9,n:4,dmg:38,len:190,w:18,kb:200,spread:.3},'네 번의 빠른 반격 찌르기');
TW('st_icelance','staff','얼음 창','#9fd8ff','thrust',{cd:[1.8,1.7,1.6,1.5,1.35],n:1,dmg:[30,36,42,50,62],len:[220,230,240,255,275],w:[16,16,18,18,22],kb:120,slow:1},['지팡이 끝에서 얼음 창을 뻗어 꿰뚫고 얼린다','피해량 증가','사거리 증가','피해량·폭 증가','재사용 단축 · 피해량 대폭 증가'],'spear');
TE('st_icelance_x','st_icelance','wisdom','빙하 창','#c0e8ff','thrust',{cd:1.3,n:3,dmg:70,len:300,w:24,kb:140,slow:1.5,spread:.2},'세 갈래 빙하 창이 꿰뚫고 얼린다');
/* v0.9.29 쿨타임·사거리·범위 상한: 만렙 기준 지나치게 짧거나 넓은 값만 자름(등급별). 값이 상한 안이면 그대로 */
const SKILL_LIMIT={base:{cd:.7,rad:170,aoe:95,len:320,size:26},evo:{cd:.55,rad:200,aoe:120,len:420,size:34},fusion:{cd:.55,rad:200,aoe:120,len:420,size:34}};/* v0.9.35에서 범위 상한 추가 축소 */
for(const id in WEAPONS){const w=WEAPONS[id],L=SKILL_LIMIT[w.tier];if(!L||!w.lv)continue;for(const l of w.lv){if(l.cd&&l.cd<L.cd)l.cd=L.cd;for(const k of ['rad','aoe','len','size'])if(l[k]>L[k])l[k]=L[k];}}
/* v0.9.35 쿨타임 +25%, 사거리(len·range) −20%, 투사체 수명 −15%, 지속시간(dur·pdur) −25%. 적을 고르는 반경도 화면 전체 → SKR */
const SKILL_SCALE={cd:1.25,len:.8,range:.8,life:.85,dur:.75,pdur:.75,rad:.85,aoe:.85,pool:1};const SKR=420;
for(const id in WEAPONS){const w=WEAPONS[id];if(!w.lv)continue;for(const l of w.lv)for(const k in SKILL_SCALE)if(typeof l[k]==='number')l[k]*=SKILL_SCALE[k];}
/* v0.9.44 컨셉 정리: 무기·직업과 안 맞는 이름·모양 교체, 중복 이름 정리 (수치·동작은 그대로) */
const RENAME={
 sh_holybolt:['빛의 참격','검을 휘둘러 적을 꿰뚫는 빛의 검기를 날린다','wave','#ffe07a'],
 sh_holybolt_x:['신성 참격','관통하며 터지는 빛의 검기 5줄기','wave','#ffe07a'],
 axethrow_x:['뇌신의 도끼','번개 두른 도끼 5개 · 적중 시 폭발','axe'],
 ar_rocket:['폭약 볼트','멀리 날아가 터지는 폭약 쇠뇌탄'],
 ar_rocket_x:['폭약 볼트 세례','폭약 볼트 5발을 넓게 퍼뜨린다'],
 ar_mortar:['곡사 폭약 쇠뇌','폭약 볼트를 높이 쏘아 적 위치에 떨어뜨린다'],
 ar_mortar_x:['곡사 집중 사격','폭약 볼트 10발 집중 낙하'],
 ar_cluster:['산개 폭약탄','적 무리 위에서 흩어져 터지는 폭약 쇠뇌탄'],
 ar_cluster_x:['불타는 산개탄','산개 폭약탄 7발 · 불타는 대지'],
 ar_f_siege:['공성 쇠뇌 포격','폭약 볼트 8발이 쏟아진다'],
 ar_ap:['철갑 볼트','강한 적을 꿰뚫고 갑옷을 부숴 취약하게 만든다'],
 ar_ap_x:['파쇄 철갑 볼트','취약을 거는 철갑 볼트 3연발'],
 ar_artillery_x:['발리스타 요새','3연발 폭발 발리스타 3기'],
 runes_x:['비전 룬 방벽','룬 8개가 거대한 방벽을 이룬다'],
 bw_volley_x:['천공의 화살 부채','화살 24발이 사방으로 쏟아진다'],
 st_chill_x:['혹한의 고리','넓은 범위를 통째로 얼린다'],
 gs_execute_x:['처형자의 심판','처형 대검 4자루를 연달아 내리꽂는다'],
 sh_aura_x:['수호의 성역','거대한 성역 · 받는 피해 -25% · 적 둔화']
};
/* v0.9.71 컨셉 중복 정리: 도약 내려찍기(분쇄 강타와 같은 내려찍기), 심판의 망치(검방패와 안 맞는 망치), 분쇄 충격파(대지 강타·피의 분노와 같은 충격파)는 제외 */
for(const id of ['gs_leap','gs_leap_x','sh_judg','sh_judg_x','dx_crush','dx_crush_x'])if(WEAPONS[id])WEAPONS[id].tier='off';
/* v0.9.81 광전사 무기 3종: 도끼 + 양날도끼 → 쌍도끼. 같은 동작이 겹치던 13개는 빼고 18개만 남김(동작마다 하나, 원소가 다른 소환·파동은 둘) */
{const KEEP=['axe','dx_throw','ax_rend','dx_combo','ax_rupture','dx_cross','ax_quake','dx_quake2','ax_bloodaxe','dx_ancients','ax_roar','dx_reap','dx_blood','whirl','quake','dx_bloodrage','dx_cyclone','ax_hook'];
 for(const w of Object.values(WEAPONS)){if(w.wt!=='axe'&&w.wt!=='daxe')continue;w.wt='axe';if(w.tier==='base'&&!KEEP.includes(w.id))w.tier='off';}
 for(const w of Object.values(WEAPONS)){if(w.tier==='evo'&&WEAPONS[w.from]&&WEAPONS[w.from].tier==='off')w.tier='off';if(w.tier==='fusion'&&w.from.some(f=>!WEAPONS[f]||WEAPONS[f].tier==='off'))w.tier='off';}
 if(WEAPONS.dx_throw)WEAPONS.dx_throw.name='쌍도끼 투척';}
/* v0.9.86 쌍도끼 융합 +2(3 → 5, 다른 무기 4~5와 맞춤) */
FN('ax_f_twinstorm',['dx_throw','dx_cyclone'],'axe','쌍도끼 폭풍','#ff8a50','tornado',{cd:1.6,n:4,dmg:26,dur:5,size:56,spd:170,pull:60},'던진 쌍도끼가 피의 회오리 넷이 되어 휩쓴다');
FN('ax_f_execution',['dx_reap','ax_rupture'],'axe','쌍도끼 처형','#ff3050','strike',{cd:.9,n:6,dmg:43,aoe:64,delay:.3,look:'slam',bleed:.5},'쌍도끼 여섯 번 내려찍기 · 맞은 적은 크게 출혈');/* 군중 측정 3.06배 → 피해 88→43(1.57배) */
for(const id in WEAPONS){const w=WEAPONS[id];if(w.tier==='fusion'&&(w.from||[]).some(f=>!WEAPONS[f]||WEAPONS[f].tier==='off'))w.tier='off';}
for(const id in RENAME){const w=WEAPONS[id];if(!w)continue;const [n,d,look,col]=RENAME[id];w.name=n;if(w.desc&&w.desc.length)w.desc[0]=d;if(look&&w.lv)for(const l of w.lv)l.look=look;if(col)w.col=col;}
const PASSIVES={
 vigor:{name:'강철 심장',col:'#ff6b6b',desc:'최대 체력 +20',ap:(s,l)=>{s.maxHp+=20*l}},
 swift:{name:'바람의 발',col:'#9be38a',desc:'이동 속도 +8%',ap:(s,l)=>{s.speed*=1+.08*l}},
 might:{name:'분노',col:'#ff8a3a',desc:'공격력 +12%',ap:(s,l)=>{s.dmg*=1+.12*l}},
 haste:{name:'시간의 룬',col:'#c9a0ff',desc:'재사용 대기 -5%',ap:(s,l)=>{s.cd*=1-.05*l}},
 reach:{name:'확장',col:'#8fd8ff',desc:'공격 범위 +7%',ap:(s,l)=>{s.area*=1+.07*l}},
 greed:{name:'자력',col:'#ffd24a',desc:'획득 반경 +25%',ap:(s,l)=>{s.magnet*=1+.25*l}},
 fury:{name:'약점 간파',col:'#ffe34d',desc:'치명타 확률 +5%',ap:(s,l)=>{s.crit+=.05*l}},
 critd:{name:'처형자',col:'#ff4060',desc:'치명타 피해 +20%',ap:(s,l)=>{s.critMul+=.2*l}},
 leech:{name:'피의 갈증',col:'#e0483a',desc:'흡혈 +0.1% (초당 회복은 최대 체력의 1.5%까지)',ap:(s,l)=>{s.lifesteal+=.001*l}},
 armor:{name:'철갑',col:'#a8b0c0',desc:'방어력 +3',ap:(s,l)=>{s.armor+=3*l}},
 regen:{name:'재생',col:'#7ae07a',desc:'초당 체력 재생 +0.6',ap:(s,l)=>{s.regen+=.6*l}},
 wisdom:{name:'지혜',col:'#80c0ff',desc:'경험치 획득 +10%',ap:(s,l)=>{s.xp*=1+.1*l}},
 split:{name:'분열의 룬',col:'#ffa0e0',desc:'모든 투사체 +1',max:2,ap:(s,l)=>{s.proj+=l}},
 ultc:{name:'영웅의 혼',col:'#ffcf40',desc:'궁극기 충전 +15%',ap:(s,l)=>{s.ultg*=1+.15*l}}
};
/* v0.9.67 공용 패시브 22개 · 직업 패시브 직업당 10개(cls). 하이리스크 하이리턴은 desc에 '위험' 표시 */
const PX=(id,name,col,desc,ap,o={})=>{PASSIVES[id]=Object.assign({name,col,desc,ap},o);if(!ICON[id])ICON[id]=ICON[o.ic||'might']||ICON.soul;};
PX('hide','단단한 피부','#b0a890','방어력 +2',(s,l)=>{s.armor+=2*l},{ic:'armor'});
PX('giant','거인의 힘','#ff9a60','공격력 +6% · 최대 체력 +10',(s,l)=>{s.dmg*=1+.06*l;s.maxHp+=10*l},{ic:'might'});
PX('quick','신속한 손','#c9a0ff','재사용 대기 -3%',(s,l)=>{s.cd*=1-.03*l},{ic:'haste'});
PX('eye','날카로운 눈','#ffe34d','치명타 확률 +3%',(s,l)=>{s.crit+=.03*l},{ic:'fury'});
PX('oath','피의 맹세','#ff4060','치명타 피해 +12%',(s,l)=>{s.critMul+=.12*l},{ic:'critd'});
PX('rune','광역의 룬','#8fd8ff','공격 범위 +4%',(s,l)=>{s.area*=1+.04*l},{ic:'reach'});
PX('magnet','자석 반지','#ffd24a','획득 반경 +15%',(s,l)=>{s.magnet*=1+.15*l},{ic:'greed'});
PX('sage','현자의 서','#80c0ff','경험치 획득 +6%',(s,l)=>{s.xp*=1+.06*l},{ic:'wisdom'});
PX('grit','불굴','#a8b0c0','받는 피해 -4%',(s,l)=>{s.taken*=1-.04*l},{ic:'armor'});
PX('moss','재생의 이끼','#7ae07a','초당 체력 재생 +0.4',(s,l)=>{s.regen+=.4*l},{ic:'regen'});
PX('wind','바람걸음','#9be38a','이동 속도 +4%',(s,l)=>{s.speed*=1+.04*l},{ic:'swift'});
PX('saga','영웅담','#ffcf40','궁극기 충전 +8%',(s,l)=>{s.ultg*=1+.08*l},{ic:'ultc'});
PX('ember','폭발 유산','#ff7040','처치 시 3% 확률로 폭발',(s,l)=>{s.boom+=.03*l},{ic:'might'});
PX('charm','수호의 부적','#c0c8d8','최대 체력 +15 · 방어력 +1',(s,l)=>{s.maxHp+=15*l;s.armor+=l},{ic:'vigor'});
PX('madness','광기 (위험)','#ff3030','공격력 +10% · 받는 피해 +5%',(s,l)=>{s.dmg*=1+.1*l;s.taken*=1+.05*l},{ic:'might'});
PX('glass','유리 대포 (위험)','#ff80a0','공격력 +15% · 최대 체력 -8%',(s,l)=>{s.dmg*=1+.15*l;s.maxHp*=1-.08*l},{ic:'critd'});
PX('focus','집중','#d0c0ff','치명타 확률 +2% · 재사용 대기 -2%',(s,l)=>{s.crit+=.02*l;s.cd*=1-.02*l},{ic:'fury'});
PX('reaper','수확자','#c0e080','경험치 +4% · 획득 반경 +10%',(s,l)=>{s.xp*=1+.04*l;s.magnet*=1+.1*l},{ic:'wisdom'});
PX('wall','철벽 (위험)','#8890a0','방어력 +3 · 이동 속도 -2%',(s,l)=>{s.armor+=3*l;s.speed*=1-.02*l},{ic:'armor'});
PX('fang','흡혈 송곳니','#e0483a','흡혈 +0.05%',(s,l)=>{s.lifesteal+=.0005*l},{ic:'leech'});
PX('heart','분노의 심장','#ff7a50','공격력 +4% · 치명타 확률 +1%',(s,l)=>{s.dmg*=1+.04*l;s.crit+=.01*l},{ic:'might'});
PX('blood','야수의 혈통','#e08070','최대 체력 +25 · 재생 +0.2',(s,l)=>{s.maxHp+=25*l;s.regen+=.2*l},{ic:'vigor'});
const CP=(cls,list)=>list.forEach(([id,name,col,desc,ap,ic,max])=>PX(id,name,col,desc,ap,{cls,ic,max}));
CP('warrior',[['w_echo','함성의 메아리','#ff8a50','광전사 · 공격력 +5% · 받는 피해 -2%',(s,l)=>{s.dmg*=1+.05*l;s.taken*=1-.02*l},'might'],['w_plate','두꺼운 갑주','#a8b0c0','광전사 · 방어력 +2',(s,l)=>{s.armor+=2*l},'armor'],['w_frenzy','피의 광란','#ff3a3a','광전사 · 흡혈 +0.06%',(s,l)=>{s.lifesteal+=.0006*l},'leech'],['w_will','불굴의 의지','#ff6b6b','광전사 · 최대 체력 +20',(s,l)=>{s.maxHp+=20*l},'vigor'],['w_butcher','도살자','#ff4060','광전사 · 치명타 피해 +15%',(s,l)=>{s.critMul+=.15*l},'critd'],['w_march','진격','#9be38a','광전사 · 이동 속도 +4%',(s,l)=>{s.speed*=1+.04*l},'swift'],['w_shield','방패술','#c0c8d0','광전사 · 받는 피해 -5%',(s,l)=>{s.taken*=1-.05*l},'armor'],['w_drum','전쟁의 북','#ffcf40','광전사 · 궁극기 충전 +10%',(s,l)=>{s.ultg*=1+.1*l},'ultc'],['w_muscle','근육 기억','#c9a0ff','광전사 · 재사용 대기 -3%',(s,l)=>{s.cd*=1-.03*l},'haste'],['w_sweep','휩쓸기','#8fd8ff','광전사 · 공격 범위 +5%',(s,l)=>{s.area*=1+.05*l},'reach']]);
CP('ranger',[['r_hawk','매의 눈','#ffe34d','사냥꾼 · 치명타 확률 +4%',(s,l)=>{s.crit+=.04*l},'fury'],['r_light','가벼운 발','#9be38a','사냥꾼 · 이동 속도 +5%',(s,l)=>{s.speed*=1+.05*l},'swift'],['r_instinct','사냥꾼의 직감','#ff4060','사냥꾼 · 치명타 피해 +15%',(s,l)=>{s.critMul+=.15*l},'critd'],['r_drill','연사 훈련','#c9a0ff','사냥꾼 · 재사용 대기 -4%',(s,l)=>{s.cd*=1-.04*l},'haste'],['r_quiver','추가 화살통','#ffa0e0','사냥꾼 · 모든 투사체 +1',(s,l)=>{s.proj+=l},'split',1],['r_trapper','덫 장인','#ff7040','사냥꾼 · 처치 시 4% 확률 폭발',(s,l)=>{s.boom+=.04*l},'might'],['r_wild','야생의 회복','#7ae07a','사냥꾼 · 초당 체력 재생 +0.5',(s,l)=>{s.regen+=.5*l},'regen'],['r_cloak','그림자 망토','#a8b0c0','사냥꾼 · 받는 피해 -4%',(s,l)=>{s.taken*=1-.04*l},'armor'],['r_loot','노획자','#ffd24a','사냥꾼 · 획득 반경 +20% · 경험치 +4%',(s,l)=>{s.magnet*=1+.2*l;s.xp*=1+.04*l},'greed'],['r_gale','바람의 축복','#8fd8ff','사냥꾼 · 공격 범위 +4%',(s,l)=>{s.area*=1+.04*l},'reach']]);
CP('mage',[['m_lore','비전 지식','#ff8a3a','마법사 · 공격력 +6%',(s,l)=>{s.dmg*=1+.06*l},'might'],['m_inscribe','룬 각인','#8fd8ff','마법사 · 공격 범위 +5%',(s,l)=>{s.area*=1+.05*l},'reach'],['m_warp','시간 왜곡','#c9a0ff','마법사 · 재사용 대기 -4%',(s,l)=>{s.cd*=1-.04*l},'haste'],['m_barrier','마나 방벽','#80c0ff','마법사 · 최대 체력 +15 · 방어력 +1',(s,l)=>{s.maxHp+=15*l;s.armor+=l},'vigor'],['m_focus','원소 집중','#ffe34d','마법사 · 치명타 확률 +3%',(s,l)=>{s.crit+=.03*l},'fury'],['m_ruin','파괴의 의지','#ff4060','마법사 · 치명타 피해 +15%',(s,l)=>{s.critMul+=.15*l},'critd'],['m_siphon','영혼 흡수','#e0483a','마법사 · 흡혈 +0.05%',(s,l)=>{s.lifesteal+=.0005*l},'leech'],['m_echo','룬 공명','#ffcf40','마법사 · 궁극기 충전 +12%',(s,l)=>{s.ultg*=1+.12*l},'ultc'],['m_medit','명상','#7ae07a','마법사 · 초당 체력 재생 +0.5',(s,l)=>{s.regen+=.5*l},'regen'],['m_missile','비전 증폭','#ffa0e0','마법사 · 모든 투사체 +1',(s,l)=>{s.proj+=l},'split',1]]);

/* v0.9.93 초반 스킬 격차 보정: Lv.1 군중 처치 속도(허수아비 60마리 20초)를 중앙값 쪽으로 당김. 배수 = (중앙값 대비 비율)^-0.6, 0.6~2.5배. Lv.1 전부, Lv.2 75%, Lv.3 50%, Lv.4 25%만 적용, Lv.5부터 그대로 */
/* 같은 버전: 기본 공격 격차(허수아비 군중 기준 대검·도끼·쇠뇌 약 1,150 vs 활 110·마법서 49) → 근접 -20%, 원거리 화살 수·관통·폭발·피해 상향 */
const EARLY_SK={"axe":0.6,"runes":1.56,"arrow":2.5,"fire":1.21,"flask":0.76,"bolt":2.5,"smite":0.72,"nova":0.78,"quake":0.7,"meteor":1.21,"aura":1.1,"wolves":0.6,"tornado":0.75,"shards":1.92,"whirl":0.67,"slam":0.69,"fissure":0.69,"rain":1.57,"multishot":2.5,"trap":1.6,"falcon":0.8,"snipe":0.72,"blizzard":1.38,"orb":1.36,"hydra":2.28,"singularity":1.27,"gs_cleave":0.65,"gs_wave":0.72,"sh_throw":0.87,"sh_holy":0.88,"sh_aura":0.8,"ax_rend":0.68,"dx_reap":0.66,"dx_blood":0.6,"bw_phoenix":0.72,"xb_turret":1.7,"xb_net":1.6,"xb_shock":1.8,"ar_barrage":0.75,"ar_cluster":0.71,"ar_ballista":0.7,"ar_mortar":0.69,"tm_missile":2.5,"tm_curse":1.57,"tm_plague":1.84,"sp_nova":1.17,"sp_prism":0.86,"st_storm":1.26,"gs_cross":0.62,"gs_charge":0.7,"gs_blades":0.72,"sh_zeal":0.82,"sh_fist":0.78,"sh_conv":0.77,"ax_hook":0.73,"ax_rupture":0.72,"dx_ancients":0.6,"dx_bloodrage":0.69,"bw_strafe":2.5,"bw_ice":2.5,"bw_guided":2.5,"bw_lightning":2.5,"xb_frag":1.86,"xb_frost":1.39,"xb_fire":1.36,"ar_artillery":0.67,"ar_ap":0.67,"ar_shrapnel":0.73,"tm_corpse":2.5,"tm_siphon":1.35,"tm_spirits":2.5,"sp_kugel":1.29,"sp_astro":1.59,"sp_warp":1.42,"st_frozenorb":1.62,"st_flamewall":1.44,"st_arc":1.91,"st_inferno":0.83,"gs_whirl":0.65,"gs_execute":0.72,"ax_quake":0.68,"dx_cyclone":0.73,"bw_hunter":2.5,"bw_volley":2.41,"xb_pierce":1.59,"ar_rocket":0.69,"ar_sentry":0.69,"tm_bone":1.93,"tm_drain":2.5,"sp_comet":1.19,"sp_gravity":1.56,"st_meteorite":1.3,"st_chill":1.46,"gs_storm":0.76,"gs_throw":0.67,"gs_shatter":0.69,"gs_combo":0.66,"gs_wall":0.6,"gs_rift":0.64,"sh_spin":0.82,"sh_lance":0.83,"sh_rays":0.92,"sh_bulwark":0.66,"ax_bloodaxe":0.61,"ax_roar":0.74,"dx_throw":0.65,"dx_quake2":0.69,"dx_cross":0.64,"dx_combo":0.67,"bw_fire":1.47,"bw_rainfire":2.43,"bw_snare":1.8,"bw_star":2.5,"xb_poison":1.81,"xb_rain":1.44,"xb_spike":1.24,"xb_ice":1.45,"xb_tower":0.84,"ar_heavy":0.65,"ar_spread":0.77,"ar_fire":0.73,"ar_chain":0.68,"ar_mine":0.69,"ar_rain":0.69,"tm_dark":2.5,"tm_wraith":2.5,"tm_nova":1.59,"tm_rot":1.31,"tm_soul":2.5,"tm_pit":1.66,"sp_orb2":1.13,"sp_star":1.4,"sp_lance":1.49,"sp_moons":1.46,"st_firewave":1.08,"st_icelance":1.18,"st_chainfire":1.86,"st_snow":2.0,"st_lava":1.12,"st_frostaura":1.14,"gs_pierce":0.66,"gs_flamethrust":0.66,"sh_riposte":0.78};
for(const id in EARLY_SK){const w=WEAPONS[id];if(!w||!w.lv)continue;const m=EARLY_SK[id];[1,.75,.5,.25].forEach((t,i)=>{const L=w.lv[i];if(!L)return;const k=1+(m-1)*t;for(const f of ['dmg','dps','pool','zap'])if(typeof L[f]==='number')L[f]*=k;});}
const pmax=id=>PASSIVES[id].max||5;
/* v0.9.74 스킬 유형 태그(소울스톤 서바이버의 Skill Type 참고): 동작 유형 + 원소. 유형 숙련·원소 친화 패시브는 그 태그 스킬을 가졌을 때만 등장 */
const SHAPE={whirl:'swing',whip:'swing',combo:'swing',strike:'slam',fissure:'slam',leap:'slam',shot:'proj',boomer:'proj',cross:'proj',chain:'chain',bomb:'bomb',rupture:'bomb',corpse:'bomb',nova:'nova',field:'zone',trap:'zone',tornado:'zone',aura:'aura',orbit:'aura',summon:'summon',turret:'summon',beam:'beam',thrust:'thrust'};
const TAGN={swing:['휘두르기','#ffb070'],slam:['내려찍기','#d0a070'],thrust:['찌르기','#ffd08a'],proj:['투사체','#9be38a'],chain:['연쇄','#8fd8ff'],bomb:['폭발물','#ff8a3a'],nova:['파동','#c9a0ff'],zone:['장판','#7ae07a'],aura:['오라·회전','#ffe34d'],summon:['소환','#d08aff'],beam:['광선','#ff9ad0'],
 fire:['화염','#ff6a2a'],ice:['냉기','#8fd8ff'],light:['번개','#ffe34d'],poison:['독','#7ae07a'],dark:['암흑','#b07aff'],holy:['신성','#fff0a0'],arcane:['비전','#c9a0ff'],phys:['물리','#d8d0c0'],blood:['피','#ff4060']};
const ELRX=[['fire',/화염|불꽃|불타|불의|불길|용암|화산|작열|태양|폭염|화구|불씨|업화|지옥불|연소|홍염|플레어|메테오|운석/],['ice',/냉기|서리|얼음|빙결|빙하|눈보라|혹한|한기|빙판|얼어|빙창|결빙|빙설|동토|극지|빙의|빙벽|설원|영도/],['light',/번개|(?<!쇠)뇌|전격|천둥|벼락|전류|플라즈마|스파크|감전|전하/],['poison',/독|역병|부패|산성|맹독|늪|포자|오염|질병|썩/],['blood',/피의|피 |피를|핏|출혈|혈|흡혈|선혈|도살/],['holy',/신성|성스|빛의|빛 |성광|천벌|심판|축복|성역|천사|성전|광휘|성흔|성상|결계/],['dark',/암흑|어둠|그림자|망령|원혼|망자|해골|죽음|저주|영혼|공허|심연|사령|강령|유령|흑|명계|사신|구울|시체|뼈/],['arcane',/비전|마력|룬|별|성운|마법|비술|차원|시간|중력|운석우|유성|에테르|오브|구체|마나/]];
function skillTags(w){if(!w)return[];if(w._tags)return w._tags;const s=SHAPE[w.type]||'proj',d0=w.desc?w.desc[0]:'';let el='';for(const [k,rx] of ELRX)if(rx.test(w.name)){el=k;break;}if(!el)for(const [k,rx] of ELRX)if(rx.test(d0)){el=k;break;}el=el||'phys';if(el==='phys'&&(w.wt==='tome'||w.wt==='sphere'||w.wt==='staff'))el='arcane';return w._tags=[s,el];}
const tagChip=(t)=>`<i class="stag" style="color:${TAGN[t][1]};border-color:${TAGN[t][1]}55">${TAGN[t][0]}</i>`;
const tagChips=w=>skillTags(w).map(tagChip).join('');
/* 유형 숙련(동작 11종) · 원소 친화(9종): 그 태그 스킬 피해 +8%/단계, 최대 5단계 */
for(const t of ['swing','slam','thrust','proj','chain','bomb','nova','zone','aura','summon','beam'])PX('tg_'+t,TAGN[t][0]+' 숙련',TAGN[t][1],`${TAGN[t][0]} 스킬 피해 +8%`,(s,l)=>{s.tag[t]=(s.tag[t]||0)+.08*l},{ic:'might',tag:t});
for(const t of ['fire','ice','light','poison','dark','holy','arcane','phys','blood'])PX('tg_'+t,TAGN[t][0]+' 친화',TAGN[t][1],`${TAGN[t][0]} 스킬 피해 +8%`,(s,l)=>{s.tag[t]=(s.tag[t]||0)+.08*l},{ic:'reach',tag:t});
/* v0.9.88 스킬 연계(소울스톤 서바이버의 Skill Chain 참고): 한 유형의 스킬이 맞히면 확률로 다른 동작이 공짜로 따라 나감. 연계로 생긴 피해는 다시 연계·원소 효과를 일으키지 않음 */
const CHAIN={swing:{n:'휘두르기 → 찌르기',to:'찌르기',col:'#ffd08a',k:.6},slam:{n:'내려찍기 → 충격파',to:'충격파',col:'#d0a070',k:.5},proj:{n:'투사체 → 폭발',to:'폭발',col:'#ff9a4a',k:.45},summon:{n:'소환 → 번개',to:'연쇄 번개',col:'#ffe34d',k:.4},zone:{n:'장판 → 낙하',to:'낙하 일격',col:'#c9a0ff',k:.6},thrust:{n:'찌르기 → 휘두르기',to:'회전 베기',col:'#ffb070',k:.5}};
function chainProc(e,d){const w=WEAPONS[CUR_SRC];if(!w)return;const sh=skillTags(w)[0],ch=P.stats.chain[sh];if(!ch||Math.random()>=ch)return;const CD=S.chCD||(S.chCD={});if((CD[sh]||0)>S.t)return;CD[sh]=S.t+.25;
 const C=CHAIN[sh],v=d/(P.stats.dmg*BAL.pdmg*(1+(P.lvl-1)*BAL.lvl))*C.k,src=CUR_SRC;CUR_SRC=null;
 try{if(sh==='swing'){const a=Math.atan2(e.y-P.y,e.x-P.x),c=Math.cos(a),sn=Math.sin(a),len=190;query(P.x+c*len/2,P.y+sn*len/2,len/2+60,o=>{const dx=o.x-P.x,dy=o.y-P.y,t=dx*c+dy*sn;if(t<-o.r||t>len+o.r||Math.abs(-dx*sn+dy*c)>16+o.r)return;hit(o,v,{kb:160});});S.fx.push({k:'thrust',x:P.x,y:P.y,a,len,w:16,life:.2,max:.2,color:C.col});}
  else if(sh==='slam'||sh==='thrust'){const R=sh==='slam'?95:110;query(sh==='slam'?e.x:P.x,sh==='slam'?e.y:P.y,R+40,o=>{const cx=sh==='slam'?e.x:P.x,cy=sh==='slam'?e.y:P.y;if((o.x-cx)**2+(o.y-cy)**2<(R+o.r)**2)hit(o,v,{kb:140,fx:cx,fy:cy});});S.fx.push({k:'ring',x:sh==='slam'?e.x:P.x,y:sh==='slam'?e.y:P.y,R,life:.3,max:.3,color:C.col});}
  else if(sh==='proj')explode(e.x,e.y,62,v,C.col,{kb:80});
  else if(sh==='summon')chainFrom(e.x,e.y,3,v,C.col,e);
  else if(sh==='zone')S.strikes.push({x:e.x+rand(-20,20),y:e.y+rand(-20,20),t:.45,max:.45,dmg:v,R:58,look:'smite',col:C.col,kb:80});
 }finally{CUR_SRC=src;}}
for(const sh in CHAIN)PX('ch_'+sh,'연계 · '+CHAIN[sh].n,CHAIN[sh].col,`${TAGN[sh][0]} 스킬이 맞히면 ${CHAIN[sh].to} 발동 확률 +6%`,(s,l)=>{(s.chain||(s.chain={}))[sh]=(s.chain[sh]||0)+.06*l},{ic:'split',tag:sh});
const hasTag=t=>Object.keys(P.weapons||{}).some(id=>skillTags(WEAPONS[id]).includes(t));
function wMul(id){const T=P.stats&&P.stats.tag;if(!T)return 1;let m=1;for(const t of skillTags(WEAPONS[id]))if(T[t])m*=1+T[t];return m;}
/* v0.9.97 융합 확장: 같은 무기 계열의 모든 기본 스킬이 융합 상대를 2개 이상 갖게 자동 조합. 결과 스킬 = 앞 스킬의 진화형 동작 × 1.4 피해, 이름 앞에 뒤 스킬의 원소를 붙여 원소도 물려받음 */
{const ELP={fire:'업화',ice:'혹한',light:'뇌전',poison:'역병',dark:'심연',holy:'성광',arcane:'비전',blood:'혈풍',phys:'강철'};
 const tagsOf=w=>{const sh=SHAPE[w.type]||'proj',txt=w.name+' '+(w.desc?w.desc[0]:'');let el='phys';for(const [k,rx] of ELRX)if(rx.test(w.name)){el=k;break;}if(el==='phys')for(const [k,rx] of ELRX)if(rx.test(txt)){el=k;break;}return [sh,el];};
 const names=new Set(Object.values(WEAPONS).map(w=>w.name));
 for(const wt of Object.keys(WTYPES)){const B=Object.values(WEAPONS).filter(w=>w.tier==='base'&&w.wt===wt).sort((a,b)=>a.id<b.id?-1:1);if(B.length<3)continue;
  const cnt=id=>Object.values(WEAPONS).filter(f=>f.tier==='fusion'&&f.from.includes(id)).length;
  const has=(a,b)=>Object.values(WEAPONS).some(f=>f.tier==='fusion'&&f.from.includes(a)&&f.from.includes(b));
  for(const A of B){let guard=0;while(cnt(A.id)<2&&guard++<4){
    const cand=B.filter(x=>x!==A&&!has(A.id,x.id)).sort((x,y)=>(cnt(x.id)-cnt(y.id))||((tagsOf(x)[0]===tagsOf(A)[0])-(tagsOf(y)[0]===tagsOf(A)[0]))||((tagsOf(x)[1]===tagsOf(A)[1])-(tagsOf(y)[1]===tagsOf(A)[1]))||(x.id<y.id?-1:1));
    const Bk=cand[0];if(!Bk)break;
    const ev=Object.values(WEAPONS).find(x=>x.tier==='evo'&&x.from===A.id);const src=ev?ev.lv[0]:A.lv[A.lv.length-1];const o=Object.assign({},src);
    for(const f of ['dmg','dps','pool','zap'])if(typeof o[f]==='number')o[f]*=ev?1.4:2;
    const el=tagsOf(Bk)[1];let nm=ELP[el]+' '+(ev?ev.name:A.name);if(names.has(nm))nm=nm+' · '+TAGN[tagsOf(Bk)[0]][0];if(names.has(nm))continue;names.add(nm);
    const id='fx_'+A.id+'__'+Bk.id;defW(id,nm,Bk.col,A.type,o,[`${A.name}와(과) ${Bk.name}의 융합 · ${(ev||A).desc[0]}`],{tier:'fusion',from:[A.id,Bk.id],icon:A.icon});REF(id,[A.id,Bk.id],wt);WEAPONS[id].gen=1;WEAPONS[id]._tags=[tagsOf(A)[0],el];}}}}
/* v0.9.97 자동 융합 피해 보정(군중 측정): 기존 융합 중앙값의 1.5배 초과는 1.5배로(소환·포탑은 3배), 0.6배 미만은 0.7배까지(최대 ×3) */
const GEN_TUNE={"fx_fissure__gs_flamethrust":3,"fx_fissure__gs_wall":3,"fx_gs_blades__gs_combo":1.96,"fx_gs_cleave__gs_execute":0.92,"fx_gs_combo__gs_whirl":0.93,"fx_gs_throw__gs_whirl":0.91,"fx_gs_wave__slam":0.83,"fx_sh_aura__sh_dome":1.17,"fx_sh_bash__sh_fist":2.01,"fx_sh_fist__sh_sanct":0.98,"fx_sh_holy__sh_zeal":0.92,"fx_sh_sanct__sh_throw":1.46,"fx_ax_bloodaxe__ax_hook":0.55,"fx_ax_bloodaxe__ax_quake":0.58,"fx_ax_hook__ax_rend":1.19,"fx_ax_quake__ax_roar":3,"fx_ax_rend__dx_cross":0.99,"fx_ax_roar__dx_combo":0.9,"fx_ax_rupture__quake":0.96,"fx_dx_ancients__dx_quake2":0.79,"fx_dx_bloodrage__dx_cross":2.02,"fx_dx_cyclone__dx_reap":1.59,"fx_bw_fire__bw_ice":0.89,"fx_bw_guided__bw_pierce":1.77,"fx_bw_guided__bw_snare":1.73,"fx_bw_hunter__bw_phoenix":0.81,"fx_bw_phoenix__bw_volley":0.7,"fx_bw_strafe__bw_wolf":2.09,"fx_multishot__rain":1.31,"fx_xb_bolt__xb_ice":0.88,"fx_xb_bolt__xb_chainbolt":0.83,"fx_xb_chainbolt__xb_frag":0.79,"fx_xb_fire__xb_net":0.95,"fx_xb_pierce__xb_poison":0.83,"fx_xb_rain__xb_shock":3,"fx_xb_tower__xb_twin":0.5,"fx_ar_ap__ar_artillery":0.7,"fx_ar_ap__ar_cluster":0.85,"fx_ar_ballista__ar_rocket":0.79,"fx_ar_chain__ar_spread":0.81,"fx_ar_rain__ar_rocket":3,"fx_ar_spread__snipe":2.78,"fx_tm_bone__tm_missile":1.53,"fx_tm_corpse__tm_plague":3,"fx_tm_drain__tm_nova":3,"fx_tm_drain__tm_spirits":3,"fx_tm_missile__tm_nova":2.93,"fx_tm_pit__tm_plague":3,"fx_tm_spirits__tm_wraith":2.24,"fx_meteor__sp_kugel":0.9,"fx_runes__sp_moons":1.35,"fx_singularity__sp_gravity":1.33,"fx_sp_astro__sp_nova":2.34,"fx_sp_comet__sp_orb2":0.76,"fx_sp_gravity__sp_warp":3,"fx_sp_moons__sp_prism":0.87,"fx_sp_nova__sp_void":1.19,"fx_sp_orb2__sp_ring":0.82,"fx_sp_star__sp_warp":2.36,"fx_beam__st_arc":1.23,"fx_fire__st_chill":0.88,"fx_shards__st_inferno":1.41,"fx_st_chill__st_meteorite":1.51,"fx_st_flamewall__st_frostaura":3,"fx_st_frozenorb__st_inferno":1.58,"fx_st_meteorite__st_snow":0.68,"fx_st_storm__aura":0.82};
for(const id in GEN_TUNE){const w=WEAPONS[id];if(!w)continue;for(const L of w.lv)for(const f of ['dmg','dps','pool','zap'])if(typeof L[f]==='number')L[f]*=GEN_TUNE[id];}


