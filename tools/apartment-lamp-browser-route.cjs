// Targeted actual-input revisit from earned chapter-three completion.
const assert=require('node:assert/strict'),fs=require('node:fs/promises'),path=require('node:path');
module.exports=async({p,c,state,pick,go,turn,shot,out})=>{
 const initial=await state();
 const stable=s=>({stage:s.stage,story:s.story,evidence:s.evidence,comparisons:s.comparisons,trust:s.trust,forensics:s.forensics,finale:s.finale});
 const waitLocation=location=>p.waitForFunction(location=>{const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return s.location===location&&s.player_active},location,{timeout:30000});
 await pick('Revisit prior investigation');await waitLocation('apartment');
 await turn(0,-.1);await go(0,-7);await go(2,0);await turn(-.8,-.05);await p.waitForTimeout(800);await shot('living-lamp-wide');
 await turn(0,-.1);await go(2,-1.4);await go(0,-2);await turn(0,-.05);await p.waitForTimeout(800);await shot('floor-lamp');
 const perf=await p.evaluate(()=>new Promise(resolve=>{const a=[];let last=performance.now(),start=last;function tick(t){a.push(t-last);last=t;if(t-start<5000)requestAnimationFrame(tick);else{a.shift();a.sort((x,y)=>x-y);resolve({medianMs:a[Math.floor(a.length*.5)],p95Ms:a[Math.floor(a.length*.95)],frames:a.length,state:JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'))})}}requestAnimationFrame(tick)}));
 const loc=(await state()).position;await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);await pick('Resume');await waitLocation('apartment');
 assert.deepEqual((await state()).position,loc);await turn(0,-.1);await go(2,2);await go(0,-7);await go(2,5.4);await turn(Math.PI,-.1);await p.keyboard.press('e');await waitLocation('metro');
 await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);await p.reload({waitUntil:'domcontentloaded'});await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:75000});
 const final=await state();assert.equal(final.dialog,'HOMICIDAL TENDENCIES');assert.equal(final.location,'metro');assert.deepEqual(stable(final),stable(initial));
 await fs.writeFile(path.join(out,'apartment-visual-results.json'),JSON.stringify({physicalInput:true,checkpointPreserved:true,performance:perf,browser:c.browser().version()},null,2));
};
