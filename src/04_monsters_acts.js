/* ================= 몬스터 16종 ================= */
const ETYPES={
 zombie:{n:'구울',r:13,hp:22,spd:62,dmg:7,xp:1,col:'#6b8f4e'},
 skel:{n:'해골 병사',r:12,hp:16,spd:80,dmg:6,xp:1,col:'#d8d2bf'},
 bat:{n:'흡혈 박쥐',r:9,hp:8,spd:135,dmg:4,xp:1,col:'#8b5ab8',fly:1},
 wolf:{n:'굶주린 늑대',r:11,hp:14,spd:150,dmg:6,xp:1,col:'#7a7470',pack:[4,6]},
 shaman:{n:'타락한 주술사',r:12,hp:26,spd:60,dmg:8,xp:2,col:'#c94f9a',ranged:{spd:175,cd:2.6,col:'#e070c0',r:6}},
 archer:{n:'해골 궁수',r:12,hp:18,spd:70,dmg:7,xp:2,col:'#cfc6a8',ranged:{spd:310,cd:2.2,col:'#e8dcc4',r:4},keep:260},
 imp:{n:'화염 임프',r:10,hp:16,spd:115,dmg:6,xp:2,col:'#ff6a2a',ranged:{spd:240,cd:1.8,col:'#ff8a3a',r:5},keep:160},
 spider:{n:'동굴 거미',r:13,hp:24,spd:95,dmg:7,xp:2,col:'#4a3a30',split:'spiderling'},
 spiderling:{n:'새끼 거미',r:7,hp:6,spd:140,dmg:3,xp:1,col:'#6a5440'},
 bomber:{n:'부패한 시체',r:14,hp:30,spd:88,dmg:24,xp:2,col:'#8a9a3a',bomb:70},
 ghost:{n:'원혼',r:12,hp:20,spd:92,dmg:7,xp:2,col:'#a8c8e8',ghost:1},
 scarab:{n:'스카라브',r:7,hp:6,spd:128,dmg:3,xp:1,col:'#3a9a8a',pack:[6,10]},
 shield:{n:'방패병',r:15,hp:60,spd:58,dmg:10,xp:3,col:'#8a8f9a',armor:.55},
 brute:{n:'오우거',r:22,hp:130,spd:52,dmg:16,xp:6,col:'#a0633c'},
 golem:{n:'돌 골렘',r:26,hp:170,spd:40,dmg:22,xp:10,col:'#6e6a62',armor:.8,kbRes:.15},
 lich:{n:'리치',r:14,hp:70,spd:50,dmg:10,xp:6,col:'#7a5ab0',ranged:{spd:190,cd:3,col:'#b080ff',r:7},summon:'skel'},
 /* 묘지·늪·숲 */
 bog:{n:'늪지 구울',r:14,hp:30,spd:58,dmg:8,xp:2,col:'#5a7a3a',spr:'zombie',tint:'#3f7a2a',trail:'poison'},
 plaguerat:{n:'역병 쥐',r:7,hp:5,spd:150,dmg:3,xp:1,col:'#7a6a4a',spr:'scarab',tint:'#7a5a3a',pack:[8,12]},
 treant:{n:'썩은 나무정령',r:24,hp:140,spd:38,dmg:18,xp:8,col:'#4a5a2a',spr:'golem',tint:'#3a5a1a',armor:.8,kbRes:.3,summon:'plaguerat'},
 wraith:{n:'망령',r:12,hp:22,spd:100,dmg:8,xp:2,col:'#8a6ab0',spr:'ghost',tint:'#6a3aa0',ghost:1,blink:1},
 cultist:{n:'광신도',r:12,hp:28,spd:62,dmg:8,xp:2,col:'#a03030',spr:'shaman',tint:'#a01818',ranged:{spd:200,cd:2.4,col:'#ff4040',r:6,n:3}},
 bonelord:{n:'해골 기사',r:15,hp:70,spd:62,dmg:12,xp:4,col:'#d8c890',spr:'shield',tint:'#c8a040',armor:.65,charge:1},
 /* 사막·협곡·피라미드 */
 mummy:{n:'미라',r:13,hp:40,spd:55,dmg:9,xp:2,col:'#c8b890',spr:'zombie',tint:'#d8c8a0',armor:.75},
 scorpion:{n:'모래 전갈',r:12,hp:26,spd:105,dmg:8,xp:2,col:'#c07030',spr:'spider',tint:'#d07020',pack:[3,5],trail:'poison'},
 jackal:{n:'자칼 전사',r:12,hp:30,spd:130,dmg:9,xp:2,col:'#3a3020',spr:'wolf',tint:'#3a2a10',pack:[3,5],charge:1},
 sandmage:{n:'모래 사제',r:12,hp:30,spd:58,dmg:9,xp:3,col:'#e0b050',spr:'shaman',tint:'#d0a020',ranged:{spd:190,cd:2.4,col:'#ffd070',r:7,slow:1.2},keep:240},
 stonegiant:{n:'바위 거인',r:28,hp:210,spd:38,dmg:24,xp:12,col:'#8a7a60',spr:'golem',tint:'#a09070',armor:.75,kbRes:.12,quake:1},
 /* 빙원·산맥·동굴·봉우리 */
 frostwolf:{n:'서리 늑대',r:11,hp:18,spd:160,dmg:7,xp:1,col:'#bfe0ff',spr:'wolf',tint:'#a0d0ff',pack:[5,8],charge:1},
 icewraith:{n:'빙결 망령',r:12,hp:24,spd:85,dmg:8,xp:2,col:'#a0e8ff',spr:'ghost',tint:'#40b0ff',ghost:1,ranged:{spd:200,cd:2.6,col:'#bfe8ff',r:6,slow:1.4},keep:220},
 yeti:{n:'설인',r:22,hp:150,spd:62,dmg:18,xp:7,col:'#e8f0f8',spr:'brute',tint:'#e8f2ff',kbRes:.4,charge:1},
 draugr:{n:'드라우그',r:13,hp:42,spd:72,dmg:10,xp:3,col:'#6a8090',spr:'skel',tint:'#4a7090',armor:.7},
 stormcaller:{n:'폭풍 술사',r:14,hp:60,spd:55,dmg:11,xp:5,col:'#a0c0ff',spr:'lich',tint:'#4080ff',ranged:{spd:330,cd:1.6,col:'#c0e0ff',r:5},keep:260},
 /* 심연·대장간·무스펠·헬 */
 hellhound:{n:'지옥견',r:12,hp:28,spd:150,dmg:9,xp:2,col:'#ff5020',spr:'wolf',tint:'#d03010',pack:[4,6],charge:1,trail:'fire'},
 demon:{n:'하급 악마',r:16,hp:60,spd:105,dmg:12,xp:4,col:'#c02030',spr:'imp',tint:'#b01020'},
 fireelem:{n:'화염 정령',r:13,hp:30,spd:95,dmg:10,xp:3,col:'#ff8a2a',spr:'ghost',tint:'#ff6a10',ghost:1,bomb:80},
 witch:{n:'그림자 마녀',r:12,hp:40,spd:62,dmg:10,xp:4,col:'#9a50c0',spr:'shaman',tint:'#7020b0',ranged:{spd:180,cd:2.8,col:'#c070ff',r:7,n:5},keep:250,blink:1},
 lavagolem:{n:'용암 골렘',r:27,hp:195,spd:40,dmg:24,xp:12,col:'#ff6a20',spr:'golem',tint:'#e04010',armor:.8,kbRes:.15,trail:'fire'},
 /* v0.9.24 원거리 몬스터: mode burst(연사) · lob(포격, 바닥 예고) · ring(사방 탄막) */
 bonearcher:{n:'해골 저격수',r:12,hp:16,spd:68,dmg:6,xp:2,col:'#d0c098',ranged:{spd:400,cd:3,col:'#f0e0b0',r:4,mode:'burst',burst:3},keep:300},
 gravecaster:{n:'무덤 포격수',r:13,hp:24,spd:52,dmg:9,xp:3,col:'#7ab060',ranged:{cd:3.4,col:'#90e070',mode:'lob',aoe:58},keep:330},
 bogspitter:{n:'늪 독침꾼',r:12,hp:20,spd:70,dmg:6,xp:2,col:'#6a9a3a',ranged:{spd:230,cd:2.2,col:'#a0e050',r:5,n:3,slow:.8},keep:210,trail:'poison'},
 sandslinger:{n:'모래 투석병',r:12,hp:26,spd:60,dmg:9,xp:3,col:'#c8a868',ranged:{cd:3.2,col:'#e8c880',mode:'lob',aoe:62},keep:320},
 scarabpriest:{n:'스카라브 사제',r:12,hp:30,spd:55,dmg:8,xp:3,col:'#40b0a0',ranged:{spd:200,cd:3,col:'#60f0d0',r:5,mode:'ring',n:8},keep:230},
 frostarcher:{n:'서리 궁수',r:12,hp:22,spd:72,dmg:7,xp:2,col:'#a8d8ff',ranged:{spd:380,cd:2.8,col:'#d0f0ff',r:4,mode:'burst',burst:3,slow:.6},keep:300},
 iceshaman:{n:'빙결 주술사',r:13,hp:34,spd:52,dmg:9,xp:3,col:'#80c0ff',ranged:{spd:190,cd:3.2,col:'#b0e0ff',r:6,mode:'ring',n:6,slow:1},keep:240},
 hellcaster:{n:'지옥 포격수',r:14,hp:40,spd:55,dmg:12,xp:4,col:'#c03020',ranged:{cd:3,col:'#ff6030',mode:'lob',aoe:70},keep:340},
 emberimp:{n:'불씨 임프',r:10,hp:18,spd:110,dmg:6,xp:2,col:'#ff8040',ranged:{spd:300,cd:2.4,col:'#ffb060',r:4,mode:'burst',burst:4},keep:200},
 hellknight:{n:'지옥 기사',r:16,hp:110,spd:70,dmg:15,xp:6,col:'#5a1010',spr:'shield',tint:'#801010',armor:.55,charge:1}
};
const ELITE_PRE=['광폭한','저주받은','피에 굶주린','불사의','번개 두른','서리 낀','타오르는'];

/* ================= 막(스테이지) ================= */
/* 막 기본 지형 4종(묘지·사막·빙원·심연)에 색·몬스터·보스를 바꿔 20막을 만든다 */
const ACT_BASE={
 grave:{th:'grave',g:[26,31,22],g2:[36,44,28],g3:[18,21,14],deco:[70,78,58],rock:'#55574b',rockHi:'#76786a',wall:'#4b4940',wallTop:'#6c6a5e',hazName:'독 늪',hazFx:'slow',amb:'fog',dark:.8},
 desert:{th:'desert',g:[48,36,22],g2:[64,48,30],g3:[38,28,17],deco:[96,76,48],rock:'#7a5a38',rockHi:'#a07a50',wall:'#7e6040',wallTop:'#a8875a',hazName:'유사',hazFx:'slow',amb:'sand',dark:.55},
 ice:{th:'ice',g:[22,30,38],g2:[34,46,58],g3:[15,21,27],deco:[90,110,130],rock:'#4a6070',rockHi:'#8aa6ba',wall:'#4f5d6a',wallTop:'#8ca0b0',hazName:'살얼음',hazFx:'slow',amb:'snow',dark:.7},
 abyss:{th:'abyss',g:[28,16,32],g2:[42,22,48],g3:[18,10,22],deco:[80,40,90],rock:'#2a2030',rockHi:'#4a3858',wall:'#2b2032',wallTop:'#4a3a58',hazName:'용암',hazFx:'burn',amb:'ember',dark:.84}
};
/* [이름, 지형, 색 변경, 최종 보스, 중간 보스, 몬스터 풀 [등장 스테이지, 종류, 가중치]] */
const ACT_DEF=[
 ['저주받은 묘지','grave',{},{name:'묘지의 군주 바르곤',col:'#8fbf5a',sp:'summon'},{name:'무덤지기 그롤',col:'#a0b070'},[[1,'zombie',3],[1,'skel',3],[2,'bat',2],[3,'wolf',2],[4,'shaman',1],[5,'cultist',1],[6,'ghost',2],[7,'spider',1],[8,'brute',1],[2,'bonearcher',2],[3,'gravecaster',1],[5,'bogspitter',1]]],
 ['독안개 늪','grave',{g:[20,32,20],g2:[30,48,26],g3:[14,22,12],deco:[60,90,50],rock:'#4a5a40',rockHi:'#6a7a58',wall:'#3e4a36',wallTop:'#5a6a4e',dark:.82},{name:'늪의 마녀 모르바',col:'#80d050',sp:'poison'},{name:'역병 두꺼비 구르',col:'#90b040'},[[1,'bog',3],[1,'zombie',2],[1,'plaguerat',2],[2,'bat',2],[3,'spider',2],[4,'shaman',1],[6,'bomber',2],[8,'treant',1],[2,'bonearcher',2],[3,'gravecaster',1],[5,'bogspitter',1]]],
 ['버려진 지하묘지','grave',{g:[24,26,30],g2:[34,36,42],g3:[16,17,20],deco:[80,82,90],rock:'#50525a',rockHi:'#70727c',wall:'#44464e',wallTop:'#64666e',dark:.86},{name:'지하묘지의 왕 엘드릭',col:'#c0c8e0',sp:'summon'},{name:'해골 집행관',col:'#d8d0b8'},[[1,'skel',3],[1,'archer',2],[2,'wraith',2],[3,'cultist',2],[4,'ghost',2],[5,'bonelord',1],[7,'lich',1],[2,'bonearcher',2],[3,'gravecaster',1],[5,'bogspitter',1]]],
 ['불타는 사막','desert',{},{name:'모래 여제 세티라',col:'#e0a040',sp:'spiral'},{name:'모래 감시자',col:'#d0a060'},[[1,'scarab',3],[1,'skel',2],[2,'archer',2],[3,'mummy',2],[4,'bomber',2],[5,'spider',2],[6,'imp',2],[7,'brute',1],[9,'golem',1],[2,'sandslinger',2],[3,'scarabpriest',1],[5,'bonearcher',1]]],
 ['모래폭풍 협곡','desert',{g:[56,30,20],g2:[72,40,26],g3:[40,22,14],deco:[110,64,40],rock:'#7a4430',rockHi:'#a0604a',wall:'#7a4a34',wallTop:'#a0684a'},{name:'협곡의 포식자 크라즈',col:'#e07040',sp:'charge3'},{name:'전갈 여왕',col:'#d08030'},[[1,'scorpion',3],[1,'jackal',2],[2,'scarab',2],[3,'sandmage',1],[4,'archer',2],[5,'mummy',2],[8,'stonegiant',1],[2,'sandslinger',2],[3,'scarabpriest',1],[5,'bonearcher',1]]],
 ['잊힌 왕의 피라미드','desert',{g:[44,36,20],g2:[62,52,28],g3:[32,26,14],deco:[130,110,60],rock:'#8a7040',rockHi:'#b09050',wall:'#8a7448',wallTop:'#c0a060'},{name:'태양왕 아멘호르',col:'#ffd050',sp:'laser'},{name:'황금 수호상',col:'#e0c060'},[[1,'mummy',3],[1,'scarab',2],[2,'jackal',2],[3,'sandmage',2],[5,'shield',1],[6,'golem',1],[8,'lich',1],[2,'sandslinger',2],[3,'scarabpriest',1],[5,'bonearcher',1]]],
 ['얼어붙은 피오르','ice',{},{name:'서리 거인 흐룬',col:'#8fd0ff',sp:'frost'},{name:'빙결 사냥꾼',col:'#a0d8ff'},[[1,'frostwolf',3],[1,'skel',2],[2,'archer',2],[3,'draugr',2],[4,'icewraith',2],[6,'yeti',1],[8,'shield',1],[2,'frostarcher',2],[4,'iceshaman',1]]],
 ['서리거인의 산맥','ice',{g:[36,40,46],g2:[52,58,66],g3:[26,28,32],deco:[130,140,150],rock:'#5a626c',rockHi:'#9aa4ae',wall:'#56606a',wallTop:'#a0aab4'},{name:'산맥의 왕 이미르',col:'#c8e0f0',sp:'quake'},{name:'얼음 트롤',col:'#b0d0e0'},[[1,'yeti',1],[1,'frostwolf',3],[1,'draugr',2],[3,'shield',2],[5,'stormcaller',1],[6,'golem',1],[2,'frostarcher',2],[4,'iceshaman',1]]],
 ['빙하 동굴','ice',{g:[14,24,40],g2:[24,38,60],g3:[10,16,26],deco:[70,110,160],rock:'#3a5070',rockHi:'#7a9ac0',dark:.8},{name:'빙하의 여왕 스카디',col:'#70c8ff',sp:'frost'},{name:'수정 거미',col:'#90e0ff'},[[1,'icewraith',3],[1,'spider',2],[2,'bat',2],[3,'draugr',2],[4,'ghost',2],[6,'lich',1],[8,'yeti',1],[2,'frostarcher',2],[4,'iceshaman',1]]],
 ['심연의 문','abyss',{},{name:'심연의 군주 모르가스',col:'#e04a8a',sp:'lava'},{name:'문지기 악마',col:'#d04a70'},[[1,'imp',3],[1,'bat',2],[2,'hellhound',2],[3,'bomber',2],[4,'ghost',2],[5,'shield',1],[6,'lich',1],[7,'brute',1],[9,'golem',1],[2,'emberimp',2],[3,'hellcaster',1]]],
 ['핏빛 전장','desert',{g:[46,22,20],g2:[62,30,26],g3:[32,14,12],deco:[100,50,40],rock:'#5a3a34',rockHi:'#7a5048',wall:'#5a3a30',wallTop:'#7a5040',amb:'ember',hazName:'피 웅덩이',dark:.7},{name:'전쟁의 화신 티르노스',col:'#e04030',sp:'charge3'},{name:'피의 기수',col:'#c03030'},[[1,'draugr',3],[1,'skel',2],[2,'archer',2],[3,'bonelord',2],[5,'hellknight',1],[6,'brute',1],[7,'cultist',2],[2,'sandslinger',2],[3,'scarabpriest',1],[5,'bonearcher',1]]],
 ['썩은 세계수 뿌리','grave',{g:[30,26,16],g2:[44,38,22],g3:[20,16,10],deco:[90,80,50],rock:'#5a4a34',rockHi:'#7a6a4a',wall:'#4a3e2a',wallTop:'#6a5a3e'},{name:'부패한 뿌리 니드호그',col:'#a0c050',sp:'poison'},{name:'독가시 정령',col:'#90b050'},[[1,'treant',1],[1,'plaguerat',3],[1,'bog',2],[2,'spider',2],[3,'wraith',2],[4,'shaman',2],[6,'bomber',2],[2,'bonearcher',2],[3,'gravecaster',1],[5,'bogspitter',1]]],
 ['용암 대장간','abyss',{g:[40,20,14],g2:[58,30,18],g3:[26,12,8],deco:[120,60,30],rock:'#3a2420',rockHi:'#5a3428',wall:'#3a2622',wallTop:'#5a3a2e'},{name:'대장장이 거인 수르트',col:'#ff7030',sp:'meteor'},{name:'불꽃 감독관',col:'#ff9050'},[[1,'imp',3],[1,'fireelem',2],[2,'hellhound',2],[3,'demon',2],[5,'lavagolem',1],[7,'golem',1],[2,'emberimp',2],[3,'hellcaster',1]]],
 ['무스펠헤임','abyss',{g:[48,14,10],g2:[70,22,14],g3:[30,8,6],deco:[140,50,30],rock:'#4a1a14',rockHi:'#7a2a1a',wall:'#4a1e18',wallTop:'#7a3222'},{name:'불의 군주 무스펠',col:'#ff4a20',sp:'lava'},{name:'화염 거인',col:'#ff6a30'},[[1,'fireelem',3],[1,'hellhound',3],[2,'demon',2],[3,'imp',2],[5,'lavagolem',1],[6,'hellknight',1],[2,'emberimp',2],[3,'hellcaster',1]]],
 ['니플헤임 안개','ice',{g:[26,24,34],g2:[38,34,50],g3:[18,16,24],deco:[110,100,130],rock:'#4a4658',rockHi:'#7a7690',wall:'#46425a',wallTop:'#6a6680',amb:'fog',dark:.86},{name:'안개의 여왕 헬라',col:'#b0a0e0',sp:'summon'},{name:'망자의 뱃사공',col:'#a090c0'},[[1,'icewraith',2],[1,'wraith',3],[2,'draugr',2],[3,'ghost',2],[5,'lich',1],[6,'frostwolf',2],[7,'stormcaller',1],[2,'frostarcher',2],[4,'iceshaman',1]]],
 ['헬의 궁전','abyss',{g:[26,12,36],g2:[40,18,54],g3:[16,8,22],deco:[100,40,130],rock:'#30203e',rockHi:'#503a68',wall:'#32223e',wallTop:'#54406a'},{name:'죽음의 여신 헬',col:'#c060ff',sp:'laser'},{name:'궁전 근위대장',col:'#a050d0'},[[1,'wraith',3],[1,'witch',2],[2,'hellknight',2],[3,'demon',2],[4,'lich',1],[5,'ghost',2],[7,'golem',1],[2,'emberimp',2],[3,'hellcaster',1]]],
 ['그림자 숲','grave',{g:[14,26,26],g2:[22,40,38],g3:[10,16,16],deco:[50,90,80],rock:'#344a48',rockHi:'#4e6a66',wall:'#2e403e',wallTop:'#465e5a',dark:.88},{name:'그림자 사슴왕',col:'#60e0c0',sp:'teleport'},{name:'숲의 사냥꾼',col:'#50c0a0'},[[1,'wolf',3],[1,'wraith',2],[2,'treant',1],[2,'spider',2],[3,'bat',2],[4,'witch',1],[5,'cultist',2],[2,'bonearcher',2],[3,'gravecaster',1],[5,'bogspitter',1]]],
 ['천둥의 봉우리','ice',{g:[30,34,44],g2:[44,50,64],g3:[20,22,30],deco:[120,130,160],rock:'#4e5668',rockHi:'#8a94aa',wall:'#4a5266',wallTop:'#8a94ac'},{name:'천둥의 거인 트림',col:'#a0c8ff',sp:'storm'},{name:'폭풍 독수리',col:'#c0d8ff'},[[1,'stormcaller',2],[1,'frostwolf',3],[1,'draugr',2],[3,'yeti',1],[4,'shield',2],[5,'bat',2],[7,'golem',1],[2,'frostarcher',2],[4,'iceshaman',1]]],
 ['요툰헤임 폐허','desert',{g:[40,38,34],g2:[56,54,48],g3:[28,26,22],deco:[120,115,100],rock:'#6a665c',rockHi:'#9a9688',wall:'#66625a',wallTop:'#9a968a'},{name:'거인왕 우트가르드',col:'#d0c8a0',sp:'quake'},{name:'룬 골렘',col:'#b0a890'},[[1,'draugr',3],[1,'archer',2],[2,'stonegiant',1],[3,'yeti',1],[4,'hellknight',1],[5,'brute',1],[6,'golem',1],[2,'sandslinger',2],[3,'scarabpriest',1],[5,'bonearcher',1]]],
 ['라그나로크','abyss',{g:[44,10,16],g2:[64,16,24],g3:[28,6,10],deco:[140,40,50],rock:'#3a1418',rockHi:'#6a2028',wall:'#3a161a',wallTop:'#6a2a30'},{name:'종말의 늑대 펜리르',col:'#ff3050',sp:'all'},{name:'세계뱀의 화신',col:'#60c080'},[[1,'demon',2],[1,'hellhound',3],[1,'hellknight',1],[2,'fireelem',2],[3,'wraith',2],[4,'lich',1],[5,'stormcaller',1],[6,'lavagolem',1],[2,'emberimp',2],[3,'hellcaster',1]]]
];
/* v0.10.18 접근형 몬스터: 테마마다 도약 몹 1종(예고 원 뒤 플레이어 쪽으로 뛰어올라 착지 피해, 도약 중 제어 무시)과
   비행 몹 1종(지형·바닥 장판·덫 무시). 모든 막 등장표에 st10 2·3부터 추가 */
Object.assign(ETYPES,{
 leap_grave:{n:'도약 구울',r:13,hp:26,spd:70,dmg:9,xp:2,col:'#7a2a2a',leap:1},
 leap_desert:{n:'모래 도약충',r:12,hp:24,spd:78,dmg:9,xp:2,col:'#c09050',leap:1},
 leap_ice:{n:'설원 도약수',r:12,hp:24,spd:84,dmg:9,xp:2,col:'#a0c0e0',leap:1},
 leap_abyss:{n:'심연 도약귀',r:13,hp:28,spd:80,dmg:10,xp:2,col:'#a02040',leap:1},
 fly_grave:{n:'시체 까마귀',r:9,hp:12,spd:140,dmg:5,xp:1,col:'#3a3040',fly:1},
 fly_desert:{n:'사막 독벌',r:8,hp:11,spd:150,dmg:5,xp:1,col:'#d8b030',fly:1},
 fly_ice:{n:'서리 날개',r:9,hp:13,spd:135,dmg:5,xp:1,col:'#90d0ff',fly:1},
 fly_abyss:{n:'심연 박쥐',r:10,hp:15,spd:145,dmg:6,xp:1,col:'#c03050',fly:1}});
for(const d of ACT_DEF){const th=d[1];d[5].push([3,'leap_'+th,2],[2,'fly_'+th,2]);}
const ACTS=ACT_DEF.map(([n,th,ov,boss,mid,pool],i)=>Object.assign({},ACT_BASE[th],ov,{name:`${i+1}막 · ${n}`,short:n,boss,mid:Object.assign({sp:boss.sp},mid),pool}));
const ACT_N=ACTS.length,STAGES=5;
/* v0.9.32 막당 5스테이지. 등장표·난이도 지수는 예전 10단계 눈금(st10: 1·3·5·7·9)으로 환산해 그대로 사용 */
const st10=()=>S.stage*2-1;
const BOSS_ST=BALANCE.BOSS_ST;
/* 밸런스 상수 (v0.7: 몬스터 체력·물량 대폭 상향, 플레이어 화력 하향) */
const BALQ=()=>meta.set.q===0?500:BAL.cap;
const BAL=BALANCE.BAL;/* v0.9.21 물량: spawn 1.6→2, pack 1.8→2.4 */
const hpBal=()=>1.4+Math.min(1.75,(gsIdx()-1)*.12);
const stageLen=()=>55+st10()*3.5;
/* v0.9.23 초반 바닥선: 1막 1~2스테이지만 적 수·체력을 낮춤(지침 13-3). 3스테이지부터 기존 수치 */
const EARLY=BALANCE.EARLY;
const earlyK=A=>S.act===1&&S.stage<=2?Math.min(1,EARLY.sp[S.stage-1]+A/EARLY.ramp):1;
const earlyHp=()=>S.act===1&&S.stage<=2?EARLY.hp[S.stage-1]:1;
const earlyDm=()=>S.act===1&&S.stage<=2?EARLY.dm[S.stage-1]:1;
/* v0.9.20 경계 전장: 스테이지마다 플레이어 위치를 중심으로 반지름 ARENA_R 안에서만 전투 */
const ARENA_R=3600,ARENA_SCR=2.25;/* v0.9.48 1.5배 *//* v0.9.33 1,400→최소 2,400, 큰 화면(QHD 등)에서는 화면 긴 변의 1.5배 */
function setArena(){S.arena={x:P.x,y:P.y,R:Math.max(ARENA_R,Math.max(VW,VH)*ARENA_SCR)};}
function arenaClamp(o,r){const A=S&&S.arena;if(!A)return;const dx=o.x-A.x,dy=o.y-A.y,d=Math.hypot(dx,dy),m=A.R-(r||0);if(d>m){o.x=A.x+dx/d*m;o.y=A.y+dy/d*m;}}
function arenaPt(x,y,r){const o={x,y};arenaClamp(o,r||30);return o;}
/* 화면 밖이면서 경계 안인 지점: 여러 방향을 시도하고, 안 되면 경계 안쪽으로 당김 */
function offSpot(d){let best=null;for(let i=0;i<10;i++){const a=rand(0,TAU),x=P.x+Math.cos(a)*d,y=P.y+Math.sin(a)*d;const A=S.arena;if(!A||Math.hypot(x-A.x,y-A.y)<A.R-40)return{x,y,a};if(!best)best={x,y,a};}return Object.assign(best,arenaPt(best.x,best.y,40));}
const gsIdx=()=>(S.act-1)*10+st10();
/* v0.10.15 후반 일반·정예 몹 체력 추가 배율: 난이도 지수 start(2막 끝) 이후 1당 +k. 보스는 제외. 수치 data/balance.json LATE_HP */
const lateHp=()=>1+BALANCE.LATE_HP.k*Math.max(0,gsIdx()-BALANCE.LATE_HP.start);
const hpMul=()=>{const g=gsIdx()-1;return 1+.3*g+.004*g*g;};
const dmgMul=()=>1.08+.09*(gsIdx()-1);
/* 스테이지별 이벤트 [스테이지 경과 초, 종류] */
const STAGE_EV={2:[[25,'ring'],[50,'elites']],3:[[20,'elites']],4:[[15,'champion'],[40,'ring2']],5:[[20,'elites']]};
const SHRINES={war:{n:'전투의 신전',col:'#ff6040',d:'30초간 공격력 +50%',t:30},swift:{n:'질풍의 신전',col:'#9be38a',d:'30초간 이동 속도 +30% · 재사용 -20%',t:30},guard:{n:'수호의 신전',col:'#8fb8ff',d:'30초간 받는 피해 -50%',t:30},wis:{n:'지혜의 신전',col:'#c9a0ff',d:'45초간 경험치 +60%',t:45},life:{n:'생명의 신전',col:'#ff6b6b',d:'체력·물약 완전 회복',t:0},hero:{n:'영웅의 신전',col:'#ffd24a',d:'궁극기 게이지 즉시 충전',t:0}};
const SH_KEYS=Object.keys(SHRINES);

