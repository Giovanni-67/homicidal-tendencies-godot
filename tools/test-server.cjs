const http=require('node:http');
const fs=require('node:fs/promises');
const path=require('node:path');
// A test-owned, loopback-only server; exposes only flat Godot export files.
exports.start=async function(){
 const root=process.env.TEST_WEB_ROOT?path.resolve(process.env.TEST_WEB_ROOT):path.resolve(__dirname,'../exports/web');
 const files=new Set((await fs.readdir(root)).filter(n=>!n.endsWith('.import')));
 const types={'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm','.pck':'application/octet-stream','.png':'image/png'};
 const server=http.createServer(async(req,res)=>{
  try{
   const name=decodeURIComponent(new URL(req.url,'http://localhost').pathname).replace(/^\/+/, '')||'index.html';
   if(path.basename(name)!==name||!files.has(name)){res.writeHead(404);res.end();return;}
   const data=await fs.readFile(path.join(root,name));
   res.writeHead(200,{'Content-Type':types[path.extname(name)]||'application/octet-stream','Content-Length':data.length,'Cache-Control':'no-store'});res.end(data);
  }catch{res.writeHead(500);res.end();}
 });
 await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(Number(process.env.TEST_PORT||0),'127.0.0.1',resolve);});
 return {url:'http://127.0.0.1:'+server.address().port+'/',close:async()=>{server.closeAllConnections();await new Promise(resolve=>server.close(resolve));}};
};
