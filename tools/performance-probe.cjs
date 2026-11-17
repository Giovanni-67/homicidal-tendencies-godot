// Serial baseline/candidate samples, using the existing Playwright installation.
const {chromium}=require(process.env.PLAYWRIGHT_MODULE_PATH||'playwright');
const fs=require('node:fs/promises'),path=require('node:path');
(async()=>{
 const browser=await chromium.launch({executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true});
 const server=await require('./test-server.cjs').start();const results=[];
 try{
  for(const scenario of [{name:process.env.BASELINE_LABEL||'hosted-metro',url:process.env.BASELINE_URL||'https://giovanni-67.github.io/homicidal-tendencies-godot/'},{name:'candidate-metro',url:server.url},{name:'candidate-archive',url:server.url,archive:true}]){
   const context=await browser.newContext({viewport:{width:1440,height:900}});const p=await context.newPage();
   try{
    const errors=[];p.on('pageerror',e=>errors.push(e.message));p.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
    const state=async()=>JSON.parse(await p.locator('canvas').getAttribute('data-game-state'));
    const choose=async label=>{const index=(await state()).choices.indexOf(label);if(index<0)throw Error('Missing '+label);for(let i=0;i<index;i++)await p.keyboard.press('Tab');await p.keyboard.press('Enter');await p.waitForTimeout(200)};
    await p.goto(scenario.url);await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});
    if(scenario.archive){await choose('Archive stealth exercise');await choose('Enter exercise');await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard)}else await choose('Begin case');
    await p.waitForTimeout(5000);
    const start=await state(),started=Date.now(),fps=[];
    for(let i=0;i<15;i++){await p.waitForTimeout(1000);fps.push((await state()).fps)}
    const end=await state(),duration=(Date.now()-started)/1000,sorted=[...fps].sort((a,b)=>a-b);
    const renderer=await p.evaluate(()=>{const gl=document.querySelector('canvas').getContext('webgl2');const ext=gl?.getExtension('WEBGL_debug_renderer_info');return ext?gl.getParameter(ext.UNMASKED_RENDERER_WEBGL):'not exposed'});
    const result={scenario:scenario.name,browser:browser.version(),viewport:'1440x900',duration,fps,min:sorted[0],median:sorted[Math.floor(sorted.length/2)],max:sorted.at(-1),renderer,errors};
    if(end.guard){result.guardTravel=Math.hypot(end.guard.position[0]-start.guard.position[0],end.guard.position[2]-start.guard.position[2]);result.raysPerSecond=(end.guard.rays-start.guard.rays)/duration;result.pathsPerSecond=(end.guard.paths-start.guard.paths)/duration}
    results.push(result);console.log(JSON.stringify(result));
   }finally{await p.evaluate(()=>document.exitPointerLock?.()).catch(()=>{});await context.close()}
  }
  const output=path.resolve(process.env.PERFORMANCE_OUTPUT||'.playtest/performance.json');await fs.mkdir(path.dirname(output),{recursive:true});await fs.writeFile(output,JSON.stringify(results,null,2));
 }finally{await browser.close();await server.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
