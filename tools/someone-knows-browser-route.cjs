const assert=require('node:assert/strict');
module.exports=async({p,state,pick,npc,shot,settings150,stance})=>{
 const key='homicidal-tendencies-godot.someone-knows.v1',plan=stance==='open'?'chair':'call';
 const side=()=>p.evaluate(k=>JSON.parse(localStorage.getItem(k)),key);
 const stable=()=>p.evaluate(()=>Object.fromEntries(['case.v2','wetland.v1','story.v1','forensics.v1','finale.v1','calibration.v1'].map(n=>[n,localStorage.getItem('homicidal-tendencies-godot.'+n)])));
 const enter=async()=>{
  const choice=(await state()).choices.find(x=>['Continue case','Revisit prior investigation','Revisit completed investigation'].includes(x));assert(choice);await pick(choice);
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).player_active);
 };
 const openNotebook=async()=>{await p.keyboard.press('j');await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog==='THE SECOND SIGNATURE / NOTEBOOK');};
 const reload=async()=>{await p.reload();await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas')?.getAttribute('data-game-state')||'{}').dialog==='HOMICIDAL TENDENCIES',null,{timeout:60000});};
 assert.equal((await state()).stage,5);assert.equal(await side(),null);
 const starting=await stable();assert(starting['case.v2']);await settings150(false);await enter();
 await p.waitForFunction(()=>{const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return s.hud?.includes('Main case:')&&s.hud.includes('Batista')&&s.hud.includes('Optional: Someone Knows')&&s.hud.includes('Debra')});
 await shot('main-and-optional-objectives');
 // The selected Debra checkpoint is shared with the Chapter Three continuation.
 // Physically verify that its main case contact really is Batista, without
 // advancing or replacing the optional conversation.
 await npc('batista','BATISTA / A SECOND SIGNATURE',true);
 assert.match((await state()).dialog,/BATISTA/);assert((await state()).choices.includes('End conversation'));
 await shot('batista-main-dialogue');await pick('End conversation');
 await openNotebook();
 assert.match((await state()).body,/second coffee/i);assert(!(await state()).choices.includes("Read Debra's folded receipt"));await pick('Close notebook');
 await npc('debra','',true);assert.match((await state()).body,/missing evidence package \(seal Q442\)/);assert(!(await state()).body.includes('lowers her voice'));await shot('debra-summary');await pick('Someone Knows / speak privately');assert((await state()).body.startsWith('DEBRA:'));await shot('second-cup');await pick(stance==='open'?'Tell her what the quiet hours are for':'Say you need those hours to yourself');
 assert.deepEqual(await side(),{version:1,stance,plan:'',finished:false});await pick('Back to the bullpen');
 await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).hud?.includes('read Debra'));
 await openNotebook();await pick("Read Debra's folded receipt");assert.match((await state()).body,/apartment key/);await shot('receipt');
 await pick(plan==='chair'?'Offer a standing Friday lunch':'Offer a call after the shift');assert.equal((await side()).plan,plan);
 await reload();await enter();await npc('debra');await pick('Someone Knows / speak privately');assert.match((await state()).body,stance==='open'?/report voice/:/didn't ask Batista/);
 await shot('follow-through');await pick('Keep the arrangement');assert((await side()).finished);assert.match((await state()).dialog,plan==='chair'?/TWO CUPS/:/ONE RING/);await shot('ending');
 await pick('Back to the bullpen');await openNotebook();assert.match((await state()).body,plan==='chair'?/saves one chair/:/calls after work/);await pick('Close notebook');
 await reload();assert.deepEqual(await side(),{version:1,stance,plan,finished:true});assert.deepEqual(await stable(),starting);
 console.log('SOMEONE KNOWS actual-input branch and two reloads PASS:',stance,plan);
};
