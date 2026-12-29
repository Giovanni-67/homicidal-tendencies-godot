// Compare the real Settings action at a constant starting camera, on local exports.
// No modified save, timing simulation, case injection or external deployment.
const assert=require('node:assert/strict');
const fs=require('node:fs/promises'),path=require('node:path');
const {chromium,webkit}=require(process.env.PLAYWRIGHT_MODULE_PATH||'playwright');
const {start}=require('./test-server.cjs');
(async()=>{
 const out=path.resolve(process.env.TEST_OUTPUT||'.playtest/graphics-profile');
 await fs.mkdir(out,{recursive:true});
 const engine=process.env.BROWSER_ENGINE||'chrome';
 const browser=await (engine==='webkit'?webkit.launch({headless:true}):chromium.launch({channel:'chrome',headless:true}));
 const server=await start().catch(async error=>{await browser.close();throw error;});
 const c=await browser.newContext({viewport:{width:1440,height:900},deviceScaleFactor:1});
 await c.addInitScript(()=>{
   let calls=0,triangles=0;const rows=[];window.__profileFrames=()=>rows.slice();window.__resetProfileFrames=()=>{rows.length=0;};
   for(const api of [window.WebGLRenderingContext,window.WebGL2RenderingContext])if(api){
     for(const name of ['drawArrays','drawElements','drawArraysInstanced','drawElementsInstanced']){
       const original=api.prototype[name];if(!original||original.__measured)continue;
       const fn=function(...a){const elements=name.includes('Elements'),instances=name.endsWith('Instanced')?a[elements?4:3]:1;
         if(a[0]===4)triangles+=a[elements?1:2]*instances/3;calls++;return original.apply(this,a);};
       fn.__measured=true;api.prototype[name]=fn;
     }
   }
   let previous=0;
   function tick(t){if(calls&&previous)rows.push([t-previous,calls,triangles]);if(rows.length>600)rows.shift();
     previous=t;calls=triangles=0;requestAnimationFrame(tick);}
   requestAnimationFrame(tick);
 });
 const p=await c.newPage();const logs=[],rendererWarnings=[],shots=[];
 p.on('pageerror',e=>logs.push(e.message));p.on('console',m=>{
   if(/GL_INVALID_|INVALID_OPERATION|same.*image|blitFramebuffer/i.test(m.text()))rendererWarnings.push(m.text());
   else if(m.type()==='error')logs.push(m.text());
 });
 const checkDiagnostics=()=>{
   assert.deepEqual(logs,[]);
   // Keep this opt-in: the exact original WebKit export was independently
   // measured to emit this warning before the profile was even toggled.
   // The engine suppresses repeats; this is not a clean-log claim.
   if(engine==='webkit'&&process.env.ALLOW_KNOWN_WEBKIT_BLIT==='1'){
     assert.ok(rendererWarnings.every(w=>/^WebGL: INVALID_OPERATION: glBlitFramebuffer: Read and write color attachments cannot be the same image\.(?: \(No more validation messages will be reported\))?$/.test(w)),JSON.stringify(rendererWarnings));
   }else assert.deepEqual(rendererWarnings,[]);
 };
 const state=()=>p.locator('canvas').getAttribute('data-game-state').then(x=>JSON.parse(x));
 const wait=predicate=>p.waitForFunction(predicate,null,{timeout:30000});
 const dialog=label=>p.waitForFunction(label=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog===label,label,{timeout:15000});
 const choose=async(label,from=0)=>{
   const s=await state(),to=s.choices.indexOf(label);assert.ok(to>=0,'Missing '+label+' in '+s.dialog);
   for(let i=0;i<Math.abs(to-from);i++)await p.keyboard.press(to<from?'Shift+Tab':'Tab');
   await p.keyboard.press('Enter');await p.waitForTimeout(250);
 };
 const measure=async name=>{
   await p.waitForTimeout(1400);
   const sampling=await p.evaluate(()=>{const gl=document.querySelector('canvas').getContext('webgl2');const ext=gl.getExtension('WEBGL_debug_renderer_info');window.__resetProfileFrames();return {renderer:ext&&gl.getParameter(ext.UNMASKED_RENDERER_WEBGL),size:[gl.drawingBufferWidth,gl.drawingBufferHeight],startCount:window.__profileFrames().length};});
   await p.waitForTimeout(4000);
   const rows=await p.evaluate(start=>window.__profileFrames().slice(start),sampling.startCount);
   const sorted=idx=>rows.map(r=>r[idx]).sort((a,b)=>a-b);
   const quantile=(idx,q)=>{const a=sorted(idx);return a[Math.floor((a.length-1)*q)];};
   assert.ok(rows.length>=12,'Not enough rendered frames');
   const s=await state();
   const result={name,renderer:sampling.renderer,size:sampling.size,frames:rows.length,medianMs:quantile(0,.5),p95Ms:quantile(0,.95),drawCalls:quantile(1,.5),triangles:quantile(2,.5),reported:s.performance,settings:s.browser_compatibility,position:s.position,yaw:s.yaw,pitch:s.pitch,evidence:s.evidence,stage:s.stage};
   await p.screenshot({path:path.join(out,name+'.png')});shots.push(result);
   console.log(JSON.stringify(result));
 };
 let graphics='Graphics: toggle Auto / Low'; let explicitHighMode=false;
 try{
   await p.goto(server.url);await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:75000});await p.locator('canvas').focus();
   explicitHighMode=(await state()).browser_compatibility.high_pack_status!==undefined;if(explicitHighMode)graphics='Use Low graphics';
   await choose('Begin case');await wait(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).player_active);
   await measure('initial');
   const change=async(mode,msaa)=>{
     await p.evaluate(()=>document.exitPointerLock?.());await p.locator('canvas').focus();await p.waitForTimeout(200);
     await p.keyboard.press('Escape');try{await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog==='PAUSED',null,{timeout:2500});}catch{await p.keyboard.press('Escape');await dialog('PAUSED');}await choose('Settings');
     await dialog('SETTINGS');const before=await state();const changed=before.browser_compatibility.graphics_mode!==mode;if(changed){await choose(graphics);await dialog('SETTINGS');}
     const s=await state();assert.equal(s.browser_compatibility.graphics_mode,mode);assert.equal(s.browser_compatibility.viewport_msaa,msaa);
     if(process.env.EXPECT_PROFILE==='1'){
       const profile=s.browser_compatibility;
       assert.ok(Math.abs(profile.world_scale-1)<.001);
       assert.equal(profile.viewport_msaa,0);
       assert.equal(profile.shadow_atlas,shots[0].settings.shadow_atlas,'Browser atlas must remain stable');
       if(engine==='webkit')assert.equal(profile.shadows.omni,2);
       else if(profile.effective_graphics_mode==='software')assert.equal(profile.shadows.omni,0);
       if(profile.effective_graphics_mode==='software')assert.equal(profile.shadows.directional,0);
       else assert.equal(profile.shadows.directional,1);
     }
     await p.screenshot({path:path.join(out,'settings-'+mode+'.png')});
     await choose('Back',changed?s.choices.indexOf(graphics):0);await dialog('PAUSED');await choose('Resume');
     await wait(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).player_active);
   };
   const first=await state();
   await change('low',0);await measure('low');
   // Read an ordinary 2D document on Low, not a deliberately enlarged test font.
   await p.keyboard.press('KeyJ');await dialog('CASE NOTEBOOK');
   assert.ok((await state()).body.length>0);
   await p.screenshot({path:path.join(out,'notebook-low.png')});
   await p.keyboard.press('Escape');await dialog('PAUSED');await choose('Resume');
   await wait(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).player_active);
   const inspectFile=async(name)=>{
     await p.keyboard.press('KeyE');
     await wait(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).choices.includes('Record document and close'));
     const body=(await state()).body;
     await p.screenshot({path:path.join(out,name+'.png')});
     await p.keyboard.press('Escape');await dialog('PAUSED');await choose('Resume');
     await wait(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).player_active);
     return body;
   };
   const evidenceLow=await inspectFile('document-low');
   await change(explicitHighMode?'low':'auto',0);await measure(explicitHighMode?'low-repeat':'auto-restored');
   assert.equal(await inspectFile(explicitHighMode?'document-low-repeat':'document-auto'),evidenceLow,'Profile must not modify actual evidence text');
   const end=await state();
   assert.deepEqual(end.evidence,first.evidence);assert.equal(end.stage,first.stage);
   for(const s of shots){assert.ok(s.position.every((v,i)=>Math.abs(v-shots[0].position[i])<.005),'Stationary comparison camera moved');assert.equal(s.yaw,shots[0].yaw);assert.equal(s.pitch,shots[0].pitch);}
   checkDiagnostics();
   if(process.env.EXPECT_PROFILE==='1'){
      if(engine==='chrome'&&shots[0].settings.effective_graphics_mode==='full'){
        assert.ok(shots[1].drawCalls<shots[0].drawCalls,'Low did not reduce submitted draw calls');
        assert.ok(shots[1].triangles<shots[0].triangles,'Low did not reduce triangle submissions');
      }else if(engine==='webkit')assert.deepEqual(shots[1].settings.shadows,shots[0].settings.shadows,'WebKit must retain authored shadow state');
      else assert.notEqual(shots[1].settings.effective_graphics_mode,'full');

   }
   // Persistence and freshly created scene. A local browser context contains
   // only this test's settings, never a real user's save.
   await p.reload();await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:75000});
   await p.locator('canvas').focus();
   assert.equal((await state()).browser_compatibility.graphics_mode,explicitHighMode?'low':'auto');
   await choose('Settings and controls');await dialog('SETTINGS');await choose(graphics);await dialog('SETTINGS');
   assert.equal((await state()).browser_compatibility.graphics_mode,'low');
   await p.reload();await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:75000});
   const fresh=await state();
   assert.equal(fresh.browser_compatibility.graphics_mode,'low');
   if(explicitHighMode)assert.equal(fresh.browser_compatibility.high_pack_requests,0,'Low never fetches optional High assets; use high-detail-browser.cjs for the explicit High path');
   if(process.env.EXPECT_PROFILE==='1'){
     assert.equal(fresh.browser_compatibility.shadow_atlas,shots[0].settings.shadow_atlas);
     assert.equal(fresh.browser_compatibility.viewport_msaa,0);
     assert.equal(fresh.browser_compatibility.shadows.omni,engine==='chrome'?0:2);
     assert.equal(fresh.browser_compatibility.shadows.directional_splits,engine==='webkit'?4:fresh.browser_compatibility.effective_graphics_mode==='software'?0:fresh.browser_compatibility.effective_graphics_mode==='safe'?1:2);
   }
   assert.deepEqual(fresh.evidence,first.evidence);assert.equal(fresh.stage,first.stage);checkDiagnostics();
   await fs.writeFile(path.join(out,'result.json'),JSON.stringify({browser:browser.version(),engine,shots,logs,rendererWarnings,knownWebKitWarning:engine==='webkit'&&process.env.ALLOW_KNOWN_WEBKIT_BLIT==='1',reload:true},null,2));
 }catch(error){await p.screenshot({path:path.join(out,'failure.png')}).catch(()=>{});console.error(await state().catch(()=>null),logs,rendererWarnings);throw error;}finally{await c.close();await browser.close();await server.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
