/* ===== 05 게임 흐름: 타이틀 → 플레이 → 일시정지 → 사망(구역 입구·보스방 앞 부활) → 클리어 결과 =====
   Q2: 파도 소환·구역 문 잠금 없음. 길 위에 미리 놓인 무리를 따라 한 방향으로 진행. 보스방만 들어가면 닫힘 */
function newGame(){seed=(Math.random()*2147483647)|0;buildMap();const n0=MAP.nodes[0];for(const k in TAP)delete TAP[k];
 G={state:'play',t:0,zi:0,P:null,enemies:[],hazards:[],projs:[],fx:[],nums:[],boss:null,arena:null,orbs:[],mine:[],orbPity:0,autoMode:D.auto.default,inShade:false,hitstop:0,shakeA:0,cam:{x:0,y:0},banner:null,walkT:0,
  stats:{time:0,deaths:0,bossTries:0,kills:0,dealt:0,dmgTaken:0,dodged:0,patterns:0,dashes:0,casts:{},zoneTimes:[],deathsBy:[],lastHit:'',flaskUsed:0,groggy:0,flaskEmpty:0,orbs:0,autoDealt:0,autoT:{2:0,4:0},autoSwitch:0,noRune:0,runeGain:0,whirlT:0,walkMax:0,walkSum:0,walkN:0}};
 G.P=new Player(n0.x+40,n0.y);populate();
 G.cam.x=G.P.x;G.cam.y=G.P.y;MOVE_T=null;ATK_T=null;for(const n of MAP.nodes)n.seen=false;enterZone(0);showScreen(null);}
/* 구역은 걸어서 넘어가면 바뀐다(되돌아가도 앞 구역 번호 유지). 부활 지점 = 그 구역 입구 */
function enterZone(i){const z=MAP.zones[i];if(i>0)G.stats.zoneTimes.push(Math.round(G.stats.time-G.zoneT0));G.zi=i;z.started=true;const n=z.nodes[0];G.checkpoint={x:i===0?n.x+40:n.x,y:n.y};G.zoneT0=G.stats.time;G.banner={txt:(i+1)+'. '+z.name,sub:z.hint,t:4};}
function onNamedDead(e){MAP.zones[G.zi].cleared=true;G.banner={txt:e.name+' 처치',sub:'▶ 길을 따라 제단으로',t:3};sfx('level');}
function onPlayerDeath(){G.stats.deaths++;const z=MAP.zones[G.zi];G.stats.deathsBy.push(z.name+'·'+(G.stats.lastHit||'?'));G.state='dead';G.deadT=0;sfx('boom');showScreen('dead');}
/* 다시 하기: 레벨·경험치 유지. 살아 있는 적은 제자리로(체력 회복), 소환된 적은 사라짐, 네임드·보스는 처음 상태로. 나는 그 구역 입구(보스 구역이면 보스방 앞) */
function respawn(){const P=G.P;G.hazards=[];G.projs=[];G.boss=null;G.arena=null;G.mine=[];
 G.enemies=G.enemies.filter(e=>!e.dead&&(e.pack!==0||e instanceof Elite));for(const e of G.enemies)e.resetHome();
 P.dead=false;P.hp=P.maxHp;P.x=G.checkpoint.x;P.y=G.checkpoint.y;P.vx=P.vy=0;P.iframe=1.2;P.dashT=0;P.dashCd=0;P.lockT=0;P.swingT=0;P.buf={};P.rb=Math.max(P.rb,D.player.rune.start);MOVE_T=null;ATK_T=null;P.flask=D.player.flask.count;G.orbs=[];
 for(const k in P.skills){P.skills[k].cdT=0;P.skills[k].active=false;}
 G.cam.x=P.x;G.cam.y=P.y;G.state='play';showScreen(null);}
function onBossDead(){MAP.zones[G.zi].cleared=true;G.stats.zoneTimes.push(Math.round(G.stats.time-G.zoneT0));G.boss=null;G.arena=null;G.clearT=2.2;G.banner={txt:'지상 수문장 처치!',sub:'',t:3};sfx('level');}

function update(dt){if(!G)return;
 for(const f of G.fx){f.t-=dt;if(f.k==='p'){f.x+=f.vx*dt;f.y+=f.vy*dt;f.vx*=.9;f.vy*=.9;}}G.fx=G.fx.filter(f=>f.t>0);
 for(const n of G.nums){n.t-=dt;n.y-=40*dt;}G.nums=G.nums.filter(n=>n.t>0);
 if(G.banner){G.banner.t-=dt;if(G.banner.t<=0)G.banner=null;}
 G.shakeA*=Math.pow(.002,dt);
 if(G.state!=='play')return;
 /* 타격 멈춤(분쇄·룬 해방·무력화만, 0.03초 이하): 세계는 멈추지만 입력은 계속 기억 */
 if(G.hitstop>0){G.hitstop-=dt;G.P.bufferInput(readInput());return;}
 G.t+=dt;G.stats.time+=dt;
 const P=G.P,inp=readInput();P.update(dt,inp);G.stats.autoT[G.autoMode]=(G.stats.autoT[G.autoMode]||0)+dt;updateMine(dt);updateOrbs(dt);
 collide(P);
 const zi=zoneAt(P.x).i;if(zi>G.zi)enterZone(zi);
 for(const n of MAP.nodes)if(!n.seen&&dist2(n.x,n.y,P.x,P.y)<(800+n.r)**2)n.seen=true;
 for(const e of G.enemies){if(e.dead)continue;e.update(dt);if(e.state==='idle'&&!e.vx&&!e.vy)continue;const bx=e.x,by=e.y;collide(e);if(e.onBlocked&&(Math.abs(e.x-bx)>.5||Math.abs(e.y-by)>.5))e.onBlocked();}
 separate(G.enemies.filter(e=>!e.dead&&e.state!=='idle'));
 G.enemies=G.enemies.filter(e=>!e.dead);
 for(const h of G.hazards)h.update(dt);G.hazards=G.hazards.filter(h=>!h.done);
 for(const p of G.projs)p.update(dt);G.projs=G.projs.filter(p=>!p.dead);
 /* 빈손으로 걷는 시간(기준 3-4: 5초 이하): 600 안에 적이 없고 움직이는 중 */
 const near=G.enemies.some(e=>dist2(e.x,e.y,P.x,P.y)<600*600);
 if(!near&&P.moving&&!G.arena)G.walkT+=dt;else if(near&&G.walkT>0){G.stats.walkMax=Math.max(G.stats.walkMax,G.walkT);G.stats.walkSum+=G.walkT;G.stats.walkN++;G.walkT=0;}
 if(G.clearT>0){G.clearT-=dt;if(G.clearT<=0){G.state='clear';showScreen('clear');}}
 /* 카메라: 캐릭터에 고정, 부드럽게 따라감(커서 쪽으로 흔들리지 않음) */
 const k=1-Math.exp(-dt*16);G.cam.x=lerp(G.cam.x,P.x,k);G.cam.y=lerp(G.cam.y,P.y,k);
}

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
