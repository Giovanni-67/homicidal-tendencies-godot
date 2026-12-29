const assert=require('node:assert/strict');const fs=require('node:fs/promises');const path=require('node:path');
// All changes are player keyboard/mouse input. Canvas metadata is read-only.
module.exports=async({p,c,state,choose,pick,go,turn,shot,out})=>{
 const use=async()=>{await p.keyboard.press('e');await p.waitForTimeout(300);};
 const custodyVoice={batista:'I can stand behind our custody report',debra:'custody report that actually holds up',doakes:'what the custody report establishes',masuka:'paperwork agree with the lab'};
 async function assertCustody(id){const body=(await state()).body;assert.match(body,/Cold Storage 2/);assert.match(body,/written follow-up/);assert(body.includes(custodyVoice[id]),'Distinct earned custody reaction: '+id);}
 async function corridor(){await turn(0,-.1);const s=await state();if(s.position[2]>6){await go(0,3.05);await go(2,0);}else if(s.position[0]<0){await go(0,-5.3);await go(2,0);}}
 async function approach(id){
  await corridor();
  for(let attempt=0;attempt<3;attempt++){
   const a=(await state()).routines.actors[id].position;
   await go(0,a[0]+(a[0]<-5?1.65:-1.65)*(attempt%2?-1:1));await go(2,Math.min(0,Math.max(-2,a[2]+1.25)));
   await p.waitForTimeout(300);const s=await state(),b=s.routines.actors[id].position;
   const dx=b[0]-s.position[0],dz=b[2]-s.position[2];
   await turn(Math.atan2(-dx,-dz),Math.atan2(1.15-s.camera_position[1],Math.hypot(dx,dz)));await use();
   const dialog=(await state()).dialog;if(dialog.toLowerCase().includes(id))return;
   if(dialog){assert((await state()).choices.includes('End conversation'),'Unexpected interaction '+dialog);await pick('End conversation');}
  }
  throw Error('Unable to interact with '+id);
 }
 async function waitState(fn,arg,timeout=15000){await p.waitForFunction(fn,arg,{timeout,polling:200});}
 const before=await state();assert.equal(before.stage,5);assert(before.story.ended);assert(before.wetland.completed);
 async function revisit(){const choices=(await state()).choices;await pick(choices.includes("Revisit prior investigation")?"Revisit prior investigation":"Revisit completed investigation");}
 if(process.argv.includes('--conversations-only')){
  assert.equal(before.relationships.rapport.batista,1);
  await waitState(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).routines.ready,null,30000);
  for(const id of ['batista','debra','masuka','doakes']){await approach(id);assert((await state()).dialog.toLowerCase().includes(id));await assertCustody(id);await shot('verified-'+id);await pick('End conversation');}
  await p.keyboard.press('Escape');const durable=(await state()).relationships;await p.reload();await waitState(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,60000);assert.deepEqual((await state()).relationships,durable);assert.equal((await state()).relationships.rapport.batista,1);assert((await state()).story.ended);await fs.writeFile(path.join(out,'reactive-results.json'),JSON.stringify({recoveryAndExactIdentities:true,physicalInput:true,final:await state()},null,2));console.log('EXACT NPC IDENTITIES AND RECOVERED RAPPORT PASS');return;
 }
 if(process.argv.includes('--hosted-reactive-smoke')){
  if((await state()).location==='apartment'){await turn(0,-.1);await go(0,-7);await go(2,5.4);await turn(Math.PI,-.1);await use();}
  await waitState(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).routines.ready,null,30000);
  await approach('batista');assert.match((await state()).body,/late/);await assertCustody('batista');await pick('Talk about how work is going');assert.match((await state()).body,/no evidence is added/);await pick('Acknowledge the concern honestly');await pick('End conversation');
  await corridor();await go(0,-2.4);await turn(-Math.PI/2,-.1);await p.keyboard.press('h');await waitState(()=>{const h=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).harry;return h.visible&&h.opacity>=.99});await shot('hosted-harry');await p.keyboard.press('Escape');await waitState(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).harry.opacity===0);await pick('Resume');
  await approach('doakes');await pick("Discuss Doakes's concerns");await pick('Explain the recorded case work');assert(!(await state()).social.question_pending);await pick('End conversation');
  await p.reload();await waitState(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,60000);const final=await state();assert.equal(final.relationships.rapport.batista,1);assert.equal(final.story.outcome,before.story.outcome);assert(final.story.ended&&final.story.repaired);assert.equal(final.trust,before.trust);assert.equal(final.stage,5);assert(final.wetland.completed);
  await fs.writeFile(path.join(out,'reactive-results.json'),JSON.stringify({hostedSmoke:true,physicalInput:true,final},null,2));console.log('HOSTED REACTIVE CAST PASS');return;
 }
 if(process.argv.includes('--profile-only')){
  await corridor();await go(0,-2.4);await turn(-Math.PI/2,-.1);await p.waitForTimeout(3000);
  if((await state()).routines?.ready)await waitState(()=>Object.values(JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).routines.actors).some(a=>a.mode==='Walking'),null,45000);
  const timing=await p.evaluate(()=>new Promise(resolve=>{let last=performance.now(),start=last,walkingSamples=0,samples=0;const a=[];function tick(t){a.push(t-last);last=t;if(a.length%60===0){samples++;const g=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));if(g.routines&&Object.values(g.routines.actors).some(x=>x.mode==='Walking'))walkingSamples++;}if(t-start<5000)requestAnimationFrame(tick);else{a.shift();a.sort((x,y)=>x-y);resolve({medianMs:a[Math.floor(a.length*.5)],p95Ms:a[Math.floor(a.length*.95)],frames:a.length,walkingSamples,samples})}}requestAnimationFrame(tick)}));
  await fs.writeFile(path.join(out,'performance.json'),JSON.stringify({timing,state:await state(),browser:c.browser().version(),viewport:p.viewportSize()},null,2));await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);console.log('FOCUSED PERFORMANCE PASS');return;
 }
 if(process.argv.includes('--reactive-finish')){
  const durable=before.relationships;await p.reload();await waitState(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,60000);
  assert.deepEqual((await state()).relationships,durable);assert.equal((await state()).story.outcome,before.story.outcome);assert((await state()).story.ended);await revisit();
  if(process.argv.includes('--gallery-harry')){await p.keyboard.press('Escape');await pick('Main menu');await pick('Inspect the Miami Metro cast');await choose(12);await shot('portrait-harry');for(let i=0;i<10;i++)await p.keyboard.press('Shift+Tab');await p.keyboard.press('Enter');await revisit();}
  await corridor();await go(0,-2.4);await turn(-Math.PI/2,-.1);await p.keyboard.press('h');await waitState(()=>{const h=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).harry;return h.visible&&h.opacity>=.99});await shot('harry-at-metro');await pick('Thanks, Dad');await waitState(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).harry.opacity===0);
  if(process.argv.includes('--profile-reactive')){await p.waitForTimeout(4000);const timing=await p.evaluate(()=>new Promise(resolve=>{let previous=performance.now(),start=previous;const a=[];function tick(t){a.push(t-previous);previous=t;if(t-start<8000)requestAnimationFrame(tick);else{a.shift();a.sort((x,y)=>x-y);resolve({medianMs:a[Math.floor(a.length*.5)],p95Ms:a[Math.floor(a.length*.95)],frames:a.length})}}requestAnimationFrame(tick)}));await fs.writeFile(path.join(out,'performance.json'),JSON.stringify({timing,state:await state(),browser:c.browser().version(),viewport:p.viewportSize()},null,2));}
  await c.storageState({path:path.join(out,'completed-checkpoint.json')});await fs.writeFile(path.join(out,'reactive-results.json'),JSON.stringify({focusedRetest:true,relationships:durable,final:await state(),physicalInput:true},null,2));await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);console.log('REACTIVE PERSISTENCE AND HARRY PASS');return;
 }
 if(process.argv.includes('--gallery')){
  await p.keyboard.press('Escape');await pick('Main menu');await pick('Inspect the Miami Metro cast');await shot('primary-cast');
  let focus=0;
  for(const [target,id] of [[3,'dexter'],[4,'debra'],[5,'masuka'],[6,'doakes'],[7,'batista'],[12,'harry']]){
   for(let i=focus;i<target;i++)await p.keyboard.press('Tab');await p.keyboard.press('Enter');focus=target;
   await waitState(id=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog==='CAST LINEUP / '+id.toUpperCase(),id);
   await shot('portrait-'+id);
  }
  for(let i=focus;i>2;i--)await p.keyboard.press('Shift+Tab');await p.keyboard.press('Enter');await revisit();
 }
 if((await state()).location==='apartment'){
  await turn(0,-.1);await go(0,-7);await go(2,5.4);await turn(Math.PI,-.1);await use();
  await waitState(()=>{const g=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return g.location==='metro'&&g.routines.ready},null,30000);
 }
 await corridor();await go(0,-2.4);await turn(-Math.PI/2,-.1);
 await waitState(()=>{const g=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return Object.values(g.routines.actors).every(a=>a.travelled>1)&&g.routines.exchanges>0},null,70000);
 await shot('bullpen-routines');
 await p.keyboard.press('h');await waitState(()=>{const h=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).harry;return h.visible&&h.opacity>=.99});
 assert.match((await state()).dialog,/HARRY/);await shot('harry-at-metro');await pick('Thanks, Dad');
 await waitState(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).harry.opacity===0);
 const moved=(await state()).routines;await fs.writeFile(path.join(out,'movement-proof.json'),JSON.stringify(moved,null,2));
 // Wait near a colleague for an optional initiated conversation, without forcing a popup.
 await corridor();await go(0,7.2);await turn(0,0);
 await waitState(()=>!!JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).relationships.pending,null,20000);
 const initiator=(await state()).relationships.pending.split(':')[0];await approach(initiator);
 await assertCustody(initiator);assert.match((await state()).body,/witnessed interview/);
 const actor=(await state()).routines.actors[initiator],player=(await state()).position;
 await p.waitForTimeout(600);const facing=(await state()).routines.actors[initiator].yaw;
 const dx=player[0]-actor.position[0],dz=player[2]-actor.position[2];assert((Math.sin(facing)*dx+Math.cos(facing)*dz)/Math.hypot(dx,dz)>.9);
 await pick('Talk about how work is going');await pick('Acknowledge the concern honestly');
 const memory=(await state()).relationships;assert.equal(memory.rapport[initiator],1);assert(memory.responses.length>0);
 assert(!(await state()).choices.includes('Acknowledge the concern honestly'));await shot('reactive-conversation');await pick('End conversation');
 for(const id of ['batista','debra','masuka','doakes']){
  await approach(id);await assertCustody(id);
  await shot('at-work-'+id);
  if(id==='doakes'){await pick("Discuss Doakes's concerns");await pick('Explain the recorded case work');assert(!(await state()).social.question_pending);}
  await pick('End conversation');
 }
 // Exercise the physical reader after NPC movement rather than advancing a stage.
 await corridor();await go(0,-5.3);await go(2,5.4);await go(0,-8.5);await turn(0,-.32);await use();
 assert.match((await state()).dialog,/CHAIN OF CUSTODY/);
 while((await state()).choices.includes('Next page'))await pick('Next page');await pick('Record document and close');
 await p.keyboard.press('Escape');await waitState(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog==='PAUSED');
 const durableBeforeReload=(await state()).relationships;
 await p.reload();await waitState(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,60000);
 assert.deepEqual((await state()).relationships,durableBeforeReload);assert.equal((await state()).story.outcome,before.story.outcome);assert((await state()).story.ended);assert.equal((await state()).trust,before.trust);
 await revisit();await waitState(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).routines.ready,null,30000);
 if(process.argv.includes('--profile-reactive')){
  await p.waitForTimeout(4000);
  const timing=await p.evaluate(()=>new Promise(resolve=>{let last=performance.now(),start=last;const frames=[];function tick(t){frames.push(t-last);last=t;if(t-start<8000)requestAnimationFrame(tick);else{frames.shift();frames.sort((a,b)=>a-b);resolve({medianMs:frames[Math.floor(frames.length*.5)],p95Ms:frames[Math.floor(frames.length*.95)],frames:frames.length})}}requestAnimationFrame(tick)}));
  await fs.writeFile(path.join(out,'performance.json'),JSON.stringify({timing,state:await state(),browser:c.browser().version(),viewport:p.viewportSize()},null,2));
 }
 await c.storageState({path:path.join(out,'completed-checkpoint.json')});
 await fs.writeFile(path.join(out,'reactive-results.json'),JSON.stringify({legacyOutcome:before.story.outcome,physicalInput:true,routines:moved,initiator,relationships:memory,final:await state()},null,2));
 await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);
 console.log('REACTIVE CAST BROWSER PASS');
};
