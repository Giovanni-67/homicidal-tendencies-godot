const assert=require('node:assert/strict');
const fs=require('node:fs/promises');
const path=require('node:path');
exports.installProbe=async p=>p.addInitScript(()=>{
 const connect=AudioNode.prototype.connect;
 AudioNode.prototype.connect=function(destination,...args){
  const result=connect.call(this,destination,...args);
  if(destination===this.context.destination){
   // Godot connects a sample bus and a separate streaming worklet. Monitor
   // every destination feed in parallel without changing the audible graph.
   if(!window.__audioProbe||window.__audioProbe.context!==this.context){
    const analyser=this.context.createAnalyser(),silent=this.context.createGain();
    silent.gain.value=0;connect.call(analyser,silent);connect.call(silent,destination);
    window.__audioProbe={context:this.context,analyser,feeds:[]};
   }
   connect.call(this,window.__audioProbe.analyser);
   window.__audioProbe.feeds.push(this.constructor.name);
  }
  return result;
 };
});
exports.run=async({p,c,state,choose,pick,go,turn,shot,out,profile})=>{
 const before=await state(),measurements=[];
 const waitAudio=predicate=>p.waitForFunction(predicate,null,{timeout:9000});
 assert.equal(before.audio.lines,148,'Full library present in browser export');
 const energy=async()=>p.evaluate(async()=>{
  const probe=window.__audioProbe;if(!probe)return {missing:true};
  let peak=0;const values=new Float32Array(probe.analyser.fftSize);
  for(let i=0;i<15;i++){probe.analyser.getFloatTimeDomainData(values);peak=Math.max(peak,Math.sqrt(values.reduce((sum,x)=>sum+x*x,0)/values.length));await new Promise(r=>setTimeout(r,40));}
  return {state:probe.context.state,rms:peak,feeds:probe.feeds};
 });
 await p.waitForTimeout(1200);measurements.push({label:'metro ambience',...await energy()});
 console.log('Room mix',measurements[0]);assert.equal(measurements[0].state,'running');assert(measurements[0].rms>0,'Actual nonzero browser audio output');
 await p.keyboard.press('Escape');await pick('Settings');await pick('Audio: master / dialogue / music / environment / effects');
 await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).audio.controls.length===5);
 await shot('audio-settings');
 async function level(index,value){
  const control=(await state()).audio.controls[index];assert(control);
  const [x,y,w,h]=control.rect;await p.mouse.click(x+8+(w-16)*value/100,y+h/2);turn.pointerAt(x+8+(w-16)*value/100,y+h/2);
  await p.keyboard.press('Home');for(let i=0;i<value/5;i++)await p.keyboard.press('ArrowRight');await p.waitForTimeout(180);
 }
 await level(0,0);measurements.push({label:'master mute',...await energy()});assert(measurements.at(-1).rms<.00001,'Master mute silences real output');
 for(const [i,value] of [[0,80],[1,75],[2,25],[3,50],[4,60]])await level(i,value);
 const levels=(await state()).audio.levels;console.log('Mix levels',levels);
 assert.deepEqual(levels,[.8,.75,.25,.5,.6],'Physical keys set all five levels');
 await p.reload();await p.waitForFunction(()=>document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:60000});
 assert.deepEqual((await state()).audio.levels,levels,'All five levels persist in the browser');await choose(0);
 await p.keyboard.press('h');
 await waitAudio(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).audio.speaker==='harry');
 await p.waitForTimeout(500);
 const hint=await state();
 assert(hint.harry.visible && hint.audio.voice && hint.audio.caption.startsWith('Harry: '),'Physical Harry, caption and voice agree');
 measurements.push({label:'spoken guidance',...await energy()});
 assert(measurements.at(-1).rms>measurements[0].rms*1.6,'Speech is audible above room tone');
 await shot('harry-guidance');console.log('Guidance output',measurements.at(-1));
 await p.keyboard.press('Space');
 await waitAudio(()=>!JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).audio.voice);
 const skipped=await state();
 assert.equal(skipped.body,hint.body,'Skipping does not dismiss the written hint');
 assert.equal(skipped.audio.caption,'');
 assert.equal(skipped.dialog,hint.dialog);
 await pick('Thanks, Dad');await p.keyboard.press('v');await p.keyboard.press('c');await p.waitForTimeout(400);assert((await state()).crouched);await shot('crouch-presentation');
 await p.keyboard.press('c');await p.keyboard.press('v');
 await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,-2.4);
 await turn(-Math.PI/2,-.1);
 await profile('m8-metro-audio');
 // Visit the existing apartment through normal exit controls.
 await turn(0,-.1);await go(0,3.05);
 const here=await state();
 await turn(Math.atan2(here.position[0]-4.5,here.position[2]+1.5),-.12);
 await p.keyboard.press('e');
 await waitAudio(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).audio.speaker==='quinn');
 assert.match((await state()).audio.caption,/^Quinn:/);
 await shot('quinn-conversation');await pick('End conversation');
 assert.equal((await state()).audio.voice,false,'Closing a conversation cancels it');
 await turn(0,-.1);await go(2,9.5);await go(0,3.6);await turn(Math.PI,-.1);await p.keyboard.press('e');await p.waitForTimeout(200);
 const choices=(await state()).choices;
 if(choices.includes('Go home'))await pick('Go home');
 assert.equal((await state()).location,'apartment');await p.waitForTimeout(1000);assert.equal((await state()).audio.room,'apartment');
 measurements.push({label:'apartment ambience',...await energy()});await shot('apartment-audio');
 assert.equal((await state()).audio.players,12,'Room change preserves bounded player count');
 assert.equal((await state()).stage,before.stage);assert.deepEqual((await state()).story,before.story);assert.deepEqual((await state()).forensics,before.forensics);
 await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);
 await fs.writeFile(path.join(out,'audio-results.json'),JSON.stringify({physicalInput:true,measurements,levels,final:await state()},null,2));
 console.log('AUDIO OUTPUT, FIVE-CHANNEL PERSISTENCE, HARRY, CROUCH AND ROOM AUDIO PASS');
};
