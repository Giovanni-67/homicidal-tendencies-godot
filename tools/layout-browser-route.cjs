const assert=require('node:assert/strict'),fs=require('node:fs/promises'),path=require('node:path');
module.exports=async({p,c,state,pick,go,turn,shot,out})=>{
 const before=await state(),baseline=process.argv.includes('--layout-before'),hosted=process.argv.includes('--layout-hosted'),samples={};
 const use=async()=>{await p.keyboard.press('e');await p.waitForTimeout(250)};
 const at=async name=>p.waitForFunction(name=>{const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return s.location===name&&s.player_active},name);
 async function view(name,yaw,pitch=-.05){await turn(yaw,pitch);await p.waitForTimeout(1800);await shot(name);if(!hosted&&['bullpen','living','kitchen'].includes(name)){
  samples[name]=await p.evaluate(()=>new Promise(resolve=>{let start=performance.now(),last=start,a=[];function tick(t){a.push(t-last);last=t;if(t-start<5000)requestAnimationFrame(tick);else{a.shift();a.sort((a,b)=>a-b);resolve({medianMs:a[Math.floor(a.length*.5)],p95Ms:a[Math.floor(a.length*.95)],frames:a.length,state:JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'))})}}requestAnimationFrame(tick)}));
  await fs.writeFile(path.join(out,'performance.json'),JSON.stringify({samples,browser:c.browser().version()},null,2));}}
 assert.equal(before.location,'metro');assert.equal(before.stage,5);
 await turn(0,-.1);if(before.position[2]>6){await go(0,3.05);await go(2,0);}else{await go(0,-5.3);await go(2,0);}
 await go(0,-2.4);await view('bullpen',-Math.PI/2);
 const motion=await state();
 if(!baseline)await p.waitForFunction(actors=>{const moved=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).routines.actors;return Object.keys(actors).some(id=>moved[id].travelled>actors[id].travelled+.1)},motion.routines.actors,{timeout:30000,polling:250});
 await turn(0,-.1);await go(0,3.05);await go(2,-6.6);await go(0,2.25);await view('offices',0,.02);
 if(!baseline){
  for(const [id,x,door] of [['matthews',0,2.25],['lundy',4.5,6.75]]){
   await turn(0,-.1);await go(0,door);await go(2,-8.8);await go(0,x);await turn(0,id==='matthews'?-.55:0);
   // Optional qualitative render review: sample a full idle cycle from the
   // actual physical viewing point, then interrupt with a real conversation.
   // Native imported-rig assertions prove head motion/contact quantitatively.
   if(id==='matthews'&&process.argv.includes('--seated-review')){
    for(let i=0;i<6;i++){await shot('matthews-seated-idle-'+i);await p.waitForTimeout(1950);}
   }
   await use();assert((await state()).dialog.toLowerCase().includes(id));await shot(id+'-workspace');await pick('End conversation');
   if(id==='matthews'&&process.argv.includes('--seated-review')){
    assert.equal((await state()).stage,before.stage);assert.deepEqual((await state()).evidence,before.evidence);
    await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);
    await fs.writeFile(path.join(out,'seated-review-results.json'),JSON.stringify({physicalInput:true,station:'matthews',idleFrameCount:6,conversationOpened:true,stagePreserved:true,scope:'qualitative actual browser pose frames and interaction; native rig measurements separate'},null,2));
    console.log('SEATED COMMAND STATION: PHYSICAL VIEW AND CONVERSATION PASS');return;
   }
   if(hosted){await go(0,x-.7);await turn(-.337,.15);await shot(id+'-interior');await turn(0,-.1);}await go(0,door);await go(2,-6.6);
  }
  await turn(0,-.1);await go(0,3.05);await go(2,0);await go(0,-5.3);await go(0,-10);await go(2,-.5);await turn(Math.PI/2,-.28);await use();if((await state()).dialog==='LABORATORY / RETAINED RECORDS')await pick('Read original laboratory analysis');assert.match((await state()).dialog,/PAGE 1/);await shot('lab-record-access');while((await state()).choices.includes('Next page'))await pick('Next page');await pick('Record document and close');await go(0,-5.3);
 }
 await turn(0,-.1);if((await state()).position[2]<-6){await go(0,3.05);await go(2,0);}else{await go(2,0);await go(0,3.05);}await go(2,9.5);await go(0,5.2);await view('signage',Math.PI,0);
 if(process.argv.includes('--layout-metro-only')){await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);await fs.writeFile(path.join(out,'layout-results.json'),JSON.stringify({metroRetest:true,physicalInput:true,final:await state()},null,2));console.log('METRO LAYOUT AND PROP BATCH PASS');return;}
 await turn(0,-.1);await go(0,3.6);await turn(Math.PI,-.1);await use();await pick('Go home');await at('apartment');
 await turn(0,-.1);await go(0,-7);await go(2,0);await view('living',-.8,-.05);
 await turn(0,-.1);await go(2,2);await go(0,5.6);await go(2,3.5);await view('kitchen',-Math.PI/2,-.08);
 if(!baseline){
  await turn(0,-.1);await go(2,2);await go(0,-2);await go(2,-1.5);await go(0,-1.6);await turn(0,0);await use();assert.match((await state()).dialog,/RITA/);await pick('End conversation');
  await turn(0,-.1);await go(2,0);await go(0,-5.5);await p.keyboard.press('h');await p.waitForFunction(()=>{const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return s.harry.visible&&s.harry.opacity>.99});await shot('harry');await pick('Thanks, Dad');
 }
 await turn(0,-.1);await go(2,2);await go(0,-7);await go(2,5.4);await turn(Math.PI,-.1);await use();await at('metro');
 await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);const saved=await state();await p.reload();await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:60000});
 assert.deepEqual((await state()).story,saved.story);assert.deepEqual((await state()).relationships,saved.relationships);assert.equal((await state()).stage,before.stage);assert.deepEqual((await state()).evidence,before.evidence);
 await c.storageState({path:path.join(out,'checkpoint.json')});await fs.writeFile(path.join(out,'layout-results.json'),JSON.stringify({baseline,physicalInput:true,final:await state()},null,2));console.log('LAYOUT INPUT, TRAVEL AND PERSISTENCE PASS');
};
