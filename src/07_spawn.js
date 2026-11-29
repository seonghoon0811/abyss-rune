/* ================= 생성 ================= */
function pickType(){const A=st10(),pool=actInfo().pool.filter(p=>A>=p[0]);let tot=0;for(const p of pool)tot+=p[2];let v=Math.random()*tot;for(const p of pool){v-=p[2];if(v<=0)return p[1];}return pool[0][1];}
function fastType(){const f=actInfo().pool.filter(p=>ETYPES[p[1]].spd>=100&&st10()>=p[0]-1);return f.length?pick(f)[1]:'skel';}
/* v0.9.96 심연의 압력: 스킬을 많이 모으고 올릴수록(스킬 레벨 합 20 초과분) 일반 몹 체력·수·피해가 따라 올라 후반에도 계속 움직이며 싸우게 함. 진화·융합 스킬은 레벨 8·10으로 계산 */
const PRESS=BALANCE.PRESS;
/* v0.10.49 막 안에서 스테이지가 진행될수록, 막이 오를수록 몹이 점점 많아짐(balance.json SPAWN_RAMP) */
const spawnRamp=()=>{const R=BALANCE.SPAWN_RAMP;return Math.min(R.max,1+R.stage*(S.stage-1)+R.act*(S.act-1));};
function pressure(){if(!P||!P.weapons)return 0;let t=0;for(const id in P.weapons){const w=WEAPONS[id];t+=w.tier==='fusion'?10:w.tier==='evo'?8:P.weapons[id];}return Math.min(PRESS.max,Math.max(0,t-PRESS.free));}
function spawnEnemy(type,elite,x,y){
 const T=ETYPES[type];
 if(x===undefined){const o=offSpot(Math.hypot(VW,VH)/2+70);x=o.x;y=o.y;}else{const o=arenaPt(x,y,T.r);x=o.x;y=o.y;}
 const hp=T.hp*hpBal()*hpMul()*lateHp()*earlyHp()*(1+S.stT/stageLen()*.3)*(1+pressure()*PRESS.hp),sm=Math.min(1.7,1.22+gsIdx()*.0025);
 const e={type,x,y,r:T.r,hp,maxHp:hp,spd:T.spd*sm*rand(.9,1.1),dmg:T.dmg*BAL.edmg*dmgMul()*earlyDm()*(1+pressure()*PRESS.dmg),xp:Math.ceil(T.xp*(1+(gsIdx()-1)*.06)),color:T.col,kbx:0,kby:0,slowT:0,freezeT:0,flash:0,shootT:rand(1,3),sumT:rand(3,5),elite:false,boss:false,ph:rand(0,TAU),fa:0,hc:{},detour:0,dsign:1,stk:0};
 if(T.ranged){e.hp*=MOB_ROLE.rHp;e.maxHp*=MOB_ROLE.rHp;e.dmg*=MOB_ROLE.rDmg;}/* v0.9.58 원거리 몹은 약하게 */
 else if(!(S.act===1&&S.stage<=2)){e.hp*=MOB_ROLE.mHp;e.maxHp*=MOB_ROLE.mHp;e.dmg*=MOB_ROLE.mDmg;e.arm=MOB_ROLE.mArm;}/* v0.9.79 근접 몹 상향 · v0.9.82 1막 1~2스테이지는 제외(처음 하는 사람 바닥선) */
 if(meta.set.q===0){e.hp*=1.5;e.maxHp*=1.5;}
 if(S.campK>0){const c=S.campK;e.campSp=c>=.5;e.xp=Math.round(e.xp*Math.max(0,1-c));e.hp=e.maxHp=e.hp*(1+c*.8);e.dmg*=1+c*.5;e.spd*=1+c*.15;}
 if(elite){e.elite=true;e.r*=1.6;e.hp=e.maxHp=hp*(T.r>=22?ELITE_HP.big:ELITE_HP.elite);e.dmg*=1.5;e.spd*=1.15;e.xp*=4;e.name=pick(ELITE_PRE)+' '+T.n;giveBar(e);}
 if(!T.fly&&!T.ghost)resolve(e,e.r);
 S.enemies.push(e);return e;
}
function spawnPack(t,n,ang){if(S.enemies.length>=BALQ())return;const d=Math.hypot(VW,VH)/2+80;let cx,cy;if(ang!=null){const o=arenaPt(P.x+Math.cos(ang)*d,P.y+Math.sin(ang)*d,80);cx=o.x;cy=o.y;}else{const o=offSpot(d);cx=o.x;cy=o.y;}for(let i=0;i<n;i++)spawnEnemy(t,false,cx+rand(-55,55),cy+rand(-55,55));}
function spawnElitePack(){const t=pickType(),o=offSpot(Math.hypot(VW,VH)/2+80),x=o.x,y=o.y;const L=spawnEnemy(t,true,x,y);for(let i=0;i<5;i++)spawnEnemy(t,false,x+rand(-50,50),y+rand(-50,50));return L;}
/* v0.9.25 네임드 몬스터: 스테이지 3·6·8에 1마리, 고유 이름·능력, 확정 상급 장비 */
const NAMED={grave:[['도굴꾼 해스크','summon'],['썩은 사제 오르텐','nova'],['피눈물의 베일라','blink']],desert:[['모래 칼잡이 자히르','blink'],['저주받은 파라오 네크','nova'],['전갈 조련사 사르','summon']],ice:[['얼음 송곳니 브란','haste'],['서리 마녀 일바','lob'],['눈보라 사냥꾼 하르','nova']],abyss:[['잿불 처형자 모르쿠','lob'],['피의 대변자 세락','summon'],['검은 불꽃 아즈라','blink']]};
const NAMED_ST=BALANCE.NAMED_ST,NAMED_K=BALANCE.NAMED_K;/* v0.9.37 체력 22→11배, 피해 1.8→1.4배 */
/* v0.9.38 보스·네임드 상태이상 저항: 둔화·빙결 시간 절반, 둔화 효과 약하게(0.5→0.75), 끌어당김 무시, 넉백 30% */
const CC_RES=BALANCE.CC_RES;
/* v0.9.54 일반 몹 포격 장판: 동시 4개까지, 크기 −20%, 다음 포격까지 1.6배 */
const MOB_TELE=BALANCE.MOB_TELE;
/* v0.9.55 일반 몹 탄막: 발사 간격 0.72→1.1배, 화면의 적 탄환 40발 이상이면 쉬고, 연사 −1발, 사방 탄막 60% */
const MOB_SHOT=BALANCE.MOB_SHOT;/* v0.9.57 탄속 −20%, 쏘기 시작 거리 480→380, 날아가는 거리 최대 460 */
const EPROJ_HIT={k:.7,pk:.75};
const MOB_ROLE=BALANCE.MOB_ROLE;/* v0.9.58 원거리 몹 체력 65%·피해 75%, 근접 몹은 그대로 *//* 적 탄 판정: 탄 반지름 70%·몸통 75% */
const mobShot=(x,y,dx,dy,spd,dmg,r,col,slow)=>{const v=spd*MOB_SHOT.spd;shoot(x,y,dx,dy,v,dmg,r,col,slow,Math.min(MOB_SHOT.life,MOB_SHOT.travel/v));};/* 탄 수명 6→3.2초, 발자국 독·불 장판 동시 12개·간격 0.7→1.6초·지속 3→1.8초 */
/* v0.9.56 정예 체력 9배→5배, 챔피언 추가 3배→1.6배 */
const ELITE_HP=BALANCE.ELITE_HP;/* v0.9.89 덩치 큰 몹(반지름 22 이상: 골렘·오우거·거인·거대 몬스터)은 정예 ×5 대신 ×1.5, 챔피언 추가 배율 없음 */
/* v0.9.40 보스: 피해 +30%, 패턴 간격 20% 단축, 신규 패턴 5종(십자 낙하·추적 구체·체크무늬·도약 강타·직선 광선) */
const BOSS_K=BALANCE.BOSS_K;
/* v0.9.77 수호자(4스테이지)는 중간 보스 1.2배 수준으로 낮추고, 최종 보스는 피해를 올려 막의 마지막답게 */
const BOSS_HP=BALANCE.BOSS_HP,BOSS_DMG=BALANCE.BOSS_DMG;/* v0.9.46 보스 체력 절반 */
const FX_A={fill:.13,line:.4};
/* v0.9.41 단일 대상 보정: 보스·네임드 상대 피해 배율(무기 계열). 허수아비 측정에서 상위 4스킬 합이 중앙값의 0.85배에 못 미치는 계열만 */
const BOSS_WT=BALANCE.BOSS_WT;/* v0.9.46 보스 처치 시간 측정으로 계열별 재조정 */
const NAMED_DESC={summon:'부하 소환',nova:'사방 탄막',blink:'순간이동 강타',haste:'주변 몹 가속',lob:'포격'};
function spawnNamed(){const A=actInfo(),L=NAMED[A.th]||NAMED.grave,[nm,ab]=L[(S.act+Math.max(0,NAMED_ST.indexOf(S.stage)))%L.length];
 const pool=A.pool.filter(p=>st10()>=p[0]&&!ETYPES[p[1]].pack&&!ETYPES[p[1]].split),t=(pool.length?pick(pool):A.pool[0])[1];
 const o=offSpot(Math.hypot(VW,VH)/2+60),e=spawnEnemy(t,true,o.x,o.y);
 if(e.barMax){e.maxHp/=1-ELITE_BAR.hpCut;e.bar=e.barMax=0;}/* 네임드는 정예 보호막 없음 */
 e.named=ab;e.name=nm;e.r=ETYPES[t].r*NAMED_K.r;e.hp=e.maxHp=e.maxHp/(ETYPES[t].r>=22?ELITE_HP.big:ELITE_HP.elite)*NAMED_K.hp;e.dmg*=NAMED_K.dmg/1.5;e.xp*=2;e.abT=3;e.kbRes=.2;
 for(let i=0;i<6;i++)spawnEnemy(t,false,o.x+rand(-60,60),o.y+rand(-60,60));
 setBanner(`네임드 · ${nm} (${NAMED_DESC[ab]})`);SFX('boss');return e;}
function namedAI(e,dt,d){e.abT-=dt;if(e.abT>0||e.freezeT>0)return;const ab=e.named;
 if(ab==='summon'){e.abT=6;const t=pickType();for(let i=0;i<5;i++)spawnEnemy(t,false,e.x+rand(-50,50),e.y+rand(-50,50));S.fx.push({k:'ring',x:e.x,y:e.y,R:60,life:.4,max:.4,color:'#c080ff'});}
 else if(ab==='nova'){e.abT=4;const o=rand(0,TAU);for(let k=0;k<12;k++){const a=o+k*TAU/12;shoot(e.x,e.y,Math.cos(a),Math.sin(a),210,e.dmg*.6,6,'#d080ff');}}
 else if(ab==='blink'){e.abT=5.5;if(d<700){const a=rand(0,TAU),p=arenaPt(P.x+Math.cos(a)*120,P.y+Math.sin(a)*120,e.r);burst(e.x,e.y,'#d080ff',14);e.x=p.x;e.y=p.y;S.estrikes.push({x:e.x,y:e.y,t:.6,max:.6,R:90,dmg:e.dmg});}}
 else if(ab==='haste'){e.abT=5;query(e.x,e.y,260,o=>{if(o!==e&&!o.boss&&!o.hasted){o.hasted=1;o.spd*=1.3;}});S.fx.push({k:'ring',x:e.x,y:e.y,R:260,life:.5,max:.5,color:'#a0e0ff'});}
 else if(ab==='lob'){e.abT=3.2;for(let i=0;i<3;i++){const a=rand(0,TAU),r=i?rand(40,140):0;S.estrikes.push({x:P.x+Math.cos(a)*r,y:P.y+Math.sin(a)*r,t:1.1+i*.15,max:1.4,R:66,dmg:e.dmg*.9});}}}
/* v0.9.26 수호자 보스: 막마다 세 번째 보스(v0.9.32부터 4스테이지). 신규 패턴 rings(겹고리 탄막)·clones(분신)·cage(포위 장판) */
const GUARD=['망자의 문지기 카르','늪 깊은 곳의 히드라','뼈 왕관의 집정관','사막 독수리 아쿠르','협곡 거미 여왕','황금 미라 사제','피오르 바다뱀','설산의 늑대왕','수정 골렘','심연의 눈','핏빛 깃발 기수','뿌리 아래 고룡','용광로 감시자','불꽃 쌍두견','안개 속 사신','헬의 사형집행인','그림자 늑대 어미','폭풍 거인 사자','룬 거신','종말의 전령'];
const GUARD_COL=['#9fd070','#70c060','#d0d0e0','#e0b060','#d07040','#e0c060','#60b0e0','#c0d8f0','#80d0ff','#e05090','#d04040','#a0c050','#ff8040','#ff5030','#b0a0e0','#c060ff','#60d0b0','#a0c0ff','#c0b890','#ff4060'];
function spawnBoss(mid,guard){
 S.bossSpawned=true;const A=actInfo(),ai=(S.act-1)%ACT_N,B=guard?{name:GUARD[ai],col:GUARD_COL[ai],sp:A.boss.sp}:mid?A.mid:A.boss,a=rand(0,TAU),hp=(guard?BOSS_HP.guard:mid?BOSS_HP.mid:BOSS_HP.fin)*BAL.hp*.6*hpMul()*BOSS_K.hp;
 const generic=['shotgun','mines','wave','laser','meteor','charge3','teleport','spiral','cross','chase','checker','slam','beamline'];
 let pats=B.sp==='all'?['shotgun','mines','wave','laser','meteor','charge3','teleport','spiral','summon','frost','lava','poison','storm','quake']:generic.concat([B.sp,B.sp]);
 if(mid)pats=['shotgun','wave','charge3','mines',B.sp,'cross','beamline'];
 if(guard)pats=['rings','clones','cage','shotgun','meteor',B.sp,'checker','chase','slam'];
 /* v0.9.78 최종 보스 전용 세트: 중간 보스 패턴(산탄·파동·3연 돌진·지뢰·십자·직선 광선)은 빼고, 제자리에 서 있으면 맞는 '낙인'·예측 사격 '집중 포화'와 원소 패턴 2종 */
 if(!mid&&!guard){const EL=['frost','lava','poison','storm','quake'].filter(x=>x!==B.sp).sort(()=>Math.random()-.5);pats=['brand','laser','barrage','meteor','spiral','brand','teleport','barrage',EL[0],EL[1]].concat(B.sp&&B.sp!=='all'?[B.sp,B.sp]:[EL[2]]);}
 for(let i=pats.length-1;i>0;i--){const j=Math.floor(Math.random()*(i+1));[pats[i],pats[j]]=[pats[j],pats[i]];}
 const e={type:'boss',mid:!!mid,x:P.x+Math.cos(a)*420,y:P.y+Math.sin(a)*420,r:mid?32:40,hp,maxHp:hp,spd:mid?78:72,dmg:(guard?BOSS_DMG.guard:mid?BOSS_DMG.mid:BOSS_DMG.fin)*BAL.edmg*dmgMul()*BOSS_K.dmg,xp:0,color:B.col,kbx:0,kby:0,slowT:0,freezeT:0,flash:0,boss:true,elite:false,name:(guard?'수호자 · ':mid?'중간 보스 · ':'')+B.name,guard:!!guard,fin:!mid&&!guard,atkT:2.2,patT:2.5,pats,pi:0,chT:5,spT:4,windup:0,charge:0,chainN:0,cdx:0,cdy:0,vx:0,vy:0,ph:0,fa:0,hc:{},spiral:0,spA:0,spTick:0,vol:null,cast:0,detour:0,dsign:1,stk:0};
 resolve(e,e.r);e.spawnT=S.t;S.boss=e;S.enemies.push(e);plog('boss_spawn',{name:e.name,kind:e.guard?'guard':e.mid?'mid':'final'});setBanner(e.name+' 등장');S.shake=10;SFX('boss');
}
function runEvent(k){
 if(k==='ring'||k==='ring2'){const n=k==='ring'?32:48,t=fastType();for(let i=0;i<n;i++){const a=i*TAU/n;spawnEnemy(t,false,P.x+Math.cos(a)*520,P.y+Math.sin(a)*520);}setBanner('망자의 무리가 포위합니다');}
 else if(k==='elites'){const n=S.stage>=4?3:2;for(let i=0;i<n;i++)spawnElitePack();setBanner('정예 무리 출현');}
 else{const c=spawnEnemy(pick(['brute','golem']),true);c.hp=c.maxHp=c.maxHp*(ETYPES[c.type].r>=22?ELITE_HP.bigChamp:ELITE_HP.champ);c.r*=1.2;c.champ=true;giveBar(c);c.name='챔피언 '+ETYPES[c.type].n;spawnPack(pickType(),28);setBanner('챔피언 출현');}
}
/* v0.10.11 분 단위 습격(데스 머스트 다이의 시간 사건 참고): 보스전이 아닐 때 플레이 1분마다 습격. 4초 전 예고(방향형은 화면 가장자리 화살표),
   종류는 포위(빠져나갈 틈 4곳) → 돌격대(한 방향, 빠름) → 정예 습격(양쪽) → 몰이(한 방향, 약한 몹 다수) 순서. 35초 안에 80% 처치하면 보상. 수치는 data/balance.json RAID */
const RAID=BALANCE.RAID,RAID_K=['ring','charge','elite','swarm'],RAID_NM={ring:'포위',charge:'돌격대',elite:'정예 습격',swarm:'망자 몰이'};
function raidTick(dt){
 S.raidC=(S.raidC||0)+dt;const nx=(S.raidN||0)+1,at=RAID.first+(nx-1)*RAID.every;
 if(!S.raidWarn&&S.raidC>=at-RAID.warn){S.raidWarn=1;S.raidK=RAID_K[(nx-1)%RAID_K.length];S.raidA=rand(0,TAU);setBanner(`습격 예고 · ${RAID_NM[S.raidK]}`);SFX('whisper');}
 if(S.raidC>=at){S.raidN=nx;S.raidWarn=0;runRaid(S.raidK||'ring',S.raidA||0);}
 const R=S.raid;if(R&&!R.done){R.chk=(R.chk||0)-dt;if(R.chk<=0){R.chk=.4;const alive=S.enemies.reduce((c,e)=>c+(e.raid===R.id&&!e.dead?1:0),0);
  if(alive<=R.n*(1-RAID.clearK)){R.done=1;raidReward(R);}else if(S.t-R.t0>RAID.win){R.done=1;toast('습격 격퇴 실패 · 시간 초과');}}}
}
function raidN(){return Math.min(RAID.max,RAID.n+RAID.nStage*S.stage+RAID.nAct*(S.act-1));}
function runRaid(k,a){
 const id=(S.raidId=(S.raidId||0)+1),room=Math.max(8,BALQ()-S.enemies.length),L=[];let n=Math.min(raidN(),room);
 const tag=e=>{if(e){e.raid=id;L.push(e);}return e;};
 if(k==='ring'){const t=fastType(),g=RAID.gaps;for(let j=0;j<n;j++){const f=j/n,a2=a+f*TAU;if((f*g)%1<.15)continue;/* 빠져나갈 틈 */tag(spawnEnemy(t,false,P.x+Math.cos(a2)*480,P.y+Math.sin(a2)*480));}}
 else if(k==='charge'){const t=fastType(),cx=Math.cos(a),cy=Math.sin(a),px=-cy,py=cx;for(let j=0;j<n;j++){const row=j%6,col=Math.floor(j/6),off=(row-2.5)*55,d=560+col*45;const e=tag(spawnEnemy(t,false,P.x+cx*d+px*off,P.y+cy*d+py*off));if(e)e.spd*=RAID.chargeSpd;}}
 else if(k==='elite'){for(const s of [0,Math.PI]){const t=pickType(),x=P.x+Math.cos(a+s)*560,y=P.y+Math.sin(a+s)*560;tag(spawnEnemy(t,true,x,y));for(let j=0;j<5;j++)tag(spawnEnemy(t,false,x+rand(-50,50),y+rand(-50,50)));}}
 else{const cx=Math.cos(a),cy=Math.sin(a),m=Math.round(n*RAID.swarmN);for(let j=0;j<m&&S.enemies.length<BALQ();j++){const t=pickType(),d=rand(520,700),off=rand(-260,260);const e=tag(spawnEnemy(t,false,P.x+cx*d-cy*off,P.y+cy*d+cx*off));if(e){e.hp*=RAID.swarmHp;e.maxHp*=RAID.swarmHp;}}}
 S.raid={id,k,n:L.length,t0:S.t,done:0};setBanner(`습격 · ${RAID_NM[k]}`);SFX('boss');plog('raid',{k,n:L.length});
}
function raidReward(R){
 const lv=Math.max(1,Math.ceil(gsIdx()/3));for(let i=0;i<8;i++)dropGem(P.x+rand(-70,70),P.y+rand(-70,70),3*lv);
 dropItem(P.x+rand(-40,40),P.y+rand(-40,40),R.k==='elite'?2:1);S.pick.push({k:'soul',x:P.x+20,y:P.y,v:R.k==='elite'?3:2});
 setBanner('습격 격퇴');toast(`<b style="color:#ffd24a">습격 격퇴</b> · ${RAID_NM[R.k]} — 경험치·장비·영혼석`);SFX('level');plog('raid_clear',{k:R.k,sec:Math.round(S.t-R.t0)});
}
/* v0.10.24 선택형 제단(데스 머스트 다이의 조우 참고): 스테이지마다 하나, 닿으면 게임이 멈추고 3개 중 1개(득과 실)를 고름. 효과는 이번 막 동안. 수치 data/balance.json ALTAR */
const ALTAR=BALANCE.ALTAR;
function placeAltar(){const A=S.arena;for(let k=0;k<40;k++){const a=rand(0,TAU),d=rand(ALTAR.dist[0],ALTAR.dist[1]),x=P.x+Math.cos(a)*d,y=P.y+Math.sin(a)*d;if(A&&(x-A.x)**2+(y-A.y)**2>(A.R-140)**2)continue;if(blockedPt(x,y))continue;getChunk(Math.floor(x/CH),Math.floor(y/CH)).objs.push({t:'altar',x,y,r:20});toast('<b style="color:#c9a0ff">선택의 제단</b>이 나타났습니다 (지도 보라색 ◆)');return true;}return false;}
function openAltar(o){S.encNpc=null;$('altarTitle').textContent='선택의 제단';$('altarSub').textContent=`하나를 고르세요. 효과는 ${BALANCE.ALTAR_T}초 동안 유지됩니다(회복·보물·무기 강화는 즉시).`;S.altarObj=o;const ks=Object.keys(ALTAR.opts);S.altarCh=[];while(S.altarCh.length<3&&S.altarCh.length<ks.length){const k=pick(ks);if(!S.altarCh.includes(k))S.altarCh.push(k);}
 state='altar';SFX('shrine');$('altarCh').innerHTML=S.altarCh.map((k,i)=>{const O=ALTAR.opts[k];return`<button type="button" class="card" data-ai="${i}"><b style="color:#c9a0ff">${O.n}</b><small style="color:#8be07a">얻음 · ${O.g}</small><small style="color:#ff8a7a">대가 · ${O.c}</small><small>선택 키 ${i+1}</small></button>`;}).join('');show('altarOv');}
function closeAltar(){hide('altarOv');S.encNpc=null;if(S.altarObj){S.altarObj.done=true;S.altarObj=null;}state='play';}
function pickAltar(i){if(state!=='altar')return;if(S.encNpc){pickNpc(i);return;}const k=S.altarCh[i];if(!k)return;const O=ALTAR.opts[k];
 if(O.m)P.altar=(P.altar||[]).concat({k,t:BALANCE.ALTAR_T});/* v0.10.35 제단 효과는 90초(balance.json ALTAR_T) */
 if(O.now==='heal'){P.hp=P.stats.maxHp;P.potions=P.potMax;}
 else if(O.now==='forge'){const w=P.gear&&P.gear.weapon;if(w){w.il+=3;}}
 else if(O.now==='wealth'){S.souls+=15;S.raidC=Math.max(S.raidC||0,RAID.first+(S.raidN||0)*RAID.every-RAID.warn);}
 recalc();plog('altar',{k});setBanner(O.n);closeAltar();}
/* v0.10.25 조우 NPC: 스테이지마다 22초 뒤 1명(떠도는 상인·갇힌 순례자·망령 기사 중 무작위). 닿으면 대화 선택지 2~3개. 수치 data/balance.json NPC */
const NPC=BALANCE.NPC,NPC_T={
 merchant:{n:'떠도는 상인 모르그',tint:'#d0a040',say:'"망자의 땅에서도 장사는 하지. 영혼석만 있다면."'},
 pilgrim:{n:'갇힌 순례자',tint:'#e8e0c0',say:'"사슬을 풀어 주시오… 그들이 곧 나를 찾으러 올 것이오."'},
 knight:{n:'망령 기사',tint:'#7080c0',say:'"검을 들어라, 산 자여. 아니면 무릎 꿇고 기도하라."'}};
function placeNpc(){const A=S.arena,ks=Object.keys(NPC_T);for(let k=0;k<40;k++){const a=rand(0,TAU),d=rand(NPC.dist[0],NPC.dist[1]),x=P.x+Math.cos(a)*d,y=P.y+Math.sin(a)*d;if(A&&(x-A.x)**2+(y-A.y)**2>(A.R-140)**2)continue;if(blockedPt(x,y))continue;const kind=pick(ks);getChunk(Math.floor(x/CH),Math.floor(y/CH)).objs.push({t:'npc',kind,x,y,r:16});toast(`<b style="color:#ffd27a">${NPC_T[kind].n}</b>을(를) 만났습니다 (지도 노란 ●)`);return true;}return false;}
function npcOpts(kind){const c=NPC.merchantCost;
 if(kind==='merchant')return[{n:`장비 사기 · 영혼석 ${c[0]}`,g:'이 막에서 나올 수 있는 좋은 장비 1개',c:`영혼석 −${c[0]}`,ok:()=>S.souls>=c[0],f:()=>{S.souls-=c[0];dropItem(P.x+30,P.y,2);}},{n:`물약 사기 · 영혼석 ${c[1]}`,g:'물약 2개',c:`영혼석 −${c[1]}`,ok:()=>S.souls>=c[1],f:()=>{S.souls-=c[1];P.potions=Math.min(P.potMax,P.potions+2);}}];
 if(kind==='pilgrim')return[{n:'사슬을 끊는다',g:`이번 막 공격력 +${Math.round((NPC.pilgrimDmg-1)*100)}%`,c:'추격자(정예 무리 2) 출현',f:()=>{P.altar=(P.altar||[]).concat('pilgrim');for(let i=0;i<2;i++)spawnElitePack();setBanner('추격자가 나타났다');}}];
 return[{n:'결투를 받아들인다',g:'네임드 처치 시 상급 장비 확정',c:'네임드 1체 출현',f:()=>{spawnNamed();}},{n:'무릎 꿇고 기도한다',g:`체력 ${Math.round(NPC.knightHeal*100)}% 회복`,c:'대가 없음',f:()=>{heal(P.stats.maxHp*NPC.knightHeal);}}];}
function openNpc(o){const T=NPC_T[o.kind],L=npcOpts(o.kind);S.encNpc=o;S.npcL=L;$('altarTitle').textContent=T.n;$('altarSub').textContent=T.say;
 state='altar';SFX('whisper');$('altarCh').innerHTML=L.map((O,i)=>{const dis=O.ok&&!O.ok();return`<button type="button" class="card" data-ai="${i}" ${dis?'disabled':''}><b style="color:#ffd27a">${O.n}</b><small style="color:#8be07a">얻음 · ${O.g}</small><small style="color:#ff8a7a">대가 · ${O.c}</small>${dis?'<small style="color:#ff6a5a">영혼석이 부족합니다</small>':`<small>선택 키 ${i+1}</small>`}</button>`;}).join('');show('altarOv');}
function pickNpc(i){const O=S.npcL&&S.npcL[i];if(!O||(O.ok&&!O.ok()))return;O.f();recalc();plog('npc',{k:S.encNpc.kind,i});const o=S.encNpc;S.encNpc=null;S.altarObj=o;closeAltar();}
function spawnLogic(dt){
 if(S.gather)return;
 const bossSt=S.stage===BOSS_ST.mid||S.stage===BOSS_ST.guard||S.stage===BOSS_ST.fin,L=stageLen();
 if(bossSt&&!S.bossSpawned&&S.stT>=L)spawnBoss(S.stage===BOSS_ST.mid||S.stage===BOSS_ST.guard,S.stage===BOSS_ST.guard);
 if(S.portal)return;
 if(!bossSt&&S.stT>=L){stageClear();return;}
 const A=S.stT,g=gsIdx();
 /* 한자리에 오래 버티면 망자들이 몰려든다(제자리 사냥 방지) */
 if(!S.camp||(P.x-S.camp.x)**2+(P.y-S.camp.y)**2>260*260)S.camp={x:P.x,y:P.y,t:0};else S.camp.t+=dt;
 const camp=Math.max(0,Math.min(2,(S.camp.t-10)/12));S.campK=camp;
 if(camp>.25&&!S.campWarn){S.campWarn=1;setBanner('망자들이 몰려든다 · 움직이세요');SFX('whisper');}if(camp<=0)S.campWarn=0;
 if(camp>=1){S.campE=(S.campE||0)-dt;if(S.campE<=0){S.campE=rand(6,9)/camp;spawnElitePack();}}
 const early=earlyK(A);
 const rate=(3+A*.055+g*.45)*BAL.spawn*(S.boss?.4:1)*(1+camp*1.6)*early*(1+pressure()*PRESS.spawn)*(P.stats.spawnK||1)*spawnRamp();
 S.spawnAcc+=rate*dt;let k=0;
 while(S.spawnAcc>=1&&k++<60){const t=pickType(),T=ETYPES[t],n=Math.round((T.pack?ri(T.pack[0],T.pack[1]):ri(3,6))*BAL.pack);S.spawnAcc-=n;if(S.enemies.length<BALQ())spawnPack(t,n);}
 if(!S.boss){S.eliteT-=dt;if(S.eliteT<=0){S.eliteT=rand(16,24);const L2=spawnElitePack();toast(`<b style="color:#ffd24a">${esc(L2.name)}</b> 출현`);}
  raidTick(dt);
  if(A>=ALTAR.at&&!S.events.includes('altar')){S.events.push('altar');placeAltar();}
  if(A>=NPC.at&&!S.events.includes('npc')){S.events.push('npc');placeNpc();}
  for(const [t,kk] of (STAGE_EV[S.stage]||[]))if(A>=t&&!S.events.includes(t)){S.events.push(t);runEvent(kk);}
  if(NAMED_ST.includes(S.stage)&&A>=18&&!S.events.includes('named')){S.events.push('named');spawnNamed();}
  {const hn=S.act===1&&S.stage===1?0:(HEAVY_N[S.stage]||0),hd=S.events.filter(x=>x==='heavy').length;if(hd<hn&&A>=(hd+1)*stageLen()/(hn+1)){S.events.push('heavy');spawnHeavy();}}}
}
function stageClear(){
 plog('stage_clear',{ksn:ksnMed(S.ksnSt),ksnH:(S.ksnSt||[]).slice(),sec:Math.round(S.stT),hp:Math.round(P.hp/P.stats.maxHp*100),kills:S.kills,enemies:S.enemies.length});plogSave();S.ksnSt=null;
 bonusXp('stage');S.stage++;S.stT=0;for(const e of S.enemies)arenaClamp(e,e.r);/* v0.9.49 경계는 막 단위로 고정 */S.events=[];S.bossSpawned=false;heal(P.stats.maxHp*.1);
 setBanner(`스테이지 ${S.stage} / ${STAGES}`+(S.stage===BOSS_ST.mid?' · 중간 보스':S.stage===BOSS_ST.guard?' · 수호자':S.stage===BOSS_ST.fin?' · 최종 보스':''));SFX('stage');
}
/* ================= 아이템 로직 ================= */
function rollRarity(min){const cap=tierCap(),g=gsIdx(),luck=1+meta.up.luck*.1,W=[];let tot=0;
 for(let t=0;t<=cap;t++){const band=Math.max(0,cap-t);let w=Math.pow(.42,t)*(t?luck:1)*(1+g/60*t*.35);if(band>=3)w*=.35;W.push(w);tot+=w;}
 let r=Math.random()*tot,v=0;for(;v<cap;v++){r-=W[v];if(r<=0)break;}return Math.max(Math.min(min||0,cap),v);}
function genItem(rar,ty,lv,wt){
 rar=Math.max(0,Math.min(TOPR,rar|0));
 const type=ty||pick(Object.keys(ITYPES)),T=ITYPES[type],R=RARITY[rar],il=lv||1+Math.floor((gsIdx()-1)/3),mult=R.m;
 const AE=BALANCE.AF_EARLY,early=Math.min(1,AE.base+il*AE.perIl);/* v0.10.48 초반 장비 옵션은 작게: 아이템 레벨 1 46% → 10 이상 100% */
 const mk=id=>({id,v:Math.max(1,Math.round(AFFIX[id].roll(il)*mult*early))});
 const af=[mk(pick(T.main))],extra=ri(R.n[0],R.n[1]);
 const pool=(BALANCE.AF_GROUP||{})[T.g]||AF_POOL;/* v0.10.47 추가 옵션은 부위 그룹(무기·방어구·장신구) 안에서만 */
 let g=0;while(af.length<1+extra&&g++<40){const id=pick(pool);if(!af.some(a=>a.id===id))af.push(mk(id));}
 if(type==='weapon')wt=P.wtype;
 const nm=TIER_NAMES[type==='weapon'?wt:type];const name=nm?nm[rar]:pick(T.bases);
 for(let u=0;u<R.u;u++){const U=pick(UNIQUES.filter(x=>!af.some(a=>a.id===x.u.id&&a.uniq)));if(!U)break;af.push({id:U.u.id,v:Math.round(U.u.v*(.6+rar*.12)),uniq:1,un:U.name});}
 const o={type,rar,name:itemName(type,rar,wt,name,af),base:name,affixes:af,il,id:++S.itemId,wt:type==='weapon'?wt:undefined};defPower(o);return o;
}
/* v0.9.83 장비 점수: 등급 가중을 키우고(1.5→3.5) 경험치·획득 반경 같은 편의 옵션은 절반만 계산 → 낮은 등급이 '더 좋음'으로 뜨는 역전 감소 */
/* v0.10.22 '더 좋은 장비' 기준 세분화: 장비 점수 = 등급×3.5 + Σ(옵션 값 ÷ 기준값 × 가중치) + 무기 아이템 레벨 보너스(공격력으로 환산).
   가중치는 기준 모드(직업 추천·공격·생존·편의)에 따라 바뀌고, 점수는 볼 때마다 다시 계산(power 읽기). 수치 data/balance.json GEAR_W */
const GEAR_W=BALANCE.GEAR_W,GEAR_MODES={auto:'직업 추천',atk:'공격',def:'생존',util:'편의'};
function gearW(m){m=m||meta.set.gearMode||'auto';return m==='auto'?(GEAR_W.cls[P&&P.cls]||GEAR_W.cls.warrior):GEAR_W[m];}
function itemScore(it,W,cat){W=W||gearW();let t=cat?0:it.rar*3.5;for(const a of it.affixes){if(cat&&!GEAR_W.cat[cat].includes(a.id))continue;t+=a.v/AFFIX[a.id].base*(W[a.id]??1);}if(it.type==='weapon'&&(!cat||cat==='atk'))t+=it.il*WEAP_IL.k*100/AFFIX.dmg.base*(W.dmg??1);return t;}
function defPower(o){Object.defineProperty(o,'power',{get(){return itemScore(this);},enumerable:false,configurable:true});return o;}
const isBetter=it=>ITYPES[it.type].slots.some(s=>!P.gear[s]||it.power>P.gear[s].power);
const grpOk=(it,c)=>c.grp[ITYPES[it.type].g];
function placeItem(it){codexAdd(it);const T=ITYPES[it.type],empty=T.slots.find(s=>!P.gear[s]);if(empty){P.gear[empty]=it;recalc();return SLOTS[empty].n;}P.bag.push(it);return null;}
function takeItem(it,quiet){
 codexAdd(it);
 const T=ITYPES[it.type],col=RARITY[it.rar].col,empty=T.slots.find(s=>!P.gear[s]);
 if(empty){P.gear[empty]=it;recalc();if(!quiet)toast(`<b style="color:${col}">${esc(it.name)}</b> 장착 · ${SLOTS[empty].n}`);return;}
 const A=meta.set.salv;
 const SY=meta.set.syn,synWants=SY.on&&SY.rar[it.rar]&&grpOk(it,SY)&&it.rar<synCap();
 if(A.on&&A.rar[it.rar]&&grpOk(it,A)&&!synWants&&!(A.protect&&isBetter(it)&&!P.bag.some(b=>b.type===it.type&&b.power>=it.power))){S.souls+=SALV[it.rar];S.autoSalv=(S.autoSalv||0)+1;if(!quiet)toast(`<span style="color:${col}">${esc(it.name)}</span> 자동 분해${SALV[it.rar]?` · 영혼석 +${SALV[it.rar]}`:''}`);return;}
 if(P.bag.length>=BAG){let worst=it;for(const b of P.bag)if(b.power<worst.power)worst=b;if(worst!==it){P.bag.splice(P.bag.indexOf(worst),1);P.bag.push(it);}S.souls+=SALV[worst.rar];toast(`가방이 가득 차 <span style="color:${RARITY[worst.rar].col}">${esc(worst.name)}</span> 분해`);return;}
 P.bag.push(it);S.newItems++;
 if(isBetter(it)){S.better={it,t:S.t};}
 if(!quiet)toast(`<b style="color:${col}">${esc(it.name)}</b> 획득${isBetter(it)?' · <span class="plus">더 좋은 장비</span>':''}`);
 autoSynth();
}
/* v0.9.45 합성 상한 완화: 결과 등급 = 현재 드랍 최고 등급 +2까지(예전 +1이라 1막에서 희귀 이후 합성이 조용히 막혔음). 막히면 이유를 알려 줌 */
const synCap=()=>tierCap()+2;
function synFailMsg(items){if(items.length!==3)return '같은 등급 아이템 3개를 고르세요';const r=items[0].rar;if(items.some(i=>i.rar!==r))return '등급이 같은 아이템끼리만 합성됩니다';if(r>=TOPR)return '어센틱은 더 합성할 수 없습니다';if(r>=synCap())return `${RARITY[r].name} → ${RARITY[r+1].name} 합성은 더 깊은 막에서 열립니다 (현재 ${RARITY[Math.min(TOPR,synCap())].name}까지)`;return '합성할 수 없습니다';}
function synthesize(items){
 const rar=items[0].rar;if(items.length!==3||rar>=TOPR||rar>=synCap()||items.some(i=>i.rar!==rar||!P.bag.includes(i)))return null;
 for(const it of items)P.bag.splice(P.bag.indexOf(it),1);
 const out=genItem(rar+1,items[0].type,Math.max(...items.map(i=>i.il))+1,items[0].wt);S.synth=(S.synth||0)+1;return out;
}
/* v0.9.31 '좋은 장비 보호'는 부위별 최상위 후보(반지 2개)만 지킴 — 예전엔 착용보다 조금만 좋아도 전부 보호돼 합성·분해가 멈춘 것처럼 보였음 */
function keepSet(){const k=new Set(),by={};for(const it of P.bag){if(!isBetter(it))continue;(by[it.type]=by[it.type]||[]).push(it);}for(const t in by){by[t].sort((a,b)=>b.power-a.power);by[t].slice(0,ITYPES[t].slots.length).forEach(i=>k.add(i));}return k;}
function synthSet(A,skip){const keep=A.protect?keepSet():null;
 for(let r=0;r<TOPR;r++){if(!A.rar[r]||(skip&&skip.has(r))||r>=synCap())continue;const pool=P.bag.filter(i=>i.rar===r&&grpOk(i,A)&&!(keep&&keep.has(i)));
  if(A.same){const by={};for(const i of pool){(by[i.type]=by[i.type]||[]).push(i);if(by[i.type].length>=3)return by[i.type].slice(0,3);}}
  else if(pool.length>=3)return pool.slice(0,3);}
 return null;
}
function autoSynth(force){
 const A=meta.set.syn;if(!A.on&&!force)return 0;const made=[];let g=0,set;
 const skip=new Set();while(g++<40&&(set=synthSet(A,skip))){const o=synthesize(set);if(!o){skip.add(set[0].rar);continue;}placeItem(o);made.push(o);}
 if(made.length)toast(`${force?'':'자동 '}합성 ${made.length}회 · ${made.slice(-3).map(o=>`<b style="color:${RARITY[o.rar].col}">${esc(o.name)}</b>`).join(', ')}`);
 return made.length;
}
function autoSalvNow(quiet){const A=meta.set.salv,keep=A.protect?keepSet():null,SY=meta.set.syn;let n=0,soul=0;for(let i=P.bag.length-1;i>=0;i--){const it=P.bag[i];if(A.rar[it.rar]&&grpOk(it,A)&&!(SY.on&&SY.rar[it.rar]&&it.rar<synCap())&&!(keep&&keep.has(it))){P.bag.splice(i,1);soul+=SALV[it.rar];n++;}}S.souls+=soul;if(n)toast(`${n}개 분해 · 영혼석 +${soul}`);else if(!quiet)toast('조건에 맞는 아이템이 없습니다');}
/* 일괄 합성: 지정 등급(또는 일반→전설 연쇄)을 같은 부위 우선으로 3개씩 모두 합성 */
function batchSynth(rar){const prot=meta.set.syn.protect,rs=rar==='all'?[...Array(TOPR).keys()]:[rar],made=[];
 for(const r of rs){let g=0;while(g++<300){const keep=prot?keepSet():null,pool=P.bag.filter(i=>i.rar===r&&!(keep&&keep.has(i)));if(pool.length<3)break;const by={};for(const i of pool)(by[i.type+(i.wt||'')]=by[i.type+(i.wt||'')]||[]).push(i);
  const grp=Object.values(by).find(a=>a.length>=3),set=(grp||pool).slice(0,3),o=synthesize(set);if(!o)break;placeItem(o);made.push(o);}}
 toast(made.length?`일괄 합성 ${made.length}회 · ${made.slice(-3).map(o=>`<b style="color:${RARITY[o.rar].col}">${esc(o.name)}</b>`).join(', ')}`:'합성할 아이템이 부족합니다 (같은 등급 3개 필요)');return made.length;}
/* 일괄 분해: 지정 등급 전부 또는 선택한 아이템 전부 */
function batchSalv(rar,list){const prot=meta.set.salv.protect,keep=prot?keepSet():null;let n=0,soul=0;for(let i=P.bag.length-1;i>=0;i--){const it=P.bag[i];const ok=list?list.includes(it):it.rar===rar&&!(keep&&keep.has(it));if(ok){P.bag.splice(i,1);soul+=SALV[it.rar];n++;}}S.souls+=soul;sel=null;
 toast(n?`${list?'선택한 아이템':RARITY[rar].name+' 등급'} ${n}개 분해 · 영혼석 +${soul}`:'분해할 아이템이 없습니다');}
let salvSel=[],salvMode=false;
let lastTap={key:'',t:0};
/* 가방 아이템을 알맞은 칸에 바로 장착(반지는 더 약한 칸과 교체) */
/* v0.9.64 한 번에 장착: 부위마다 가방에서 착용보다 강한(power) 것 중 가장 강한 것으로 교체, 반지는 두 칸 */
function equipBest(){let n=0;for(let g=0;g<12;g++){let best=null,bi=-1,bs=null;P.bag.forEach((it,i)=>{for(const s of ITYPES[it.type].slots){const cur=P.gear[s],gain=it.power-(cur?cur.power:-1);if(gain>0&&(!best||gain>best)){best=gain;bi=i;bs=s;}}});if(bi<0)break;equipFromBag(bi,bs);n++;}if(n){recalc();sel=null;}return n;}
function bestSlot(it){const sl=ITYPES[it.type].slots;let best=sl.find(s=>!P.gear[s]);if(!best){best=sl[0];for(const s of sl)if(P.gear[s].power<P.gear[best].power)best=s;}return best;}
function quickEquip(i){const it=P.bag[i];if(!it)return;const s=bestSlot(it);equipFromBag(i,s);sel=null;SFX('ui');toast(`<b style="color:${RARITY[it.rar].col}">${esc(it.name)}</b> 장착 · ${SLOTS[s].n}`);if(state==='pause')renderPause();}
function equipFromBag(i,slot){const it=P.bag[i];if(!it||!ITYPES[it.type].slots.includes(slot))return;const cur=P.gear[slot],ow=curWT();P.gear[slot]=it;P.bag.splice(i,1);if(cur)P.bag.push(cur);recalc();if(slot==='weapon'&&curWT()!==ow){P.bt=.2;toast(`무기 계열 변경 · <b>${WTYPES[curWT()].n}</b> — 기본 공격 「${WTYPES[curWT()].ba.n}」 · 레벨업 때 ${WTYPES[curWT()].n} 스킬이 나옵니다 (배운 스킬은 유지)`);}}
function unequip(slot){if(P.bag.length>=BAG||!P.gear[slot])return;P.bag.push(P.gear[slot]);P.gear[slot]=null;recalc();}
function salvage(src){let it;if(src.k==='g'){it=P.gear[src.v];P.gear[src.v]=null;recalc();}else{it=P.bag[src.v];P.bag.splice(src.v,1);}if(it)S.souls+=SALV[it.rar];}
const dropGem=(x,y,v)=>{if(S.pick.length>600){gainXp(v);return;}S.pick.push({k:'xp',x,y,v});};
const dropItem=(x,y,min)=>S.pick.push({k:'item',x,y,it:genItem(rollRarity(min))});
const dropPot=(x,y)=>S.pick.push({k:'potion',x,y});

