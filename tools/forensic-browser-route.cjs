const assert=require('node:assert/strict'),fs=require('node:fs/promises'),path=require('node:path');
module.exports=async({p,c,state,choose,pick,go,turn,npc,shot,out})=>{
 const compact=process.argv.includes('--forensics-compact');
 const before=await state(),hosted=process.argv.includes('--forensics-hosted'),recovery=process.argv.includes('--forensics-recovery'),aftermathOnly=process.argv.includes('--forensics-aftermath-only');
 const use=async()=>{await p.keyboard.press('e');await p.waitForTimeout(300)};
 const waitTab=tab=>p.waitForFunction(tab=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).workstation?.tab===tab,tab);
 async function control(id){await p.waitForFunction(id=>{const w=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).workstation?.controls?.[id];return w&&w.enabled},id);return (await state()).workstation.controls[id].rect}
 // Godot canvas_items uses its 1440x900 logical viewport even when the
 // browser canvas is displayed at 1280x800. Translate only physical input;
 // keep original diagnostic rectangles in engine space.
 async function cssRect(rect){
  if(!compact)return rect;
  const canvas=await p.locator('canvas').boundingBox();
  assert(canvas&&canvas.width>0&&canvas.height>0,'Game canvas unavailable');
  assert(Math.abs(canvas.width/canvas.height-1440/900)<.01,'Compact test requires the engine viewport aspect ratio');
  const [x,y,w,h]=rect;
  return [canvas.x+x*canvas.width/1440,canvas.y+y*canvas.height/900,w*canvas.width/1440,h*canvas.height/900];
 }
 async function click(id){const [x,y,w,h]=await cssRect(await control(id));await p.mouse.click(x+w/2,y+h/2);turn.pointerAt(x+w/2,y+h/2);await p.waitForTimeout(180)}
 async function slide(id,fraction){const [x,y,w,h]=await control(id);await p.mouse.move(x+8,y+h/2);await p.mouse.down();await p.mouse.move(x+8+(w-16)*fraction,y+h/2,{steps:8});await p.mouse.up();turn.pointerAt(x+8+(w-16)*fraction,y+h/2);await p.waitForTimeout(200)}
 async function option(id,index){await click(id);for(let i=0;i<=index;i++)await p.keyboard.press('ArrowDown');await p.keyboard.press('Enter');await p.waitForTimeout(200)}
 // The focus slider owns the preceding key position. Godot keyboard-opened
 // option menus skip the disabled placeholder and focus the first answer;
 // Enter, not ArrowDown, deliberately selects that first answer.
 async function observation(index){
  await p.keyboard.press('Tab');await p.keyboard.press('Enter');
  for(let i=0;i<index;i++)await p.keyboard.press('ArrowDown');
  await p.keyboard.press('Enter');
  await p.waitForFunction(i=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).workstation.observation===i,index);
 }
 async function computer(){
  // Approach the real desktop computer from its clear front aisle rather
  // than diagonally beside the chair. Let delivered pointer motion settle
  // after a reload, then aim from the observed actual camera once more.
  await turn(0,-.1);await go(0,-5.3);await go(2,5.5);await go(0,-8.5);
  const aim=async()=>{const s=await state(),dx=-8-s.position[0],dz=2.78-s.position[2];await turn(Math.atan2(-dx,-dz),Math.atan2(1.15-s.camera_position[1],Math.hypot(dx,dz)))};
  await aim();await p.waitForTimeout(350);await aim();await shot('computer-approach');await use();await waitTab('records');
 }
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
 if(process.argv.includes('--forensics-compact')){
  assert.deepEqual(p.viewportSize(),{width:1280,height:800});
  const pages=[],nav=['close','scope','object','photos','records','report','harry'];
  async function inspectTab(tab){
   await waitTab(tab);
   // Deferred Godot container sizing settles on the next rendered frame.
   await p.waitForTimeout(350);
   const w=(await state()).workstation,v=p.viewportSize();
   const rects={};
   for(const id of nav){
    assert(w.controls[id]?.enabled,tab+': '+id+' unavailable');
    const [x,y,width,height]=await cssRect(w.controls[id].rect);
    assert(width>=88&&height>=28&&x>=0&&y>=0&&x+width<=v.width+1&&y+height<=v.height+1,tab+': clipped toolbar '+id+' '+JSON.stringify(w.controls[id].rect));
    rects[id]=[x,y,width,height];
   }
   if(w.header_rect){
    const [x,y,width,height]=await cssRect(w.header_rect);
    assert(width>=200&&height>=24&&x>=0&&y>=0&&x+width<=v.width+1&&y+height<=v.height+1,'Header clipped');
    rects.header=[x,y,width,height];
   }
   for(const [i,id] of nav.entries())for(const next of nav.slice(i+1)){
    const [x,y,a,b]=rects[id],[xx,yy,c,d]=rects[next];
    assert(!(x<xx+c&&xx<x+a&&y<yy+d&&yy<y+b),tab+': toolbar overlap '+id+' / '+next);
   }
   pages.push({tab,rects});await shot('compact-'+tab);
  }
  await computer();await inspectTab('records');
  await click('scope');await inspectTab('scope');
  // The selected tab retains focus after a rebuild. Tab must reach the next tab.
  await p.keyboard.press('Tab');await p.keyboard.press('Enter');await inspectTab('object');
  await click('photos');await inspectTab('photos');
  await click('report');await inspectTab('report');
  await p.keyboard.press('Escape');
  await p.waitForFunction(()=>!JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).workstation?.tab);
  const after=await state();
  assert.deepEqual(after.forensics,before.forensics);assert.deepEqual(legacy(after),legacy(before));
  await fs.writeFile(path.join(out,'forensic-compact-results.json'),JSON.stringify({physicalInput:true,resumedCampaign:true,fullCampaign:false,viewport:p.viewportSize(),textScale:150,navigationKeyboardVerified:true,escapeClosed:true,caseUnchanged:true,pages},null,2));
  console.log('COMPACT LAB NAVIGATION / 150% TEXT PASS');return;
 }
 if(hosted){
  assert(before.forensics.corrected);await computer();await shot('computer-hosted');await click('report');await waitTab('report');assert.match((await state()).workstation.message,/CORRECTED ADDENDUM FILED/);await shot('report-hosted');await p.keyboard.press('Escape');await p.keyboard.press('j');assert.match((await state()).body,/corrected and filed/);await pick('Close notebook');await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);await reload();assert((await state()).forensics.corrected);await p.keyboard.press('Escape');await fs.writeFile(path.join(out,'forensic-results.json'),JSON.stringify({hosted:true,physicalInput:true,final:await state()},null,2));return;
 }
 if(!recovery&&!aftermathOnly){
  await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,-10);await go(2,1);await turn(Math.PI/2,-.17);await use();await waitTab('scope');
  let optical=(await state()).workstation;assert.equal(optical.observation,-1);assert.equal(optical.controls.record_slide.enabled,false);assert.match(optical.message,/Choose what you see/);await shot('microscope-unselected');
  await slide('focus',.15);await observation(0);assert.equal((await state()).workstation.observation,0);await click('record_slide');
  assert(!(await state()).forensics.findings.includes('r3_slide'));assert.match((await state()).workstation.message,/NOT RECORDED.*fine detail/);await shot('microscope-rejected');
  await option('magnification',2);await slide('focus',.64);
  assert.match((await state()).workstation.resolution,/Field resolved/);assert(!(await state()).forensics.findings.includes('r3_slide'));
  await click('record_slide');assert((await state()).forensics.findings.includes('r3_slide'));assert.match((await state()).workstation.message,/RECORDED.*notebook/);await shot('microscope-r3');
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
 await computer();await shot('computer');await click('scope');await option('slides',1);assert.equal((await state()).workstation.observation,-1);assert.equal((await state()).workstation.controls.record_slide.enabled,false);await option('magnification',2);await slide('focus',.32);await observation(1);assert.equal((await state()).workstation.observation,1);await click('record_slide');assert((await state()).forensics.findings.includes('control_slide'));await shot('microscope-reference');
 await click('report');await click('compare_morphology');await click('compare_provenance');await click('submit_survey');const filed=await state();assert(filed.forensics.corrected&&filed.forensics.submitted);assert.match(filed.workstation.message,/CORRECTED ADDENDUM FILED/);await shot('corrected-report');
 await p.keyboard.press('Escape');await p.keyboard.press('j');assert.match((await state()).body,/LABORATORY ADDENDUM/);assert.match((await state()).body,/corrected and filed/);await shot('notebook');await pick('Close notebook');
 }
 await turn(0,-.1);if((await state()).position[2]>2)await go(2,5.5);await go(0,-5.3);await go(2,0);
 // Reuse current physical-aisle NPC approach; routines move during play.
 await npc('masuka');
 await pick('Discuss the R3 laboratory addendum');assert.match((await state()).body,/You checked the reference and owned the mistake\. The first draft stays on file\./);await shot('colleague-reaction');await pick('End conversation');
 await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,-2.4);await turn(-Math.PI/2,-.1);await p.waitForTimeout(2000);
 if(!process.argv.includes('--resume-forensics'))await profile();
 const saved=await state();if(aftermathOnly){assert.deepEqual(saved.forensics,before.forensics);assert.deepEqual(legacy(saved),legacy(before));}await c.storageState({path:path.join(out,'completed-checkpoint.json')});await reload();assert.deepEqual((await state()).forensics,saved.forensics);assert.deepEqual((await state()).relationships,saved.relationships);assert.deepEqual(legacy(await state()),legacy(before));await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);
 await fs.writeFile(path.join(out,'forensic-results.json'),JSON.stringify({physicalInput:true,recovery,resumedCampaign:process.argv.includes('--resume-forensics'),fullCampaign:false,aftermathOnly,final:await state()},null,2));console.log(aftermathOnly?'EARNED CORRECTED LAB AFTERMATH / REACTION AND RELOAD PASS':'FORENSIC EXAMINATION, WRONG REPORT, CORRECTION, REACTIONS AND RELOAD PASS');
};
