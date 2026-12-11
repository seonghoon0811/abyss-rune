/* ===== 05 게임 흐름: 타이틀 → 플레이 → 일시정지 → 사망(체크포인트·보스 앞 재도전) → 클리어 결과 ===== */
function newGame(){buildMap();const z0=MAP.zones[0];
 G={state:'play',t:0,zi:0,P:new Player(z0.x0+160,MAP.H/2),enemies:[],hazards:[],projs:[],fx:[],nums:[],boss:null,orbs:[],mine:[],orbPity:0,autoMode:D.auto.default,inShade:false,waveI:0,waveT:0,hitstop:0,shakeA:0,cam:{x:0,y:0},banner:null,
  stats:{time:0,deaths:0,bossTries:0,kills:0,dealt:0,dmgTaken:0,dodged:0,patterns:0,dashes:0,casts:{},zoneTimes:[],deathsBy:[],lastHit:'',flaskUsed:0,groggy:0,flaskEmpty:0,orbs:0,autoDealt:0,autoT:{2:0,4:0},autoSwitch:0}};
 G.cam.x=G.P.x;G.cam.y=G.P.y;MOVE_T=null;ATK_T=null;startZone(0);showScreen(null);}
function startZone(i){const z=MAP.zones[i];G.zi=i;z.started=true;G.waveI=0;G.waveT=z.waves[0]?z.waves[0].delay:0;G.checkpoint={x:z.x0+(i===0?160:90),y:MAP.H/2};G.zoneT0=G.stats.time;G.banner={txt:(i+1)+'. '+z.name,sub:z.hint,t:5};}
function zoneAlive(){return G.enemies.some(e=>!e.dead);}
function onZoneCheck(){const z=MAP.zones[G.zi];if(z.cleared||G.waveI<z.waves.length||zoneAlive())return;z.cleared=true;G.boss=null;G.stats.zoneTimes.push(Math.round(G.stats.time-G.zoneT0));if(G.zi<MAP.zones.length-1){sfx('gate');G.banner={txt:'문 열림',sub:'▶ 오른쪽',t:3};}else{G.clearT=2.2;G.banner={txt:'시험판 A 완료',sub:'',t:3};sfx('level');}}
function onPlayerDeath(){G.stats.deaths++;const z=MAP.zones[G.zi];G.stats.deathsBy.push(z.name+'·'+(G.stats.lastHit||'?'));G.state='dead';G.deadT=0;sfx('boom');showScreen('dead');}
/* 다시 하기: 레벨·경험치는 유지(성장 유지), 지금 구역만 처음부터. 보스 구역이면 보스 앞에서 */
function respawn(){const z=MAP.zones[G.zi],P=G.P;G.enemies=[];G.hazards=[];G.projs=[];G.boss=null;P.dead=false;P.hp=P.maxHp;P.x=G.checkpoint.x;P.y=G.checkpoint.y;P.vx=P.vy=0;P.iframe=1.2;P.dashT=0;P.dashCd=0;MOVE_T=null;ATK_T=null;P.flask=D.player.flask.count;G.mine=[];G.orbs=[];for(const k in P.skills){P.skills[k].cdT=0;P.skills[k].active=false;}
 z.cleared=false;startZone(G.zi);G.state='play';showScreen(null);}
function onBossDead(){MAP.zones[G.zi].cleared=true;G.stats.zoneTimes.push(Math.round(G.stats.time-G.zoneT0));G.boss=null;G.clearT=2.2;G.banner={txt:'지상 수문장 처치!',sub:'',t:3};sfx('level');}

function update(dt){if(!G)return;
 for(const f of G.fx){f.t-=dt;if(f.k==='p'){f.x+=f.vx*dt;f.y+=f.vy*dt;f.vx*=.9;f.vy*=.9;}}G.fx=G.fx.filter(f=>f.t>0);
 for(const n of G.nums){n.t-=dt;n.y-=40*dt;}G.nums=G.nums.filter(n=>n.t>0);
 if(G.banner){G.banner.t-=dt;if(G.banner.t<=0)G.banner=null;}
 G.shakeA*=Math.pow(.002,dt);
 if(G.state!=='play')return;
 if(G.hitstop>0){G.hitstop-=dt;return;} // 멈춤 동안 세계 정지
 G.t+=dt;G.stats.time+=dt;
 const P=G.P,inp=readInput();P.update(dt,inp);G.stats.autoT[G.autoMode]=(G.stats.autoT[G.autoMode]||0)+dt;updateMine(dt);updateOrbs(dt);
 const z=MAP.zones[G.zi];collide(P,0,rightLimit());
 /* 다음 구역으로 들어가면 시작 */
 const nz=MAP.zones[G.zi+1];if(z.cleared&&nz&&P.x>nz.x0+100)startZone(G.zi+1);
 /* 웨이브 */
 if(G.waveI<z.waves.length){G.waveT-=dt;if(G.waveT<=0){spawnWave(z,z.waves[G.waveI]);G.waveI++;const nw=z.waves[G.waveI];G.waveT=nw?nw.delay:0;}}
 else if(!z.cleared&&!zoneAlive()&&!z.boss)onZoneCheck();
 for(const e of G.enemies){if(e.dead)continue;e.update(dt);const bx=e.x,by=e.y;collide(e,0,z.x1);if(e.onBlocked&&(Math.abs(e.x-bx)>.5||Math.abs(e.y-by)>.5))e.onBlocked();}separate(G.enemies.filter(e=>!e.dead));
 G.enemies=G.enemies.filter(e=>!e.dead);
 for(const h of G.hazards)h.update(dt);G.hazards=G.hazards.filter(h=>!h.done);
 for(const p of G.projs)p.update(dt);G.projs=G.projs.filter(p=>!p.dead);
 if(G.clearT>0){G.clearT-=dt;if(G.clearT<=0){G.state='clear';showScreen('clear');}}
 /* 카메라 */
 const k=1-Math.pow(.0005,dt);G.cam.x=lerp(G.cam.x,P.x+(P.aimX-P.x)*.12,k);G.cam.y=lerp(G.cam.y,P.y+(P.aimY-P.y)*.12,k);
}
function screenToWorld(sx,sy){if(!G)return{x:sx,y:sy};return{x:(sx-VW/2)/ZOOM+G.cam.x,y:(sy-VH/2)/ZOOM+G.cam.y};}

/* 키 한 번 눌림 처리(화면 전환) */
function onPress(k){
 if(!G||G.state==='title'){if(k==='enter'||k===' ')newGame();return;}
 if(k==='escape'){if(G.state==='play'){G.state='pause';showScreen('pause');}else if(G.state==='pause'){G.state='play';showScreen(null);}}
 if(G.state==='play'&&k===D.auto.toggleKey){G.autoMode=G.autoMode===4?2:4;G.stats.autoSwitch++;G.banner={txt:'자동 칸 '+G.autoMode,sub:G.autoMode===4?'잿불 · 서리 · 번개 · 그림자':'잿불 · 서리',t:1.5};}
 if(G.state==='dead'&&(k==='enter'||k===' ')&&G.deadT>.4)respawn();
 if(G.state==='clear'&&k==='enter')newGame();
}
let last=0;
function frame(ts){const dt=Math.min(.05,(ts-last)/1000||0);last=ts;if(G&&G.state==='dead')G.deadT+=dt;update(dt);render();requestAnimationFrame(frame);}
