const assert=require('node:assert/strict'),path=require('node:path');
module.exports=async({p,state,pick,npc,shot,out})=>{
 const key='homicidal-tendencies-godot.after-hours.v1';
 const read=()=>p.evaluate(k=>JSON.parse(localStorage.getItem(k)),key);
 const prior=()=>p.evaluate(k=>Object.fromEntries(Object.keys(localStorage).filter(n=>n.startsWith('homicidal-tendencies-godot.')&&n!==k&&!n.includes('controls')).sort().map(n=>[n,localStorage.getItem(n)])),key);
 const waitDialog=dialog=>p.waitForFunction(d=>JSON.parse(document.querySelector('canvas')?.getAttribute('data-game-state')||'{}').dialog===d,dialog,{timeout:60000});
 const open=async()=>{
  const c=(await state()).choices.find(x=>['Continue case','Revisit prior investigation','Revisit completed investigation'].includes(x));assert(c);
  await pick(c);await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).player_active);
  await npc('debra');await pick('A Case After Hours / reconstruction');
 };
 const reload=async()=>{await p.reload();await waitDialog('HOMICIDAL TENDENCIES');await open();};
 const labels=['Interview the first witness','Ask the event coordinator','Inspect the reconstructed mural scene'];
 const encounter='A CASE AFTER HOURS / DEBRA ARRIVES';
 const exercise='A CASE AFTER HOURS / RECONSTRUCTION';
 const failed='A CASE AFTER HOURS / CHECKPOINT RETRY';
 const before=await prior();assert(Object.keys(before).some(k=>k.includes('someone-knows')));assert.equal(await read(),null);
 await open();let preserved=await prior();await pick('Begin reconstruction');
 const seed=(await read()).seed;assert(seed>=0&&seed<=2);
 for(let turn=0;turn<=seed;turn++){
  assert.equal((await state()).dialog,exercise);
  assert.equal((await state()).body.includes('CUE:'),turn===seed);
  if(turn===seed)await shot('warning');
  await pick(labels[turn]);
 }
 await waitDialog(encounter);assert.deepEqual(await prior(),preserved);
 assert.equal((await read()).moves.length,seed+1);
 await shot('encounter');
 // Earned storage-state fixture for an entirely separate private test origin.
 // This is never imported or applied to the published game's origin.
 await p.context().storageState({path:path.join(out,'after-hours-encounter-checkpoint.json')});
 await pick('Dismiss her concern');await waitDialog(failed);assert.match((await state()).body,/not a clock/);assert.deepEqual(await prior(),preserved);
 await shot('failed');await reload();await waitDialog(failed);preserved=await prior();
 await pick('Retry from exercise checkpoint');assert.deepEqual(await read(),{version:1,seed,moves:[],retries:1});
 for(const label of labels){
  if((await state()).dialog===encounter)await pick('Acknowledge her and invite her to review');
  await pick(label);
 }
 if((await state()).dialog===encounter)await pick('Acknowledge her and invite her to review');
 assert.match((await state()).body,/MOVES REMAINING: 3 \/ 7/);
 await pick('Submit a reconstructed outcome');await shot('conclusion');
 await pick('The evidence contradicts the identification; request a correction');await waitDialog('A CASE AFTER HOURS / AFTER THE BELL');await shot('supported');
 assert.equal((await read()).moves.at(-1),'resolve');assert.deepEqual(await prior(),preserved);
 const finished=await read();await reload();await waitDialog('A CASE AFTER HOURS / AFTER THE BELL');assert.deepEqual(await read(),finished);
 await pick('Leave exercise');await p.keyboard.press('j');await waitDialog('THE SECOND SIGNATURE / NOTEBOOK');assert.match((await state()).body,/CORRECTION REQUESTED/);await shot('notebook');await pick('Close notebook');
 await p.context().storageState({path:path.join(out,'after-hours-complete-checkpoint.json')});
 console.log('AFTER HOURS actual input cue, confrontation, reload, retry, supported correction, notebook and reload PASS. Seed:',seed);
};
// A direct visual compatibility check from the encounter actually earned above.
module.exports.direct=async({p,state,pick,npc,shot})=>{
 const read=()=>p.evaluate(()=>JSON.parse(localStorage.getItem('homicidal-tendencies-godot.after-hours.v1')));
 const prior=await read();assert(prior&&prior.moves.length===prior.seed+1);
 const c=(await state()).choices.find(x=>['Continue case','Revisit prior investigation','Revisit completed investigation'].includes(x));assert(c);await pick(c);
 await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).player_active);
 await npc('debra');await pick('A Case After Hours / reconstruction');
 assert.equal((await state()).dialog,'A CASE AFTER HOURS / DEBRA ARRIVES');
 assert.match((await state()).body,/MOVES REMAINING: \d \/ 7 +\[[=-]{7}\]/);
 assert.deepEqual(await read(),prior);
 await shot('ascii-meter-encounter-150');
 await pick('Acknowledge her and invite her to review');
 for(const label of ['Interview the first witness','Ask the event coordinator','Inspect the reconstructed mural scene']){
  if((await state()).choices.includes(label))await pick(label);
 }
 await pick('Submit a reconstructed outcome');await pick('The evidence contradicts the identification; request a correction');
 assert.equal((await state()).dialog,'A CASE AFTER HOURS / AFTER THE BELL');
 await shot('direct-supported');
 console.log('EARNED PRIVATE ENCOUNTER, ASCII METER AND CORRECTION PASS');
};
