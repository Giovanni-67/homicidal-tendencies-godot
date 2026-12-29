// Targeted actual-input optional archive review from an earned old checkpoint.
const assert=require('node:assert/strict'),fs=require('node:fs/promises'),path=require('node:path');
module.exports=async({p,state,pick,go,turn,shot,out,settings150})=>{
 const key='homicidal-tendencies-godot.calibration.v1';
 const read=()=>p.evaluate(key=>JSON.parse(localStorage.getItem(key)),key);
 const oldRecords=()=>p.evaluate(key=>Object.fromEntries(Object.keys(localStorage).filter(k=>k.startsWith('homicidal-tendencies-godot.')&&k!==key&&!k.includes('controls')).sort().map(k=>[k,localStorage.getItem(k)])),key);
 const waitDialog=dialog=>p.waitForFunction(d=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog===d,dialog);
 const reload=async()=>{await p.reload();await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:60000});await waitDialog('HOMICIDAL TENDENCIES')};
 const start=await state();assert.equal(start.stage,5);assert.equal(start.location,'metro');assert.equal(await read(),null,'Legacy checkpoint must not have optional review data');
 await settings150(false);
 const enter=async()=>{
  const choice=(await state()).choices.find(x=>['Continue case','Revisit prior investigation','Revisit completed investigation'].includes(x));assert(choice);await pick(choice);
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).player_active);
 };
 const computer=async()=>{
  await turn(0,-.1);await go(0,-5.3);await go(2,5.5);await go(0,-8.5);
  const aim=async()=>{const s=await state(),dx=-8-s.position[0],dz=2.78-s.position[2];await turn(Math.atan2(-dx,-dz),Math.atan2(1.15-s.camera_position[1],Math.hypot(dx,dz)))};
  await aim();await p.waitForTimeout(350);await aim();await p.keyboard.press('e');
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).workstation?.tab==='records');
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).workstation?.controls?.calibration_review?.enabled);
  // Wait for deferred Godot container layout, as in the existing compact lab route.
  await p.waitForTimeout(350);
  const [x,y,w,h]=(await state()).workstation.controls.calibration_review.rect,canvas=await p.locator('canvas').boundingBox();
  const px=canvas.x+(x+w/2)*canvas.width/1440,py=canvas.y+(y+h/2)*canvas.height/900;
  assert(w>80&&h>25&&px>=canvas.x&&px<=canvas.x+canvas.width&&py>=canvas.y&&py<=canvas.y+canvas.height,'Optional action must be on-screen');
  console.log('Calibration action logical rect',x,y,w,h,'CSS click',px,py);
  await p.mouse.click(px,py);turn.pointerAt(px,py);await waitDialog('CALIBRATION REVIEW / ARCHIVE QUERY');
 };
 await enter();await computer();const before=await oldRecords();await shot('archive-query-150');
 await pick('Compare recorded sources');assert.match((await state()).body,/Record all three/);assert.equal(await read(),null);
 await pick('Read Service log / original');await pick('Record K2');assert.match((await state()).body,/does not match/);assert.equal(await read(),null);await shot('wrong-bench');
 await pick('Record K4');assert.deepEqual((await read()).evidence,['log']);await pick('Return to laboratory');
 await reload();assert.deepEqual((await read()).evidence,['log']);await enter();await computer();
 await pick('Review Service log / original');assert(!(await state()).choices.some(x=>x.startsWith('Record K')));await pick('Back to archive query');
 await pick('Read Independent reference register');await pick('Record K4');await pick('Read Archive index / copied record');await pick('Record K7');
 assert.deepEqual((await read()).evidence,['log','repeat','index']);await pick('Compare recorded sources');await shot('three-records');await pick('Original service log');assert.equal((await read()).compared,false);
 await pick('Compare recorded sources');await pick('Copied archive index');assert((await read()).compared);await pick('Conclude the bench was faulty');assert.equal((await read()).filed,false);await pick('Flag the copied record discrepancy');assert((await read()).filed);await shot('filed-limits');
 await pick('Return to laboratory');await p.keyboard.press('j');await waitDialog((await state()).wetland.completed?'THE SECOND SIGNATURE / NOTEBOOK':'MILE NINE / NOTEBOOK');assert.match((await state()).body,/OPTIONAL CALIBRATION REVIEW/);assert.match((await state()).body,/OPTIONAL REVIEW FILED/);await shot('notebook-result');await pick('Close notebook');
 await reload();assert((await read()).filed);assert.deepEqual(await oldRecords(),before,'All other durable game records remain byte-identical');
 await fs.writeFile(path.join(out,'calibration-results.json'),JSON.stringify({physicalInput:true,resumedEarnedCheckpoint:true,priorRecordsUnchanged:true,viewport:p.viewportSize(),textScale:150,optional:await read()},null,2));
 console.log('OPTIONAL CALIBRATION REVIEW / PHYSICAL INPUT AND RELOAD PASS');
};
