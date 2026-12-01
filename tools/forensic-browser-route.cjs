const assert=require('node:assert/strict'),fs=require('node:fs/promises'),path=require('node:path');
module.exports=async({p,c,state,choose,pick,go,turn,shot,out})=>{
 const before=await state(),hosted=process.argv.includes('--forensics-hosted'),recovery=process.argv.includes('--forensics-recovery'),aftermathOnly=process.argv.includes('--forensics-aftermath-only');
 const use=async()=>{await p.keyboard.press('e');await p.waitForTimeout(300)};
 const waitTab=tab=>p.waitForFunction(tab=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).workstation?.tab===tab,tab);
 async function control(id){await p.waitForFunction(id=>{const w=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).workstation?.controls?.[id];return w&&w.enabled},id);return (await state()).workstation.controls[id].rect}
 async function click(id){const [x,y,w,h]=await control(id);await p.mouse.click(x+w/2,y+h/2);turn.pointerAt(x+w/2,y+h/2);await p.waitForTimeout(180)}
 async function slide(id,fraction){const [x,y,w,h]=await control(id);await p.mouse.move(x+8,y+h/2);await p.mouse.down();await p.mouse.move(x+8+(w-16)*fraction,y+h/2,{steps:8});await p.mouse.up();turn.pointerAt(x+8+(w-16)*fraction,y+h/2);await p.waitForTimeout(200)}
 async function option(id,index){await click(id);for(let i=0;i<=index;i++)await p.keyboard.press('ArrowDown');await p.keyboard.press('Enter');await p.waitForTimeout(200)}
 async function computer(){await turn(0,-.1);await go(0,-5.3);await go(2,5.5);await go(0,-9.5);await go(2,4.1);const s=await state(),dx=-8-s.position[0],dz=2.78-s.position[2];await turn(Math.atan2(-dx,-dz),Math.atan2(1.15-s.camera_position[1],Math.hypot(dx,dz)));await use();await waitTab('records')}
 async function reload(){await p.reload();await p.waitForFunction(()=>document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:60000});await choose(0)}
 const legacy=s=>({stage:s.stage,evidence:s.evidence,comparisons:s.comparisons,trust:s.trust,accused:s.accused,corrected:s.corrected,story:s.story,wetland:s.wetland});
 async function profile(){
  const timing=await p.evaluate(()=>new Promise(resolve=>{let previous=performance.now(),start=previous,a=[];function tick(t){a.push(t-previous);previous=t;if(t-start<5000)requestAnimationFrame(tick);else{a.shift();a.sort((x,y)=>x-y);resolve({medianMs:a[Math.floor(a.length*.5)],p95Ms:a[Math.floor(a.length*.95)],frames:a.length})}}requestAnimationFrame(tick)}));
  await fs.writeFile(path.join(out,'performance.json'),JSON.stringify({timing,state:await state(),browser:c.browser().version(),viewport:p.viewportSize()},null,2));
 }
 if(process.argv.includes('--forensics-profile-only')){
  await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,-2.4);await turn(-Math.PI/2,-.1);await p.waitForTimeout(2000);await profile();await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);return;
 }
 assert.equal(before.stage,5);assert.equal(before.location,'metro');
 if(hosted){
  assert(before.forensics.corrected);await computer();await shot('computer-hosted');await click('report');await waitTab('report');assert.match((await state()).workstation.message,/CORRECTED ADDENDUM FILED/);await shot('report-hosted');await p.keyboard.press('Escape');await p.keyboard.press('j');assert.match((await state()).body,/corrected and filed/);await pick('Close notebook');await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);await reload();assert((await state()).forensics.corrected);await p.keyboard.press('Escape');await fs.writeFile(path.join(out,'forensic-results.json'),JSON.stringify({hosted:true,physicalInput:true,final:await state()},null,2));return;
 }
 if(!recovery&&!aftermathOnly){
  await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,-10);await go(2,1);await turn(Math.PI/2,-.17);await use();await waitTab('scope');
  await click('record_slide');assert(!(await state()).forensics.findings.includes('r3_slide'));
  await option('magnification',2);await slide('focus',.64);await click('record_slide');assert((await state()).forensics.findings.includes('r3_slide'));await shot('microscope-r3');
  await p.keyboard.press('Escape');await turn(0,-.1);await go(2,-6);await turn(Math.PI/2,-.2);await use();await waitTab('object');
  await click('record_label');assert(!(await state()).forensics.findings.includes('obverse'));
  await slide('zoom',.75);await click('record_label');assert((await state()).forensics.findings.includes('obverse'));await shot('packet-obverse');
  await slide('yaw',1);await click('record_label');assert((await state()).forensics.findings.includes('reverse'));await shot('packet-reverse');
  await click('photos');await waitTab('photos');await click('photo_detail');await click('record_photos');assert((await state()).forensics.findings.includes('photos'));await shot('photographs');
  await click('report');await click('submit_survey');assert(!(await state()).forensics.submitted);await click('submit_blood');assert((await state()).forensics.rejected);assert.equal((await state()).relationships.rapport.batista,Math.max(-2,before.relationships.rapport.batista-1));await shot('returned-draft');
  await click('harry');assert.match((await state()).dialog,/HARRY \/ LABORATORY/);await shot('harry-lab');await pick('Thanks, Dad');
  await c.storageState({path:path.join(out,'returned-checkpoint.json')});await reload();assert((await state()).forensics.rejected);assert.deepEqual(legacy(await state()),legacy(before));
 }
 if(!aftermathOnly){
 await computer();await shot('computer');await click('scope');await option('slides',1);await option('magnification',2);await slide('focus',.32);await option('observation',1);await click('record_slide');assert((await state()).forensics.findings.includes('control_slide'));await shot('microscope-reference');
 await click('report');await click('compare_morphology');await click('compare_provenance');await click('submit_survey');const filed=await state();assert(filed.forensics.corrected&&filed.forensics.submitted);assert.match(filed.workstation.message,/CORRECTED ADDENDUM FILED/);await shot('corrected-report');
 await p.keyboard.press('Escape');await p.keyboard.press('j');assert.match((await state()).body,/LABORATORY ADDENDUM/);assert.match((await state()).body,/corrected and filed/);await shot('notebook');await pick('Close notebook');
 }
 await turn(0,-.1);if((await state()).position[2]>2)await go(2,5.5);await go(0,-5.3);await go(2,0);
 for(let attempt=0;attempt<3;attempt++){
  const a=(await state()).routines.actors.masuka.position;await go(0,a[0]+1.65);await go(2,Math.min(0,Math.max(-2,a[2]+1.25)));const s=await state(),b=s.routines.actors.masuka.position,dx=b[0]-s.position[0],dz=b[2]-s.position[2];await turn(Math.atan2(-dx,-dz),Math.atan2(1.15-s.camera_position[1],Math.hypot(dx,dz)));await use();if((await state()).dialog.includes('MASUKA'))break;if((await state()).dialog)await pick('End conversation');
 }
 await pick('Discuss the R3 laboratory addendum');assert.match((await state()).body,/correction is filed/);await shot('colleague-reaction');await pick('End conversation');
 await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,-2.4);await turn(-Math.PI/2,-.1);await p.waitForTimeout(2000);
 await profile();
 const saved=await state();await c.storageState({path:path.join(out,'completed-checkpoint.json')});await reload();assert.deepEqual((await state()).forensics,saved.forensics);assert.deepEqual((await state()).relationships,saved.relationships);assert.deepEqual(legacy(await state()),legacy(before));await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);
 await fs.writeFile(path.join(out,'forensic-results.json'),JSON.stringify({physicalInput:true,recovery,final:await state()},null,2));console.log('FORENSIC EXAMINATION, WRONG REPORT, CORRECTION, REACTIONS AND RELOAD PASS');
};
