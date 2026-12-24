const fs=require('node:fs/promises');const path=require('node:path');const assert=require('node:assert/strict');
// From a clean export: node tools/nonlinear-browser-playtest.cjs --full-campaign
// Missing Sample -> supervised Mile Nine follow-up -> witnessed Second
// Signature ending, including every chapter's save/reload check.
const fullCampaign=process.argv.includes('--full-campaign');
if(fullCampaign){
 const forbidden=['--resume-wetland','--resume-story','--decision-checkpoint','--preparation-checkpoint','--finish-wetland','--private-story','--wrong','--restart-in-field','--travel-cycles','--exercise-roundtrip','--settings-test','--audio','--forensics','--interiors','--layout','--polish','--reactive','--ending-only'];
 const conflict=forbidden.find(flag=>process.argv.includes(flag));
 if(process.env.TEST_STORAGE_STATE||process.env.TEST_PROFILE||conflict||process.argv.slice(2).some(arg=>/^https?:/.test(arg))){
  console.error('Full campaign requires a fresh browser context, the local export and no resume/alternate-route flags. Conflict:',conflict||'profile, storage or URL');process.exit(2);
 }
 for(const flag of ['--serve-local','--wetland','--wetland-caught','--story'])if(!process.argv.includes(flag))process.argv.push(flag);
}
const {chromium}=require(process.env.PLAYWRIGHT_MODULE_PATH || 'playwright');
(async()=>{const out=path.resolve(process.env.TEST_OUTPUT || (fullCampaign?path.join('.playtest','campaign-'+Date.now()):'.playtest'));await fs.mkdir(out,{recursive:true});if(fullCampaign)await fs.writeFile(path.join(out,'campaign-progress.json'),JSON.stringify({complete:false,stages:[]},null,2));const options={executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true};const b=process.env.TEST_PROFILE?null:await chromium.launch(options);const c=process.env.TEST_PROFILE?await chromium.launchPersistentContext(path.resolve(process.env.TEST_PROFILE),{...options,viewport:{width:1440,height:900}}):await b.newContext({viewport:{width:1440,height:900},...(process.env.TEST_STORAGE_STATE?{storageState:process.env.TEST_STORAGE_STATE}:{})});const p=await c.newPage();const errors=[],logs=[];p.setDefaultTimeout(10000);p.on('pageerror',e=>errors.push(e.message));p.on('console',m=>{if(m.type()==='error')logs.push(m.text())});
const state=()=>p.locator('canvas').getAttribute('data-game-state').then(JSON.parse);const shot=async n=>{await p.waitForTimeout(200);await p.screenshot({path:path.join(out,n+'.png')});};const choose=async n=>{for(let i=0;i<n;i++)await p.keyboard.press('Tab');await p.keyboard.press('Enter');await p.waitForTimeout(300)};const walk=async(k,ms)=>{await p.keyboard.down(k);await p.waitForTimeout(ms);await p.keyboard.up(k);await p.waitForTimeout(100)};
async function go(axis,target){
 console.log('GO',axis,target);
 let previousDistance=Infinity,blocked=0;
 for(let i=0;i<100;i++){
  const current=await state();
  if(current.dialog==='QUINN / BANK CLOSURE')return;
  const distance=target-current.position[axis];
  if(Math.abs(distance)<.1)return;
  blocked=Math.abs(distance-previousDistance)<.005?blocked+1:0;previousDistance=distance;
  if(blocked>=6)throw Error(`Movement blocked toward ${axis}:${target} at ${current.position}; ${current.last_blocker}`);
  const yaw=current.yaw;
  const directions={w:[-Math.sin(yaw),-Math.cos(yaw)],s:[Math.sin(yaw),Math.cos(yaw)],d:[Math.cos(yaw),-Math.sin(yaw)],a:[-Math.cos(yaw),Math.sin(yaw)]};
  const component=axis===0?0:1;
  const key=Object.keys(directions).sort((left,right)=>(directions[right][component]-directions[left][component])*Math.sign(distance))[0];
  await walk(key,Math.min(500,Math.max(20,Math.abs(distance)*(current.crouched?500:220))));
  await p.waitForTimeout(150);
 }
 throw Error('Navigation failed '+axis+' -> '+target);
}
let mx=0,my=0;async function turn(yaw,pitch){for(let attempt=0;attempt<3;attempt++){await p.waitForTimeout(150);const v=await state();if(Math.abs(v.yaw-yaw)<0.025&&Math.abs(v.pitch-pitch)<0.025)return;mx+=(v.yaw-yaw)/0.002;my+=(v.pitch-pitch)/0.002;await Promise.race([p.mouse.move(mx,my),new Promise((_,reject)=>setTimeout(()=>reject(Error("Mouse event timed out")),5000))]);await p.waitForTimeout(200);}const got=await state();assert(Math.abs(got.yaw-yaw)<0.05,'Mouse yaw failed '+JSON.stringify(got));}
turn.pointerAt=(x,y)=>{mx=x;my=y;};
async function pick(label){await p.waitForFunction(label=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).choices.includes(label),label);const labels=(await state()).choices;const i=labels.indexOf(label);assert(i>=0,'Missing choice '+label+' '+JSON.stringify(labels));await choose(i);}
async function doc(id){
 await turn(0,-.1);
 await go(0,-5.3);await go(2,.0);
 if(id==='file'){await go(2,5.4);await go(0,-8.5);await turn(0,-.32);}
 else if(id==='sample'){await go(2,-2.3);await go(0,-7.35);await go(2,-4);await turn(0,-.4);}
 else if(id==='lab'||id==='field_lead'){await go(0,-10);await go(2,id==='lab'?-.5:-2.2);await turn(Math.PI/2,-.28);}
 else{await go(0,3.05);await go(2,5.2);await go(0,{transfer:-.6,access:3.9,duty:8.4}[id]);await turn(0,-.31);}
 await p.keyboard.press('e');await p.waitForTimeout(250);assert.match((await state()).dialog,/PAGE 1/);await shot('doc-'+id);
 while((await state()).choices.includes('Next page'))await pick('Next page');
 await pick('Record document and close');assert((id==='field_lead'?(await state()).wetland.evidence:(await state()).evidence).includes(id));
 // Leave desks along the same clear route used to approach.
 await turn(0,-.1);
 if(['transfer','access','duty'].includes(id)){await go(0,3.05);await go(2,0);}else if(id==='sample'){await go(2,-2.3);await go(0,-5.3);}else if(id==='file'){await go(0,-5.3);}else await go(0,-5.3);
}
async function npc(id){
 // Current coworkers move and the central case table occupies the early
 // prototype's fixed approach. Use the clear aisle and read-only actor
 // position, with physical keyboard and mouse input for every interaction.
 await turn(0,-.1);const start=await state();
 if(start.position[2]>6){await go(0,3.05);await go(2,.75);}
 else if(start.position[0]<-3.8){await go(0,-5.3);await go(2,.75);}
 else await go(2,.75);
 await p.waitForFunction(id=>!!JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).routines?.actors?.[id],id,{timeout:30000});
 for(let attempt=0;attempt<4;attempt++){
  await turn(0,-.1);const before=await state();
  if(before.position[0]<-3.8){await go(0,-5.3);await go(2,.75);}else await go(2,.75);
  const a=(await state()).routines.actors[id].position;
  const preferred=a[0]<-5?1.4:-1.4;
  await go(0,Math.max(-11,Math.min(11,a[0]+preferred*(attempt%2?-1:1))));
  const b=(await state()).routines.actors[id].position;
  await go(2,Math.max(-1.2,Math.min(.9,b[2]+1.1)));
  const s=await state(),target=s.routines.actors[id].position;
  const dx=target[0]-s.position[0],dz=target[2]-s.position[2];
  await turn(Math.atan2(-dx,-dz),Math.atan2(1.15-s.camera_position[1],Math.hypot(dx,dz)));
  await p.keyboard.press('e');await p.waitForTimeout(300);
  const actual=(await state()).dialog;
  if(actual.toLowerCase().includes(id))return;
  if(actual && (await state()).choices.includes('End conversation'))await pick('End conversation');
  else if(actual)throw Error('Unexpected panel while approaching '+id+': '+actual);
 }
 throw Error('Could not reach exact coworker '+id);
}
const profiles=[];
const campaignStages=[];
async function campaignCheckpoint(label){
 if(!fullCampaign)return;
 const s=await state();
 const marker={label,location:s.location,stage:s.stage,wetlandComplete:s.wetland.completed,storyOutcome:s.story.outcome,storyEnded:s.story.ended};
 campaignStages.push(marker);
 await fs.writeFile(path.join(out,'campaign-progress.json'),JSON.stringify({complete:false,stages:campaignStages},null,2));
 console.log('CAMPAIGN CHECKPOINT',label);
}
async function profile(label,throttle=1){
 // Keep gameplay clocks untouched. Throttled profiles use a separate fresh context.
 await p.waitForTimeout(3000);
 const timing=await p.evaluate(()=>new Promise(resolve=>{const a=[];let previous=performance.now(),start=previous;function tick(t){a.push(t-previous);previous=t;if(t-start<5000)requestAnimationFrame(tick);else{a.shift();a.sort((x,y)=>x-y);resolve({medianMs:a[Math.floor(a.length*.5)],p95Ms:a[Math.floor(a.length*.95)],frames:a.length,jsHeap:performance.memory?.usedJSHeapSize||null})}}requestAnimationFrame(tick)}));
 profiles.push({label,throttle,browser:c.browser().version(),viewport:p.viewportSize(),timing,state:await state()});

}
let local;try{
 if(process.argv.includes('--serve-local'))local=await require('./test-server.cjs').start();
 if(process.argv.includes("--audio"))await require("./audio-browser-route.cjs").installProbe(p);
 await p.goto(local?.url||process.argv.slice(2).find(v=>/^https?:/.test(v))||'http://127.0.0.1:8910/');
 await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});
 if(fullCampaign){
  const start=await state();
  assert.equal(start.stage,0,'Fresh campaign starts with Missing Sample');
  assert.deepEqual(start.evidence,[]);
  assert.deepEqual(start.wetland.evidence,[]);
  assert.deepEqual(start.story.evidence,[]);
  assert.equal(start.wetland.completed,false);
  assert.equal(start.story.ended,false);
  assert.equal(start.location,'metro');
  await campaignCheckpoint('fresh-title');
 }
 await choose(0);
 await shot('initial-gameplay');
 const wrong=process.argv.includes('--wrong');const resume=process.argv.includes('--resume-wetland')||process.argv.includes('--resume-story');if(!resume){
 for(const id of (wrong?['access','duty','transfer','lab','sample','file']:['lab','transfer','file','sample']))await doc(id);
 await npc('doakes');assert((await state()).choices.includes('Question the intact seal and route'));await pick('Ask what you personally observed');await pick('End conversation');
 if(wrong){await p.keyboard.press('j');await pick('File allegation: Voss deliberately diverted the sample');assert.equal((await state()).trust,0);await pick('Review notebook');await pick('Close notebook');}
 await p.keyboard.press('j');await pick('Compare dispatch and intake');await pick('Compare analysis and transport');
 assert.match((await state()).body,/CONFIRMED RECORDS/);assert.match((await state()).body,/INTERPRETATIONS/);await shot('notebook');
 assert(!(await state()).body.includes('storage write failed'),'Successful checkpoint must not show a false save warning');
 await pick('Hypothesis: clerical error and authorized rerouting');await pick('Review notebook');await pick('Close notebook');
 if(wrong){await npc('batista');assert(!(await state()).choices.includes('Submit the supported finding'));await pick('End conversation');await p.keyboard.press('j');await pick('Compare access, duty and witness');await pick('Close notebook');await npc('batista');await pick('Correct the unsupported allegation');assert.equal((await state()).trust,1);await pick('End conversation');}
 // Read the actual durable checkpoint, without injecting game or mission state.
 const checkpoint=await p.evaluate(()=>JSON.parse(localStorage.getItem('homicidal-tendencies-godot.case.v2')));
 assert.equal(checkpoint.stage,4);assert.equal(checkpoint.trust,wrong?1:2);assert.equal(checkpoint.corrected,wrong);
 await p.reload();await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});assert.equal((await state()).stage,4);assert.equal((await state()).trust,wrong?1:2);await choose(0);
 await npc('batista');await pick('Submit the supported finding');assert.equal((await state()).stage,5);await shot('complete');await pick('End conversation');await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);
 await p.reload();await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});assert.equal((await state()).stage,5);assert.equal((await state()).corrected,wrong);
 await campaignCheckpoint('missing-sample-completed-reloaded');
 if(process.argv.includes('--exercise-roundtrip')){
  const completed=await state();await pick('Archive stealth exercise');await pick('Enter exercise');
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard,{},{timeout:30000});
  await p.keyboard.press('Escape');await p.waitForTimeout(200);await pick('Return to Miami Metro');
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).location==='metro');
  assert.equal((await state()).stage,5);assert.deepEqual((await state()).evidence,completed.evidence);assert.equal((await state()).trust,completed.trust);
  await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);
 }
 }
 if(process.argv.includes('--wetland')){
  if((await state()).dialog==='HOMICIDAL TENDENCIES')await choose(0);
  if(!resume){await doc('field_lead');
  assert((await state()).wetland.evidence.includes('field_lead'));
  await turn(0,-.1);await go(0,3.05);await go(2,9.5);await go(0,5.2);await turn(Math.PI,0);
  await p.keyboard.press('e');await p.waitForTimeout(300);await pick('Travel to Mile Nine');}
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).location==='swamp'&&JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard,{},{timeout:30000});
  await shot('wetland-arrival');await p.keyboard.press('v');await p.waitForTimeout(300);assert((await state()).third_person);await shot('wetland-third-person');await p.keyboard.press('v');if(!fullCampaign)await profile('wetland-arrival');
  await p.reload();await p.waitForFunction(()=>document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});await choose(0);
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).location==='swamp'&&JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard,{},{timeout:30000});
  assert.equal((await state()).stage,5,'Original completed case survives outdoor reload');
  await turn(0,-.1);await go(2,6.3);await go(0,-4);await go(2,5.6);await turn(0,-.35);
  await p.keyboard.press('e');await p.waitForTimeout(300);assert.match((await state()).dialog,/SCREENING/);await pick('Record document and close');
  await turn(0,-.1);await go(0,-2);await go(2,-8.4);await turn(0,-.55);
  await p.keyboard.press('e');await p.waitForTimeout(300);assert.match((await state()).dialog,/COOLER/);await pick('Next page');await pick('Record document and close');await shot('wetland-cooler');
  await p.keyboard.press('j');await p.waitForTimeout(300);
  await pick('Finding: unrelated survey container');assert.match((await state()).dialog,/NEEDS SUPPORT/);await pick('Back to field notebook');
  if(process.argv.includes('--wetland-caught')){await pick('Claim: Q442 was dumped here');await pick('Review the field notebook');}
  await pick('Close notebook');
  await turn(0,-.1);await go(0,0);await go(2,-14.3);await go(0,7);
  if(process.argv.includes('--wetland-caught')){
   await go(2,-12.5);await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).wetland.escorted,{},{timeout:60000});
   await shot('wetland-challenge');await pick('Accept the supervised inspection');
   await p.waitForFunction(()=>{const g=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard;return Math.hypot(g.position[0]-7,g.position[2]+12.5)>3},{},{timeout:30000});
   await turn(Math.PI,-.35);
  }else{
   // Observe a real patrol moving south away from the log, then use its blind side.
   await p.waitForFunction(()=>{const g=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard;return g.mode==='Patrolling'&&g.position[0]<5.5&&g.position[2]>-8.4&&g.position[2]<-6.5},{},{timeout:90000});
   await p.keyboard.press('c');await go(2,-12.5);await turn(Math.PI,-.06);
  }
  await p.keyboard.press('e');await p.waitForTimeout(300);assert.match((await state()).dialog,/SURVEY RETRIEVAL/);await pick('Next page');await pick('Record document and close');
  await shot('wetland-survey-bank');await p.keyboard.press('j');await p.waitForTimeout(300);await pick('Compare cooler tag and survey log');await pick('Finding: unrelated survey container');
  assert((await state()).wetland.finding);await shot('wetland-deduction');await pick('Close notebook');
  if(!(await state()).wetland.escorted){await turn(0,-.1);await go(2,-14.3);assert.equal((await state()).wetland.seen,false,'Timed cover approach must remain unobserved');await go(0,0);await p.keyboard.press('c');}
  else {await turn(0,-.1);await go(0,0);}
  await go(2,6.3);await go(0,0);await go(2,13.1);await turn(Math.PI,-.2);await p.keyboard.press('e');await p.waitForTimeout(300);await pick('Return to Miami Metro');
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).location==='metro');
  await npc('batista');await pick('Submit Mile Nine follow-up finding');assert((await state()).wetland.completed);assert.equal((await state()).stage,5);await shot('wetland-complete');await pick('End conversation');
  await p.reload();await p.waitForFunction(()=>document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});assert((await state()).wetland.completed);assert.equal((await state()).stage,5);
  await campaignCheckpoint('mile-nine-completed-reloaded');
 }
 if(process.argv.includes('--finish-wetland')){await npc('batista');await pick('Submit Mile Nine follow-up finding');assert((await state()).wetland.completed);await shot('wetland-complete');await pick('End conversation');await p.reload();await p.waitForFunction(()=>document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});assert((await state()).wetland.completed);assert.equal((await state()).stage,5);}
 if(process.argv.includes('--audio'))await require('./audio-browser-route.cjs').run({p,c,state,choose,pick,go,turn,shot,out,profile});
 if(process.argv.includes('--forensics'))await require('./forensic-browser-route.cjs')({p,c,state,choose,pick,go,turn,shot,out});
 if(process.argv.includes('--interiors'))await require('./interior-browser-route.cjs')({p,c,state,pick,go,turn,shot,out});
 if(process.argv.includes('--layout'))await require('./layout-browser-route.cjs')({p,c,state,pick,go,turn,shot,out});
 if(process.argv.includes('--polish'))await require('./polish-browser-route.cjs')({p,c,state,pick,go,turn,shot,out,doc});
 if(process.argv.includes('--reactive'))await require('./reactive-browser-route.cjs')({p,c,state,choose,pick,go,turn,shot,out});
 if(process.argv.includes('--story'))await require('./story-browser-route.cjs')({p,c,state,choose,pick,go,turn,npc,doc,shot,out});
 if(fullCampaign){
  const final=await state();
  assert.equal(final.stage,5);
  assert(final.wetland.completed);
  assert.equal(final.story.outcome,'record');
  assert(final.story.ended);
  assert.equal(final.location,'apartment');
  await campaignCheckpoint('second-signature-completed-reloaded');
 }
 if(process.argv.includes('--settings-test')){
  await p.keyboard.press('Escape');await pick('Settings');
  const volume='Ambient volume: cycle mute / 25 / 50 / 75 / 100%';
  for(let i=0;i<6&&!/Ambient volume: 0%/.test((await state()).body);i++)await pick(volume);
  assert.match((await state()).body,/Ambient volume: 0%/);await pick('Back');await pick('Resume');await p.waitForTimeout(1000);
  await p.keyboard.press('Escape');await pick('Settings');await pick(volume);assert.match((await state()).body,/Ambient volume: 25%/);await pick('Back');await pick('Resume');await p.waitForTimeout(1000);
  await p.reload();await p.waitForFunction(()=>document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});await pick('Settings and controls');assert.match((await state()).body,/Ambient volume: 25%/);await shot('audio-settings-reloaded');await pick('Back');
 }
 if(process.argv.includes('--restart-in-field')){
  await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,3.05);await go(2,9.5);await go(0,5.2);await turn(Math.PI,0);await p.keyboard.press('e');await pick('Travel to Mile Nine');
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard);
  await p.keyboard.press('Escape');await pick('Main menu');await pick('Start a fresh investigation');await pick('Start fresh case');
  await p.waitForFunction(()=>{const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return s.dialog==='HOMICIDAL TENDENCIES'&&s.location==='metro'});
  assert.equal((await state()).stage,0);assert.deepEqual((await state()).evidence,[]);assert.deepEqual((await state()).wetland.evidence,[]);assert(!(await state()).wetland.completed);
  await choose(0);await p.keyboard.press('e');await p.waitForTimeout(300);assert.match((await state()).dialog,/CHAIN OF CUSTODY/);await shot('fresh-case-at-desk');
  await p.reload();await p.waitForFunction(()=>document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});assert.equal((await state()).stage,0);assert.equal((await state()).location,'metro');assert.deepEqual((await state()).wetland.evidence,[]);
 }
 const travelCycles=[];
 if(process.argv.includes('--travel-cycles')){
  const memorySession=await c.newCDPSession(p);
  if((await state()).dialog==='HOMICIDAL TENDENCIES')await choose(0);
  for(let cycle=0;cycle<3;cycle++){
   await turn(0,-.1);
   if((await state()).position[0]<0){await go(0,-5.3);await go(2,0);}
   await go(0,3.05);await go(2,9.5);await go(0,5.2);await turn(Math.PI,0);await p.keyboard.press('e');await pick('Travel to Mile Nine');
   await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard);await p.waitForTimeout(2000);
   const outdoor=await state();await turn(Math.PI,-.2);await go(2,13.1);await p.keyboard.press('e');await pick('Return to Miami Metro');await p.waitForTimeout(2000);
   const metro=await state();await memorySession.send('HeapProfiler.collectGarbage');const gcHeap=await memorySession.send('Runtime.getHeapUsage');travelCycles.push({cycle,gcHeap,outdoor:{nodes:outdoor.live_nodes,videoBytes:outdoor.performance.video_bytes},metro:{nodes:metro.live_nodes,videoBytes:metro.performance.video_bytes},jsHeap:await p.evaluate(()=>performance.memory?.usedJSHeapSize||null)});
  }
  await memorySession.detach();
 }
 assert.deepEqual(errors,[]);assert.deepEqual(logs,[]);await fs.writeFile(path.join(out,'result.json'),JSON.stringify({wrong,final:await state(),errors,logs,profiles,travelCycles,physicalInput:true,fullCampaign,campaignStages},null,2));if(fullCampaign){await fs.writeFile(path.join(out,'campaign-progress.json'),JSON.stringify({complete:true,stages:campaignStages},null,2));console.log('FULL CAMPAIGN INPUT PASS / all three chapter endings reloaded');}console.log('NONLINEAR CASE PASS',wrong?'recovery':'clean');
}catch(e){await c.storageState({path:path.join(out,'failure-checkpoint.json')}).catch(()=>{});console.error({errors,logs,state:await state().catch(()=>null)});await shot('failure').catch(()=>{});throw e;}finally{await p.evaluate(()=>document.exitPointerLock?.()).catch(()=>{});await c.close();await b?.close();await local?.close();}})().catch(e=>{console.error(e);process.exitCode=1});
