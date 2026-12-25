const assert=require('node:assert/strict'),fs=require('node:fs/promises'),path=require('node:path');
module.exports=async({p,c,state,pick,go,turn,shot,out})=>{
 const before=await state(),baseline=process.argv.includes('--interiors-before'),hosted=process.argv.includes('--interiors-hosted'),recovery=process.argv.includes('--interiors-recovery');
 const use=async()=>{await p.keyboard.press('e');await p.waitForTimeout(300)};
 const view=async(name,yaw,pitch=-.1)=>{await turn(yaw,pitch);await p.waitForTimeout(800);await shot(name)};
 const samples={};
 async function sample(name){if(hosted)return;samples[name]=await p.evaluate(()=>new Promise(resolve=>{let a=[],start=performance.now(),last=start;function tick(t){a.push(t-last);last=t;if(t-start<5000)requestAnimationFrame(tick);else{a.shift();a.sort((a,b)=>a-b);resolve({medianMs:a[Math.floor(a.length*.5)],p95Ms:a[Math.floor(a.length*.95)],state:JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'))})}}requestAnimationFrame(tick)}))}
 assert.equal(before.stage,5);
 // Preparation is only exposed after the player earns the callback. Fail
 // before a long physical route if a caller supplies a pre-story checkpoint;
 // --interiors-before is explicitly a visual/travel-only acceptance mode.
 if(!baseline)assert(before.story?.evidence?.includes('callback'),
  'Preparation access requires an earned story callback; use --interiors-before for pre-story visual/travel acceptance.');
 if(!recovery){
 assert.equal(before.location,'metro');
 await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,3.05);await go(2,5.0);await go(0,11.5);
 await view('interview-closed',Math.PI,0);await sample('metro');await use();await view('interview-open',Math.PI,0);
 await turn(0,-.1);await go(2,7.1);await view('interview-inside',-Math.PI/2,-.05);
 await turn(0,-.1);await go(2,5);await go(0,3.05);await go(2,9.5);await go(0,3.6);await turn(Math.PI,-.1);await use();await pick('Go home');
 await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).location==='apartment');
 await turn(0,-.1);await go(0,-7);await go(2,0);await view('living',-.8,-.05);await sample('apartment');
 await turn(0,-.1);await go(2,-1.4);await go(0,-2);await view('lounge-detail',.85,-.15);
 await turn(0,-.1);await go(2,2);await go(0,5.6);await go(2,3.5);await view('kitchen-dining',-Math.PI/2,-.08);await view('dining-workspace',Math.PI/2,-.08);
 await turn(0,-.1);await go(2,1.8);await go(0,6);await go(2,-1.6);await view('bedroom',0,-.12);
 if(!baseline){
  await turn(0,-.1);await go(2,2);await go(0,-2);await go(2,-1.5);await go(0,-1.6);await turn(0,0);await use();assert.match((await state()).dialog,/RITA/);await pick('End conversation');
 }
 }else{
  assert.equal(before.location,'apartment');await turn(0,-.1);await go(0,-7);await go(2,0);await view('living',-.8,-.05);await sample('apartment');
 }
 await fs.writeFile(path.join(out,'performance.json'),JSON.stringify({samples,browser:c.browser().version()},null,2));
 if(!baseline){
  await turn(0,-.1);await go(2,2);await go(0,-7);await go(2,3.1);await turn(-Math.PI/2,-.4);await use();assert.match((await state()).dialog,/PERSONAL|PREPARATION|SIGNATURE|NOTES|EPILOGUE/);await shot('preparation-access');
  const choices=(await state()).choices;await pick(choices.find(x=>/close|leave|back/i.test(x))||choices[choices.length-1]);
 }
 await turn(0,-.1);await go(2,2);await go(0,-7);await go(2,5.4);await turn(Math.PI,-.1);await use();await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).location==='metro');
 await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);const saved=await state();await p.reload();await p.waitForFunction(()=>document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:60000});
 assert.deepEqual((await state()).story,saved.story);assert.deepEqual((await state()).relationships,saved.relationships);assert.equal((await state()).stage,before.stage);assert.deepEqual((await state()).evidence,before.evidence);
 await fs.writeFile(path.join(out,'interior-results.json'),JSON.stringify({baseline,recovery,preparationVerified:!baseline,physicalInput:true,samples,browser:c.browser().version(),final:await state()},null,2));
 console.log(baseline?'INTERIOR VISUAL/TRAVEL AND SAVE PASS (preparation not exercised)':recovery?'APARTMENT PREPARATION, RETURN TRAVEL AND SAVE RETEST PASS':'INTERIOR DOOR, APARTMENT ROUTES, PREPARATION AND SAVE PASS');
};
