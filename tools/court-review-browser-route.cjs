// Optional review of an actually earned pre-courtroom ending. Never write progress.
const assert=require('node:assert/strict');
module.exports=async({p,state,pick,shot,route,readProgress,before})=>{
 const waitDialog=dialog=>p.waitForFunction(d=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog===d,dialog);
 const ending=route==='official'?'THE LAST LEDGER / ON THE RECORD':'THE LAST LEDGER / A PRIVATE RECKONING';
 async function verifyScene(kind,camera){
  const s=await state();assert.equal(s.finale_scene,kind);if(camera)assert.equal(s.finale_camera,camera);
  assert(!s.player_active);assert.equal(s.finale.beat,5);assert.equal(s.finale.ending,route);
  assert.deepEqual(await readProgress(),before,'Review must not write any of the seven progress records');
 }
 await pick('Review ending');await waitDialog(ending);await verifyScene('');
 if(route==='official'){
  await pick('Review courtroom aftermath');await waitDialog('THE LAST LEDGER / EXPERT TESTIMONY');await verifyScene('courtroom','CourtroomCamera');
  assert((await state()).choices.includes('Continue to court outcome'));assert(!(await state()).choices.includes('Give the expert testimony'));
  await p.keyboard.press('PageDown');await shot('courtroom-review-150-scroll');await p.keyboard.press('Home');await shot('courtroom-review-150');
  await p.keyboard.press('Escape');await waitDialog(ending);await verifyScene('');
  await pick('Review courtroom aftermath');await waitDialog('THE LAST LEDGER / EXPERT TESTIMONY');
  await pick('Continue to court outcome');await waitDialog('THE LAST LEDGER / COURT OUTCOME');await verifyScene('courtroom_outcome','WitnessCamera');
  assert((await state()).body.includes('not a conviction'));assert.deepEqual((await state()).choices,['Return to ending']);await shot('courtroom-outcome-review-150');
  await pick('Return to ending');await waitDialog(ending);await verifyScene('');
 }else{assert(!(await state()).choices.includes('Review courtroom aftermath'));}
 await pick('Return to title');await waitDialog('HOMICIDAL TENDENCIES');await verifyScene('');
 assert((await state()).body.includes('INVESTIGATION COMPLETE'));
 await p.reload({waitUntil:'domcontentloaded'});await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:75000});await waitDialog('HOMICIDAL TENDENCIES');await verifyScene('');
};
