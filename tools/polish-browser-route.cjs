const assert=require('node:assert/strict'),fs=require('node:fs/promises'),path=require('node:path');
// Reuses real completed-save records and physical controls. No state writes.
module.exports=async({p,c,state,pick,go,turn,shot,out,doc})=>{
 const original=await state(),measurements={};
 const use=async()=>{await p.keyboard.press('e');await p.waitForTimeout(300)};
 const wait=async name=>p.waitForFunction(name=>{const g=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return g.location===name&&g.player_active},name);
 async function view(name,yaw,pitch){await turn(yaw,pitch);await p.waitForTimeout(3000);await shot(name);measurements[name]=await p.evaluate(()=>new Promise(resolve=>{let start=performance.now(),last=start,a=[];function tick(t){a.push(t-last);last=t;if(t-start<5000)requestAnimationFrame(tick);else{a.shift();a.sort((x,y)=>x-y);resolve({medianMs:a[Math.floor(a.length*.5)],p95Ms:a[Math.floor(a.length*.95)],frames:a.length,state:JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'))})}}requestAnimationFrame(tick)}));await fs.writeFile(path.join(out,name+'-measurement.json'),JSON.stringify(measurements[name],null,2));}
 if(!process.argv.includes('--polish-swamp')){
 if(!process.argv.includes('--polish-home')){
 if(!process.argv.includes('--polish-lab')){
 if(original.location==='apartment'){await turn(0,-.1);await go(0,-7);await go(2,5.4);await turn(Math.PI,-.1);await use();await wait('metro');}
 await turn(0,-.1);if((await state()).position[2]>6){await go(0,3.05);await go(2,0);}await go(0,-5.3);await go(2,0);await go(0,-2.4);await view('metro',-Math.PI/2,-.05);
 // Watch work routines progress before entering a modal panel.
 const start=(await state()).routines;await p.waitForTimeout(12000);const moved=(await state()).routines;
 assert(Object.keys(start.actors).some(id=>moved.actors[id].travelled>start.actors[id].travelled+.1),'Colleagues must move');
 if(!process.argv.includes('--views-only')){
  for(const id of ['doakes','masuka']){await turn(0,-.1);await go(0,-2.4);await go(2,0);const a=(await state()).routines.actors[id].position;await go(0,a[0]+(a[0]<0?1.65:-1.65));await go(2,Math.min(0,a[2]+1.25));const s=await state(),b=s.routines.actors[id].position;await turn(Math.atan2(s.position[0]-b[0],s.position[2]-b[2]),-.04);await shot('gameplay-'+id);}
 }
 }
 await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,-2.4);await view('metro',-Math.PI/2,-.05);await turn(0,-.1);await go(0,-5.3);await go(0,-10);await go(2,-.5);await view('lab',Math.PI/2,-.1);
 if(!process.argv.includes('--views-only')){await turn(Math.PI/2,-.28);await use();if((await state()).dialog==='LABORATORY / RETAINED RECORDS')await pick('Read original laboratory analysis');assert.match((await state()).dialog,/PAGE 1/);while((await state()).choices.includes('Next page'))await pick('Next page');await pick('Record document and close');}
 await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,3.05);await go(2,9.5);await go(0,3.6);await turn(Math.PI,-.1);await use();await pick('Go home');await wait('apartment');
 }
 await turn(0,-.1);await go(0,-7);await go(2,0);await go(0,-5.5);await view('apartment',.2,-.03);
 if(!process.argv.includes('--views-only')){await p.keyboard.press('h');await p.waitForFunction(()=>{const g=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return g.harry.visible&&g.harry.opacity>.99});await shot('harry');await pick('Thanks, Dad');}
 await turn(0,-.1);await go(0,-7);await go(2,5.4);await turn(Math.PI,-.1);await use();await wait('metro');
 }
 await turn(0,-.1);if((await state()).position[0]<0){await go(0,-5.3);await go(2,0);}await go(0,3.05);await go(2,9.5);await go(0,5.2);await turn(Math.PI,0);await use();await pick('Travel to Mile Nine');await wait('swamp');
 await go(2,12);await view('everglades',0,-.05);
 await turn(0,-.1);await go(2,13.1);await turn(Math.PI,-.2);await use();await pick('Return to Miami Metro');await wait('metro');
 assert.equal((await state()).story.outcome,original.story.outcome);assert.equal((await state()).stage,original.stage);assert((await state()).wetland.completed);
 await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);const durable=(await state());await p.reload();await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:60000});assert.deepEqual((await state()).relationships,durable.relationships);assert.deepEqual((await state()).story,durable.story);
 await c.storageState({path:path.join(out,'completed-checkpoint.json')});
 await fs.writeFile(path.join(out,'polish-results.json'),JSON.stringify({physicalInput:true,measurements,browser:c.browser().version(),viewport:p.viewportSize(),final:await state()},null,2));console.log('POLISH LOCATIONS, MOVEMENT AND SAVE PASS');
};
